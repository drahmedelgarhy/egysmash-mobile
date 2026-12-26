extends SceneTree
## Renders live Godot 4.8 screenshots across the entire integrated EGYSMASH Mobile app:
## Home, Kingdom 3D (Explore / Inspect / Build), Collection, Wheel, Rewards, and Smash Arena.

const OUT_DIR := "/home/antigravity/.gemini/jetski/brain/v1/default/jetski_remote_agents_3p_devbox/9c61976a-3e68-4d7a-a087-ef1ff69167d5"


func _initialize() -> void:
	call_deferred("_capture_all")


func _save_shot(filename: String) -> void:
	for _i in range(6):
		await process_frame
	var img := root.get_texture().get_image()
	var path := "%s/%s" % [OUT_DIR, filename]
	img.save_png(path)
	print("SAVED %s (%dx%d)" % [filename, img.get_width(), img.get_height()])


func _capture_all() -> void:
	# Clean save so screenshots show canonical fresh player state
	var save_path := "user://egysmash_save.json"
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))

	var gs: Node = (load("res://scripts/autoload/game_state.gd") as GDScript).new()
	gs.name = "GameState"
	root.add_child(gs)
	var loc: Node = (load("res://scripts/autoload/localization.gd") as GDScript).new()
	loc.name = "Localization"
	root.add_child(loc)
	var sfx: Node = (load("res://scripts/autoload/audio_sfx.gd") as GDScript).new()
	sfx.name = "AudioSfx"
	root.add_child(sfx)
	loc.call("apply_language", "ar")

	var main_scene := load("res://scenes/Main.tscn") as PackedScene
	var shell := main_scene.instantiate()
	root.add_child(shell)
	await process_frame
	shell.call("skip_splash")
	shell.call("open_tab", "nav_home")
	await _save_shot("godot_full_01_home_ar.png")

	# Rewards (Season 1 Eye of Horus + Missions)
	shell.call("open_tab", "nav_rewards")
	await _save_shot("godot_full_02_rewards_season1.png")

	# Tournaments (Golden Streak Wheel + Offline Board)
	shell.call("open_tab", "nav_tournaments")
	await _save_shot("godot_full_03_tournaments_wheel.png")

	# Collection & Cannon Workshop
	shell.call("open_tab", "nav_collection")
	await _save_shot("godot_full_04_collection_workshop.png")

	# Kingdom World 3D (Explore, Inspect, Build)
	shell.call("open_tab", "nav_kingdom")
	for _i in range(8):
		await physics_frame
	await _save_shot("godot_full_05_kingdom_explore.png")

	var kw: Node = shell.get("_kingdom_world_node") as Node
	if kw != null:
		kw.call("inspect_building", "bld_palace_1")
		for _i in range(12):
			await physics_frame
		await _save_shot("godot_full_06_kingdom_inspect.png")

		kw.call("exit_inspect")
		kw.call("enter_build_mode", "nile_villa")
		for _i in range(12):
			await physics_frame
		await _save_shot("godot_full_07_kingdom_build.png")

	# Live Smash Arena launched from AppShell with equipped ball + Jolt shot!
	shell.call("open_tab", "nav_home")
	shell.call("launch_arena", 15)
	for _i in range(10):
		await physics_frame
	var arena: Node = shell.get("_active_arena") as Node
	if arena != null:
		arena.call("fire_at", Vector3(-0.6, 1.0, 0.0), 28.5)
		for _i in range(8):
			await physics_frame
	await _save_shot("godot_full_08_arena_live.png")

	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
	quit(0)
