class_name KingdomWorld
extends Node3D
## EGYSMASH — Official Godot 4.8 Kingdom 3D World Controller.
## Sunlit Egyptian oasis city with 19 Blender GLBs, animated Nile River & 3 feluccas,
## stepped Giza pyramids, central royal fountain with 8 lotus blooms, Pharaoh Lion
## player controller, 12 wandering Egyptian citizens, Day/Sunset/Night lighting,
## 3-mode camera (explore / inspect / build), and bilingual Cairo RTL/LTR mobile HUD.

signal request_navigate(screen_name: String)

const SchemaScript := preload("res://scripts/kingdom/kingdom_schema.gd")
const CameraScript := preload("res://scripts/kingdom/kingdom_camera.gd")
const UiTheme := preload("res://scripts/ui/ui_theme.gd")
const MaterialLib := preload("res://scripts/rendering/material_library.gd")

const GLB_MAP := {
	"royal_palace": "res://assets/kingdom/king_royal_palace.glb",
	"gold_mine": "res://assets/kingdom/king_gold_mine.glb",
	"gem_temple": "res://assets/kingdom/king_gem_temple.glb",
	"cannon_workshop": "res://assets/kingdom/king_cannon_workshop.glb",
	"hero_academy": "res://assets/kingdom/king_hero_academy.glb",
	"nile_villa": "res://assets/kingdom/king_nile_villa.glb",
	"grand_bazaar": "res://assets/kingdom/king_grand_bazaar.glb",
	"festival_pavilion": "res://assets/kingdom/king_festival_pavilion.glb",
	"royal_manor": "res://assets/kingdom/king_royal_manor.glb",
	"lotus_garden": "res://assets/kingdom/king_lotus_garden.glb",
	"market_stall": "res://assets/kingdom/king_market_stall.glb",
	"palm_oasis": "res://assets/kingdom/king_palm_oasis.glb",
	"sandstone_arch": "res://assets/kingdom/king_sandstone_arch.glb",
	"golden_obelisk": "res://assets/kingdom/king_golden_obelisk.glb",
	"crystal_fountain": "res://assets/kingdom/king_crystal_fountain.glb",
	"sphinx_monument": "res://assets/kingdom/king_sphinx_monument.glb",
	"fountain": "res://assets/kingdom/king_fountain.glb",
	"palm_tree": "res://assets/kingdom/king_palm_tree.glb",
	"lantern_post": "res://assets/kingdom/king_lantern_post.glb",
}

const PHARAOH_LION_GLB := "res://assets/kingdom/pharaoh_lion.glb"
const NPC_GROUP_GLB := "res://assets/kingdom/egy_npc_group.glb"
const FONT_PATH := "res://assets/fonts/Cairo.ttf"
const PLAYER_MOVE_SPEED := 6.8
const CITIZEN_COUNT := 12

# Core logic helpers
var schema: RefCounted
var cam_solver: RefCounted

# Persistent kingdom data
var city_state: Dictionary = {}
var buildings: Array = []
var unlocked_zones: Array = ["core_plaza"]
var current_time_of_day: String = "day"
var current_visual_style: String = "sandstone_classic"

# Mode & interaction state
var active_mode: String = "explore"
var selected_building_id: String = ""
var inspect_bounds: Dictionary = {}
var build_type_id: String = "nile_villa"
var build_preview_pos: Vector2 = Vector2(4.0, 10.5)
var build_preview_rot: float = 0.0
var build_preview_valid: bool = false
var build_preview_reason: String = "ok"
var moving_building_id: String = ""

# Camera state
var cam_yaw: float = CameraScript.EXPLORE_DEFAULT_YAW
var cam_pitch: float = CameraScript.EXPLORE_DEFAULT_PITCH
var cam_dist: float = CameraScript.EXPLORE_DEFAULT_DIST
var cam_focus: Vector3 = Vector3(0.0, 1.35, 4.35)
var target_cam_yaw: float = CameraScript.EXPLORE_DEFAULT_YAW
var target_cam_pitch: float = CameraScript.EXPLORE_DEFAULT_PITCH
var target_cam_dist: float = CameraScript.EXPLORE_DEFAULT_DIST
var target_cam_focus: Vector3 = Vector3(0.0, 1.35, 4.35)

# Touch / mouse gesture state
var _active_touches: Dictionary = {} # finger_idx -> Vector2
var _prev_pinch_dist: float = 0.0
var _pointer_down: bool = false
var _pointer_start_pos: Vector2 = Vector2.ZERO
var _pointer_last_pos: Vector2 = Vector2.ZERO
var _pointer_drag_dist: float = 0.0
var _pointer_down_time: float = 0.0
var _is_dragging_ghost: bool = false

# Virtual joystick state
var _joy_touch_id: int = -1
var _joy_mouse_active: bool = false
var _joy_vector: Vector2 = Vector2.ZERO
var _joy_radius: float = 64.0

# Scene containers & caches
var _camera: Camera3D
var _world_env: WorldEnvironment
var _sky_mat: ProceduralSkyMaterial
var _sun: DirectionalLight3D
var _fill_light: DirectionalLight3D
var _env_root: Node3D
var _buildings_root: Node3D
var _citizens_root: Node3D
var _nav_region: NavigationRegion3D
var _glb_cache: Dictionary = {} # type_id -> PackedScene
var _icon_cache: Dictionary = {} # path -> Texture2D
var _building_nodes: Dictionary = {} # building_id -> Node3D
var _selection_ring: MeshInstance3D
var _soft_shadow_tex: Texture2D

# Environment animated refs
var _water_mat_nile: StandardMaterial3D
var _water_mat_fountain: StandardMaterial3D
var _water_caustics_nile: ShaderMaterial
var _water_caustics_fountain: ShaderMaterial
var _nile_water_mesh: MeshInstance3D
var _fountain_water_mesh: MeshInstance3D
var _fountain_glb_water_surfaces: Array[Dictionary] = [] # { mesh, surface }
var _sandstone_road_mat: StandardMaterial3D
var _ground_pbr_mats: Array[Dictionary] = [] # { mat, normal_tex, normal_scale, roughness_tex, roughness_scalar, ao_tex, ao_light_affect }
var _fountain_jet: MeshInstance3D
var _fountain_crystals: Array[Dictionary] = [] # { node, base_y, phase, is_center, mat, base_emit }
var _fountain_ripples: Array[Dictionary] = [] # { node, mat, phase }
var _fountain_sparkles: Array[Dictionary] = [] # { node, radius, speed, height, phase }
var _lotus_blooms: Array[Dictionary] = [] # { node, base_y, phase }
var _feluccas: Array[Dictionary] = [] # { node, speed, dir, z, x_offset, phase }
var _lantern_bulbs: Array[StandardMaterial3D] = []
var _lantern_lights: Array[OmniLight3D] = []
var _palm_nodes: Array[Node3D] = []
var _elapsed: float = 0.0

# Player controller refs
var _player_body: CharacterBody3D
var _player_visual: Node3D
var _player_model_root: Node3D
var _player_torso: Node3D
var _player_torso_rest_rot: Vector3 = Vector3.ZERO
var _player_head: Node3D
var _player_head_rest_rot: Vector3 = Vector3.ZERO
var _player_arm_l: Node3D
var _player_arm_l_rest_rot: Vector3 = Vector3.ZERO
var _player_arm_r: Node3D
var _player_arm_r_rest_rot: Vector3 = Vector3.ZERO
var _player_legs: Array[Node3D] = []
var _player_cape: Node3D
var _player_cape_rest_rot: Vector3 = Vector3.ZERO
var _player_tail: Node3D
var _player_tail_rest_rot: Vector3 = Vector3.ZERO
var _player_is_glb: bool = false
var _player_yaw: float = PI
var _player_walk_phase: float = 0.0
var _player_save_timer: float = 0.0
var _player_moved_dirty: bool = false

# Citizens refs
var _citizens: Array[Dictionary] = [] # { node, visual, legs, arms, torso, target, waypoints, speed, wait, phase, is_glb }

# Build ghost refs
var _ghost_root: Node3D
var _ghost_mesh_holder: Node3D
var _ghost_ring: MeshInstance3D
var _ghost_mat_valid: StandardMaterial3D
var _ghost_mat_invalid: StandardMaterial3D

# HUD Controls
var _cairo_font: Font
var _hud_layer: CanvasLayer
var _root_ctl: Control
var _lbl_title: Label
var _lbl_gold: Label
var _lbl_gems: Label
var _lbl_hearts: Label
var _btn_home: Button
var _btn_time: Button
var _explore_dock: PanelContainer
var _explore_bar: HBoxContainer
var _btn_build: Button
var _btn_arena: Button
var _btn_collection: Button
var _btn_dock_home: Button
var _joystick_root: Control
var _joy_knob: Panel
var _inspect_card: PanelContainer
var _lbl_inspect_name: Label
var _lbl_inspect_level: Label
var _btn_inspect_upgrade: Button
var _btn_inspect_move: Button
var _btn_inspect_back: Button
var _build_bar: PanelContainer
var _lbl_build_status: Label
var _build_cards_box: HBoxContainer
var _btn_build_rotate: Button
var _btn_build_confirm: Button
var _btn_build_cancel: Button
var _build_card_buttons: Dictionary = {} # type_id -> Button


func _gs() -> Node:
	if not is_inside_tree():
		return null
	return get_node_or_null("/root/GameState")


func _loc() -> Node:
	if not is_inside_tree():
		return null
	return get_node_or_null("/root/Localization")


func _tr_text(key: String) -> String:
	var loc: Node = _loc()
	if loc != null:
		return str(loc.call("tr_key", key))
	return key


func _is_ar() -> bool:
	var loc: Node = _loc()
	if loc != null and loc.has_method("is_rtl"):
		return bool(loc.call("is_rtl"))
	var gs: Node = _gs()
	if gs != null:
		return str(gs.get("language")) != "en"
	return true


func _get_hud_font(weight: int = 700, is_numeric: bool = false) -> Font:
	var f: Font = UiTheme.get_numeric_font(weight) if is_numeric else UiTheme.get_font("ar" if _is_ar() else "en", weight)
	if f != null:
		return f
	return _cairo_font


func _get_quality_profile() -> String:
	var gs: Node = _gs()
	if gs != null and gs.has_method("get_quality_profile"):
		var prof: String = str(gs.call("get_quality_profile")).strip_edges().to_lower()
		if prof in ["performance", "balanced", "quality"]:
			return prof
	return "balanced"


func _apply_quality_profile() -> void:
	if not is_inside_tree():
		return
	var profile: String = _get_quality_profile()
	MaterialLib.apply_quality_profile(profile)
	var is_perf: bool = (profile == "performance")
	var is_qual: bool = (profile == "quality")
	var is_compat: bool = OS.has_feature("web") or RenderingServer.get_current_rendering_method() == "gl_compatibility"

	if _sun != null:
		_sun.directional_shadow_max_distance = 58.0
		_sun.shadow_bias = 0.03
		_sun.shadow_normal_bias = 1.2
		_sun.directional_shadow_fade_start = 0.82
		if is_perf:
			_sun.shadow_enabled = false
		elif is_qual:
			_sun.shadow_enabled = true
			_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if is_compat else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
			_sun.shadow_blur = 1.8
		else:
			_sun.shadow_enabled = true
			_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
			_sun.shadow_blur = 1.5

	if _world_env != null and _world_env.environment != null:
		var env: Environment = _world_env.environment
		if is_perf:
			env.fog_enabled = false
			env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
		else:
			env.fog_enabled = true
			env.fog_density = 0.0014
			env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED if is_compat else Environment.REFLECTION_SOURCE_SKY

	var use_caustics: bool = not is_perf
	var nile_mat: Material = _water_caustics_nile if (use_caustics and _water_caustics_nile != null and _water_caustics_nile.shader != null) else _water_mat_nile
	var fountain_mat: Material = _water_caustics_fountain if (use_caustics and _water_caustics_fountain != null and _water_caustics_fountain.shader != null) else _water_mat_fountain
	if _nile_water_mesh != null and is_instance_valid(_nile_water_mesh) and nile_mat != null:
		_nile_water_mesh.material_override = nile_mat
	if _fountain_water_mesh != null and is_instance_valid(_fountain_water_mesh) and fountain_mat != null:
		_fountain_water_mesh.material_override = fountain_mat
	for w_entry: Dictionary in _fountain_glb_water_surfaces:
		var w_mi: Variant = w_entry.get("mesh", null)
		var w_surf: int = int(w_entry.get("surface", 0))
		if w_mi is MeshInstance3D and is_instance_valid(w_mi) and fountain_mat != null:
			(w_mi as MeshInstance3D).set_surface_override_material(w_surf, fountain_mat)

	_apply_ground_pbr_profile(profile)

	for s_entry: Dictionary in _fountain_sparkles:
		var sp: Variant = s_entry.get("node", null)
		if sp is Node3D and is_instance_valid(sp):
			(sp as Node3D).visible = not is_perf


func _apply_ground_pbr_profile(profile: String) -> void:
	var is_perf: bool = (profile == "performance")
	var is_qual: bool = (profile == "quality")
	for entry: Dictionary in _ground_pbr_mats:
		var mat := entry.get("mat", null) as StandardMaterial3D
		if mat == null:
			continue
		if is_perf:
			mat.normal_enabled = false
			mat.roughness_texture = null
			mat.roughness = float(entry["roughness_scalar"])
			mat.ao_enabled = false
			continue
		var n_tex := entry.get("normal_tex", null) as Texture2D
		mat.normal_enabled = (n_tex != null)
		if n_tex != null:
			mat.normal_texture = n_tex
			var base_n: float = float(entry["normal_scale"])
			mat.normal_scale = base_n * 1.15 if is_qual else base_n
		var r_tex := entry.get("roughness_tex", null) as Texture2D
		if r_tex != null:
			mat.roughness_texture = r_tex
			mat.roughness = 1.0
		else:
			mat.roughness_texture = null
			mat.roughness = float(entry["roughness_scalar"])
		var ao_tex := entry.get("ao_tex", null) as Texture2D
		mat.ao_enabled = (ao_tex != null)
		if ao_tex != null:
			mat.ao_texture = ao_tex
			mat.ao_on_uv2 = false
			mat.ao_light_affect = float(entry["ao_light_affect"])


func _ready() -> void:
	schema = SchemaScript.new()
	cam_solver = CameraScript.new()
	var f: Font = _get_hud_font(700)
	if f != null:
		_cairo_font = f
	elif ResourceLoader.exists(FONT_PATH):
		var loaded_font: Resource = load(FONT_PATH)
		if loaded_font is Font:
			_cairo_font = loaded_font

	_init_city_state_from_gamestate()
	_setup_materials()
	_setup_camera_and_lighting()
	_setup_containers()
	_build_environment()
	_build_navigation_region()
	_rebuild_all_buildings()
	_build_player_lion()
	_spawn_citizens()
	_build_selection_ring()
	_build_ghost_holder()
	_build_hud()
	_apply_time_of_day_visuals(current_time_of_day)
	_apply_quality_profile()
	_snap_camera_to_explore_default()
	_refresh_hud()

	var gs: Node = _gs()
	if gs != null and gs.has_signal("state_changed"):
		gs.connect("state_changed", _on_gamestate_changed)
	var loc: Node = _loc()
	if loc != null and loc.has_signal("language_changed"):
		loc.connect("language_changed", _on_language_changed)


func _init_city_state_from_gamestate() -> void:
	var default_city: Dictionary = schema.get_default_city()
	var gs: Node = _gs()
	var saved_city: Dictionary = {}
	if gs != null:
		var cs_var: Variant = gs.get("city_state")
		if typeof(cs_var) == TYPE_DICTIONARY:
			var cs_dict: Dictionary = cs_var
			saved_city = cs_dict.duplicate(true)

	var has_saved_buildings: bool = false
	if typeof(saved_city.get("buildings", null)) == TYPE_ARRAY:
		var saved_arr: Array = saved_city["buildings"]
		has_saved_buildings = saved_arr.size() > 0

	if has_saved_buildings:
		city_state = saved_city
	else:
		city_state = default_city.duplicate(true)
		if gs != null:
			gs.call("update_city_state", city_state)

	var z_var: Variant = city_state.get("unlockedZones", null)
	if typeof(z_var) == TYPE_ARRAY:
		var z_arr: Array = z_var
		unlocked_zones = z_arr.duplicate(true)
	else:
		unlocked_zones = ["core_plaza"]
	if not unlocked_zones.has("core_plaza"):
		unlocked_zones.append("core_plaza")

	var b_var: Variant = city_state.get("buildings", null)
	if typeof(b_var) == TYPE_ARRAY:
		var b_arr: Array = b_var
		buildings = b_arr.duplicate(true)
	else:
		buildings = []

	current_time_of_day = str(city_state.get("timeOfDay", "day"))
	if not current_time_of_day in ["day", "sunset", "night"]:
		current_time_of_day = "day"
	current_visual_style = str(city_state.get("visualStyle", "sandstone_classic"))

	var p_var: Variant = city_state.get("playerPos", null)
	if typeof(p_var) == TYPE_DICTIONARY:
		var pd: Dictionary = p_var
		_player_yaw = float(pd.get("yaw", PI))


func _save_city_state() -> void:
	city_state["buildings"] = buildings.duplicate(true)
	city_state["unlockedZones"] = unlocked_zones.duplicate(true)
	city_state["timeOfDay"] = current_time_of_day
	city_state["visualStyle"] = current_visual_style
	if _player_body != null:
		city_state["playerPos"] = {
			"x": _player_body.position.x,
			"z": _player_body.position.z,
			"yaw": _player_yaw,
		}
	var gs: Node = _gs()
	if gs != null:
		gs.call("update_city_state", city_state)


func _register_ground_pbr_mat(
	mat: StandardMaterial3D,
	normal_tex: Texture2D,
	normal_scale: float,
	roughness_tex: Texture2D,
	roughness_scalar: float,
	ao_tex: Texture2D = null,
	ao_light_affect: float = 0.0
) -> StandardMaterial3D:
	_ground_pbr_mats.append({
		"mat": mat,
		"normal_tex": normal_tex,
		"normal_scale": normal_scale,
		"roughness_tex": roughness_tex,
		"roughness_scalar": roughness_scalar,
		"ao_tex": ao_tex,
		"ao_light_affect": ao_light_affect,
	})
	return mat


func _make_kingdom_sandstone_mat(
	albedo_color: Color,
	uv_scale: Vector3,
	normal_scale: float = 0.78,
	roughness_scalar: float = 0.84,
	ao_light_affect: float = 0.26
) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	var alb_tex: Texture2D = MaterialLib.get_texture(MaterialLib.TEX_SANDSTONE_EGY)
	m.albedo_color = albedo_color
	m.roughness = roughness_scalar
	m.metallic = 0.02
	m.uv1_scale = uv_scale
	if alb_tex != null:
		m.albedo_texture = alb_tex
		return _register_ground_pbr_mat(
			m,
			MaterialLib.get_texture(MaterialLib.TEX_SANDSTONE_N),
			normal_scale,
			MaterialLib.get_texture(MaterialLib.TEX_SANDSTONE_R),
			roughness_scalar,
			MaterialLib.get_texture(MaterialLib.TEX_SANDSTONE_AO),
			ao_light_affect
		)
	m.albedo_texture = _make_plaza_tile_texture()
	return m


func _make_kingdom_stone_mat(
	albedo_color: Color,
	uv_scale: Vector3,
	roughness_scalar: float = 0.85,
	normal_scale: float = 0.55,
	use_roughness_tex: bool = true
) -> StandardMaterial3D:
	var m := _make_mat(albedo_color, roughness_scalar, 0.02)
	m.uv1_scale = uv_scale
	var r_tex: Texture2D = MaterialLib.get_texture(MaterialLib.TEX_STONE_R) if use_roughness_tex else null
	return _register_ground_pbr_mat(
		m,
		MaterialLib.get_texture(MaterialLib.TEX_STONE_N),
		normal_scale,
		r_tex,
		roughness_scalar
	)


