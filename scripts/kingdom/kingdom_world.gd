class_name KingdomWorld
extends Node3D
## EGYSMASH — Official Godot 4.8 Kingdom 3D World Controller.
## Sunlit Egyptian oasis city with 19 Blender GLBs, animated Nile River & 3 feluccas,
## stepped Giza pyramids, central royal fountain with 8 lotus blooms, Pharaoh Lion
## player controller, 12 wandering Egyptian citizens, Day/Sunset/Night lighting,
## 3-mode camera (explore / inspect / build), and bilingual Baloo Bhaijaan 2 / Fredoka RTL/LTR mobile HUD.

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
const FONT_PATH := "res://assets/fonts/BalooBhaijaan2.ttf"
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
var build_category: String = "all"
var build_preview_pos: Vector2 = Vector2(4.0, 10.5)
var build_preview_rot: float = 0.0
var build_preview_valid: bool = false
var build_preview_reason: String = "ok"
var moving_building_id: String = ""
var cam_zoom_preset_idx: int = 1

# Camera state
var cam_yaw: float = CameraScript.EXPLORE_DEFAULT_YAW
var cam_pitch: float = CameraScript.EXPLORE_DEFAULT_PITCH
var cam_dist: float = CameraScript.EXPLORE_DEFAULT_DIST
var cam_focus: Vector3 = Vector3(0.0, CameraScript.EXPLORE_LOOK_HEIGHT, -1.1)
var target_cam_yaw: float = CameraScript.EXPLORE_DEFAULT_YAW
var target_cam_pitch: float = CameraScript.EXPLORE_DEFAULT_PITCH
var target_cam_dist: float = CameraScript.EXPLORE_DEFAULT_DIST
var target_cam_focus: Vector3 = Vector3(0.0, CameraScript.EXPLORE_LOOK_HEIGHT, -1.1)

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
var _joy_radius: float = 74.0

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
var _semantic_mats: Dictionary = {} # K_* -> StandardMaterial3D
var _building_nodes: Dictionary = {} # building_id -> Node3D
var _zone_lock_nodes: Dictionary = {} # zone_id -> Node3D
var _selection_ring: MeshInstance3D
var _build_grid_mesh: MeshInstance3D
var _soft_shadow_tex: Texture2D
var _palace_door_tex: Texture2D
var _plaza_marble_tex: Texture2D
var _lawn_grid_tex: Texture2D
var _runner_carpet_tex: Texture2D
var _tex_sun_icon: Texture2D
var _tex_sunset_icon: Texture2D
var _tex_moon_icon: Texture2D
var _tex_camera_icon: Texture2D
var _tex_orbit_arrow: Texture2D
var _tex_avatar_circle: Texture2D

# Environment animated refs
var _water_mat_nile: StandardMaterial3D
var _water_mat_fountain: StandardMaterial3D
var _water_caustics_nile: ShaderMaterial
var _water_caustics_fountain: ShaderMaterial
var _nile_water_mesh: MeshInstance3D
var _fountain_water_mesh: MeshInstance3D
var _fountain_upper_water_mesh: MeshInstance3D
var _fountain_glb_water_surfaces: Array[Dictionary] = [] # { mesh, surface }
var _sandstone_road_mat: StandardMaterial3D
var _ground_pbr_mats: Array[Dictionary] = [] # { mat, normal_tex, normal_scale, roughness_tex, roughness_scalar, ao_tex, ao_light_affect }
var _fountain_jet: MeshInstance3D
var _fountain_finial: MeshInstance3D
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
var _lbl_gold: Label
var _lbl_gems: Label
var _lbl_hearts: Label
var _lbl_player_level: Label
var _btn_settings: Button
var _btn_time: Button
var _btn_cam_mode: Button
var _avatar_btn: Button
var _orbit_hint_pill: PanelContainer
var _lbl_orbit_hint: Label
var _build_status_pill: PanelContainer
var _build_status_dot: Panel
var _lbl_build_status: Label
var _bottom_nav_root: Control
var _nav_tab_buttons: Dictionary = {} # tab_id -> Button
var _nav_tab_icons: Dictionary = {} # tab_id -> TextureRect
var _nav_tab_labels: Dictionary = {} # tab_id -> Label
var _nav_tab_boxes: Dictionary = {} # tab_id -> VBoxContainer
var _joystick_root: Control
var _joy_knob: Panel
var _inspect_card: PanelContainer
var _inspect_icon_rect: TextureRect
var _lbl_inspect_name: Label
var _lbl_inspect_level: Label
var _btn_inspect_upgrade: Button
var _btn_inspect_move: Button
var _btn_inspect_demolish: Button
var _btn_inspect_back: Button
var _build_bar: VBoxContainer
var _build_cat_buttons: Dictionary = {} # cat_id -> Button
var _build_cards_box: HBoxContainer
var _btn_build_rotate: Button
var _btn_build_confirm: Button
var _btn_build_cancel: Button
var _build_card_buttons: Dictionary = {} # type_id -> Button
var _settings_popup: PanelContainer
var _lbl_settings_title: Label
var _btn_set_sound: Button
var _btn_set_lang: Button
var _btn_set_quality: Button
var _btn_set_motion: Button
var _btn_set_close: Button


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


func _reduce_motion() -> bool:
	var gs: Node = _gs()
	if gs != null and gs.has_method("get_reduce_motion"):
		return bool(gs.call("get_reduce_motion"))
	return false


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
		_sun.directional_shadow_max_distance = 62.0
		_sun.shadow_bias = 0.025
		_sun.shadow_normal_bias = 1.0
		_sun.directional_shadow_fade_start = 0.85
		if is_perf:
			_sun.shadow_enabled = false
		elif is_qual:
			_sun.shadow_enabled = true
			_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if is_compat else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
			_sun.shadow_blur = 1.6
		else:
			_sun.shadow_enabled = true
			_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
			_sun.shadow_blur = 1.4

	if _world_env != null and _world_env.environment != null:
		var env: Environment = _world_env.environment
		if is_perf:
			env.fog_enabled = false
			env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
		else:
			env.fog_enabled = true
			env.fog_density = 0.0005
			env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED if is_compat else Environment.REFLECTION_SOURCE_SKY

	var use_caustics: bool = not is_perf
	var nile_mat: Material = _water_caustics_nile if (use_caustics and _water_caustics_nile != null and _water_caustics_nile.shader != null) else _water_mat_nile
	var fountain_mat: Material = _water_caustics_fountain if (use_caustics and _water_caustics_fountain != null and _water_caustics_fountain.shader != null) else _water_mat_fountain
	if _nile_water_mesh != null and is_instance_valid(_nile_water_mesh) and nile_mat != null:
		_nile_water_mesh.material_override = nile_mat
	if _fountain_water_mesh != null and is_instance_valid(_fountain_water_mesh) and fountain_mat != null:
		_fountain_water_mesh.material_override = fountain_mat
	if _fountain_upper_water_mesh != null and is_instance_valid(_fountain_upper_water_mesh) and fountain_mat != null:
		_fountain_upper_water_mesh.material_override = fountain_mat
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


func _is_compat_renderer() -> bool:
	return OS.has_feature("web") or RenderingServer.get_current_rendering_method() == "gl_compatibility"


func _setup_materials() -> void:
	_ground_pbr_mats.clear()
	_semantic_mats.clear()
	var is_compat: bool = _is_compat_renderer()

	_water_mat_nile = StandardMaterial3D.new()
	_water_mat_nile.albedo_color = Color(0.08, 0.56, 0.78, 0.94)
	_water_mat_nile.roughness = 0.14
	_water_mat_nile.metallic = 0.14
	_water_mat_nile.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_water_mat_nile.emission_enabled = true
	_water_mat_nile.emission = Color(0.05, 0.34, 0.52)
	_water_mat_nile.emission_energy_multiplier = 0.24

	_water_mat_fountain = StandardMaterial3D.new()
	_water_mat_fountain.albedo_color = Color(0.14, 0.78, 0.94, 0.92)
	_water_mat_fountain.roughness = 0.08
	_water_mat_fountain.metallic = 0.12
	_water_mat_fountain.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_water_mat_fountain.emission_enabled = true
	_water_mat_fountain.emission = Color(0.10, 0.58, 0.76)
	_water_mat_fountain.emission_energy_multiplier = 0.28

	_water_caustics_nile = MaterialLib.create_water_caustics_material(
		Color(0.06, 0.44, 0.66, 0.94),
		Color(0.16, 0.72, 0.84, 0.94),
		0.24,
		0.038
	)
	_water_caustics_nile.set_shader_parameter("uv_scale", 8.0)

	_water_caustics_fountain = MaterialLib.create_water_caustics_material(
		Color(0.10, 0.54, 0.74, 0.92),
		Color(0.20, 0.74, 0.86, 0.92),
		0.14,
		0.048
	)
	_water_caustics_fountain.set_shader_parameter("uv_scale", 2.8)
	_water_caustics_fountain.set_shader_parameter("fresnel_strength", 0.22)

	_palace_door_tex = _make_palace_door_texture()
	_plaza_marble_tex = _make_marble_tile_texture()
	_lawn_grid_tex = _make_lawn_grid_texture()
	_runner_carpet_tex = _make_runner_carpet_texture()

	_sandstone_road_mat = _make_mat(Color(0.90, 0.84, 0.71), 0.76, 0.02)
	_sandstone_road_mat.albedo_texture = _plaza_marble_tex
	_sandstone_road_mat.uv1_scale = Vector3(1.5, 1.5, 1.0)

	# Semantic PBR material table matching crown-smash-3d CityAssetFactory.js
	# calibrated for rich warm sandstone & antique-24K gold under gl_compatibility & mobile
	var gold_metal: float = 0.34 if is_compat else 0.62
	var gold_rough: float = 0.24 if is_compat else 0.20
	var gold_emit: float = 0.08 if is_compat else 0.05

	var m_sand := _make_mat(Color(0.74, 0.54, 0.30), 0.78, 0.02)
	var m_sand_dark := _make_mat(Color(0.58, 0.40, 0.20), 0.84, 0.02)
	var m_marble := _make_mat(Color(0.91, 0.88, 0.81), 0.46, 0.02)
	var m_cream := _make_mat(Color(0.92, 0.89, 0.82), 0.68, 0.0)
	var m_gold := _make_mat(Color(0.88, 0.65, 0.14), gold_rough, gold_metal, Color(0.70, 0.46, 0.04), gold_emit)
	var m_lapis := _make_mat(Color(0.09, 0.33, 0.84), 0.34, 0.10, Color(0.03, 0.12, 0.42), 0.04)
	var m_emerald := _make_mat(Color(0.09, 0.60, 0.34), 0.42, 0.06)
	var m_purple := _make_mat(Color(0.46, 0.15, 0.72), 0.38, 0.08)
	var m_crimson := _make_mat(Color(0.84, 0.12, 0.28), 0.46, 0.05)
	var m_wood := _make_mat(Color(0.46, 0.26, 0.11), 0.78, 0.02)
	var m_terracotta := _make_mat(Color(0.72, 0.30, 0.16), 0.76, 0.0)
	var m_window := _make_mat(Color(0.95, 0.84, 0.50), 0.30, 0.04, Color(0.96, 0.78, 0.28), 0.10)
	var m_awning_blue := _make_mat(Color(0.11, 0.38, 0.82), 0.68, 0.0)
	m_awning_blue.cull_mode = BaseMaterial3D.CULL_DISABLED
	var m_awning_purple := _make_mat(Color(0.48, 0.16, 0.74), 0.68, 0.0)
	m_awning_purple.cull_mode = BaseMaterial3D.CULL_DISABLED
	var m_rock := _make_mat(Color(0.58, 0.42, 0.24), 0.88, 0.0)
	var m_iron := _make_mat(Color(0.14, 0.17, 0.22), 0.44, 0.24 if is_compat else 0.55)
	var m_palm_trunk := _make_mat(Color(0.48, 0.28, 0.12), 0.88, 0.0)
	var m_palm_leaf := _make_mat(Color(0.15, 0.56, 0.21), 0.64, 0.0)
	m_palm_leaf.cull_mode = BaseMaterial3D.CULL_DISABLED
	var m_lotus_pink := _make_mat(Color(0.96, 0.34, 0.56), 0.38, 0.02, Color(0.86, 0.20, 0.42), 0.06)
	var m_amethyst := _make_mat(Color(0.72, 0.40, 0.96), 0.20, 0.12, Color(0.44, 0.16, 0.72), 0.32)
	var m_cyan := _make_mat(Color(0.28, 0.86, 0.98), 0.16, 0.10, Color(0.12, 0.68, 0.88), 0.24)
	var m_ember := _make_mat(Color(0.98, 0.52, 0.12), 0.32, 0.0, Color(0.96, 0.34, 0.0), 0.65)
	var m_dark_arch := _make_mat(Color(0.10, 0.06, 0.03), 0.94, 0.0)
	var m_palace_door := _make_mat(Color(0.94, 0.92, 0.88), 0.48, 0.08)
	m_palace_door.albedo_texture = _palace_door_tex

	_semantic_mats = {
		"K_Sandstone": m_sand,
		"K_SandstoneDark": m_sand_dark,
		"K_Marble": m_marble,
		"K_Cream": m_cream,
		"K_Gold": m_gold,
		"K_Lapis": m_lapis,
		"K_Emerald": m_emerald,
		"K_Purple": m_purple,
		"K_Crimson": m_crimson,
		"K_Wood": m_wood,
		"K_Terracotta": m_terracotta,
		"K_Water": _water_mat_fountain,
		"K_WindowGlow": m_window,
		"K_AwningBlue": m_awning_blue,
		"K_AwningPurple": m_awning_purple,
		"K_Rock": m_rock,
		"K_Iron": m_iron,
		"K_PalmTrunk": m_palm_trunk,
		"K_PalmLeaf": m_palm_leaf,
		"K_LotusPink": m_lotus_pink,
		"K_AmethystGlow": m_amethyst,
		"K_CyanGlow": m_cyan,
		"K_EmberGlow": m_ember,
		"K_DarkArch": m_dark_arch,
		"K_PalaceDoor": m_palace_door,
	}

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


func _apply_kingdom_glb_materials(root_node: Node, btype: String = "") -> void:
	var stack: Array[Node] = [root_node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi: MeshInstance3D = cur as MeshInstance3D
			if mi.mesh != null:
				for si: int in range(mi.mesh.get_surface_count()):
					var orig_m: Material = mi.mesh.surface_get_material(si)
					if orig_m is StandardMaterial3D:
						var raw_name: String = (orig_m as StandardMaterial3D).resource_name
						var base_key: String = raw_name.split(".")[0]
						if _semantic_mats.has(base_key):
							if base_key == "K_Water" and btype == "lotus_garden":
								mi.set_surface_override_material(si, _make_mat(Color(0.08, 0.44, 0.78), 0.18, 0.08, Color(0.04, 0.26, 0.54), 0.10))
							else:
								mi.set_surface_override_material(si, _semantic_mats[base_key] as Material)
		for child: Node in cur.get_children():
			stack.append(child)


func _setup_camera_and_lighting() -> void:
	_camera = Camera3D.new()
	_camera.name = "KingdomCamera3D"
	_camera.fov = 49.0
	_camera.near = 0.2
	_camera.far = 240.0
	add_child(_camera)

	var is_compat: bool = _is_compat_renderer()

	_world_env = WorldEnvironment.new()
	_world_env.name = "KingdomWorldEnv"
	var env := Environment.new()
	var sky := Sky.new()
	_sky_mat = ProceduralSkyMaterial.new()
	_sky_mat.sun_angle_max = 1.0
	_sky_mat.sky_energy_multiplier = 0.90
	sky.sky_material = _sky_mat
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.76, 0.82, 0.90)
	env.ambient_light_energy = 0.22
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED if is_compat else Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.74
	env.fog_enabled = true
	env.fog_density = 0.0005
	_world_env.environment = env
	add_child(_world_env)

	_sun = DirectionalLight3D.new()
	_sun.name = "SunLight"
	_sun.shadow_enabled = true
	_sun.directional_shadow_max_distance = 62.0
	_sun.shadow_bias = 0.025
	_sun.shadow_normal_bias = 1.0
	_sun.directional_shadow_fade_start = 0.85
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_sun.shadow_blur = 1.4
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
	return _make_marble_tile_texture()


