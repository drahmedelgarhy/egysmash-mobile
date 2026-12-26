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
var cam_yaw: float = PI + 0.08
var cam_pitch: float = 0.43
var cam_dist: float = 15.2
var cam_focus: Vector3 = Vector3(0.0, 1.35, 4.35)
var target_cam_yaw: float = PI + 0.08
var target_cam_pitch: float = 0.43
var target_cam_dist: float = 15.2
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
var _joy_radius: float = 58.0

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

# Environment animated refs
var _water_mat_nile: StandardMaterial3D
var _water_mat_fountain: StandardMaterial3D
var _fountain_jet: MeshInstance3D
var _lotus_blooms: Array[Dictionary] = [] # { node, base_y, phase }
var _feluccas: Array[Dictionary] = [] # { node, speed, dir, z, x_offset, phase }
var _lantern_bulbs: Array[StandardMaterial3D] = []
var _lantern_lights: Array[OmniLight3D] = []
var _palm_nodes: Array[Node3D] = []
var _elapsed: float = 0.0

# Player controller refs
var _player_body: CharacterBody3D
var _player_visual: Node3D
var _player_legs: Array[Node3D] = []
var _player_cape: Node3D
var _player_tail: Node3D
var _player_yaw: float = PI
var _player_walk_phase: float = 0.0
var _player_save_timer: float = 0.0
var _player_moved_dirty: bool = false

# Citizens refs
var _citizens: Array[Dictionary] = [] # { node, legs, target, speed, wait, phase, base_y }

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
var _btn_home: Button
var _btn_time: Button
var _explore_bar: HBoxContainer
var _btn_build: Button
var _btn_arena: Button
var _btn_collection: Button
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
	return get_node_or_null("/root/GameState")


func _loc() -> Node:
	return get_node_or_null("/root/Localization")


func _tr_text(key: String) -> String:
	var loc: Node = _loc()
	if loc != null:
		return str(loc.call("tr_key", key))
	return key


func _ready() -> void:
	schema = SchemaScript.new()
	cam_solver = CameraScript.new()
	if ResourceLoader.exists(FONT_PATH):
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


func _setup_materials() -> void:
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
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.72
	env.fog_enabled = true
	env.fog_density = 0.0018
	_world_env.environment = env
	add_child(_world_env)

	_sun = DirectionalLight3D.new()
	_sun.name = "SunLight"
	_sun.shadow_enabled = true
	_sun.directional_shadow_max_distance = 75.0
	if OS.has_feature("web"):
		_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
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


