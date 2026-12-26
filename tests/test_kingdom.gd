extends SceneTree
## Automated Headless Godot 4.8 Verification Suite for Phase 2 — Kingdom World 3D.

const SchemaScript := preload("res://scripts/kingdom/kingdom_schema.gd")
const CameraScript := preload("res://scripts/kingdom/kingdom_camera.gd")
const KingdomWorldScript := preload("res://scripts/kingdom/kingdom_world.gd")

const EXPECTED_GLBS := [
	"king_cannon_workshop.glb",
	"king_crystal_fountain.glb",
	"king_festival_pavilion.glb",
	"king_fountain.glb",
	"king_gem_temple.glb",
	"king_gold_mine.glb",
	"king_golden_obelisk.glb",
	"king_grand_bazaar.glb",
	"king_hero_academy.glb",
	"king_lantern_post.glb",
	"king_lotus_garden.glb",
	"king_market_stall.glb",
	"king_nile_villa.glb",
	"king_palm_oasis.glb",
	"king_palm_tree.glb",
	"king_royal_manor.glb",
	"king_royal_palace.glb",
	"king_sandstone_arch.glb",
	"king_sphinx_monument.glb",
]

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
	print("=== EGYSMASH PHASE 2 — KINGDOM WORLD 3D TEST SUITE ===")

	# 1. Verify all 19 Kingdom GLB files exist on disk
	var missing_glbs: Array[String] = []
	for fname: String in EXPECTED_GLBS:
		var path := "res://assets/kingdom/%s" % fname
		if not FileAccess.file_exists(path):
			missing_glbs.append(fname)
	_assert(missing_glbs.is_empty(),
		"All 19 Kingdom GLBs exist on disk (missing=%d %s)" % [missing_glbs.size(), str(missing_glbs)])

	# 2. Verify KingdomSchema loads 18 catalog items, 5 land zones, 4 visual styles, 8 default buildings
	var schema: RefCounted = SchemaScript.new()
	var cat_count: int = int(schema.call("get_catalog_count"))
	var zones: Array = schema.call("get_zones") as Array
	var styles: Array = schema.call("get_visual_styles") as Array
	var def_city: Dictionary = schema.call("get_default_city") as Dictionary
	var def_blds: Array = def_city.get("buildings", []) as Array
	_assert(bool(schema.get("loaded")) and cat_count == 18 and zones.size() == 5 and styles.size() == 4 and def_blds.size() == 8,
		"KingdomSchema loads 18 catalog items, 5 zones, 4 styles, 8 default buildings (cat=%d zones=%d styles=%d blds=%d)" % [
			cat_count, zones.size(), styles.size(), def_blds.size()
		])

	# 3. Verify snapping, OBB/circle collision, and valid vs invalid placement rejection
	var snapped: Vector2 = schema.call("snap_to_grid", Vector2(1.26, -3.74))
	_assert(is_equal_approx(snapped.x, 1.5) and is_equal_approx(snapped.y, -3.5),
		"snap_to_grid snaps to 0.5m cells (%s)" % str(snapped))

	var obb_a: Dictionary = schema.call("make_obb", 0.0, 0.0, 0.0, 4.0, 4.0)
	var obb_b: Dictionary = schema.call("make_obb", 3.5, 0.0, 0.0, 4.0, 4.0)
	var obb_c: Dictionary = schema.call("make_obb", 10.0, 0.0, 0.0, 2.0, 2.0)
	_assert(bool(schema.call("obb_overlaps_obb", obb_a, obb_b, 0.25)) and not bool(schema.call("obb_overlaps_obb", obb_a, obb_c, 0.25)),
		"obb_overlaps_obb detects overlapping vs separated OBBs")
	_assert(bool(schema.call("circle_overlaps_obb", 0.0, 0.0, 2.65, obb_a, 0.15)) and not bool(schema.call("circle_overlaps_obb", 0.0, 0.0, 2.65, obb_c, 0.15)),
		"circle_overlaps_obb detects fountain circle overlap vs clear spot")

	var valid_res: Dictionary = schema.call("validate_placement", "nile_villa", 4.0, 10.5, 0.0, def_blds, ["core_plaza"], "")
	var overlap_bld_res: Dictionary = schema.call("validate_placement", "nile_villa", 0.0, -12.0, 0.0, def_blds, ["core_plaza"], "")
	var overlap_fnt_res: Dictionary = schema.call("validate_placement", "nile_villa", 0.0, 0.0, 0.0, def_blds, ["core_plaza"], "")
	var out_zone_res: Dictionary = schema.call("validate_placement", "nile_villa", 20.0, 0.0, 0.0, def_blds, ["core_plaza"], "")
	_assert(bool(valid_res.get("valid", false))
		and not bool(overlap_bld_res.get("valid", true))
		and not bool(overlap_fnt_res.get("valid", true))
		and not bool(out_zone_res.get("valid", true)),
		"validate_placement accepts valid spot & rejects building (%s), fountain (%s), locked zone (%s)" % [
			str(overlap_bld_res.get("reason", "")),
			str(overlap_fnt_res.get("reason", "")),
			str(out_zone_res.get("reason", "")),
		])

	var palace_up_1: int = int(schema.call("get_upgrade_cost", "royal_palace", 1))
	var palace_up_2: int = int(schema.call("get_upgrade_cost", "royal_palace", 2))
	var palace_up_max: int = int(schema.call("get_upgrade_cost", "royal_palace", 5))
	_assert(palace_up_1 == 450 and palace_up_2 > palace_up_1 and palace_up_max == 0,
		"get_upgrade_cost scales accurately and returns 0 at maxLevel (%d -> %d -> max:%d)" % [palace_up_1, palace_up_2, palace_up_max])

	# 4. Verify KingdomCamera 3-mode clamping, inspect framing, and collision pullback
	var cam: RefCounted = CameraScript.new()
	var c_exp: Dictionary = cam.call("clamp_for_mode", "explore", 50.0, 0.01, {})
	var c_bld: Dictionary = cam.call("clamp_for_mode", "build", 2.0, 2.0, {})
	_assert(is_equal_approx(float(c_exp["dist"]), 26.0)
		and is_equal_approx(float(c_exp["pitch"]), 0.18)
		and is_equal_approx(float(c_bld["dist"]), 11.0)
		and is_equal_approx(float(c_bld["pitch"]), 1.18),
		"KingdomCamera clamps explore/build dist & pitch within spec bounds")

	var palace_dict: Dictionary = def_blds[0] as Dictionary
	var palace_spec: Dictionary = schema.call("get_spec", "royal_palace") as Dictionary
	var frame: Dictionary = cam.call("compute_inspect_frame", palace_dict, palace_spec)
	var focus_v: Vector3 = frame["focus"] as Vector3
	_assert(focus_v.z < -10.0 and float(frame["dist"]) >= float(frame["min_dist"]) and float(frame["dist"]) <= float(frame["max_dist"]),
		"compute_inspect_frame frames Royal Palace cleanly (focus=%s dist=%.2f)" % [str(focus_v), float(frame["dist"])])

	# Collision pullback: ray from (0,1.2,-7) heading North straight into royal_palace at (0,-12)
	var safe_d: float = float(cam.call(
		"compute_collision_safe_dist",
		Vector3(0.0, 1.2, -7.0),
		0.0,
		0.05,
		15.0,
		def_blds,
		Callable(schema, "get_spec"),
		""
	))
	_assert(safe_d < 15.0 and safe_d >= 4.2,
		"compute_collision_safe_dist pulls camera back before occluding building (safe_d=%.2f < 15.0)" % safe_d)

	# 5. Ensure clean GameState & Localization autoloads for live KingdomWorld test
	var gs: Node = root.get_node_or_null("GameState")
	if gs == null:
		var gs_script: GDScript = load("res://scripts/autoload/game_state.gd") as GDScript
		gs = gs_script.new()
		gs.name = "GameState"
		root.add_child(gs)
	var loc: Node = root.get_node_or_null("Localization")
	if loc == null:
		var loc_script: GDScript = load("res://scripts/autoload/localization.gd") as GDScript
		loc = loc_script.new()
		loc.name = "Localization"
		root.add_child(loc)

	# Reset to clean fresh state in memory for deterministic build test
	var start_gold: int = 2500
	gs.set("gold", start_gold)
	gs.set("gems", 45)
	gs.call("update_city_state", {
		"unlockedZones": ["core_plaza"],
		"visualStyle": "sandstone_classic",
		"timeOfDay": "day",
		"playerPos": {"x": 0.0, "z": 5.5, "yaw": PI},
		"buildings": [],
	})

	# 6. Instantiate live KingdomWorld (from scene!) and verify initial state
	var kw_packed: PackedScene = load("res://scenes/KingdomWorld.tscn") as PackedScene
	_assert(kw_packed != null, "scenes/KingdomWorld.tscn loads cleanly")
	var kw: Node3D = kw_packed.instantiate() as Node3D
	root.add_child(kw)
	await process_frame
	await process_frame

	var snap0: Dictionary = kw.call("get_debug_snapshot")
	_assert(int(snap0["building_count"]) == 8
		and int(snap0["citizens_count"]) == 12
		and int(snap0["feluccas_count"]) == 3
		and int(snap0["lotus_count"]) == 8
		and int(snap0["loaded_glb_count"]) >= 8
		and bool(snap0["joystick_visible"]),
		"Live KingdomWorld loads 8 buildings, 12 citizens, 3 feluccas, 8 lotuses, GLBs=%d, joystick visible" % int(snap0["loaded_glb_count"]))

	var cam_pitch0: float = float(snap0.get("camera_pitch", 0.0))
	var cam_dist0: float = float(snap0.get("camera_dist", 0.0))
	var cam_yaw0: float = float(snap0.get("camera_yaw", 0.0))
	_assert(absf(cam_yaw0 - PI) < 0.01 and cam_pitch0 >= 0.38 and cam_pitch0 <= 0.60 and cam_dist0 >= 15.0,
		"Default explore camera starts straight-north elevated overview (yaw=%.2f, pitch=%.2f, dist=%.2f)" % [cam_yaw0, cam_pitch0, cam_dist0])

	_assert(int(snap0.get("nav_tab_count", 0)) == 5 and str(snap0.get("active_nav_tab", "")) == "explore",
		"Kingdom HUD renders 5-tab bottom navigation bar with explore/city tab active (tabs=%d active=%s)" % [
			int(snap0.get("nav_tab_count", 0)), str(snap0.get("active_nav_tab", ""))
		])

	var p1: int = int(kw.call("cycle_camera_mode"))
	var p2: int = int(kw.call("cycle_camera_mode"))
	var p3: int = int(kw.call("cycle_camera_mode"))
	_assert(p1 == 2 and p2 == 0 and p3 == 1,
		"cycle_camera_mode cycles explore camera presets cleanly (1 -> %d -> %d -> %d)" % [p1, p2, p3])

	gs.set("quality_profile", "performance")
	gs.emit_signal("state_changed")
	var sun_perf: bool = (kw.get("_sun") as DirectionalLight3D).shadow_enabled
	var sparkles: Array = kw.get("_fountain_sparkles") as Array
	var sparkle_perf_vis: bool = (sparkles[0]["node"] as Node3D).visible if not sparkles.is_empty() else true
	gs.set("quality_profile", "balanced")
	gs.emit_signal("state_changed")
	var sun_bal: bool = (kw.get("_sun") as DirectionalLight3D).shadow_enabled
	var sparkle_bal_vis: bool = (sparkles[0]["node"] as Node3D).visible if not sparkles.is_empty() else false
	_assert(not sun_perf and not sparkle_perf_vis and sun_bal and sparkle_bal_vis,
		"KingdomWorld quality profile toggles sun shadows and fountain sparkles cleanly")

	# 7. Inspect mode hides joystick & shows Inspect Card; non-removable palace cannot be demolished
	var inspected: bool = bool(kw.call("inspect_building", "bld_palace_1"))
	var snap_ins: Dictionary = kw.call("get_debug_snapshot")
	_assert(inspected
		and str(snap_ins["mode"]) == "inspect"
		and not bool(snap_ins["joystick_visible"])
		and bool(snap_ins["inspect_card_visible"]),
		"Inspect mode activates for bld_palace_1, hides joystick, shows Inspect Card")
	var demo_palace: Dictionary = kw.call("demolish_inspected_building") as Dictionary
	_assert(not bool(demo_palace.get("ok", true)) and str(demo_palace.get("reason", "")) == "not_removable",
		"demolish_inspected_building refuses non-removable Royal Palace (%s)" % str(demo_palace.get("reason", "")))
	kw.call("exit_inspect")
	var snap_after_ins: Dictionary = kw.call("get_debug_snapshot")
	_assert(str(snap_after_ins["mode"]) == "explore" and bool(snap_after_ins["joystick_visible"]),
		"exit_inspect restores explore mode and virtual joystick")

	# 8. Build mode: enter -> category filter -> rotate 45 deg -> move to valid spot -> confirm (8->9 buildings, deducts 520 Gold!)
	var gold_before_build: int = int(gs.get("gold"))
	kw.call("enter_build_mode", "nile_villa")
	var snap_bld_enter: Dictionary = kw.call("get_debug_snapshot")
	var gold_during_preview: int = int(gs.get("gold"))
	_assert(str(snap_bld_enter["mode"]) == "build"
		and str(snap_bld_enter.get("active_nav_tab", "")) == "build"
		and bool(snap_bld_enter["build_bar_visible"])
		and not bool(snap_bld_enter["joystick_visible"])
		and gold_during_preview == gold_before_build,
		"Build mode opens bar, activates build tab, hides joystick, and does NOT charge Gold before confirm")

	kw.call("set_build_category", "roads")
	var snap_cat_roads: Dictionary = kw.call("get_debug_snapshot")
	kw.call("set_build_category", "all")
	kw.call("enter_build_mode", "nile_villa")
	var snap_cat_all: Dictionary = kw.call("get_debug_snapshot")
	_assert(str(snap_cat_roads.get("build_category", "")) == "roads"
		and str(snap_cat_all.get("build_category", "")) == "all"
		and str(snap_cat_all.get("build_type", "")) == "nile_villa",
		"set_build_category filters roads & restores all catalog cleanly")

	kw.call("rotate_build_preview", PI / 4.0)
	kw.call("move_build_preview", 4.0, 10.5)
	var snap_rot: Dictionary = kw.call("get_debug_snapshot")
	_assert(is_equal_approx(float(snap_rot["build_rot"]), PI / 4.0) and bool(snap_rot["build_valid"]),
		"Build preview rotates 45 deg (%.3f rad) and validates green at (4.0, 10.5)" % float(snap_rot["build_rot"]))

	var confirm_res: Dictionary = kw.call("confirm_build_preview")
	var placed_id: String = str(confirm_res.get("building_id", ""))
	var snap_after_build: Dictionary = kw.call("get_debug_snapshot")
	var gold_after_build: int = int(gs.get("gold"))
	_assert(bool(confirm_res.get("ok", false))
		and not placed_id.is_empty()
		and int(snap_after_build["building_count"]) == 9
		and gold_after_build == gold_before_build - 520,
		"Confirm build increases buildings 8->9 and deducts exactly 520 Gold (%d -> %d)" % [gold_before_build, gold_after_build])

	# 9. Day / Sunset / Night toggle
	kw.call("set_time_of_day", "sunset")
	var tod1: String = str((kw.call("get_debug_snapshot") as Dictionary)["time_of_day"])
	kw.call("set_time_of_day", "night")
	var tod2: String = str((kw.call("get_debug_snapshot") as Dictionary)["time_of_day"])
	kw.call("set_time_of_day", "day")
	var tod3: String = str((kw.call("get_debug_snapshot") as Dictionary)["time_of_day"])
	_assert(tod1 == "sunset" and tod2 == "night" and tod3 == "day",
		"Day/Sunset/Night lighting switch cycles cleanly (%s -> %s -> %s)" % [tod1, tod2, tod3])

	# 10. Reload persistence via GameState (destroy world, spawn fresh KingdomWorld, verify 9 buildings persist!)
	kw.queue_free()
	await process_frame
	await process_frame

	var kw2: Node3D = kw_packed.instantiate() as Node3D
	root.add_child(kw2)
	await process_frame
	await process_frame
	var snap_reload: Dictionary = kw2.call("get_debug_snapshot")
	_assert(int(snap_reload["building_count"]) == 9,
		"Reloaded KingdomWorld persists 9 buildings via GameState (got=%d)" % int(snap_reload["building_count"]))

	# 11. Demolish newly built removable villa on reloaded world (9 -> 8)
	var ins_new: bool = bool(kw2.call("inspect_building", placed_id))
	var demo_new: Dictionary = kw2.call("demolish_inspected_building") as Dictionary
	var snap_after_demo: Dictionary = kw2.call("get_debug_snapshot")
	_assert(ins_new and bool(demo_new.get("ok", false)) and int(snap_after_demo["building_count"]) == 8,
		"Demolishing newly placed removable villa succeeds and restores count 9->8 (got=%d)" % int(snap_after_demo["building_count"]))

	# Clean up test save so repo/user state remains tidy if desired (reset to default 8)
	gs.set("gold", start_gold)
	gs.call("update_city_state", schema.call("get_default_city"))
	kw2.queue_free()
	await process_frame

	print("=== SUMMARY: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