func _make_marble_tile_texture() -> Texture2D:
	var sz: int = 128
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	# Warm sunlit cream limestone tiles with crisp visible stone seams (matching kb_after_01_overview.png)
	img.fill(Color(0.92, 0.89, 0.82, 1.0))
	img.fill_rect(Rect2i(0, 0, 64, 64), Color(0.94, 0.91, 0.84, 1.0))
	img.fill_rect(Rect2i(64, 64, 64, 64), Color(0.93, 0.90, 0.83, 1.0))
	var grout := Color(0.80, 0.75, 0.66, 1.0)
	img.fill_rect(Rect2i(0, 0, sz, 2), grout)
	img.fill_rect(Rect2i(0, 64, sz, 2), grout)
	img.fill_rect(Rect2i(0, 0, 2, sz), grout)
	img.fill_rect(Rect2i(64, 0, 2, sz), grout)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _make_lawn_grid_texture() -> Texture2D:
	var sz: int = 128
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	# Soft sunlit meadow sage oasis lawn with subtle lighter grid tiles matching kb_after_01_overview.png
	img.fill(Color(0.56, 0.72, 0.45, 1.0))
	img.fill_rect(Rect2i(0, 0, 64, 64), Color(0.58, 0.74, 0.47, 1.0))
	img.fill_rect(Rect2i(64, 64, 64, 64), Color(0.57, 0.73, 0.46, 1.0))
	var line_col := Color(0.66, 0.80, 0.54, 1.0)
	img.fill_rect(Rect2i(0, 0, sz, 2), line_col)
	img.fill_rect(Rect2i(0, 64, sz, 2), line_col)
	img.fill_rect(Rect2i(0, 0, 2, sz), line_col)
	img.fill_rect(Rect2i(64, 0, 2, sz), line_col)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _make_runner_carpet_texture() -> Texture2D:
	var sz: int = 128
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	# Crisp royal blue palace runner with subtle lighter grid & gold side seams
	img.fill(Color(0.09, 0.33, 0.84, 1.0))
	var seam := Color(0.14, 0.41, 0.90, 1.0)
	img.fill_rect(Rect2i(0, 0, sz, 2), seam)
	img.fill_rect(Rect2i(0, 64, sz, 2), seam)
	img.fill_rect(Rect2i(63, 0, 2, sz), seam)
	var gold := Color(0.98, 0.80, 0.22, 1.0)
	img.fill_rect(Rect2i(0, 0, 6, sz), gold)
	img.fill_rect(Rect2i(sz - 6, 0, 6, sz), gold)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _make_palace_door_texture() -> Texture2D:
	var sz: int = 128
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var lapis := Color(0.08, 0.25, 0.68, 1.0)
	var gold := Color(1.0, 0.84, 0.26, 1.0)
	var gold_bright := Color(1.0, 0.90, 0.42, 1.0)
	img.fill(lapis)
	for y: int in range(sz):
		for x: int in range(sz):
			var dx: float = float(x) - 64.0
			var dy: float = float(y) - 46.0
			var r: float = sqrt(dx * dx + dy * dy)
			var in_outer: bool = (y >= 46 and x >= 18 and x <= 110) or (y < 46 and r <= 46.0)
			var in_inner: bool = (y >= 48 and x >= 25 and x <= 103) or (y < 48 and sqrt(dx * dx + (float(y) - 48.0) * (float(y) - 48.0)) <= 39.0)
			if in_outer:
				img.set_pixel(x, y, gold)
			if in_inner:
				var t: float = float(y) / float(sz)
				var wood := Color(lerpf(0.46, 0.26, t), lerpf(0.22, 0.10, t), lerpf(0.08, 0.03, t), 1.0)
				img.set_pixel(x, y, wood)
	# Center vertical gold seam
	img.fill_rect(Rect2i(63, 10, 2, sz - 10), gold)
	# Left & right gilded rectangular panels
	for px: int in [32, 71]:
		img.fill_rect(Rect2i(px, 56, 25, 2), gold)
		img.fill_rect(Rect2i(px, 118, 25, 2), gold)
		img.fill_rect(Rect2i(px, 56, 2, 64), gold)
		img.fill_rect(Rect2i(px + 23, 56, 2, 64), gold)
	# Sun emblem in arch tympanum + two circular ring knockers
	for y: int in range(sz):
		for x: int in range(sz):
			var sd: float = sqrt(pow(float(x) - 64.0, 2.0) + pow(float(y) - 33.0, 2.0))
			if sd <= 8.0:
				img.set_pixel(x, y, gold_bright)
			for kx: float in [52.0, 76.0]:
				var kd: float = sqrt(pow(float(x) - kx, 2.0) + pow(float(y) - 84.0, 2.0))
				if kd >= 3.2 and kd <= 5.6:
					img.set_pixel(x, y, gold_bright)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _make_sun_icon_texture() -> Texture2D:
	var sz: int = 64
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var c: float = 31.5
	for y: int in range(sz):
		for x: int in range(sz):
			var dx: float = float(x) - c
			var dy: float = float(y) - c
			var r: float = sqrt(dx * dx + dy * dy)
			var col := Color(0, 0, 0, 0)
			if r <= 12.5:
				var g: float = clampf(1.0 - r / 14.0, 0.0, 1.0)
				col = Color(1.0, lerpf(0.76, 0.96, g), lerpf(0.10, 0.50, g), 1.0)
			elif r <= 14.0:
				col = Color(1.0, 0.78, 0.14, clampf((14.0 - r) / 1.5, 0.0, 1.0))
			elif r >= 16.5 and r <= 24.5:
				var ang: float = atan2(dy, dx)
				var spoke: float = absf(fposmod(ang + PI / 8.0, PI / 4.0) - PI / 8.0)
				var half_w: float = 0.14 * (1.0 - (r - 16.5) / 12.0)
				if spoke <= half_w:
					var aa: float = clampf((half_w - spoke) * 14.0, 0.0, 1.0)
					col = Color(1.0, 0.84, 0.22, aa)
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)


func _make_sunset_icon_texture() -> Texture2D:
	var sz: int = 64
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var c: float = 31.5
	for y: int in range(sz):
		for x: int in range(sz):
			var dx: float = float(x) - c
			var dy: float = float(y) - 38.0
			var r: float = sqrt(dx * dx + dy * dy)
			var col := Color(0, 0, 0, 0)
			if y >= 40 and y <= 45 and absf(dx) <= 22.0:
				col = Color(1.0, 0.86, 0.42, 0.95)
			elif y < 40 and r <= 15.0:
				var t: float = clampf(float(y) / 40.0, 0.0, 1.0)
				col = Color(1.0, lerpf(0.82, 0.42, t), lerpf(0.24, 0.14, t), 1.0)
			elif y < 38 and r >= 18.0 and r <= 25.0:
				var ang: float = atan2(dy, dx)
				var spoke: float = absf(fposmod(ang + PI / 6.0, PI / 3.0) - PI / 6.0)
				if spoke <= 0.12:
					col = Color(1.0, 0.72, 0.26, 0.92)
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)


func _make_moon_icon_texture() -> Texture2D:
	var sz: int = 64
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	for y: int in range(sz):
		for x: int in range(sz):
			var r1: float = sqrt(pow(float(x) - 30.0, 2.0) + pow(float(y) - 32.0, 2.0))
			var r2: float = sqrt(pow(float(x) - 38.5, 2.0) + pow(float(y) - 27.5, 2.0))
			var col := Color(0, 0, 0, 0)
			if r1 <= 19.5 and r2 >= 15.0:
				var a: float = clampf(minf(19.5 - r1, r2 - 15.0) * 1.4, 0.0, 1.0)
				col = Color(1.0, 0.90, 0.46, a)
			# Small twinkling star dot
			var rs: float = sqrt(pow(float(x) - 46.0, 2.0) + pow(float(y) - 20.0, 2.0))
			if rs <= 3.0:
				col = Color(1.0, 0.96, 0.76, clampf((3.0 - rs) * 0.8, 0.0, 1.0))
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)


func _make_camera_icon_texture() -> Texture2D:
	var sz: int = 64
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var gold := Color(1.0, 0.90, 0.52, 1.0)
	var fill := Color(0.20, 0.52, 0.98, 1.0)
	var lens := Color(1.0, 0.96, 0.80, 1.0)
	# Rounded camera body (x: 10..41, y: 18..46)
	for y: int in range(18, 47):
		for x: int in range(10, 42):
			var in_corner: bool = false
			if (x < 15 and y < 23) and sqrt(pow(float(x) - 15.0, 2.0) + pow(float(y) - 23.0, 2.0)) > 5.0:
				in_corner = true
			elif (x > 36 and y < 23) and sqrt(pow(float(x) - 36.0, 2.0) + pow(float(y) - 23.0, 2.0)) > 5.0:
				in_corner = true
			elif (x < 15 and y > 41) and sqrt(pow(float(x) - 15.0, 2.0) + pow(float(y) - 41.0, 2.0)) > 5.0:
				in_corner = true
			elif (x > 36 and y > 41) and sqrt(pow(float(x) - 36.0, 2.0) + pow(float(y) - 41.0, 2.0)) > 5.0:
				in_corner = true
			if in_corner:
				continue
			var border: bool = x <= 13 or x >= 38 or y <= 21 or y >= 43
			var col: Color = gold if border else fill
			var lr: float = sqrt(pow(float(x) - 25.5, 2.0) + pow(float(y) - 32.0, 2.0))
			if lr <= 5.2:
				col = lens
			img.set_pixel(x, y, col)
	# Right viewfinder wedge (x: 41..55, expanding from y=29..35 to y=20..44)
	for x: int in range(41, 56):
		var t: float = float(x - 41) / 14.0
		var half_h: float = lerpf(3.0, 12.0, t)
		var y0: int = int(round(32.0 - half_h))
		var y1: int = int(round(32.0 + half_h))
		for y: int in range(y0, y1 + 1):
			var is_edge: bool = (x >= 53 or y <= y0 + 2 or y >= y1 - 2)
			img.set_pixel(x, y, gold if is_edge else Color(1.0, 0.80, 0.22, 1.0))
	return ImageTexture.create_from_image(img)


func _make_orbit_arrow_texture() -> Texture2D:
	var sz: int = 36
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var c: float = 17.5
	var white := Color(1.0, 0.98, 0.90, 0.95)
	for y: int in range(sz):
		for x: int in range(sz):
			var dx: float = float(x) - c
			var dy: float = float(y) - c
			var r: float = sqrt(dx * dx + dy * dy)
			var ang: float = atan2(dy, dx) # -PI..PI
			# Circular arrow spanning 260 degrees leaving a crisp gap at top-right
			if absf(r - 10.5) <= 2.2 and not (ang > -1.25 and ang < -0.15):
				img.set_pixel(x, y, white)
	# Crisp arrowhead at top-right tip
	for y: int in range(5, 16):
		for x: int in range(18, 29):
			if (x - 18) + (15 - y) <= 9 and x >= 19 and y <= 14:
				img.set_pixel(x, y, white)
	return ImageTexture.create_from_image(img)


func _make_circular_avatar_texture() -> Texture2D:
	var sz: int = 128
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var src_tex: Texture2D = _resolve_icon_tex("res://assets/branding/egy_avatar.jpg")
	if src_tex == null:
		src_tex = _resolve_icon_tex("res://assets/icons/hero_young_pharaoh.png")
	var src_img: Image = null
	if src_tex != null:
		src_img = src_tex.get_image()
		if src_img != null:
			src_img = src_img.duplicate()
			if src_img.is_compressed():
				src_img.decompress()
			src_img.convert(Image.FORMAT_RGBA8)
			src_img.resize(sz, sz, Image.INTERPOLATE_BILINEAR)
	var half: float = float(sz - 1) * 0.5
	for y: int in range(sz):
		for x: int in range(sz):
			var dx: float = (float(x) - half) / half
			var dy: float = (float(y) - half) / half
			var r: float = sqrt(dx * dx + dy * dy)
			if r > 1.0:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
			elif r >= 0.87:
				var aa: float = clampf((1.0 - r) * 24.0, 0.0, 1.0)
				var gcol: Color = Color(1.0, 0.86, 0.30, aa) if dy < 0.0 else Color(0.92, 0.66, 0.10, aa)
				img.set_pixel(x, y, gcol)
			elif r >= 0.81:
				img.set_pixel(x, y, Color(0.11, 0.36, 0.86, 1.0))
			else:
				if src_img != null:
					img.set_pixel(x, y, src_img.get_pixel(x, y))
				else:
					img.set_pixel(x, y, Color(0.96, 0.74, 0.24, 1.0))
	return ImageTexture.create_from_image(img)


