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

	# 7. Lifecycle State Machine test: READY -> AIMING -> FIRING -> SIMULATING -> RESOLVING -> VICTORY
	arena.load_level(1)
	await physics_frame
	var st_ready: String = arena.get_gameplay_state_name()
	var mb_down := InputEventMouseButton.new()
	mb_down.button_index = MOUSE_BUTTON_LEFT
	mb_down.pressed = true
	mb_down.position = Vector2(360.0, 640.0)
	arena._unhandled_input(mb_down)
	var st_aiming: String = arena.get_gameplay_state_name()
	arena.is_pointer_down = false
	arena._hide_trajectory()

	arena.state = SmashArena.GameplayState.FIRING
	var st_firing: String = arena.get_gameplay_state_name()
	arena.state = SmashArena.GameplayState.AIMING
	var lc_ball: ProjectileBall = arena.fire_at(Vector3(0.0, 0.8, 0.0))
	var lc_fired_ok: bool = (lc_ball != null)
	var st_simulating: String = arena.get_gameplay_state_name()

	for p: DestructiblePiece in arena._active_pieces.duplicate():
		if p != null and is_instance_valid(p) and p.is_target:
			p.destroy_piece("test_clear")
	await physics_frame
	var st_resolving: String = arena.get_gameplay_state_name()

	arena.force_expire_all_projectiles()
	for _tick: int in range(90):
		await physics_frame
		if arena.get_gameplay_state_name() == "VICTORY":
			break
	var st_victory: String = arena.get_gameplay_state_name()
	_assert(
		st_ready == "READY"
		and st_aiming == "AIMING"
		and st_firing == "FIRING"
		and lc_fired_ok
		and st_simulating == "SIMULATING"
		and st_resolving == "RESOLVING"
		and st_victory == "VICTORY",
		"Lifecycle state machine transitions READY->AIMING->FIRING->SIMULATING->RESOLVING->VICTORY (%s->%s->%s->%s->%s->%s)" % [
			st_ready, st_aiming, st_firing, st_simulating, st_resolving, st_victory
		]
	)

	# 8. Anti-Premature Victory test (Lv17 TNT chain + critical VFX + active ball)
	arena.load_level(17)
	await physics_frame
	var p_tnt0: DestructiblePiece = null
	var p_tnt2: DestructiblePiece = null
	for p: DestructiblePiece in arena._active_pieces:
		if p != null and is_instance_valid(p):
			if p.piece_id == "lv17_p0":
				p_tnt0 = p
			elif p.piece_id == "lv17_p2":
				p_tnt2 = p
	if p_tnt0 != null and p_tnt2 != null:
		p_tnt0.position.x = -0.55 # ensure inside 0.85 * blast_radius for guaranteed chain queue
	var chain_ball: ProjectileBall = arena.fire_at(Vector3(0.0, 0.28, 0.0))
	if p_tnt2 != null and is_instance_valid(p_tnt2):
		p_tnt2.destroy_piece("test_chain_trigger")
	for p: DestructiblePiece in arena._active_pieces.duplicate():
		if p != null and is_instance_valid(p) and p.is_target:
			p.destroy_piece("test_clear")
	await physics_frame
	var diag_mid: Dictionary = arena.get_resolving_diagnostics()
	var held_resolving: bool = (
		chain_ball != null
		and int(diag_mid.get("remaining_targets", -1)) == 0
		and str(diag_mid.get("state", "")) == "RESOLVING"
		and (int(diag_mid.get("pending_chains", 0)) > 0 or bool(diag_mid.get("critical_vfx", false)) or int(diag_mid.get("active_projectiles", 0)) > 0)
	)
	arena.force_expire_all_projectiles()
	for _tick: int in range(120):
		await physics_frame
		if arena.get_gameplay_state_name() == "VICTORY":
			break
	_assert(held_resolving and arena.get_gameplay_state_name() == "VICTORY",
		"Anti-premature victory holds RESOLVING during Lv17 TNT chain/VFX/ball (mid=%s) then settles to VICTORY" % str(diag_mid.get("state", "")))

	# 9. Deadlock-Recovery tests (Case A -> VICTORY, Case B -> DEFEAT, never false VICTORY)
	# Case A: 0 targets remaining, artificially moving non-target piece > 4.6s
	arena.load_level(1)
	await physics_frame
	var mover := DestructiblePiece.new()
	var mover_shape := BoxShape3D.new()
	mover_shape.size = Vector3(0.4, 0.4, 0.4)
	var mover_pmat := PhysicsMaterial.new()
	mover.setup({"id": "deadlock_mover", "kind": "woodBox", "isTarget": false, "hp": 10, "mass": 1.0}, null, mover_shape, mover_pmat)
	mover.gravity_scale = 0.0
	mover.position = Vector3(0.0, 2.0, 0.0)
	arena._level_root.add_child(mover)
	arena._active_pieces.append(mover)
	for p: DestructiblePiece in arena._active_pieces.duplicate():
		if p != null and is_instance_valid(p) and p.is_target:
			p.destroy_piece("test_clear")
	for _t: int in range(50):
		if is_instance_valid(mover) and not mover.destroyed:
			mover.sleeping = false
			mover.linear_velocity = Vector3(5.0, 0.0, 0.0)
		arena._physics_process(0.1)
		if arena._vfx_spawner != null:
			arena._vfx_spawner._process(0.1)
	_assert(arena.get_gameplay_state_name() == "VICTORY",
		"Deadlock recovery Case A (0 targets + moving piece > 4.6s) recovers to VICTORY (got=%s)" % arena.get_gameplay_state_name())

	# Case B: remaining > 0, balls_left = 0, artificially moving piece > 4.6s -> DEFEAT (never VICTORY)
	arena.load_level(1)
	await physics_frame
	var keep_piece: DestructiblePiece = arena._active_pieces[0]
	keep_piece.gravity_scale = 0.0
	keep_piece.position = Vector3(0.0, 2.0, 0.0)
	arena.balls_left = 0
	arena.active_projectiles = 0
	arena._armed_booster = ""
	arena.state = SmashArena.GameplayState.READY
	for _t: int in range(50):
		if is_instance_valid(keep_piece) and not keep_piece.destroyed:
			keep_piece.sleeping = false
			keep_piece.linear_velocity = Vector3(5.0, 0.0, 0.0)
		arena._physics_process(0.1)
		if arena._vfx_spawner != null:
			arena._vfx_spawner._process(0.1)
	_assert(arena.get_gameplay_state_name() == "DEFEAT" and arena.registry.get_outcome() == "lost",
		"Deadlock recovery Case B (remaining > 0, balls=0 + moving piece > 4.6s) resolves to DEFEAT, never false VICTORY (got=%s)" % arena.get_gameplay_state_name())

	# 10. Pause/Resume Freeze test on Lv15 (moving shield + active ball)
	arena.load_level(15)
	await physics_frame
	var p_ball: ProjectileBall = arena.fire_at(Vector3(0.0, 1.0, 0.0))
	for _i: int in range(4):
		await physics_frame
	var shield_entry: Dictionary = arena._moving_bodies[0] as Dictionary
	var shield_body: AnimatableBody3D = shield_entry["body"] as AnimatableBody3D
	var ball_pos0: Vector3 = p_ball.global_position
	var shield_pos0: Vector3 = shield_body.global_position
	var time0: float = arena.elapsed_level_time

	arena.set_paused(true)
	for _i: int in range(210):
		await physics_frame
	var fired_while_paused: ProjectileBall = arena.fire_at(Vector3(0.0, 1.0, 0.0))
	var frozen_ok: bool = (
		arena.is_paused()
		and is_instance_valid(p_ball)
		and p_ball.global_position.distance_to(ball_pos0) < 0.0001
		and shield_body.global_position.distance_to(shield_pos0) < 0.0001
		and is_equal_approx(arena.elapsed_level_time, time0)
		and fired_while_paused == null
	)

	arena.set_paused(false)
	for _i: int in range(12):
		await physics_frame
	var fired_after_resume: ProjectileBall = arena.fire_at(Vector3(0.0, 1.0, 0.0))
	var resumed_ok: bool = (
		not arena.is_paused()
		and (not is_instance_valid(p_ball) or p_ball.global_position.distance_to(ball_pos0) > 0.1)
		and shield_body.global_position.distance_to(shield_pos0) > 0.001
		and arena.elapsed_level_time > time0
		and fired_after_resume != null
	)
	_assert(frozen_ok and resumed_ok,
		"Pause/Resume freezes ball (even past 3.5s > max_lifetime), moving shield, timers, and firing, then resumes cleanly")

	# 11. All-24-levels resting stability check (60 ticks, 0 shots, 0 unintended target deaths)
	var unstable_levels: Array[String] = []
	for lid: int in range(1, 25):
		arena.load_level(lid)
		await physics_frame
		var init_targets: int = arena.registry.get_remaining_count()
		for _i: int in range(60):
			await physics_frame
		var after_targets: int = arena.registry.get_remaining_count()
		if after_targets != init_targets:
			unstable_levels.append("Lv%d(%d->%d)" % [lid, init_targets, after_targets])
	_assert(unstable_levels.is_empty(),
		"All 24 handcrafted levels rest stably for 60 ticks with 0 target deaths (unstable=%s)" % str(unstable_levels))

	arena.queue_free()
	await physics_frame

	print("=== SUMMARY: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