func _setup_materials() -> void:
	_ground_pbr_mats.clear()

	_water_mat_nile = StandardMaterial3D.new()
	_water_mat_nile.albedo_color = Color(0.06, 0.44, 0.66, 0.94)
	_water_mat_nile.roughness = 0.14
	_water_mat_nile.metallic = 0.25
	_water_mat_nile.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_water_mat_nile.emission_enabled = true
	_water_mat_nile.emission = Color(0.04, 0.26, 0.42)
	_water_mat_nile.emission_energy_multiplier = 0.28

	_water_mat_fountain = StandardMaterial3D.new()
	_water_mat_fountain.albedo_color = Color(0.10, 0.78, 0.86, 0.88)
	_water_mat_fountain.roughness = 0.08
	_water_mat_fountain.metallic = 0.18
	_water_mat_fountain.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_water_mat_fountain.emission_enabled = true
	_water_mat_fountain.emission = Color(0.08, 0.58, 0.68)
	_water_mat_fountain.emission_energy_multiplier = 0.35

	_water_caustics_nile = MaterialLib.create_water_caustics_material(
		Color(0.05, 0.36, 0.56, 0.94),
		Color(0.12, 0.62, 0.72, 0.94),
		0.24,
		0.038
	)
	_water_caustics_nile.set_shader_parameter("uv_scale", 8.0)

	_water_caustics_fountain = MaterialLib.create_water_caustics_material(
		Color(0.08, 0.58, 0.72, 0.88),
		Color(0.18, 0.80, 0.86, 0.88),
		0.28,
		0.055
	)
	_water_caustics_fountain.set_shader_parameter("uv_scale", 3.2)

	_sandstone_road_mat = _make_kingdom_sandstone_mat(
		Color(0.95, 0.86, 0.70),
		Vector3(1.0, 1.0, 1.0),
		0.72,
		0.78,
		0.24
	)

	_ghost_mat_valid = StandardMaterial3D.new()
	_ghost_mat_valid.albedo_color = Color(0.16, 0.88, 0.42, 0.56)
	_ghost_mat_valid.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost_mat_valid.emission_enabled = true
	_ghost_mat_valid.emission = Color(0.10, 0.78, 0.32)
	_ghost_mat_valid.emission_energy_multiplier = 0.65

	_ghost_mat_invalid = StandardMaterial3D.new()
	_ghost_mat_invalid.albedo_color = Color(0.95, 0.20, 0.24, 0.58)
	_ghost_mat_invalid.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost_mat_invalid.emission_enabled = true
	_ghost_mat_invalid.emission = Color(0.88, 0.14, 0.18)
	_ghost_mat_invalid.emission_energy_multiplier = 0.72


func _setup_camera_and_lighting() -> void:
	_camera = Camera3D.new()
	_camera.name = "KingdomCamera3D"
	_camera.fov = 48.0
	_camera.near = 0.2
	_camera.far = 220.0
	add_child(_camera)

	var is_compat: bool = OS.has_feature("web") or RenderingServer.get_current_rendering_method() == "gl_compatibility"

	_world_env = WorldEnvironment.new()
	_world_env.name = "KingdomWorldEnv"
	var env := Environment.new()
	var sky := Sky.new()
	_sky_mat = ProceduralSkyMaterial.new()
	sky.sky_material = _sky_mat
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.72, 0.78, 0.86)
	env.ambient_light_energy = 0.24
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED if is_compat else Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.76
	env.fog_enabled = true
	env.fog_density = 0.0014
	_world_env.environment = env
	add_child(_world_env)

	_sun = DirectionalLight3D.new()
	_sun.name = "SunLight"
	_sun.shadow_enabled = true
	_sun.directional_shadow_max_distance = 58.0
	_sun.shadow_bias = 0.03
	_sun.shadow_normal_bias = 1.2
	_sun.directional_shadow_fade_start = 0.82
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_sun.shadow_blur = 1.5
	add_child(_sun)

	_fill_light = DirectionalLight3D.new()
	_fill_light.name = "FillLight"
	_fill_light.shadow_enabled = false
	add_child(_fill_light)


func _setup_containers() -> void:
	_env_root = Node3D.new()
	_env_root.name = "EnvironmentRoot"
	add_child(_env_root)

	_buildings_root = Node3D.new()
	_buildings_root.name = "BuildingsRoot"
	add_child(_buildings_root)

	_citizens_root = Node3D.new()
	_citizens_root.name = "CitizensRoot"
	add_child(_citizens_root)


func _make_mat(color: Color, roughness: float = 0.75, metallic: float = 0.0, emissive: Color = Color.BLACK, emit_energy: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	if emit_energy > 0.0:
		m.emission_enabled = true
		m.emission = emissive
		m.emission_energy_multiplier = emit_energy
	return m


func _load_glb_scene(type_id: String) -> PackedScene:
	if _glb_cache.has(type_id):
		var cached: Variant = _glb_cache[type_id]
		if cached is PackedScene:
			return cached as PackedScene
		return null
	if not GLB_MAP.has(type_id):
		return null
	var path: String = str(GLB_MAP[type_id])
	if not ResourceLoader.exists(path):
		return null
	var res: Resource = load(path)
	if res is PackedScene:
		_glb_cache[type_id] = res
		return res as PackedScene
	return null


func _instantiate_glb(type_id: String) -> Node3D:
	var scene: PackedScene = _load_glb_scene(type_id)
	if scene == null:
		return null
	var inst: Node = scene.instantiate()
	if inst is Node3D:
		return inst as Node3D
	if inst != null:
		inst.queue_free()
	return null


func _load_glb_path(cache_key: String, path: String) -> PackedScene:
	if _glb_cache.has(cache_key):
		var cached: Variant = _glb_cache[cache_key]
		if cached is PackedScene:
			return cached as PackedScene
		return null
	if not ResourceLoader.exists(path):
		return null
	var res: Resource = load(path)
	if res is PackedScene:
		_glb_cache[cache_key] = res
		return res as PackedScene
	return null


func _instantiate_glb_path(cache_key: String, path: String) -> Node3D:
	var scene: PackedScene = _load_glb_path(cache_key, path)
	if scene == null:
		return null
	var inst: Node = scene.instantiate()
	if inst is Node3D:
		return inst as Node3D
	if inst != null:
		inst.queue_free()
	return null


func _compute_node_aabb(node: Node, include_root_xform: bool = false) -> Dictionary:
	var state := {"valid": false, "min": Vector3.ZERO, "max": Vector3.ZERO}
	var start_xf: Transform3D = (node as Node3D).transform if (include_root_xform and node is Node3D) else Transform3D.IDENTITY
	_accumulate_mesh_aabb(node, start_xf, true, state)
	var mn: Vector3 = state["min"] as Vector3
	var mx: Vector3 = state["max"] as Vector3
	return {
		"valid": bool(state["valid"]),
		"min": mn,
		"max": mx,
		"size": mx - mn,
		"center": (mn + mx) * 0.5,
	}


func _accumulate_mesh_aabb(node: Node, parent_xf: Transform3D, is_root: bool, out: Dictionary) -> void:
	var cur_xf: Transform3D = parent_xf
	if not is_root and node is Node3D:
		cur_xf = parent_xf * (node as Node3D).transform
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh != null:
			var aabb: AABB = mi.mesh.get_aabb()
			for i: int in range(8):
				var corner: Vector3 = cur_xf * aabb.get_endpoint(i)
				if not bool(out["valid"]):
					out["min"] = corner
					out["max"] = corner
					out["valid"] = true
				else:
					out["min"] = (out["min"] as Vector3).min(corner)
					out["max"] = (out["max"] as Vector3).max(corner)
	for child: Node in node.get_children():
		_accumulate_mesh_aabb(child, cur_xf, false, out)


func _get_soft_shadow_texture() -> Texture2D:
	if _soft_shadow_tex != null:
		return _soft_shadow_tex
	var size: int = 64
	var img: Image = Image.create(size, size, false, Image.FORMAT_RGBA8)
	var half: float = float(size - 1) * 0.5
	for y: int in range(size):
		for x: int in range(size):
			var dx: float = (float(x) - half) / half
			var dy: float = (float(y) - half) / half
			var r: float = sqrt(dx * dx + dy * dy)
			var a: float = clampf(1.0 - r, 0.0, 1.0)
			a = a * a * 0.44
			img.set_pixel(x, y, Color(0.08, 0.05, 0.02, a))
	_soft_shadow_tex = ImageTexture.create_from_image(img)
	return _soft_shadow_tex


func _make_contact_shadow(radius: float, y_pos: float = 0.014) -> MeshInstance3D:
	var shadow := MeshInstance3D.new()
	var qm := PlaneMesh.new()
	qm.size = Vector2(radius * 2.0, radius * 2.0)
	var sm := StandardMaterial3D.new()
	sm.albedo_texture = _get_soft_shadow_texture()
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	qm.material = sm
	shadow.mesh = qm
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shadow.position.y = y_pos
	return shadow


func _make_plaza_tile_texture() -> Texture2D:
	var sz: int = 128
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var base := Color(0.89, 0.81, 0.66)
	var alt := Color(0.85, 0.77, 0.61)
	var grout := Color(0.75, 0.66, 0.50)
	for y: int in range(sz):
		for x: int in range(sz):
			var gx: int = x % 64
			var gy: int = y % 64
			var col: Color = base if (((x / 64) + (y / 64)) % 2 == 0) else alt
			if gx <= 1 or gy <= 1 or gx >= 63 or gy >= 63:
				col = grout
			elif gx == 2 or gy == 2:
				col = col.lightened(0.06)
			else:
				var noise: float = sin(float(x) * 0.23) * cos(float(y) * 0.19) * 0.014
				col = Color(clampf(col.r + noise, 0.0, 1.0), clampf(col.g + noise * 0.9, 0.0, 1.0), clampf(col.b + noise * 0.7, 0.0, 1.0))
			img.set_pixel(x, y, col)
	var tex := ImageTexture.create_from_image(img)
	return tex


func _make_joy_pad_texture() -> Texture2D:
	var sz: int = 256
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half: float = float(sz - 1) * 0.5
	for y: int in range(sz):
		for x: int in range(sz):
			var dx: float = (float(x) - half) / half
			var dy: float = (float(y) - half) / half
			var r: float = sqrt(dx * dx + dy * dy)
			if r > 1.0:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			var ang: float = atan2(dy, dx)
			var col := Color(0, 0, 0, 0)
			if r >= 0.94:
				# Crisp sunlit gold outer rim with soft anti-aliased edge
				var rim_a: float = clampf((1.0 - r) * 32.0, 0.0, 1.0)
				col = Color(0.98, 0.80, 0.24, 0.92 * rim_a)
			elif r >= 0.91:
				col = Color(1.0, 0.96, 0.80, 0.72)
			else:
				# Frosted sunlit glass disc
				var grad: float = clampf(0.28 + (1.0 - r) * 0.14 - dy * 0.08, 0.20, 0.48)
				col = Color(0.76, 0.80, 0.88, grad)
				# Delicate concentric dashed ring matching approved reference
				if absf(r - 0.65) < 0.014:
					if fposmod(ang + PI, TAU / 24.0) < (TAU / 38.0):
						col = Color(1.0, 0.98, 0.90, 0.72)
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)


func _make_joy_knob_texture() -> Texture2D:
	var sz: int = 128
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half: float = float(sz - 1) * 0.5
	for y: int in range(sz):
		for x: int in range(sz):
			var dx: float = (float(x) - half) / half
			var dy: float = (float(y) - half) / half
			var r: float = sqrt(dx * dx + dy * dy)
			if r > 1.0:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			var col := Color(0, 0, 0, 0)
			if r >= 0.88:
				var ea: float = clampf((1.0 - r) * 20.0, 0.0, 1.0)
				col = Color(1.0, 0.97, 0.84, 0.96 * ea)
			else:
				# 3D sunlit radial golden orb gradient with upper-left specular dome
				var sdx: float = dx + 0.12
				var sdy: float = dy + 0.24
				var sr: float = clampf(sqrt(sdx * sdx + sdy * sdy), 0.0, 1.2)
				var glow: float = clampf(1.0 - sr * 0.85, 0.0, 1.0)
				var r_c: float = lerpf(0.95, 1.0, glow)
				var g_c: float = lerpf(0.64, 0.95, glow)
				var b_c: float = lerpf(0.06, 0.56, glow * glow)
				# Soft crisp glossy highlight crescent near top
				var hx: float = dx * 1.15
				var hy: float = (dy + 0.34) * 2.1
				var hr: float = sqrt(hx * hx + hy * hy)
				if hr < 0.72:
					var ha: float = (1.0 - hr / 0.72) * 0.55
					r_c = lerpf(r_c, 1.0, ha)
					g_c = lerpf(g_c, 1.0, ha)
					b_c = lerpf(b_c, 0.92, ha)
				col = Color(r_c, g_c, b_c, 1.0)
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)


func _build_environment() -> void:
	# 1. Vast golden Egyptian desert terrain (matte sand with subtle wind-ripple normal)
	var desert := MeshInstance3D.new()
	var d_mesh := BoxMesh.new()
	d_mesh.size = Vector3(200.0, 0.2, 200.0)
	d_mesh.material = _make_kingdom_stone_mat(Color(0.87, 0.72, 0.49), Vector3(26.0, 26.0, 1.0), 0.94, 0.30, false)
	desert.mesh = d_mesh
	desert.position = Vector3(0.0, -0.18, 0.0)
	_env_root.add_child(desert)

	# 2. Emerald oasis lawn skirt surrounding the plaza
	var lawn := MeshInstance3D.new()
	var l_mesh := BoxMesh.new()
	l_mesh.size = Vector3(58.0, 0.08, 60.0)
	l_mesh.material = _make_mat(Color(0.26, 0.60, 0.30), 0.88)
	lawn.mesh = l_mesh
	lawn.position = Vector3(-2.5, -0.07, 0.0)
	_env_root.add_child(lawn)

	# 3. Core Plaza sunlit sandstone courtyard matching core_plaza [-17.5..13.5] x [-17.5..17.5]
	var is_compat_k: bool = OS.has_feature("web") or RenderingServer.get_current_rendering_method() == "gl_compatibility"
	var plaza := MeshInstance3D.new()
	var p_mesh := BoxMesh.new()
	p_mesh.size = Vector3(31.0, 0.06, 35.0)
	p_mesh.material = _make_kingdom_sandstone_mat(
		Color(0.96, 0.91, 0.82),
		Vector3(16.0, 18.0, 1.0),
		0.52,
		0.86,
		0.18
	)
	plaza.mesh = p_mesh
	plaza.position = Vector3(-2.0, -0.03, 0.0)
	_env_root.add_child(plaza)

	# Decorative sandstone curb framing core_plaza
	var curb_x_mat: StandardMaterial3D = _make_kingdom_stone_mat(Color(0.76, 0.62, 0.40), Vector3(7.8, 0.2, 1.0), 0.82, 0.52, true)
	var curb_z_mat: StandardMaterial3D = _make_kingdom_stone_mat(Color(0.76, 0.62, 0.40), Vector3(0.2, 8.8, 1.0), 0.82, 0.52, true)
	_add_curb_strip(Vector3(-2.0, 0.03, -17.5), Vector3(31.4, 0.14, 0.55), curb_x_mat)
	_add_curb_strip(Vector3(-2.0, 0.03, 17.5), Vector3(31.4, 0.14, 0.55), curb_x_mat)
	_add_curb_strip(Vector3(-17.5, 0.03, 0.0), Vector3(0.55, 0.14, 35.4), curb_z_mat)
	_add_curb_strip(Vector3(13.5, 0.03, 0.0), Vector3(0.55, 0.14, 35.4), curb_z_mat)

	# Mosaic radial medallion ring around central fountain (cleanly tiered above spokes)
	var medallion := MeshInstance3D.new()
	var med_mesh := CylinderMesh.new()
	med_mesh.top_radius = 4.65
	med_mesh.bottom_radius = 4.75
	med_mesh.height = 0.022
	med_mesh.radial_segments = 48
	med_mesh.material = _make_kingdom_sandstone_mat(
		Color(0.94, 0.88, 0.76),
		Vector3(3.6, 3.6, 1.0),
		0.48,
		0.80,
		0.16
	)
	medallion.mesh = med_mesh
	medallion.position = Vector3(0.0, 0.008, 0.0)
	_env_root.add_child(medallion)

	var gold_ring_mat: StandardMaterial3D = _make_mat(Color(0.92, 0.70, 0.16), 0.36, 0.26 if is_compat_k else 0.58)
	var gold_inner_ring := MeshInstance3D.new()
	var gir_mesh := TorusMesh.new()
	gir_mesh.inner_radius = 3.22
	gir_mesh.outer_radius = 3.52
	gir_mesh.material = gold_ring_mat
	gold_inner_ring.mesh = gir_mesh
	gold_inner_ring.position = Vector3(0.0, 0.020, 0.0)
	gold_inner_ring.scale = Vector3(1.0, 0.14, 1.0)
	_env_root.add_child(gold_inner_ring)

	var lapis_ring := MeshInstance3D.new()
	var lr_mesh := TorusMesh.new()
	lr_mesh.inner_radius = 3.52
	lr_mesh.outer_radius = 3.96
	lr_mesh.material = _make_mat(Color(0.08, 0.30, 0.76), 0.50, 0.14)
	lapis_ring.mesh = lr_mesh
	lapis_ring.position = Vector3(0.0, 0.021, 0.0)
	lapis_ring.scale = Vector3(1.0, 0.14, 1.0)
	_env_root.add_child(lapis_ring)

	# Radial golden sun-ray spokes cleanly starting OUTSIDE the medallion rim (no seam clipping)
	var spoke_mat: StandardMaterial3D = _make_kingdom_stone_mat(Color(0.84, 0.71, 0.47), Vector3(0.35, 1.4, 1.0), 0.78, 0.38, true)
	for s_i: int in range(8):
		var sa: float = (TAU / 8.0) * float(s_i)
		var spoke := MeshInstance3D.new()
		var sp_bm := BoxMesh.new()
		sp_bm.size = Vector3(0.30, 0.012, 2.45)
		sp_bm.material = spoke_mat
		spoke.mesh = sp_bm
		spoke.position = Vector3(sin(sa) * 5.95, 0.006, cos(sa) * 5.95)
		spoke.rotation.y = sa
		_env_root.add_child(spoke)

	# Royal North-South avenue carpet cleanly starting outside medallion perimeter (z <= -4.75)
	var gold_trim_mat: StandardMaterial3D = _make_mat(Color(0.92, 0.72, 0.20), 0.38, 0.28 if is_compat_k else 0.62)
	_add_curb_strip(Vector3(0.0, 0.012, -7.45), Vector3(2.8, 0.022, 5.2), _make_mat(Color(0.09, 0.31, 0.78), 0.54))
	_add_curb_strip(Vector3(-1.45, 0.014, -7.45), Vector3(0.16, 0.026, 5.2), gold_trim_mat)
	_add_curb_strip(Vector3(1.45, 0.014, -7.45), Vector3(0.16, 0.026, 5.2), gold_trim_mat)
	_add_curb_strip(Vector3(0.0, 0.014, -4.85), Vector3(3.06, 0.026, 0.16), gold_trim_mat)
	var south_avenue_mat: StandardMaterial3D = _make_kingdom_sandstone_mat(
		Color(0.92, 0.84, 0.70),
		Vector3(2.0, 6.0, 1.0),
		0.56,
		0.82,
		0.18
	)
	_add_curb_strip(Vector3(0.0, 0.010, 10.6), Vector3(2.6, 0.016, 11.4), south_avenue_mat)
	_add_curb_strip(Vector3(-1.35, 0.012, 10.6), Vector3(0.14, 0.020, 11.4), gold_trim_mat)
	_add_curb_strip(Vector3(1.35, 0.012, 10.6), Vector3(0.14, 0.020, 11.4), gold_trim_mat)

	# Subtle dashed/outlined boundaries for expandable zones
	var zone_mat: StandardMaterial3D = _make_mat(Color(0.95, 0.78, 0.28), 0.5, 0.4)
	for z_var: Variant in schema.get_zones():
		if typeof(z_var) != TYPE_DICTIONARY:
			continue
		var zd: Dictionary = z_var
		if str(zd.get("id", "")) == "core_plaza":
			continue
		var zminx: float = float(zd.get("minX", 0.0))
		var zmaxx: float = float(zd.get("maxX", 0.0))
		var zminz: float = float(zd.get("minZ", 0.0))
		var zmaxz: float = float(zd.get("maxZ", 0.0))
		var cx: float = (zminx + zmaxx) * 0.5
		var cz: float = (zminz + zmaxz) * 0.5
		var zw: float = zmaxx - zminx
		var zd_len: float = zmaxz - zminz
		_add_curb_strip(Vector3(cx, -0.01, zminz), Vector3(zw, 0.04, 0.16), zone_mat)
		_add_curb_strip(Vector3(cx, -0.01, zmaxz), Vector3(zw, 0.04, 0.16), zone_mat)
		_add_curb_strip(Vector3(zminx, -0.01, cz), Vector3(0.16, 0.04, zd_len), zone_mat)
		_add_curb_strip(Vector3(zmaxx, -0.01, cz), Vector3(0.16, 0.04, zd_len), zone_mat)

	# 4. Central Royal Fountain + turquoise water discs at y=0.725 & y=2.13 + 8 lotus blooms
	_build_central_fountain()

	# 5. Distant flanking stepped Giza Pyramids & perimeter desert dunes
	_build_giza_pyramids()

	# 6. Shimmering Nile River & 3 gliding white-sailed feluccas
	_build_nile_and_feluccas()

	# 7. Oasis Palm Trees & Royal Street Lantern Posts
	_build_palms_and_lanterns()