func _make_flat_annulus_mesh(inner_r: float, outer_r: float, segments: int, mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in range(segments):
		var a0: float = (TAU / float(segments)) * float(i)
		var a1: float = (TAU / float(segments)) * float(i + 1)
		var p_in0 := Vector3(cos(a0) * inner_r, 0.0, sin(a0) * inner_r)
		var p_out0 := Vector3(cos(a0) * outer_r, 0.0, sin(a0) * outer_r)
		var p_in1 := Vector3(cos(a1) * inner_r, 0.0, sin(a1) * inner_r)
		var p_out1 := Vector3(cos(a1) * outer_r, 0.0, sin(a1) * outer_r)
		st.set_normal(Vector3.UP)
		st.add_vertex(p_in0)
		st.set_normal(Vector3.UP)
		st.add_vertex(p_out0)
		st.set_normal(Vector3.UP)
		st.add_vertex(p_out1)
		st.set_normal(Vector3.UP)
		st.add_vertex(p_in0)
		st.set_normal(Vector3.UP)
		st.add_vertex(p_out1)
		st.set_normal(Vector3.UP)
		st.add_vertex(p_in1)
	var mesh: ArrayMesh = st.commit()
	if mesh != null and mat != null:
		mesh.surface_set_material(0, mat)
	return mesh


func _make_octahedron_mesh(radius: float, mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top := Vector3(0.0, radius, 0.0)
	var bot := Vector3(0.0, -radius, 0.0)
	var ring: Array[Vector3] = [
		Vector3(radius, 0.0, 0.0),
		Vector3(0.0, 0.0, radius),
		Vector3(-radius, 0.0, 0.0),
		Vector3(0.0, 0.0, -radius),
	]
	for i: int in range(4):
		var a: Vector3 = ring[i]
		var b: Vector3 = ring[(i + 1) % 4]
		# Upper facet
		var nu: Vector3 = (b - top).cross(a - top).normalized()
		st.set_normal(nu)
		st.add_vertex(top)
		st.set_normal(nu)
		st.add_vertex(b)
		st.set_normal(nu)
		st.add_vertex(a)
		# Lower facet
		var nl: Vector3 = (a - bot).cross(b - bot).normalized()
		st.set_normal(nl)
		st.add_vertex(bot)
		st.set_normal(nl)
		st.add_vertex(a)
		st.set_normal(nl)
		st.add_vertex(b)
	var mesh: ArrayMesh = st.commit()
	if mesh != null and mat != null:
		mesh.surface_set_material(0, mat)
	return mesh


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
				var rim_a: float = clampf((1.0 - r) * 32.0, 0.0, 1.0)
				col = Color(0.98, 0.84, 0.34, 0.92 * rim_a)
			elif r >= 0.91:
				col = Color(1.0, 0.97, 0.84, 0.72)
			else:
				var grad: float = clampf(0.18 + r * 0.24, 0.16, 0.44)
				col = Color(0.12, 0.22, 0.46, grad)
				if absf(r - 0.66) < 0.015:
					if fposmod(ang + PI, TAU / 26.0) < (TAU / 42.0):
						col = Color(1.0, 0.97, 0.84, 0.68)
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
			if r >= 0.87:
				var ea: float = clampf((1.0 - r) * 20.0, 0.0, 1.0)
				col = Color(1.0, 0.98, 0.88, 0.98 * ea)
			else:
				var sdx: float = dx + 0.14
				var sdy: float = dy + 0.26
				var sr: float = clampf(sqrt(sdx * sdx + sdy * sdy), 0.0, 1.2)
				var glow: float = clampf(1.0 - sr * 0.82, 0.0, 1.0)
				var r_c: float = lerpf(0.92, 1.0, glow)
				var g_c: float = lerpf(0.58, 0.95, glow)
				var b_c: float = lerpf(0.04, 0.62, glow * glow)
				var hx: float = dx * 1.12
				var hy: float = (dy + 0.34) * 2.0
				var hr: float = sqrt(hx * hx + hy * hy)
				if hr < 0.72:
					var ha: float = (1.0 - hr / 0.72) * 0.60
					r_c = lerpf(r_c, 1.0, ha)
					g_c = lerpf(g_c, 1.0, ha)
					b_c = lerpf(b_c, 0.94, ha)
				col = Color(r_c, g_c, b_c, 1.0)
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)


func _build_environment() -> void:
	_zone_lock_nodes.clear()
	var is_compat_k: bool = _is_compat_renderer()

	# 1. Vast sunlit golden Egyptian desert apron (circular horizon cleanly revealing clear blue sky above!)
	var desert := MeshInstance3D.new()
	var d_mesh := CylinderMesh.new()
	d_mesh.top_radius = 90.0
	d_mesh.bottom_radius = 90.0
	d_mesh.height = 0.22
	d_mesh.radial_segments = 64
	d_mesh.material = _make_mat(Color(0.76, 0.65, 0.44), 0.96, 0.0)
	desert.mesh = d_mesh
	desert.position = Vector3(0.0, -0.17, -6.0)
	desert.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_env_root.add_child(desert)

	# 2. Walkable Core City Cream/Limestone Courtyard [-17.5..13.5] x [-17.5..17.5]
	var core_stone_mat := _make_mat(Color(0.95, 0.92, 0.85), 0.82, 0.01)
	core_stone_mat.albedo_texture = _plaza_marble_tex
	core_stone_mat.uv1_scale = Vector3(11.0, 12.0, 1.0)
	var plaza := MeshInstance3D.new()
	var p_mesh := BoxMesh.new()
	p_mesh.size = Vector3(31.0, 0.06, 35.0)
	p_mesh.material = core_stone_mat
	plaza.mesh = p_mesh
	plaza.position = Vector3(-2.0, -0.032, 0.0)
	_env_root.add_child(plaza)

	# 3. Four Unlockable District Terraces + Sandstone/Gold Lock Fences (matching kb_after_01_overview.png)
	var north_lawn_mat := _make_mat(Color(0.92, 0.96, 0.90), 0.86, 0.0)
	north_lawn_mat.albedo_texture = _lawn_grid_tex
	north_lawn_mat.uv1_scale = Vector3(9.0, 3.0, 1.0)
	var east_lawn_mat := _make_mat(Color(0.92, 0.96, 0.90), 0.86, 0.0)
	east_lawn_mat.albedo_texture = _lawn_grid_tex
	east_lawn_mat.uv1_scale = Vector3(3.2, 10.0, 1.0)
	var west_sand_mat := _make_mat(Color(0.88, 0.79, 0.60), 0.88, 0.0)
	west_sand_mat.albedo_texture = _plaza_marble_tex
	west_sand_mat.uv1_scale = Vector3(3.0, 10.0, 1.0)
	var south_sand_mat := _make_mat(Color(0.88, 0.79, 0.60), 0.88, 0.0)
	south_sand_mat.albedo_texture = _plaza_marble_tex
	south_sand_mat.uv1_scale = Vector3(9.0, 3.0, 1.0)

	_add_curb_strip(Vector3(18.55, -0.036, 0.0), Vector3(9.9, 0.05, 31.0), east_lawn_mat)
	_add_curb_strip(Vector3(-22.05, -0.036, 0.0), Vector3(8.9, 0.05, 31.0), west_sand_mat)
	_add_curb_strip(Vector3(-1.0, -0.036, -22.05), Vector3(29.0, 0.05, 8.9), north_lawn_mat)
	_add_curb_strip(Vector3(-1.0, -0.036, 22.05), Vector3(29.0, 0.05, 8.9), south_sand_mat)

	# 4. Four Lush Sunlit Emerald Grass Lawn Quadrants framing the crisp white stone boulevards!
	var lawn_border_mat := _make_mat(Color(0.86, 0.78, 0.62), 0.82, 0.0)
	var lawn_quads: Array = [
		{"cx": -10.1, "cz": -10.3, "w": 13.0, "d": 12.6}, # NW lawn
		{"cx": 8.2, "cz": -10.3, "w": 9.2, "d": 12.6},    # NE lawn
		{"cx": -10.1, "cz": 10.2, "w": 13.0, "d": 12.8},  # SW lawn
		{"cx": 8.2, "cz": 10.2, "w": 9.2, "d": 12.8},     # SE lawn
	]
	for lq: Dictionary in lawn_quads:
		var lw: float = float(lq["w"])
		var ld: float = float(lq["d"])
		var lcx: float = float(lq["cx"])
		var lcz: float = float(lq["cz"])
		_add_curb_strip(Vector3(lcx, -0.012, lcz), Vector3(lw + 0.28, 0.018, ld + 0.28), lawn_border_mat)
		var l_mat := _make_mat(Color(1.0, 1.0, 1.0), 0.88, 0.0)
		l_mat.albedo_texture = _lawn_grid_tex
		l_mat.uv1_scale = Vector3(lw * 0.34, ld * 0.34, 1.0)
		_add_curb_strip(Vector3(lcx, -0.008, lcz), Vector3(lw, 0.018, ld), l_mat)

	# 5. Crisp Bright Cream/White Stone Boulevards (N-S & E-W)
	var blvd_ns_mat := _make_mat(Color(0.95, 0.93, 0.87), 0.78, 0.01)
	blvd_ns_mat.albedo_texture = _plaza_marble_tex
	blvd_ns_mat.uv1_scale = Vector3(2.2, 12.0, 1.0)
	_add_curb_strip(Vector3(0.0, -0.002, 0.0), Vector3(6.4, 0.014, 35.0), blvd_ns_mat)

	var blvd_ew_mat := _make_mat(Color(0.95, 0.93, 0.87), 0.78, 0.01)
	blvd_ew_mat.albedo_texture = _plaza_marble_tex
	blvd_ew_mat.uv1_scale = Vector3(11.0, 2.0, 1.0)
	_add_curb_strip(Vector3(-2.0, -0.003, 0.0), Vector3(31.0, 0.014, 6.0), blvd_ew_mat)

	# 6. Grand Central Bright Warm-White Marble Circular Plaza (r=6.85m) with Royal-Blue & Gold Rings!
	var medallion := MeshInstance3D.new()
	var med_mesh := CylinderMesh.new()
	med_mesh.top_radius = 6.85
	med_mesh.bottom_radius = 6.90
	med_mesh.height = 0.016
	med_mesh.radial_segments = 64
	var med_mat := _make_mat(Color(0.96, 0.94, 0.89), 0.76, 0.01)
	med_mat.albedo_texture = _plaza_marble_tex
	med_mat.uv1_scale = Vector3(4.5, 4.5, 1.0)
	med_mesh.material = med_mat
	medallion.mesh = med_mesh
	medallion.position = Vector3(0.0, 0.004, 0.0)
	_env_root.add_child(medallion)

	# Crisp flat Royal-Blue outer ring & 24K Gold inner ring with white marble stripe between!
	var blue_ring_mat := _make_mat(Color(0.14, 0.40, 0.82), 0.52, 0.04, Color(0.05, 0.16, 0.42), 0.03)
	var blue_ring := MeshInstance3D.new()
	blue_ring.mesh = _make_flat_annulus_mesh(6.36, 6.84, 64, blue_ring_mat)
	blue_ring.position = Vector3(0.0, 0.014, 0.0)
	blue_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_env_root.add_child(blue_ring)

	var gold_ring_mat := _make_mat(
		Color(0.92, 0.70, 0.16),
		0.32,
		0.24 if is_compat_k else 0.50,
		Color(0.72, 0.48, 0.04),
		0.08 if is_compat_k else 0.05
	)
	var gold_ring := MeshInstance3D.new()
	gold_ring.mesh = _make_flat_annulus_mesh(5.96, 6.20, 64, gold_ring_mat)
	gold_ring.position = Vector3(0.0, 0.014, 0.0)
	gold_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_env_root.add_child(gold_ring)

	# 12 Subtle Radial Inlaid Gold Compass Rays cleanly between fountain base (2.82m) and inner gold ring (5.96m)
	var spoke_mat := _make_mat(Color(0.84, 0.73, 0.48), 0.68, 0.04)
	for s_i: int in range(12):
		var sa: float = (TAU / 12.0) * float(s_i)
		var spoke := MeshInstance3D.new()
		var sp_bm := BoxMesh.new()
		sp_bm.size = Vector3(0.11, 0.004, 3.12)
		sp_bm.material = spoke_mat
		spoke.mesh = sp_bm
		spoke.position = Vector3(sin(sa) * 4.40, 0.013, cos(sa) * 4.40)
		spoke.rotation.y = sa
		spoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_env_root.add_child(spoke)

	# 7. Crisp Royal-Blue Runner Carpet straight to the Royal Palace door (z = -6.78..-9.95, ZERO overlap with fountain!)
	var runner_mat := _make_mat(Color(0.92, 0.94, 0.98), 0.56, 0.04)
	runner_mat.albedo_texture = _runner_carpet_tex
	runner_mat.uv1_scale = Vector3(1.0, 2.0, 1.0)
	_add_curb_strip(Vector3(0.0, 0.014, -8.36), Vector3(2.90, 0.008, 3.18), runner_mat)
	_add_curb_strip(Vector3(0.0, 0.015, -6.82), Vector3(2.94, 0.010, 0.12), gold_ring_mat)
	_add_curb_strip(Vector3(0.0, 0.015, -9.90), Vector3(2.94, 0.010, 0.12), gold_ring_mat)

	# 8. Lock Fences (sandstone posts + gold diamond finials + gold rope) along locked district borders
	_build_zone_lock_fence("north_royal_gardens", "x", -17.65, -14.5, 12.5)
	_build_zone_lock_fence("south_festival_harbor", "x", 17.65, -14.5, 12.5)
	_build_zone_lock_fence("east_oasis", "z", 13.65, -14.0, 14.0)
	_build_zone_lock_fence("west_bazaar_district", "z", -17.65, -14.0, 14.0)
	_refresh_zone_lock_visibility()

	# 9. Subtle Build Mode Placement Grid (visible ONLY in build mode!)
	_build_grid_mesh = _create_build_grid_overlay()
	_build_grid_mesh.visible = false
	_env_root.add_child(_build_grid_mesh)

	# 10. Central Two-Tier Lotus Fountain (king_fountain.glb + animated turquoise caustics + 8 pink & gold petals + crystal finial)
	_build_central_fountain()

	# 11. Distant flanking stepped Giza Pyramids & soft golden desert dunes (clear open sky behind Palace!)
	_build_giza_pyramids()

	# 12. Shimmering Nile River & 3 gliding white-sailed feluccas
	_build_nile_and_feluccas()

	# 13. Oasis Palm Trees, Royal Street Lantern Posts & Flowering Green Shrubs
	_build_palms_and_lanterns()


func _build_zone_lock_fence(zone_id: String, axis: String, border_pos: float, span_min: float, span_max: float) -> void:
	var grp := Node3D.new()
	grp.name = "LockFence_%s" % zone_id
	var post_mat: Material = _semantic_mats.get("K_SandstoneDark", _make_mat(Color(0.68, 0.48, 0.24), 0.84)) as Material
	var gold_mat: Material = _semantic_mats.get("K_Gold", _make_mat(Color(0.98, 0.78, 0.20), 0.26, 0.30)) as Material
	var post_mesh := CylinderMesh.new()
	post_mesh.top_radius = 0.21
	post_mesh.bottom_radius = 0.26
	post_mesh.height = 1.42
	post_mesh.radial_segments = 8
	post_mesh.material = post_mat
	var finial_mesh: ArrayMesh = _make_octahedron_mesh(0.22, gold_mat)

	var t_pos: float = span_min
	while t_pos <= span_max + 0.1:
		var px: float = border_pos if axis == "z" else t_pos
		var pz: float = t_pos if axis == "z" else border_pos
		var post := MeshInstance3D.new()
		post.mesh = post_mesh
		post.position = Vector3(px, 0.71, pz)
		grp.add_child(post)
		var fin := MeshInstance3D.new()
		fin.mesh = finial_mesh
		fin.position = Vector3(px, 1.58, pz)
		grp.add_child(fin)
		t_pos += 4.5

	var rope_len: float = span_max - span_min
	var rope := MeshInstance3D.new()
	var rm := CylinderMesh.new()
	rm.top_radius = 0.055
	rm.bottom_radius = 0.055
	rm.height = rope_len
	rm.radial_segments = 6
	rm.material = gold_mat
	rope.mesh = rm
	if axis == "z":
		rope.rotation.x = PI * 0.5
		rope.position = Vector3(border_pos, 1.00, (span_min + span_max) * 0.5)
	else:
		rope.rotation.z = PI * 0.5
		rope.position = Vector3((span_min + span_max) * 0.5, 1.00, border_pos)
	grp.add_child(rope)

	_env_root.add_child(grp)
	_zone_lock_nodes[zone_id] = grp


func _refresh_zone_lock_visibility() -> void:
	for zid_var: Variant in _zone_lock_nodes.keys():
		var zid: String = str(zid_var)
		var grp: Node3D = _zone_lock_nodes[zid] as Node3D
		if grp != null and is_instance_valid(grp):
			grp.visible = not unlocked_zones.has(zid)


func _create_build_grid_overlay() -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_LINES)
	var min_x: float = -17.0
	var max_x: float = 13.0
	var min_z: float = -17.0
	var max_z: float = 17.0
	var y: float = 0.035
	var x: float = min_x
	while x <= max_x + 0.01:
		st.add_vertex(Vector3(x, y, min_z))
		st.add_vertex(Vector3(x, y, max_z))
		x += 1.0
	var z: float = min_z
	while z <= max_z + 0.01:
		st.add_vertex(Vector3(min_x, y, z))
		st.add_vertex(Vector3(max_x, y, z))
		z += 1.0
	var mi := MeshInstance3D.new()
	mi.name = "BuildPlacementGrid"
	mi.mesh = st.commit()
	var gm := StandardMaterial3D.new()
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.albedo_color = Color(1.0, 0.94, 0.68, 0.34)
	mi.material_override = gm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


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
	_lotus_blooms.clear()
	_fountain_upper_water_mesh = null
	_fountain_finial = null

	fountain_root.add_child(_make_contact_shadow(3.05, 0.016))

	var lower_water_y: float = 0.725
	var upper_water_y: float = 2.13

	# Load the stylized two-tier Lotus Fountain GLB (king_fountain.glb, NOT jagged crystal shards!)
	var glb: Node3D = _instantiate_glb("fountain")
	if glb != null:
		glb.scale = Vector3.ONE
		glb.position = Vector3.ZERO
		_apply_kingdom_glb_materials(glb, "fountain")
		# Hide the clustered top gold spheres (y > 2.35) cleanly replaced by open pink/gold lotus petals
		var stack: Array[Node] = [glb]
		while not stack.is_empty():
			var cur: Node = stack.pop_back()
			if cur is MeshInstance3D:
				var mi: MeshInstance3D = cur as MeshInstance3D
				if mi.mesh != null:
					var has_gold: bool = false
					for si: int in range(mi.mesh.get_surface_count()):
						var orig_m: Material = mi.mesh.surface_get_material(si)
						if orig_m is StandardMaterial3D:
							var mname: String = (orig_m as StandardMaterial3D).resource_name.split(".")[0]
							if mname == "K_Gold":
								has_gold = true
							elif mname == "K_Water":
								mi.set_surface_override_material(si, _water_mat_fountain)
								_fountain_glb_water_surfaces.append({"mesh": mi, "surface": si})
					if has_gold:
						var mb: Dictionary = _compute_node_aabb(mi, true)
						if bool(mb["valid"]) and (mb["center"] as Vector3).y > 2.35:
							mi.visible = false
			for child: Node in cur.get_children():
				stack.append(child)
		fountain_root.add_child(glb)
	else:
		# Clean procedural two-tier Lotus Fountain fallback
		var marble_m: Material = _semantic_mats.get("K_Marble", _make_mat(Color(0.96, 0.93, 0.86), 0.42)) as Material
		var sand_m: Material = _semantic_mats.get("K_Sandstone", _make_mat(Color(0.84, 0.65, 0.39), 0.78)) as Material
		var gold_m: Material = _semantic_mats.get("K_Gold", _make_mat(Color(0.98, 0.78, 0.20), 0.26, 0.30)) as Material
		var base := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 2.52
		cm.bottom_radius = 2.75
		cm.height = 0.72
		cm.radial_segments = 8
		cm.material = sand_m
		base.mesh = cm
		base.position.y = 0.36
		fountain_root.add_child(base)
		var ped := MeshInstance3D.new()
		var pm := CylinderMesh.new()
		pm.top_radius = 0.48
		pm.bottom_radius = 0.72
		pm.height = 1.45
		pm.material = marble_m
		ped.mesh = pm
		ped.position.y = 1.15
		fountain_root.add_child(ped)
		var bowl := MeshInstance3D.new()
		var bm := CylinderMesh.new()
		bm.top_radius = 1.22
		bm.bottom_radius = 0.56
		bm.height = 0.44
		bm.material = gold_m
		bowl.mesh = bm
		bowl.position.y = 1.92
		fountain_root.add_child(bowl)

	# Lower & Upper animated turquoise water discs cleanly sitting at basin rims
	var lower_water := MeshInstance3D.new()
	var lw_mesh := CylinderMesh.new()
	lw_mesh.top_radius = 2.22
	lw_mesh.bottom_radius = 2.22
	lw_mesh.height = 0.035
	lw_mesh.radial_segments = 36
	lw_mesh.material = _water_mat_fountain
	lower_water.mesh = lw_mesh
	lower_water.position = Vector3(0.0, lower_water_y, 0.0)
	fountain_root.add_child(lower_water)
	_fountain_water_mesh = lower_water

	var upper_water := MeshInstance3D.new()
	var uw_mesh := CylinderMesh.new()
	uw_mesh.top_radius = 1.06
	uw_mesh.bottom_radius = 1.06
	uw_mesh.height = 0.035
	uw_mesh.radial_segments = 28
	uw_mesh.material = _water_mat_fountain
	upper_water.mesh = uw_mesh
	upper_water.position = Vector3(0.0, upper_water_y, 0.0)
	fountain_root.add_child(upper_water)
	_fountain_upper_water_mesh = upper_water

	# Two delicate expanding water ripple rings across the lower turquoise pool
	for r_i: int in range(2):
		var ring_mat := StandardMaterial3D.new()
		ring_mat.albedo_color = Color(0.84, 0.98, 1.0, 0.55)
		ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var ring := MeshInstance3D.new()
		ring.mesh = _make_flat_annulus_mesh(0.94, 1.00, 32, ring_mat)
		ring.position = Vector3(0.0, lower_water_y + 0.025, 0.0)
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fountain_root.add_child(ring)
		_fountain_ripples.append({
			"node": ring,
			"mat": ring_mat,
			"phase": float(r_i) * 0.5,
		})

	# Open blooming 8 coral-pink outer + 8 24K gold inner lotus petals on upper basin (exact kb_after_01_overview.png match!)
	var petal_mat: Material = _semantic_mats.get("K_LotusPink", _make_mat(Color(0.99, 0.38, 0.60), 0.36, 0.02)) as Material
	var gold_mat: Material = _semantic_mats.get("K_Gold", _make_mat(Color(0.98, 0.78, 0.20), 0.26, 0.30)) as Material

	var pink_sphere := SphereMesh.new()
	pink_sphere.radius = 0.26
	pink_sphere.height = 0.52
	pink_sphere.radial_segments = 10
	pink_sphere.rings = 6
	pink_sphere.material = petal_mat

	var gold_sphere := SphereMesh.new()
	gold_sphere.radius = 0.20
	gold_sphere.height = 0.40
	gold_sphere.radial_segments = 10
	gold_sphere.rings = 6
	gold_sphere.material = gold_mat

	for i: int in range(8):
		var a: float = (TAU / 8.0) * float(i)
		var petal := MeshInstance3D.new()
		petal.name = "LotusPetal_%d" % i
		petal.mesh = pink_sphere
		petal.scale = Vector3(0.62, 1.32, 0.30)
		petal.position = Vector3(cos(a) * 0.66, 2.30, sin(a) * 0.66)
		petal.rotation = Vector3(0.0, -a, -0.62)
		fountain_root.add_child(petal)
		_lotus_blooms.append({
			"node": petal,
			"base_y": 2.30,
			"phase": float(i) * 0.78,
		})

		var ga: float = a + 0.39
		var g_petal := MeshInstance3D.new()
		g_petal.mesh = gold_sphere
		g_petal.scale = Vector3(0.52, 1.20, 0.26)
		g_petal.position = Vector3(cos(ga) * 0.44, 2.40, sin(ga) * 0.44)
		g_petal.rotation = Vector3(0.0, -ga, -0.38)
		fountain_root.add_child(g_petal)

	# Translucent central crystal water jet column
	_fountain_jet = MeshInstance3D.new()
	var jet_mesh := CylinderMesh.new()
	jet_mesh.top_radius = 0.08
	jet_mesh.bottom_radius = 0.16
	jet_mesh.height = 1.38
	jet_mesh.radial_segments = 12
	var jet_mat: StandardMaterial3D = _make_mat(Color(0.76, 0.94, 1.0, 0.44), 0.12, 0.04, Color(0.36, 0.80, 0.96), 0.14)
	jet_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	jet_mesh.material = jet_mat
	_fountain_jet.mesh = jet_mesh
	_fountain_jet.position = Vector3(0.0, 2.90, 0.0)
	_fountain_jet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fountain_root.add_child(_fountain_jet)

	# Floating faceted cyan crystal diamond finial at apex (y = 3.74)
	var finial_mat: Material = _semantic_mats.get("K_CyanGlow", _make_mat(Color(0.28, 0.86, 0.98), 0.16, 0.10)) as Material
	_fountain_finial = MeshInstance3D.new()
	_fountain_finial.name = "FountainCrystalFinial"
	_fountain_finial.mesh = _make_octahedron_mesh(0.27, finial_mat)
	_fountain_finial.scale = Vector3(0.85, 1.48, 0.85)
	_fountain_finial.position = Vector3(0.0, 3.74, 0.0)
	fountain_root.add_child(_fountain_finial)

	# 10 subtle water-spray sparkle droplets orbiting the fountain (toggled by quality profile)
	var spark_cyan: StandardMaterial3D = _make_mat(Color(0.82, 0.98, 1.0), 0.08, 0.0, Color(0.55, 0.96, 1.0), 1.0)
	spark_cyan.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var spark_gold: StandardMaterial3D = _make_mat(Color(1.0, 0.94, 0.62), 0.08, 0.0, Color(1.0, 0.86, 0.34), 0.9)
	spark_gold.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var spark_mesh := SphereMesh.new()
	spark_mesh.radius = 0.045
	spark_mesh.height = 0.09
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
			"radius": 1.15 + float(sp_i % 3) * 0.42,
			"speed": (0.72 + float(sp_i % 4) * 0.20) * (1.0 if sp_i % 2 == 0 else -1.0),
			"height": lower_water_y + 0.35 + float(sp_i % 5) * 0.50,
			"phase": float(sp_i) * (TAU / 10.0),
		})