func _build_environment() -> void:
	# 1. Vast golden Egyptian desert terrain
	var desert := MeshInstance3D.new()
	var d_mesh := BoxMesh.new()
	d_mesh.size = Vector3(200.0, 0.2, 200.0)
	d_mesh.material = _make_mat(Color(0.87, 0.72, 0.49), 0.94)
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

	# 3. Core Plaza sunlit limestone courtyard matching core_plaza [-17.5..13.5] x [-17.5..17.5]
	var plaza := MeshInstance3D.new()
	var p_mesh := BoxMesh.new()
	p_mesh.size = Vector3(31.0, 0.06, 35.0)
	p_mesh.material = _make_mat(Color(0.92, 0.83, 0.64), 0.78)
	plaza.mesh = p_mesh
	plaza.position = Vector3(-2.0, -0.03, 0.0)
	_env_root.add_child(plaza)

	# Decorative sandstone curb framing core_plaza
	var curb_mat: StandardMaterial3D = _make_mat(Color(0.76, 0.62, 0.40), 0.82)
	_add_curb_strip(Vector3(-2.0, 0.03, -17.5), Vector3(31.4, 0.14, 0.55), curb_mat)
	_add_curb_strip(Vector3(-2.0, 0.03, 17.5), Vector3(31.4, 0.14, 0.55), curb_mat)
	_add_curb_strip(Vector3(-17.5, 0.03, 0.0), Vector3(0.55, 0.14, 35.4), curb_mat)
	_add_curb_strip(Vector3(13.5, 0.03, 0.0), Vector3(0.55, 0.14, 35.4), curb_mat)

	# Subtle mosaic radial medallion ring around central fountain
	var medallion := MeshInstance3D.new()
	var med_mesh := CylinderMesh.new()
	med_mesh.top_radius = 4.6
	med_mesh.bottom_radius = 4.7
	med_mesh.height = 0.02
	med_mesh.radial_segments = 32
	med_mesh.material = _make_mat(Color(0.84, 0.69, 0.44), 0.68)
	medallion.mesh = med_mesh
	medallion.position = Vector3(0.0, 0.006, 0.0)
	_env_root.add_child(medallion)

	var lapis_ring := MeshInstance3D.new()
	var lr_mesh := TorusMesh.new()
	lr_mesh.inner_radius = 3.55
	lr_mesh.outer_radius = 3.92
	lr_mesh.material = _make_mat(Color(0.10, 0.34, 0.72), 0.55, 0.15)
	lapis_ring.mesh = lr_mesh
	lapis_ring.position = Vector3(0.0, 0.015, 0.0)
	lapis_ring.scale = Vector3(1.0, 0.14, 1.0)
	_env_root.add_child(lapis_ring)

	# Royal North-South avenue carpet from fountain toward Royal Palace & south entrance
	_add_curb_strip(Vector3(0.0, 0.012, -6.9), Vector3(2.8, 0.025, 6.2), _make_mat(Color(0.11, 0.35, 0.76), 0.55))
	_add_curb_strip(Vector3(-1.45, 0.015, -6.9), Vector3(0.16, 0.03, 6.2), _make_mat(Color(0.96, 0.78, 0.22), 0.35, 0.75))
	_add_curb_strip(Vector3(1.45, 0.015, -6.9), Vector3(0.16, 0.03, 6.2), _make_mat(Color(0.96, 0.78, 0.22), 0.35, 0.75))
	_add_curb_strip(Vector3(0.0, 0.012, 9.6), Vector3(2.6, 0.025, 13.0), _make_mat(Color(0.86, 0.74, 0.52), 0.75))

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

	var glb: Node3D = _instantiate_glb("fountain")
	if glb != null:
		fountain_root.add_child(glb)
	else:
		var base := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 2.6
		cm.bottom_radius = 2.8
		cm.height = 0.85
		cm.material = _make_mat(Color(0.88, 0.77, 0.56), 0.72)
		base.mesh = cm
		base.position.y = 0.425
		fountain_root.add_child(base)

	# Lower basin raised turquoise water disc at y = 0.725
	var lower_water := MeshInstance3D.new()
	var lw_mesh := CylinderMesh.new()
	lw_mesh.top_radius = 2.18
	lw_mesh.bottom_radius = 2.18
	lw_mesh.height = 0.06
	lw_mesh.radial_segments = 32
	lw_mesh.material = _water_mat_fountain
	lower_water.mesh = lw_mesh
	lower_water.position = Vector3(0.0, 0.725, 0.0)
	fountain_root.add_child(lower_water)

	# Upper tier raised turquoise water disc at y = 2.13
	var upper_water := MeshInstance3D.new()
	var uw_mesh := CylinderMesh.new()
	uw_mesh.top_radius = 0.88
	uw_mesh.bottom_radius = 0.88
	uw_mesh.height = 0.05
	uw_mesh.radial_segments = 24
	uw_mesh.material = _water_mat_fountain
	upper_water.mesh = uw_mesh
	upper_water.position = Vector3(0.0, 2.13, 0.0)
	fountain_root.add_child(upper_water)

	# Animated shimmering central water jet plume
	_fountain_jet = MeshInstance3D.new()
	var jet_mesh := CylinderMesh.new()
	jet_mesh.top_radius = 0.24
	jet_mesh.bottom_radius = 0.09
	jet_mesh.height = 1.05
	jet_mesh.material = _make_mat(Color(0.58, 0.94, 1.0, 0.72), 0.08, 0.0, Color(0.45, 0.90, 1.0), 0.55)
	(jet_mesh.material as StandardMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_fountain_jet.mesh = jet_mesh
	_fountain_jet.position = Vector3(0.0, 2.65, 0.0)
	fountain_root.add_child(_fountain_jet)

	# 8 blooming coral-pink & gold lotus petals floating on lower basin
	var pad_mat: StandardMaterial3D = _make_mat(Color(0.14, 0.56, 0.28), 0.72)
	var petal_mat: StandardMaterial3D = _make_mat(Color(0.98, 0.44, 0.58), 0.42, 0.0, Color(0.95, 0.35, 0.50), 0.16)
	var gold_mat: StandardMaterial3D = _make_mat(Color(1.0, 0.84, 0.18), 0.26, 0.78, Color(1.0, 0.78, 0.12), 0.25)

	for i: int in range(8):
		var angle: float = (TAU / 8.0) * float(i) + 0.18
		var rad: float = 1.48 if (i % 2 == 0) else 1.28
		var lotus := Node3D.new()
		lotus.name = "LotusBloom_%d" % i
		lotus.position = Vector3(cos(angle) * rad, 0.76, sin(angle) * rad)
		lotus.rotation.y = -angle

		var pad := MeshInstance3D.new()
		var pm := CylinderMesh.new()
		pm.top_radius = 0.28
		pm.bottom_radius = 0.28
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
			"base_y": 0.76,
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

	# Sandstone embankment wall separating East Oasis from the Nile
	var bank_mat: StandardMaterial3D = _make_mat(Color(0.82, 0.69, 0.47), 0.85)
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
	bm.material = _make_mat(Color(0.11, 0.34, 0.76) if is_royal else Color(0.89, 0.76, 0.52), 0.65)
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
	cap.height = 1.9
	p_col.shape = cap
	p_col.position.y = 0.95
	_player_body.add_child(p_col)

	_player_visual = Node3D.new()
	_player_visual.name = "LionVisual"
	_player_visual.rotation.y = _player_yaw
	_player_body.add_child(_player_visual)

	var fur_gold: StandardMaterial3D = _make_mat(Color(0.93, 0.69, 0.24), 0.62)
	var mane_mat: StandardMaterial3D = _make_mat(Color(0.68, 0.36, 0.12), 0.78)
	var lapis_mat: StandardMaterial3D = _make_mat(Color(0.08, 0.26, 0.72), 0.42, 0.22)
	var royal_gold: StandardMaterial3D = _make_mat(Color(1.0, 0.82, 0.18), 0.24, 0.85)
	var cape_mat: StandardMaterial3D = _make_mat(Color(0.78, 0.12, 0.20), 0.68)
	cape_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var white_mat: StandardMaterial3D = _make_mat(Color(0.96, 0.94, 0.88), 0.6)
	var dark_mat: StandardMaterial3D = _make_mat(Color(0.10, 0.08, 0.08), 0.3)

	# Ground contact shadow disc
	var shadow := MeshInstance3D.new()
	var shm := CylinderMesh.new()
	shm.top_radius = 0.62
	shm.bottom_radius = 0.62
	shm.height = 0.015
	shm.material = _make_mat(Color(0.08, 0.06, 0.04, 0.32), 1.0)
	(shm.material as StandardMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shadow.mesh = shm
	shadow.position.y = 0.02
	_player_visual.add_child(shadow)

	# Torso (upright stylized heroic Pharaoh Lion)
	var torso := MeshInstance3D.new()
	var t_mesh := CapsuleMesh.new()
	t_mesh.radius = 0.36
	t_mesh.height = 1.02
	t_mesh.material = fur_gold
	torso.mesh = t_mesh
	torso.position.y = 0.98
	_player_visual.add_child(torso)

	# Royal white kilt (shendyt) with gold belt
	var kilt := MeshInstance3D.new()
	var km := CylinderMesh.new()
	km.top_radius = 0.37
	km.bottom_radius = 0.44
	km.height = 0.44
	km.material = white_mat
	kilt.mesh = km
	kilt.position.y = 0.68
	_player_visual.add_child(kilt)

	var belt := MeshInstance3D.new()
	var blm := TorusMesh.new()
	blm.inner_radius = 0.32
	blm.outer_radius = 0.40
	blm.material = royal_gold
	belt.mesh = blm
	belt.position.y = 0.89
	belt.scale = Vector3(1.0, 0.45, 1.0)
	_player_visual.add_child(belt)

	# Royal collar (usekh)
	var collar := MeshInstance3D.new()
	var clm := TorusMesh.new()
	clm.inner_radius = 0.24
	clm.outer_radius = 0.42
	clm.material = royal_gold
	collar.mesh = clm
	collar.position.y = 1.32
	collar.scale = Vector3(1.0, 0.35, 1.0)
	_player_visual.add_child(collar)

	# Articulated legs & arms
	_player_legs.clear()
	var leg_offsets: Array = [
		Vector3(-0.18, 0.56, 0.0), # Left leg
		Vector3(0.18, 0.56, 0.0),  # Right leg
		Vector3(-0.42, 1.24, 0.0), # Left arm
		Vector3(0.42, 1.24, 0.0),  # Right arm
	]
	for idx: int in range(leg_offsets.size()):
		var pivot := Node3D.new()
		pivot.position = leg_offsets[idx] as Vector3
		var limb := MeshInstance3D.new()
		var lm := CapsuleMesh.new()
		lm.radius = 0.115 if idx < 2 else 0.095
		lm.height = 0.52 if idx < 2 else 0.48
		lm.material = fur_gold
		limb.mesh = lm
		limb.position.y = -0.22
		pivot.add_child(limb)
		_player_visual.add_child(pivot)
		_player_legs.append(pivot)

	# Mane ruff
	var mane := MeshInstance3D.new()
	var mnm := SphereMesh.new()
	mnm.radius = 0.48
	mnm.height = 0.88
	mnm.material = mane_mat
	mane.mesh = mnm
	mane.position = Vector3(0.0, 1.66, -0.04)
	_player_visual.add_child(mane)

	# Head + snout + nose + eyes
	var head := MeshInstance3D.new()
	var hdm := SphereMesh.new()
	hdm.radius = 0.36
	hdm.height = 0.68
	hdm.material = fur_gold
	head.mesh = hdm
	head.position = Vector3(0.0, 1.66, 0.10)
	_player_visual.add_child(head)

	var snout := MeshInstance3D.new()
	var snm := SphereMesh.new()
	snm.radius = 0.15
	snm.height = 0.24
	snm.material = _make_mat(Color(0.98, 0.86, 0.60), 0.6)
	snout.mesh = snm
	snout.position = Vector3(0.0, 1.56, 0.38)
	_player_visual.add_child(snout)

	var nose := MeshInstance3D.new()
	var nsm := SphereMesh.new()
	nsm.radius = 0.055
	nsm.height = 0.08
	nsm.material = dark_mat
	nose.mesh = nsm
	nose.position = Vector3(0.0, 1.62, 0.50)
	_player_visual.add_child(nose)

	for sx: float in [-0.14, 0.14]:
		var eye := MeshInstance3D.new()
		var eym := SphereMesh.new()
		eym.radius = 0.052
		eym.height = 0.095
		eym.material = _make_mat(Color(0.12, 0.85, 0.72), 0.15, 0.0, Color(0.12, 0.85, 0.72), 0.35)
		eye.mesh = eym
		eye.position = Vector3(sx, 1.72, 0.39)
		_player_visual.add_child(eye)

	# Striped lapis & gold Nemes Pharaoh crown
	var crown := Node3D.new()
	crown.position = Vector3(0.0, 1.88, 0.02)
	var cap_top := MeshInstance3D.new()
	var cpm := BoxMesh.new()
	cpm.size = Vector3(0.76, 0.28, 0.68)
	cpm.material = lapis_mat
	cap_top.mesh = cpm
	cap_top.position.y = 0.12
	crown.add_child(cap_top)

	for stripe_i: int in range(3):
		var band := MeshInstance3D.new()
		var bndm := BoxMesh.new()
		bndm.size = Vector3(0.80, 0.06, 0.70)
		bndm.material = royal_gold
		band.mesh = bndm
		band.position.y = 0.03 + float(stripe_i) * 0.10
		crown.add_child(band)

	# Nemes side lappets
	for sx: float in [-0.42, 0.42]:
		var flap := MeshInstance3D.new()
		var flm := BoxMesh.new()
		flm.size = Vector3(0.16, 0.56, 0.40)
		flm.material = lapis_mat
		flap.mesh = flm
		flap.position = Vector3(sx, -0.18, 0.05)
		flap.rotation.z = -0.14 if sx < 0.0 else 0.14
		crown.add_child(flap)

		var f_trim := MeshInstance3D.new()
		var ftm := BoxMesh.new()
		ftm.size = Vector3(0.18, 0.08, 0.42)
		ftm.material = royal_gold
		f_trim.mesh = ftm
		f_trim.position = Vector3(sx, -0.12, 0.05)
		crown.add_child(f_trim)

	# Golden uraeus cobra emblem
	var cobra := MeshInstance3D.new()
	var cbm := SphereMesh.new()
	cbm.radius = 0.075
	cbm.height = 0.20
	cbm.material = royal_gold
	cobra.mesh = cbm
	cobra.position = Vector3(0.0, 0.18, 0.36)
	crown.add_child(cobra)
	_player_visual.add_child(crown)

	# Flowing royal cape
	_player_cape = Node3D.new()
	_player_cape.position = Vector3(0.0, 1.32, -0.34)
	var cape_mesh := MeshInstance3D.new()
	var cbox := BoxMesh.new()
	cbox.size = Vector3(0.76, 1.05, 0.05)
	cbox.material = cape_mat
	cape_mesh.mesh = cbox
	cape_mesh.position = Vector3(0.0, -0.52, -0.08)
	cape_mesh.rotation.x = 0.18
	_player_cape.add_child(cape_mesh)
	_player_visual.add_child(_player_cape)

	# Tail with tuft
	_player_tail = Node3D.new()
	_player_tail.position = Vector3(0.0, 0.72, -0.35)
	var tail_shaft := MeshInstance3D.new()
	var ts := CylinderMesh.new()
	ts.top_radius = 0.04
	ts.bottom_radius = 0.045
	ts.height = 0.56
	ts.material = fur_gold
	tail_shaft.mesh = ts
	tail_shaft.rotation.x = 1.05
	tail_shaft.position = Vector3(0.0, -0.08, -0.25)
	_player_tail.add_child(tail_shaft)
	var tuft := MeshInstance3D.new()
	var tfm := SphereMesh.new()
	tfm.radius = 0.09
	tfm.height = 0.16
	tfm.material = mane_mat
	tuft.mesh = tfm
	tuft.position = Vector3(0.0, -0.20, -0.52)
	_player_tail.add_child(tuft)
	_player_visual.add_child(_player_tail)

	add_child(_player_body)


func _spawn_citizens() -> void:
	var robe_palette: Array = [
		Color(0.95, 0.91, 0.80), # ivory linen
		Color(0.14, 0.62, 0.72), # Nile turquoise
		Color(0.92, 0.62, 0.16), # saffron
		Color(0.76, 0.30, 0.22), # terracotta
		Color(0.16, 0.58, 0.36), # oasis emerald
		Color(0.20, 0.32, 0.72), # royal lapis
		Color(0.90, 0.42, 0.48), # coral rose
		Color(0.62, 0.36, 0.72), # amethyst
	]
	var skin_palette: Array = [
		Color(0.76, 0.54, 0.36),
		Color(0.68, 0.46, 0.30),
		Color(0.84, 0.64, 0.44),
	]
	var waypoints: Array[Vector2] = [
		Vector2(-6.5, 0.5),
		Vector2(6.5, 0.5),
		Vector2(-4.5, 11.5),
		Vector2(4.5, 11.5),
		Vector2(-8.0, -11.0),
		Vector2(7.0, -11.5),
		Vector2(0.0, -5.8),
		Vector2(0.0, 9.2),
		Vector2(-13.5, 0.5),
		Vector2(11.0, 0.5),
		Vector2(-7.0, 14.0),
		Vector2(6.5, 14.0),
	]

	for i: int in range(CITIZEN_COUNT):
		var role: int = i % 3 # 0 = man, 1 = woman, 2 = child
		var scale_f: float = 0.70 if role == 2 else (0.95 if role == 1 else 1.0)
		var robe_col: Color = robe_palette[i % robe_palette.size()] as Color
		var skin_col: Color = skin_palette[i % skin_palette.size()] as Color

		var cnode := Node3D.new()
		cnode.name = "Citizen_%d" % i
		var start_wp: Vector2 = waypoints[i % waypoints.size()]
		cnode.position = Vector3(start_wp.x, 0.0, start_wp.y)
		cnode.scale = Vector3.ONE * scale_f

		var robe := MeshInstance3D.new()
		var rm := CylinderMesh.new()
		rm.top_radius = 0.19 if role == 1 else 0.22
		rm.bottom_radius = 0.32 if role == 1 else 0.27
		rm.height = 1.08
		rm.material = _make_mat(robe_col, 0.78)
		robe.mesh = rm
		robe.position.y = 0.62
		cnode.add_child(robe)

		var head := MeshInstance3D.new()
		var hm := SphereMesh.new()
		hm.radius = 0.19
		hm.height = 0.36
		hm.material = _make_mat(skin_col, 0.68)
		head.mesh = hm
		head.position.y = 1.32
		cnode.add_child(head)

		# Hair / headband distinction
		var hair := MeshInstance3D.new()
		var hrm := SphereMesh.new()
		hrm.radius = 0.205
		hrm.height = 0.24 if role == 0 else 0.38
		hrm.material = _make_mat(Color(0.10, 0.08, 0.08), 0.75)
		hair.mesh = hrm
		hair.position = Vector3(0.0, 1.38 if role == 0 else 1.34, -0.02)
		cnode.add_child(hair)

		var band := MeshInstance3D.new()
		var bdm := TorusMesh.new()
		bdm.inner_radius = 0.16
		bdm.outer_radius = 0.22
		bdm.material = _make_mat(Color(0.98, 0.80, 0.22), 0.3, 0.7)
		band.mesh = bdm
		band.position.y = 1.38
		band.scale = Vector3(1.0, 0.45, 1.0)
		cnode.add_child(band)

		var legs: Array[Node3D] = []
		for sx: float in [-0.11, 0.11]:
			var l_pivot := Node3D.new()
			l_pivot.position = Vector3(sx, 0.28, 0.0)
			var lm := MeshInstance3D.new()
			var lc := CapsuleMesh.new()
			lc.radius = 0.065
			lc.height = 0.28
			lc.material = _make_mat(skin_col, 0.7)
			lm.mesh = lc
			lm.position.y = -0.14
			l_pivot.add_child(lm)
			cnode.add_child(l_pivot)
			legs.append(l_pivot)

		_citizens_root.add_child(cnode)
		var next_wp: Vector2 = waypoints[(i + 3) % waypoints.size()]
		_citizens.append({
			"node": cnode,
			"legs": legs,
			"target": next_wp,
			"waypoints": waypoints,
			"speed": 1.65 + float(i % 4) * 0.28,
			"wait": 0.0,
			"phase": float(i) * 0.9,
		})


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


func _style_panel(bg: Color, border: Color, radius: int = 16, border_w: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb


func _style_button(btn: Button, bg: Color, border: Color, text_col: Color = Color(1.0, 0.96, 0.85), font_size: int = 22) -> void:
	btn.add_theme_stylebox_override("normal", _style_panel(bg, border, 16, 2))
	btn.add_theme_stylebox_override("hover", _style_panel(bg.lightened(0.12), border.lightened(0.1), 16, 2))
	btn.add_theme_stylebox_override("pressed", _style_panel(bg.darkened(0.14), border, 16, 2))
	btn.add_theme_stylebox_override("disabled", _style_panel(Color(0.22, 0.24, 0.28, 0.65), Color(0.45, 0.45, 0.48, 0.6), 16, 1))
	btn.add_theme_color_override("font_color", text_col)
	btn.add_theme_color_override("font_disabled_color", Color(0.70, 0.70, 0.74, 0.8))
	btn.add_theme_font_size_override("font_size", font_size)
	if _cairo_font != null:
		btn.add_theme_font_override("font", _cairo_font)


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
	_root_ctl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(_root_ctl)

	# --- TOP BAR ---
	var top_bar := HBoxContainer.new()
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_left = 20
	top_bar.offset_right = -20
	top_bar.offset_top = 24
	top_bar.offset_bottom = 96
	top_bar.add_theme_constant_override("separation", 10)
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root_ctl.add_child(top_bar)

	_btn_home = Button.new()
	_btn_home.custom_minimum_size = Vector2(128, 62)
	_style_button(_btn_home, Color(0.06, 0.16, 0.36, 0.88), Color(0.96, 0.78, 0.24))
	_btn_home.pressed.connect(func() -> void: request_navigate.emit("home"))
	top_bar.add_child(_btn_home)

	var title_pill := PanelContainer.new()
	title_pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_pill.add_theme_stylebox_override("panel", _style_panel(Color(0.06, 0.16, 0.36, 0.84), Color(0.96, 0.78, 0.24), 18, 2))
	var title_hb := HBoxContainer.new()
	title_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	title_hb.add_theme_constant_override("separation", 16)
	_lbl_title = Label.new()
	_lbl_title.add_theme_font_size_override("font_size", 24)
	_lbl_title.add_theme_color_override("font_color", Color(1.0, 0.90, 0.44))
	if _cairo_font != null:
		_lbl_title.add_theme_font_override("font", _cairo_font)
	title_hb.add_child(_lbl_title)
	title_pill.add_child(title_hb)
	top_bar.add_child(title_pill)

	_btn_time = Button.new()
	_btn_time.custom_minimum_size = Vector2(118, 62)
	_style_button(_btn_time, Color(0.10, 0.24, 0.48, 0.88), Color(0.96, 0.78, 0.24), Color(1.0, 0.94, 0.70), 20)
	_btn_time.pressed.connect(_cycle_time_of_day)
	top_bar.add_child(_btn_time)

	# Currency pills row right below top bar
	var cur_row := HBoxContainer.new()
	cur_row.set_anchors_preset(Control.PRESET_TOP_WIDE)
	cur_row.offset_left = 24
	cur_row.offset_right = -24
	cur_row.offset_top = 104
	cur_row.offset_bottom = 152
	cur_row.alignment = BoxContainer.ALIGNMENT_CENTER
	cur_row.add_theme_constant_override("separation", 14)
	cur_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root_ctl.add_child(cur_row)

	var gold_pill := PanelContainer.new()
	gold_pill.add_theme_stylebox_override("panel", _style_panel(Color(0.08, 0.16, 0.34, 0.86), Color(0.98, 0.78, 0.20), 16, 2))
	_lbl_gold = Label.new()
	_lbl_gold.add_theme_font_size_override("font_size", 22)
	_lbl_gold.add_theme_color_override("font_color", Color(1.0, 0.88, 0.30))
	if _cairo_font != null:
		_lbl_gold.add_theme_font_override("font", _cairo_font)
	gold_pill.add_child(_lbl_gold)
	cur_row.add_child(gold_pill)

	var gems_pill := PanelContainer.new()
	gems_pill.add_theme_stylebox_override("panel", _style_panel(Color(0.12, 0.10, 0.34, 0.86), Color(0.76, 0.44, 0.98), 16, 2))
	_lbl_gems = Label.new()
	_lbl_gems.add_theme_font_size_override("font_size", 22)
	_lbl_gems.add_theme_color_override("font_color", Color(0.84, 0.62, 1.0))
	if _cairo_font != null:
		_lbl_gems.add_theme_font_override("font", _cairo_font)
	gems_pill.add_child(_lbl_gems)
	cur_row.add_child(gems_pill)

	# --- VIRTUAL JOYSTICK (Explore Mode only) ---
	_joystick_root = Control.new()
	_joystick_root.name = "VirtualJoystick"
	_joystick_root.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_joystick_root.offset_left = 44
	_joystick_root.offset_top = -280
	_joystick_root.offset_right = 204
	_joystick_root.offset_bottom = -120
	_joystick_root.mouse_filter = Control.MOUSE_FILTER_STOP
	var pad := Panel.new()
	pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_theme_stylebox_override("panel", _style_panel(Color(0.06, 0.16, 0.34, 0.56), Color(0.96, 0.78, 0.24, 0.72), 80, 3))
	_joystick_root.add_child(pad)

	_joy_knob = Panel.new()
	_joy_knob.size = Vector2(64, 64)
	_joy_knob.position = Vector2(48, 48)
	_joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_joy_knob.add_theme_stylebox_override("panel", _style_panel(Color(0.98, 0.80, 0.22, 0.90), Color(1.0, 0.96, 0.76), 32, 2))
	_joystick_root.add_child(_joy_knob)
	_joystick_root.gui_input.connect(_on_joystick_gui_input)
	_root_ctl.add_child(_joystick_root)

	# --- EXPLORE ACTION BAR ---
	_explore_bar = HBoxContainer.new()
	_explore_bar.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_explore_bar.offset_left = -480
	_explore_bar.offset_right = -24
	_explore_bar.offset_top = -210
	_explore_bar.offset_bottom = -132
	_explore_bar.alignment = BoxContainer.ALIGNMENT_END
	_explore_bar.add_theme_constant_override("separation", 12)
	_root_ctl.add_child(_explore_bar)

	_btn_build = Button.new()
	_btn_build.custom_minimum_size = Vector2(146, 68)
	_style_button(_btn_build, Color(0.94, 0.68, 0.10, 0.96), Color(1.0, 0.92, 0.56), Color(0.10, 0.10, 0.14), 24)
	_btn_build.pressed.connect(func() -> void: enter_build_mode(build_type_id))
	_explore_bar.add_child(_btn_build)

	_btn_arena = Button.new()
	_btn_arena.custom_minimum_size = Vector2(142, 68)
	_style_button(_btn_arena, Color(0.08, 0.44, 0.92, 0.94), Color(0.54, 0.82, 1.0), Color.WHITE, 21)
	_btn_arena.pressed.connect(func() -> void: request_navigate.emit("arena"))
	_explore_bar.add_child(_btn_arena)

	_btn_collection = Button.new()
	_btn_collection.custom_minimum_size = Vector2(142, 68)
	_style_button(_btn_collection, Color(0.32, 0.16, 0.56, 0.94), Color(0.82, 0.56, 1.0), Color.WHITE, 20)
	_btn_collection.pressed.connect(func() -> void: request_navigate.emit("collection"))
	_explore_bar.add_child(_btn_collection)

	# --- INSPECT CARD (Inspect Mode only) ---
	_inspect_card = PanelContainer.new()
	_inspect_card.name = "InspectCard"
	_inspect_card.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_inspect_card.offset_left = 40
	_inspect_card.offset_right = -40
	_inspect_card.offset_top = -310
	_inspect_card.offset_bottom = -90
	_inspect_card.visible = false
	_inspect_card.add_theme_stylebox_override("panel", _style_panel(Color(0.05, 0.14, 0.30, 0.94), Color(0.98, 0.78, 0.22), 24, 3))
	var ic_vb := VBoxContainer.new()
	ic_vb.add_theme_constant_override("separation", 14)
	ic_vb.alignment = BoxContainer.ALIGNMENT_CENTER

	_lbl_inspect_name = Label.new()
	_lbl_inspect_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_inspect_name.add_theme_font_size_override("font_size", 32)
	_lbl_inspect_name.add_theme_color_override("font_color", Color(1.0, 0.90, 0.42))
	if _cairo_font != null:
		_lbl_inspect_name.add_theme_font_override("font", _cairo_font)
	ic_vb.add_child(_lbl_inspect_name)

	_lbl_inspect_level = Label.new()
	_lbl_inspect_level.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_inspect_level.add_theme_font_size_override("font_size", 24)
	_lbl_inspect_level.add_theme_color_override("font_color", Color(0.84, 0.92, 1.0))
	if _cairo_font != null:
		_lbl_inspect_level.add_theme_font_override("font", _cairo_font)
	ic_vb.add_child(_lbl_inspect_level)

	var ic_btns := HBoxContainer.new()
	ic_btns.alignment = BoxContainer.ALIGNMENT_CENTER
	ic_btns.add_theme_constant_override("separation", 14)

	_btn_inspect_upgrade = Button.new()
	_btn_inspect_upgrade.custom_minimum_size = Vector2(210, 68)
	_style_button(_btn_inspect_upgrade, Color(0.10, 0.64, 0.36), Color(0.54, 0.98, 0.70), Color.WHITE, 22)
	_btn_inspect_upgrade.pressed.connect(func() -> void: upgrade_inspected_building())
	ic_btns.add_child(_btn_inspect_upgrade)

	_btn_inspect_move = Button.new()
	_btn_inspect_move.custom_minimum_size = Vector2(160, 68)
	_style_button(_btn_inspect_move, Color(0.12, 0.40, 0.84), Color(0.58, 0.84, 1.0), Color.WHITE, 22)
	_btn_inspect_move.pressed.connect(_start_moving_inspected)
	ic_btns.add_child(_btn_inspect_move)

	_btn_inspect_back = Button.new()
	_btn_inspect_back.custom_minimum_size = Vector2(180, 68)
	_style_button(_btn_inspect_back, Color(0.32, 0.20, 0.16), Color(0.96, 0.72, 0.34), Color(1.0, 0.94, 0.84), 22)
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
	_build_bar.offset_top = -350
	_build_bar.offset_bottom = -36
	_build_bar.visible = false
	_build_bar.add_theme_stylebox_override("panel", _style_panel(Color(0.05, 0.13, 0.28, 0.94), Color(0.98, 0.78, 0.22), 24, 3))

	var bb_vb := VBoxContainer.new()
	bb_vb.add_theme_constant_override("separation", 12)

	_lbl_build_status = Label.new()
	_lbl_build_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_build_status.add_theme_font_size_override("font_size", 24)
	if _cairo_font != null:
		_lbl_build_status.add_theme_font_override("font", _cairo_font)
	bb_vb.add_child(_lbl_build_status)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 140)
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
	_btn_build_rotate.custom_minimum_size = Vector2(180, 68)
	_style_button(_btn_build_rotate, Color(0.12, 0.36, 0.78), Color(0.56, 0.82, 1.0), Color.WHITE, 22)
	_btn_build_rotate.pressed.connect(func() -> void: rotate_build_preview(PI / 4.0))
	bb_btns.add_child(_btn_build_rotate)

	_btn_build_confirm = Button.new()
	_btn_build_confirm.custom_minimum_size = Vector2(190, 68)
	_style_button(_btn_build_confirm, Color(0.10, 0.68, 0.34), Color(0.58, 1.0, 0.72), Color.WHITE, 24)
	_btn_build_confirm.pressed.connect(func() -> void: confirm_build_preview())
	bb_btns.add_child(_btn_build_confirm)

	_btn_build_cancel = Button.new()
	_btn_build_cancel.custom_minimum_size = Vector2(160, 68)
	_style_button(_btn_build_cancel, Color(0.68, 0.16, 0.22), Color(1.0, 0.56, 0.60), Color.WHITE, 22)
	_btn_build_cancel.pressed.connect(cancel_build_mode)
	bb_btns.add_child(_btn_build_cancel)

	bb_vb.add_child(bb_btns)
	_build_bar.add_child(bb_vb)
	_root_ctl.add_child(_build_bar)


func _populate_build_cards() -> void:
	for c: Node in _build_cards_box.get_children():
		c.queue_free()
	_build_card_buttons.clear()

	var buildable: Array[String] = schema.get_buildable_types()
	for tid: String in buildable:
		var spec: Dictionary = schema.get_spec(tid)
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(180, 124)
		var cost_info: Dictionary = schema.get_build_cost(tid)
		var is_ar_c: bool = (_loc() != null and bool(_loc().call("is_rtl")))
		var c_sym: String = ("جوهرة" if is_ar_c else "Gems") if str(cost_info["currency"]) in ["gems", "diamonds"] else ("ذهب" if is_ar_c else "Gold")
		var b_name: String = _tr_text(str(spec.get("nameKey", tid)))
		btn.text = "%s\n%d %s" % [b_name, int(cost_info["cost"]), c_sym]
		var tex: Texture2D = _resolve_icon_tex(str(spec.get("icon", "")))
		if tex != null:
			btn.icon = tex
			btn.expand_icon = true
			btn.add_theme_constant_override("icon_max_width", 42)
		var is_sel: bool = (tid == build_type_id)
		_style_button(
			btn,
			Color(0.18, 0.38, 0.72, 0.96) if is_sel else Color(0.08, 0.20, 0.42, 0.90),
			Color(1.0, 0.84, 0.22) if is_sel else Color(0.45, 0.62, 0.88, 0.65),
			Color(1.0, 0.95, 0.80),
			18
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
			Color(0.18, 0.38, 0.72, 0.96) if is_sel else Color(0.08, 0.20, 0.42, 0.90),
			Color(1.0, 0.84, 0.22) if is_sel else Color(0.45, 0.62, 0.88, 0.65),
			Color(1.0, 0.95, 0.80),
			18
		)


func _refresh_hud() -> void:
	if _lbl_title == null:
		return
	var loc: Node = _loc()
	if loc != null and bool(loc.call("is_rtl")):
		_root_ctl.layout_direction = Control.LAYOUT_DIRECTION_RTL
	else:
		_root_ctl.layout_direction = Control.LAYOUT_DIRECTION_LTR

	_lbl_title.text = _tr_text("kingdom_title")
	_btn_home.text = _tr_text("back_home")
	_btn_build.text = _tr_text("city_build")
	var is_ar: bool = (loc != null and bool(loc.call("is_rtl")))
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
	_lbl_gold.text = "%d" % g_val
	_lbl_gems.text = "%d" % d_val

	# Mode visibility invariants (joystick MUST hide during inspect & build!)
	_joystick_root.visible = (active_mode == "explore")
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


func _on_gamestate_changed() -> void:
	_refresh_hud()


func _on_language_changed(_lang: String) -> void:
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
		_sun.light_energy = 0.78
		_sun.rotation_degrees = Vector3(-16.0, 62.0, 0.0)
		_fill_light.light_color = Color(0.68, 0.52, 0.86)
		_fill_light.light_energy = 0.20
		_fill_light.rotation_degrees = Vector3(-28.0, -120.0, 0.0)
		env.ambient_light_color = Color(0.82, 0.58, 0.44)
		env.ambient_light_energy = 0.24
		env.fog_light_color = Color(0.88, 0.56, 0.34)
		lantern_emit = 2.4
		lantern_energy = 1.4
		_water_mat_fountain.emission_energy_multiplier = 0.35
		_water_mat_nile.emission_energy_multiplier = 0.20
	elif mode == "night":
		_sky_mat.sky_top_color = Color(0.03, 0.06, 0.18)
		_sky_mat.sky_horizon_color = Color(0.11, 0.20, 0.42)
		_sky_mat.ground_horizon_color = Color(0.08, 0.12, 0.24)
		_sky_mat.ground_bottom_color = Color(0.04, 0.06, 0.12)
		_sun.light_color = Color(0.62, 0.78, 1.0)
		_sun.light_energy = 0.42
		_sun.rotation_degrees = Vector3(-52.0, -35.0, 0.0)
		_fill_light.light_color = Color(0.32, 0.42, 0.78)
		_fill_light.light_energy = 0.16
		_fill_light.rotation_degrees = Vector3(-20.0, 145.0, 0.0)
		env.ambient_light_color = Color(0.28, 0.38, 0.62)
		env.ambient_light_energy = 0.18
		env.fog_light_color = Color(0.10, 0.16, 0.32)
		lantern_emit = 3.8
		lantern_energy = 2.6
		_water_mat_fountain.emission_energy_multiplier = 0.55
		_water_mat_nile.emission_energy_multiplier = 0.28
	else:
		# Rich sunlit Egyptian day with crisp shadow contrast
		_sky_mat.sky_top_color = Color(0.14, 0.50, 0.96)
		_sky_mat.sky_horizon_color = Color(0.56, 0.82, 1.0)
		_sky_mat.ground_horizon_color = Color(0.86, 0.76, 0.56)
		_sky_mat.ground_bottom_color = Color(0.74, 0.60, 0.38)
		_sun.light_color = Color(1.0, 0.95, 0.84)
		_sun.light_energy = 0.84
		_sun.rotation_degrees = Vector3(-44.0, 28.0, 0.0)
		_fill_light.light_color = Color(0.62, 0.84, 1.0)
		_fill_light.light_energy = 0.18
		_fill_light.rotation_degrees = Vector3(-22.0, -142.0, 0.0)
		env.ambient_light_color = Color(0.74, 0.80, 0.88)
		env.ambient_light_energy = 0.24
		env.fog_light_color = Color(0.68, 0.84, 0.98)
		lantern_emit = 0.20
		lantern_energy = 0.0
		_water_mat_fountain.emission_energy_multiplier = 0.18
		_water_mat_nile.emission_energy_multiplier = 0.12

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
	_update_player(delta)
	_update_citizens(delta)
	_update_camera_smooth(delta)


func _update_environment_animations(delta: float) -> void:
	# Animate shimmering water UVs
	if _water_mat_nile != null:
		_water_mat_nile.uv1_offset.y += delta * 0.08
	if _fountain_jet != null:
		var jet_s: float = 0.92 + sin(_elapsed * 5.2) * 0.12
		_fountain_jet.scale = Vector3(1.0, jet_s, 1.0)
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

		# Cheerful bobbing walk cycle
		_player_walk_phase += delta * 11.5 * maxf(0.5, inp.length())
		_player_visual.position.y = absf(sin(_player_walk_phase)) * 0.10
		if _player_legs.size() == 4:
			var swing: float = sin(_player_walk_phase) * 0.52
			_player_legs[0].rotation.x = swing
			_player_legs[1].rotation.x = -swing
			_player_legs[2].rotation.x = -swing * 0.65
			_player_legs[3].rotation.x = swing * 0.65
		if _player_cape != null:
			_player_cape.rotation.x = 0.24 + absf(sin(_player_walk_phase)) * 0.16
		if _player_tail != null:
			_player_tail.rotation.y = sin(_player_walk_phase * 0.8) * 0.35
		_player_moved_dirty = true
		_player_save_timer = 1.2
	else:
		_player_visual.position.y = lerpf(_player_visual.position.y, 0.0, clampf(delta * 10.0, 0.0, 1.0))
		for leg: Node3D in _player_legs:
			leg.rotation.x = lerpf(leg.rotation.x, 0.0, clampf(delta * 10.0, 0.0, 1.0))
		if _player_cape != null:
			_player_cape.rotation.x = lerpf(_player_cape.rotation.x, 0.08 + sin(_elapsed * 1.8) * 0.04, clampf(delta * 6.0, 0.0, 1.0))
		if _player_tail != null:
			_player_tail.rotation.y = sin(_elapsed * 2.2) * 0.16
		if _player_moved_dirty:
			_player_save_timer -= delta
			if _player_save_timer <= 0.0:
				_player_moved_dirty = false
				_save_city_state()


func _update_citizens(delta: float) -> void:
	for entry: Dictionary in _citizens:
		var node: Node3D = entry["node"] as Node3D
		var legs: Array = entry["legs"] as Array
		var wait_t: float = float(entry["wait"])
		if wait_t > 0.0:
			entry["wait"] = wait_t - delta
			node.position.y = lerpf(node.position.y, 0.0, clampf(delta * 8.0, 0.0, 1.0))
			continue
		var tgt: Vector2 = entry["target"] as Vector2
		var cur := Vector2(node.position.x, node.position.z)
		var to_t: Vector2 = tgt - cur
		var dist: float = to_t.length()
		if dist < 0.75:
			var wps: Array = entry["waypoints"] as Array
			var next_idx: int = (int(floor(_elapsed * 3.0 + float(entry["phase"]) * 7.0)) + randi()) % wps.size()
			entry["target"] = wps[next_idx]
			entry["wait"] = 0.6 + float(next_idx % 3) * 0.55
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
		var ph: float = float(entry["phase"]) + delta * 8.0
		entry["phase"] = ph
		node.position.y = absf(sin(ph)) * 0.055
		if legs.size() == 2:
			var sw: float = sin(ph) * 0.45
			(legs[0] as Node3D).rotation.x = sw
			(legs[1] as Node3D).rotation.x = -sw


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
