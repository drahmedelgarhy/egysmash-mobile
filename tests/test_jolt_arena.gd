extends SceneTree
## Automated Headless Godot 4.8 + JoltPhysics Verification Suite for EGYSMASH.

var _passed := 0
var _failed := 0


func _assert(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("PASS: %s" % label)
	else:
		_failed += 1
		printerr("FAIL: %s" % label)


func _initialize() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	print("=== EGYSMASH GODOT 4.8 + JOLT PHYSICS TEST SUITE ===")

	# 1. Verify Jolt Physics engine setting
	var phys_engine := str(ProjectSettings.get_setting("physics/3d/physics_engine", ""))
	_assert(phys_engine == "Jolt Physics", "Physics engine configured as Jolt Physics (got: %s)" % phys_engine)

	# 2. Verify all 24 handcrafted + procedural Lv 168 levels load cleanly with unique IDs
	var hc_count := LevelLoader.get_handcrafted_count()
	_assert(hc_count == 24, "LevelLoader loads all 24 handcrafted levels (got: %d)" % hc_count)
	var all_ids_ok := true
	for lid in range(1, 25):
		var lv := LevelLoader.get_level(lid)
		var seen := {}
		var targets := 0
		for p in lv.get("pieces", []):
			var pid := str(p.get("id", ""))
			if pid.is_empty() or seen.has(pid):
				all_ids_ok = false
			seen[pid] = true
			if bool(p.get("isTarget", false)):
				targets += 1
		if targets <= 0 or int(lv.get("balls", 0)) < 10:
			all_ids_ok = false
	var lv168 := LevelLoader.get_level(168)
	_assert(all_ids_ok and int(lv168.get("id", 0)) == 168 and (lv168.get("pieces", []) as Array).size() > 0,
		"All 24 handcrafted levels + procedural Lv 168 have unique IDs and valid target/ball counts")

	# 3. Authoritative TargetRegistry invariants
	var reg := TargetRegistry.new()
	_assert(reg.register_target("t1", "can", true), "Registry accepts unique target t1")
	_assert(reg.register_target("t2", "jarRound", true), "Registry accepts unique target t2")
	_assert(not reg.register_target("tnt1", "tntBarrel", false), "Registry excludes non-target TNT")
	_assert(reg.get_remaining_count() == 2, "Registry count is 2")
	_assert(reg.mark_destroyed("t1") and not reg.mark_destroyed("t1"), "Registry blocks duplicate destroy")
	reg.begin_pending_event()
	_assert(reg.mark_destroyed("t2") and not reg.can_declare_victory(), "Registry blocks victory while pending event active")
	reg.end_pending_event()
	_assert(reg.claim_victory() and not reg.claim_victory(), "Registry claims victory atomically once")

	# 4. Real JoltPhysics CCD Anti-Tunneling Test (34.5 m/s ball vs 0.24m thin shield)
	var ccd_root := Node3D.new()
	root.add_child(ccd_root)

	var shield := StaticBody3D.new()
	shield.position = Vector3(0.0, 1.0, 0.8)
	shield.collision_layer = 8
	shield.collision_mask = 4
	var shield_pmat := PhysicsMaterial.new()
	shield_pmat.bounce = 0.65
	shield.physics_material_override = shield_pmat
	var scol := CollisionShape3D.new()
	var sbox := BoxShape3D.new()
	sbox.size = Vector3(2.0, 2.0, 0.24)
	scol.shape = sbox
	shield.add_child(scol)
	ccd_root.add_child(shield)

	var ball := ProjectileBall.new()
	ball.setup(0.215, 2.2, 1, Color.BLUE)
	ball.gravity_scale = 0.0
	ball.position = Vector3(0.0, 1.0, 6.0)
	ball.linear_velocity = Vector3(0.0, 0.0, -34.5)
	ccd_root.add_child(ball)

	var min_z := 999.0
	var max_vz_after := -999.0
	for _i in range(30):
		await physics_frame
		if is_instance_valid(ball):
			min_z = minf(min_z, ball.global_position.z)
			if min_z < 1.5:
				max_vz_after = maxf(max_vz_after, ball.linear_velocity.z)
	_assert(min_z > 0.80 and max_vz_after > 2.0,
		"Jolt CCD anti-tunneling at 34.5 m/s vs 0.24m shield: min_z=%.3f, rebound_vz=+%.2f" % [min_z, max_vz_after])
	ccd_root.queue_free()
	await physics_frame

	# 5. Live SmashArena Level 1 + Level 15 resting stability & continuous multi-shot
	var arena := SmashArena.new()
	root.add_child(arena)
	await physics_frame
	arena.load_level(1)
	var lv1_initial := arena.registry.get_remaining_count()
	for _i in range(45):
		await physics_frame
	_assert(arena.registry.get_remaining_count() == lv1_initial and lv1_initial == 14,
		"Level 1 rests stably on JoltPhysics for 45 ticks (targets=%d/14)" % arena.registry.get_remaining_count())

	# Fire 2 consecutive shots in rapid succession (continuous free-fire!)
	var b1 := arena.fire_at(Vector3(-0.5, 0.6, 0.0))
	for _i in range(13): # ~0.21s > FIRE_COOLDOWN (0.18s)
		await physics_frame
	var b2 := arena.fire_at(Vector3(0.5, 0.6, 0.0))
	_assert(b1 != null and b2 != null and arena.active_projectiles >= 2,
		"Continuous free-fire launches multiple simultaneous projectiles (active=%d)" % arena.active_projectiles)

	# Level 15 resting stability
	arena.load_level(15)
	var lv15_initial := arena.registry.get_remaining_count()
	for _i in range(45):
		await physics_frame
	_assert(arena.registry.get_remaining_count() == lv15_initial and lv15_initial == 8,
		"Level 15 (moving bronze shield + TNT) rests stably (targets=%d/8)" % arena.registry.get_remaining_count())

	# 6. GameState duplicate reward protection & Localization AR/EN
	var gs: Node = root.get_node_or_null("GameState")
	if gs == null:
		gs = (load("res://scripts/autoload/game_state.gd") as GDScript).new()
		gs.name = "GameState"
		root.add_child(gs)
	var loc: Node = root.get_node_or_null("Localization")
	if loc == null:
		loc = (load("res://scripts/autoload/localization.gd") as GDScript).new()
		loc.name = "Localization"
		root.add_child(loc)
	var r1: Dictionary = gs.call("record_level_victory", 1, "test_run_dup", 3, 10)
	var r2: Dictionary = gs.call("record_level_victory", 1, "test_run_dup", 3, 10)
	_assert(not bool(r1.get("duplicate", true)) and bool(r2.get("duplicate", false)),
		"GameState prevents duplicate victory rewards for same run_id")
	loc.call("apply_language", "en")
	var en_lbl: String = loc.call("tr_key", "well_done")
	loc.call("apply_language", "ar")
	var ar_lbl: String = loc.call("tr_key", "well_done")
	_assert(en_lbl == "WELL DONE!" and ar_lbl == "أحسنت!", "Localization switches cleanly between AR and EN")

	print("=== SUMMARY: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