func _build_giza_pyramids() -> void:
	# Distant flanking golden Giza pyramids well outside straight-north overview corridor (serene sky + dunes above Palace!)
	var pyr_specs: Array = [
		{"pos": Vector3(-68.0, -0.1, -86.0), "r": 13.0, "h": 14.5},
		{"pos": Vector3(-48.0, -0.1, -104.0), "r": 10.5, "h": 11.5},
		{"pos": Vector3(50.0, -0.1, -102.0), "r": 13.0, "h": 14.0},
		{"pos": Vector3(72.0, -0.1, -82.0), "r": 10.0, "h": 11.0},
	]
	var stone_a: StandardMaterial3D = _make_mat(Color(0.76, 0.62, 0.38), 0.88)
	var stone_b: StandardMaterial3D = _make_mat(Color(0.66, 0.52, 0.30), 0.90)
	var cap_gold: Material = _semantic_mats.get("K_Gold", _make_mat(Color(0.88, 0.65, 0.14), 0.24, 0.34)) as Material

	for p_idx: int in range(pyr_specs.size()):
		var ps: Dictionary = pyr_specs[p_idx]
		var pnode := Node3D.new()
		pnode.name = "SteppedPyramid_%d" % p_idx
		pnode.position = ps["pos"] as Vector3
		pnode.rotation.y = PI * 0.25
		var r: float = float(ps["r"])
		var h: float = float(ps["h"])
		var tiers: Array = [
			{"top": r * 0.68, "bot": r, "th": h * 0.34, "y": h * 0.17, "mat": stone_a},
			{"top": r * 0.38, "bot": r * 0.67, "th": h * 0.32, "y": h * 0.49, "mat": stone_b},
			{"top": r * 0.16, "bot": r * 0.37, "th": h * 0.22, "y": h * 0.76, "mat": stone_a},
		]
		for td: Dictionary in tiers:
			var t_mi := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = float(td["top"])
			cm.bottom_radius = float(td["bot"])
			cm.height = float(td["th"])
			cm.radial_segments = 4
			cm.material = td["mat"] as Material
			t_mi.mesh = cm
			t_mi.position.y = float(td["y"])
			pnode.add_child(t_mi)
		var apex := MeshInstance3D.new()
		var am := CylinderMesh.new()
		am.top_radius = 0.04
		am.bottom_radius = r * 0.165
		am.height = h * 0.18
		am.radial_segments = 4
		am.material = cap_gold
		apex.mesh = am
		apex.position.y = h * 0.94
		pnode.add_child(apex)
		_env_root.add_child(pnode)

	# Sculpted low golden horizon dunes framing north/west/east softly below the clear sky
	var dune_mat: StandardMaterial3D = _make_mat(Color(0.75, 0.64, 0.43), 0.96)
	var dunes: Array = [
		{"pos": Vector3(-54.0, -0.45, -78.0), "scale": Vector3(26.0, 2.2, 16.0)},
		{"pos": Vector3(-20.0, -0.45, -82.0), "scale": Vector3(28.0, 1.9, 14.0)},
		{"pos": Vector3(22.0, -0.45, -80.0), "scale": Vector3(28.0, 2.1, 15.0)},
		{"pos": Vector3(58.0, -0.45, -72.0), "scale": Vector3(24.0, 2.4, 16.0)},
		{"pos": Vector3(68.0, -0.45, -24.0), "scale": Vector3(18.0, 2.2, 20.0)},
		{"pos": Vector3(66.0, -0.45, 28.0), "scale": Vector3(20.0, 2.4, 18.0)},
	]
	var dune_sphere := SphereMesh.new()
	dune_sphere.radius = 1.0
	dune_sphere.height = 2.0
	dune_sphere.radial_segments = 16
	dune_sphere.rings = 8
	dune_sphere.material = dune_mat
	for d_var: Variant in dunes:
		var dd: Dictionary = d_var
		var dm := MeshInstance3D.new()
		dm.mesh = dune_sphere
		dm.position = dd["pos"] as Vector3
		dm.scale = dd["scale"] as Vector3
		dm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_env_root.add_child(dm)


func _build_nile_and_feluccas() -> void:
	# Shimmering Nile River channel along western/eastern scenic edge
	var nile := MeshInstance3D.new()
	nile.name = "NileRiver"
	var nm := BoxMesh.new()
	nm.size = Vector3(16.0, 0.08, 170.0)
	nm.material = _water_mat_nile
	nile.mesh = nm
	nile.position = Vector3(-42.5, -0.02, -5.0)
	_env_root.add_child(nile)
	_nile_water_mesh = nile

	# Sandstone embankment quay along the Nile
	var bank_mat: Material = _semantic_mats.get("K_SandstoneDark", _make_mat(Color(0.72, 0.54, 0.30), 0.85)) as Material
	_add_curb_strip(Vector3(-33.8, 0.14, -5.0), Vector3(1.8, 0.52, 160.0), bank_mat)

	# 3 gliding white-sailed feluccas
	var wood_mat: Material = _semantic_mats.get("K_Wood", _make_mat(Color(0.55, 0.32, 0.14), 0.80)) as Material
	var trim_mat: Material = _semantic_mats.get("K_Gold", _make_mat(Color(0.98, 0.78, 0.20), 0.28, 0.32)) as Material
	var sail_mat: StandardMaterial3D = _make_mat(Color(0.99, 0.97, 0.92), 0.70)
	sail_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var boat_configs: Array = [
		{"x": -39.5, "z": -22.0, "speed": 1.9, "dir": 1.0, "phase": 0.0},
		{"x": -44.2, "z": 6.0, "speed": 1.65, "dir": -1.0, "phase": 2.1},
		{"x": -41.0, "z": 28.0, "speed": 2.1, "dir": 1.0, "phase": 4.2},
	]
	for i: int in range(boat_configs.size()):
		var cfg: Dictionary = boat_configs[i]
		var boat := Node3D.new()
		boat.name = "Felucca_%d" % i

		var hull := MeshInstance3D.new()
		var hm := BoxMesh.new()
		hm.size = Vector3(1.15, 0.44, 3.5)
		hm.material = wood_mat
		hull.mesh = hm
		hull.position.y = 0.20
		boat.add_child(hull)

		var stripe := MeshInstance3D.new()
		var stm := BoxMesh.new()
		stm.size = Vector3(1.24, 0.10, 3.56)
		stm.material = trim_mat
		stripe.mesh = stm
		stripe.position.y = 0.39
		boat.add_child(stripe)

		var mast := MeshInstance3D.new()
		var mm := CylinderMesh.new()
		mm.top_radius = 0.045
		mm.bottom_radius = 0.065
		mm.height = 3.9
		mm.material = wood_mat
		mast.mesh = mm
		mast.position = Vector3(0.0, 2.1, 0.2)
		boat.add_child(mast)

		var sail := MeshInstance3D.new()
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_normal(Vector3(1.0, 0.0, 0.0))
		st.add_vertex(Vector3(0.0, 0.72, -1.30))
		st.add_vertex(Vector3(0.0, 4.10, 0.25))
		st.add_vertex(Vector3(0.0, 0.98, 1.50))
		st.generate_normals()
		sail.mesh = st.commit()
		sail.material_override = sail_mat
		sail.rotation_degrees.y = 14.0
		boat.add_child(sail)

		var start_x: float = float(cfg["x"])
		var start_z: float = float(cfg["z"])
		var dir: float = float(cfg["dir"])
		boat.position = Vector3(start_x, 0.04, start_z)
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
	# Palm trees framing the palace lawns and oasis perimeter (exact CityAssetFactory.js coordinates!)
	var palm_positions: Array = [
		Vector3(-15.8, 0.0, -15.8),
		Vector3(-11.5, 0.0, -16.2),
		Vector3(-6.8, 0.0, -16.2),
		Vector3(6.8, 0.0, -16.2),
		Vector3(11.5, 0.0, -16.2),
		Vector3(-16.2, 0.0, -10.2),
		Vector3(-16.2, 0.0, -1.5),
		Vector3(-16.2, 0.0, 10.5),
		Vector3(-15.8, 0.0, 15.8),
		Vector3(-10.8, 0.0, 16.0),
		Vector3(-5.2, 0.0, 16.0),
		Vector3(5.2, 0.0, 16.0),
		Vector3(11.0, 0.0, 16.0),
		Vector3(15.8, 0.0, -13.5),
		Vector3(21.5, 0.0, -13.5),
		Vector3(21.8, 0.0, 6.5),
		Vector3(15.8, 0.0, 13.5),
		Vector3(-8.5, 0.0, -22.0),
		Vector3(8.5, 0.0, -22.0),
	]
	for i: int in range(palm_positions.size()):
		var p_node: Node3D = _instantiate_glb("palm_tree")
		if p_node != null:
			_apply_kingdom_glb_materials(p_node, "palm_tree")
		else:
			p_node = _make_procedural_palm()
		p_node.name = "OasisPalm_%d" % i
		p_node.position = palm_positions[i] as Vector3
		p_node.rotation.y = float(i) * 1.37
		var s: float = 0.88 + float((i * 17) % 10) * 0.032
		p_node.scale = Vector3.ONE * s
		_env_root.add_child(p_node)
		_palm_nodes.append(p_node)

	# Royal street lanterns cleanly flanking the palace approach & plaza avenues (matching kb_after_01_overview.png!)
	var lantern_positions: Array = [
		Vector3(-3.5, 0.0, -7.2),
		Vector3(3.5, 0.0, -7.2),
		Vector3(-3.5, 0.0, 7.2),
		Vector3(3.5, 0.0, 7.2),
		Vector3(-7.2, 0.0, -3.3),
		Vector3(-7.2, 0.0, 3.3),
		Vector3(7.2, 0.0, -3.3),
		Vector3(7.2, 0.0, 3.3),
	]
	for i: int in range(lantern_positions.size()):
		var l_pos: Vector3 = lantern_positions[i] as Vector3
		var holder := Node3D.new()
		holder.name = "StreetLantern_%d" % i
		holder.position = l_pos
		var l_glb: Node3D = _instantiate_glb("lantern_post")
		if l_glb != null:
			_apply_kingdom_glb_materials(l_glb, "lantern_post")
			l_glb.scale = Vector3.ONE * 0.94
			holder.add_child(l_glb)
		else:
			var pole := MeshInstance3D.new()
			var pm := CylinderMesh.new()
			pm.top_radius = 0.06
			pm.bottom_radius = 0.10
			pm.height = 3.0
			pm.material = _semantic_mats.get("K_Iron", _make_mat(Color(0.16, 0.18, 0.22), 0.45, 0.28)) as Material
			pole.mesh = pm
			pole.position.y = 1.5
			holder.add_child(pole)

		var bulb_mat := StandardMaterial3D.new()
		bulb_mat.albedo_color = Color(1.0, 0.90, 0.54)
		bulb_mat.emission_enabled = true
		bulb_mat.emission = Color(1.0, 0.78, 0.28)
		bulb_mat.emission_energy_multiplier = 0.35
		_lantern_bulbs.append(bulb_mat)

		var omni := OmniLight3D.new()
		omni.light_color = Color(1.0, 0.78, 0.40)
		omni.light_energy = 0.0
		omni.omni_range = 8.5
		omni.position = Vector3(0.0, 2.95, 0.0)
		holder.add_child(omni)
		_lantern_lights.append(omni)

		_env_root.add_child(holder)

	# Lush rounded oasis flowering shrubs framing the plaza lawn corners (exact kb_after_01_overview.png detail!)
	var shrub_positions: Array = [
		Vector3(-5.6, 0.0, -4.4),
		Vector3(5.6, 0.0, -4.4),
		Vector3(-5.6, 0.0, 4.4),
		Vector3(5.6, 0.0, 4.4),
		Vector3(-8.8, 0.0, -16.8),
		Vector3(8.8, 0.0, -16.8),
		Vector3(-14.5, 0.0, -14.0),
		Vector3(12.4, 0.0, -14.0),
		Vector3(-14.0, 0.0, 14.8),
		Vector3(12.4, 0.0, 14.5),
	]
	var bush_mat := _make_mat(Color(0.16, 0.64, 0.28), 0.70, 0.0)
	var bloom_mat: Material = _semantic_mats.get("K_LotusPink", _make_mat(Color(0.99, 0.40, 0.62), 0.36)) as Material
	var bush_mesh := SphereMesh.new()
	bush_mesh.radius = 0.64
	bush_mesh.height = 0.92
	bush_mesh.radial_segments = 12
	bush_mesh.rings = 6
	bush_mesh.material = bush_mat
	var bloom_mesh := SphereMesh.new()
	bloom_mesh.radius = 0.16
	bloom_mesh.height = 0.18
	bloom_mesh.radial_segments = 8
	bloom_mesh.rings = 4
	bloom_mesh.material = bloom_mat
	for s_i: int in range(shrub_positions.size()):
		var spos: Vector3 = shrub_positions[s_i] as Vector3
		var sc: float = 0.88 + float(s_i % 3) * 0.14
		var sh := MeshInstance3D.new()
		sh.mesh = bush_mesh
		sh.scale = Vector3(1.12 * sc, 0.78 * sc, 1.12 * sc)
		sh.position = Vector3(spos.x, 0.32 * sc, spos.z)
		_env_root.add_child(sh)
		var bl := MeshInstance3D.new()
		bl.mesh = bloom_mesh
		bl.position = Vector3(spos.x + 0.12, 0.66 * sc, spos.z + 0.10)
		_env_root.add_child(bl)


func _make_procedural_palm() -> Node3D:
	var n := Node3D.new()
	var trunk := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = 0.16
	tm.bottom_radius = 0.28
	tm.height = 4.2
	tm.material = _semantic_mats.get("K_PalmTrunk", _make_mat(Color(0.54, 0.32, 0.14), 0.88)) as Material
	trunk.mesh = tm
	trunk.position.y = 2.1
	n.add_child(trunk)
	var leaf_mat: Material = _semantic_mats.get("K_PalmLeaf", _make_mat(Color(0.16, 0.62, 0.24), 0.64)) as Material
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
		_apply_kingdom_glb_materials(glb, type_id)
		if type_id == "royal_palace":
			var door := MeshInstance3D.new()
			var dm := QuadMesh.new()
			dm.size = Vector2(1.48, 1.94)
			dm.material = _semantic_mats.get("K_PalaceDoor", null) as Material
			door.mesh = dm
			door.position = Vector3(0.0, 1.48, 1.56)
			door.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			glb.add_child(door)
		elif type_id == "nile_villa":
			var vdoor := MeshInstance3D.new()
			var vdm := QuadMesh.new()
			vdm.size = Vector2(0.84, 1.22)
			vdm.material = _semantic_mats.get("K_PalaceDoor", null) as Material
			vdoor.mesh = vdm
			vdoor.position = Vector3(0.0, 0.88, 1.15)
			vdoor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			glb.add_child(vdoor)
		return glb

	# Fallback procedural monument matching catalog footprint
	var fp: Vector2 = schema.get_footprint(type_id)
	var fallback := Node3D.new()
	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(fp.x * 0.85, 2.4, fp.y * 0.85)
	bm.material = _semantic_mats.get("K_Sandstone", _make_mat(Color(0.84, 0.65, 0.39), 0.78)) as Material
	body.mesh = bm
	body.position.y = 1.2
	fallback.add_child(body)
	return fallback