func _add_curb_strip(pos: Vector3, size: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = mat
	mi.mesh = bm
	mi.position = pos
	_env_root.add_child(mi)


func _build_central_fountain() -> void:
	var fountain_root := Node3D.new()
	fountain_root.name = "CentralFountain"
	_env_root.add_child(fountain_root)

	_fountain_crystals.clear()
	_fountain_ripples.clear()
	_fountain_sparkles.clear()
	_fountain_glb_water_surfaces.clear()

	var water_y: float = 0.74
	var water_radius: float = 2.24
	var crystal_top_y: float = 3.2

	var glb: Node3D = _instantiate_glb("crystal_fountain")
	if glb != null:
		var raw_b: Dictionary = _compute_node_aabb(glb)
		var raw_sz: Vector3 = raw_b["size"] as Vector3
		var raw_mn: Vector3 = raw_b["min"] as Vector3
		var raw_diam: float = maxf(0.1, maxf(raw_sz.x, raw_sz.z))
		var target_diam: float = 5.4
		var s: float = target_diam / raw_diam
		glb.scale = Vector3.ONE * s
		glb.position = Vector3(0.0, -raw_mn.y * s, 0.0)
		fountain_root.add_child(glb)

		# Upgrade fountain materials & collect crystal spires for bob/spin/shimmer animation
		var stack: Array[Node] = [glb]
		var crys_idx: int = 0
		while not stack.is_empty():
			var cur: Node = stack.pop_back()
			if cur is MeshInstance3D:
				var mi: MeshInstance3D = cur as MeshInstance3D
				if mi.mesh != null:
					var m_count: int = mi.mesh.get_surface_count()
					var is_crystal: bool = false
					var crystal_mat: StandardMaterial3D = null
					var mat_name_low: String = ""
					for si: int in range(m_count):
						var orig_m: Material = mi.mesh.surface_get_material(si)
						if orig_m is StandardMaterial3D:
							var sm_orig: StandardMaterial3D = orig_m as StandardMaterial3D
							var mname: String = sm_orig.resource_name
							mat_name_low = mname.to_lower()
							if mname == "K_Water":
								mi.set_surface_override_material(si, _water_mat_fountain)
								_fountain_glb_water_surfaces.append({"mesh": mi, "surface": si})
								var wb: Dictionary = _compute_node_aabb(mi, true)
								if bool(wb["valid"]):
									var wmax: Vector3 = wb["max"] as Vector3
									var wsz: Vector3 = wb["size"] as Vector3
									water_y = (wmax.y * s) + glb.position.y
									water_radius = maxf(wsz.x, wsz.z) * 0.5 * s
							elif mname == "K_CyanGlow":
								var cm_dup: StandardMaterial3D = sm_orig.duplicate() as StandardMaterial3D
								cm_dup.albedo_color = Color(0.14, 0.82, 0.98, 0.94)
								cm_dup.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
								cm_dup.roughness = 0.08
								cm_dup.metallic = 0.24
								cm_dup.emission_enabled = true
								cm_dup.emission = Color(0.08, 0.72, 0.94)
								cm_dup.emission_energy_multiplier = 0.36
								mi.set_surface_override_material(si, cm_dup)
								is_crystal = true
								crystal_mat = cm_dup
							elif mname == "K_AmethystGlow":
								var am_dup: StandardMaterial3D = sm_orig.duplicate() as StandardMaterial3D
								am_dup.albedo_color = Color(0.56, 0.34, 0.78, 0.94)
								am_dup.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
								am_dup.roughness = 0.14
								am_dup.metallic = 0.16
								am_dup.emission_enabled = true
								am_dup.emission = Color(0.46, 0.24, 0.68)
								am_dup.emission_energy_multiplier = 0.14
								mi.set_surface_override_material(si, am_dup)
								is_crystal = true
								crystal_mat = am_dup
							elif mname == "K_Gold":
								var is_c_gold: bool = OS.has_feature("web") or RenderingServer.get_current_rendering_method() == "gl_compatibility"
								var gm_dup: StandardMaterial3D = sm_orig.duplicate() as StandardMaterial3D
								gm_dup.albedo_color = Color(0.92, 0.68, 0.16)
								gm_dup.metallic = 0.26 if is_c_gold else 0.45
								gm_dup.roughness = 0.28 if is_c_gold else 0.22
								gm_dup.emission_enabled = true
								gm_dup.emission = Color(0.88, 0.62, 0.10)
								gm_dup.emission_energy_multiplier = 0.10
								mi.set_surface_override_material(si, gm_dup)
							elif mname == "K_Marble":
								var mb_dup: StandardMaterial3D = sm_orig.duplicate() as StandardMaterial3D
								mb_dup.albedo_color = Color(0.92, 0.85, 0.72)
								mb_dup.roughness = 0.36
								mi.set_surface_override_material(si, mb_dup)
					if is_crystal:
						var cb: Dictionary = _compute_node_aabb(mi, true)
						var cmax: Vector3 = cb["max"] as Vector3
						var cctr: Vector3 = cb["center"] as Vector3
						var is_ctr: bool = (absf(cctr.x) < 0.08 and absf(cctr.z) < 0.08 and cmax.y > 1.8)
						if is_ctr:
							# Slightly trim tall central spire so the Royal Palace doorway reads clearly behind it
							mi.scale.y *= 0.68
							mi.position.y *= 0.72
							cmax.y = cmax.y * 0.68
						var c_world_y_max: float = (cmax.y * s) + glb.position.y
						crystal_top_y = maxf(crystal_top_y, c_world_y_max)
						_fountain_crystals.append({
							"node": mi,
							"base_y": mi.position.y,
							"phase": float(crys_idx) * 0.92,
							"is_center": is_ctr,
							"mat": crystal_mat,
							"base_emit": 0.36 if mat_name_low.contains("cyan") else 0.30,
						})
						crys_idx += 1
			for child: Node in cur.get_children():
				stack.append(child)
	else:
		var base := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 2.6
		cm.bottom_radius = 2.7
		cm.height = 0.74
		cm.material = _make_mat(Color(0.88, 0.77, 0.56), 0.72)
		base.mesh = cm
		base.position.y = 0.37
		fountain_root.add_child(base)

	# Shimmering raised turquoise water overlay disc right at basin water level
	var lower_water := MeshInstance3D.new()
	var lw_mesh := CylinderMesh.new()
	lw_mesh.top_radius = water_radius - 0.04
	lw_mesh.bottom_radius = water_radius - 0.04
	lw_mesh.height = 0.03
	lw_mesh.radial_segments = 40
	lw_mesh.material = _water_mat_fountain
	lower_water.mesh = lw_mesh
	lower_water.position = Vector3(0.0, water_y - 0.004, 0.0)
	fountain_root.add_child(lower_water)
	_fountain_water_mesh = lower_water

	# Animated water ripple rings radiating gently above the turquoise basin
	for r_i: int in range(2):
		var ring_mat := StandardMaterial3D.new()
		ring_mat.albedo_color = Color(0.82, 0.98, 1.0, 0.65)
		ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var ring := MeshInstance3D.new()
		var r_tor := TorusMesh.new()
		r_tor.inner_radius = 0.96
		r_tor.outer_radius = 1.02
		r_tor.rings = 32
		r_tor.ring_segments = 8
		r_tor.material = ring_mat
		ring.mesh = r_tor
		ring.position = Vector3(0.0, water_y + 0.022, 0.0)
		ring.scale = Vector3(1.0, 0.14, 1.0)
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fountain_root.add_child(ring)
		_fountain_ripples.append({
			"node": ring,
			"mat": ring_mat,
			"phase": float(r_i) * 0.5,
		})

	# Subtle magical shimmering mist plume rising near crystal apex
	_fountain_jet = MeshInstance3D.new()
	var jet_mesh := CylinderMesh.new()
	jet_mesh.top_radius = 0.28
	jet_mesh.bottom_radius = 0.08
	jet_mesh.height = 0.85
	var jet_mat: StandardMaterial3D = _make_mat(Color(0.62, 0.96, 1.0, 0.42), 0.08, 0.0, Color(0.45, 0.92, 1.0), 0.85)
	jet_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	jet_mesh.material = jet_mat
	_fountain_jet.mesh = jet_mesh
	_fountain_jet.position = Vector3(0.0, minf(crystal_top_y + 0.25, 4.35), 0.0)
	_fountain_jet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fountain_root.add_child(_fountain_jet)

	# 10 orbiting cyan & gold water-ring sparkle motes
	var spark_cyan: StandardMaterial3D = _make_mat(Color(0.65, 0.98, 1.0), 0.05, 0.0, Color(0.45, 0.95, 1.0), 2.2)
	spark_cyan.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var spark_gold: StandardMaterial3D = _make_mat(Color(1.0, 0.92, 0.46), 0.05, 0.0, Color(1.0, 0.84, 0.28), 2.0)
	spark_gold.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var spark_mesh := SphereMesh.new()
	spark_mesh.radius = 0.055
	spark_mesh.height = 0.11
	spark_mesh.radial_segments = 8
	spark_mesh.rings = 4
	for sp_i: int in range(10):
		var sp := MeshInstance3D.new()
		sp.mesh = spark_mesh
		sp.material_override = spark_cyan if (sp_i % 2 == 0) else spark_gold
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fountain_root.add_child(sp)
		_fountain_sparkles.append({
			"node": sp,
			"radius": 1.35 + float(sp_i % 3) * 0.38,
			"speed": (0.75 + float(sp_i % 4) * 0.22) * (1.0 if sp_i % 2 == 0 else -1.0),
			"height": water_y + 0.25 + float(sp_i % 5) * 0.52,
			"phase": float(sp_i) * (TAU / 10.0),
		})

	# 8 blooming coral-pink & gold lotus petals floating around outer basin water ring
	var pad_mat: StandardMaterial3D = _make_mat(Color(0.14, 0.56, 0.28), 0.72)
	var petal_mat: StandardMaterial3D = _make_mat(Color(0.98, 0.44, 0.62), 0.40, 0.0, Color(0.95, 0.35, 0.54), 0.18)
	var gold_mat: StandardMaterial3D = _make_mat(Color(1.0, 0.84, 0.18), 0.24, 0.78, Color(1.0, 0.78, 0.12), 0.22)

	for i: int in range(8):
		var angle: float = (TAU / 8.0) * float(i) + 0.22
		var rad: float = 1.94 if (i % 2 == 0) else 1.80
		var lotus := Node3D.new()
		lotus.name = "LotusBloom_%d" % i
		lotus.position = Vector3(cos(angle) * rad, water_y + 0.032, sin(angle) * rad)
		lotus.rotation.y = -angle
		lotus.scale = Vector3.ONE * 0.82

		var pad := MeshInstance3D.new()
		var pm := CylinderMesh.new()
		pm.top_radius = 0.27
		pm.bottom_radius = 0.27
		pm.height = 0.025
		pm.radial_segments = 12
		pm.material = pad_mat
		pad.mesh = pm
		lotus.add_child(pad)

		for p_idx: int in range(6):
			var pa: float = (TAU / 6.0) * float(p_idx)
			var petal := MeshInstance3D.new()
			var spm := SphereMesh.new()
			spm.radius = 0.11
			spm.height = 0.18
			spm.material = petal_mat
			petal.mesh = spm
			petal.scale = Vector3(0.75, 0.45, 1.35)
			petal.position = Vector3(cos(pa) * 0.11, 0.06, sin(pa) * 0.11)
			petal.rotation = Vector3(-0.35, -pa + PI * 0.5, 0.0)
			lotus.add_child(petal)

		var core := MeshInstance3D.new()
		var cm2 := SphereMesh.new()
		cm2.radius = 0.075
		cm2.height = 0.12
		cm2.material = gold_mat
		core.mesh = cm2
		core.position.y = 0.09
		lotus.add_child(core)

		fountain_root.add_child(lotus)
		_lotus_blooms.append({
			"node": lotus,
			"base_y": water_y + 0.032,
			"phase": float(i) * 0.78,
		})


func _build_giza_pyramids() -> void:
	var pyr_specs: Array = [
		{"pos": Vector3(-36.0, 0.0, -56.0), "base": 28.0, "tiers": 7, "tier_h": 3.0},
		{"pos": Vector3(0.0, 0.0, -68.0), "base": 36.0, "tiers": 9, "tier_h": 3.1},
		{"pos": Vector3(38.0, 0.0, -54.0), "base": 24.0, "tiers": 6, "tier_h": 2.9},
	]
	var stone_a: StandardMaterial3D = _make_mat(Color(0.86, 0.69, 0.43), 0.90)
	var stone_b: StandardMaterial3D = _make_mat(Color(0.80, 0.63, 0.37), 0.92)
	var cap_gold: StandardMaterial3D = _make_mat(Color(1.0, 0.82, 0.22), 0.22, 0.88, Color(1.0, 0.74, 0.15), 0.25)

	for p_idx: int in range(pyr_specs.size()):
		var ps: Dictionary = pyr_specs[p_idx]
		var pnode := Node3D.new()
		pnode.name = "SteppedPyramid_%d" % p_idx
		pnode.position = ps["pos"] as Vector3
		var base_w: float = float(ps["base"])
		var tiers: int = int(ps["tiers"])
		var tier_h: float = float(ps["tier_h"])
		for t: int in range(tiers):
			var frac: float = float(t) / float(tiers)
			var w: float = lerpf(base_w, base_w * 0.16, frac)
			var box := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(w, tier_h, w)
			bm.material = stone_a if (t % 2 == 0) else stone_b
			box.mesh = bm
			box.position.y = (float(t) + 0.5) * tier_h
			pnode.add_child(box)
		# Golden pyramidion apex cap
		var apex := MeshInstance3D.new()
		var am := CylinderMesh.new()
		am.top_radius = 0.05
		am.bottom_radius = base_w * 0.11
		am.height = tier_h * 1.15
		am.radial_segments = 4
		am.material = cap_gold
		apex.mesh = am
		apex.rotation_degrees.y = 45.0
		apex.position.y = float(tiers) * tier_h + tier_h * 0.57
		pnode.add_child(apex)
		_env_root.add_child(pnode)

	# Rolling warm desert dune mounds on west/south distant flank
	var dune_mat: StandardMaterial3D = _make_mat(Color(0.89, 0.74, 0.48), 0.95)
	var dunes: Array = [
		{"pos": Vector3(-52.0, -2.5, -18.0), "scale": Vector3(24.0, 5.5, 34.0)},
		{"pos": Vector3(-48.0, -2.8, 22.0), "scale": Vector3(22.0, 5.0, 28.0)},
		{"pos": Vector3(62.0, -2.5, -10.0), "scale": Vector3(26.0, 5.8, 40.0)},
	]
	for d_var: Variant in dunes:
		var dd: Dictionary = d_var
		var dm := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 1.0
		sm.height = 2.0
		sm.material = dune_mat
		dm.mesh = sm
		dm.position = dd["pos"] as Vector3
		dm.scale = dd["scale"] as Vector3
		_env_root.add_child(dm)


func _build_nile_and_feluccas() -> void:
	# Shimmering Nile River channel along eastern edge (x = 31.5)
	var nile := MeshInstance3D.new()
	nile.name = "NileRiver"
	var nm := BoxMesh.new()
	nm.size = Vector3(14.0, 0.08, 160.0)
	nm.material = _water_mat_nile
	nile.mesh = nm
	nile.position = Vector3(31.5, -0.02, 0.0)
	_env_root.add_child(nile)
	_nile_water_mesh = nile

	# Sandstone embankment wall separating East Oasis from the Nile
	var bank_mat: StandardMaterial3D = _make_kingdom_stone_mat(Color(0.82, 0.69, 0.47), Vector3(0.3, 28.0, 1.0), 0.85, 0.58, true)
	_add_curb_strip(Vector3(24.4, 0.16, 0.0), Vector3(0.95, 0.55, 110.0), bank_mat)
	_add_curb_strip(Vector3(38.6, 0.16, 0.0), Vector3(0.95, 0.55, 110.0), bank_mat)

	# 3 gliding white-sailed feluccas
	var wood_mat: StandardMaterial3D = _make_mat(Color(0.45, 0.25, 0.12), 0.82)
	var trim_mat: StandardMaterial3D = _make_mat(Color(0.96, 0.78, 0.22), 0.35, 0.65)
	var sail_mat: StandardMaterial3D = _make_mat(Color(0.98, 0.96, 0.91), 0.72)
	sail_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var boat_configs: Array = [
		{"x": 28.6, "z": -16.0, "speed": 2.1, "dir": 1.0, "phase": 0.0},
		{"x": 32.0, "z": 6.0, "speed": 1.75, "dir": -1.0, "phase": 2.1},
		{"x": 34.4, "z": 24.0, "speed": 2.4, "dir": 1.0, "phase": 4.2},
	]
	for i: int in range(boat_configs.size()):
		var cfg: Dictionary = boat_configs[i]
		var boat := Node3D.new()
		boat.name = "Felucca_%d" % i

		# Hull
		var hull := MeshInstance3D.new()
		var hm := BoxMesh.new()
		hm.size = Vector3(1.15, 0.48, 3.6)
		hm.material = wood_mat
		hull.mesh = hm
		hull.position.y = 0.22
		boat.add_child(hull)

		# Bow & Stern tapered tips
		for end_sign: float in [-1.0, 1.0]:
			var prow := MeshInstance3D.new()
			var prm := CylinderMesh.new()
			prm.top_radius = 0.05
			prm.bottom_radius = 0.58
			prm.height = 1.05
			prm.radial_segments = 4
			prm.material = wood_mat
			prow.mesh = prm
			prow.rotation_degrees = Vector3(90.0 * end_sign, 45.0, 0.0)
			prow.position = Vector3(0.0, 0.28, end_sign * 2.2)
			boat.add_child(prow)

		# Golden stripe trim
		var stripe := MeshInstance3D.new()
		var stm := BoxMesh.new()
		stm.size = Vector3(1.22, 0.09, 3.65)
		stm.material = trim_mat
		stripe.mesh = stm
		stripe.position.y = 0.42
		boat.add_child(stripe)

		# Mast
		var mast := MeshInstance3D.new()
		var mm := CylinderMesh.new()
		mm.top_radius = 0.045
		mm.bottom_radius = 0.065
		mm.height = 4.2
		mm.material = wood_mat
		mast.mesh = mm
		mast.position = Vector3(0.0, 2.3, 0.2)
		boat.add_child(mast)

		# Lateen white triangular sail
		var sail := MeshInstance3D.new()
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_normal(Vector3(1.0, 0.0, 0.0))
		st.add_vertex(Vector3(0.0, 0.78, -1.35))
		st.add_vertex(Vector3(0.0, 4.35, 0.25))
		st.add_vertex(Vector3(0.0, 1.05, 1.55))
		st.generate_normals()
		sail.mesh = st.commit()
		sail.material_override = sail_mat
		sail.rotation_degrees.y = 14.0
		boat.add_child(sail)

		var start_x: float = float(cfg["x"])
		var start_z: float = float(cfg["z"])
		var dir: float = float(cfg["dir"])
		boat.position = Vector3(start_x, 0.03, start_z)
		boat.rotation.y = 0.0 if dir > 0.0 else PI
		_env_root.add_child(boat)
		_feluccas.append({
			"node": boat,
			"x": start_x,
			"z": start_z,
			"speed": float(cfg["speed"]),
			"dir": dir,
			"phase": float(cfg["phase"]),
		})


func _build_palms_and_lanterns() -> void:
	# Palm trees framing oasis perimeter and riverside promenade
	var palm_positions: Array = [
		Vector3(-20.0, 0.0, -14.0),
		Vector3(-20.5, 0.0, -4.5),
		Vector3(-20.0, 0.0, 6.0),
		Vector3(-19.5, 0.0, 15.0),
		Vector3(-12.5, 0.0, -20.5),
		Vector3(-4.5, 0.0, -20.8),
		Vector3(5.0, 0.0, -20.5),
		Vector3(12.8, 0.0, -19.8),
		Vector3(16.8, 0.0, -12.0),
		Vector3(17.2, 0.0, -3.0),
		Vector3(16.6, 0.0, 6.0),
		Vector3(16.8, 0.0, 14.0),
		Vector3(22.4, 0.0, -14.0),
		Vector3(22.6, 0.0, 2.0),
		Vector3(22.4, 0.0, 16.0),
		Vector3(-10.0, 0.0, 20.5),
	]
	for i: int in range(palm_positions.size()):
		var p_node: Node3D = _instantiate_glb("palm_tree")
		if p_node == null:
			p_node = _make_procedural_palm()
		p_node.name = "OasisPalm_%d" % i
		p_node.position = palm_positions[i] as Vector3
		p_node.rotation.y = float(i) * 1.15
		var s: float = 0.88 + float(i % 3) * 0.14
		p_node.scale = Vector3.ONE * s
		_env_root.add_child(p_node)
		_palm_nodes.append(p_node)

	# 8 Royal street lanterns around the plaza and palace approach
	var lantern_positions: Array = [
		Vector3(-2.4, 0.0, -8.8),
		Vector3(2.4, 0.0, -8.8),
		Vector3(-4.4, 0.0, -2.6),
		Vector3(4.4, 0.0, -2.6),
		Vector3(-4.4, 0.0, 2.6),
		Vector3(4.4, 0.0, 2.6),
		Vector3(-2.4, 0.0, 13.5),
		Vector3(2.4, 0.0, 13.5),
	]
	for i: int in range(lantern_positions.size()):
		var l_pos: Vector3 = lantern_positions[i] as Vector3
		var holder := Node3D.new()
		holder.name = "StreetLantern_%d" % i
		holder.position = l_pos
		var l_glb: Node3D = _instantiate_glb("lantern_post")
		if l_glb != null:
			holder.add_child(l_glb)
		else:
			var pole := MeshInstance3D.new()
			var pm := CylinderMesh.new()
			pm.top_radius = 0.06
			pm.bottom_radius = 0.10
			pm.height = 3.2
			pm.material = _make_mat(Color(0.24, 0.18, 0.10), 0.45, 0.72)
			pole.mesh = pm
			pole.position.y = 1.6
			holder.add_child(pole)

		var bulb_mat := StandardMaterial3D.new()
		bulb_mat.albedo_color = Color(1.0, 0.88, 0.48)
		bulb_mat.emission_enabled = true
		bulb_mat.emission = Color(1.0, 0.72, 0.24)
		bulb_mat.emission_energy_multiplier = 0.4
		var bulb := MeshInstance3D.new()
		var bm := SphereMesh.new()
		bm.radius = 0.18
		bm.height = 0.34
		bm.material = bulb_mat
		bulb.mesh = bm
		bulb.position = Vector3(0.0, 3.12, 0.0)
		holder.add_child(bulb)
		_lantern_bulbs.append(bulb_mat)

		var omni := OmniLight3D.new()
		omni.light_color = Color(1.0, 0.76, 0.38)
		omni.light_energy = 0.0
		omni.omni_range = 8.5
		omni.position = Vector3(0.0, 3.15, 0.0)
		holder.add_child(omni)
		_lantern_lights.append(omni)

		_env_root.add_child(holder)


func _make_procedural_palm() -> Node3D:
	var n := Node3D.new()
	var trunk := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = 0.16
	tm.bottom_radius = 0.28
	tm.height = 4.2
	tm.material = _make_mat(Color(0.46, 0.30, 0.16), 0.9)
	trunk.mesh = tm
	trunk.position.y = 2.1
	n.add_child(trunk)
	var leaf_mat: StandardMaterial3D = _make_mat(Color(0.18, 0.56, 0.24), 0.78)
	for i: int in range(6):
		var f := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.45, 0.08, 1.85)
		bm.material = leaf_mat
		f.mesh = bm
		var a: float = (TAU / 6.0) * float(i)
		f.position = Vector3(sin(a) * 0.85, 4.15, cos(a) * 0.85)
		f.rotation = Vector3(-0.32, a, 0.0)
		n.add_child(f)
	return n


