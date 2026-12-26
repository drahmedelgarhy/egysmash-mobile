extends SceneTree
## Automated Headless Soak & Memory Stability Suite for EGYSMASH (Godot 4.8 + JoltPhysics).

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


func _run_all() -> void:
	print("=== EGYSMASH SOAK & MEMORY STABILITY SUITE ===")

	var save_path: String = "user://egysmash_save.json"
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))

	var created_gs: bool = false
	var gs: Node = root.get_node_or_null("GameState")
	if gs == null:
		var gs_script: GDScript = load("res://scripts/autoload/game_state.gd") as GDScript
		gs = gs_script.new()
		gs.name = "GameState"
		root.add_child(gs)
		created_gs = true
	gs.set("hearts", 5)

	var created_loc: bool = false
	var loc: Node = root.get_node_or_null("Localization")
	if loc == null:
		var loc_script: GDScript = load("res://scripts/autoload/localization.gd") as GDScript
		loc = loc_script.new()
		loc.name = "Localization"
		root.add_child(loc)
		created_loc = true
	loc.call("apply_language", "ar")

	const AppShellScript := preload("res://scripts/ui/app_shell.gd")
	var shell: AppShellScript = AppShellScript.new()
	root.add_child(shell)
	await process_frame
	shell.skip_splash()

	# Warmup cycle (allocates caches/fonts/GLBs before taking memory baseline)
	shell.open_tab("nav_kingdom")
	await process_frame
	await process_frame
	gs.set("hearts", 5)
	var warm_launch: bool = shell.launch_arena(1)
	await physics_frame
	var warm_arena: Node = shell.get("_active_arena") as Node
	if warm_arena != null and warm_arena.has_method("fire_at"):
		warm_arena.call("fire_at", Vector3(0.0, 0.8, 0.0))
	await physics_frame
	shell.exit_arena()
	shell.open_tab("nav_home")
	await process_frame
	await process_frame
	await process_frame

	var mem_baseline_bytes: int = OS.get_static_memory_usage()
	_assert(warm_launch and mem_baseline_bytes > 0,
		"Warmup cycle completed cleanly (baseline static mem=%.2f MB)" % (float(mem_baseline_bytes) / (1024.0 * 1024.0)))

	# 1. 10 Kingdom <-> Arena transitions
	var transitions_ok: bool = true
	for i: int in range(10):
		shell.open_tab("nav_kingdom")
		await process_frame
		var kw_node: Node = shell.get("_kingdom_world_node") as Node
		if kw_node == null or not is_instance_valid(kw_node) or shell.get_active_tab() != "nav_kingdom":
			transitions_ok = false
			break
		var kw_snap: Dictionary = kw_node.call("get_debug_snapshot") as Dictionary
		if int(kw_snap.get("building_count", 0)) < 8:
			transitions_ok = false
			break

		gs.set("hearts", 5)
		var launched: bool = shell.launch_arena(1 if i % 2 == 0 else 15)
		await physics_frame
		var active_arena: Node = shell.get("_active_arena") as Node
		if not launched or active_arena == null or not is_instance_valid(active_arena):
			transitions_ok = false
			break
		if str(active_arena.call("get_gameplay_state_name")) != "READY":
			transitions_ok = false
			break

		shell.exit_arena()
		await process_frame
		if shell.get("_active_arena") != null:
			transitions_ok = false
			break

	_assert(transitions_ok, "10 Kingdom <-> Arena transitions succeed with valid state")

	# 2. 20 AppShell tab switches
	var tabs: Array[String] = ["nav_rewards", "nav_tournaments", "nav_home", "nav_kingdom", "nav_collection"]
	var tabs_ok: bool = true
	for s_idx: int in range(20):
		var target_tab: String = tabs[s_idx % tabs.size()]
		shell.open_tab(target_tab)
		await process_frame
		if shell.get_active_tab() != target_tab:
			tabs_ok = false
			break
	shell.open_tab("nav_home")
	await process_frame
	_assert(tabs_ok, "20 AppShell tab switches succeed with valid active_tab")

	# 3. 20 consecutive level reloads (Lv1, Lv5, Lv15, Lv17, Lv24) + 30 shots across reloads
	gs.set("hearts", 5)
	var arena_launched: bool = shell.launch_arena(1)
	await physics_frame
	var arena: SmashArena = shell.get("_active_arena") as SmashArena
	var cycle_levels: Array[int] = [1, 5, 15, 17, 24]
	var reloads_ok: bool = arena_launched and arena != null
	var shots_ok: int = 0

	if reloads_ok:
		for r_idx: int in range(20):
			var lid: int = cycle_levels[r_idx % cycle_levels.size()]
			arena.load_level(lid)
			await physics_frame
			if arena.get_gameplay_state_name() != "READY" or arena.registry.get_remaining_count() <= 0:
				reloads_ok = false
				break

			var shot_count: int = 2 if r_idx < 10 else 1
			for shot_i: int in range(shot_count):
				var aim_x: float = -0.35 if shot_i == 0 else 0.35
				var proj: ProjectileBall = arena.fire_at(Vector3(aim_x, 0.85, 0.0))
				if proj != null:
					shots_ok += 1
				for _f: int in range(12): # 0.2s > FIRE_COOLDOWN (0.18s)
					await physics_frame
			arena.force_expire_all_projectiles()
			await physics_frame

	shell.exit_arena()
	await process_frame
	await process_frame

	_assert(reloads_ok and shots_ok == 30,
		"20 consecutive level reloads (Lv1/5/15/17/24) + 30 shots complete cleanly (shots=%d/30)" % shots_ok)

	# Clean up shell & wait for deferred frees before sampling static memory
	var kw_ref: Node = shell.get("_kingdom_world_node") as Node
	if kw_ref != null and is_instance_valid(kw_ref) and kw_ref.get_parent() == null:
		kw_ref.queue_free()
	shell.queue_free()
	await process_frame
	await process_frame
	await process_frame
	await process_frame

	var mem_after_bytes: int = OS.get_static_memory_usage()
	var delta_mb: float = float(mem_after_bytes - mem_baseline_bytes) / (1024.0 * 1024.0)
	_assert(delta_mb < 20.0,
		"Static memory growth after soak < 20.0 MB (baseline=%.2f MB, after=%.2f MB, delta=%.2f MB)" % [
			float(mem_baseline_bytes) / (1024.0 * 1024.0),
			float(mem_after_bytes) / (1024.0 * 1024.0),
			delta_mb,
		])

	if created_gs and gs != null and is_instance_valid(gs):
		gs.queue_free()
	if created_loc and loc != null and is_instance_valid(loc):
		loc.queue_free()
	await process_frame
	await process_frame

	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))

	print("=== SUMMARY: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