func _make_road_slab(is_royal: bool) -> Node3D:
	var n := Node3D.new()
	var base := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(2.45, 0.06, 2.45)
	if is_royal:
		var rmat := _make_mat(Color(1.0, 1.0, 1.0), 0.56, 0.04)
		rmat.albedo_texture = _runner_carpet_tex
		bm.material = rmat
	else:
		bm.material = _sandstone_road_mat if _sandstone_road_mat != null else _make_mat(Color(0.95, 0.89, 0.76), 0.74)
	base.mesh = bm
	base.position.y = 0.03
	n.add_child(base)

	var trim_mat: Material = (_semantic_mats.get("K_Gold", _make_mat(Color(0.98, 0.78, 0.20), 0.28, 0.32)) as Material) if is_royal else _make_mat(Color(0.82, 0.70, 0.48), 0.82)
	for side: float in [-1.10, 1.10]:
		var rail := MeshInstance3D.new()
		var rm := BoxMesh.new()
		rm.size = Vector3(0.14, 0.08, 2.46)
		rm.material = trim_mat
		rail.mesh = rm
		rail.position = Vector3(side, 0.04, 0.0)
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
	var lv_scale_y: float = 1.0 + float(clampi(blv - 1, 0, 4)) * 0.04
	visual.scale = Vector3(1.0, lv_scale_y, 1.0)
	holder.add_child(visual)

	var spec: Dictionary = schema.get_spec(btype)
	var fp: Vector2 = schema.get_footprint(btype)
	if not bool(spec.get("walkable", false)):
		holder.add_child(_make_contact_shadow(maxf(fp.x, fp.y) * 0.56, 0.015))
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

	# Visual level crown badge for upgraded buildings (Lv >= 2)
	if blv > 1:
		var badge := Label3D.new()
		badge.name = "LevelBadge"
		badge.text = "Lv %d" % blv
		badge.font_size = 44
		badge.modulate = Color(1.0, 0.86, 0.24)
		badge.outline_size = 8
		badge.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		badge.position = Vector3(0.0, cam_solver.estimate_building_height(btype) * lv_scale_y + 0.65, 0.0)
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
	_player_visual.add_child(_make_contact_shadow(0.68, 0.018))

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
	var is_compat: bool = _is_compat_renderer()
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
								sm.albedo_color = Color(0.08, 0.25, 0.72)
								sm.roughness = 0.58
								sm.cull_mode = BaseMaterial3D.CULL_DISABLED
							"Lion_Lapis":
								sm.albedo_color = Color(0.10, 0.34, 0.84)
								sm.metallic = 0.14
								sm.roughness = 0.30
							"Lion_Gold":
								sm.albedo_color = Color(1.0, 0.80, 0.22)
								sm.metallic = 0.30 if is_compat else 0.56
								sm.roughness = 0.24
								sm.emission_enabled = true
								sm.emission = Color(0.92, 0.64, 0.10)
								sm.emission_energy_multiplier = 0.24 if is_compat else 0.14
							"Lion_FurGold":
								sm.albedo_color = Color(0.93, 0.69, 0.28)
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
	var royal_gold: Material = _semantic_mats.get("K_Gold", _make_mat(Color(0.98, 0.80, 0.20), 0.26, 0.32)) as Material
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
	var is_compat: bool = _is_compat_renderer()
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
							sm.roughness = 0.70
						elif mname.ends_with("_Accent"):
							sm.albedo_color = accent_col
							sm.roughness = 0.42
						elif mname.ends_with("_Skin"):
							sm.albedo_color = skin_col
							sm.roughness = 0.60
						elif mname.ends_with("_Gold"):
							sm.albedo_color = Color(0.98, 0.80, 0.24)
							sm.metallic = 0.30 if is_compat else 0.60
							sm.roughness = 0.24
							sm.emission_enabled = true
							sm.emission = Color(0.86, 0.60, 0.08)
							sm.emission_energy_multiplier = 0.20 if is_compat else 0.10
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

	# Authentic sunlit Egyptian linen & jewel-accent dye combinations (matching kb_after_01_overview.png!)
	var outfit_palette: Array = [
		{"cloth": Color(0.12, 0.68, 0.74), "accent": Color(0.98, 0.80, 0.24)}, # Nile turquoise + gold (left foreground woman!)
		{"cloth": Color(0.96, 0.94, 0.88), "accent": Color(0.12, 0.42, 0.84)}, # Ivory linen + royal blue sash (NW plaza!)
		{"cloth": Color(0.95, 0.72, 0.20), "accent": Color(0.88, 0.30, 0.44)}, # Saffron tunic child (left foreground!)
		{"cloth": Color(0.90, 0.34, 0.52), "accent": Color(0.98, 0.84, 0.34)}, # Lotus rose dress woman (right plaza!)
		{"cloth": Color(0.96, 0.94, 0.88), "accent": Color(0.82, 0.20, 0.30)}, # Ivory tunic + crimson sash (right palace lantern!)
		{"cloth": Color(0.96, 0.94, 0.88), "accent": Color(0.46, 0.18, 0.58)}, # Ivory linen + royal purple sash (left palace lantern!)
		{"cloth": Color(0.16, 0.40, 0.80), "accent": Color(0.98, 0.82, 0.28)}, # Lapis blue + gold
		{"cloth": Color(0.96, 0.95, 0.90), "accent": Color(0.14, 0.66, 0.42)}, # Ivory dress + emerald belt
		{"cloth": Color(0.92, 0.52, 0.36), "accent": Color(0.16, 0.62, 0.72)}, # Terracotta + turquoise
		{"cloth": Color(0.18, 0.60, 0.38), "accent": Color(0.96, 0.78, 0.24)}, # Oasis emerald + gold
		{"cloth": Color(0.96, 0.93, 0.85), "accent": Color(0.86, 0.48, 0.16)}, # Ivory + amber
		{"cloth": Color(0.24, 0.52, 0.82), "accent": Color(0.94, 0.52, 0.62)}, # Sky lapis + coral
	]
	var skin_palette: Array = [
		Color(0.86, 0.68, 0.50),
		Color(0.78, 0.58, 0.40),
		Color(0.91, 0.75, 0.58),
	]
	# Scenic plaza patrol spots framing the circular plaza & palace approach cleanly (clear of Pharaoh Lion spawn at 0,5.5)
	var waypoints: Array[Vector2] = [
		Vector2(-3.8, 2.6),   # 0: Left foreground turquoise woman
		Vector2(-4.1, -2.0),  # 1: NW plaza ivory citizen
		Vector2(-4.8, 3.6),   # 2: Left foreground child
		Vector2(5.1, 1.8),    # 3: Right circular plaza rose woman
		Vector2(3.1, -6.5),   # 4: Right palace lantern guard/citizen
		Vector2(-3.1, -6.5),  # 5: Left palace lantern citizen
		Vector2(-5.5, 1.4),   # 6: Outer-left lapis citizen
		Vector2(5.8, -2.4),   # 7: East plaza
		Vector2(-7.8, 4.6),   # 8: West promenade
		Vector2(7.8, 4.6),    # 9: East promenade
		Vector2(-10.5, -1.5), # 10: West boulevard
		Vector2(9.6, -1.0),   # 11: East boulevard
	]

	var npc_group_scene: Node3D = _instantiate_glb_path("egy_npc_group", NPC_GROUP_GLB)
	var templates: Array[Node3D] = []
	if npc_group_scene != null:
		for child: Node in npc_group_scene.get_children():
			if child is Node3D:
				var tb: Dictionary = _compute_node_aabb(child)
				if bool(tb["valid"]):
					templates.append(child as Node3D)

	var role_order: Array[String] = ["NPC_Woman", "NPC_Man", "NPC_Child", "NPC_Woman", "NPC_Man", "NPC_Man", "NPC_Man", "NPC_Woman", "NPC_Man", "NPC_Woman", "NPC_Child", "NPC_Man"]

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
		var next_wp: Vector2 = waypoints[(i + 2) % waypoints.size()]
		_citizens.append({
			"node": cnode,
			"visual": visual_holder,
			"legs": legs,
			"arms": arms,
			"torso": torso,
			"target": next_wp,
			"waypoints": waypoints,
			"speed": 1.25 + float(i % 4) * 0.20,
			"wait": 2.0 + float(i % 4) * 0.7,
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
		_lbl_build_status.add_theme_color_override("font_color", Color(1.0, 0.99, 0.96))
	if _build_status_pill != null:
		var pill_bg: Color = Color(0.05, 0.36, 0.20, 0.92) if build_preview_valid else Color(0.52, 0.08, 0.16, 0.94)
		var pill_bd: Color = Color(0.25, 0.91, 0.49) if build_preview_valid else Color(1.0, 0.36, 0.42)
		_build_status_pill.add_theme_stylebox_override("panel", _style_panel(pill_bg, pill_bd, 34, 4, 0.36))
	if _build_status_dot != null:
		var dot_sb := StyleBoxFlat.new()
		dot_sb.bg_color = Color(0.28, 0.95, 0.52) if build_preview_valid else Color(1.0, 0.38, 0.44)
		dot_sb.set_corner_radius_all(12)
		_build_status_dot.add_theme_stylebox_override("panel", dot_sb)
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


func _style_button(btn: Button, bg: Color, border: Color, text_col: Color = Color(1.0, 0.98, 0.92), font_size: int = 24, radius: int = 22, border_w: int = 3) -> void:
	btn.add_theme_stylebox_override("normal", _style_panel(bg, border, radius, border_w, 0.32))
	btn.add_theme_stylebox_override("hover", _style_panel(bg.lightened(0.10), border.lightened(0.08), radius, border_w, 0.36))
	btn.add_theme_stylebox_override("pressed", _style_panel(bg.darkened(0.14), border, radius, border_w, 0.18))
	btn.add_theme_stylebox_override("disabled", _style_panel(Color(0.32, 0.36, 0.44, 0.72), Color(0.62, 0.66, 0.74, 0.65), radius, 2, 0.0))
	btn.add_theme_color_override("font_color", text_col)
	btn.add_theme_color_override("font_hover_color", text_col)
	btn.add_theme_color_override("font_pressed_color", text_col)
	btn.add_theme_color_override("font_outline_color", Color(0.03, 0.10, 0.28, 0.80))
	btn.add_theme_constant_override("outline_size", 3)
	btn.add_theme_color_override("font_disabled_color", Color(0.80, 0.83, 0.88, 0.85))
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


func _make_hud_label(font_size: int, color: Color, is_numeric: bool = false, outline_sz: int = 3) -> Label:
	var lbl := Label.new()
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", Color(0.03, 0.10, 0.28, 0.80))
	lbl.add_theme_constant_override("outline_size", outline_sz)
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var hud_font: Font = _get_hud_font(700, is_numeric)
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


func _make_top_circle_button(tex: Texture2D, icon_px: int = 52) -> Button:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(92, 92)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.icon = tex
	btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	btn.expand_icon = true
	btn.add_theme_constant_override("icon_max_width", icon_px)
	var bg := Color(0.09, 0.24, 0.58, 0.90)
	var rim := Color(1.0, 0.85, 0.32, 0.95)
	var sb_n := _style_panel(bg, rim, 46, 4, 0.34)
	sb_n.content_margin_left = 10
	sb_n.content_margin_right = 10
	sb_n.content_margin_top = 10
	sb_n.content_margin_bottom = 10
	var sb_h := _style_panel(bg.lightened(0.12), rim, 46, 4, 0.38)
	sb_h.content_margin_left = 10
	sb_h.content_margin_right = 10
	sb_h.content_margin_top = 10
	sb_h.content_margin_bottom = 10
	var sb_p := _style_panel(bg.darkened(0.14), rim, 46, 4, 0.20)
	sb_p.content_margin_left = 10
	sb_p.content_margin_right = 10
	sb_p.content_margin_top = 10
	sb_p.content_margin_bottom = 10
	btn.add_theme_stylebox_override("normal", sb_n)
	btn.add_theme_stylebox_override("hover", sb_h)
	btn.add_theme_stylebox_override("pressed", sb_p)
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	return btn


func _make_resource_pill(border_col: Color, icon_path: String, min_w: float) -> Dictionary:
	var pill := PanelContainer.new()
	pill.custom_minimum_size = Vector2(min_w, 72)
	pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var sb := _style_panel(Color(0.07, 0.17, 0.42, 0.86), border_col, 36, 3, 0.30)
	sb.content_margin_left = 18
	sb.content_margin_right = 14
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	pill.add_theme_stylebox_override("panel", sb)
	var hb := HBoxContainer.new()
	hb.layout_direction = Control.LAYOUT_DIRECTION_LTR
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 10)
	var lbl: Label = _make_hud_label(28, Color(1.0, 0.99, 0.96), true, 3)
	hb.add_child(lbl)
	hb.add_child(_make_hud_icon(icon_path, 42))
	pill.add_child(hb)
	return {"pill": pill, "label": lbl}


func _build_hud() -> void:
	_tex_sun_icon = _make_sun_icon_texture()
	_tex_sunset_icon = _make_sunset_icon_texture()
	_tex_moon_icon = _make_moon_icon_texture()
	_tex_camera_icon = _make_camera_icon_texture()
	_tex_orbit_arrow = _make_orbit_arrow_texture()
	_tex_avatar_circle = _make_circular_avatar_texture()

	_hud_layer = CanvasLayer.new()
	_hud_layer.name = "KingdomHUD"
	add_child(_hud_layer)

	_root_ctl = Control.new()
	_root_ctl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root_ctl.layout_direction = Control.LAYOUT_DIRECTION_LTR
	_root_ctl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(_root_ctl)

	const GOLD_RIM := Color(1.0, 0.84, 0.28)
	const HEART_RIM := Color(1.0, 0.52, 0.64, 0.92)
	const GEM_RIM := Color(0.45, 0.91, 1.0, 0.92)

	# --- 1. TOP HUD BAR (3 circular icon buttons | Hearts, Gems, Gold capsules | Circular Pharaoh Lion Avatar + Level Badge) ---
	var top_bar := HBoxContainer.new()
	top_bar.name = "KingdomTopBar"
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.layout_direction = Control.LAYOUT_DIRECTION_LTR
	top_bar.offset_left = 22
	top_bar.offset_right = -22
	top_bar.offset_top = 22
	top_bar.offset_bottom = 132
	top_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	top_bar.add_theme_constant_override("separation", 12)
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root_ctl.add_child(top_bar)

	# Left 3 circular royal-blue gold-rimmed icon buttons: Gear (Settings), Sun/Moon (Time), Camera Mode
	_btn_settings = _make_top_circle_button(_resolve_icon_tex("res://assets/icons/ico_gear.png"), 54)
	_btn_settings.name = "BtnKingdomSettings"
	_btn_settings.pressed.connect(_toggle_settings_popup)
	top_bar.add_child(_btn_settings)

	_btn_time = _make_top_circle_button(_tex_sun_icon, 56)
	_btn_time.name = "BtnKingdomTime"
	_btn_time.pressed.connect(_cycle_time_of_day)
	top_bar.add_child(_btn_time)

	_btn_cam_mode = _make_top_circle_button(_tex_camera_icon, 52)
	_btn_cam_mode.name = "BtnKingdomCamera"
	_btn_cam_mode.pressed.connect(func() -> void: cycle_camera_mode())
	top_bar.add_child(_btn_cam_mode)

	var left_sp := Control.new()
	left_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(left_sp)

	# Center-right glossy dark-navy resource capsules (Fredoka numerals on left, icon on right)
	var h_res: Dictionary = _make_resource_pill(HEART_RIM, "res://assets/icons/ico_heart.png", 148)
	_lbl_hearts = h_res["label"] as Label
	top_bar.add_child(h_res["pill"] as Control)

	var d_res: Dictionary = _make_resource_pill(GEM_RIM, "res://assets/icons/icon_diamond.png", 126)
	_lbl_gems = d_res["label"] as Label
	top_bar.add_child(d_res["pill"] as Control)

	var g_res: Dictionary = _make_resource_pill(GOLD_RIM, "res://assets/icons/ico_coin.png", 184)
	_lbl_gold = g_res["label"] as Label
	top_bar.add_child(g_res["pill"] as Control)

	var right_sp := Control.new()
	right_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(right_sp)

	# Far-right circular Pharaoh Lion avatar (egy_avatar.jpg) with gold rim & small level badge
	var avatar_holder := Control.new()
	avatar_holder.name = "KingdomAvatarHolder"
	avatar_holder.custom_minimum_size = Vector2(106, 106)
	avatar_holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	avatar_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE

	_avatar_btn = Button.new()
	_avatar_btn.name = "BtnKingdomAvatar"
	_avatar_btn.set_anchors_preset(Control.PRESET_FULL_RECT)
	_avatar_btn.icon = _tex_avatar_circle
	_avatar_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_avatar_btn.expand_icon = true
	_avatar_btn.add_theme_constant_override("icon_max_width", 104)
	_avatar_btn.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	_avatar_btn.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
	_avatar_btn.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
	_avatar_btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_avatar_btn.pressed.connect(_toggle_settings_popup)
	avatar_holder.add_child(_avatar_btn)

	var lv_badge := PanelContainer.new()
	lv_badge.name = "AvatarLevelBadge"
	lv_badge.position = Vector2(-6, 62)
	lv_badge.custom_minimum_size = Vector2(44, 44)
	lv_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lv_sb := _style_panel(Color(0.98, 0.78, 0.16, 1.0), Color(1.0, 0.97, 0.84, 1.0), 22, 3, 0.25)
	lv_sb.content_margin_left = 4
	lv_sb.content_margin_right = 4
	lv_sb.content_margin_top = 0
	lv_sb.content_margin_bottom = 0
	lv_badge.add_theme_stylebox_override("panel", lv_sb)
	_lbl_player_level = _make_hud_label(22, Color(0.24, 0.11, 0.02), true, 0)
	_lbl_player_level.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_player_level.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lv_badge.add_child(_lbl_player_level)
	avatar_holder.add_child(lv_badge)
	top_bar.add_child(avatar_holder)

	# --- 2. ORBIT HINT PILL BELOW TOP-RIGHT (Explore Mode only) ---
	var hint_row := HBoxContainer.new()
	hint_row.set_anchors_preset(Control.PRESET_TOP_WIDE)
	hint_row.layout_direction = Control.LAYOUT_DIRECTION_LTR
	hint_row.offset_left = 24
	hint_row.offset_right = -24
	hint_row.offset_top = 144
	hint_row.offset_bottom = 202
	hint_row.alignment = BoxContainer.ALIGNMENT_END
	hint_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root_ctl.add_child(hint_row)

	_orbit_hint_pill = PanelContainer.new()
	_orbit_hint_pill.name = "OrbitHintPill"
	_orbit_hint_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hint_sb := _style_panel(Color(0.08, 0.18, 0.40, 0.64), Color(1.0, 0.92, 0.66, 0.46), 28, 2, 0.18)
	hint_sb.content_margin_left = 20
	hint_sb.content_margin_right = 18
	hint_sb.content_margin_top = 6
	hint_sb.content_margin_bottom = 6
	_orbit_hint_pill.add_theme_stylebox_override("panel", hint_sb)
	var hint_hb := HBoxContainer.new()
	hint_hb.layout_direction = Control.LAYOUT_DIRECTION_LTR
	hint_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hint_hb.add_theme_constant_override("separation", 10)
	hint_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lbl_orbit_hint = _make_hud_label(24, Color(1.0, 0.98, 0.92), false, 2)
	_lbl_orbit_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_hb.add_child(_lbl_orbit_hint)
	var hint_ico := TextureRect.new()
	hint_ico.texture = _tex_orbit_arrow
	hint_ico.custom_minimum_size = Vector2(26, 26)
	hint_ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hint_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hint_ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_hb.add_child(hint_ico)
	_orbit_hint_pill.add_child(hint_hb)
	hint_row.add_child(_orbit_hint_pill)

	# --- 3. TOP BUILD STATUS PILL (Build Mode only, matching kb_after_06_build_mode.png) ---
	var status_center := CenterContainer.new()
	status_center.set_anchors_preset(Control.PRESET_TOP_WIDE)
	status_center.offset_top = 134
	status_center.offset_bottom = 204
	status_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root_ctl.add_child(status_center)

	_build_status_pill = PanelContainer.new()
	_build_status_pill.name = "BuildStatusPill"
	_build_status_pill.visible = false
	_build_status_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var status_hb := HBoxContainer.new()
	status_hb.layout_direction = Control.LAYOUT_DIRECTION_LTR
	status_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	status_hb.add_theme_constant_override("separation", 14)
	status_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lbl_build_status = _make_hud_label(28, Color.WHITE, false, 3)
	_lbl_build_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_hb.add_child(_lbl_build_status)
	_build_status_dot = Panel.new()
	_build_status_dot.custom_minimum_size = Vector2(22, 22)
	_build_status_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_build_status_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_hb.add_child(_build_status_dot)
	_build_status_pill.add_child(status_hb)
	status_center.add_child(_build_status_pill)

	# --- 4. FROSTED-GLASS GOLDEN-KNOB VIRTUAL JOYSTICK (Explore Mode only, bottom-left) ---
	_joystick_root = Control.new()
	_joystick_root.name = "VirtualJoystick"
	_joystick_root.layout_direction = Control.LAYOUT_DIRECTION_LTR
	_joystick_root.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_joystick_root.offset_left = 44
	_joystick_root.offset_top = -436
	_joystick_root.offset_right = 268
	_joystick_root.offset_bottom = -212
	_joystick_root.size = Vector2(224, 224)
	_joystick_root.mouse_filter = Control.MOUSE_FILTER_STOP

	var pad_rect := TextureRect.new()
	pad_rect.texture = _make_joy_pad_texture()
	pad_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	pad_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pad_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pad_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_joystick_root.add_child(pad_rect)

	_joy_knob = Panel.new()
	_joy_knob.size = Vector2(96, 96)
	_joy_knob.position = Vector2(64, 64)
	_joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_joy_knob.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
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

	# --- 5. BUILD MODE CONTROLS & CATALOG TRAY (above 5-tab bar, matching kb_after_06_build_mode.png) ---
	_build_bar = VBoxContainer.new()
	_build_bar.name = "BuildModeBar"
	_build_bar.layout_direction = Control.LAYOUT_DIRECTION_LTR
	_build_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_build_bar.offset_left = 20
	_build_bar.offset_right = -20
	_build_bar.offset_top = -640
	_build_bar.offset_bottom = -196
	_build_bar.alignment = BoxContainer.ALIGNMENT_END
	_build_bar.add_theme_constant_override("separation", 12)
	_build_bar.visible = false
	_build_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root_ctl.add_child(_build_bar)

	# Row 1: Action buttons (Red Cancel | Green Confirm | Blue Rotate 45°)
	var bb_btns := HBoxContainer.new()
	bb_btns.layout_direction = Control.LAYOUT_DIRECTION_LTR
	bb_btns.alignment = BoxContainer.ALIGNMENT_CENTER
	bb_btns.add_theme_constant_override("separation", 16)

	_btn_build_cancel = Button.new()
	_btn_build_cancel.custom_minimum_size = Vector2(210, 84)
	_style_button(_btn_build_cancel, Color(0.86, 0.16, 0.28), Color(1.0, 0.97, 0.86), Color.WHITE, 26, 42, 4)
	_btn_build_cancel.pressed.connect(cancel_build_mode)
	bb_btns.add_child(_btn_build_cancel)

	_btn_build_confirm = Button.new()
	_btn_build_confirm.custom_minimum_size = Vector2(236, 84)
	_style_button(_btn_build_confirm, Color(0.14, 0.76, 0.26), Color(1.0, 0.97, 0.86), Color.WHITE, 27, 42, 4)
	_btn_build_confirm.pressed.connect(func() -> void: confirm_build_preview())
	bb_btns.add_child(_btn_build_confirm)

	_btn_build_rotate = Button.new()
	_btn_build_rotate.custom_minimum_size = Vector2(276, 84)
	_style_button(_btn_build_rotate, Color(0.12, 0.44, 0.92), Color(1.0, 0.97, 0.86), Color.WHITE, 26, 42, 4)
	_btn_build_rotate.pressed.connect(func() -> void: rotate_build_preview(PI / 4.0))
	bb_btns.add_child(_btn_build_rotate)
	_build_bar.add_child(bb_btns)

	# Row 2: Category filter chips
	var cat_row := HBoxContainer.new()
	cat_row.layout_direction = Control.LAYOUT_DIRECTION_LTR
	cat_row.alignment = BoxContainer.ALIGNMENT_END
	cat_row.add_theme_constant_override("separation", 10)
	_build_cat_buttons.clear()
	var cat_defs: Array = [
		{"id": "premium", "ar": "ملكي", "en": "Royal"},
		{"id": "decor", "ar": "حدائق", "en": "Gardens"},
		{"id": "buildings", "ar": "مباني", "en": "Buildings"},
		{"id": "roads", "ar": "طرق", "en": "Roads"},
		{"id": "all", "ar": "الكل", "en": "All"},
	]
	for cd: Dictionary in cat_defs:
		var cid: String = str(cd["id"])
		var cbtn := Button.new()
		cbtn.custom_minimum_size = Vector2(118, 56)
		cbtn.set_meta("cat_ar", str(cd["ar"]))
		cbtn.set_meta("cat_en", str(cd["en"]))
		var cap_cid: String = cid
		cbtn.pressed.connect(func() -> void: set_build_category(cap_cid))
		cat_row.add_child(cbtn)
		_build_cat_buttons[cid] = cbtn
	_build_bar.add_child(cat_row)

	# Row 3: Dark-navy gold-rimmed catalog tray with cream cards
	var tray_panel := PanelContainer.new()
	var tray_sb := _style_panel(Color(0.07, 0.18, 0.42, 0.92), GOLD_RIM, 32, 4, 0.40)
	tray_sb.content_margin_left = 14
	tray_sb.content_margin_right = 14
	tray_sb.content_margin_top = 14
	tray_sb.content_margin_bottom = 14
	tray_panel.add_theme_stylebox_override("panel", tray_sb)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 232)
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_build_cards_box = HBoxContainer.new()
	_build_cards_box.layout_direction = Control.LAYOUT_DIRECTION_LTR
	_build_cards_box.add_theme_constant_override("separation", 12)
	scroll.add_child(_build_cards_box)
	tray_panel.add_child(scroll)
	_build_bar.add_child(tray_panel)

	_populate_build_cards()

	# --- 6. INSPECT CARD (Inspect Mode only, floats cleanly above bottom 5-tab bar) ---
	_inspect_card = PanelContainer.new()
	_inspect_card.name = "InspectCard"
	_inspect_card.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_inspect_card.offset_left = 24
	_inspect_card.offset_right = -24
	_inspect_card.offset_top = -430
	_inspect_card.offset_bottom = -196
	_inspect_card.visible = false
	_inspect_card.add_theme_stylebox_override("panel", _style_panel(Color(0.07, 0.20, 0.52, 0.95), GOLD_RIM, 30, 4, 0.46))
	var ic_vb := VBoxContainer.new()
	ic_vb.add_theme_constant_override("separation", 14)
	ic_vb.alignment = BoxContainer.ALIGNMENT_CENTER

	var ic_head := HBoxContainer.new()
	ic_head.alignment = BoxContainer.ALIGNMENT_CENTER
	ic_head.add_theme_constant_override("separation", 16)
	var ico_wrap := PanelContainer.new()
	ico_wrap.custom_minimum_size = Vector2(76, 76)
	ico_wrap.add_theme_stylebox_override("panel", _style_panel(Color(0.98, 0.85, 0.44), Color(1.0, 0.97, 0.86), 20, 3, 0.22))
	_inspect_icon_rect = _make_hud_icon("res://assets/icons/ico_pyramid.png", 54)
	ico_wrap.add_child(_inspect_icon_rect)
	ic_head.add_child(ico_wrap)

	var ic_titles := VBoxContainer.new()
	ic_titles.add_theme_constant_override("separation", 2)
	_lbl_inspect_name = _make_hud_label(32, Color(1.0, 0.94, 0.56), false, 3)
	ic_titles.add_child(_lbl_inspect_name)
	_lbl_inspect_level = _make_hud_label(24, Color(0.86, 0.95, 1.0), true, 2)
	ic_titles.add_child(_lbl_inspect_level)
	ic_head.add_child(ic_titles)
	ic_vb.add_child(ic_head)

	var ic_btns := HBoxContainer.new()
	ic_btns.alignment = BoxContainer.ALIGNMENT_CENTER
	ic_btns.add_theme_constant_override("separation", 12)

	_btn_inspect_upgrade = Button.new()
	_btn_inspect_upgrade.custom_minimum_size = Vector2(230, 74)
	_style_button(_btn_inspect_upgrade, Color(0.10, 0.62, 0.30), Color(0.62, 0.98, 0.74), Color.WHITE, 23, 22, 3)
	_btn_inspect_upgrade.pressed.connect(func() -> void: upgrade_inspected_building())
	ic_btns.add_child(_btn_inspect_upgrade)

	_btn_inspect_move = Button.new()
	_btn_inspect_move.custom_minimum_size = Vector2(154, 74)
	_style_button(_btn_inspect_move, Color(0.12, 0.42, 0.88), Color(0.66, 0.88, 1.0), Color.WHITE, 23, 22, 3)
	_btn_inspect_move.pressed.connect(_start_moving_inspected)
	ic_btns.add_child(_btn_inspect_move)

	_btn_inspect_demolish = Button.new()
	_btn_inspect_demolish.custom_minimum_size = Vector2(146, 74)
	_style_button(_btn_inspect_demolish, Color(0.80, 0.16, 0.24), Color(1.0, 0.66, 0.70), Color.WHITE, 22, 22, 3)
	_btn_inspect_demolish.pressed.connect(func() -> void: demolish_inspected_building())
	ic_btns.add_child(_btn_inspect_demolish)

	_btn_inspect_back = Button.new()
	_btn_inspect_back.custom_minimum_size = Vector2(196, 74)
	_style_button(_btn_inspect_back, Color(0.86, 0.50, 0.08), Color(1.0, 0.90, 0.52), Color.WHITE, 23, 22, 3)
	_btn_inspect_back.pressed.connect(exit_inspect)
	ic_btns.add_child(_btn_inspect_back)

	ic_vb.add_child(ic_btns)
	_inspect_card.add_child(ic_vb)
	_root_ctl.add_child(_inspect_card)

	# --- 7. BRIGHT SKY-BLUE 5-TAB BOTTOM BAR WITH RAISED ARCH DOME (Exact kb_after_01_overview.png parity!) ---
	_build_bottom_5tab_bar()

	# --- 8. COMPACT IN-WORLD SETTINGS POPUP (Toggled by top-left Gear button) ---
	_build_settings_popup()