func _build_navigation_region() -> void:
	_nav_region = NavigationRegion3D.new()
	_nav_region.name = "PlazaNavigation"
	var nav_mesh := NavigationMesh.new()
	var verts := PackedVector3Array([
		Vector3(-16.8, 0.0, -16.8),
		Vector3(12.8, 0.0, -16.8),
		Vector3(12.8, 0.0, 16.8),
		Vector3(-16.8, 0.0, 16.8),
	])
	nav_mesh.vertices = verts
	nav_mesh.add_polygon(PackedInt32Array([0, 1, 2, 3]))
	_nav_region.navigation_mesh = nav_mesh
	add_child(_nav_region)


func _create_building_visual(type_id: String) -> Node3D:
	if type_id == "sandstone_road":
		return _make_road_slab(false)
	if type_id == "royal_carpet_road":
		return _make_road_slab(true)

	var glb: Node3D = _instantiate_glb(type_id)
	if glb != null:
		return glb

	# Fallback procedural monument matching catalog footprint
	var fp: Vector2 = schema.get_footprint(type_id)
	var fallback := Node3D.new()
	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(fp.x * 0.85, 2.4, fp.y * 0.85)
	bm.material = _make_mat(Color(0.88, 0.72, 0.44), 0.72)
	body.mesh = bm
	body.position.y = 1.2
	fallback.add_child(body)
	return fallback


func _make_road_slab(is_royal: bool) -> Node3D:
	var n := Node3D.new()
	var base := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(2.45, 0.08, 2.45)
	bm.material = _make_mat(Color(0.11, 0.34, 0.76), 0.65) if is_royal else (_sandstone_road_mat if _sandstone_road_mat != null else _make_mat(Color(0.89, 0.76, 0.52), 0.65))
	base.mesh = bm
	base.position.y = 0.04
	n.add_child(base)

	var trim_color: Color = Color(0.98, 0.80, 0.20) if is_royal else Color(0.75, 0.60, 0.38)
	var trim_mat: StandardMaterial3D = _make_mat(trim_color, 0.35 if is_royal else 0.82, 0.65 if is_royal else 0.0)
	for side: float in [-1.08, 1.08]:
		var rail := MeshInstance3D.new()
		var rm := BoxMesh.new()
		rm.size = Vector3(0.18, 0.10, 2.48)
		rm.material = trim_mat
		rail.mesh = rm
		rail.position = Vector3(side, 0.05, 0.0)
		n.add_child(rail)
	return n


func _rebuild_all_buildings() -> void:
	for child: Node in _buildings_root.get_children():
		child.queue_free()
	_building_nodes.clear()

	for b_var: Variant in buildings:
		if typeof(b_var) != TYPE_DICTIONARY:
			continue
		var b: Dictionary = b_var
		_spawn_single_building_node(b)


func _spawn_single_building_node(b: Dictionary) -> Node3D:
	var bid: String = str(b.get("id", ""))
	var btype: String = str(b.get("type", ""))
	var bx: float = float(b.get("x", 0.0))
	var bz: float = float(b.get("z", 0.0))
	var brot: float = float(b.get("rotation", 0.0))
	var blv: int = maxi(1, int(b.get("level", 1)))

	var holder := Node3D.new()
	holder.name = bid
	holder.position = Vector3(bx, 0.0, bz)
	holder.rotation.y = brot
	holder.set_meta("building_id", bid)
	holder.set_meta("building_type", btype)

	var visual: Node3D = _create_building_visual(btype)
	holder.add_child(visual)

	var spec: Dictionary = schema.get_spec(btype)
	var fp: Vector2 = schema.get_footprint(btype)
	if not bool(spec.get("walkable", false)):
		var body := StaticBody3D.new()
		body.name = "Collider"
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		var h: float = cam_solver.estimate_building_height(btype)
		shape.size = Vector3(fp.x, h, fp.y)
		col.shape = shape
		col.position.y = h * 0.5
		body.add_child(col)
		holder.add_child(body)

	# Visual level crown stars for upgraded buildings (Lv >= 2)
	if blv > 1:
		var badge := Label3D.new()
		badge.name = "LevelBadge"
		badge.text = "Lv %d" % blv
		badge.font_size = 44
		badge.modulate = Color(1.0, 0.86, 0.24)
		badge.outline_size = 8
		badge.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		badge.position = Vector3(0.0, cam_solver.estimate_building_height(btype) + 0.65, 0.0)
		holder.add_child(badge)

	_buildings_root.add_child(holder)
	_building_nodes[bid] = holder
	return holder


func _build_player_lion() -> void:
	_player_body = CharacterBody3D.new()
	_player_body.name = "PharaohLionPlayer"
	var start_x: float = 0.0
	var start_z: float = 5.5
	var p_var: Variant = city_state.get("playerPos", null)
	if typeof(p_var) == TYPE_DICTIONARY:
		var pd: Dictionary = p_var
		start_x = float(pd.get("x", 0.0))
		start_z = float(pd.get("z", 5.5))
		_player_yaw = float(pd.get("yaw", PI))
	_player_body.position = Vector3(start_x, 0.0, start_z)

	var p_col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = float(schema.player_radius)
	cap.height = 2.05
	p_col.shape = cap
	p_col.position.y = 1.025
	_player_body.add_child(p_col)

	_player_visual = Node3D.new()
	_player_visual.name = "LionVisual"
	_player_visual.rotation.y = _player_yaw
	_player_body.add_child(_player_visual)

	# Soft radial ground contact shadow disc beneath the paws
	_player_visual.add_child(_make_contact_shadow(0.68, 0.016))

	_player_legs.clear()
	_player_torso = null
	_player_head = null
	_player_arm_l = null
	_player_arm_r = null
	_player_cape = null
	_player_tail = null
	_player_is_glb = false

	_player_model_root = Node3D.new()
	_player_model_root.name = "LionModelRoot"
	_player_visual.add_child(_player_model_root)

	var lion_glb: Node3D = _instantiate_glb_path("pharaoh_lion", PHARAOH_LION_GLB)
	if lion_glb != null:
		_player_is_glb = true
		var b: Dictionary = _compute_node_aabb(lion_glb)
		var sz: Vector3 = b["size"] as Vector3
		var mn: Vector3 = b["min"] as Vector3
		var raw_h: float = maxf(0.1, sz.y)
		var target_h: float = 2.05
		var s: float = target_h / raw_h
		lion_glb.scale = Vector3.ONE * s
		# Ground feet cleanly at y=0.0 while keeping body pivot centered at XZ=(0,0)
		lion_glb.position = Vector3(0.0, -mn.y * s, 0.0)
		_enrich_lion_materials(lion_glb)
		_player_model_root.add_child(lion_glb)

		_player_torso = lion_glb.find_child("Lion_Torso", true, false) as Node3D
		_player_head = lion_glb.find_child("Lion_Head", true, false) as Node3D
		_player_arm_l = lion_glb.find_child("Lion_ArmL", true, false) as Node3D
		_player_arm_r = lion_glb.find_child("Lion_ArmR", true, false) as Node3D
		_player_cape = lion_glb.find_child("Lion_Cape", true, false) as Node3D
		_player_tail = lion_glb.find_child("Lion_Tail", true, false) as Node3D
		if _player_torso != null:
			_player_torso_rest_rot = _player_torso.rotation
		if _player_head != null:
			_player_head_rest_rot = _player_head.rotation
		if _player_arm_l != null:
			_player_arm_l_rest_rot = _player_arm_l.rotation
		if _player_arm_r != null:
			_player_arm_r_rest_rot = _player_arm_r.rotation
		if _player_cape != null:
			_player_cape_rest_rot = _player_cape.rotation
		if _player_tail != null:
			_player_tail_rest_rot = _player_tail.rotation
	else:
		_build_procedural_lion_fallback(_player_model_root)

	add_child(_player_body)


