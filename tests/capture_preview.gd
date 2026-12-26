extends SceneTree
## Renders live Godot 4.8 Smash Arena screenshots for visual QA.

const OUT_DIR := "/home/antigravity/.gemini/jetski/brain/v1/default/jetski_remote_agents_3p_devbox/9c61976a-3e68-4d7a-a087-ef1ff69167d5"


func _initialize() -> void:
	call_deferred("_capture")


func _capture() -> void:
	var gs: Node = (load("res://scripts/autoload/game_state.gd") as GDScript).new()
	gs.name = "GameState"
	root.add_child(gs)
	var loc: Node = (load("res://scripts/autoload/localization.gd") as GDScript).new()
	loc.name = "Localization"
	root.add_child(loc)

	var arena := SmashArena.new()
	root.add_child(arena)
	arena.load_level(1)
	loc.call("apply_language", "ar")
	for _i in range(12):
		await process_frame
	var img1 := root.get_texture().get_image()
	img1.save_png("%s/godot_p1_lv1_ar.png" % OUT_DIR)
	print("SAVED godot_p1_lv1_ar.png (%dx%d)" % [img1.get_width(), img1.get_height()])

	# Switch to Level 15 (moving bronze shield + TNT) in English + fire a shot!
	loc.call("apply_language", "en")
	arena.load_level(15)
	for _i in range(6):
		await physics_frame
	arena.fire_at(Vector3(0.0, 1.0, 0.8), 28.5)
	for _i in range(8):
		await process_frame
	var img2 := root.get_texture().get_image()
	img2.save_png("%s/godot_p1_lv15_shield_en.png" % OUT_DIR)
	print("SAVED godot_p1_lv15_shield_en.png (%dx%d)" % [img2.get_width(), img2.get_height()])
	quit(0)