func _build_bottom_5tab_bar() -> void:
	_bottom_nav_root = Control.new()
	_bottom_nav_root.name = "KingdomBottomNav5"
	_bottom_nav_root.layout_direction = Control.LAYOUT_DIRECTION_LTR
	_bottom_nav_root.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_bottom_nav_root.offset_left = 0
	_bottom_nav_root.offset_right = 0
	_bottom_nav_root.offset_top = -204
	_bottom_nav_root.offset_bottom = 0
	_bottom_nav_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root_ctl.add_child(_bottom_nav_root)

	# Bright sky/royal blue bar with crisp thin gold top border
	var bar_bg := Panel.new()
	bar_bg.name = "BottomNavBg"
	bar_bg.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bar_bg.offset_left = 0
	bar_bg.offset_right = 0
	bar_bg.offset_top = -164
	bar_bg.offset_bottom = 0
	var bar_sb := StyleBoxFlat.new()
	bar_sb.bg_color = Color(0.11, 0.36, 0.84, 0.98)
	bar_sb.border_color = Color(1.0, 0.85, 0.30, 1.0)
	bar_sb.border_width_top = 5
	bar_sb.corner_radius_top_left = 44
	bar_sb.corner_radius_top_right = 44
	bar_sb.shadow_color = Color(0.02, 0.08, 0.28, 0.45)
	bar_sb.shadow_size = 14
	bar_sb.shadow_offset = Vector2(0, -4)
	bar_bg.add_theme_stylebox_override("panel", bar_sb)
	_bottom_nav_root.add_child(bar_bg)

	var nav_hb := HBoxContainer.new()
	nav_hb.name = "BottomNavTabs"
	nav_hb.layout_direction = Control.LAYOUT_DIRECTION_LTR
	nav_hb.set_anchors_preset(Control.PRESET_FULL_RECT)
	nav_hb.offset_left = 8
	nav_hb.offset_right = -8
	nav_hb.offset_top = 0
	nav_hb.offset_bottom = 0
	nav_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	nav_hb.add_theme_constant_override("separation", 4)
	nav_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bottom_nav_root.add_child(nav_hb)

	_nav_tab_buttons.clear()
	_nav_tab_icons.clear()
	_nav_tab_labels.clear()
	_nav_tab_boxes.clear()

	# Exact 5 tabs left-to-right on screen matching kb_after_01_overview.png:
	# [الردهة (home)] | [الورشة (collection)] | [العب الدور (arena)] | [البناء (build)] | [المدينة (explore)]
	var tab_defs: Array = [
		{"id": "home", "icon": "res://assets/icons/nav_home.png", "is_arena": false},
		{"id": "collection", "icon": "res://assets/icons/hero_young_pharaoh.png", "is_arena": false},
		{"id": "arena", "icon": "res://assets/icons/cannon_royal_gold.png", "is_arena": true},
		{"id": "build", "icon": "res://assets/icons/ico_hammer.png", "is_arena": false},
		{"id": "explore", "icon": "res://assets/icons/nav_kingdom.png", "is_arena": false},
	]

	for td: Dictionary in tab_defs:
		var tid: String = str(td["id"])
		var is_arena: bool = bool(td["is_arena"])

		var btn := Button.new()
		btn.name = "NavTab_%s" % tid
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.size_flags_vertical = Control.SIZE_SHRINK_END
		btn.custom_minimum_size = Vector2(0, 158)
		btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())

		var vb := VBoxContainer.new()
		vb.set_anchors_preset(Control.PRESET_FULL_RECT)
		vb.alignment = BoxContainer.ALIGNMENT_CENTER
		vb.add_theme_constant_override("separation", 4)
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE

		var ico_tr: TextureRect = _make_hud_icon(str(td["icon"]), 72 if is_arena else 64)
		if is_arena:
			# Raised circular golden-rimmed play emblem in center tab
			var ring_wrap := CenterContainer.new()
			ring_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var emblem := PanelContainer.new()
			emblem.custom_minimum_size = Vector2(86, 86)
			emblem.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var emb_sb := _style_panel(Color(0.96, 0.70, 0.12, 1.0), Color(1.0, 0.97, 0.84, 1.0), 43, 4, 0.34)
			emb_sb.content_margin_left = 4
			emb_sb.content_margin_right = 4
			emb_sb.content_margin_top = 4
			emb_sb.content_margin_bottom = 4
			emblem.add_theme_stylebox_override("panel", emb_sb)
			emblem.add_child(ico_tr)
			ring_wrap.add_child(emblem)
			vb.add_child(ring_wrap)
		else:
			var ico_center := CenterContainer.new()
			ico_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
			ico_center.add_child(ico_tr)
			vb.add_child(ico_center)

		var lbl: Label = _make_hud_label(25, Color(0.92, 0.96, 1.0), false, 3)
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(lbl)

		btn.add_child(vb)
		var cap_tid: String = tid
		btn.pressed.connect(func() -> void: _on_bottom_nav_pressed(cap_tid))
		nav_hb.add_child(btn)

		_nav_tab_buttons[tid] = btn
		_nav_tab_icons[tid] = ico_tr
		_nav_tab_labels[tid] = lbl
		_nav_tab_boxes[tid] = vb