func _enrich_lion_materials(root_node: Node) -> void:
	var stack: Array[Node] = [root_node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi: MeshInstance3D = cur as MeshInstance3D
			if mi.mesh != null:
				for si: int in range(mi.mesh.get_surface_count()):
					var orig_m: Material = mi.mesh.surface_get_material(si)
					if orig_m is StandardMaterial3D:
						var sm: StandardMaterial3D = (orig_m as StandardMaterial3D).duplicate() as StandardMaterial3D
						match sm.resource_name:
							"Lion_CapeRoyal":
								sm.albedo_color = Color(0.08, 0.24, 0.68)
								sm.roughness = 0.62
								sm.cull_mode = BaseMaterial3D.CULL_DISABLED
							"Lion_Lapis":
								sm.albedo_color = Color(0.09, 0.30, 0.78)
								sm.metallic = 0.16
								sm.roughness = 0.30
							"Lion_Gold":
								sm.albedo_color = Color(1.0, 0.80, 0.20)
								sm.metallic = 0.45
								sm.roughness = 0.20
								sm.emission_enabled = true
								sm.emission = Color(0.95, 0.68, 0.10)
								sm.emission_energy_multiplier = 0.14
							"Lion_FurGold":
								sm.albedo_color = Color(0.92, 0.68, 0.28)
								sm.roughness = 0.56
							"Lion_ManeAmber":
								sm.albedo_color = Color(0.74, 0.42, 0.14)
								sm.roughness = 0.66
						mi.set_surface_override_material(si, sm)
		for child: Node in cur.get_children():
			stack.append(child)


func _build_procedural_lion_fallback(holder: Node3D) -> void:
	var fur_gold: StandardMaterial3D = _make_mat(Color(0.93, 0.69, 0.24), 0.62)
	var mane_mat: StandardMaterial3D = _make_mat(Color(0.68, 0.36, 0.12), 0.78)
	var lapis_mat: StandardMaterial3D = _make_mat(Color(0.08, 0.26, 0.72), 0.42, 0.22)
	var royal_gold: StandardMaterial3D = _make_mat(Color(1.0, 0.82, 0.18), 0.24, 0.85)
	var torso := MeshInstance3D.new()
	var t_mesh := CapsuleMesh.new()
	t_mesh.radius = 0.36
	t_mesh.height = 1.02
	t_mesh.material = fur_gold
	torso.mesh = t_mesh
	torso.position.y = 0.98
	holder.add_child(torso)
	var mane := MeshInstance3D.new()
	var mnm := SphereMesh.new()
	mnm.radius = 0.46
	mnm.height = 0.86
	mnm.material = mane_mat
	mane.mesh = mnm
	mane.position = Vector3(0.0, 1.66, -0.04)
	holder.add_child(mane)
	var crown := MeshInstance3D.new()
	var cpm := BoxMesh.new()
	cpm.size = Vector3(0.74, 0.28, 0.66)
	cpm.material = lapis_mat
	crown.mesh = cpm
	crown.position = Vector3(0.0, 1.98, 0.0)
	holder.add_child(crown)
	var band := MeshInstance3D.new()
	var bndm := BoxMesh.new()
	bndm.size = Vector3(0.78, 0.06, 0.68)
	bndm.material = royal_gold
	band.mesh = bndm
	band.position = Vector3(0.0, 1.92, 0.0)
	holder.add_child(band)


func _tint_citizen_materials(root_node: Node, cloth_col: Color, accent_col: Color, skin_col: Color) -> void:
	var stack: Array[Node] = [root_node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi: MeshInstance3D = cur as MeshInstance3D
			if mi.mesh != null:
				for si: int in range(mi.mesh.get_surface_count()):
					var orig_m: Material = mi.mesh.surface_get_material(si)
					if orig_m is StandardMaterial3D:
						var sm: StandardMaterial3D = (orig_m as StandardMaterial3D).duplicate() as StandardMaterial3D
						var mname: String = sm.resource_name
						if mname.ends_with("_Cloth"):
							sm.albedo_color = cloth_col
							sm.roughness = 0.72
						elif mname.ends_with("_Accent"):
							sm.albedo_color = accent_col
							sm.roughness = 0.42
						elif mname.ends_with("_Skin"):
							sm.albedo_color = skin_col
							sm.roughness = 0.62
						elif mname.ends_with("_Gold"):
							sm.albedo_color = Color(0.98, 0.82, 0.26)
							sm.metallic = 0.86
							sm.roughness = 0.22
						elif mname.ends_with("_Hair"):
							sm.albedo_color = Color(0.14, 0.11, 0.09)
							sm.roughness = 0.56
						mi.set_surface_override_material(si, sm)
		for child: Node in cur.get_children():
			stack.append(child)


func _find_first_matching_node(root_node: Node, suffix: String) -> Node3D:
	var stack: Array[Node] = [root_node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is Node3D and str(cur.name).ends_with(suffix):
			return cur as Node3D
		for child: Node in cur.get_children():
			stack.append(child)
	return null


func _spawn_citizens() -> void:
	for c: Node in _citizens_root.get_children():
		c.queue_free()
	_citizens.clear()

	# Authentic sunlit Egyptian linen & jewel-accent dye combinations
	var outfit_palette: Array = [
		{"cloth": Color(0.12, 0.68, 0.72), "accent": Color(0.98, 0.80, 0.24)}, # Nile turquoise + gold (signature woman!)
		{"cloth": Color(0.96, 0.94, 0.88), "accent": Color(0.46, 0.18, 0.58)}, # Crisp ivory linen + royal purple sash
		{"cloth": Color(0.94, 0.72, 0.22), "accent": Color(0.88, 0.30, 0.44)}, # Saffron tunic + coral sash
		{"cloth": Color(0.96, 0.95, 0.90), "accent": Color(0.14, 0.66, 0.42)}, # Ivory dress + emerald belt
		{"cloth": Color(0.95, 0.92, 0.84), "accent": Color(0.82, 0.20, 0.30)}, # Ivory tunic + crimson sash
		{"cloth": Color(0.16, 0.40, 0.78), "accent": Color(0.98, 0.82, 0.28)}, # Lapis blue + gold
		{"cloth": Color(0.92, 0.52, 0.36), "accent": Color(0.16, 0.62, 0.72)}, # Terracotta + turquoise
		{"cloth": Color(0.96, 0.94, 0.88), "accent": Color(0.12, 0.42, 0.82)}, # Ivory + royal blue
		{"cloth": Color(0.18, 0.60, 0.38), "accent": Color(0.96, 0.78, 0.24)}, # Oasis emerald + gold
		{"cloth": Color(0.90, 0.40, 0.48), "accent": Color(0.96, 0.86, 0.42)}, # Lotus rose + gold
		{"cloth": Color(0.96, 0.93, 0.85), "accent": Color(0.86, 0.48, 0.16)}, # Ivory + amber
		{"cloth": Color(0.24, 0.52, 0.82), "accent": Color(0.94, 0.52, 0.62)}, # Sky lapis + coral
	]
	var skin_palette: Array = [
		Color(0.86, 0.68, 0.50),
		Color(0.78, 0.58, 0.40),
		Color(0.91, 0.75, 0.58),
	]
	# Scenic plaza patrol spots framing the fountain & royal avenue (all outside fountain radius 3.1m)
	var waypoints: Array[Vector2] = [
		Vector2(-3.8, 2.2),   # Left foreground near fountain (like approved shot!)
		Vector2(3.6, -1.6),   # Right midground near fountain
		Vector2(-3.6, 5.2),   # Left lower foreground
		Vector2(4.4, 3.8),    # Right promenade
		Vector2(-5.4, -4.6),  # Left palace approach
		Vector2(5.2, -5.0),   # Right palace approach
		Vector2(-6.5, 0.5),
		Vector2(6.5, 0.5),
		Vector2(-4.8, 10.2),
		Vector2(4.8, 10.2),
		Vector2(-10.5, 1.5),
		Vector2(9.6, 1.0),
	]

	var npc_group_scene: Node3D = _instantiate_glb_path("egy_npc_group", NPC_GROUP_GLB)
	var templates: Array[Node3D] = []
	if npc_group_scene != null:
		for child: Node in npc_group_scene.get_children():
			if child is Node3D:
				var tb: Dictionary = _compute_node_aabb(child)
				if bool(tb["valid"]):
					templates.append(child as Node3D)

	# Order indices so foreground citizens match the iconic turquoise woman, ivory man, ivory-emerald woman
	var role_order: Array[String] = ["NPC_Woman", "NPC_Man", "NPC_Child", "NPC_Woman", "NPC_Man", "NPC_Woman", "NPC_Man", "NPC_Child", "NPC_Man", "NPC_Woman", "NPC_Child", "NPC_Man"]

	for i: int in range(CITIZEN_COUNT):
		var cnode := Node3D.new()
		cnode.name = "Citizen_%d" % i
		var start_wp: Vector2 = waypoints[i % waypoints.size()]
		cnode.position = Vector3(start_wp.x, 0.0, start_wp.y)
		# Face toward center fountain or plaza initially for appealing spawn pose
		var init_dir: Vector2 = (Vector2.ZERO - start_wp).normalized()
		cnode.rotation.y = atan2(init_dir.x, init_dir.y) + (0.6 if i % 2 == 0 else -0.5)

		cnode.add_child(_make_contact_shadow(0.42, 0.012))

		var visual_holder := Node3D.new()
		visual_holder.name = "Visual"
		cnode.add_child(visual_holder)

		var legs: Array[Node3D] = []
		var arms: Array[Node3D] = []
		var torso: Node3D = null
		var is_glb: bool = false

		var chosen_tpl: Node3D = null
		if not templates.is_empty():
			var desired_name: String = role_order[i % role_order.size()]
			for t: Node3D in templates:
				if str(t.name) == desired_name:
					chosen_tpl = t
					break
			if chosen_tpl == null:
				chosen_tpl = templates[i % templates.size()]

		if chosen_tpl != null:
			is_glb = true
			var char_inst: Node3D = chosen_tpl.duplicate() as Node3D
			char_inst.position = Vector3.ZERO
			char_inst.rotation = Vector3.ZERO
			char_inst.scale = Vector3.ONE
			var cb: Dictionary = _compute_node_aabb(char_inst)
			var csz: Vector3 = cb["size"] as Vector3
			var cmn: Vector3 = cb["min"] as Vector3
			var cctr: Vector3 = cb["center"] as Vector3
			var tname: String = str(chosen_tpl.name)
			var target_h: float = 1.73
			if tname == "NPC_Man":
				target_h = 1.82
			elif tname == "NPC_Child":
				target_h = 1.42
			var s: float = target_h / maxf(0.1, csz.y)
			char_inst.scale = Vector3.ONE * s
			# Center local XZ to (0, 0) and ground sandals cleanly at y = 0.0
			char_inst.position = Vector3(-cctr.x * s, -cmn.y * s, -cctr.z * s)

			var pal: Dictionary = outfit_palette[i % outfit_palette.size()] as Dictionary
			var skin_col: Color = skin_palette[i % skin_palette.size()] as Color
			_tint_citizen_materials(char_inst, pal["cloth"] as Color, pal["accent"] as Color, skin_col)
			visual_holder.add_child(char_inst)

			var leg_l: Node3D = _find_first_matching_node(char_inst, "_LegL")
			var leg_r: Node3D = _find_first_matching_node(char_inst, "_LegR")
			if leg_l != null and leg_r != null:
				legs.append(leg_l)
				legs.append(leg_r)
			var arm_l: Node3D = _find_first_matching_node(char_inst, "_ArmL")
			var arm_r: Node3D = _find_first_matching_node(char_inst, "_ArmR")
			if arm_l != null and arm_r != null:
				arms.append(arm_l)
				arms.append(arm_r)
			torso = _find_first_matching_node(char_inst, "_Torso")
		else:
			# Minimal emergency fallback only if egy_npc_group.glb is unavailable
			var fb := MeshInstance3D.new()
			var cap := CapsuleMesh.new()
			cap.radius = 0.24
			cap.height = 1.45
			cap.material = _make_mat(Color(0.95, 0.91, 0.80), 0.78)
			fb.mesh = cap
			fb.position.y = 0.725
			visual_holder.add_child(fb)

		_citizens_root.add_child(cnode)
		var next_wp: Vector2 = waypoints[(i + 3) % waypoints.size()]
		_citizens.append({
			"node": cnode,
			"visual": visual_holder,
			"legs": legs,
			"arms": arms,
			"torso": torso,
			"target": next_wp,
			"waypoints": waypoints,
			"speed": 1.35 + float(i % 4) * 0.22,
			"wait": 0.4 + float(i % 3) * 0.5,
			"phase": float(i) * 0.9,
			"is_glb": is_glb,
		})

	if npc_group_scene != null:
		npc_group_scene.free()


func _build_selection_ring() -> void:
	_selection_ring = MeshInstance3D.new()
	_selection_ring.name = "SelectionRing"
	var tm := TorusMesh.new()
	tm.inner_radius = 2.0
	tm.outer_radius = 2.24
	tm.material = _make_mat(Color(1.0, 0.84, 0.18), 0.25, 0.7, Color(1.0, 0.78, 0.16), 0.9)
	_selection_ring.mesh = tm
	_selection_ring.scale = Vector3(1.0, 0.20, 1.0)
	_selection_ring.visible = false
	add_child(_selection_ring)


func _build_ghost_holder() -> void:
	_ghost_root = Node3D.new()
	_ghost_root.name = "BuildGhost"
	_ghost_root.visible = false
	_ghost_mesh_holder = Node3D.new()
	_ghost_root.add_child(_ghost_mesh_holder)

	_ghost_ring = MeshInstance3D.new()
	var gm := BoxMesh.new()
	gm.size = Vector3(3.6, 0.08, 3.2)
	gm.material = _ghost_mat_valid
	_ghost_ring.mesh = gm
	_ghost_ring.position.y = 0.06
	_ghost_root.add_child(_ghost_ring)
	add_child(_ghost_root)


func _apply_ghost_material(mat: StandardMaterial3D) -> void:
	var stack: Array[Node] = [_ghost_mesh_holder]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi: MeshInstance3D = cur as MeshInstance3D
			mi.material_override = mat
		for c: Node in cur.get_children():
			stack.append(c)
	if _ghost_ring != null:
		_ghost_ring.material_override = mat


func _rebuild_ghost_mesh() -> void:
	for c: Node in _ghost_mesh_holder.get_children():
		c.queue_free()
	var visual: Node3D = _create_building_visual(build_type_id)
	_ghost_mesh_holder.add_child(visual)
	var fp: Vector2 = schema.get_footprint(build_type_id)
	if _ghost_ring != null and _ghost_ring.mesh is BoxMesh:
		(_ghost_ring.mesh as BoxMesh).size = Vector3(fp.x, 0.10, fp.y)
	_refresh_ghost_validation()


func _refresh_ghost_validation() -> void:
	var res: Dictionary = schema.validate_placement(
		build_type_id,
		build_preview_pos.x,
		build_preview_pos.y,
		build_preview_rot,
		buildings,
		unlocked_zones,
		moving_building_id
	)
	build_preview_valid = bool(res.get("valid", false))
	build_preview_reason = str(res.get("reason", "unknown"))

	if _ghost_root != null:
		_ghost_root.position = Vector3(build_preview_pos.x, 0.0, build_preview_pos.y)
		_ghost_root.rotation.y = build_preview_rot
		_apply_ghost_material(_ghost_mat_valid if build_preview_valid else _ghost_mat_invalid)

	if _lbl_build_status != null:
		_lbl_build_status.text = _tr_text("city_valid_spot" if build_preview_valid else "city_invalid_spot")
		_lbl_build_status.add_theme_color_override(
			"font_color",
			Color(0.35, 1.0, 0.56) if build_preview_valid else Color(1.0, 0.42, 0.45)
		)
	if _btn_build_confirm != null:
		var can_afford_ok: bool = true
		if moving_building_id.is_empty():
			var cost_info: Dictionary = schema.get_build_cost(build_type_id)
			var gs: Node = _gs()
			if gs != null:
				can_afford_ok = bool(gs.call("can_afford", str(cost_info["currency"]), int(cost_info["cost"])))
		_btn_build_confirm.disabled = not (build_preview_valid and can_afford_ok)


func _style_panel(bg: Color, border: Color, radius: int = 18, border_w: int = 3, shadow_alpha: float = 0.36) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	if shadow_alpha > 0.0:
		sb.shadow_color = Color(0.02, 0.06, 0.22, shadow_alpha)
		sb.shadow_size = 6
		sb.shadow_offset = Vector2(0, 3)
	return sb


func _style_button(btn: Button, bg: Color, border: Color, text_col: Color = Color(1.0, 0.98, 0.92), font_size: int = 22, radius: int = 20, border_w: int = 3) -> void:
	btn.add_theme_stylebox_override("normal", _style_panel(bg, border, radius, border_w, 0.34))
	btn.add_theme_stylebox_override("hover", _style_panel(bg.lightened(0.12), border.lightened(0.1), radius, border_w, 0.38))
	btn.add_theme_stylebox_override("pressed", _style_panel(bg.darkened(0.14), border, radius, border_w, 0.22))
	btn.add_theme_stylebox_override("disabled", _style_panel(Color(0.24, 0.28, 0.36, 0.65), Color(0.55, 0.58, 0.66, 0.6), radius, 2, 0.0))
	btn.add_theme_color_override("font_color", text_col)
	btn.add_theme_color_override("font_hover_color", text_col)
	btn.add_theme_color_override("font_pressed_color", text_col)
	btn.add_theme_color_override("font_outline_color", Color(0.03, 0.10, 0.28, 0.85))
	btn.add_theme_constant_override("outline_size", 4)
	btn.add_theme_color_override("font_disabled_color", Color(0.75, 0.78, 0.82, 0.85))
	btn.add_theme_font_size_override("font_size", font_size)
	var hud_font: Font = _get_hud_font(700)
	if hud_font != null:
		btn.add_theme_font_override("font", hud_font)


func _fmt_int(val: int) -> String:
	var s: String = str(absi(val))
	var out: String = ""
	var n: int = s.length()
	for i: int in range(n):
		if i > 0 and (n - i) % 3 == 0:
			out += ","
		out += s[i]
	return ("-" + out) if val < 0 else out


func _make_hud_icon(res_path: String, px: float) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = _resolve_icon_tex(res_path)
	tr.custom_minimum_size = Vector2(px, px)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr


func _make_hud_label(font_size: int, color: Color) -> Label:
	var lbl := Label.new()
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", Color(0.03, 0.10, 0.28, 0.85))
	lbl.add_theme_constant_override("outline_size", 4)
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var hud_font: Font = _get_hud_font(700)
	if hud_font != null:
		lbl.add_theme_font_override("font", hud_font)
	return lbl


func _resolve_icon_tex(rel_path: String) -> Texture2D:
	if rel_path.is_empty():
		return null
	var res_path: String = rel_path.replace("./", "res://")
	if _icon_cache.has(res_path):
		var c: Variant = _icon_cache[res_path]
		if c is Texture2D:
			return c as Texture2D
		return null
	if ResourceLoader.exists(res_path):
		var r: Resource = load(res_path)
		if r is Texture2D:
			_icon_cache[res_path] = r
			return r as Texture2D
	return null


func _build_hud() -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.name = "KingdomHUD"
	add_child(_hud_layer)

	_root_ctl = Control.new()
	_root_ctl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root_ctl.layout_direction = Control.LAYOUT_DIRECTION_LTR
	_root_ctl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(_root_ctl)

	const GOLD_RIM := Color(1.0, 0.82, 0.24)
	const ROYAL_BLUE := Color(0.08, 0.28, 0.74, 0.94)
	const ROYAL_NAVY := Color(0.06, 0.19, 0.52, 0.94)

	# --- FLOATING GOLDEN-RIMMED TOP PILL BAR ---
	var top_bar := HBoxContainer.new()
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.layout_direction = Control.LAYOUT_DIRECTION_LTR
	top_bar.offset_left = 20
	top_bar.offset_right = -20
	top_bar.offset_top = 24
	top_bar.offset_bottom = 102
	top_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	top_bar.add_theme_constant_override("separation", 10)
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root_ctl.add_child(top_bar)

	# Time-of-day / Settings glossy pill button
	_btn_time = Button.new()
	_btn_time.custom_minimum_size = Vector2(168, 66)
	_btn_time.icon = _resolve_icon_tex("res://assets/icons/ico_gear.png")
	_btn_time.expand_icon = true
	_btn_time.add_theme_constant_override("icon_max_width", 38)
	_btn_time.add_theme_constant_override("h_separation", 8)
	_style_button(_btn_time, ROYAL_BLUE, GOLD_RIM, Color(1.0, 0.95, 0.76), 22, 33, 3)
	_btn_time.pressed.connect(_cycle_time_of_day)
	top_bar.add_child(_btn_time)

	# Hearts pill
	var hearts_pill := PanelContainer.new()
	hearts_pill.custom_minimum_size = Vector2(138, 66)
	hearts_pill.add_theme_stylebox_override("panel", _style_panel(ROYAL_NAVY, GOLD_RIM, 33, 3, 0.36))
	var hearts_hb := HBoxContainer.new()
	hearts_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hearts_hb.add_theme_constant_override("separation", 8)
	hearts_hb.add_child(_make_hud_icon("res://assets/icons/ico_heart.png", 38))
	_lbl_hearts = _make_hud_label(24, Color(1.0, 0.96, 0.98))
	hearts_hb.add_child(_lbl_hearts)
	hearts_pill.add_child(hearts_hb)
	top_bar.add_child(hearts_pill)

	# Gems pill
	var gems_pill := PanelContainer.new()
	gems_pill.custom_minimum_size = Vector2(142, 66)
	gems_pill.add_theme_stylebox_override("panel", _style_panel(Color(0.08, 0.24, 0.66, 0.94), GOLD_RIM, 33, 3, 0.36))
	var gems_hb := HBoxContainer.new()
	gems_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	gems_hb.add_theme_constant_override("separation", 8)
	gems_hb.add_child(_make_hud_icon("res://assets/icons/icon_diamond.png", 40))
	_lbl_gems = _make_hud_label(25, Color(0.76, 0.96, 1.0))
	gems_hb.add_child(_lbl_gems)
	gems_pill.add_child(gems_hb)
	top_bar.add_child(gems_pill)

	# Gold pill
	var gold_pill := PanelContainer.new()
	gold_pill.custom_minimum_size = Vector2(190, 66)
	gold_pill.add_theme_stylebox_override("panel", _style_panel(ROYAL_BLUE, GOLD_RIM, 33, 3, 0.36))
	var gold_hb := HBoxContainer.new()
	gold_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	gold_hb.add_theme_constant_override("separation", 8)
	gold_hb.add_child(_make_hud_icon("res://assets/icons/ico_coin.png", 40))
	_lbl_gold = _make_hud_label(25, Color(1.0, 0.91, 0.42))
	gold_hb.add_child(_lbl_gold)
	gold_pill.add_child(gold_hb)
	top_bar.add_child(gold_pill)

	var top_spacer := Control.new()
	top_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(top_spacer)

	# Circular glossy Home button with real icon
	_btn_home = Button.new()
	_btn_home.custom_minimum_size = Vector2(76, 68)
	_btn_home.icon = _resolve_icon_tex("res://assets/icons/nav_home.png")
	_btn_home.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_btn_home.expand_icon = true
	_btn_home.add_theme_constant_override("icon_max_width", 42)
	_style_button(_btn_home, ROYAL_BLUE, GOLD_RIM, Color.WHITE, 18, 34, 3)
	_btn_home.pressed.connect(func() -> void: request_navigate.emit("home"))
	top_bar.add_child(_btn_home)

	# Compact floating royal title plaque right beneath top pills
	var title_center := CenterContainer.new()
	title_center.set_anchors_preset(Control.PRESET_TOP_WIDE)
	title_center.offset_top = 104
	title_center.offset_bottom = 154
	title_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root_ctl.add_child(title_center)

	var title_pill := PanelContainer.new()
	title_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_pill.add_theme_stylebox_override("panel", _style_panel(Color(0.08, 0.28, 0.74, 0.90), GOLD_RIM, 25, 3, 0.30))
	var title_hb := HBoxContainer.new()
	title_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	title_hb.add_theme_constant_override("separation", 10)
	title_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_hb.add_child(_make_hud_icon("res://assets/icons/hero_young_pharaoh.png", 32))
	_lbl_title = _make_hud_label(22, Color(1.0, 0.92, 0.50))
	title_hb.add_child(_lbl_title)
	title_pill.add_child(title_hb)
	title_center.add_child(title_pill)

	# --- FROSTED-GLASS GOLDEN-KNOB VIRTUAL JOYSTICK (Explore Mode only, always LTR) ---
	_joystick_root = Control.new()
	_joystick_root.name = "VirtualJoystick"
	_joystick_root.layout_direction = Control.LAYOUT_DIRECTION_LTR
	_joystick_root.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_joystick_root.offset_left = 44
	_joystick_root.offset_top = -364
	_joystick_root.offset_right = 228
	_joystick_root.offset_bottom = -180
	_joystick_root.size = Vector2(184, 184)
	_joystick_root.mouse_filter = Control.MOUSE_FILTER_STOP

	var pad_rect := TextureRect.new()
	pad_rect.texture = _make_joy_pad_texture()
	pad_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	pad_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pad_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pad_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_joystick_root.add_child(pad_rect)

	_joy_knob = Panel.new()
	_joy_knob.size = Vector2(78, 78)
	_joy_knob.position = Vector2(53, 53)
	_joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var empty_sb := StyleBoxEmpty.new()
	_joy_knob.add_theme_stylebox_override("panel", empty_sb)
	var knob_rect := TextureRect.new()
	knob_rect.texture = _make_joy_knob_texture()
	knob_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	knob_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	knob_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	knob_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_joy_knob.add_child(knob_rect)
	_joystick_root.add_child(_joy_knob)
	_joystick_root.gui_input.connect(_on_joystick_gui_input)
	_root_ctl.add_child(_joystick_root)
	_reset_joystick()

	# --- GLOSSY ROYAL-BLUE & GOLD BOTTOM ACTION DOCK (Explore Mode only) ---
	_explore_dock = PanelContainer.new()
	_explore_dock.name = "ExploreDock"
	_explore_dock.layout_direction = Control.LAYOUT_DIRECTION_LTR
	_explore_dock.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_explore_dock.offset_left = 0
	_explore_dock.offset_right = 0
	_explore_dock.offset_top = -148
	_explore_dock.offset_bottom = 0
	var dock_sb := StyleBoxFlat.new()
	dock_sb.bg_color = Color(0.08, 0.30, 0.78, 0.96)
	dock_sb.border_color = GOLD_RIM
	dock_sb.border_width_top = 5
	dock_sb.corner_radius_top_left = 26
	dock_sb.corner_radius_top_right = 26
	dock_sb.content_margin_left = 20
	dock_sb.content_margin_right = 20
	dock_sb.content_margin_top = 12
	dock_sb.content_margin_bottom = 14
	dock_sb.shadow_color = Color(0.02, 0.06, 0.22, 0.45)
	dock_sb.shadow_size = 10
	dock_sb.shadow_offset = Vector2(0, -3)
	_explore_dock.add_theme_stylebox_override("panel", dock_sb)
	_root_ctl.add_child(_explore_dock)

	_explore_bar = HBoxContainer.new()
	_explore_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	_explore_bar.add_theme_constant_override("separation", 16)
	_explore_dock.add_child(_explore_bar)

	_btn_dock_home = _make_dock_action_button("res://assets/icons/nav_home.png", Color(0.10, 0.34, 0.82, 0.92), Color(0.45, 0.72, 1.0, 0.75))
	_btn_dock_home.pressed.connect(func() -> void: request_navigate.emit("home"))
	_explore_bar.add_child(_btn_dock_home)

	_btn_collection = _make_dock_action_button("res://assets/icons/nav_collection.png", Color(0.12, 0.38, 0.86, 0.92), Color(0.54, 0.80, 1.0, 0.78))
	_btn_collection.pressed.connect(func() -> void: request_navigate.emit("collection"))
	_explore_bar.add_child(_btn_collection)

	_btn_arena = _make_dock_action_button("res://assets/icons/cannon_royal_gold.png", Color(0.14, 0.44, 0.92, 0.98), GOLD_RIM)
	_btn_arena.pressed.connect(func() -> void: request_navigate.emit("arena"))
	_explore_bar.add_child(_btn_arena)

	_btn_build = _make_dock_action_button("res://assets/icons/ico_hammer.png", Color(0.92, 0.56, 0.06, 0.98), Color(1.0, 0.92, 0.56))
	_btn_build.add_theme_color_override("font_outline_color", Color(0.24, 0.10, 0.02, 0.95))
	_btn_build.add_theme_constant_override("outline_size", 6)
	_btn_build.pressed.connect(func() -> void: enter_build_mode(build_type_id))
	_explore_bar.add_child(_btn_build)

	# --- INSPECT CARD (Inspect Mode only) ---
	_inspect_card = PanelContainer.new()
	_inspect_card.name = "InspectCard"
	_inspect_card.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_inspect_card.offset_left = 36
	_inspect_card.offset_right = -36
	_inspect_card.offset_top = -316
	_inspect_card.offset_bottom = -64
	_inspect_card.visible = false
	_inspect_card.add_theme_stylebox_override("panel", _style_panel(Color(0.07, 0.24, 0.64, 0.96), GOLD_RIM, 28, 4, 0.45))
	var ic_vb := VBoxContainer.new()
	ic_vb.add_theme_constant_override("separation", 14)
	ic_vb.alignment = BoxContainer.ALIGNMENT_CENTER

	_lbl_inspect_name = _make_hud_label(34, Color(1.0, 0.92, 0.48))
	_lbl_inspect_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ic_vb.add_child(_lbl_inspect_name)

	_lbl_inspect_level = _make_hud_label(25, Color(0.86, 0.95, 1.0))
	_lbl_inspect_level.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ic_vb.add_child(_lbl_inspect_level)

	var ic_btns := HBoxContainer.new()
	ic_btns.alignment = BoxContainer.ALIGNMENT_CENTER
	ic_btns.add_theme_constant_override("separation", 14)

	_btn_inspect_upgrade = Button.new()
	_btn_inspect_upgrade.custom_minimum_size = Vector2(228, 72)
	_style_button(_btn_inspect_upgrade, Color(0.08, 0.56, 0.28), Color(0.58, 0.98, 0.72), Color.WHITE, 23, 22, 3)
	_btn_inspect_upgrade.add_theme_constant_override("outline_size", 5)
	_btn_inspect_upgrade.pressed.connect(func() -> void: upgrade_inspected_building())
	ic_btns.add_child(_btn_inspect_upgrade)

	_btn_inspect_move = Button.new()
	_btn_inspect_move.custom_minimum_size = Vector2(168, 72)
	_style_button(_btn_inspect_move, Color(0.10, 0.38, 0.84), Color(0.62, 0.88, 1.0), Color.WHITE, 23, 22, 3)
	_btn_inspect_move.add_theme_constant_override("outline_size", 5)
	_btn_inspect_move.pressed.connect(_start_moving_inspected)
	ic_btns.add_child(_btn_inspect_move)

	_btn_inspect_back = Button.new()
	_btn_inspect_back.custom_minimum_size = Vector2(198, 72)
	_style_button(_btn_inspect_back, Color(0.84, 0.48, 0.06), Color(1.0, 0.88, 0.48), Color.WHITE, 23, 22, 3)
	_btn_inspect_back.add_theme_color_override("font_outline_color", Color(0.24, 0.10, 0.02, 0.95))
	_btn_inspect_back.add_theme_constant_override("outline_size", 5)
	_btn_inspect_back.pressed.connect(exit_inspect)
	ic_btns.add_child(_btn_inspect_back)

	ic_vb.add_child(ic_btns)
	_inspect_card.add_child(ic_vb)
	_root_ctl.add_child(_inspect_card)

	# --- BUILD MODE BAR (Build Mode only) ---
	_build_bar = PanelContainer.new()
	_build_bar.name = "BuildModeBar"
	_build_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_build_bar.offset_left = 18
	_build_bar.offset_right = -18
	_build_bar.offset_top = -356
	_build_bar.offset_bottom = -28
	_build_bar.visible = false
	_build_bar.add_theme_stylebox_override("panel", _style_panel(Color(0.07, 0.24, 0.64, 0.96), GOLD_RIM, 28, 4, 0.45))

	var bb_vb := VBoxContainer.new()
	bb_vb.add_theme_constant_override("separation", 12)

	_lbl_build_status = _make_hud_label(25, Color(0.54, 1.0, 0.68))
	_lbl_build_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bb_vb.add_child(_lbl_build_status)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 146)
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_build_cards_box = HBoxContainer.new()
	_build_cards_box.add_theme_constant_override("separation", 12)
	scroll.add_child(_build_cards_box)
	bb_vb.add_child(scroll)

	_populate_build_cards()

	var bb_btns := HBoxContainer.new()
	bb_btns.alignment = BoxContainer.ALIGNMENT_CENTER
	bb_btns.add_theme_constant_override("separation", 14)

	_btn_build_rotate = Button.new()
	_btn_build_rotate.custom_minimum_size = Vector2(188, 70)
	_style_button(_btn_build_rotate, Color(0.12, 0.44, 0.90), Color(0.62, 0.88, 1.0), Color.WHITE, 22, 22, 3)
	_btn_build_rotate.pressed.connect(func() -> void: rotate_build_preview(PI / 4.0))
	bb_btns.add_child(_btn_build_rotate)

	_btn_build_confirm = Button.new()
	_btn_build_confirm.custom_minimum_size = Vector2(198, 70)
	_style_button(_btn_build_confirm, Color(0.10, 0.70, 0.36), Color(0.62, 1.0, 0.76), Color.WHITE, 24, 22, 3)
	_btn_build_confirm.pressed.connect(func() -> void: confirm_build_preview())
	bb_btns.add_child(_btn_build_confirm)

	_btn_build_cancel = Button.new()
	_btn_build_cancel.custom_minimum_size = Vector2(168, 70)
	_style_button(_btn_build_cancel, Color(0.76, 0.18, 0.24), Color(1.0, 0.62, 0.66), Color.WHITE, 22, 22, 3)
	_btn_build_cancel.pressed.connect(cancel_build_mode)
	bb_btns.add_child(_btn_build_cancel)

	bb_vb.add_child(bb_btns)
	_build_bar.add_child(bb_vb)
	_root_ctl.add_child(_build_bar)


func _make_dock_action_button(icon_path: String, bg: Color, border: Color) -> Button:
	var btn := Button.new()
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.custom_minimum_size = Vector2(150, 114)
	btn.icon = _resolve_icon_tex(icon_path)
	btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	btn.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	btn.expand_icon = true
	btn.add_theme_constant_override("icon_max_width", 56)
	btn.add_theme_constant_override("h_separation", 4)
	_style_button(btn, bg, border, Color.WHITE, 23, 24, 3)
	return btn


func _populate_build_cards() -> void:
	for c: Node in _build_cards_box.get_children():
		c.queue_free()
	_build_card_buttons.clear()

	var buildable: Array[String] = schema.get_buildable_types()
	for tid: String in buildable:
		var spec: Dictionary = schema.get_spec(tid)
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(188, 130)
		var cost_info: Dictionary = schema.get_build_cost(tid)
		var is_ar_c: bool = (_loc() != null and bool(_loc().call("is_rtl")))
		var c_sym: String = ("جوهرة" if is_ar_c else "Gems") if str(cost_info["currency"]) in ["gems", "diamonds"] else ("ذهب" if is_ar_c else "Gold")
		var b_name: String = _tr_text(str(spec.get("nameKey", tid)))
		btn.text = "%s\n%s %s" % [b_name, _fmt_int(int(cost_info["cost"])), c_sym]
		var tex: Texture2D = _resolve_icon_tex(str(spec.get("icon", "")))
		if tex != null:
			btn.icon = tex
			btn.expand_icon = true
			btn.add_theme_constant_override("icon_max_width", 44)
		var is_sel: bool = (tid == build_type_id)
		_style_button(
			btn,
			Color(0.16, 0.44, 0.88, 0.98) if is_sel else Color(0.08, 0.24, 0.56, 0.92),
			Color(1.0, 0.84, 0.24) if is_sel else Color(0.48, 0.72, 0.98, 0.70),
			Color(1.0, 0.96, 0.84),
			18,
			18,
			3
		)
		var cap_tid: String = tid
		btn.pressed.connect(func() -> void:
			moving_building_id = ""
			build_type_id = cap_tid
			_rebuild_ghost_mesh()
			_update_build_card_highlights()
		)
		_build_cards_box.add_child(btn)
		_build_card_buttons[tid] = btn


func _update_build_card_highlights() -> void:
	for tid_var: Variant in _build_card_buttons.keys():
		var tid: String = str(tid_var)
		var btn: Button = _build_card_buttons[tid] as Button
		var is_sel: bool = (tid == build_type_id)
		_style_button(
			btn,
			Color(0.16, 0.44, 0.88, 0.98) if is_sel else Color(0.08, 0.24, 0.56, 0.92),
			Color(1.0, 0.84, 0.24) if is_sel else Color(0.48, 0.72, 0.98, 0.70),
			Color(1.0, 0.96, 0.84),
			18,
			18,
			3
		)


func _apply_hud_fonts() -> void:
	var hud_font: Font = _get_hud_font(700)
	var num_font: Font = _get_hud_font(700, true)
	if hud_font != null:
		_cairo_font = hud_font
	for ctl: Control in [
		_lbl_title, _lbl_inspect_name, _lbl_inspect_level, _lbl_build_status,
		_btn_time, _btn_home, _btn_dock_home, _btn_collection, _btn_arena, _btn_build,
		_btn_inspect_upgrade, _btn_inspect_move, _btn_inspect_back,
		_btn_build_rotate, _btn_build_confirm, _btn_build_cancel
	]:
		if ctl != null and hud_font != null:
			ctl.add_theme_font_override("font", hud_font)
	for num_lbl: Control in [_lbl_gold, _lbl_gems, _lbl_hearts]:
		if num_lbl != null and num_font != null:
			num_lbl.add_theme_font_override("font", num_font)


func _refresh_hud() -> void:
	if _lbl_title == null:
		return
	var loc: Node = _loc()
	var is_ar: bool = (loc != null and bool(loc.call("is_rtl")))
	# Keep HUD anchors predictable in LTR while Arabic Cairo labels shape natively in RTL
	_root_ctl.layout_direction = Control.LAYOUT_DIRECTION_LTR
	if _inspect_card != null:
		_inspect_card.layout_direction = Control.LAYOUT_DIRECTION_RTL if is_ar else Control.LAYOUT_DIRECTION_LTR
	if _build_bar != null:
		_build_bar.layout_direction = Control.LAYOUT_DIRECTION_RTL if is_ar else Control.LAYOUT_DIRECTION_LTR
	_apply_hud_fonts()

	_lbl_title.text = _tr_text("kingdom_title")
	_btn_home.text = ""
	_btn_dock_home.text = _tr_text("back_home")
	_btn_build.text = _tr_text("city_build")
	_btn_arena.text = ("الساحة" if is_ar else "Arena") if _tr_text("nav_arena") == "nav_arena" else _tr_text("nav_arena")
	_btn_collection.text = _tr_text("nav_collection")
	_btn_inspect_move.text = _tr_text("city_move")
	_btn_inspect_back.text = _tr_text("city_back")
	_btn_build_rotate.text = _tr_text("city_rotate")
	_btn_build_confirm.text = _tr_text("city_confirm")
	_btn_build_cancel.text = _tr_text("city_cancel")

	var t_key: String = "city_time_day"
	if current_time_of_day == "sunset":
		t_key = "city_time_sunset"
	elif current_time_of_day == "night":
		t_key = "city_time_night"
	_btn_time.text = _tr_text(t_key)

	var gs: Node = _gs()
	var g_val: int = int(gs.get("gold")) if gs != null else 0
	var d_val: int = int(gs.get("gems")) if gs != null else 0
	var h_val: int = int(gs.get("hearts")) if gs != null else 5
	_lbl_gold.text = _fmt_int(g_val)
	_lbl_gems.text = _fmt_int(d_val)
	if _lbl_hearts != null:
		_lbl_hearts.text = "%d/5" % h_val

	# Mode visibility invariants (joystick MUST hide during inspect & build!)
	_joystick_root.visible = (active_mode == "explore")
	_explore_dock.visible = (active_mode == "explore")
	_explore_bar.visible = (active_mode == "explore")
	_inspect_card.visible = (active_mode == "inspect")
	_build_bar.visible = (active_mode == "build")
	_ghost_root.visible = (active_mode == "build")

	if active_mode == "inspect":
		_refresh_inspect_card()
	elif active_mode == "build":
		_refresh_ghost_validation()
		_update_build_card_highlights()


func _refresh_inspect_card() -> void:
	var b: Dictionary = _find_building(selected_building_id)
	if b.is_empty():
		return
	var btype: String = str(b.get("type", ""))
	var spec: Dictionary = schema.get_spec(btype)
	var blv: int = maxi(1, int(b.get("level", 1)))
	var max_lv: int = maxi(1, int(spec.get("maxLevel", 1)))
	_lbl_inspect_name.text = _tr_text(str(spec.get("nameKey", btype)))
	_lbl_inspect_level.text = "Lv %d / %d" % [blv, max_lv]
	var up_cost: int = schema.get_upgrade_cost(btype, blv)
	if up_cost <= 0 or blv >= max_lv:
		_btn_inspect_upgrade.text = "MAX"
		_btn_inspect_upgrade.disabled = true
	else:
		_btn_inspect_upgrade.text = "%s (%d)" % [_tr_text("city_upgrade"), up_cost]
		var gs: Node = _gs()
		var can_up: bool = true if gs == null else bool(gs.call("can_afford", str(spec.get("upgradeCurrency", "coins")), up_cost))
		_btn_inspect_upgrade.disabled = not can_up
	_btn_inspect_move.disabled = not bool(spec.get("movable", true))


func _enter_tree() -> void:
	if _lbl_title != null:
		call_deferred("_apply_quality_profile")
		call_deferred("_populate_build_cards")
		call_deferred("_refresh_hud")


func _on_gamestate_changed() -> void:
	if not is_inside_tree():
		return
	_apply_quality_profile()
	_refresh_hud()


func _on_language_changed(_lang: String) -> void:
	if not is_inside_tree():
		return
	_populate_build_cards()
	_refresh_hud()


func _cycle_time_of_day() -> void:
	if current_time_of_day == "day":
		set_time_of_day("sunset")
	elif current_time_of_day == "sunset":
		set_time_of_day("night")
	else:
		set_time_of_day("day")


func set_time_of_day(mode: String) -> void:
	var norm: String = mode.to_lower()
	if not norm in ["day", "sunset", "night"]:
		norm = "day"
	current_time_of_day = norm
	_apply_time_of_day_visuals(norm)
	_save_city_state()
	_refresh_hud()


func _apply_time_of_day_visuals(mode: String) -> void:
	if _sky_mat == null or _sun == null or _world_env == null:
		return
	var env: Environment = _world_env.environment
	var lantern_emit: float = 0.35
	var lantern_energy: float = 0.0

	if mode == "sunset":
		_sky_mat.sky_top_color = Color(0.24, 0.20, 0.50)
		_sky_mat.sky_horizon_color = Color(0.92, 0.52, 0.26)
		_sky_mat.ground_horizon_color = Color(0.82, 0.46, 0.24)
		_sky_mat.ground_bottom_color = Color(0.38, 0.24, 0.16)
		_sun.light_color = Color(1.0, 0.66, 0.36)
		_sun.light_energy = 0.72
		_sun.rotation_degrees = Vector3(-16.0, 62.0, 0.0)
		_fill_light.light_color = Color(0.68, 0.52, 0.86)
		_fill_light.light_energy = 0.18
		_fill_light.rotation_degrees = Vector3(-28.0, -120.0, 0.0)
		env.ambient_light_color = Color(0.82, 0.58, 0.44)
		env.ambient_light_energy = 0.22
		env.tonemap_exposure = 0.70
		env.fog_light_color = Color(0.88, 0.56, 0.34)
		lantern_emit = 2.4
		lantern_energy = 1.4
		_water_mat_fountain.emission_energy_multiplier = 0.36
		_water_mat_nile.emission_energy_multiplier = 0.20
		if _water_caustics_nile != null:
			_water_caustics_nile.set_shader_parameter("base_color", Color(0.07, 0.25, 0.44, 0.94))
			_water_caustics_nile.set_shader_parameter("shallow_color", Color(0.28, 0.48, 0.58, 0.94))
			_water_caustics_nile.set_shader_parameter("sky_tint", Color(0.95, 0.62, 0.38, 1.0))
		if _water_caustics_fountain != null:
			_water_caustics_fountain.set_shader_parameter("base_color", Color(0.09, 0.44, 0.58, 0.88))
			_water_caustics_fountain.set_shader_parameter("shallow_color", Color(0.32, 0.66, 0.72, 0.88))
			_water_caustics_fountain.set_shader_parameter("sky_tint", Color(0.98, 0.70, 0.46, 1.0))
	elif mode == "night":
		_sky_mat.sky_top_color = Color(0.03, 0.06, 0.18)
		_sky_mat.sky_horizon_color = Color(0.11, 0.20, 0.42)
		_sky_mat.ground_horizon_color = Color(0.08, 0.12, 0.24)
		_sky_mat.ground_bottom_color = Color(0.04, 0.06, 0.12)
		_sun.light_color = Color(0.62, 0.78, 1.0)
		_sun.light_energy = 0.40
		_sun.rotation_degrees = Vector3(-52.0, -35.0, 0.0)
		_fill_light.light_color = Color(0.32, 0.42, 0.78)
		_fill_light.light_energy = 0.16
		_fill_light.rotation_degrees = Vector3(-20.0, 145.0, 0.0)
		env.ambient_light_color = Color(0.28, 0.38, 0.62)
		env.ambient_light_energy = 0.18
		env.tonemap_exposure = 0.74
		env.fog_light_color = Color(0.10, 0.16, 0.32)
		lantern_emit = 3.8
		lantern_energy = 2.6
		_water_mat_fountain.emission_energy_multiplier = 0.58
		_water_mat_nile.emission_energy_multiplier = 0.28
		if _water_caustics_nile != null:
			_water_caustics_nile.set_shader_parameter("base_color", Color(0.02, 0.14, 0.28, 0.95))
			_water_caustics_nile.set_shader_parameter("shallow_color", Color(0.06, 0.28, 0.44, 0.95))
			_water_caustics_nile.set_shader_parameter("sky_tint", Color(0.28, 0.46, 0.76, 1.0))
		if _water_caustics_fountain != null:
			_water_caustics_fountain.set_shader_parameter("base_color", Color(0.04, 0.30, 0.46, 0.90))
			_water_caustics_fountain.set_shader_parameter("shallow_color", Color(0.12, 0.56, 0.70, 0.90))
			_water_caustics_fountain.set_shader_parameter("sky_tint", Color(0.42, 0.68, 0.95, 1.0))
	else:
		# Rich sunlit Egyptian day with crisp shadow contrast & zero white blowout
		_sky_mat.sky_top_color = Color(0.12, 0.48, 0.94)
		_sky_mat.sky_horizon_color = Color(0.54, 0.80, 0.98)
		_sky_mat.ground_horizon_color = Color(0.84, 0.73, 0.52)
		_sky_mat.ground_bottom_color = Color(0.72, 0.58, 0.36)
		_sun.light_color = Color(1.0, 0.94, 0.82)
		_sun.light_energy = 0.68
		_sun.rotation_degrees = Vector3(-42.0, 28.0, 0.0)
		_fill_light.light_color = Color(0.58, 0.80, 1.0)
		_fill_light.light_energy = 0.14
		_fill_light.rotation_degrees = Vector3(-22.0, -142.0, 0.0)
		env.ambient_light_color = Color(0.74, 0.79, 0.86)
		env.ambient_light_energy = 0.22
		env.tonemap_exposure = 0.76
		env.fog_light_color = Color(0.66, 0.82, 0.96)
		lantern_emit = 0.20
		lantern_energy = 0.0
		_water_mat_fountain.emission_energy_multiplier = 0.22
		_water_mat_nile.emission_energy_multiplier = 0.14
		if _water_caustics_nile != null:
			_water_caustics_nile.set_shader_parameter("base_color", Color(0.05, 0.36, 0.56, 0.94))
			_water_caustics_nile.set_shader_parameter("shallow_color", Color(0.12, 0.62, 0.72, 0.94))
			_water_caustics_nile.set_shader_parameter("sky_tint", Color(0.68, 0.89, 1.0, 1.0))
		if _water_caustics_fountain != null:
			_water_caustics_fountain.set_shader_parameter("base_color", Color(0.08, 0.58, 0.72, 0.88))
			_water_caustics_fountain.set_shader_parameter("shallow_color", Color(0.18, 0.80, 0.86, 0.88))
			_water_caustics_fountain.set_shader_parameter("sky_tint", Color(0.76, 0.95, 1.0, 1.0))

	for bulb_mat: StandardMaterial3D in _lantern_bulbs:
		bulb_mat.emission_energy_multiplier = lantern_emit
	for omni: OmniLight3D in _lantern_lights:
		omni.light_energy = lantern_energy


func _find_building(bid: String) -> Dictionary:
	for b_var: Variant in buildings:
		if typeof(b_var) == TYPE_DICTIONARY:
			var b: Dictionary = b_var
			if str(b.get("id", "")) == bid:
				return b
	return {}


func _find_valid_open_spot(type_id: String, preferred: Vector2, rot_rad: float) -> Vector2:
	var snapped: Vector2 = schema.snap_to_grid(preferred)
	var check0: Dictionary = schema.validate_placement(type_id, snapped.x, snapped.y, rot_rad, buildings, unlocked_zones, moving_building_id)
	if bool(check0.get("valid", false)):
		return snapped
	var cell: float = float(schema.grid_cell)
	for ring: int in range(1, 30):
		var step: float = float(ring) * cell
		for ix: int in range(-ring, ring + 1):
			for iz: int in range(-ring, ring + 1):
				if absi(ix) != ring and absi(iz) != ring:
					continue
				var cand := Vector2(snapped.x + float(ix) * cell, snapped.y + float(iz) * cell)
				var res: Dictionary = schema.validate_placement(type_id, cand.x, cand.y, rot_rad, buildings, unlocked_zones, moving_building_id)
				if bool(res.get("valid", false)):
					return cand
	return snapped


# --- PUBLIC 3-MODE & TEST HELPERS ---

func enter_build_mode(type_id: String = "nile_villa") -> void:
	selected_building_id = ""
	if _selection_ring != null:
		_selection_ring.visible = false
	moving_building_id = ""
	build_type_id = type_id if not schema.get_spec(type_id).is_empty() else "nile_villa"
	build_preview_rot = 0.0
	var preferred := Vector2(4.5, 10.5)
	if _player_body != null:
		preferred = Vector2(_player_body.position.x + 4.5, clampf(_player_body.position.z + 3.5, -14.0, 14.0))
	build_preview_pos = _find_valid_open_spot(build_type_id, preferred, build_preview_rot)

	active_mode = "build"
	var defs: Dictionary = cam_solver.get_mode_defaults("build")
	target_cam_dist = float(defs["dist"])
	target_cam_pitch = float(defs["pitch"])
	target_cam_yaw = float(defs["yaw"])
	target_cam_focus = Vector3(build_preview_pos.x * 0.35, 0.8, build_preview_pos.y * 0.35)
	cam_dist = target_cam_dist
	cam_pitch = target_cam_pitch
	cam_yaw = target_cam_yaw
	cam_focus = target_cam_focus

	_joy_vector = Vector2.ZERO
	_joy_touch_id = -1
	_joy_mouse_active = false
	_rebuild_ghost_mesh()
	_apply_camera_transform()
	_refresh_hud()


func _start_moving_inspected() -> void:
	var b: Dictionary = _find_building(selected_building_id)
	if b.is_empty():
		return
	var btype: String = str(b.get("type", ""))
	var spec: Dictionary = schema.get_spec(btype)
	if not bool(spec.get("movable", true)):
		return
	moving_building_id = selected_building_id
	build_type_id = btype
	build_preview_pos = Vector2(float(b.get("x", 0.0)), float(b.get("z", 0.0)))
	build_preview_rot = float(b.get("rotation", 0.0))
	active_mode = "build"
	var defs: Dictionary = cam_solver.get_mode_defaults("build")
	target_cam_dist = float(defs["dist"])
	target_cam_pitch = float(defs["pitch"])
	target_cam_focus = Vector3(build_preview_pos.x, 0.8, build_preview_pos.y)
	_selection_ring.visible = false
	_joy_vector = Vector2.ZERO
	_rebuild_ghost_mesh()
	_refresh_hud()


func move_build_preview(x: float, z: float) -> void:
	build_preview_pos = schema.snap_to_grid(Vector2(x, z))
	_refresh_ghost_validation()


func rotate_build_preview(delta_rad: float = PI / 4.0) -> void:
	build_preview_rot = wrapf(build_preview_rot + delta_rad, 0.0, TAU)
	_refresh_ghost_validation()


func confirm_build_preview() -> Dictionary:
	if active_mode != "build":
		return {"ok": false, "reason": "not_in_build_mode", "building_id": ""}
	_refresh_ghost_validation()
	if not build_preview_valid:
		return {"ok": false, "reason": build_preview_reason, "building_id": ""}

	# Moving existing building does NOT charge currency
	if not moving_building_id.is_empty():
		var moved_id: String = moving_building_id
		for i: int in range(buildings.size()):
			var b: Dictionary = buildings[i]
			if str(b.get("id", "")) == moved_id:
				b["x"] = build_preview_pos.x
				b["z"] = build_preview_pos.y
				b["rotation"] = build_preview_rot
				buildings[i] = b
				break
		if _building_nodes.has(moved_id):
			var node: Node3D = _building_nodes[moved_id] as Node3D
			node.position = Vector3(build_preview_pos.x, 0.0, build_preview_pos.y)
			node.rotation.y = build_preview_rot
		moving_building_id = ""
		active_mode = "explore"
		_restore_explore_camera()
		_save_city_state()
		_refresh_hud()
		return {"ok": true, "reason": "moved", "building_id": moved_id}

	# New placement: charge currency ONLY on Confirm!
	var cost_info: Dictionary = schema.get_build_cost(build_type_id)
	var currency: String = str(cost_info["currency"])
	var cost_amt: int = int(cost_info["cost"])
	var gs: Node = _gs()
	if gs != null and cost_amt > 0:
		var paid: bool = bool(gs.call("spend_currency", currency, cost_amt))
		if not paid:
			return {"ok": false, "reason": "insufficient_funds", "building_id": ""}

	var next_seq: int = int(city_state.get("nextBuildingSeq", buildings.size() + 10))
	city_state["nextBuildingSeq"] = next_seq + 1
	var new_id: String = "bld_%s_%d" % [build_type_id, next_seq]
	var new_bld := {
		"id": new_id,
		"type": build_type_id,
		"x": build_preview_pos.x,
		"z": build_preview_pos.y,
		"rotation": build_preview_rot,
		"level": 1,
		"lastCollectedAt": int(Time.get_unix_time_from_system()) * 1000,
	}
	buildings.append(new_bld)
	_spawn_single_building_node(new_bld)
	active_mode = "explore"
	_restore_explore_camera()
	_save_city_state()
	_refresh_hud()
	return {"ok": true, "reason": "placed", "building_id": new_id}


func cancel_build_mode() -> void:
	moving_building_id = ""
	active_mode = "explore"
	_restore_explore_camera()
	_refresh_hud()


func inspect_building(building_id: String) -> bool:
	var b: Dictionary = _find_building(building_id)
	if b.is_empty():
		return false
	selected_building_id = building_id
	var btype: String = str(b.get("type", ""))
	var spec: Dictionary = schema.get_spec(btype)
	var frame: Dictionary = cam_solver.compute_inspect_frame(b, spec)
	inspect_bounds = frame
	active_mode = "inspect"
	target_cam_focus = frame["focus"] as Vector3
	target_cam_dist = float(frame["dist"])
	target_cam_pitch = float(frame["pitch"])
	target_cam_yaw = float(frame["yaw"])
	cam_focus = target_cam_focus
	cam_dist = target_cam_dist
	cam_pitch = target_cam_pitch
	cam_yaw = target_cam_yaw

	# Highlight ring under selected building
	var fp: Vector2 = schema.get_footprint(btype)
	_selection_ring.position = Vector3(float(b.get("x", 0.0)), 0.06, float(b.get("z", 0.0)))
	var ring_s: float = maxf(fp.x, fp.y) * 0.34
	_selection_ring.scale = Vector3(ring_s, 0.22, ring_s)
	_selection_ring.visible = true

	_joy_vector = Vector2.ZERO
	_joy_touch_id = -1
	_joy_mouse_active = false
	_apply_camera_transform()
	_refresh_hud()
	return true


func exit_inspect() -> void:
	selected_building_id = ""
	if _selection_ring != null:
		_selection_ring.visible = false
	active_mode = "explore"
	_restore_explore_camera()
	_refresh_hud()


func upgrade_inspected_building() -> Dictionary:
	if active_mode != "inspect" or selected_building_id.is_empty():
		return {"ok": false, "reason": "no_selection"}
	var idx: int = -1
	for i: int in range(buildings.size()):
		var b: Dictionary = buildings[i]
		if str(b.get("id", "")) == selected_building_id:
			idx = i
			break
	if idx < 0:
		return {"ok": false, "reason": "not_found"}
	var cur: Dictionary = buildings[idx]
	var btype: String = str(cur.get("type", ""))
	var spec: Dictionary = schema.get_spec(btype)
	var blv: int = maxi(1, int(cur.get("level", 1)))
	var max_lv: int = maxi(1, int(spec.get("maxLevel", 1)))
	if blv >= max_lv:
		return {"ok": false, "reason": "max_level"}
	var cost: int = schema.get_upgrade_cost(btype, blv)
	var currency: String = str(spec.get("upgradeCurrency", "coins"))
	var gs: Node = _gs()
	if gs != null and cost > 0:
		if not bool(gs.call("spend_currency", currency, cost)):
			return {"ok": false, "reason": "insufficient_funds"}
	cur["level"] = blv + 1
	buildings[idx] = cur
	if _building_nodes.has(selected_building_id):
		var old_n: Node = _building_nodes[selected_building_id] as Node
		old_n.queue_free()
		_building_nodes.erase(selected_building_id)
	_spawn_single_building_node(cur)
	_save_city_state()
	_refresh_hud()
	return {"ok": true, "reason": "upgraded", "new_level": blv + 1}


func _restore_explore_camera() -> void:
	var defs: Dictionary = cam_solver.get_mode_defaults("explore")
	target_cam_dist = float(defs["dist"])
	target_cam_pitch = float(defs["pitch"])
	if _player_body != null:
		target_cam_focus = cam_solver.compute_explore_focus(_player_body.position, _player_yaw)


func _snap_camera_to_explore_default() -> void:
	var defs: Dictionary = cam_solver.get_mode_defaults("explore")
	cam_dist = float(defs["dist"])
	cam_pitch = float(defs["pitch"])
	cam_yaw = float(defs["yaw"])
	target_cam_dist = cam_dist
	target_cam_pitch = cam_pitch
	target_cam_yaw = cam_yaw
	if _player_body != null:
		cam_focus = cam_solver.compute_explore_focus(_player_body.position, _player_yaw)
		target_cam_focus = cam_focus
	_apply_camera_transform()


func _apply_camera_transform() -> void:
	if _camera == null:
		return
	var clamped: Dictionary = cam_solver.clamp_for_mode(active_mode, cam_dist, cam_pitch, inspect_bounds)
	var c_dist: float = float(clamped["dist"])
	var c_pitch: float = float(clamped["pitch"])
	var safe_dist: float = cam_solver.compute_collision_safe_dist(
		cam_focus,
		cam_yaw,
		c_pitch,
		c_dist,
		buildings,
		Callable(schema, "get_spec"),
		selected_building_id
	)
	var cam_pos: Vector3 = cam_solver.compute_camera_position(cam_focus, cam_yaw, c_pitch, safe_dist)
	_camera.global_position = cam_pos
	_camera.look_at(cam_focus, Vector3.UP)


# --- INPUT & GESTURES ---

func _on_joystick_gui_input(event: InputEvent) -> void:
	if active_mode != "explore":
		return
	if event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event as InputEventScreenTouch
		if st.pressed and _joy_touch_id < 0:
			_joy_touch_id = st.index
			_update_joystick_from_local(st.position)
			get_viewport().set_input_as_handled()
		elif not st.pressed and st.index == _joy_touch_id:
			_joy_touch_id = -1
			_reset_joystick()
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		var sd: InputEventScreenDrag = event as InputEventScreenDrag
		if sd.index == _joy_touch_id:
			_update_joystick_from_local(sd.position)
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_joy_mouse_active = true
				_update_joystick_from_local(mb.position)
			else:
				_joy_mouse_active = false
				_reset_joystick()
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _joy_mouse_active:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		_update_joystick_from_local(mm.position)
		get_viewport().set_input_as_handled()


func _update_joystick_from_local(local_pos: Vector2) -> void:
	var center: Vector2 = _joystick_root.size * 0.5
	var delta: Vector2 = local_pos - center
	if delta.length() > _joy_radius:
		delta = delta.normalized() * _joy_radius
	_joy_vector = delta / _joy_radius
	_joy_knob.position = center + delta - (_joy_knob.size * 0.5)


func _reset_joystick() -> void:
	_joy_vector = Vector2.ZERO
	if _joystick_root != null and _joy_knob != null:
		_joy_knob.position = (_joystick_root.size - _joy_knob.size) * 0.5


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event as InputEventScreenTouch
		if st.pressed:
			_active_touches[st.index] = st.position
			if _active_touches.size() == 1:
				_pointer_down = true
				_pointer_start_pos = st.position
				_pointer_last_pos = st.position
				_pointer_drag_dist = 0.0
				_pointer_down_time = _elapsed
				_is_dragging_ghost = (active_mode == "build" and _is_screen_pos_near_ghost(st.position))
			elif _active_touches.size() == 2:
				var pts: Array = _active_touches.values()
				_prev_pinch_dist = (pts[0] as Vector2).distance_to(pts[1] as Vector2)
		else:
			_active_touches.erase(st.index)
			if _active_touches.size() < 2:
				_prev_pinch_dist = 0.0
			if _active_touches.is_empty() and _pointer_down:
				_pointer_down = false
				if _pointer_drag_dist < 14.0 and (_elapsed - _pointer_down_time) < 0.45:
					_handle_tap(st.position)
				_is_dragging_ghost = false
	elif event is InputEventScreenDrag:
		var sd: InputEventScreenDrag = event as InputEventScreenDrag
		_active_touches[sd.index] = sd.position
		if _active_touches.size() >= 2:
			var pts: Array = _active_touches.values()
			var cur_d: float = (pts[0] as Vector2).distance_to(pts[1] as Vector2)
			if _prev_pinch_dist > 1.0:
				var zoom_delta: float = (_prev_pinch_dist - cur_d) * 0.035
				_apply_zoom_delta(zoom_delta)
			_prev_pinch_dist = cur_d
		elif _pointer_down:
			var rel: Vector2 = sd.relative
			_pointer_drag_dist += rel.length()
			if active_mode == "build" and _is_dragging_ghost:
				_move_ghost_to_screen_pos(sd.position)
			else:
				_apply_orbit_delta(rel)
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_apply_zoom_delta(-1.25)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_apply_zoom_delta(1.25)
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_pointer_down = true
				_pointer_start_pos = mb.position
				_pointer_last_pos = mb.position
				_pointer_drag_dist = 0.0
				_pointer_down_time = _elapsed
				_is_dragging_ghost = (active_mode == "build" and _is_screen_pos_near_ghost(mb.position))
			else:
				if _pointer_down and _pointer_drag_dist < 14.0 and (_elapsed - _pointer_down_time) < 0.45:
					_handle_tap(mb.position)
				_pointer_down = false
				_is_dragging_ghost = false
	elif event is InputEventMouseMotion and _pointer_down and _active_touches.is_empty():
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		_pointer_drag_dist += mm.relative.length()
		if active_mode == "build" and _is_dragging_ghost:
			_move_ghost_to_screen_pos(mm.position)
		else:
			_apply_orbit_delta(mm.relative)


func _apply_orbit_delta(rel: Vector2) -> void:
	target_cam_yaw -= rel.x * 0.0075
	target_cam_pitch += rel.y * 0.0055
	var clamped: Dictionary = cam_solver.clamp_for_mode(active_mode, target_cam_dist, target_cam_pitch, inspect_bounds)
	target_cam_pitch = float(clamped["pitch"])


func _apply_zoom_delta(delta_d: float) -> void:
	target_cam_dist += delta_d
	var clamped: Dictionary = cam_solver.clamp_for_mode(active_mode, target_cam_dist, target_cam_pitch, inspect_bounds)
	target_cam_dist = float(clamped["dist"])


func _screen_to_ground(screen_pos: Vector2) -> Variant:
	if _camera == null:
		return null
	var ro: Vector3 = _camera.project_ray_origin(screen_pos)
	var rd: Vector3 = _camera.project_ray_normal(screen_pos)
	if absf(rd.y) < 0.001:
		return null
	var t: float = -ro.y / rd.y
	if t <= 0.0:
		return null
	return ro + rd * t


func _is_screen_pos_near_ghost(screen_pos: Vector2) -> bool:
	var hit: Variant = _screen_to_ground(screen_pos)
	if hit == null:
		return false
	var pt: Vector3 = hit as Vector3
	var dx: float = pt.x - build_preview_pos.x
	var dz: float = pt.z - build_preview_pos.y
	return (dx * dx + dz * dz) <= 9.0


func _move_ghost_to_screen_pos(screen_pos: Vector2) -> void:
	var hit: Variant = _screen_to_ground(screen_pos)
	if hit == null:
		return
	var pt: Vector3 = hit as Vector3
	move_build_preview(pt.x, pt.z)


func _pick_building_at_screen_pos(screen_pos: Vector2) -> String:
	if _camera == null:
		return ""
	var ro: Vector3 = _camera.project_ray_origin(screen_pos)
	var rd: Vector3 = _camera.project_ray_normal(screen_pos)
	var best_id: String = ""
	var best_t: float = 9999.0

	for b_var: Variant in buildings:
		if typeof(b_var) != TYPE_DICTIONARY:
			continue
		var b: Dictionary = b_var
		var bid: String = str(b.get("id", ""))
		var btype: String = str(b.get("type", ""))
		var spec: Dictionary = schema.get_spec(btype)
		if bool(spec.get("walkable", false)):
			continue
		var bx: float = float(b.get("x", 0.0))
		var bz: float = float(b.get("z", 0.0))
		var rot: float = float(b.get("rotation", 0.0))
		var fp: Vector2 = schema.get_footprint(btype)
		var bh: float = maxf(1.2, cam_solver.estimate_building_height(btype))
		var c: float = cos(rot)
		var s: float = sin(rot)
		# Transform ray into building local space
		var dx: float = ro.x - bx
		var dz: float = ro.z - bz
		var lro := Vector3(dx * c - dz * s, ro.y, dx * s + dz * c)
		var lrd := Vector3(rd.x * c - rd.z * s, rd.y, rd.x * s + rd.z * c)
		var aabb := AABB(Vector3(-fp.x * 0.5, 0.0, -fp.y * 0.5), Vector3(fp.x, bh, fp.y))
		var hit_var: Variant = aabb.intersects_ray(lro, lrd)
		if hit_var != null:
			var hpt: Vector3 = hit_var as Vector3
			var t: float = hpt.distance_to(lro)
			if t < best_t:
				best_t = t
				best_id = bid
	return best_id


func _handle_tap(screen_pos: Vector2) -> void:
	if active_mode == "build":
		_move_ghost_to_screen_pos(screen_pos)
	elif active_mode == "explore" or active_mode == "inspect":
		var picked: String = _pick_building_at_screen_pos(screen_pos)
		if not picked.is_empty():
			inspect_building(picked)
		elif active_mode == "inspect":
			exit_inspect()


# --- SIMULATION & ANIMATION ---

func _process(delta: float) -> void:
	_elapsed += delta
	_update_environment_animations(delta)
	_update_camera_smooth(delta)


func _physics_process(delta: float) -> void:
	_update_player(delta)
	_update_citizens(delta)


func _update_environment_animations(delta: float) -> void:
	# Animate shimmering water UVs
	if _water_mat_nile != null:
		_water_mat_nile.uv1_offset.y += delta * 0.08
	if _water_mat_fountain != null:
		_water_mat_fountain.uv1_offset.x += delta * 0.05
	if _fountain_jet != null:
		var jet_s: float = 0.90 + sin(_elapsed * 4.8) * 0.14
		_fountain_jet.scale = Vector3(1.0, jet_s, 1.0)
		_fountain_jet.rotation.y += delta * 0.65

	# Subtle bob/spin & radiant shimmer pulse on crystal fountain spires
	for c_entry: Dictionary in _fountain_crystals:
		var cnode: MeshInstance3D = c_entry["node"] as MeshInstance3D
		var base_y: float = float(c_entry["base_y"])
		var ph: float = float(c_entry["phase"])
		var is_ctr: bool = bool(c_entry["is_center"])
		cnode.position.y = base_y + sin(_elapsed * (2.2 if is_ctr else 1.7) + ph) * (0.045 if is_ctr else 0.018)
		if is_ctr:
			cnode.rotation.y += delta * 0.45
		var cmat: StandardMaterial3D = c_entry["mat"] as StandardMaterial3D
		if cmat != null:
			var base_e: float = float(c_entry["base_emit"])
			cmat.emission_energy_multiplier = base_e + sin(_elapsed * 2.8 + ph) * 0.25

	# Expanding translucent water ripple rings across the turquoise basin
	for r_entry: Dictionary in _fountain_ripples:
		var rnode: MeshInstance3D = r_entry["node"] as MeshInstance3D
		var rmat: StandardMaterial3D = r_entry["mat"] as StandardMaterial3D
		var rph: float = fmod(_elapsed * 0.36 + float(r_entry["phase"]), 1.0)
		var rad_s: float = lerpf(0.75, 2.15, rph)
		rnode.scale = Vector3(rad_s, 0.12, rad_s)
		rmat.albedo_color.a = (1.0 - rph) * 0.56

	# Orbiting cyan & gold water-ring sparkle motes
	for s_entry: Dictionary in _fountain_sparkles:
		var sp: MeshInstance3D = s_entry["node"] as MeshInstance3D
		var rad: float = float(s_entry["radius"])
		var spd: float = float(s_entry["speed"])
		var h: float = float(s_entry["height"])
		var ph: float = float(s_entry["phase"])
		var ang: float = _elapsed * spd + ph
		sp.position = Vector3(cos(ang) * rad, h + sin(_elapsed * 2.6 + ph) * 0.16, sin(ang) * rad)
		var sc: float = 0.72 + sin(_elapsed * 4.5 + ph * 1.7) * 0.32
		sp.scale = Vector3.ONE * sc

	for entry: Dictionary in _lotus_blooms:
		var lnode: Node3D = entry["node"] as Node3D
		var base_y: float = float(entry["base_y"])
		var ph: float = float(entry["phase"])
		lnode.position.y = base_y + sin(_elapsed * 2.1 + ph) * 0.018
		lnode.rotation.z = sin(_elapsed * 1.4 + ph) * 0.04

	# Animate 3 gliding Nile feluccas
	for f_entry: Dictionary in _feluccas:
		var boat: Node3D = f_entry["node"] as Node3D
		var dir: float = float(f_entry["dir"])
		var spd: float = float(f_entry["speed"])
		var ph: float = float(f_entry["phase"])
		var z_pos: float = float(f_entry["z"]) + dir * spd * delta
		if z_pos > 62.0:
			z_pos = -62.0
		elif z_pos < -62.0:
			z_pos = 62.0
		f_entry["z"] = z_pos
		boat.position.z = z_pos
		boat.position.y = 0.03 + sin(_elapsed * 1.8 + ph) * 0.04
		boat.rotation.z = sin(_elapsed * 1.2 + ph) * 0.035

	# Gentle breeze sway on palm trees
	for i: int in range(_palm_nodes.size()):
		var p: Node3D = _palm_nodes[i]
		p.rotation.z = sin(_elapsed * 0.9 + float(i) * 0.7) * 0.02


func _get_player_input_vec() -> Vector2:
	if active_mode != "explore":
		return Vector2.ZERO
	var v: Vector2 = _joy_vector
	var kx: float = 0.0
	var kz: float = 0.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		kx -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		kx += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		kz -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		kz += 1.0
	if absf(kx) > 0.01 or absf(kz) > 0.01:
		v = Vector2(kx, kz)
	if v.length() > 1.0:
		v = v.normalized()
	return v


func _resolve_world_collision(pos_xz: Vector2, radius: float) -> Vector2:
	var p: Vector2 = pos_xz
	# Keep inside unlocked bounds padded slightly
	var bounds: Rect2 = schema.get_unlocked_bounds(unlocked_zones)
	p.x = clampf(p.x, bounds.position.x + radius, bounds.end.x - radius)
	p.y = clampf(p.y, bounds.position.y + radius, bounds.end.y - radius)

	# Fountain collision circle
	var fx: float = float(schema.fountain.get("x", 0.0))
	var fz: float = float(schema.fountain.get("z", 0.0))
	var fr: float = float(schema.fountain.get("radius", 2.65)) + radius
	var f_diff := Vector2(p.x - fx, p.y - fz)
	var f_dist: float = f_diff.length()
	if f_dist < fr:
		var push_dir: Vector2 = (f_diff / f_dist) if f_dist > 0.001 else Vector2(0.0, 1.0)
		p = Vector2(fx, fz) + push_dir * fr

	# Non-walkable building OBBs
	for b_var: Variant in buildings:
		if typeof(b_var) != TYPE_DICTIONARY:
			continue
		var b: Dictionary = b_var
		var btype: String = str(b.get("type", ""))
		var spec: Dictionary = schema.get_spec(btype)
		if bool(spec.get("walkable", false)):
			continue
		var fp: Vector2 = schema.get_footprint(btype)
		var obb: Dictionary = schema.make_obb(
			float(b.get("x", 0.0)),
			float(b.get("z", 0.0)),
			float(b.get("rotation", 0.0)),
			fp.x,
			fp.y
		)
		p = schema.resolve_circle_against_obb(p.x, p.y, radius, obb, 0.05)

	return p


func _update_player(delta: float) -> void:
	if _player_body == null:
		return
	var inp: Vector2 = _get_player_input_vec()
	if inp.length_squared() > 0.002:
		# Move relative to camera yaw so "Up" always moves forward into the screen!
		var fwd_xz := Vector2(sin(cam_yaw), cos(cam_yaw))
		var right_xz := Vector2(-cos(cam_yaw), sin(cam_yaw))
		var world_dir: Vector2 = (fwd_xz * (-inp.y) + right_xz * inp.x).normalized()
		var next_xz := Vector2(_player_body.position.x, _player_body.position.z) + world_dir * PLAYER_MOVE_SPEED * inp.length() * delta
		next_xz = _resolve_world_collision(next_xz, float(schema.player_radius))
		_player_body.position.x = next_xz.x
		_player_body.position.z = next_xz.y
		var desired_yaw: float = atan2(world_dir.x, world_dir.y)
		_player_yaw = lerp_angle(_player_yaw, desired_yaw, clampf(delta * 10.0, 0.0, 1.0))
		_player_visual.rotation.y = _player_yaw

		# Lively heroic walking bob + stride sway on real Blender 3D Pharaoh Lion
		_player_walk_phase += delta * 11.2 * maxf(0.55, inp.length())
		var bob: float = absf(sin(_player_walk_phase)) * 0.095
		var sway: float = sin(_player_walk_phase)
		_player_visual.position.y = bob
		if _player_model_root != null:
			_player_model_root.rotation.z = sway * 0.055
			_player_model_root.rotation.x = 0.045 + absf(sway) * 0.02
		if _player_torso != null:
			_player_torso.rotation.x = _player_torso_rest_rot.x + 0.03
			_player_torso.rotation.y = _player_torso_rest_rot.y + sway * 0.06
		if _player_head != null:
			_player_head.rotation.y = _player_head_rest_rot.y - sway * 0.04
			_player_head.rotation.x = _player_head_rest_rot.x + absf(sway) * 0.03
		if _player_arm_l != null:
			_player_arm_l.rotation.x = _player_arm_l_rest_rot.x + sway * 0.36
		if _player_arm_r != null:
			_player_arm_r.rotation.x = _player_arm_r_rest_rot.x - sway * 0.36
		if _player_cape != null:
			_player_cape.rotation.x = _player_cape_rest_rot.x + 0.14 + absf(sway) * 0.10
		if _player_tail != null:
			_player_tail.rotation.y = _player_tail_rest_rot.y + sin(_player_walk_phase * 0.85) * 0.24
		_player_moved_dirty = true
		_player_save_timer = 1.2
	else:
		var t_idle: float = clampf(delta * 8.5, 0.0, 1.0)
		var breath: float = sin(_elapsed * 2.1)
		_player_visual.position.y = lerpf(_player_visual.position.y, 0.0, t_idle)
		if _player_model_root != null:
			_player_model_root.rotation.z = lerpf(_player_model_root.rotation.z, 0.0, t_idle)
			_player_model_root.rotation.x = lerpf(_player_model_root.rotation.x, 0.0, t_idle)
		if _player_torso != null:
			_player_torso.rotation.x = lerpf(_player_torso.rotation.x, _player_torso_rest_rot.x + breath * 0.015, t_idle)
			_player_torso.rotation.y = lerpf(_player_torso.rotation.y, _player_torso_rest_rot.y, t_idle)
		if _player_head != null:
			_player_head.rotation.x = lerpf(_player_head.rotation.x, _player_head_rest_rot.x - breath * 0.018, t_idle)
			_player_head.rotation.y = lerpf(_player_head.rotation.y, _player_head_rest_rot.y + sin(_elapsed * 0.9) * 0.04, t_idle)
		if _player_arm_l != null:
			_player_arm_l.rotation.x = lerpf(_player_arm_l.rotation.x, _player_arm_l_rest_rot.x + breath * 0.03, t_idle)
		if _player_arm_r != null:
			_player_arm_r.rotation.x = lerpf(_player_arm_r.rotation.x, _player_arm_r_rest_rot.x - breath * 0.03, t_idle)
		if _player_cape != null:
			_player_cape.rotation.x = lerpf(_player_cape.rotation.x, _player_cape_rest_rot.x + 0.03 + sin(_elapsed * 1.8) * 0.03, t_idle)
		if _player_tail != null:
			_player_tail.rotation.y = _player_tail_rest_rot.y + sin(_elapsed * 2.2) * 0.12
		if _player_moved_dirty:
			_player_save_timer -= delta
			if _player_save_timer <= 0.0:
				_player_moved_dirty = false
				_save_city_state()


func _update_citizens(delta: float) -> void:
	for entry: Dictionary in _citizens:
		var node: Node3D = entry["node"] as Node3D
		var visual: Node3D = entry.get("visual", node) as Node3D
		var legs: Array = entry["legs"] as Array
		var arms: Array = entry.get("arms", []) as Array
		var torso: Node3D = entry.get("torso", null) as Node3D
		var wait_t: float = float(entry["wait"])
		if wait_t > 0.0:
			entry["wait"] = wait_t - delta
			var ph_idle: float = float(entry["phase"])
			var ti: float = clampf(delta * 7.0, 0.0, 1.0)
			visual.position.y = lerpf(visual.position.y, 0.0, ti)
			visual.rotation.z = lerpf(visual.rotation.z, 0.0, ti)
			if legs.size() == 2:
				(legs[0] as Node3D).rotation.x = lerpf((legs[0] as Node3D).rotation.x, 0.0, ti)
				(legs[1] as Node3D).rotation.x = lerpf((legs[1] as Node3D).rotation.x, 0.0, ti)
			if arms.size() == 2:
				(arms[0] as Node3D).rotation.x = lerpf((arms[0] as Node3D).rotation.x, 0.0, ti)
				(arms[1] as Node3D).rotation.x = lerpf((arms[1] as Node3D).rotation.x, 0.0, ti)
			if torso != null:
				torso.rotation.z = lerpf(torso.rotation.z, sin(_elapsed * 1.4 + ph_idle) * 0.025, ti)
			continue
		var tgt: Vector2 = entry["target"] as Vector2
		var cur := Vector2(node.position.x, node.position.z)
		var to_t: Vector2 = tgt - cur
		var dist: float = to_t.length()
		if dist < 0.75:
			var wps: Array = entry["waypoints"] as Array
			var next_idx: int = (int(floor(_elapsed * 3.0 + float(entry["phase"]) * 7.0)) + randi()) % wps.size()
			entry["target"] = wps[next_idx]
			entry["wait"] = 0.8 + float(next_idx % 3) * 0.65
			continue

		var spd: float = float(entry["speed"])
		var dir: Vector2 = to_t / dist
		var next_xz: Vector2 = _resolve_world_collision(cur + dir * spd * delta, 0.42)
		var moved: Vector2 = next_xz - cur
		if moved.length_squared() < 0.00001:
			# Blocked: pick a new waypoint
			var wps2: Array = entry["waypoints"] as Array
			entry["target"] = wps2[randi() % wps2.size()]
			continue
		node.position.x = next_xz.x
		node.position.z = next_xz.y
		var desired_yaw: float = atan2(moved.x, moved.y)
		node.rotation.y = lerp_angle(node.rotation.y, desired_yaw, clampf(delta * 6.5, 0.0, 1.0))
		var ph: float = float(entry["phase"]) + delta * 7.2
		entry["phase"] = ph
		var sw: float = sin(ph)
		visual.position.y = absf(sw) * 0.055
		visual.rotation.z = sw * 0.04
		if legs.size() == 2:
			(legs[0] as Node3D).rotation.x = sw * 0.42
			(legs[1] as Node3D).rotation.x = -sw * 0.42
		if arms.size() == 2:
			(arms[0] as Node3D).rotation.x = -sw * 0.34
			(arms[1] as Node3D).rotation.x = sw * 0.34
		if torso != null:
			torso.rotation.z = -sw * 0.03


func _update_camera_smooth(delta: float) -> void:
	if active_mode == "explore" and _player_body != null:
		target_cam_focus = cam_solver.compute_explore_focus(_player_body.position, _player_yaw)
	elif active_mode == "build":
		target_cam_focus = Vector3(build_preview_pos.x * 0.45, 0.7, build_preview_pos.y * 0.45)

	var t: float = clampf(delta * 6.5, 0.0, 1.0)
	cam_focus = cam_focus.lerp(target_cam_focus, t)
	cam_yaw = lerp_angle(cam_yaw, target_cam_yaw, t)
	cam_pitch = lerpf(cam_pitch, target_cam_pitch, t)
	cam_dist = lerpf(cam_dist, target_cam_dist, t)
	_apply_camera_transform()


func get_debug_snapshot() -> Dictionary:
	var gs: Node = _gs()
	return {
		"mode": active_mode,
		"time_of_day": current_time_of_day,
		"building_count": buildings.size(),
		"citizens_count": _citizens.size(),
		"feluccas_count": _feluccas.size(),
		"palms_count": _palm_nodes.size(),
		"lanterns_count": _lantern_lights.size(),
		"lotus_count": _lotus_blooms.size(),
		"loaded_glb_count": _glb_cache.size(),
		"selected_building_id": selected_building_id,
		"build_type": build_type_id,
		"build_pos": {"x": build_preview_pos.x, "z": build_preview_pos.y},
		"build_rot": build_preview_rot,
		"build_valid": build_preview_valid,
		"build_reason": build_preview_reason,
		"joystick_visible": _joystick_root.visible if _joystick_root != null else false,
		"inspect_card_visible": _inspect_card.visible if _inspect_card != null else false,
		"build_bar_visible": _build_bar.visible if _build_bar != null else false,
		"player_pos": {
			"x": _player_body.position.x if _player_body != null else 0.0,
			"z": _player_body.position.z if _player_body != null else 0.0,
			"yaw": _player_yaw,
		},
		"camera_pos": {
			"x": _camera.global_position.x if _camera != null else 0.0,
			"y": _camera.global_position.y if _camera != null else 0.0,
			"z": _camera.global_position.z if _camera != null else 0.0,
		},
		"camera_dist": cam_dist,
		"camera_pitch": cam_pitch,
		"camera_yaw": cam_yaw,
		"gold": int(gs.get("gold")) if gs != null else 0,
		"gems": int(gs.get("gems")) if gs != null else 0,
		"buildings": buildings.duplicate(true),
	}
