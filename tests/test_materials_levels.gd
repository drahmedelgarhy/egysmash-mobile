extends SceneTree
## Headless verification suite for EGYSMASH Materials Physics & Level Parity (Agent C).
## Covers:
##  1. Glass jar instant shatter on cannonball contact + NO FLOATING PIECES (upper drops > 0.20 m in <= 1.0 s).
##  2. Wood W1/W3 multi-hit durability & physical tilt/displacement before splintering.
##  3. Stone / waveBlock heavy multi-hit (survives light touch & single solid hit, crumbles on strong follow-up).
##  4. Rubber material bounces projectiles without shattering (and resists blast shatter).
##  5. Gold relic 2-hit destruction & TargetRegistry bookkeeping.
##  6. TNT detonation & staggered chain reaction on SmashArena.
##  7. 24 handcrafted levels metadata parity + procedural determinism (Lv 168 & Lv 500000).
##  8. 180-tick (3.0 s) zero-input stability across all 24 handcrafted levels + 3 procedural levels
##     (25, 168, 500000): 0 targets destroyed, 0 pieces falling off, max piece displacement < 0.05 m.
## Clean teardown guarantees 0 ObjectDB leaks at exit.

var _passed: int = 0
var _failed: int = 0


func _assert(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("PASS: %s" % label)
	else:
		_failed += 1
		printerr("FAIL: %s" % label)


func _initialize() -> void:
	call_deferred("_run_all")


func _make_static_deck(parent: Node3D, w: float = 6.0, d: float = 14.0, y_top: float = 0.0) -> StaticBody3D:
	var deck := StaticBody3D.new()
	var h := 0.24
	deck.position = Vector3(0.0, y_top - h * 0.5, 0.0)
	deck.collision_layer = 1
	deck.collision_mask = 2 | 4
	var pm := PhysicsMaterial.new()
	pm.friction = 0.68
	pm.bounce = 0.12
	deck.physics_material_override = pm
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(w, h, d)
	col.shape = box
	deck.add_child(col)
	parent.add_child(deck)
	return deck


func _spawn_test_piece(parent: Node3D, data: Dictionary) -> DestructiblePiece:
	var piece := DestructiblePiece.new()
	var kind := str(data.get("kind", "can"))
	var w := float(data.get("w", 0.52))
	var h := float(data.get("h", 0.56))
	var d := float(data.get("d", 0.52))
	var shape: Shape3D
	if kind in ["can", "coneCan", "jarRound", "jarTall", "jarWide", "jamJar", "tntBarrel"]:
		var cs := CylinderShape3D.new()
		cs.radius = maxf(w, d) * 0.48
		cs.height = h
		shape = cs
	else:
		var bs := BoxShape3D.new()
		bs.size = Vector3(w, h, d)
		shape = bs
	var vis := Node3D.new()
	piece.setup(data, vis, shape, PhysicsMaterial.new())
	var pos := Vector3(float(data.get("x", 0.0)), float(data.get("y", h * 0.5 + 0.0015)), float(data.get("z", 0.0)))
	piece.position = pos
	piece.initial_pos = pos
	parent.add_child(piece)
	return piece


func _spawn_test_ball(parent: Node3D, pos: Vector3, vel: Vector3, radius: float = 0.21, p_mass: float = 1.85, dmg: int = 1, special: String = "") -> ProjectileBall:
	var ball := ProjectileBall.new()
	ball.setup(radius, p_mass, dmg, Color(0.15, 0.5, 0.95), "royal_blue", special)
	ball.position = pos
	ball.linear_velocity = vel
	ball.gravity_scale = 0.0
	parent.add_child(ball)
	return ball


func _run_all() -> void:
	print("=== EGYSMASH MATERIALS & LEVELS PARITY TEST SUITE ===")

	var created_autoloads: Array[Node] = []
	var gs: Node = root.get_node_or_null("GameState")
	if gs == null:
		var gs_script := load("res://scripts/autoload/game_state.gd") as GDScript
		if gs_script != null:
			gs = gs_script.new()
			gs.name = "GameState"
			root.add_child(gs)
			created_autoloads.append(gs)

	await _test_glass_shatter_and_no_floating()
	await _test_wood_w1_w3_multihit_and_tilt()
	await _test_stone_waveblock_heavy_multihit()
	await _test_rubber_bounce_no_shatter()
	await _test_gold_relic_destruction()
	await _test_tnt_detonation_and_chain()
	await _test_handcrafted_metadata_and_procedural_determinism()
	await _test_all_levels_stability()

	for n: Node in created_autoloads:
		if is_instance_valid(n):
			n.queue_free()
	await process_frame
	await process_frame

	print("=== SUMMARY: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


# ==================== 1. GLASS SHATTER & NO FLOATING PIECES ====================

func _test_glass_shatter_and_no_floating() -> void:
	var sandbox := Node3D.new()
	root.add_child(sandbox)
	_make_static_deck(sandbox)

	var lower := _spawn_test_piece(sandbox, {
		"id": "t_jar_lo", "kind": "jamJar", "color": "purple",
		"x": 0.0, "y": 0.2915, "z": 0.0, "w": 0.49, "h": 0.58, "d": 0.49, "hp": 1,
	})
	var upper := _spawn_test_piece(sandbox, {
		"id": "t_jar_hi", "kind": "jarRound", "color": "yellow",
		"x": 0.0, "y": 0.883, "z": 0.0, "w": 0.60, "h": 0.60, "d": 0.60, "hp": 1,
	})
	var state := {"lower_reason": ""}
	lower.piece_destroyed.connect(func(_p: DestructiblePiece, r: String) -> void:
		state["lower_reason"] = r
	)

	await process_frame
	for _i in range(4):
		await physics_frame
	var start_upper_y := upper.global_position.y
	var started_asleep := lower.sleeping and upper.sleeping

	# Fire cannonball into the lower jar
	var ball := _spawn_test_ball(sandbox, Vector3(0.0, 0.30, 1.35), Vector3(0.0, 0.0, -14.0))
	var upper_woke := false
	var max_drop := 0.0
	for _f in range(60):
		await physics_frame
		if is_instance_valid(upper) and not upper.destroyed:
			if not upper.sleeping:
				upper_woke = true
			var drop := start_upper_y - upper.global_position.y
			if drop > max_drop:
				max_drop = drop
		else:
			upper_woke = true
			max_drop = maxf(max_drop, 0.58)
	if is_instance_valid(ball):
		ball.force_expire()

	var lower_reason: String = str(state["lower_reason"])
	_assert(started_asleep, "Stacked glass jars start cleanly asleep before impact")
	_assert(lower_reason == "shatter", "Glass jar shatters instantly on cannonball contact (reason='%s')" % lower_reason)
	_assert(upper_woke and max_drop > 0.20,
		"No floating pieces: upper jar wakes (%s) and drops %.3f m (> 0.20 m) within 1.0 s" % [str(upper_woke), max_drop])

	sandbox.queue_free()
	await process_frame


# ==================== 2. WOOD W1/W3 MULTI-HIT & PHYSICAL TILT ====================

func _test_wood_w1_w3_multihit_and_tilt() -> void:
	var sandbox := Node3D.new()
	root.add_child(sandbox)
	_make_static_deck(sandbox, 6.0, 14.0, 0.0)

	# W1 honey-oak crate (hp=2)
	var w1 := _spawn_test_piece(sandbox, {
		"id": "t_w1", "kind": "woodBox", "variant": "w1", "color": "wood",
		"x": -1.2, "y": 0.2715, "z": 0.0, "w": 0.54, "h": 0.54, "d": 0.54, "hp": 2, "mass": 1.85,
	})
	# W3 maple-bronze crate (hp=3)
	var w3 := _spawn_test_piece(sandbox, {
		"id": "t_w3", "kind": "woodBox", "variant": "w3", "color": "wood",
		"x": 1.2, "y": 0.2715, "z": 0.0, "w": 0.54, "h": 0.54, "d": 0.54, "hp": 3, "mass": 2.40,
	})
	var state := {"w1_reason": "", "w3_reason": ""}
	w1.piece_destroyed.connect(func(_p: DestructiblePiece, r: String) -> void: state["w1_reason"] = r)
	w3.piece_destroyed.connect(func(_p: DestructiblePiece, r: String) -> void: state["w3_reason"] = r)

	await process_frame
	for _i in range(3):
		await physics_frame

	# Hit 1 on W1 (aimed slightly high to create physical tilt + knockback)
	var w1_start := w1.global_position
	var b1 := _spawn_test_ball(sandbox, Vector3(-1.2, 0.42, 1.35), Vector3(0.0, 0.0, -14.0))
	for _f in range(18):
		await physics_frame
	if is_instance_valid(b1):
		b1.force_expire()
	var w1_survived_hit1 := is_instance_valid(w1) and not w1.destroyed and w1.hp == 1
	var w1_moved := false
	if is_instance_valid(w1) and not w1.destroyed:
		var disp := w1.global_position.distance_to(w1_start)
		var tilt := acos(clampf(w1.global_transform.basis.y.normalized().dot(Vector3.UP), -1.0, 1.0))
		w1_moved = disp > 0.05 or tilt > 0.03
	_assert(w1_survived_hit1 and w1_moved,
		"Wood W1 (hp=2) survives 1st hit (hp->1) and physically shifts/tilts")

	# Wait past CHIP_COOLDOWN and let W1 finish sliding, then deliver strong 2nd hit on W1
	if is_instance_valid(w1) and not w1.destroyed:
		for _f in range(36):
			await physics_frame
		if is_instance_valid(w1) and not w1.destroyed:
			var p1 := w1.global_position
			var b2 := _spawn_test_ball(sandbox, p1 + Vector3(0.0, 0.0, 1.2), Vector3(0.0, 0.0, -18.0))
			for _f in range(18):
				await physics_frame
			if is_instance_valid(b2):
				b2.force_expire()
	var w1_reason: String = str(state["w1_reason"])
	_assert(w1_reason == "splinter", "Wood W1 splinters on strong 2nd hit (reason='%s')" % w1_reason)

	# Brace W3 with a rear anchor wall (like a fortress pillar) so all 3 shots test pure 3-HP durability
	var w3_wall := StaticBody3D.new()
	w3_wall.position = Vector3(1.2, 0.4, -0.52)
	w3_wall.collision_layer = 8
	var w3_col := CollisionShape3D.new()
	var w3_box := BoxShape3D.new()
	w3_box.size = Vector3(1.2, 1.2, 0.2)
	w3_col.shape = w3_box
	w3_wall.add_child(w3_col)
	sandbox.add_child(w3_wall)

	# W3 requires 3 hits (chips 3->2->1, then splinters on 3rd strong hit)
	var w3_hp_after_1 := -1
	var w3_hp_after_2 := -1
	for shot in range(3):
		if not is_instance_valid(w3) or w3.destroyed:
			break
		var pos3 := w3.global_position
		var bw := _spawn_test_ball(sandbox, pos3 + Vector3(0.0, 0.0, 1.15), Vector3(0.0, 0.0, -16.5))
		for _f in range(18):
			await physics_frame
		if is_instance_valid(bw):
			bw.force_expire()
		if shot == 0 and is_instance_valid(w3) and not w3.destroyed:
			w3_hp_after_1 = w3.hp
		elif shot == 1 and is_instance_valid(w3) and not w3.destroyed:
			w3_hp_after_2 = w3.hp
	var w3_reason: String = str(state["w3_reason"])
	_assert(w3_hp_after_1 == 2 and w3_hp_after_2 == 1 and w3_reason == "splinter",
		"Wood W3 (hp=3) takes 3 solid hits to splinter (hp: 3->%d->%d, reason='%s')" % [w3_hp_after_1, w3_hp_after_2, w3_reason])

	sandbox.queue_free()
	await process_frame


# ==================== 3. STONE / WAVEBLOCK HEAVY MULTI-HIT ====================

func _test_stone_waveblock_heavy_multihit() -> void:
	var sandbox := Node3D.new()
	root.add_child(sandbox)
	_make_static_deck(sandbox, 6.0, 14.0, 0.0)

	var stone_wall := StaticBody3D.new()
	stone_wall.position = Vector3(0.0, 0.4, -0.55)
	stone_wall.collision_layer = 8
	var sc := CollisionShape3D.new()
	var sb := BoxShape3D.new()
	sb.size = Vector3(1.6, 1.2, 0.2)
	sc.shape = sb
	stone_wall.add_child(sc)
	sandbox.add_child(stone_wall)

	var stone := _spawn_test_piece(sandbox, {
		"id": "t_stone", "kind": "waveBlock", "color": "sky",
		"x": 0.0, "y": 0.2915, "z": 0.0, "w": 0.58, "h": 0.58, "d": 0.58, "hp": 2, "mass": 2.35,
	})
	var state := {"reason": ""}
	stone.piece_destroyed.connect(func(_p: DestructiblePiece, r: String) -> void: state["reason"] = r)
	await process_frame
	for _i in range(3):
		await physics_frame

	# Light touch (< 4.8 m/s): must NOT lose HP or explode
	var b_light := _spawn_test_ball(sandbox, Vector3(0.0, 0.30, 0.72), Vector3(0.0, 0.0, -2.6))
	for _f in range(18):
		await physics_frame
	if is_instance_valid(b_light):
		b_light.force_expire()
	var survived_light := is_instance_valid(stone) and not stone.destroyed and stone.hp == 2
	_assert(survived_light, "Stone waveBlock ignores light touch without losing HP or exploding (hp=%d)" % (stone.hp if is_instance_valid(stone) else -1))

	# Hit 1 (solid 14.5 m/s): chips 2->1, stays intact
	var b_hit1 := _spawn_test_ball(sandbox, stone.global_position + Vector3(0.0, 0.0, 1.20), Vector3(0.0, 0.0, -14.5))
	for _f in range(18):
		await physics_frame
	if is_instance_valid(b_hit1):
		b_hit1.force_expire()
	var chipped_1 := is_instance_valid(stone) and not stone.destroyed and stone.hp == 1
	_assert(chipped_1, "Stone waveBlock survives 1st solid hit with 1 HP remaining")

	# Hit 2 (strong 16.5 m/s): crumbles
	if is_instance_valid(stone) and not stone.destroyed:
		var b_hit2 := _spawn_test_ball(sandbox, stone.global_position + Vector3(0.0, 0.0, 1.20), Vector3(0.0, 0.0, -16.5))
		for _f in range(18):
			await physics_frame
		if is_instance_valid(b_hit2):
			b_hit2.force_expire()
	var stone_reason: String = str(state["reason"])
	_assert(stone_reason == "crumble", "Stone waveBlock crumbles on strong 2nd hit (reason='%s')" % stone_reason)

	sandbox.queue_free()
	await process_frame


# ==================== 4. RUBBER BOUNCES WITHOUT SHATTERING ====================

func _test_rubber_bounce_no_shatter() -> void:
	var sandbox := Node3D.new()
	root.add_child(sandbox)
	_make_static_deck(sandbox, 6.0, 6.0, 0.0)

	# Heavy backstop behind rubber so ball cleanly rebounds off rubber's elastic face
	var wall := StaticBody3D.new()
	wall.position = Vector3(0.0, 0.4, -0.60)
	wall.collision_layer = 8
	var wcol := CollisionShape3D.new()
	var wbox := BoxShape3D.new()
	wbox.size = Vector3(2.0, 1.2, 0.2)
	wcol.shape = wbox
	wall.add_child(wcol)
	sandbox.add_child(wall)

	var rubber := _spawn_test_piece(sandbox, {
		"id": "t_rubber", "kind": "rubberBlock", "color": "pink",
		"x": 0.0, "y": 0.3015, "z": -0.15, "w": 0.60, "h": 0.60, "d": 0.60, "hp": 1, "mass": 3.0,
	})
	var state := {"impacted": false}
	rubber.piece_impacted.connect(func(_p: DestructiblePiece, _int: float) -> void: state["impacted"] = true)
	await process_frame
	for _i in range(3):
		await physics_frame

	var b := _spawn_test_ball(sandbox, Vector3(0.0, 0.30, 1.25), Vector3(0.0, 0.0, -16.0))
	var rebounded := false
	for _f in range(25):
		await physics_frame
		if is_instance_valid(b) and b.linear_velocity.z > 2.5:
			rebounded = true
	if is_instance_valid(b):
		b.force_expire()

	var survived_hit := is_instance_valid(rubber) and not rubber.destroyed
	if survived_hit:
		rubber.apply_damage(1, "blast")
	var survived_blast := is_instance_valid(rubber) and not rubber.destroyed
	var impacted: bool = bool(state["impacted"])

	_assert(rubber.material_class == "rubber" and rubber.physics_material_override.bounce >= 0.70,
		"Rubber piece configures bouncy physics material (bounce=%.2f)" % rubber.physics_material_override.bounce)
	_assert(impacted and rebounded and survived_hit and survived_blast,
		"Rubber bounces cannonball (rebound=%s, impacted=%s) without shattering on impact or blast" % [str(rebounded), str(impacted)])

	sandbox.queue_free()
	await process_frame


# ==================== 5. GOLD RELIC DESTRUCTION ====================

func _test_gold_relic_destruction() -> void:
	var sandbox := Node3D.new()
	root.add_child(sandbox)
	_make_static_deck(sandbox, 6.0, 14.0, 0.0)

	var gold_wall := StaticBody3D.new()
	gold_wall.position = Vector3(0.0, 0.4, -0.50)
	gold_wall.collision_layer = 8
	var gc := CollisionShape3D.new()
	var gb := BoxShape3D.new()
	gb.size = Vector3(1.6, 1.2, 0.2)
	gc.shape = gb
	gold_wall.add_child(gc)
	sandbox.add_child(gold_wall)

	var reg := TargetRegistry.new()
	var gold := _spawn_test_piece(sandbox, {
		"id": "t_gold", "kind": "goldTarget", "color": "yellow",
		"x": 0.0, "y": 0.2615, "z": 0.0, "w": 0.52, "h": 0.52, "d": 0.52, "hp": 2, "bonusCoins": 15,
	})
	var expected_bonus := gold.bonus_coins
	reg.register_target(gold.piece_id, gold.kind, gold.is_target)
	var state := {"reason": ""}
	gold.piece_destroyed.connect(func(p: DestructiblePiece, r: String) -> void:
		state["reason"] = r
		reg.mark_destroyed(p.piece_id)
	)
	await process_frame
	for _i in range(3):
		await physics_frame

	# Hit 1 chips 2->1
	var b1 := _spawn_test_ball(sandbox, Vector3(0.0, 0.28, 1.15), Vector3(0.0, 0.0, -13.5))
	for _f in range(18):
		await physics_frame
	if is_instance_valid(b1):
		b1.force_expire()
	var after_hit1_ok := is_instance_valid(gold) and not gold.destroyed and gold.hp == 1 and reg.get_remaining_count() == 1

	# Hit 2 breaks gold relic & clears target
	if is_instance_valid(gold) and not gold.destroyed:
		var b2 := _spawn_test_ball(sandbox, gold.global_position + Vector3(0.0, 0.0, 1.15), Vector3(0.0, 0.0, -14.5))
		for _f in range(18):
			await physics_frame
		if is_instance_valid(b2):
			b2.force_expire()
	var gold_reason: String = str(state["reason"])
	_assert(after_hit1_ok and gold_reason == "ball_gold" and expected_bonus == 15 and reg.get_remaining_count() == 0,
		"Gold relic chips on hit 1, breaks on hit 2 (reason='%s', bonus=%d, remaining=%d)" % [gold_reason, expected_bonus, reg.get_remaining_count()])

	sandbox.queue_free()
	await process_frame


# ==================== 6. TNT DETONATION & CHAIN REACTION ====================

func _test_tnt_detonation_and_chain() -> void:
	var arena_ps := load("res://scenes/SmashArena.tscn") as PackedScene
	var arena := arena_ps.instantiate() as Node3D
	root.add_child(arena)
	await process_frame

	# Part A: Live Lv11 center TNT detonation shatters flanking jars & clears targets
	arena.call("load_level", 11)
	await process_frame
	var tnt_lv11: DestructiblePiece = null
	for pv in (arena._active_pieces as Array):
		var p := pv as DestructiblePiece
		if p != null and p.kind == "tntBarrel":
			tnt_lv11 = p
			break
	var init_rem: int = int(arena.registry.call("get_remaining_count"))
	var lv11_state := {"detonated": false}
	if tnt_lv11 != null:
		tnt_lv11.tnt_detonated.connect(func(_p: DestructiblePiece, _o: Vector3, _r: float) -> void:
			lv11_state["detonated"] = true
		)
		var b_tnt := _spawn_test_ball(arena._projectiles_root, tnt_lv11.global_position + Vector3(0.0, 0.0, 1.25), Vector3(0.0, 0.0, -14.0))
		for _f in range(36):
			await physics_frame
		if is_instance_valid(b_tnt):
			b_tnt.force_expire()
	var after_rem: int = int(arena.registry.call("get_remaining_count"))
	_assert(bool(lv11_state["detonated"]) and after_rem < init_rem,
		"Lv11 TNT detonates on ball impact and destroys nearby targets (%d -> %d)" % [init_rem, after_rem])

	# Part B: Staggered 2-barrel TNT chain reaction through SmashArena._trigger_radial_blast
	arena.call("_clear_level")
	await process_frame
	_make_static_deck(arena._level_root, 5.0, 2.0, 0.0)
	var tnt_a := _spawn_test_piece(arena._level_root, {
		"id": "chain_a", "kind": "tntBarrel", "color": "red",
		"x": -0.42, "y": 0.2815, "z": 0.0, "w": 0.50, "h": 0.56, "d": 0.50, "hp": 1, "blastRadius": 1.35, "isTarget": false,
	})
	var tnt_b := _spawn_test_piece(arena._level_root, {
		"id": "chain_b", "kind": "tntBarrel", "color": "red",
		"x": 0.42, "y": 0.2815, "z": 0.0, "w": 0.50, "h": 0.56, "d": 0.50, "hp": 1, "blastRadius": 1.35, "isTarget": false,
	})
	var chain_state := {"a": false, "b": false}
	tnt_a.piece_destroyed.connect(func(_p: DestructiblePiece, _r: String) -> void: chain_state["a"] = true)
	tnt_b.piece_destroyed.connect(func(_p: DestructiblePiece, _r: String) -> void: chain_state["b"] = true)
	tnt_a.piece_destroyed.connect(arena._on_piece_destroyed)
	tnt_b.piece_destroyed.connect(arena._on_piece_destroyed)
	tnt_a.tnt_detonated.connect(arena._on_tnt_detonated)
	tnt_b.tnt_detonated.connect(arena._on_tnt_detonated)
	(arena._active_pieces as Array).append(tnt_a)
	(arena._active_pieces as Array).append(tnt_b)
	await process_frame
	for _i in range(3):
		await physics_frame

	var b_chain := _spawn_test_ball(arena._projectiles_root, Vector3(-0.42, 0.28, 1.2), Vector3(0.0, 0.0, -14.0))
	for _f in range(45):
		await physics_frame
	if is_instance_valid(b_chain):
		b_chain.force_expire()
	_assert(bool(chain_state["a"]) and bool(chain_state["b"]),
		"TNT blast triggers staggered chain detonation of adjacent TNT barrel (A=%s, B=%s)" % [
			str(chain_state["a"]), str(chain_state["b"])
		])

	arena.call("_clear_level")
	arena.queue_free()
	await process_frame


# ==================== 7. METADATA PARITY & PROCEDURAL DETERMINISM ====================

func _test_handcrafted_metadata_and_procedural_determinism() -> void:
	var hc_count := LevelLoader.get_handcrafted_count()
	_assert(hc_count == 24, "Handcrafted catalog contains all 24 levels (count=%d)" % hc_count)

	var seen_biomes: Dictionary = {}
	var seen_archetypes: Dictionary = {}
	var seen_diffs: Dictionary = {}
	var unlocks: Dictionary = {}
	for lv in range(1, 25):
		var d: Dictionary = LevelLoader.get_level(lv)
		seen_biomes[str(d.get("env", ""))] = true
		seen_archetypes[str(d.get("archetype", ""))] = true
		seen_diffs[str(d.get("difficulty", ""))] = true
		if d.get("unlockItem", null) != null:
			unlocks[lv] = str(d["unlockItem"])

	var all_biomes := (
		seen_biomes.has("oasis") and seen_biomes.has("lagoon") and seen_biomes.has("beach")
		and seen_biomes.has("alpine") and seen_biomes.has("waterfall")
	)
	var req_archetypes := [
		"twin_islands", "seesaw_lever", "alpine_cathedral", "moving_raft", "shield_vault",
		"three_islands", "tnt_domino", "ferry_crossing", "skybridge", "staircase",
		"hourglass", "twin_colonnade", "counter_islands", "boss_fortress",
	]
	var all_arch := true
	for a: String in req_archetypes:
		if not seen_archetypes.has(a):
			all_arch = false
	var unlocks_ok: bool = str(unlocks.get(4, "")) == "colorBox" and str(unlocks.get(6, "")) == "woodBox" and str(unlocks.get(8, "")) == "jamJar"
	var diffs_ok := seen_diffs.has("normal") and seen_diffs.has("hard") and seen_diffs.has("super_hard")
	_assert(all_biomes and all_arch and unlocks_ok and diffs_ok,
		"All 24 handcrafted levels cover 5 biomes, 14 signature archetypes, difficulty curve & unlock triggers (4/6/8)")

	# Procedural determinism for Lv 25, Lv 168, Lv 500000
	var p168_a := LevelLoader.get_level(168)
	var p168_b := LevelLoader.get_level(168)
	var p500k_a := LevelLoader.get_level(500000)
	var p500k_b := LevelLoader.get_level(500000)
	var det_168 := JSON.stringify(p168_a) == JSON.stringify(p168_b)
	var det_500k := JSON.stringify(p500k_a) == JSON.stringify(p500k_b)
	var valid_168 := (
		bool(p168_a.get("procedural", false))
		and (p168_a.get("tables", []) as Array).size() >= 1
		and int(p168_a.get("targetCount", 0)) > 0
		and (p168_a.get("pieces", []) as Array).size() >= int(p168_a.get("targetCount", 0))
	)
	var valid_500k := (
		bool(p500k_a.get("procedural", false))
		and str(p500k_a.get("archetype", "")) == "boss_fortress"
		and (p500k_a.get("tables", []) as Array).size() >= 1
		and int(p500k_a.get("targetCount", 0)) > 0
		and (p500k_a.get("shields", []) as Array).size() == 2
	)
	_assert(det_168 and valid_168 and det_500k and valid_500k,
		"Procedural generator is deterministic & valid for Lv168 (%s, tgt=%d) and Lv500000 (%s, tgt=%d)" % [
			str(p168_a.get("archetype", "")), int(p168_a.get("targetCount", 0)),
			str(p500k_a.get("archetype", "")), int(p500k_a.get("targetCount", 0)),
		])

	# Verify T3 & T6 multi-tier tables appear in procedural classic_tier archetype (Lv35=t6, Lv46=t3)
	var p35 := LevelLoader.get_level(35)
	var p46 := LevelLoader.get_level(46)
	var t6_ok := str(((p35["tables"] as Array)[0] as Dictionary).get("model", "")) == "t6"
	var t3_ok := str(((p46["tables"] as Array)[0] as Dictionary).get("model", "")) == "t3"
	_assert(t6_ok and t3_ok, "Procedural classic_tier archetype covers both T6 (Lv35) and T3 (Lv46) tables")


# ==================== 8. ALL 24 HANDCRAFTED + 3 PROCEDURAL STABILITY (180 TICKS) ====================

func _test_all_levels_stability() -> void:
	var arena_ps := load("res://scenes/SmashArena.tscn") as PackedScene
	var arena := arena_ps.instantiate() as Node3D
	root.add_child(arena)
	await process_frame

	var levels: Array[int] = []
	for i in range(1, 25):
		levels.append(i)
	levels.append_array([25, 168, 500000])

	var unstable_levels: Array[String] = []
	var max_overall_disp: float = 0.0
	for lv: int in levels:
		# Flush previous level nodes cleanly before spawning the next level
		arena.call("_clear_level")
		await process_frame
		arena.call("load_level", lv)
		await process_frame
		await physics_frame

		var init_targets: int = int(arena.registry.call("get_total_count"))
		var init_pieces: int = (arena._active_pieces as Array).size()
		var start_pos: Dictionary = {}
		var start_surf_pos: Dictionary = {}
		for pv in (arena._active_pieces as Array):
			var p := pv as DestructiblePiece
			start_pos[p.get_instance_id()] = p.global_position
		for mv in (arena._moving_bodies as Array):
			var m: Dictionary = mv
			if bool(m.get("is_surface", false)):
				var b := m["body"] as Node3D
				start_surf_pos[b.get_instance_id()] = b.global_position

		for _f in range(180):
			await physics_frame

		var end_targets: int = int(arena.registry.call("get_remaining_count"))
		var end_pieces: int = (arena._active_pieces as Array).size()
		var max_disp: float = 0.0
		var worst_id: String = ""
		var has_moving_surf := start_surf_pos.size() > 0

		for pv in (arena._active_pieces as Array):
			var p := pv as DestructiblePiece
			if p == null or not is_instance_valid(p) or p.destroyed:
				continue
			var sp: Vector3 = start_pos.get(p.get_instance_id(), p.global_position) as Vector3
			var disp: float = p.global_position.distance_to(sp)
			if has_moving_surf:
				for mv in (arena._moving_bodies as Array):
					var m: Dictionary = mv
					if not bool(m.get("is_surface", false)):
						continue
					var b := m["body"] as Node3D
					var b_start: Vector3 = start_surf_pos.get(b.get_instance_id(), b.global_position) as Vector3
					var b_delta: Vector3 = b.global_position - b_start
					var hw: float = float(m.get("half_w", 1.5)) + 0.25
					if absf(sp.x - b_start.x) <= hw and sp.y >= b_start.y:
						disp = (p.global_position - b_delta).distance_to(sp)
						break
			if disp > max_disp:
				max_disp = disp
				worst_id = p.piece_id

		if max_disp > max_overall_disp:
			max_overall_disp = max_disp
		var ok := init_targets > 0 and end_targets == init_targets and end_pieces == init_pieces and max_disp < 0.05
		if not ok:
			unstable_levels.append("lv%d(tgt=%d/%d,pcs=%d/%d,disp=%.4f,%s)" % [
				lv, end_targets, init_targets, end_pieces, init_pieces, max_disp, worst_id
			])
		print("  STABILITY Lv %6d: %s | tgt=%d/%d pcs=%d/%d max_disp=%.4fm" % [
			lv, "OK" if ok else "FAIL", end_targets, init_targets, end_pieces, init_pieces, max_disp
		])

	_assert(unstable_levels.is_empty(),
		"All 24 handcrafted + 3 procedural levels (25, 168, 500000) stable over 180 ticks (max_disp=%.4fm < 0.05m, failures=%s)" % [
			max_overall_disp, str(unstable_levels)
		])

	arena.call("_clear_level")
	arena.queue_free()
	await process_frame