func _on_bottom_nav_pressed(tab_id: String) -> void:
	match tab_id:
		"home":
			request_navigate.emit("home")
		"collection":
			request_navigate.emit("collection")
		"arena":
			request_navigate.emit("arena")
		"build":
			if active_mode == "build":
				cancel_build_mode()
			else:
				enter_build_mode(build_type_id)
		"explore":
			if active_mode == "build":
				cancel_build_mode()
			elif active_mode == "inspect":
				exit_inspect()


func _refresh_bottom_5tab_styles() -> void:
	var active_tab: String = "build" if active_mode == "build" else "explore"
	var is_ar: bool = _is_ar()
	var labels_ar := {
		"home": "الردهة",
		"collection": "الورشة",
		"arena": "العب الدور",
		"build": "البناء",
		"explore": "المدينة",
	}
	var labels_en := {
		"home": "Lobby",
		"collection": "Workshop",
		"arena": "Play",
		"build": "Build",
		"explore": "City",
	}
	var hud_font: Font = _get_hud_font(700)

	for tid_var: Variant in _nav_tab_buttons.keys():
		var tid: String = str(tid_var)
		var btn: Button = _nav_tab_buttons[tid] as Button
		var lbl: Label = _nav_tab_labels[tid] as Label
		var ico: TextureRect = _nav_tab_icons[tid] as TextureRect
		var is_act: bool = (tid == active_tab)
		var is_arena: bool = (tid == "arena")

		lbl.text = str(labels_ar[tid]) if is_ar else str(labels_en[tid])
		if hud_font != null:
			lbl.add_theme_font_override("font", hud_font)
		lbl.add_theme_font_size_override("font_size", 27 if is_act else 24)
		lbl.add_theme_color_override("font_color", Color(1.0, 0.94, 0.56) if is_act else Color(0.92, 0.96, 1.0))

		if is_act:
			# Raised bright sky-blue sculpted dome arch with gold rim (matching kb_after_01_overview.png!)
			btn.custom_minimum_size = Vector2(0, 198)
			var arch_sb := StyleBoxFlat.new()
			arch_sb.bg_color = Color(0.18, 0.54, 0.98, 1.0)
			arch_sb.border_color = Color(1.0, 0.89, 0.42, 1.0)
			arch_sb.border_width_top = 5
			arch_sb.border_width_left = 3
			arch_sb.border_width_right = 3
			arch_sb.corner_radius_top_left = 96
			arch_sb.corner_radius_top_right = 96
			arch_sb.shadow_color = Color(0.04, 0.14, 0.44, 0.42)
			arch_sb.shadow_size = 10
			arch_sb.shadow_offset = Vector2(0, -4)
			btn.add_theme_stylebox_override("normal", arch_sb)
			var arch_h: StyleBoxFlat = arch_sb.duplicate() as StyleBoxFlat
			arch_h.bg_color = arch_sb.bg_color.lightened(0.08)
			btn.add_theme_stylebox_override("hover", arch_h)
			btn.add_theme_stylebox_override("pressed", arch_sb)
			if ico != null:
				ico.custom_minimum_size = Vector2(82, 82)
		else:
			btn.custom_minimum_size = Vector2(0, 158)
			var empty := StyleBoxEmpty.new()
			var hover_sb := StyleBoxFlat.new()
			hover_sb.bg_color = Color(1.0, 1.0, 1.0, 0.10)
			hover_sb.corner_radius_top_left = 24
			hover_sb.corner_radius_top_right = 24
			btn.add_theme_stylebox_override("normal", empty)
			btn.add_theme_stylebox_override("hover", hover_sb)
			btn.add_theme_stylebox_override("pressed", hover_sb)
			if ico != null and not is_arena:
				ico.custom_minimum_size = Vector2(66, 66)


func _build_settings_popup() -> void:
	_settings_popup = PanelContainer.new()
	_settings_popup.name = "KingdomSettingsPopup"
	_settings_popup.set_anchors_preset(Control.PRESET_CENTER)
	_settings_popup.offset_left = -300
	_settings_popup.offset_right = 300
	_settings_popup.offset_top = -280
	_settings_popup.offset_bottom = 280
	_settings_popup.visible = false
	_settings_popup.add_theme_stylebox_override("panel", _style_panel(Color(0.07, 0.22, 0.56, 0.97), Color(1.0, 0.84, 0.28), 32, 4, 0.52))

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 16)

	_lbl_settings_title = _make_hud_label(34, Color(1.0, 0.92, 0.48), false, 3)
	_lbl_settings_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_lbl_settings_title)

	_btn_set_sound = Button.new()
	_btn_set_sound.custom_minimum_size = Vector2(460, 74)
	_style_button(_btn_set_sound, Color(0.12, 0.42, 0.88), Color(0.66, 0.88, 1.0), Color.WHITE, 25, 24, 3)
	_btn_set_sound.pressed.connect(func() -> void:
		var gs: Node = _gs()
		if gs != null and gs.has_method("toggle_muted"):
			gs.call("toggle_muted")
		_refresh_settings_popup()
	)
	vb.add_child(_btn_set_sound)

	_btn_set_lang = Button.new()
	_btn_set_lang.custom_minimum_size = Vector2(460, 74)
	_style_button(_btn_set_lang, Color(0.12, 0.42, 0.88), Color(0.66, 0.88, 1.0), Color.WHITE, 25, 24, 3)
	_btn_set_lang.pressed.connect(func() -> void:
		var loc: Node = _loc()
		var next_lang: String = "en" if _is_ar() else "ar"
		if loc != null and loc.has_method("apply_language"):
			loc.call("apply_language", next_lang)
		_refresh_settings_popup()
	)
	vb.add_child(_btn_set_lang)

	_btn_set_quality = Button.new()
	_btn_set_quality.custom_minimum_size = Vector2(460, 74)
	_style_button(_btn_set_quality, Color(0.12, 0.42, 0.88), Color(0.66, 0.88, 1.0), Color.WHITE, 25, 24, 3)
	_btn_set_quality.pressed.connect(func() -> void:
		var gs: Node = _gs()
		var order: Array[String] = ["performance", "balanced", "quality"]
		var cur_p: String = _get_quality_profile()
		var next_p: String = order[(order.find(cur_p) + 1) % order.size()]
		if gs != null and gs.has_method("set_quality_profile"):
			gs.call("set_quality_profile", next_p)
		_apply_quality_profile()
		_refresh_settings_popup()
	)
	vb.add_child(_btn_set_quality)

	_btn_set_motion = Button.new()
	_btn_set_motion.custom_minimum_size = Vector2(460, 74)
	_style_button(_btn_set_motion, Color(0.12, 0.42, 0.88), Color(0.66, 0.88, 1.0), Color.WHITE, 25, 24, 3)
	_btn_set_motion.pressed.connect(func() -> void:
		var gs: Node = _gs()
		if gs != null and gs.has_method("set_reduce_motion"):
			gs.call("set_reduce_motion", not _reduce_motion())
		_refresh_settings_popup()
	)
	vb.add_child(_btn_set_motion)

	_btn_set_close = Button.new()
	_btn_set_close.custom_minimum_size = Vector2(300, 72)
	_style_button(_btn_set_close, Color(0.86, 0.50, 0.08), Color(1.0, 0.90, 0.52), Color.WHITE, 26, 24, 3)
	_btn_set_close.pressed.connect(func() -> void: _settings_popup.visible = false)
	vb.add_child(_btn_set_close)

	_settings_popup.add_child(vb)
	_root_ctl.add_child(_settings_popup)


func _toggle_settings_popup() -> void:
	if _settings_popup == null:
		return
	_settings_popup.visible = not _settings_popup.visible
	if _settings_popup.visible:
		_refresh_settings_popup()


func _refresh_settings_popup() -> void:
	if _settings_popup == null:
		return
	var gs: Node = _gs()
	var is_muted: bool = bool(gs.get("muted")) if gs != null else false
	var prof: String = _get_quality_profile()
	var is_ar: bool = _is_ar()
	var hud_font: Font = _get_hud_font(700)
	_lbl_settings_title.text = _tr_text("settings")
	_btn_set_sound.text = _tr_text("sound_off" if is_muted else "sound_on")
	_btn_set_lang.text = ("اللغة: العربية" if is_ar else "Language: English")
	_btn_set_quality.text = "%s: %s" % [_tr_text("quality_label"), _tr_text("quality_%s" % prof)]
	_btn_set_motion.text = _tr_text("reduce_motion_on" if _reduce_motion() else "reduce_motion_off")
	_btn_set_close.text = _tr_text("close")
	if hud_font != null:
		for ctl: Control in [_lbl_settings_title, _btn_set_sound, _btn_set_lang, _btn_set_quality, _btn_set_motion, _btn_set_close]:
			ctl.add_theme_font_override("font", hud_font)


func set_build_category(cat_id: String) -> void:
	build_category = cat_id if cat_id in ["all", "roads", "buildings", "decor", "premium"] else "all"
	var filtered: Array[String] = schema.get_buildable_types_by_category(build_category)
	if not filtered.is_empty() and not filtered.has(build_type_id):
		moving_building_id = ""
		build_type_id = filtered[0]
		if active_mode == "build":
			_rebuild_ghost_mesh()
	_populate_build_cards()
	_refresh_build_category_chips()


func _refresh_build_category_chips() -> void:
	var is_ar: bool = _is_ar()
	var hud_font: Font = _get_hud_font(700)
	for cid_var: Variant in _build_cat_buttons.keys():
		var cid: String = str(cid_var)
		var btn: Button = _build_cat_buttons[cid] as Button
		var is_sel: bool = (cid == build_category)
		btn.text = str(btn.get_meta("cat_ar" if is_ar else "cat_en"))
		var bg: Color = Color(0.98, 0.78, 0.18, 1.0) if is_sel else Color(0.11, 0.24, 0.50, 0.90)
		var bd: Color = Color(1.0, 0.95, 0.72) if is_sel else Color(0.58, 0.76, 1.0, 0.55)
		var tc: Color = Color(0.24, 0.11, 0.02) if is_sel else Color(0.94, 0.97, 1.0)
		_style_button(btn, bg, bd, tc, 22, 28, 3)
		btn.add_theme_constant_override("outline_size", 0 if is_sel else 2)
		if hud_font != null:
			btn.add_theme_font_override("font", hud_font)


func _populate_build_cards() -> void:
	if _build_cards_box == null:
		return
	for c: Node in _build_cards_box.get_children():
		c.queue_free()
	_build_card_buttons.clear()

	var buildable: Array[String] = schema.get_buildable_types_by_category(build_category)
	# Show the first page of 4 starter items right-to-left in Arabic (exact kb_after_06_build_mode.png order!)
	var ordered: Array[String] = []
	if _is_ar() and buildable.size() > 1:
		var first_n: int = mini(4, buildable.size())
		for fi: int in range(first_n - 1, -1, -1):
			ordered.append(buildable[fi])
		for ri: int in range(first_n, buildable.size()):
			ordered.append(buildable[ri])
	else:
		ordered = buildable.duplicate()

	var hud_font: Font = _get_hud_font(700)
	var num_font: Font = _get_hud_font(700, true)

	for tid: String in ordered:
		var spec: Dictionary = schema.get_spec(tid)
		var cost_info: Dictionary = schema.get_build_cost(tid)
		var is_gems: bool = str(cost_info["currency"]) in ["gems", "diamonds"]
		var b_name: String = _tr_text(str(spec.get("nameKey", tid)))

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(242, 224)
		btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())

		var vb := VBoxContainer.new()
		vb.set_anchors_preset(Control.PRESET_FULL_RECT)
		vb.offset_left = 10
		vb.offset_right = -10
		vb.offset_top = 12
		vb.offset_bottom = -12
		vb.alignment = BoxContainer.ALIGNMENT_CENTER
		vb.add_theme_constant_override("separation", 6)
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE

		var ico_c := CenterContainer.new()
		ico_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ico_c.add_child(_make_hud_icon(str(spec.get("icon", "")), 78))
		vb.add_child(ico_c)

		var name_lbl := Label.new()
		name_lbl.text = b_name
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name_lbl.max_lines_visible = 2
		name_lbl.add_theme_font_size_override("font_size", 21)
		name_lbl.add_theme_color_override("font_color", Color(0.18, 0.11, 0.03))
		if hud_font != null:
			name_lbl.add_theme_font_override("font", hud_font)
		name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(name_lbl)

		var price_center := CenterContainer.new()
		price_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var price_pill := PanelContainer.new()
		price_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var p_bg: Color = Color(0.30, 0.10, 0.58, 1.0) if is_gems else Color(0.08, 0.22, 0.52, 1.0)
		var p_sb := _style_panel(p_bg, Color(1.0, 0.86, 0.36, 0.65), 18, 2, 0.0)
		p_sb.content_margin_left = 14
		p_sb.content_margin_right = 12
		p_sb.content_margin_top = 3
		p_sb.content_margin_bottom = 3
		price_pill.add_theme_stylebox_override("panel", p_sb)
		var p_hb := HBoxContainer.new()
		p_hb.layout_direction = Control.LAYOUT_DIRECTION_LTR
		p_hb.alignment = BoxContainer.ALIGNMENT_CENTER
		p_hb.add_theme_constant_override("separation", 6)
		p_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var p_lbl := Label.new()
		p_lbl.text = _fmt_int(int(cost_info["cost"]))
		p_lbl.add_theme_font_size_override("font_size", 22)
		p_lbl.add_theme_color_override("font_color", Color(0.56, 0.96, 1.0) if is_gems else Color(1.0, 0.90, 0.44))
		if num_font != null:
			p_lbl.add_theme_font_override("font", num_font)
		p_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p_hb.add_child(p_lbl)
		p_hb.add_child(_make_hud_icon("res://assets/icons/icon_diamond.png" if is_gems else "res://assets/icons/ico_coin.png", 26))
		price_pill.add_child(p_hb)
		price_center.add_child(price_pill)
		vb.add_child(price_center)

		btn.add_child(vb)

		var cap_tid: String = tid
		btn.pressed.connect(func() -> void:
			moving_building_id = ""
			build_type_id = cap_tid
			_rebuild_ghost_mesh()
			_update_build_card_highlights()
		)
		_build_cards_box.add_child(btn)
		_build_card_buttons[tid] = btn

	_update_build_card_highlights()


func _update_build_card_highlights() -> void:
	for tid_var: Variant in _build_card_buttons.keys():
		var tid: String = str(tid_var)
		var btn: Button = _build_card_buttons[tid] as Button
		var is_sel: bool = (tid == build_type_id)
		var bg := Color(0.99, 0.96, 0.87, 0.99) if is_sel else Color(0.96, 0.90, 0.76, 0.96)
		var bd := Color(0.18, 0.90, 0.44, 1.0) if is_sel else Color(0.92, 0.82, 0.58, 0.65)
		var bw: int = 5 if is_sel else 2
		btn.add_theme_stylebox_override("normal", _style_panel(bg, bd, 24, bw, 0.20))
		btn.add_theme_stylebox_override("hover", _style_panel(bg.lightened(0.04), bd, 24, bw, 0.24))
		btn.add_theme_stylebox_override("pressed", _style_panel(bg.darkened(0.05), bd, 24, bw, 0.14))


func _apply_hud_fonts() -> void:
	var hud_font: Font = _get_hud_font(700)
	var num_font: Font = _get_hud_font(700, true)
	if hud_font != null:
		_cairo_font = hud_font
	for ctl: Control in [
		_lbl_orbit_hint, _lbl_inspect_name, _lbl_build_status,
		_btn_inspect_upgrade, _btn_inspect_move, _btn_inspect_demolish, _btn_inspect_back,
		_btn_build_rotate, _btn_build_confirm, _btn_build_cancel
	]:
		if ctl != null and hud_font != null:
			ctl.add_theme_font_override("font", hud_font)
	for num_lbl: Control in [_lbl_gold, _lbl_gems, _lbl_hearts, _lbl_player_level, _lbl_inspect_level]:
		if num_lbl != null and num_font != null:
			num_lbl.add_theme_font_override("font", num_font)


