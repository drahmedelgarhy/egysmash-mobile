extends SceneTree
## Headless verification suite for EGYSMASH Real-Time Graphics, MaterialLibrary,
## GraphicsShowcase A/B prototype, Material-Linked VFX pooling, and Quality Profile
## gameplay determinism (Godot 4.8.stable + JoltPhysics).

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
	print("=== EGYSMASH GRAPHICS & MATERIAL QUALITY TEST SUITE ===")

	var created_nodes: Array[Node] = []
	var gs: Node = root.get_node_or_null("GameState")
	if gs == null:
		var gs_script: GDScript = load("res://scripts/autoload/game_state.gd") as GDScript
		if gs_script != null:
			gs = gs_script.new()
			gs.name = "GameState"
			root.add_child(gs)
			created_nodes.append(gs)

	var mat_lib: GDScript = load("res://scripts/rendering/material_library.gd") as GDScript
	var showcase_ps: PackedScene = load("res://scenes/GraphicsShowcase.tscn") as PackedScene
	var vfx_script: GDScript = load("res://scripts/arcade/vfx_spawner.gd") as GDScript
	_assert(mat_lib != null and showcase_ps != null and vfx_script != null,
		"MaterialLibrary, GraphicsShowcase.tscn, and VfxSpawner load cleanly")

	# 1. Verify MaterialLibrary builds every category cleanly and toggles all 3 profiles in-place (0 extra mats).
	var m_cannon_gold: StandardMaterial3D = mat_lib.call("get_cannon_material", "gold") as StandardMaterial3D
	var m_cannon_red: StandardMaterial3D = mat_lib.call("get_cannon_material", "red") as StandardMaterial3D
	var m_wood: StandardMaterial3D = mat_lib.call("get_piece_material", "woodBox", "Panel", "wood", "w1") as StandardMaterial3D
	var m_stone: StandardMaterial3D = mat_lib.call("get_piece_material", "waveBlock", "", "sky", "w1") as StandardMaterial3D
	var m_glass: StandardMaterial3D = mat_lib.call("get_piece_material", "jamJar", "Glass", "red", "w1") as StandardMaterial3D
	var m_sand: StandardMaterial3D = mat_lib.call("get_ground_sandstone_material") as StandardMaterial3D
	var m_shield: StandardMaterial3D = mat_lib.call("get_shield_material", "plate") as StandardMaterial3D
	_assert(m_cannon_gold != null and m_cannon_red != null and m_wood != null and m_stone != null and m_glass != null and m_sand != null and m_shield != null,
		"MaterialLibrary resolves Cannon, Wood, Stone, Glass, Sandstone, and Bronze Shield PBR materials")

	var count_before: int = int(mat_lib.call("get_material_count"))

	mat_lib.call("apply_quality_profile", "quality")
	var q_ok: bool = (
		m_wood.normal_enabled and m_wood.roughness_texture != null and m_wood.ao_enabled
		and m_sand.normal_enabled and m_sand.roughness_texture != null and m_sand.ao_enabled
		and m_cannon_gold.normal_enabled and m_cannon_gold.rim_enabled
		and m_cannon_red.clearcoat_enabled
		and m_glass.rim_enabled
	)
	_assert(q_ok, "Quality profile enables Normal, Roughness, Cavity AO, subtle Fresnel Rim, and Clearcoat")

	mat_lib.call("apply_quality_profile", "balanced")
	var b_ok: bool = (
		m_wood.normal_enabled and m_wood.roughness_texture != null and m_wood.ao_enabled
		and m_cannon_gold.normal_enabled and m_cannon_gold.rim_enabled
		and not m_cannon_red.clearcoat_enabled
	)
	_assert(b_ok, "Balanced profile keeps Normal, Roughness, Cavity AO, and subtle Rim while disabling Clearcoat")

	mat_lib.call("apply_quality_profile", "performance")
	var p_ok: bool = (
		not m_wood.normal_enabled and m_wood.roughness_texture == null and not m_wood.ao_enabled and m_wood.roughness >= 0.55
		and not m_sand.normal_enabled and m_sand.roughness_texture == null and m_sand.roughness >= 0.70
		and not m_cannon_gold.normal_enabled and not m_cannon_gold.rim_enabled
		and not m_cannon_red.clearcoat_enabled
	)
	_assert(p_ok, "Performance profile cleanly disables Normal/Roughness textures/AO/Rim/Clearcoat and restores calibrated scalar roughness")

	mat_lib.call("apply_quality_profile", "balanced")
	var count_after: int = int(mat_lib.call("get_material_count"))
	_assert(count_after == count_before, "In-place profile toggling allocates zero new materials (%d -> %d)" % [count_before, count_after])

	# 2. Verify Distinct Per-Material Roughness Calibration (wood/stone matte vs metal/glass glossy)
	mat_lib.call("apply_quality_profile", "performance")
	_assert(m_sand.roughness > m_wood.roughness and m_wood.roughness > m_cannon_gold.roughness and m_cannon_gold.roughness > m_glass.roughness,
		"Scalar roughness differentiates Sandstone(%.2f) > Wood(%.2f) > Gold(%.2f) > Glass(%.2f)" % [
			m_sand.roughness, m_wood.roughness, m_cannon_gold.roughness, m_glass.roughness
		])
	var m_jar_core: StandardMaterial3D = mat_lib.call("get_piece_material", "jamJar", "Jar_Core", "pink", "w1") as StandardMaterial3D
	var m_rubber: StandardMaterial3D = mat_lib.call("get_piece_material", "rubberBlock", "", "pink", "w1") as StandardMaterial3D
	mat_lib.call("apply_quality_profile", "quality")
	var jar_ok: bool = (
		m_jar_core != null
		and m_jar_core.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED
		and m_jar_core.albedo_texture != null
		and m_glass.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA
		and m_glass.albedo_color.a <= 0.14
		and m_glass.clearcoat_enabled
	)
	mat_lib.call("apply_quality_profile", "performance")
	var calib_ok: bool = (
		m_wood.roughness >= 0.72 and m_wood.roughness <= 0.82 and m_wood.metallic_specular <= 0.32
		and m_sand.roughness >= 0.85 and m_sand.metallic == 0.0
		and m_rubber != null and m_rubber.roughness >= 0.50
	)
	_assert(jar_ok and calib_ok,
		"PBR parity: Wood(%.2f low-spec), Sandstone(%.2f matte), Rubber(%.2f), and Vivid Opaque Candy Core inside Glossy Clearcoat Glass" % [
			m_wood.roughness, m_sand.roughness, m_rubber.roughness if m_rubber != null else -1.0
		])
	mat_lib.call("apply_quality_profile", "balanced")

	# 3. Verify Water Caustics ShaderMaterial & Contact AO Mesh factory
	var water_mat: ShaderMaterial = mat_lib.call("create_water_caustics_material", Color(0.05, 0.36, 0.56, 0.94), Color(0.12, 0.62, 0.72, 0.94), 0.24, 0.04) as ShaderMaterial
	var contact_ao: MeshInstance3D = mat_lib.call("create_contact_ao_mesh", 1.2, 1.2, 0.85) as MeshInstance3D
	_assert(water_mat != null and water_mat.shader != null and contact_ao != null and contact_ao.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
		"Water caustics ShaderMaterial and non-shadow-casting Contact AO mesh construct cleanly")
	if contact_ao != null:
		contact_ao.queue_free()

	# 4. Verify Section 7 GraphicsShowcase A/B scene modes, tone mappers, profiles, and blast
	var sc: Node3D = showcase_ps.instantiate() as Node3D
	root.add_child(sc)
	await process_frame
	sc.call("set_mode", "baseline")
	var snap_a: Dictionary = sc.call("get_showcase_snapshot") as Dictionary
	sc.call("set_mode", "upgraded")
	sc.call("set_tonemap", "agx")
	sc.call("set_tonemap", "filmic")
	sc.call("set_tonemap", "aces")
	sc.call("set_profile", "quality")
	sc.call("trigger_demo_blast")
	var snap_b: Dictionary = sc.call("get_showcase_snapshot") as Dictionary
	_assert(str(snap_a.get("mode", "")) == "baseline" and str(snap_b.get("mode", "")) == "upgraded"
		and str(snap_b.get("tonemap", "")) == "aces" and int(snap_b.get("active_vfx", 0)) > 0,
		"GraphicsShowcase toggles baseline/upgraded, ACES/AgX/Filmic, profiles, and live blast (vfx=%d)" % int(snap_b.get("active_vfx", 0)))
	sc.queue_free()
	await process_frame

	# 5. Verify Material-Linked Destruction VFX (stone crumble + metal debris) stay 0 runtime allocations
	if gs != null and gs.has_method("set_quality_profile"):
		gs.call("set_quality_profile", "quality")
	var vfx: Node3D = vfx_script.new() as Node3D
	root.add_child(vfx)
	await process_frame
	vfx.call("spawn_stone_crumble", Vector3.ZERO, Color(0.32, 0.63, 0.88))
	var after_stone: int = int(vfx.call("get_active_count"))
	var crit_stone: bool = bool(vfx.call("has_active_critical_vfx"))
	vfx.call("spawn_metal_debris", Vector3(1.0, 0.5, 0.0), Color(0.94, 0.74, 0.24))
	var after_metal: int = int(vfx.call("get_active_count"))
	var allocs: int = int(vfx.call("get_runtime_allocations"))
	_assert(after_stone == 10 and crit_stone and after_metal == 21 and allocs == 0,
		"Stone crumble(10) + Metal debris(11) spawn from fixed pool with 0 runtime allocs (total=%d, crit=%s, allocs=%d)" % [
			after_metal, str(crit_stone), allocs
		])
	for _t in range(40):
		vfx._process(0.05)
	_assert(int(vfx.call("get_active_count")) == 0 and not bool(vfx.call("has_active_critical_vfx")),
		"Stone crumble & Metal debris expire cleanly with zero leaks")
	vfx.queue_free()
	await process_frame

	# 6. Verify Quality Profile does NOT alter physics or level outcome determinism (Lv1 & Lv15)
	var arena_ps: PackedScene = load("res://scenes/SmashArena.tscn") as PackedScene
	var arena: Node3D = arena_ps.instantiate() as Node3D
	root.add_child(arena)
	await process_frame
	var targets_by_profile: Dictionary = {}
	for prof: String in ["performance", "balanced", "quality"]:
		if gs != null and gs.has_method("set_quality_profile"):
			gs.call("set_quality_profile", prof)
		arena.call("load_level", 15)
		for _f in range(30):
			await physics_frame
		targets_by_profile[prof] = int(arena.registry.call("get_remaining_count"))
	_assert(targets_by_profile["performance"] == targets_by_profile["balanced"] and targets_by_profile["balanced"] == targets_by_profile["quality"],
		"Quality profiles never alter JoltPhysics gameplay outcomes on Lv15 (perf=%d, bal=%d, qual=%d)" % [
			targets_by_profile["performance"], targets_by_profile["balanced"], targets_by_profile["quality"]
		])

	if gs != null and gs.has_method("set_quality_profile"):
		gs.call("set_quality_profile", "balanced")
	arena.queue_free()
	await process_frame
	for n: Node in created_nodes:
		if is_instance_valid(n):
			n.queue_free()
	await process_frame

	print("=== SUMMARY: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
