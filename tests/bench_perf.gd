extends SceneTree
## Deterministic headless performance benchmark for EGYSMASH (Godot 4.8 + JoltPhysics).
## Prints a single JSON line prefixed with BENCH_JSON: for before/after comparison.

func _initialize() -> void:
	call_deferred("_run_bench")


func _run_bench() -> void:
	var result: Dictionary = {
		"godot_version": Engine.get_version_info().get("string", "unknown"),
		"os_name": OS.get_name(),
		"environment": "cloud_vm_headless_cpu",
	}

	# Ensure autoloads exist (headless --script may run without them depending on flags)
	var created_nodes: Array[Node] = []

	var t0: int = Time.get_ticks_usec()
	var gs: Node = root.get_node_or_null("GameState")
	if gs == null:
		var gs_script: GDScript = load("res://scripts/autoload/game_state.gd") as GDScript
		if gs_script != null:
			gs = gs_script.new()
			gs.name = "GameState"
			root.add_child(gs)
			created_nodes.append(gs)
	result["gamestate_ready_ms"] = snappedf((Time.get_ticks_usec() - t0) / 1000.0, 0.01)

	var loc: Node = root.get_node_or_null("Localization")
	if loc == null:
		var loc_script: GDScript = load("res://scripts/autoload/localization.gd") as GDScript
		if loc_script != null:
			loc = loc_script.new()
			loc.name = "Localization"
			root.add_child(loc)
			created_nodes.append(loc)

	var ta: int = Time.get_ticks_usec()
	var existing_audio: Node = root.get_node_or_null("AudioSfx")
	var audio_script: GDScript = load("res://scripts/autoload/audio_sfx.gd") as GDScript
	var audio_bench: Node = audio_script.new() if audio_script != null else null
	if audio_bench != null:
		audio_bench.name = "AudioSfx_Bench"
		root.add_child(audio_bench)
	result["audio_ready_ms"] = snappedf((Time.get_ticks_usec() - ta) / 1000.0, 0.01)
	if audio_bench != null:
		result["audio_registered_count"] = audio_bench.call("get_registered_sounds").size()
		audio_bench.queue_free()
		await process_frame

	if existing_audio == null and audio_script != null:
		var a_live: Node = audio_script.new()
		a_live.name = "AudioSfx"
		root.add_child(a_live)
		created_nodes.append(a_live)

	# SmashArena scene instantiation
	var tar: int = Time.get_ticks_usec()
	var arena_packed: PackedScene = load("res://scenes/SmashArena.tscn") as PackedScene
	var arena: Node3D = arena_packed.instantiate() as Node3D
	root.add_child(arena)
	await process_frame
	result["arena_ready_ms"] = snappedf((Time.get_ticks_usec() - tar) / 1000.0, 0.01)

	var levels_out: Dictionary = {}
	for lv_id: int in [1, 17, 24]:
		var tl: int = Time.get_ticks_usec()
		arena.call("load_level", lv_id)
		await physics_frame
		await physics_frame
		var load_ms: float = (Time.get_ticks_usec() - tl) / 1000.0

		var step_samples: Array[float] = []
		for _i: int in range(60):
			var ts: int = Time.get_ticks_usec()
			await physics_frame
			step_samples.append((Time.get_ticks_usec() - ts) / 1000.0)
		step_samples.sort()
		var sum_ms: float = 0.0
		var max_ms: float = 0.0
		for v: float in step_samples:
			sum_ms += v
			if v > max_ms:
				max_ms = v
		var avg_ms: float = sum_ms / maxf(1.0, float(step_samples.size()))
		var p95_idx: int = clampi(int(floor(float(step_samples.size()) * 0.95)), 0, step_samples.size() - 1)
		var p95_ms: float = step_samples[p95_idx]

		levels_out[str(lv_id)] = {
			"load_ms": snappedf(load_ms, 0.01),
			"avg_physics_ms": snappedf(avg_ms, 0.01),
			"p95_physics_ms": snappedf(p95_ms, 0.01),
			"max_physics_ms": snappedf(max_ms, 0.01),
			"active_nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
			"static_mem_mb": snappedf(Performance.get_monitor(Performance.MEMORY_STATIC) / (1024.0 * 1024.0), 0.02),
		}
	result["levels"] = levels_out
	result["arena_static_mem_mb"] = snappedf(Performance.get_monitor(Performance.MEMORY_STATIC) / (1024.0 * 1024.0), 0.02)

	# VFX burst check (measures runtime allocations if supported, plus active nodes delta)
	var vfx: Node = arena.get_node_or_null("VfxRoot")
	var vfx_spawner: Node = null
	if vfx != null and vfx.get_child_count() > 0:
		vfx_spawner = vfx.get_child(0)
	if vfx_spawner != null and vfx_spawner.has_method("spawn_tnt_explosion"):
		var objs_before: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))
		var tv: int = Time.get_ticks_usec()
		vfx_spawner.call("spawn_tnt_explosion", Vector3.ZERO, 2.0)
		vfx_spawner.call("spawn_shatter", Vector3(0.5, 1.0, 0.0), Color(0.2, 0.8, 1.0), true)
		result["vfx_burst_ms"] = snappedf((Time.get_ticks_usec() - tv) / 1000.0, 0.01)
		result["vfx_burst_obj_delta"] = int(Performance.get_monitor(Performance.OBJECT_COUNT)) - objs_before
		if vfx_spawner.has_method("get_runtime_allocations"):
			result["vfx_runtime_allocations"] = int(vfx_spawner.call("get_runtime_allocations"))
		if vfx_spawner.has_method("get_pool_capacity"):
			result["vfx_pool_capacity"] = int(vfx_spawner.call("get_pool_capacity"))
		if vfx_spawner.has_method("clear_all"):
			vfx_spawner.call("clear_all")

	arena.queue_free()
	await process_frame
	await process_frame

	# KingdomWorld scene instantiation
	var tk: int = Time.get_ticks_usec()
	var kw_packed: PackedScene = load("res://scenes/KingdomWorld.tscn") as PackedScene
	var kw: Node3D = kw_packed.instantiate() as Node3D
	root.add_child(kw)
	await process_frame
	result["kingdom_ready_ms"] = snappedf((Time.get_ticks_usec() - tk) / 1000.0, 0.01)
	result["kingdom_active_nodes"] = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	result["kingdom_static_mem_mb"] = snappedf(Performance.get_monitor(Performance.MEMORY_STATIC) / (1024.0 * 1024.0), 0.02)

	kw.queue_free()
	await process_frame
	for n: Node in created_nodes:
		if is_instance_valid(n):
			n.queue_free()
	await process_frame

	result["exit_static_mem_mb"] = snappedf(Performance.get_monitor(Performance.MEMORY_STATIC) / (1024.0 * 1024.0), 0.02)
	result["exit_object_count"] = int(Performance.get_monitor(Performance.OBJECT_COUNT))

	print("BENCH_JSON:" + JSON.stringify(result))
	quit(0)