func _refresh_hud() -> void:
	if _lbl_gold == null:
		return
	var is_ar: bool = _is_ar()
	_root_ctl.layout_direction = Control.LAYOUT_DIRECTION_LTR
	if _inspect_card != null:
		_inspect_card.layout_direction = Control.LAYOUT_DIRECTION_RTL if is_ar else Control.LAYOUT_DIRECTION_LTR
	_apply_hud_fonts()

	if _lbl_orbit_hint != null:
		_lbl_orbit_hint.text = "اسحب لتدوير الكاميرا" if is_ar else "Drag to orbit camera"

	if _btn_time != null:
		if current_time_of_day == "sunset":
			_btn_time.icon = _tex_sunset_icon
		elif current_time_of_day == "night":
			_btn_time.icon = _tex_moon_icon
		else:
			_btn_time.icon = _tex_sun_icon

	_btn_inspect_move.text = _tr_text("city_move")
	_btn_inspect_demolish.text = "إزالة" if is_ar else "Remove"
	_btn_inspect_back.text = _tr_text("city_back")
	_btn_build_rotate.text = "↻ " + _tr_text("city_rotate")
	_btn_build_confirm.text = "✓ " + _tr_text("city_confirm")
	_btn_build_cancel.text = "✕ " + _tr_text("city_cancel")

	var gs: Node = _gs()
	var g_val: int = int(gs.get("gold")) if gs != null else 0
	var d_val: int = int(gs.get("gems")) if gs != null else 0
	var h_val: int = int(gs.get("hearts")) if gs != null else 5
	var lv_val: int = maxi(1, int(gs.get("current_level"))) if gs != null else 1
	_lbl_gold.text = _fmt_int(g_val)
	_lbl_gems.text = _fmt_int(d_val)
	if _lbl_hearts != null:
		_lbl_hearts.text = "%d/5" % h_val
	if _lbl_player_level != null:
		_lbl_player_level.text = str(lv_val)

	# Mode visibility invariants (joystick MUST hide during inspect & build!)
	_joystick_root.visible = (active_mode == "explore")
	if _orbit_hint_pill != null:
		_orbit_hint_pill.visible = (active_mode == "explore")
	if _build_status_pill != null:
		_build_status_pill.visible = (active_mode == "build")
	if _build_grid_mesh != null:
		_build_grid_mesh.visible = (active_mode == "build")
	_inspect_card.visible = (active_mode == "inspect")
	_build_bar.visible = (active_mode == "build")
	_ghost_root.visible = (active_mode == "build")

	_refresh_bottom_5tab_styles()
	_refresh_build_category_chips()
	_refresh_zone_lock_visibility()
	if _settings_popup != null and _settings_popup.visible:
		_refresh_settings_popup()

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
	if _inspect_icon_rect != null:
		var ico_tex: Texture2D = _resolve_icon_tex(str(spec.get("icon", "res://assets/icons/ico_pyramid.png")))
		if ico_tex != null:
			_inspect_icon_rect.texture = ico_tex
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
	if _btn_inspect_demolish != null:
		var is_rem: bool = bool(spec.get("removable", false))
		_btn_inspect_demolish.visible = is_rem
		_btn_inspect_demolish.disabled = not is_rem


func _enter_tree() -> void:
	if _lbl_gold != null:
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
	var lantern_emit: float = 0.20
	var lantern_energy: float = 0.0
	var win_emit: float = 0.10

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
		win_emit = 0.72
		_water_mat_fountain.emission_energy_multiplier = 0.32
		_water_mat_nile.emission_energy_multiplier = 0.20
		if _water_caustics_nile != null:
			_water_caustics_nile.set_shader_parameter("base_color", Color(0.07, 0.25, 0.44, 0.94))
			_water_caustics_nile.set_shader_parameter("shallow_color", Color(0.28, 0.48, 0.58, 0.94))
			_water_caustics_nile.set_shader_parameter("sky_tint", Color(0.95, 0.62, 0.38, 1.0))
		if _water_caustics_fountain != null:
			_water_caustics_fountain.set_shader_parameter("base_color", Color(0.09, 0.44, 0.58, 0.90))
			_water_caustics_fountain.set_shader_parameter("shallow_color", Color(0.32, 0.66, 0.72, 0.90))
			_water_caustics_fountain.set_shader_parameter("sky_tint", Color(0.98, 0.70, 0.46, 1.0))
	elif mode == "night":
		_sky_mat.sky_top_color = Color(0.03, 0.06, 0.18)
		_sky_mat.sky_horizon_color = Color(0.11, 0.20, 0.42)
		_sky_mat.ground_horizon_color = Color(0.08, 0.12, 0.24)
		_sky_mat.ground_bottom_color = Color(0.04, 0.06, 0.12)
		_sun.light_color = Color(0.62, 0.78, 1.0)
		_sun.light_energy = 0.40
		_sun.rotation_degrees = Vector3(-52.0, -35.0, 0.0)
		_fill_light.light_color = Color(0.36, 0.46, 0.82)
		_fill_light.light_energy = 0.16
		_fill_light.rotation_degrees = Vector3(-20.0, 145.0, 0.0)
		env.ambient_light_color = Color(0.30, 0.40, 0.64)
		env.ambient_light_energy = 0.20
		env.tonemap_exposure = 0.72
		env.fog_light_color = Color(0.10, 0.16, 0.34)
		lantern_emit = 3.8
		lantern_energy = 2.6
		win_emit = 1.40
		_water_mat_fountain.emission_energy_multiplier = 0.52
		_water_mat_nile.emission_energy_multiplier = 0.26
		if _water_caustics_nile != null:
			_water_caustics_nile.set_shader_parameter("base_color", Color(0.02, 0.14, 0.28, 0.95))
			_water_caustics_nile.set_shader_parameter("shallow_color", Color(0.06, 0.28, 0.44, 0.95))
			_water_caustics_nile.set_shader_parameter("sky_tint", Color(0.28, 0.46, 0.76, 1.0))
		if _water_caustics_fountain != null:
			_water_caustics_fountain.set_shader_parameter("base_color", Color(0.04, 0.30, 0.46, 0.92))
			_water_caustics_fountain.set_shader_parameter("shallow_color", Color(0.12, 0.56, 0.70, 0.92))
			_water_caustics_fountain.set_shader_parameter("sky_tint", Color(0.42, 0.68, 0.95, 1.0))
	else:
		# Rich sunlit Egyptian daylight with smooth cerulean sky & soft ambient fill matching kb_after_01_overview.png
		_sky_mat.sky_top_color = Color(0.18, 0.58, 0.92)
		_sky_mat.sky_horizon_color = Color(0.46, 0.78, 0.96)
		_sky_mat.ground_horizon_color = Color(0.80, 0.72, 0.54)
		_sky_mat.ground_bottom_color = Color(0.72, 0.63, 0.44)
		_sky_mat.sky_curve = 0.16
		_sky_mat.ground_curve = 0.06
		_sun.light_color = Color(1.0, 0.96, 0.88)
		_sun.light_energy = 0.58
		_sun.rotation_degrees = Vector3(-46.0, 32.0, 0.0)
		_fill_light.light_color = Color(0.72, 0.86, 1.0)
		_fill_light.light_energy = 0.18
		_fill_light.rotation_degrees = Vector3(-24.0, -140.0, 0.0)
		env.ambient_light_color = Color(0.82, 0.86, 0.92)
		env.ambient_light_energy = 0.36
		env.tonemap_exposure = 0.76
		env.fog_light_color = Color(0.60, 0.80, 0.94)
		lantern_emit = 0.18
		lantern_energy = 0.0
		win_emit = 0.10
		_water_mat_fountain.emission_energy_multiplier = 0.18
		_water_mat_nile.emission_energy_multiplier = 0.14
		if _water_caustics_nile != null:
			_water_caustics_nile.set_shader_parameter("base_color", Color(0.05, 0.36, 0.56, 0.94))
			_water_caustics_nile.set_shader_parameter("shallow_color", Color(0.12, 0.62, 0.72, 0.94))
			_water_caustics_nile.set_shader_parameter("sky_tint", Color(0.62, 0.86, 0.98, 1.0))
		if _water_caustics_fountain != null:
			_water_caustics_fountain.set_shader_parameter("base_color", Color(0.10, 0.54, 0.74, 0.92))
			_water_caustics_fountain.set_shader_parameter("shallow_color", Color(0.20, 0.74, 0.86, 0.92))
			_water_caustics_fountain.set_shader_parameter("sky_tint", Color(0.62, 0.88, 0.98, 1.0))

	if _semantic_mats.has("K_WindowGlow"):
		var wm: StandardMaterial3D = _semantic_mats["K_WindowGlow"] as StandardMaterial3D
		if wm != null:
			wm.emission_energy_multiplier = win_emit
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

func cycle_camera_mode() -> int:
	if active_mode == "inspect":
		exit_inspect()
		return cam_zoom_preset_idx
	if active_mode == "build":
		cancel_build_mode()
		return cam_zoom_preset_idx
	cam_zoom_preset_idx = (cam_zoom_preset_idx + 1) % CameraScript.EXPLORE_ZOOM_PRESETS.size()
	var preset: Dictionary = cam_solver.get_explore_preset(cam_zoom_preset_idx)
	target_cam_dist = float(preset["dist"])
	target_cam_pitch = float(preset["pitch"])
	target_cam_yaw = CameraScript.EXPLORE_DEFAULT_YAW
	return cam_zoom_preset_idx


func enter_build_mode(type_id: String = "nile_villa") -> void:
	selected_building_id = ""
	if _selection_ring != null:
		_selection_ring.visible = false
	moving_building_id = ""
	build_type_id = type_id if not schema.get_spec(type_id).is_empty() else "nile_villa"
	build_preview_rot = 0.0
	var preferred := Vector2(0.0, 9.0)
	if _player_body != null:
		preferred = Vector2(clampf(_player_body.position.x, -9.5, 9.5), clampf(_player_body.position.z + 3.5, -10.5, 11.5))
	build_preview_pos = _find_valid_open_spot(build_type_id, preferred, build_preview_rot)

	active_mode = "build"
	var defs: Dictionary = cam_solver.get_mode_defaults("build")
	target_cam_dist = float(defs["dist"])
	target_cam_pitch = float(defs["pitch"])
	target_cam_yaw = float(defs["yaw"])
	target_cam_focus = Vector3(build_preview_pos.x * 0.22, CameraScript.BUILD_LOOK_HEIGHT, build_preview_pos.y * 0.14 - 1.2)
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
	target_cam_focus = Vector3(build_preview_pos.x, 0.85, build_preview_pos.y)
	_selection_ring.visible = false
	_joy_vector = Vector2.ZERO
	_rebuild_ghost_mesh()
	_refresh_hud()


func demolish_inspected_building() -> Dictionary:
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
	if not bool(spec.get("removable", false)):
		return {"ok": false, "reason": "not_removable"}
	var removed_id: String = selected_building_id
	buildings.remove_at(idx)
	if _building_nodes.has(removed_id):
		var old_n: Node = _building_nodes[removed_id] as Node
		old_n.queue_free()
		_building_nodes.erase(removed_id)
	selected_building_id = ""
	if _selection_ring != null:
		_selection_ring.visible = false
	active_mode = "explore"
	_restore_explore_camera()
	_save_city_state()
	_refresh_hud()
	return {"ok": true, "reason": "demolished", "building_id": removed_id}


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
	var preset: Dictionary = cam_solver.get_explore_preset(cam_zoom_preset_idx)
	target_cam_dist = float(preset["dist"])
	target_cam_pitch = float(preset["pitch"])
	target_cam_yaw = CameraScript.EXPLORE_DEFAULT_YAW
	if _player_body != null:
		target_cam_focus = cam_solver.compute_explore_focus(_player_body.position, target_cam_yaw)


func _snap_camera_to_explore_default() -> void:
	cam_zoom_preset_idx = 1
	var defs: Dictionary = cam_solver.get_mode_defaults("explore")
	cam_dist = float(defs["dist"])
	cam_pitch = float(defs["pitch"])
	cam_yaw = float(defs["yaw"])
	target_cam_dist = cam_dist
	target_cam_pitch = cam_pitch
	target_cam_yaw = cam_yaw
	if _player_body != null:
		cam_focus = cam_solver.compute_explore_focus(_player_body.position, cam_yaw)
		target_cam_focus = cam_focus
	_apply_camera_transform()


func _apply_camera_transform() -> void:
	if _camera == null:
		return
	var clamped: Dictionary = cam_solver.clamp_for_mode(active_mode, cam_dist, cam_pitch, inspect_bounds)
	var c_dist: float = float(clamped["dist"])
	var c_pitch: float = float(clamped["pitch"])
	var safe_dist: float = c_dist
	if active_mode != "build":
		safe_dist = cam_solver.compute_collision_safe_dist(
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
	if _settings_popup != null and _settings_popup.visible:
		return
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
	# Animate shimmering water UVs (subtle even with Reduce Motion, static otherwise)
	var reduced: bool = _reduce_motion()
	var uv_mul: float = 0.25 if reduced else 1.0
	if _water_mat_nile != null:
		_water_mat_nile.uv1_offset.y += delta * 0.075 * uv_mul
	if _water_mat_fountain != null:
		_water_mat_fountain.uv1_offset.x += delta * 0.045 * uv_mul

	if reduced:
		return

	if _fountain_jet != null:
		var jet_s: float = 0.92 + sin(_elapsed * 4.4) * 0.10
		_fountain_jet.scale = Vector3(1.0, jet_s, 1.0)
		_fountain_jet.rotation.y += delta * 0.55

	if _fountain_finial != null:
		_fountain_finial.rotation.y += delta * 0.55
		_fountain_finial.position.y = 3.74 + sin(_elapsed * 2.2) * 0.045

	# Subtle bob/spin & radiant shimmer pulse on any secondary crystal spires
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

	# Expanding translucent water ripple rings across the lower turquoise basin
	for r_entry: Dictionary in _fountain_ripples:
		var rnode: MeshInstance3D = r_entry["node"] as MeshInstance3D
		var rmat: StandardMaterial3D = r_entry["mat"] as StandardMaterial3D
		var rph: float = fmod(_elapsed * 0.34 + float(r_entry["phase"]), 1.0)
		var rad_s: float = lerpf(0.92, 2.08, rph)
		rnode.scale = Vector3(rad_s, 1.0, rad_s)
		rmat.albedo_color.a = (1.0 - rph) * 0.50

	# Orbiting cyan & gold water-ring sparkle droplets
	for s_entry: Dictionary in _fountain_sparkles:
		var sp: MeshInstance3D = s_entry["node"] as MeshInstance3D
		if not sp.visible:
			continue
		var rad: float = float(s_entry["radius"])
		var spd: float = float(s_entry["speed"])
		var h: float = float(s_entry["height"])
		var ph: float = float(s_entry["phase"])
		var ang: float = _elapsed * spd + ph
		sp.position = Vector3(cos(ang) * rad, h + sin(_elapsed * 2.6 + ph) * 0.14, sin(ang) * rad)
		var sc: float = 0.76 + sin(_elapsed * 4.2 + ph * 1.7) * 0.26
		sp.scale = Vector3.ONE * sc

	# Preserve the coral-pink lotus petals' outward -0.62 rad bloom tilt while gently breathing
	for entry: Dictionary in _lotus_blooms:
		var lnode: Node3D = entry["node"] as Node3D
		var base_y: float = float(entry["base_y"])
		var ph: float = float(entry["phase"])
		lnode.position.y = base_y + sin(_elapsed * 2.0 + ph) * 0.012
		lnode.rotation.z = -0.62 + sin(_elapsed * 1.4 + ph) * 0.025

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
		p.rotation.z = sin(_elapsed * 0.9 + float(i) * 0.7) * 0.018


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
		var motion_amp: float = 0.0 if _reduce_motion() else 1.0
		var breath: float = sin(_elapsed * 2.1) * motion_amp
		_player_visual.position.y = lerpf(_player_visual.position.y, 0.0, t_idle)
		if _player_model_root != null:
			_player_model_root.rotation.z = lerpf(_player_model_root.rotation.z, 0.0, t_idle)
			_player_model_root.rotation.x = lerpf(_player_model_root.rotation.x, 0.0, t_idle)
		if _player_torso != null:
			_player_torso.rotation.x = lerpf(_player_torso.rotation.x, _player_torso_rest_rot.x + breath * 0.015, t_idle)
			_player_torso.rotation.y = lerpf(_player_torso.rotation.y, _player_torso_rest_rot.y, t_idle)
		if _player_head != null:
			_player_head.rotation.x = lerpf(_player_head.rotation.x, _player_head_rest_rot.x - breath * 0.018, t_idle)
			_player_head.rotation.y = lerpf(_player_head.rotation.y, _player_head_rest_rot.y + sin(_elapsed * 0.9) * 0.04 * motion_amp, t_idle)
		if _player_arm_l != null:
			_player_arm_l.rotation.x = lerpf(_player_arm_l.rotation.x, _player_arm_l_rest_rot.x + breath * 0.03, t_idle)
		if _player_arm_r != null:
			_player_arm_r.rotation.x = lerpf(_player_arm_r.rotation.x, _player_arm_r_rest_rot.x - breath * 0.03, t_idle)
		if _player_cape != null:
			_player_cape.rotation.x = lerpf(_player_cape.rotation.x, _player_cape_rest_rot.x + (0.03 + sin(_elapsed * 1.8) * 0.03) * motion_amp, t_idle)
		if _player_tail != null:
			_player_tail.rotation.y = _player_tail_rest_rot.y + sin(_elapsed * 2.2) * 0.12 * motion_amp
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
		target_cam_focus = cam_solver.compute_explore_focus(_player_body.position, cam_yaw)
	elif active_mode == "build":
		target_cam_focus = Vector3(build_preview_pos.x * 0.22, CameraScript.BUILD_LOOK_HEIGHT, build_preview_pos.y * 0.14 - 1.2)

	var t: float = 1.0 if _reduce_motion() else clampf(delta * 6.5, 0.0, 1.0)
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
		"build_category": build_category,
		"build_pos": {"x": build_preview_pos.x, "z": build_preview_pos.y},
		"build_rot": build_preview_rot,
		"build_valid": build_preview_valid,
		"build_reason": build_preview_reason,
		"joystick_visible": _joystick_root.visible if _joystick_root != null else false,
		"inspect_card_visible": _inspect_card.visible if _inspect_card != null else false,
		"build_bar_visible": _build_bar.visible if _build_bar != null else false,
		"nav_tab_count": _nav_tab_buttons.size(),
		"active_nav_tab": "build" if active_mode == "build" else "explore",
		"cam_zoom_preset_idx": cam_zoom_preset_idx,
		"settings_visible": _settings_popup.visible if _settings_popup != null else false,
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
