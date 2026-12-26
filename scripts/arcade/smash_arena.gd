class_name SmashArena
extends Node3D
## EGYSMASH — Official Godot 4.8 + JoltPhysics AAA Smash Arena Controller.
## Textured Royal Crimson-Gold Cannonball & trail, snappy ballistic cannon feel,
## real per-submesh Blender GLB materials, all 6 Egyptian 3D pedestal tables,
## 4 interactive circular boosters, and clean commercial HUD with golden "أحسنت!" victory banner.

signal request_exit_home()

enum GameplayState {
	READY,
	AIMING,
	FIRING,
	SIMULATING,
	RESOLVING,
	VICTORY,
	DEFEAT,
	PAUSED,
}

const GRAVITY := -19.0
const CANNON_POS := Vector3(0.0, -1.52, 5.95)
const CAM_POS := Vector3(0.0, 2.55, 12.7)
const CAM_LOOK := Vector3(0.0, 1.15, 0.0)
const CANNON_SCALE := 0.72
const PITCH_LOCAL_Y := 0.65
const MUZZLE_LOCAL_LEN := 1.48
const FIRE_COOLDOWN := 0.18
const BASE_BALL_RADIUS := 0.215
const RESOLVING_TIMEOUT_SEC := 4.5
const SETTLE_STABLE_SEC := 0.28
const MAX_CHAIN_GENERATION := 8
const CHAIN_BLAST_DELAY_SEC := 0.13

const COLOR_MAP := {
	"red": Color(0.902, 0.169, 0.220),
	"orange": Color(0.969, 0.471, 0.125),
	"yellow": Color(1.0, 0.769, 0.0),
	"green": Color(0.133, 0.722, 0.290),
	"blue": Color(0.133, 0.471, 0.902),
	"sky": Color(0.259, 0.737, 0.910),
	"purple": Color(0.525, 0.259, 0.851),
	"pink": Color(0.922, 0.353, 0.612),
	"wood": Color(0.831, 0.518, 0.212),
}

const COLOR_DARK := {
	"red": Color(0.659, 0.086, 0.133),
	"orange": Color(0.741, 0.298, 0.031),
	"yellow": Color(0.788, 0.510, 0.0),
	"green": Color(0.063, 0.478, 0.173),
	"blue": Color(0.063, 0.278, 0.651),
	"sky": Color(0.102, 0.510, 0.710),
	"purple": Color(0.333, 0.106, 0.620),
	"pink": Color(0.690, 0.157, 0.420),
	"wood": Color(0.549, 0.302, 0.094),
}

# Deeper jewel-candy core colors so ACES sunlight keeps J1 glass jars vividly saturated
const JAR_CORE_MAP := {
	"red": Color(0.851, 0.059, 0.141),
	"orange": Color(0.949, 0.345, 0.0),
	"yellow": Color(0.961, 0.616, 0.0),
	"green": Color(0.039, 0.651, 0.220),
	"blue": Color(0.039, 0.361, 0.902),
	"sky": Color(0.024, 0.612, 0.910),
	"purple": Color(0.420, 0.078, 0.859),
	"pink": Color(0.902, 0.110, 0.463),
}

const ENV_BG_MAP := {
	"oasis": "res://assets/arcade/bg_oasis.jpg",
	"lagoon": "res://assets/arcade/bg_lagoon.jpg",
	"beach": "res://assets/arcade/bg_beach.jpg",
	"waterfall": "res://assets/arcade/bg_waterfall.jpg",
	"alpine": "res://assets/arcade/bg_alpine.jpg",
}

const PIECE_GLB_MAP := {
	"can": "res://assets/arcade/arcade_can.glb",
	"coneCan": "res://assets/arcade/arcade_cone_can.glb",
	"colorBox": "res://assets/arcade/arcade_color_box.glb",
	"woodBox": "res://assets/arcade/arcade_wood_box_w1.glb",
	"woodBoxW3": "res://assets/arcade/arcade_wood_box_w3.glb",
	"jarRound": "res://assets/arcade/arcade_jar_round.glb",
	"jarTall": "res://assets/arcade/arcade_jar_tall.glb",
	"jarWide": "res://assets/arcade/arcade_jar_wide.glb",
	"jamJar": "res://assets/arcade/arcade_jar_classic.glb",
	"woodBeam": "res://assets/arcade/arcade_beam_wood.glb",
	"colorBeam": "res://assets/arcade/arcade_beam.glb",
	"waveBlock": "res://assets/arcade/arcade_wave_block.glb",
	"tntBarrel": "res://assets/arcade/prop_tnt_barrel.glb",
	"goldTarget": "res://assets/arcade/prop_gold_relic.glb",
}

const TABLE_GLB_MAP := {
	"t1": "res://assets/arcade/tbl_t1_marble_lotus.glb",
	"t2": "res://assets/arcade/tbl_t2_temple_twin.glb",
	"t3": "res://assets/arcade/tbl_t3_oasis_tier2.glb",
	"t4": "res://assets/arcade/tbl_t4_wood_brass.glb",
	"t5": "res://assets/arcade/tbl_t5_crystal_ice.glb",
	"t6": "res://assets/arcade/tbl_t6_pyramid_3tier.glb",
}

const JAR_NATIVE_DIMS := {
	"jamJar": Vector2(0.84, 1.00),
	"jarTall": Vector2(0.72, 1.96),
	"jarWide": Vector2(1.24, 0.96),
	"jarRound": Vector2(1.04, 1.00),
}

const VfxSpawnerScript := preload("res://scripts/arcade/vfx_spawner.gd")
const UiTheme := preload("res://scripts/ui/ui_theme.gd")
const MaterialLib := preload("res://scripts/rendering/material_library.gd")

var registry: TargetRegistry = TargetRegistry.new()
var state: GameplayState = GameplayState.READY
var _state_before_pause: GameplayState = GameplayState.READY
var _resolving_elapsed: float = 0.0
var _settle_stable_elapsed: float = 0.0
var _pending_chain_blasts: Array[Dictionary] = []
var _last_quality_profile: String = ""
var current_level_id: int = 1
var current_level_data: Dictionary = {}
var current_run_id: String = ""
var balls_left: int = 24
var shots_fired: int = 0
var active_projectiles: int = 0
var fire_timer: float = 0.0
var elapsed_level_time: float = 0.0
var aim_world_target: Vector3 = Vector3(0.0, 1.15, 0.0)
var is_pointer_down: bool = false
var _recoil_offset: float = 0.0
var _shake_amp: float = 0.0
var _defeat_delay_timer: float = 0.0
var _muzzle_flash_timer: float = 0.0
var _last_yaw: float = 0.0
var _last_pitch: float = 0.22

var _booster_counts: Dictionary = {
	"bomb": 5,
	"rocket": 5,
	"triple": 5,
	"mega": 5,
}
var _armed_booster: String = ""

var _camera: Camera3D
var _world_env: WorldEnvironment
var _sun: DirectionalLight3D
var _backdrop_mesh: MeshInstance3D
var _cannon_pivot: Node3D
var _cannon_yaw_node: Node3D
var _cannon_pitch_node: Node3D
var _cannon_barrel: Node3D
var _muzzle_flash: MeshInstance3D
var _muzzle_flash_mat: StandardMaterial3D
var _traj_dots: Array[MeshInstance3D] = []
var _traj_dot_mat: StandardMaterial3D
var _reticle_ring: Node3D
var _reticle_mat: StandardMaterial3D
var _level_root: Node3D
var _projectiles_root: Node3D
var _vfx_root: Node3D
var _vfx_spawner: Node3D = null
var _moving_bodies: Array[Dictionary] = [] # { body, base_pos, prev_pos, velocity, axis, amp, speed, phase, is_surface, half_w, half_d, top_offset_y }
var _active_pieces: Array[DestructiblePiece] = []
var _glb_cache: Dictionary = {}
var _tex_cache: Dictionary = {}
var _mat_cache: Dictionary = {}

# HUD Controls
var _hud_layer: CanvasLayer
var _hud_root: Control
var _lbl_level: Label
var _lbl_targets: Label
var _lbl_gold: Label
var _lbl_balls_title: Label
var _lbl_balls: Label
var _lbl_hint: Label
var _btn_lang: Button
var _btn_restart: Button
var _btn_prev_level: Button
var _btn_next_level: Button
var _btn_close_drawer: Button
var _btn_settings: Button
var _pause_backdrop: ColorRect
var _pause_center: CenterContainer
var _settings_drawer: PanelContainer
var _lbl_pause_title: Label
var _btn_pause_sound: Button
var _btn_pause_quality: Button
var _btn_pause_home: Button
var _booster_buttons: Dictionary = {} # id -> { btn, count_lbl, style_normal, style_armed }
var _overlay_panel: PanelContainer
var _victory_banner: TextureRect
var _victory_stars_hbox: HBoxContainer
var _victory_star_icons: Array[TextureRect] = []
var _lbl_overlay_title: Label
var _lbl_overlay_sub: Label
var _btn_overlay_action: Button
var _overlay_secondary_row: HBoxContainer
var _btn_overlay_retry: Button
var _btn_overlay_home: Button


func _gs() -> Node:
	return get_node_or_null("/root/GameState")


func _loc() -> Node:
	return get_node_or_null("/root/Localization")


func _sfx() -> Node:
	return get_node_or_null("/root/AudioSfx")


func _is_rtl() -> bool:
	var loc := _loc()
	if loc != null and loc.has_method("is_rtl"):
		return bool(loc.call("is_rtl"))
	var gs := _gs()
	return str(gs.get("language")) != "en" if gs != null else true


func _play_sfx(sfx_name: String) -> void:
	var sfx := _sfx()
	if sfx != null and sfx.has_method("play"):
		sfx.call("play", sfx_name)


func _tr_text(key: String) -> String:
	var loc := _loc()
	if loc != null:
		return str(loc.call("tr_key", key))
	return key


func _get_tex(path: String) -> Texture2D:
	if path.is_empty():
		return null
	if _tex_cache.has(path):
		return _tex_cache[path] as Texture2D
	if ResourceLoader.exists(path):
		var tex := ResourceLoader.load(path) as Texture2D
		_tex_cache[path] = tex
		return tex
	return null


func _get_mat(key: String, factory: Callable) -> StandardMaterial3D:
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D
	var mat: StandardMaterial3D = factory.call() as StandardMaterial3D
	_mat_cache[key] = mat
	return mat


var initial_level_id: int = 0


func _ready() -> void:
	_setup_scene_nodes()
	_build_hud()
	var loc := _loc()
	if loc != null and loc.has_signal("language_changed"):
		loc.connect("language_changed", _on_language_changed)
	var gs := _gs()
	if gs != null and gs.has_signal("state_changed"):
		gs.connect("state_changed", _on_game_state_changed)
	var vp := get_viewport()
	if vp != null:
		vp.size_changed.connect(_on_viewport_resized)
	_on_viewport_resized()
	_apply_quality_profile(true)
	var start_lv := initial_level_id if initial_level_id > 0 else (int(gs.get("current_level")) if gs != null else 1)
	load_level(start_lv)


func _exit_tree() -> void:
	_set_simulation_nodes_paused(false)
	_set_physics_space_active(true)
	var gs := _gs()
	if gs != null and gs.has_method("flush_pending_save"):
		gs.call("flush_pending_save")


func _set_simulation_nodes_paused(paused: bool) -> void:
	var mode := Node.PROCESS_MODE_DISABLED if paused else Node.PROCESS_MODE_INHERIT
	if _level_root != null:
		_level_root.process_mode = mode
	if _projectiles_root != null:
		_projectiles_root.process_mode = mode
	if _vfx_root != null:
		_vfx_root.process_mode = mode


func _set_physics_space_active(active: bool) -> void:
	var w3d := get_world_3d()
	if w3d != null and w3d.space.is_valid():
		PhysicsServer3D.space_set_active(w3d.space, active)


func _on_game_state_changed() -> void:
	_apply_quality_profile(false)
	_refresh_hud()


func _get_quality_profile() -> String:
	var gs := _gs()
	if gs != null and gs.has_method("get_quality_profile"):
		var p := str(gs.call("get_quality_profile")).to_lower()
		if p in ["performance", "balanced", "quality"]:
			return p
	return "balanced"


func _is_reduce_motion() -> bool:
	var gs := _gs()
	if gs != null and gs.has_method("get_reduce_motion"):
		return bool(gs.call("get_reduce_motion"))
	return false


func _apply_quality_profile(force: bool = false) -> void:
	var profile := _get_quality_profile()
	if not force and profile == _last_quality_profile:
		return
	_last_quality_profile = profile
	var is_compat := OS.has_feature("web") or RenderingServer.get_current_rendering_method() == "gl_compatibility"
	var vp := get_viewport()

	MaterialLib.apply_quality_profile(profile)

	if _world_env != null and _world_env.environment != null:
		var env := _world_env.environment
		env.tonemap_mode = Environment.TONE_MAPPER_ACES
		env.tonemap_exposure = 0.82
		env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED if (is_compat or profile == "performance") else Environment.REFLECTION_SOURCE_SKY

	if _sun != null:
		_sun.directional_shadow_max_distance = 28.0
		_sun.shadow_bias = 0.03
		_sun.shadow_normal_bias = 1.2
		_sun.directional_shadow_fade_start = 0.82

	if profile == "performance":
		if _sun != null:
			_sun.shadow_enabled = false
		if vp != null:
			vp.msaa_3d = Viewport.MSAA_DISABLED
			vp.scaling_3d_scale = 0.85
	elif profile == "quality":
		if _sun != null:
			_sun.shadow_enabled = true
			_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if is_compat else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
			_sun.shadow_blur = 1.8
		if vp != null:
			vp.msaa_3d = Viewport.MSAA_2X
			vp.scaling_3d_scale = 1.0
	else:
		if _sun != null:
			_sun.shadow_enabled = true
			_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
			_sun.shadow_blur = 1.5
		if vp != null:
			vp.msaa_3d = Viewport.MSAA_DISABLED if is_compat else Viewport.MSAA_2X
			vp.scaling_3d_scale = 1.0


func get_gameplay_state() -> int:
	return int(state)


func get_gameplay_state_name() -> String:
	match state:
		GameplayState.READY:
			return "READY"
		GameplayState.AIMING:
			return "AIMING"
		GameplayState.FIRING:
			return "FIRING"
		GameplayState.SIMULATING:
			return "SIMULATING"
		GameplayState.RESOLVING:
			return "RESOLVING"
		GameplayState.VICTORY:
			return "VICTORY"
		GameplayState.DEFEAT:
			return "DEFEAT"
		GameplayState.PAUSED:
			return "PAUSED"
	return "UNKNOWN"


func set_paused(paused: bool) -> void:
	if paused:
		if state in [GameplayState.VICTORY, GameplayState.DEFEAT, GameplayState.PAUSED]:
			return
		_state_before_pause = state
		state = GameplayState.PAUSED
		is_pointer_down = false
		_hide_trajectory()
		_set_simulation_nodes_paused(true)
		_set_physics_space_active(false)
		var gs := _gs()
		if gs != null and gs.has_method("flush_pending_save"):
			gs.call("flush_pending_save")
		if _pause_backdrop != null:
			_pause_backdrop.visible = true
		if _pause_center != null:
			_pause_center.visible = true
		if _settings_drawer != null:
			_settings_drawer.visible = true
		if _lbl_hint != null:
			_lbl_hint.visible = false
		_refresh_hud()
	else:
		if state != GameplayState.PAUSED:
			return
		_set_physics_space_active(true)
		_set_simulation_nodes_paused(false)
		state = _state_before_pause
		if _pause_backdrop != null:
			_pause_backdrop.visible = false
		if _pause_center != null:
			_pause_center.visible = false
		if _settings_drawer != null:
			_settings_drawer.visible = false
		_refresh_hud()


func is_paused() -> bool:
	return state == GameplayState.PAUSED


func get_pending_chain_count() -> int:
	return _pending_chain_blasts.size()


func get_resolving_diagnostics() -> Dictionary:
	return {
		"state": get_gameplay_state_name(),
		"level_id": current_level_id,
		"remaining_targets": registry.get_remaining_count(),
		"balls_left": balls_left,
		"active_projectiles": active_projectiles,
		"pending_chains": _pending_chain_blasts.size(),
		"registry_pending_events": registry.get_pending_events_count(),
		"critical_vfx": _has_active_critical_vfx(),
		"moving_pieces": _get_moving_piece_diagnostics(),
		"resolving_elapsed": _resolving_elapsed,
		"settle_stable_elapsed": _settle_stable_elapsed,
	}


func force_expire_all_projectiles() -> void:
	if _projectiles_root == null:
		active_projectiles = 0
		return
	var children := _projectiles_root.get_children().duplicate()
	for child in children:
		if is_instance_valid(child):
			if child.has_method("force_expire"):
				child.call("force_expire")
			else:
				child.queue_free()
	active_projectiles = 0


func _on_viewport_resized() -> void:
	if _camera == null or get_viewport() == null:
		return
	var sz := get_viewport().get_visible_rect().size
	if sz.x <= 0.0 or sz.y <= 0.0:
		return
	var aspect := sz.x / sz.y
	var narrow_boost := maxf(0.0, 0.56 - aspect) * 32.0
	_camera.fov = minf(58.0, 42.0 + narrow_boost)


func _setup_scene_nodes() -> void:
	# 1. Camera matching verified Arcade framing
	_camera = Camera3D.new()
	_camera.fov = 44.0
	_camera.near = 0.1
	_camera.far = 120.0
	add_child(_camera)
	_camera.global_position = CAM_POS
	_camera.look_at(CAM_LOOK, Vector3.UP)
	_camera.make_current()

	# 2. Bright gl_compatibility & Vulkan balanced Egyptian Lighting
	_world_env = WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.14, 0.52, 0.96)
	sky_mat.sky_horizon_color = Color(0.62, 0.85, 1.0)
	sky_mat.ground_bottom_color = Color(0.86, 0.72, 0.48)
	sky_mat.ground_horizon_color = Color(0.95, 0.88, 0.70)
	sky.sky_material = sky_mat
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.84, 0.90, 0.98)
	env.ambient_light_energy = 0.36
	var is_compat := OS.has_feature("web") or RenderingServer.get_current_rendering_method() == "gl_compatibility"
	var init_profile := _get_quality_profile()
	MaterialLib.apply_quality_profile(init_profile)
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED if (is_compat or init_profile == "performance") else Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.82
	_world_env.environment = env
	add_child(_world_env)

	_sun = DirectionalLight3D.new()
	_sun.light_color = Color(1.0, 0.95, 0.85)
	_sun.light_energy = 1.05
	_sun.shadow_enabled = init_profile != "performance"
	_sun.directional_shadow_max_distance = 28.0
	_sun.shadow_bias = 0.03
	_sun.shadow_normal_bias = 1.2
	_sun.directional_shadow_fade_start = 0.82
	_sun.directional_shadow_mode = (DirectionalLight3D.SHADOW_ORTHOGONAL if is_compat else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS) if init_profile == "quality" else DirectionalLight3D.SHADOW_ORTHOGONAL
	_sun.shadow_blur = 1.8 if init_profile == "quality" else 1.5
	_sun.rotation_degrees = Vector3(-42.0, 28.0, 0.0)
	add_child(_sun)

	var fill := DirectionalLight3D.new()
	fill.light_color = Color(0.68, 0.86, 1.0)
	fill.light_energy = 0.28
	fill.rotation_degrees = Vector3(-18.0, -140.0, 0.0)
	add_child(fill)

	# 3. Backdrop plane displaying our oasis/lagoon/beach/waterfall/alpine backgrounds
	_backdrop_mesh = MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(28.0, 46.0)
	_backdrop_mesh.mesh = qm
	_backdrop_mesh.position = Vector3(0.0, 2.8, -14.0)
	add_child(_backdrop_mesh)

	# 4. Containers
	_level_root = Node3D.new()
	_level_root.name = "LevelRoot"
	add_child(_level_root)

	_projectiles_root = Node3D.new()
	_projectiles_root.name = "ProjectilesRoot"
	add_child(_projectiles_root)

	_vfx_root = Node3D.new()
	_vfx_root.name = "VfxRoot"
	add_child(_vfx_root)
	_vfx_spawner = VfxSpawnerScript.new() as Node3D
	_vfx_root.add_child(_vfx_spawner)

	# 5. Royal Cannon (Blender GLB with glossy red/blue/gold submesh materials & articulated joints)
	_cannon_pivot = Node3D.new()
	_cannon_pivot.position = CANNON_POS
	_cannon_pivot.scale = Vector3.ONE * CANNON_SCALE
	add_child(_cannon_pivot)

	var cannon_ao := MaterialLib.create_contact_ao_mesh(1.35, 1.35, 0.85)
	cannon_ao.position = Vector3(0.0, 0.01, 0.0)
	_cannon_pivot.add_child(cannon_ao)

	var cannon_glb := _instantiate_glb("res://assets/arcade/arcade_cannon.glb")
	if cannon_glb != null:
		cannon_glb.rotation_degrees.y = 180.0
		_apply_cannon_materials(cannon_glb)
		_cannon_pivot.add_child(cannon_glb)
		_cannon_yaw_node = cannon_glb.find_child("Cannon_Yaw", true, false) as Node3D
		_cannon_pitch_node = cannon_glb.find_child("Cannon_Pitch", true, false) as Node3D
		_cannon_barrel = cannon_glb.find_child("Cannon_Barrel", true, false) as Node3D
		if _cannon_pitch_node != null:
			_cannon_pitch_node.rotation.x = -_last_pitch
	else:
		_cannon_yaw_node = _cannon_pivot
		_cannon_barrel = Node3D.new()
		_cannon_pivot.add_child(_cannon_barrel)
		var cyl := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.24
		cm.bottom_radius = 0.34
		cm.height = 1.35
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.85, 0.11, 0.16)
		mat.metallic = 0.16
		mat.roughness = 0.20
		cm.material = mat
		cyl.mesh = cm
		cyl.rotation_degrees.x = 90.0
		cyl.position.z = -0.35
		_cannon_barrel.add_child(cyl)

	# Golden muzzle-flash burst sphere at barrel tip
	_muzzle_flash = MeshInstance3D.new()
	var msm := SphereMesh.new()
	msm.radius = 0.44
	msm.height = 0.88
	msm.radial_segments = 14
	msm.rings = 10
	_muzzle_flash_mat = StandardMaterial3D.new()
	_muzzle_flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_muzzle_flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_muzzle_flash_mat.albedo_color = Color(1.0, 0.94, 0.62, 0.92)
	msm.material = _muzzle_flash_mat
	_muzzle_flash.mesh = msm
	_muzzle_flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_muzzle_flash.visible = false
	add_child(_muzzle_flash)

	# 6. 16-dot Ballistic Trajectory Preview + Reticle Ring
	_traj_dot_mat = StandardMaterial3D.new()
	_traj_dot_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_traj_dot_mat.albedo_color = Color(1.0, 0.92, 0.46)
	for i in range(16):
		var dot := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = lerpf(0.078, 0.040, float(i) / 15.0)
		sm.height = sm.radius * 2.0
		sm.radial_segments = 10
		sm.rings = 6
		sm.material = _traj_dot_mat
		dot.mesh = sm
		dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		dot.visible = false
		add_child(dot)
		_traj_dots.append(dot)

	_reticle_ring = Node3D.new()
	var reticle_mesh := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.21
	tm.outer_radius = 0.29
	_reticle_mat = StandardMaterial3D.new()
	_reticle_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_reticle_mat.albedo_color = Color(1.0, 0.86, 0.20)
	tm.material = _reticle_mat
	reticle_mesh.mesh = tm
	reticle_mesh.rotation_degrees.x = 90.0
	reticle_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_reticle_ring.add_child(reticle_mesh)
	_reticle_ring.visible = false
	add_child(_reticle_ring)


func _build_hud() -> void:
	_hud_layer = CanvasLayer.new()
	add_child(_hud_layer)

	var root_ctl := Control.new()
	_hud_root = root_ctl
	root_ctl.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_ctl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctl.theme = UiTheme.build_app_theme(_is_rtl())
	_hud_layer.add_child(root_ctl)

	# --- TOP BAR (Clean Calm Commercial Mobile Layout) ---
	# Left: Circular Pause Button (freezes JoltPhysics via set_paused(true))
	_btn_settings = Button.new()
	_btn_settings.name = "BtnPause"
	_btn_settings.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_btn_settings.offset_left = 26.0
	_btn_settings.offset_top = 34.0
	_btn_settings.offset_right = 112.0
	_btn_settings.offset_bottom = 120.0
	var pause_sb := StyleBoxFlat.new()
	pause_sb.bg_color = UiTheme.ROYAL_BLUE_DARK
	pause_sb.border_color = UiTheme.GOLD_BRIGHT
	pause_sb.set_border_width_all(2)
	pause_sb.border_width_bottom = 5
	pause_sb.set_corner_radius_all(43)
	pause_sb.shadow_color = Color(0.03, 0.08, 0.22, 0.36)
	pause_sb.shadow_size = 5
	pause_sb.shadow_offset = Vector2(0, 3)
	_btn_settings.add_theme_stylebox_override("normal", pause_sb)
	var pause_h := pause_sb.duplicate() as StyleBoxFlat
	pause_h.bg_color = UiTheme.ROYAL_BLUE
	_btn_settings.add_theme_stylebox_override("hover", pause_h)
	_btn_settings.add_theme_stylebox_override("pressed", pause_sb)
	_btn_settings.add_theme_stylebox_override("focus", pause_sb)
	_btn_settings.text = "||"
	UiTheme.apply_text_style(_btn_settings, "numeric", false, UiTheme.TEXT_WHITE)
	_btn_settings.pressed.connect(func():
		_play_sfx("ui_click")
		set_paused(not is_paused())
	)
	root_ctl.add_child(_btn_settings)

	# Center: Calm Royal-Blue Level pill + compact emerald Targets pill
	var top_center := HBoxContainer.new()
	top_center.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_center.offset_top = 38.0
	top_center.offset_bottom = 116.0
	top_center.offset_left = 132.0
	top_center.offset_right = -196.0
	top_center.alignment = BoxContainer.ALIGNMENT_CENTER
	top_center.add_theme_constant_override("separation", 12)
	top_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctl.add_child(top_center)

	_lbl_level = _make_pill_label("الدور 1", Color(0.07, 0.22, 0.54, 0.94), 28, 2, 24)
	top_center.add_child(_lbl_level)

	_lbl_targets = _make_pill_label("الأهداف: 14", Color(0.07, 0.52, 0.34, 0.94), 24, 2, 22)
	top_center.add_child(_lbl_targets)

	# Right: Refined Ruby-Red & Gold Balls Card
	var balls_card := PanelContainer.new()
	balls_card.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	balls_card.offset_right = -24.0
	balls_card.offset_top = 26.0
	balls_card.offset_left = -172.0
	balls_card.offset_bottom = 152.0
	balls_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bcard_sb := StyleBoxFlat.new()
	bcard_sb.bg_color = Color(0.72, 0.11, 0.24, 0.96)
	bcard_sb.border_color = UiTheme.GOLD_BRIGHT
	bcard_sb.set_border_width_all(2)
	bcard_sb.border_width_bottom = 5
	bcard_sb.set_corner_radius_all(24)
	bcard_sb.content_margin_left = 8
	bcard_sb.content_margin_right = 8
	bcard_sb.content_margin_top = 4
	bcard_sb.content_margin_bottom = 8
	bcard_sb.shadow_color = Color(0.03, 0.08, 0.20, 0.36)
	bcard_sb.shadow_size = 5
	bcard_sb.shadow_offset = Vector2(0, 3)
	balls_card.add_theme_stylebox_override("panel", bcard_sb)
	root_ctl.add_child(balls_card)

	var bc_vbox := VBoxContainer.new()
	bc_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	bc_vbox.add_theme_constant_override("separation", 2)
	bc_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	balls_card.add_child(bc_vbox)

	_lbl_balls_title = Label.new()
	_lbl_balls_title.text = "الكرات"
	_lbl_balls_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.apply_text_style(_lbl_balls_title, "caption", _is_rtl(), Color.WHITE)
	_lbl_balls_title.add_theme_font_size_override("font_size", 20)
	bc_vbox.add_child(_lbl_balls_title)

	var balls_num_box := PanelContainer.new()
	balls_num_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bnum_sb := StyleBoxFlat.new()
	bnum_sb.bg_color = Color(0.99, 0.98, 0.96)
	bnum_sb.set_corner_radius_all(16)
	bnum_sb.content_margin_left = 10
	bnum_sb.content_margin_right = 10
	bnum_sb.content_margin_top = 0
	bnum_sb.content_margin_bottom = 2
	balls_num_box.add_theme_stylebox_override("panel", bnum_sb)
	bc_vbox.add_child(balls_num_box)

	_lbl_balls = Label.new()
	_lbl_balls.text = "24"
	_lbl_balls.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_balls.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UiTheme.apply_text_style(_lbl_balls, "numeric", false, Color(0.32, 0.06, 0.16))
	_lbl_balls.add_theme_font_size_override("font_size", 46)
	balls_num_box.add_child(_lbl_balls)

	# --- SUBTLE AIM HINT (fades out after first shot) ---
	_lbl_hint = Label.new()
	_lbl_hint.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_lbl_hint.offset_top = 172.0
	_lbl_hint.offset_bottom = 224.0
	_lbl_hint.offset_left = 140.0
	_lbl_hint.offset_right = -140.0
	_lbl_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UiTheme.apply_text_style(_lbl_hint, "subheading", _is_rtl(), Color(1.0, 0.99, 0.94))
	var hint_sb := StyleBoxFlat.new()
	hint_sb.bg_color = Color(0.05, 0.16, 0.40, 0.62)
	hint_sb.set_corner_radius_all(20)
	hint_sb.content_margin_left = 20
	hint_sb.content_margin_right = 20
	hint_sb.content_margin_top = 6
	hint_sb.content_margin_bottom = 6
	_lbl_hint.add_theme_stylebox_override("normal", hint_sb)
	_lbl_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctl.add_child(_lbl_hint)

	# --- 4 REAL INTERACTIVE CIRCULAR BOOSTERS FLANKING THE CANNON ---
	_add_booster_button(root_ctl, "bomb", "res://assets/icons/ico_mega.png", true, -296.0)
	_add_booster_button(root_ctl, "rocket", "res://assets/icons/ico_rocket.png", true, -140.0)
	_add_booster_button(root_ctl, "triple", "res://assets/icons/ico_triple.png", false, -296.0)
	_add_booster_button(root_ctl, "mega", "res://assets/icons/ico_star.png", false, -140.0)

	# --- PAUSE MODAL (Centered, freezes JoltPhysics & moving obstacles) ---
	_pause_backdrop = ColorRect.new()
	_pause_backdrop.name = "PauseBackdrop"
	_pause_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_backdrop.color = Color(0.03, 0.08, 0.22, 0.62)
	_pause_backdrop.visible = false
	root_ctl.add_child(_pause_backdrop)

	_pause_center = CenterContainer.new()
	_pause_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pause_center.visible = false
	root_ctl.add_child(_pause_center)

	_settings_drawer = PanelContainer.new()
	_settings_drawer.name = "PauseModal"
	_settings_drawer.custom_minimum_size = Vector2(560.0, 0.0)
	_settings_drawer.visible = false
	_settings_drawer.add_theme_stylebox_override("panel", UiTheme.make_panel_style(UiTheme.PANEL_BG, UiTheme.GOLD_BRIGHT, 28, 2, 28, 26))
	_pause_center.add_child(_settings_drawer)

	var dr_vbox := VBoxContainer.new()
	dr_vbox.add_theme_constant_override("separation", 14)
	_settings_drawer.add_child(dr_vbox)

	_lbl_pause_title = Label.new()
	_lbl_pause_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.apply_text_style(_lbl_pause_title, "display", _is_rtl(), UiTheme.TEXT_GOLD)
	dr_vbox.add_child(_lbl_pause_title)

	_lbl_gold = _make_pill_label("2500", Color(0.76, 0.52, 0.06), 22, 2, 18)
	dr_vbox.add_child(_lbl_gold)

	_btn_close_drawer = _make_3d_emerald_button(_tr_text("resume"))
	_btn_close_drawer.name = "BtnPauseResume"
	_btn_close_drawer.custom_minimum_size = Vector2(0.0, 74.0)
	_btn_close_drawer.pressed.connect(func():
		_play_sfx("ui_click")
		set_paused(false)
	)
	dr_vbox.add_child(_btn_close_drawer)

	_btn_restart = _make_pill_button(_tr_text("restart"), UiTheme.RUBY)
	_btn_restart.name = "BtnPauseRestart"
	_btn_restart.pressed.connect(func():
		_play_sfx("ui_click")
		load_level(current_level_id)
	)
	dr_vbox.add_child(_btn_restart)

	var prefs_row := HBoxContainer.new()
	prefs_row.add_theme_constant_override("separation", 12)
	dr_vbox.add_child(prefs_row)

	_btn_pause_sound = _make_pill_button(_tr_text("sound_on"), UiTheme.ROYAL_BLUE)
	_btn_pause_sound.name = "BtnPauseSound"
	_btn_pause_sound.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_pause_sound.pressed.connect(func():
		var gs := _gs()
		if gs != null and gs.has_method("toggle_muted"):
			var is_muted := bool(gs.call("toggle_muted"))
			var sfx := _sfx()
			if sfx != null and sfx.has_method("set_muted"):
				sfx.call("set_muted", is_muted)
		_play_sfx("ui_click")
		_refresh_hud()
	)
	prefs_row.add_child(_btn_pause_sound)

	_btn_lang = _make_pill_button("EN", UiTheme.AMETHYST)
	_btn_lang.name = "BtnPauseLang"
	_btn_lang.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_lang.pressed.connect(func():
		_play_sfx("ui_click")
		var gs := _gs()
		var loc := _loc()
		if gs != null and loc != null:
			loc.call("apply_language", "en" if str(gs.get("language")) == "ar" else "ar")
	)
	prefs_row.add_child(_btn_lang)

	_btn_pause_quality = _make_pill_button(_tr_text("quality_balanced"), UiTheme.ROYAL_BLUE_DARK)
	_btn_pause_quality.name = "BtnPauseQuality"
	_btn_pause_quality.pressed.connect(func():
		_play_sfx("ui_click")
		var gs := _gs()
		if gs != null and gs.has_method("set_quality_profile"):
			var cur := _get_quality_profile()
			var next_p := "balanced"
			if cur == "performance":
				next_p = "balanced"
			elif cur == "balanced":
				next_p = "quality"
			else:
				next_p = "performance"
			gs.call("set_quality_profile", next_p)
			_apply_quality_profile(true)
		_refresh_hud()
	)
	dr_vbox.add_child(_btn_pause_quality)

	_btn_pause_home = _make_pill_button(_tr_text("home"), Color(0.16, 0.28, 0.56))
	_btn_pause_home.name = "BtnPauseHome"
	_btn_pause_home.pressed.connect(func():
		_play_sfx("ui_click")
		set_paused(false)
		request_exit_home.emit()
	)
	dr_vbox.add_child(_btn_pause_home)

	# Subtle compact level nav row tucked at bottom of Pause modal
	var lvl_row := HBoxContainer.new()
	lvl_row.add_theme_constant_override("separation", 10)
	dr_vbox.add_child(lvl_row)

	_btn_prev_level = _make_pill_button("الدور السابق", Color(0.10, 0.26, 0.58))
	_btn_prev_level.name = "BtnPausePrevLevel"
	_btn_prev_level.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_prev_level.custom_minimum_size = Vector2(0.0, 52.0)
	_btn_prev_level.add_theme_font_size_override("font_size", 18)
	_btn_prev_level.pressed.connect(func():
		_play_sfx("ui_click")
		load_level(maxi(1, current_level_id - 1))
	)
	lvl_row.add_child(_btn_prev_level)

	_btn_next_level = _make_pill_button("الدور التالي", Color(0.10, 0.26, 0.58))
	_btn_next_level.name = "BtnPauseNextLevel"
	_btn_next_level.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_next_level.custom_minimum_size = Vector2(0.0, 52.0)
	_btn_next_level.add_theme_font_size_override("font_size", 18)
	_btn_next_level.pressed.connect(func():
		_play_sfx("ui_click")
		var gs_n := _gs()
		var max_lv := int(gs_n.get("highest_unlocked_level")) if gs_n != null else current_level_id
		if current_level_id < max_lv:
			load_level(current_level_id + 1)
	)
	lvl_row.add_child(_btn_next_level)

	# --- VICTORY / DEFEAT OVERLAY CARD ---
	var center_overlay := CenterContainer.new()
	center_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	center_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctl.add_child(center_overlay)

	_overlay_panel = PanelContainer.new()
	_overlay_panel.custom_minimum_size = Vector2(640.0, 0.0)
	_overlay_panel.add_theme_stylebox_override("panel", UiTheme.make_panel_style(Color(0.06, 0.18, 0.46, 0.96), UiTheme.GOLD_BRIGHT, 30, 3, 36, 32))
	_overlay_panel.visible = false
	center_overlay.add_child(_overlay_panel)

	var ov_vbox := VBoxContainer.new()
	ov_vbox.add_theme_constant_override("separation", 18)
	ov_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_overlay_panel.add_child(ov_vbox)

	_victory_banner = TextureRect.new()
	_victory_banner.texture = _get_tex("res://assets/arcade/title_ahsen_ar.png")
	_victory_banner.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_victory_banner.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_victory_banner.custom_minimum_size = Vector2(520.0, 220.0)
	_victory_banner.visible = false
	ov_vbox.add_child(_victory_banner)

	_lbl_overlay_title = Label.new()
	_lbl_overlay_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.apply_text_style(_lbl_overlay_title, "display", _is_rtl(), UiTheme.TEXT_GOLD)
	_lbl_overlay_title.add_theme_font_size_override("font_size", 46)
	ov_vbox.add_child(_lbl_overlay_title)

	_victory_stars_hbox = HBoxContainer.new()
	_victory_stars_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_victory_stars_hbox.add_theme_constant_override("separation", 18)
	_victory_stars_hbox.visible = false
	ov_vbox.add_child(_victory_stars_hbox)
	var star_tex := _get_tex("res://assets/icons/ico_star.png")
	for _s in range(3):
		var srect := TextureRect.new()
		srect.texture = star_tex
		srect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		srect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		srect.custom_minimum_size = Vector2(88.0, 88.0)
		_victory_stars_hbox.add_child(srect)
		_victory_star_icons.append(srect)

	_lbl_overlay_sub = Label.new()
	_lbl_overlay_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.apply_text_style(_lbl_overlay_sub, "subheading", _is_rtl(), Color(0.95, 0.98, 1.0))
	_lbl_overlay_sub.add_theme_font_size_override("font_size", 28)
	ov_vbox.add_child(_lbl_overlay_sub)

	_btn_overlay_action = _make_3d_emerald_button(_tr_text("next_level"))
	_btn_overlay_action.name = "BtnOverlayPrimary"
	_btn_overlay_action.pressed.connect(_on_overlay_action_pressed)
	ov_vbox.add_child(_btn_overlay_action)

	_overlay_secondary_row = HBoxContainer.new()
	_overlay_secondary_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_overlay_secondary_row.add_theme_constant_override("separation", 14)
	ov_vbox.add_child(_overlay_secondary_row)

	_btn_overlay_retry = _make_pill_button(_tr_text("retry"), UiTheme.ROYAL_BLUE)
	_btn_overlay_retry.name = "BtnOverlayRetry"
	_btn_overlay_retry.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_overlay_retry.pressed.connect(func():
		_play_sfx("ui_click")
		load_level(current_level_id)
	)
	_overlay_secondary_row.add_child(_btn_overlay_retry)

	_btn_overlay_home = _make_pill_button(_tr_text("home"), Color(0.16, 0.28, 0.56))
	_btn_overlay_home.name = "BtnOverlayHome"
	_btn_overlay_home.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_overlay_home.pressed.connect(func():
		_play_sfx("ui_click")
		request_exit_home.emit()
	)
	_overlay_secondary_row.add_child(_btn_overlay_home)


func _add_booster_button(parent_ctl: Control, booster_id: String, icon_path: String, is_left: bool, bottom_offset: float) -> void:
	const BTN_SIZE := 124.0
	var wrap := Control.new()
	wrap.name = "BoosterWrap_%s" % booster_id
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if is_left:
		wrap.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
		wrap.offset_left = 30.0
		wrap.offset_right = 30.0 + BTN_SIZE
	else:
		wrap.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		wrap.offset_right = -30.0
		wrap.offset_left = -30.0 - BTN_SIZE
	wrap.offset_bottom = bottom_offset
	wrap.offset_top = bottom_offset - BTN_SIZE
	parent_ctl.add_child(wrap)

	var btn := Button.new()
	btn.name = "BtnBooster_%s" % booster_id
	btn.set_anchors_preset(Control.PRESET_FULL_RECT)
	btn.pivot_offset = Vector2(BTN_SIZE * 0.5, BTN_SIZE * 0.5)

	var sb_norm := StyleBoxFlat.new()
	sb_norm.bg_color = Color(0.06, 0.36, 0.56, 0.92)
	sb_norm.border_color = Color(0.98, 0.80, 0.24)
	sb_norm.set_border_width_all(5)
	sb_norm.set_corner_radius_all(int(BTN_SIZE * 0.5))
	sb_norm.shadow_color = Color(0.02, 0.08, 0.16, 0.52)
	sb_norm.shadow_size = 8
	sb_norm.shadow_offset = Vector2(0, 5)

	var sb_armed := sb_norm.duplicate() as StyleBoxFlat
	sb_armed.bg_color = Color(0.18, 0.56, 0.88, 0.98)
	sb_armed.border_color = Color(1.0, 0.92, 0.30)
	sb_armed.set_border_width_all(7)
	sb_armed.shadow_color = Color(1.0, 0.78, 0.16, 0.65)
	sb_armed.shadow_size = 12

	btn.add_theme_stylebox_override("normal", sb_norm)
	btn.add_theme_stylebox_override("hover", sb_armed)
	btn.add_theme_stylebox_override("pressed", sb_armed)
	btn.add_theme_stylebox_override("disabled", sb_norm)
	btn.pressed.connect(func(): _toggle_booster(booster_id))
	wrap.add_child(btn)

	var tex := _get_tex(icon_path)
	if tex != null:
		var ico := TextureRect.new()
		ico.texture = tex
		ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ico.set_anchors_preset(Control.PRESET_FULL_RECT)
		ico.offset_left = 14.0
		ico.offset_top = 14.0
		ico.offset_right = -14.0
		ico.offset_bottom = -14.0
		ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(ico)

	# White circular count badge at bottom-right corner
	var badge := PanelContainer.new()
	badge.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	badge.offset_left = -42.0
	badge.offset_top = -40.0
	badge.offset_right = 2.0
	badge.offset_bottom = 4.0
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var badge_sb := StyleBoxFlat.new()
	badge_sb.bg_color = Color(0.99, 0.99, 1.0)
	badge_sb.border_color = Color(0.06, 0.20, 0.38)
	badge_sb.set_border_width_all(3)
	badge_sb.set_corner_radius_all(22)
	badge.add_theme_stylebox_override("panel", badge_sb)
	wrap.add_child(badge)

	var count_lbl := Label.new()
	count_lbl.text = str(int(_booster_counts.get(booster_id, 5)))
	count_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	count_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	count_lbl.add_theme_font_size_override("font_size", 24)
	count_lbl.add_theme_color_override("font_color", Color(0.06, 0.16, 0.36))
	count_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.add_child(count_lbl)

	_booster_buttons[booster_id] = {
		"btn": btn,
		"count_lbl": count_lbl,
		"style_normal": sb_norm,
		"style_armed": sb_armed,
	}


func _toggle_booster(booster_id: String) -> void:
	if state in [GameplayState.RESOLVING, GameplayState.VICTORY, GameplayState.DEFEAT, GameplayState.PAUSED]:
		return
	if not registry.get_outcome().is_empty():
		return
	var left := int(_booster_counts.get(booster_id, 0))
	if left <= 0:
		return
	_play_sfx("ui_click")
	_armed_booster = "" if _armed_booster == booster_id else booster_id
	_refresh_boosters()
	_refresh_trajectory_tint()


func _refresh_boosters() -> void:
	for b_id_var in _booster_buttons.keys():
		var b_id := str(b_id_var)
		var entry: Dictionary = _booster_buttons[b_id]
		var btn: Button = entry["btn"]
		var count_lbl: Label = entry["count_lbl"]
		var left := int(_booster_counts.get(b_id, 0))
		var armed := (_armed_booster == b_id and left > 0)
		count_lbl.text = str(left)
		btn.disabled = left <= 0
		btn.modulate = Color(0.55, 0.58, 0.65, 0.72) if left <= 0 else Color.WHITE
		btn.add_theme_stylebox_override("normal", entry["style_armed"] if armed else entry["style_normal"])
		btn.scale = Vector2.ONE * (1.10 if armed else 1.0)


func _refresh_trajectory_tint() -> void:
	if _traj_dot_mat == null or _reticle_mat == null:
		return
	var col := Color(1.0, 0.90, 0.34)
	match _armed_booster:
		"bomb":
			col = Color(1.0, 0.34, 0.18)
		"rocket":
			col = Color(1.0, 0.44, 0.12)
		"triple":
			col = Color(0.28, 0.92, 1.0)
		"mega":
			col = Color(1.0, 0.82, 0.14)
	_traj_dot_mat.albedo_color = col
	_reticle_mat.albedo_color = col


func _make_pill_label(text: String, bg: Color, font_size: int, border_w: int = 2, radius: int = 22) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UiTheme.apply_text_style(lbl, "numeric", _is_rtl(), Color.WHITE)
	lbl.add_theme_font_size_override("font_size", font_size)
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = UiTheme.GOLD_BRIGHT
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	sb.shadow_color = Color(0.03, 0.08, 0.20, 0.32)
	sb.shadow_size = 4
	sb.shadow_offset = Vector2(0, 3)
	lbl.add_theme_stylebox_override("normal", sb)
	return lbl


func _make_pill_button(text: String, bg: Color) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = Vector2(0.0, 62.0)
	UiTheme.apply_text_style(btn, "button", _is_rtl(), Color.WHITE)
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = UiTheme.GOLD_BRIGHT
	sb.set_border_width_all(2)
	sb.border_width_bottom = 5
	sb.set_corner_radius_all(20)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 8
	sb.content_margin_bottom = 10
	btn.add_theme_stylebox_override("normal", sb)
	var sb_h := sb.duplicate() as StyleBoxFlat
	sb_h.bg_color = bg.lightened(0.10)
	btn.add_theme_stylebox_override("hover", sb_h)
	btn.add_theme_stylebox_override("pressed", sb)
	btn.add_theme_stylebox_override("focus", sb)
	return btn


func _make_3d_emerald_button(text: String) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = Vector2(360.0, 82.0)
	UiTheme.apply_text_style(btn, "button", _is_rtl(), Color.WHITE)
	btn.add_theme_font_size_override("font_size", 28)
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiTheme.EMERALD
	sb.border_color = UiTheme.GOLD_BRIGHT
	sb.set_border_width_all(2)
	sb.border_width_bottom = 7
	sb.set_corner_radius_all(26)
	sb.shadow_color = Color(0.02, 0.16, 0.08, 0.42)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0, 4)
	btn.add_theme_stylebox_override("normal", sb)
	var sb_h := sb.duplicate() as StyleBoxFlat
	sb_h.bg_color = sb.bg_color.lightened(0.10)
	btn.add_theme_stylebox_override("hover", sb_h)
	btn.add_theme_stylebox_override("pressed", sb)
	btn.add_theme_stylebox_override("focus", sb)
	return btn


func load_level(level_id: int) -> void:
	_clear_level()
	_set_simulation_nodes_paused(false)
	_set_physics_space_active(true)
	current_level_id = maxi(1, level_id)
	current_level_data = LevelLoader.get_level(current_level_id)
	current_run_id = "lv%d_%d" % [current_level_id, Time.get_ticks_msec()]
	balls_left = int(current_level_data.get("balls", 20))
	shots_fired = 0
	active_projectiles = 0
	fire_timer = 0.0
	elapsed_level_time = 0.0
	is_pointer_down = false
	_defeat_delay_timer = 0.0
	_resolving_elapsed = 0.0
	_settle_stable_elapsed = 0.0
	_pending_chain_blasts.clear()
	_armed_booster = ""
	_muzzle_flash_timer = 0.0
	_state_before_pause = GameplayState.READY
	state = GameplayState.READY
	if _muzzle_flash != null:
		_muzzle_flash.visible = false
	_hide_trajectory()
	registry.reset()
	if _overlay_panel != null:
		_overlay_panel.visible = false
	if _pause_backdrop != null:
		_pause_backdrop.visible = false
	if _pause_center != null:
		_pause_center.visible = false
	if _settings_drawer != null:
		_settings_drawer.visible = false

	_apply_quality_profile(false)
	_apply_cannon_aim(0.0, 0.22)
	_apply_environment(str(current_level_data.get("env", "oasis")))
	_spawn_tables(current_level_data.get("tables", []))
	_spawn_anchors(current_level_data.get("anchors", []))
	_spawn_shields(current_level_data.get("shields", []))
	_spawn_pieces(current_level_data.get("pieces", []))
	_refresh_boosters()
	_refresh_trajectory_tint()
	_refresh_hud()


func _clear_level() -> void:
	_pending_chain_blasts.clear()
	_moving_bodies.clear()
	for p in _active_pieces:
		if p != null and is_instance_valid(p):
			if p.piece_impacted.is_connected(_on_piece_impacted):
				p.piece_impacted.disconnect(_on_piece_impacted)
			if p.piece_destroyed.is_connected(_on_piece_destroyed):
				p.piece_destroyed.disconnect(_on_piece_destroyed)
			if p.tnt_detonated.is_connected(_on_tnt_detonated):
				p.tnt_detonated.disconnect(_on_tnt_detonated)
	_active_pieces.clear()
	for child in _level_root.get_children():
		child.queue_free()
	for child in _projectiles_root.get_children():
		if child is ProjectileBall:
			var pb := child as ProjectileBall
			if pb.projectile_expired.is_connected(_on_projectile_expired):
				pb.projectile_expired.disconnect(_on_projectile_expired)
			if pb.special_impact.is_connected(_on_projectile_special_impact):
				pb.special_impact.disconnect(_on_projectile_special_impact)
		child.queue_free()
	if _vfx_spawner != null and _vfx_spawner.has_method("clear_all"):
		_vfx_spawner.call("clear_all")


func _apply_environment(env_name: String) -> void:
	var bg_path: String = str(ENV_BG_MAP.get(env_name, ENV_BG_MAP["oasis"]))
	var tex := _get_tex(bg_path)
	if tex != null:
		var mat := _get_mat("env_bg_" + env_name, func() -> StandardMaterial3D:
			var m := StandardMaterial3D.new()
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.albedo_texture = tex
			return m
		)
		_backdrop_mesh.material_override = mat


# ==================== MATERIAL MAPPING HELPERS (NO FLAT OVERRIDES!) ====================

func _apply_cannon_materials(root_node: Node3D) -> void:
	MaterialLib.apply_cannon_materials(root_node)


func _get_table_material(key: String) -> StandardMaterial3D:
	return MaterialLib.get_table_material(key)


func _apply_table_materials(root_node: Node3D) -> void:
	MaterialLib.apply_table_materials(root_node)


func _apply_anchor_materials(root_node: Node3D) -> void:
	MaterialLib.apply_anchor_materials(root_node)


func _apply_piece_materials(root_node: Node3D, kind: String, color_name: String, variant: String = "w1") -> void:
	MaterialLib.apply_piece_materials(root_node, kind, color_name, variant)


func _resolve_piece_surface_material(kind: String, surf_name: String, color_name: String, variant: String) -> StandardMaterial3D:
	return MaterialLib.get_piece_material(kind, surf_name, color_name, variant)


# ==================== TABLES, PEDESTALS, SHELVES, ANCHORS & SHIELDS ====================

func _resolve_table_model_key(t: Dictionary, table_count: int) -> String:
	var raw := str(t.get("model", current_level_data.get("tableModel", current_level_data.get("tableStyle", ""))))
	if raw == "island" or raw == "raft":
		return raw
	if TABLE_GLB_MAP.has(raw):
		return raw
	if table_count > 1:
		return "island"
	var keys := ["t1", "t2", "t3", "t4", "t5", "t6"]
	return keys[(current_level_id - 1) % keys.size()]


func _build_floating_pedestal(parent_body: Node3D, t: Dictionary, w: float, d: float, h: float) -> void:
	var is_raft := str(t.get("model", "")) == "raft"
	var is_crystal := str(t.get("theme", "")) == "crystal"
	var deck_h := 0.22
	var y_top := h * 0.5 # Exact table deck top in body local space!

	var top_mat := _get_table_material("Wood" if is_raft else ("Ice" if is_crystal else "Marble"))
	var gold_mat := _get_table_material("Gold")
	var accent_mat := _get_table_material("Turq" if is_raft else "Lapis")
	var body_mat := _get_table_material("Crystal" if is_crystal else "Sand")
	if is_raft:
		body_mat = _get_mat("raft_hull", func() -> StandardMaterial3D:
			var m := StandardMaterial3D.new()
			m.albedo_color = Color(0.384, 0.275, 0.204)
			m.metallic = 0.55
			m.roughness = 0.36
			return m
		)

	var deck := MeshInstance3D.new()
	var dbm := BoxMesh.new()
	dbm.size = Vector3(w, deck_h, d)
	dbm.material = top_mat
	deck.mesh = dbm
	deck.position.y = y_top - deck_h * 0.5
	deck.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent_body.add_child(deck)

	var rim := MeshInstance3D.new()
	var rbm := BoxMesh.new()
	rbm.size = Vector3(w + 0.08, 0.065, d + 0.08)
	rbm.material = gold_mat
	rim.mesh = rbm
	rim.position.y = y_top - 0.045
	parent_body.add_child(rim)

	var band := MeshInstance3D.new()
	var bbm := BoxMesh.new()
	bbm.size = Vector3(w + 0.04, 0.09, d + 0.04)
	bbm.material = accent_mat
	band.mesh = bbm
	band.position.y = y_top - 0.14
	parent_body.add_child(band)

	if is_raft:
		var hull := MeshInstance3D.new()
		var hbm := BoxMesh.new()
		hbm.size = Vector3(w * 0.92, 0.28, d * 0.88)
		hbm.material = body_mat
		hull.mesh = hbm
		hull.position.y = y_top - 0.34
		hull.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		parent_body.add_child(hull)
		for side: float in [-1.0, 1.0]:
			var cap := MeshInstance3D.new()
			var cbm := BoxMesh.new()
			cbm.size = Vector3(0.14, 0.18, d + 0.06)
			cbm.material = gold_mat
			cap.mesh = cbm
			cap.position = Vector3(side * (w * 0.5 - 0.04), y_top - 0.24, 0.0)
			parent_body.add_child(cap)
	else:
		var tier1 := MeshInstance3D.new()
		var t1m := BoxMesh.new()
		t1m.size = Vector3(w * 0.88, 0.42, d * 0.84)
		t1m.material = body_mat
		tier1.mesh = t1m
		tier1.position.y = y_top - 0.42
		tier1.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		parent_body.add_child(tier1)

		var tier2 := MeshInstance3D.new()
		var t2m := BoxMesh.new()
		t2m.size = Vector3(w * 0.66, 0.46, d * 0.64)
		t2m.material = body_mat
		tier2.mesh = t2m
		tier2.position.y = y_top - 0.84
		tier2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		parent_body.add_child(tier2)

		var keel := MeshInstance3D.new()
		var km := BoxMesh.new()
		km.size = Vector3(w * 0.40, 0.34, d * 0.40)
		km.material = gold_mat
		keel.mesh = km
		keel.position.y = y_top - 1.20
		parent_body.add_child(keel)


func _spawn_tables(tables: Array) -> void:
	var phys := PhysicsMaterial.new()
	phys.friction = 0.68
	phys.bounce = 0.14

	for t_var in tables:
		var t: Dictionary = t_var
		var w := float(t.get("w", 3.3))
		var d := float(t.get("d", 1.5))
		var h := 0.24
		var tx := float(t.get("x", 0.0))
		var ty := float(t.get("y", 0.0))
		var tz := float(t.get("z", 0.0))
		var base_pos := Vector3(tx, ty - h * 0.5, tz)

		var mv_dict: Dictionary = t.get("move", {}) if typeof(t.get("move", null)) == TYPE_DICTIONARY else {}
		var move_amp := float(mv_dict.get("amp", t.get("moveAmp", 0.0)))
		var move_axis := str(mv_dict.get("axis", t.get("moveAxis", "x")))
		var move_speed := float(mv_dict.get("speed", t.get("moveSpeed", 1.25)))
		var move_phase := float(mv_dict.get("phase", t.get("movePhase", 0.0)))

		var body: PhysicsBody3D
		if move_amp > 0.001:
			var anim := AnimatableBody3D.new()
			anim.sync_to_physics = true
			body = anim
		else:
			body = StaticBody3D.new()

		body.position = base_pos
		body.collision_layer = 1
		body.collision_mask = 2 | 4
		body.physics_material_override = phys

		var col := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(w, h, d)
		col.shape = box
		body.add_child(col)

		var model_key := _resolve_table_model_key(t, tables.size())
		var use_floating := (model_key == "island" or model_key == "raft" or move_amp > 0.001 or tables.size() > 1)
		if use_floating:
			_build_floating_pedestal(body, t, w, d, h)
		else:
			var tbl_glb := _instantiate_glb(str(TABLE_GLB_MAP.get(model_key, TABLE_GLB_MAP["t1"])))
			if tbl_glb != null:
				_apply_table_materials(tbl_glb)
				# All tbl_t1..t6 GLBs have Deck top at local y=0.0; shift +h*0.5 to align with ty!
				tbl_glb.scale = Vector3(w / 4.0, 1.0, d / 1.6)
				tbl_glb.position = Vector3(0.0, h * 0.5, 0.0)
				body.add_child(tbl_glb)
			else:
				_build_floating_pedestal(body, t, w, d, h)

		if move_amp <= 0.001:
			var deck_ao := MaterialLib.create_contact_ao_mesh(w * 0.44, d * 0.42, 0.30)
			deck_ao.position = Vector3(0.0, h * 0.5 + 0.004, 0.0)
			body.add_child(deck_ao)

		_level_root.add_child(body)
		if move_amp > 0.001:
			_moving_bodies.append({
				"body": body,
				"base_pos": base_pos,
				"prev_pos": base_pos,
				"velocity": Vector3.ZERO,
				"axis": move_axis,
				"amp": move_amp,
				"speed": move_speed,
				"phase": move_phase,
				"is_surface": true,
				"half_w": w * 0.5,
				"half_d": d * 0.5,
				"top_offset_y": h * 0.5,
			})

		# Elevated fixed shelves (e.g. Lv5, Lv10) with matching physical colliders & stylized legs
		for s_var in t.get("shelves", []):
			var s: Dictionary = s_var
			_spawn_shelf(s, ty, phys)


func _spawn_shelf(s: Dictionary, table_top_y: float, phys: PhysicsMaterial) -> void:
	var sx := float(s.get("x", 0.0))
	var sy := float(s.get("y", 1.0))
	var sz := float(s.get("z", 0.0))
	var sw := float(s.get("w", 2.0))
	var sd := float(s.get("d", 1.1))
	var sh := 0.14
	var is_crystal := str(s.get("theme", "")) == "crystal"

	var body := StaticBody3D.new()
	body.position = Vector3(sx, sy - sh * 0.5, sz)
	body.collision_layer = 1
	body.collision_mask = 2 | 4
	body.physics_material_override = phys

	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(sw, sh, sd)
	col.shape = box
	body.add_child(col)

	if not bool(s.get("internal", false)):
		var top_mat := _get_table_material("Ice" if is_crystal else "Marble")
		var rim_mat := _get_table_material("Crystal" if is_crystal else "Emerald")
		var gold_mat := _get_table_material("Gold")
		var leg_mat := _get_table_material("Crystal" if is_crystal else "Sand")

		var slab := MeshInstance3D.new()
		var sbm := BoxMesh.new()
		sbm.size = Vector3(sw, sh, sd)
		sbm.material = top_mat
		slab.mesh = sbm
		slab.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		body.add_child(slab)

		var trim := MeshInstance3D.new()
		var tbm := BoxMesh.new()
		tbm.size = Vector3(sw + 0.10, sh * 0.72, sd + 0.08)
		tbm.material = rim_mat
		trim.mesh = tbm
		trim.position.y = -sh * 0.18
		body.add_child(trim)

		var lip := MeshInstance3D.new()
		var lbm := BoxMesh.new()
		lbm.size = Vector3(sw + 0.14, 0.045, sd + 0.12)
		lbm.material = gold_mat
		lip.mesh = lbm
		lip.position.y = sh * 0.5 - 0.035
		body.add_child(lip)

		var leg_h := maxf(0.1, sy - sh - table_top_y)
		for side: float in [-1.0, 1.0]:
			var lx: float = side * (sw * 0.5 - 0.22)
			var lz := -sd * 0.34
			var leg_mi := MeshInstance3D.new()
			var leg_bm := BoxMesh.new()
			leg_bm.size = Vector3(0.22, leg_h, 0.22)
			leg_bm.material = leg_mat
			leg_mi.mesh = leg_bm
			leg_mi.position = Vector3(lx, -sh * 0.5 - leg_h * 0.5, lz)
			leg_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			body.add_child(leg_mi)

			var leg_col := CollisionShape3D.new()
			var leg_box := BoxShape3D.new()
			leg_box.size = Vector3(0.22, leg_h, 0.22)
			leg_col.shape = leg_box
			leg_col.position = Vector3(lx, -sh * 0.5 - leg_h * 0.5, lz)
			body.add_child(leg_col)

	_level_root.add_child(body)


func _spawn_anchors(anchors: Array) -> void:
	var phys := PhysicsMaterial.new()
	phys.friction = 0.45
	phys.bounce = 0.48

	for a_var in anchors:
		var a: Dictionary = a_var
		var kind := str(a.get("kind", "anchorPillar"))
		var w := float(a.get("w", 0.38))
		var h := float(a.get("h", 0.82))
		var d := float(a.get("d", 0.42))
		var ax := float(a.get("x", 0.0))
		var ay := float(a.get("y", 0.4))
		var az := float(a.get("z", 0.0))

		var body := StaticBody3D.new()
		body.position = Vector3(ax, ay, az)
		body.collision_layer = 8
		body.collision_mask = 2 | 4
		body.physics_material_override = phys

		if kind == "fulcrum":
			var top_w := float(a.get("topW", 0.22))
			var col_top := CollisionShape3D.new()
			var bt := BoxShape3D.new()
			bt.size = Vector3(top_w, h * 0.30, d * 0.88)
			col_top.shape = bt
			col_top.position.y = h * 0.35
			body.add_child(col_top)

			var col_mid := CollisionShape3D.new()
			var bm_s := BoxShape3D.new()
			bm_s.size = Vector3((w + top_w) * 0.52, h * 0.34, d * 0.92)
			col_mid.shape = bm_s
			col_mid.position.y = 0.02
			body.add_child(col_mid)

			var col_low := CollisionShape3D.new()
			var bl := BoxShape3D.new()
			bl.size = Vector3(w, h * 0.36, d)
			col_low.shape = bl
			col_low.position.y = -h * 0.32
			body.add_child(col_low)

			# Sculpted tiered emerald/gold/marble fulcrum visual
			var gold_mat := _get_table_material("Gold")
			var em_mat := _get_table_material("Emerald")
			var mb_mat := _get_table_material("Marble")
			var tiers := [
				[Vector3(top_w, h * 0.30, d * 0.88), h * 0.35, gold_mat],
				[Vector3((w + top_w) * 0.56, h * 0.34, d * 0.92), 0.02, em_mat],
				[Vector3(w, h * 0.36, d), -h * 0.32, mb_mat],
			]
			for tr_data in tiers:
				var mi := MeshInstance3D.new()
				var box_m := BoxMesh.new()
				box_m.size = tr_data[0]
				box_m.material = tr_data[2]
				mi.mesh = box_m
				mi.position.y = float(tr_data[1])
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
				body.add_child(mi)
		else:
			var col := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(w, h, d)
			col.shape = box
			body.add_child(col)

			var pillar_glb := _instantiate_glb("res://assets/arcade/prop_anchor_pillar.glb")
			if pillar_glb != null:
				_apply_anchor_materials(pillar_glb)
				pillar_glb.scale = Vector3(w, h, d)
				body.add_child(pillar_glb)
			else:
				var mi := MeshInstance3D.new()
				var bm := BoxMesh.new()
				bm.size = Vector3(w, h, d)
				var mat := StandardMaterial3D.new()
				mat.albedo_color = Color(0.42, 0.34, 0.22)
				mat.metallic = 0.72
				mat.roughness = 0.34
				bm.material = mat
				mi.mesh = bm
				body.add_child(mi)

		_level_root.add_child(body)


func _spawn_shields(shields: Array) -> void:
	var frame_mat := MaterialLib.get_shield_material("frame")
	var plate_mat := MaterialLib.get_shield_material("plate")
	var gem_mat := MaterialLib.get_shield_material("gem")

	var phys := PhysicsMaterial.new()
	phys.friction = 0.30
	phys.bounce = 0.62

	for s_var in shields:
		var s: Dictionary = s_var
		var body := AnimatableBody3D.new()
		body.sync_to_physics = true
		var w := float(s.get("w", 1.15))
		var h := float(s.get("h", 0.88))
		var d := float(s.get("d", 0.24))
		var base_pos := Vector3(float(s.get("x", 0.0)), float(s.get("y", 0.95)), float(s.get("z", 0.8)))
		body.position = base_pos
		body.collision_layer = 8
		body.collision_mask = 2 | 4
		body.physics_material_override = phys

		var col := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(w, h, d)
		col.shape = box
		body.add_child(col)

		var frame_mi := MeshInstance3D.new()
		var fbm := BoxMesh.new()
		fbm.size = Vector3(w, h, d)
		fbm.material = frame_mat
		frame_mi.mesh = fbm
		frame_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		body.add_child(frame_mi)

		var plate_mi := MeshInstance3D.new()
		var pbm := BoxMesh.new()
		pbm.size = Vector3(w * 0.82, h * 0.78, d + 0.025)
		pbm.material = plate_mat
		plate_mi.mesh = pbm
		body.add_child(plate_mi)

		var boss := MeshInstance3D.new()
		var oct := SphereMesh.new()
		oct.radius = minf(w, h) * 0.16
		oct.height = oct.radius * 2.0
		oct.radial_segments = 4
		oct.rings = 1
		oct.material = gem_mat
		boss.mesh = oct
		boss.position.z = d * 0.54
		body.add_child(boss)

		_level_root.add_child(body)

		var amp := float(s.get("moveAmp", s.get("amp", 1.4)))
		if amp > 0.001:
			_moving_bodies.append({
				"body": body,
				"base_pos": base_pos,
				"prev_pos": base_pos,
				"velocity": Vector3.ZERO,
				"axis": str(s.get("moveAxis", s.get("axis", "x"))),
				"amp": amp,
				"speed": float(s.get("moveSpeed", s.get("speed", 1.35))),
				"phase": float(s.get("movePhase", s.get("phase", 0.0))),
				"is_surface": false,
				"half_w": w * 0.5,
				"half_d": d * 0.5,
				"top_offset_y": h * 0.5,
			})


# ==================== PIECES (REAL BLENDER GLBs + TNT + GOLD RELIC) ====================

func _spawn_pieces(pieces: Array) -> void:
	for p_var in pieces:
		var p: Dictionary = p_var
		var piece := DestructiblePiece.new()
		var kind := str(p.get("kind", "can"))
		var w := float(p.get("w", 0.5))
		var h := float(p.get("h", 0.6))
		var d := float(p.get("d", 0.5))
		var col_name := str(p.get("color", "blue"))
		var variant := str(p.get("variant", "w1"))

		var shape: Shape3D
		if kind in ["can", "coneCan", "jarRound", "jarTall", "jarWide", "jamJar", "tntBarrel"]:
			var cs := CylinderShape3D.new()
			cs.radius = maxf(w, d) * 0.48
			cs.height = h
			shape = cs
		else:
			var bs := BoxShape3D.new()
			bs.size = Vector3(w, h, d)
			shape = bs

		var pmat := PhysicsMaterial.new()
		if kind == "waveBlock":
			pmat.friction = 0.72
			pmat.bounce = 0.06
		elif kind in ["woodBox", "woodBeam"]:
			pmat.friction = 0.66
			pmat.bounce = 0.09
		elif kind == "goldTarget":
			pmat.friction = 0.64
			pmat.bounce = 0.08
		elif kind == "colorBox":
			pmat.friction = 0.62
			pmat.bounce = 0.11
		elif kind == "tntBarrel":
			pmat.friction = 0.60
			pmat.bounce = 0.10
		elif kind in ["jarRound", "jarTall", "jarWide", "jamJar"]:
			pmat.friction = 0.55
			pmat.bounce = 0.05
		else:
			pmat.friction = 0.56
			pmat.bounce = 0.18

		var visual := _create_piece_visual(kind, Vector3(w, h, d), col_name, variant)
		piece.setup(p, visual, shape, pmat)

		var pos := Vector3(float(p.get("x", 0.0)), float(p.get("y", 0.3)), float(p.get("z", 0.0)))
		piece.position = pos
		piece.initial_pos = pos
		piece.rotation = Vector3(float(p.get("rotX", 0.0)), float(p.get("rotY", 0.0)), float(p.get("rotZ", 0.0)))
		piece.piece_impacted.connect(_on_piece_impacted)
		piece.piece_destroyed.connect(_on_piece_destroyed)
		piece.tnt_detonated.connect(_on_tnt_detonated)
		_level_root.add_child(piece)
		_active_pieces.append(piece)

		registry.register_target(piece.piece_id, piece.kind, piece.is_target)


func _create_piece_visual(kind: String, dims: Vector3, color_name: String, variant: String = "w1") -> Node3D:
	if kind == "tntBarrel":
		return _build_tnt_barrel_visual(dims)
	if kind == "goldTarget":
		return _build_gold_relic_visual(dims)
	if kind == "woodBeam":
		return _build_wood_beam_visual(dims, variant)

	var glb_key := "woodBoxW3" if (kind == "woodBox" and variant == "w3") else kind
	var glb_path: String = str(PIECE_GLB_MAP.get(glb_key, ""))
	var inst := _instantiate_glb(glb_path) if not glb_path.is_empty() else null
	if inst != null:
		if JAR_NATIVE_DIMS.has(kind):
			var nd: Vector2 = JAR_NATIVE_DIMS[kind]
			inst.scale = Vector3(dims.x / nd.x, dims.y / nd.y, dims.z / nd.x)
		elif kind == "can":
			inst.scale = Vector3(dims.x / 0.72, dims.y / 1.0, dims.z / 0.72)
		elif kind == "coneCan":
			inst.scale = Vector3(dims.x / 0.72, dims.y / 1.18, dims.z / 0.72)
			inst.position.y = -0.09 * (dims.y / 1.18)
		elif kind == "colorBeam":
			inst.scale = Vector3(dims.x / 3.0, dims.y, dims.z)
		else:
			var aabb := _compute_hierarchy_aabb(inst)
			if aabb.size.x > 0.01 and aabb.size.y > 0.01 and aabb.size.z > 0.01:
				inst.scale = Vector3(dims.x / aabb.size.x, dims.y / aabb.size.y, dims.z / aabb.size.z)
				inst.position = -aabb.get_center() * inst.scale
		_apply_piece_materials(inst, kind, color_name, variant)
		return inst

	# Fallback stylized mesh if GLB missing
	var mi := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = COLOR_MAP.get(color_name, COLOR_MAP["blue"])
	mat.roughness = 0.34
	var bm := BoxMesh.new()
	bm.size = dims
	bm.material = mat
	mi.mesh = bm
	return mi


func _build_wood_beam_visual(dims: Vector3, variant: String) -> Node3D:
	var g := Node3D.new()
	var core := _instantiate_glb(str(PIECE_GLB_MAP["woodBeam"]))
	if core != null:
		core.scale = Vector3(dims.x / 3.0, dims.y, dims.z)
		_apply_piece_materials(core, "woodBeam", "wood", variant)
		g.add_child(core)
	else:
		var fb := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = dims
		bm.material = _resolve_piece_surface_material("woodBeam", "", "wood", variant)
		fb.mesh = bm
		g.add_child(fb)

	var is_w3 := variant == "w3"
	var band_mat := _resolve_piece_surface_material("woodBox", "Bronze" if is_w3 else "Brass", "wood", variant)
	var rivet_mat := _resolve_piece_surface_material("woodBox", "Brass", "wood", variant)
	var band_w := 0.13
	var off_x := maxf(0.18, dims.x * 0.5 - band_w * 0.95)
	for bx: float in [-off_x, off_x]:
		var band := MeshInstance3D.new()
		var bbm := BoxMesh.new()
		bbm.size = Vector3(band_w, dims.y + 0.024, dims.z + 0.024)
		bbm.material = band_mat
		band.mesh = bbm
		band.position.x = bx
		band.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		g.add_child(band)

		var rivet := MeshInstance3D.new()
		var rsm := SphereMesh.new()
		rsm.radius = 0.036
		rsm.height = 0.05
		rsm.radial_segments = 8
		rsm.rings = 4
		rsm.material = rivet_mat
		rivet.mesh = rsm
		rivet.position = Vector3(bx, 0.0, dims.z * 0.5 + 0.016)
		g.add_child(rivet)
	return g


func _build_tnt_barrel_visual(dims: Vector3) -> Node3D:
	var inst := _instantiate_glb(str(PIECE_GLB_MAP.get("tntBarrel", "")))
	if inst != null:
		var aabb := _compute_hierarchy_aabb(inst, PackedStringArray(["TNT_Fuse_Rope", "TntSpark", "TNT_Cork_Bung"]))
		if aabb.size.x > 0.01 and aabb.size.y > 0.01 and aabb.size.z > 0.01:
			inst.scale = Vector3(dims.x / aabb.size.x, dims.y / aabb.size.y, dims.z / aabb.size.z)
			inst.position = -aabb.get_center() * inst.scale
		MaterialLib.enhance_glb_pbr_materials(inst, "tntBarrel")
		for child in inst.find_children("*", "MeshInstance3D", true, false):
			var mi := child as MeshInstance3D
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if mi.name != "TntSpark" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return inst

	# Fallback procedural cylinder if GLB missing
	var g := Node3D.new()
	var rad := minf(dims.x, dims.z) * 0.48
	var body_mat := _get_mat("tnt_body", func() -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_texture = _get_tex("res://assets/arcade/tex_tnt_barrel.png")
		m.uv1_scale = Vector3(1.0, 2.0, 1.0)
		m.roughness = 0.34
		m.metallic = 0.08
		return m
	)
	var cap_mat := _get_mat("tnt_cap", func() -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.231, 0.122, 0.094)
		m.roughness = 0.55
		m.metallic = 0.12
		return m
	)
	var spark_mat := _get_mat("tnt_spark", func() -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(1.0, 0.84, 0.22)
		return m
	)
	var cyl := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = rad * 0.94
	cm.bottom_radius = rad * 0.94
	cm.height = dims.y * 0.94
	cm.radial_segments = 20
	cm.material = body_mat
	cyl.mesh = cm
	cyl.rotation_degrees.y = 90.0
	cyl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	g.add_child(cyl)
	var cap := MeshInstance3D.new()
	var dm := CylinderMesh.new()
	dm.top_radius = rad * 0.945
	dm.bottom_radius = rad * 0.945
	dm.height = 0.032
	dm.material = cap_mat
	cap.mesh = dm
	cap.position.y = dims.y * 0.46
	g.add_child(cap)
	var spark := MeshInstance3D.new()
	spark.name = "TntSpark"
	var sm := SphereMesh.new()
	sm.radius = 0.072
	sm.height = 0.144
	sm.material = spark_mat
	spark.mesh = sm
	spark.position.y = dims.y * 0.56
	g.add_child(spark)
	return g


func _build_gold_relic_visual(dims: Vector3) -> Node3D:
	var inst := _instantiate_glb(str(PIECE_GLB_MAP.get("goldTarget", "")))
	if inst != null:
		var aabb := _compute_hierarchy_aabb(inst, PackedStringArray(["RelicJewel"]))
		if aabb.size.x > 0.01 and aabb.size.y > 0.01 and aabb.size.z > 0.01:
			inst.scale = Vector3(dims.x / aabb.size.x, dims.y / aabb.size.y, dims.z / aabb.size.z)
			inst.position = -aabb.get_center() * inst.scale
		MaterialLib.enhance_glb_pbr_materials(inst, "goldTarget")
		for child in inst.find_children("*", "MeshInstance3D", true, false):
			var mi := child as MeshInstance3D
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		return inst

	# Fallback box if GLB missing
	var g := Node3D.new()
	var face_mat := _get_mat("gold_relic_face", func() -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_texture = _get_tex("res://assets/arcade/tex_gold_relic.png")
		m.metallic = 0.30
		m.roughness = 0.22
		return m
	)
	var core := MeshInstance3D.new()
	var cbm := BoxMesh.new()
	cbm.size = dims * 0.94
	cbm.material = face_mat
	core.mesh = cbm
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	g.add_child(core)
	var jewel := MeshInstance3D.new()
	jewel.name = "RelicJewel"
	var jm := SphereMesh.new()
	jm.radius = minf(dims.x, dims.y) * 0.16
	jm.height = jm.radius * 2.0
	jewel.mesh = jm
	jewel.position.z = dims.z * 0.49
	g.add_child(jewel)
	return g


func _instantiate_glb(path: String) -> Node3D:
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	if not _glb_cache.has(path):
		_glb_cache[path] = ResourceLoader.load(path)
	var packed: Variant = _glb_cache[path]
	if packed is PackedScene:
		return (packed as PackedScene).instantiate() as Node3D
	return null


func _compute_hierarchy_aabb(node: Node3D, exclude_names: PackedStringArray = PackedStringArray()) -> AABB:
	var combined := AABB()
	var first := true
	for child in node.find_children("*", "MeshInstance3D", true, false):
		var mi := child as MeshInstance3D
		if mi.mesh == null:
			continue
		if not exclude_names.is_empty() and exclude_names.has(mi.name):
			continue
		var a := mi.transform * mi.mesh.get_aabb()
		if first:
			combined = a
			first = false
		else:
			combined = combined.merge(a)
	return combined


# ==================== SIMULATION, AIMING & SHOOTING ====================

func _get_active_launch_speed(override_speed: float = -1.0, booster: String = "") -> float:
	if override_speed > 0.0:
		return override_speed
	var gs := _gs()
	var raw_spd := float(gs.call("get_launch_speed")) if gs != null else 28.5
	var snappy := maxf(32.5, raw_spd * 1.15)
	if booster == "rocket":
		return snappy * 1.48
	if booster == "mega":
		return snappy * 0.96
	return snappy


func _compute_muzzle_pos(yaw: float, pitch: float) -> Vector3:
	var pitch_origin := CANNON_POS + Vector3(0.0, PITCH_LOCAL_Y * CANNON_SCALE, 0.0)
	var dir := Vector3(-sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch))
	return pitch_origin + dir * (MUZZLE_LOCAL_LEN * CANNON_SCALE)


func _apply_cannon_aim(yaw: float, pitch: float) -> void:
	_last_yaw = clampf(yaw, -0.78, 0.78)
	_last_pitch = clampf(pitch, -0.18, 0.95)
	if _cannon_yaw_node != null:
		_cannon_yaw_node.rotation.y = _last_yaw
	if _cannon_pitch_node != null:
		_cannon_pitch_node.rotation.x = -_last_pitch


func _solve_aim_with_muzzle(target: Vector3, speed: float, booster: String = "") -> Dictionary:
	var g := GRAVITY * 0.14 if booster == "rocket" else GRAVITY
	var sol := solve_ballistic_velocity(CANNON_POS, target, speed, g)
	var muzzle := CANNON_POS + Vector3(0.0, PITCH_LOCAL_Y * CANNON_SCALE, 0.0)
	for _iter in range(2):
		var h_dir := Vector2(sol.x, sol.z)
		var yaw := atan2(-sol.x, -sol.z)
		var pitch := atan2(sol.y, maxf(0.001, h_dir.length()))
		muzzle = _compute_muzzle_pos(yaw, pitch)
		sol = solve_ballistic_velocity(muzzle, target, speed, g)
	var f_horiz := Vector2(sol.x, sol.z)
	var disp_h := Vector2(target.x - muzzle.x, target.z - muzzle.z).length()
	var flight_t := clampf(disp_h / maxf(10.0, speed), 0.12, 1.35)
	return {
		"muzzle": muzzle,
		"vel": sol,
		"yaw": atan2(-sol.x, -sol.z),
		"pitch": atan2(sol.y, maxf(0.001, f_horiz.length())),
		"gravity": g,
		"flight_t": flight_t,
	}


func _physics_process(delta: float) -> void:
	if state == GameplayState.PAUSED:
		return

	elapsed_level_time += delta
	if fire_timer > 0.0:
		fire_timer = maxf(0.0, fire_timer - delta)

	# Update kinematic moving rafts, islands & bronze shields with velocity tracking
	var inv_dt := 1.0 / maxf(delta, 0.0001)
	for m in _moving_bodies:
		var body: AnimatableBody3D = m["body"]
		if not is_instance_valid(body):
			continue
		var prev_pos: Vector3 = m.get("prev_pos", body.position)
		var base_pos: Vector3 = m["base_pos"]
		var offset := sin(elapsed_level_time * float(m["speed"]) + float(m["phase"])) * float(m["amp"])
		var next_pos := base_pos
		var axis := str(m["axis"])
		if axis == "z":
			next_pos.z += offset
		elif axis == "y":
			next_pos.y += offset
		else:
			next_pos.x += offset
		m["velocity"] = (next_pos - prev_pos) * inv_dt
		m["prev_pos"] = next_pos
		body.position = next_pos

	# Snappy cannon recoil kick recovery
	_recoil_offset = lerpf(_recoil_offset, 0.0, minf(1.0, delta * 18.0))
	if _cannon_barrel != null:
		_cannon_barrel.position.z = -_recoil_offset

	# Golden muzzle flash burst decay
	if _muzzle_flash_timer > 0.0 and _muzzle_flash != null:
		_muzzle_flash_timer = maxf(0.0, _muzzle_flash_timer - delta)
		var f := _muzzle_flash_timer / 0.095
		_muzzle_flash.scale = Vector3.ONE * lerpf(1.38, 0.62, f)
		_muzzle_flash_mat.albedo_color.a = f * 0.94
		if _muzzle_flash_timer <= 0.0:
			_muzzle_flash.visible = false

	# Keep target reticle ring steady while aiming
	if _reticle_ring != null and _reticle_ring.visible:
		_reticle_ring.scale = Vector3.ONE
		_reticle_ring.look_at(_camera.global_position, Vector3.UP)

	# Micro camera punch / TNT shake decay (respects reduce_motion)
	if _is_reduce_motion():
		_shake_amp = 0.0
	if _shake_amp > 0.001:
		_shake_amp = maxf(0.0, _shake_amp - delta * 1.45)
		_camera.position = CAM_POS + Vector3(randf_range(-_shake_amp, _shake_amp), randf_range(-_shake_amp, _shake_amp), 0.0)
		_camera.look_at(CAM_LOOK, Vector3.UP)
	elif _camera.position != CAM_POS:
		_camera.position = CAM_POS
		_camera.look_at(CAM_LOOK, Vector3.UP)

	# Tick staggered TNT chain blasts in both SIMULATING and RESOLVING
	_tick_pending_chain_blasts(delta)

	# Evaluate lifecycle deterministically from authoritative TargetRegistry
	_update_gameplay_lifecycle(delta)


func _get_support_surface_velocity(piece: DestructiblePiece) -> Vector3:
	var ppos := piece.global_position
	var best_vel := Vector3.ZERO
	var best_dy := 999.0
	for m in _moving_bodies:
		if not bool(m.get("is_surface", false)):
			continue
		var body: AnimatableBody3D = m["body"]
		if not is_instance_valid(body):
			continue
		var bpos := body.global_position
		var hw := float(m.get("half_w", 1.65)) + 0.35
		var hd := float(m.get("half_d", 0.75)) + 0.35
		if absf(ppos.x - bpos.x) > hw or absf(ppos.z - bpos.z) > hd:
			continue
		var top_y := bpos.y + float(m.get("top_offset_y", 0.12))
		var dy := ppos.y - top_y
		var m_vel := m.get("velocity", Vector3.ZERO) as Vector3
		var near_surface := dy >= -0.25 and dy <= 0.90
		var stacked_on_raft := dy > 0.90 and dy <= 2.60 and absf(piece.linear_velocity.y - m_vel.y) <= 0.35
		if (near_surface or stacked_on_raft) and dy < best_dy:
			best_dy = dy
			best_vel = m_vel
	return best_vel


func _has_active_critical_vfx() -> bool:
	return _vfx_spawner != null and _vfx_spawner.has_method("has_active_critical_vfx") and bool(_vfx_spawner.call("has_active_critical_vfx"))


func _get_moving_piece_diagnostics() -> Array[String]:
	var moving: Array[String] = []
	for p in _active_pieces:
		if p == null or not is_instance_valid(p) or p.destroyed:
			continue
		if p.sleeping:
			continue
		var surf_vel := _get_support_surface_velocity(p)
		var rel_lin_vel := p.linear_velocity - surf_vel
		if rel_lin_vel.length() > 0.28 or p.angular_velocity.length() > 0.42:
			moving.append(p.piece_id if not p.piece_id.is_empty() else p.kind)
	return moving


func _has_moving_pieces() -> bool:
	for p in _active_pieces:
		if p == null or not is_instance_valid(p) or p.destroyed:
			continue
		if p.sleeping:
			continue
		var surf_vel := _get_support_surface_velocity(p)
		var rel_lin_vel := p.linear_velocity - surf_vel
		if rel_lin_vel.length() > 0.28 or p.angular_velocity.length() > 0.42:
			return true
	return false


func _enter_resolving() -> void:
	state = GameplayState.RESOLVING
	is_pointer_down = false
	_hide_trajectory()
	_resolving_elapsed = 0.0
	_settle_stable_elapsed = 0.0
	_defeat_delay_timer = 0.0


func _update_gameplay_lifecycle(delta: float) -> void:
	if state in [GameplayState.VICTORY, GameplayState.DEFEAT, GameplayState.PAUSED]:
		return

	var remaining := registry.get_remaining_count()

	# Entry into RESOLVING (CRITICAL: never jump straight to VICTORY or DEFEAT!)
	if state != GameplayState.RESOLVING:
		if remaining == 0 and registry.get_total_count() > 0 and state in [GameplayState.READY, GameplayState.AIMING, GameplayState.FIRING, GameplayState.SIMULATING]:
			_enter_resolving()
		elif balls_left <= 0 and active_projectiles <= 0 and _armed_booster.is_empty() and remaining > 0 and state in [GameplayState.READY, GameplayState.SIMULATING]:
			_enter_resolving()
		elif (
			state == GameplayState.SIMULATING
			and active_projectiles <= 0
			and _pending_chain_blasts.is_empty()
			and not registry.has_pending_events()
			and not _has_active_critical_vfx()
			and not _has_moving_pieces()
			and not is_pointer_down
		):
			state = GameplayState.READY
		return

	# Inside RESOLVING: wait for balls, pending chains, critical VFX, and moving pieces
	_resolving_elapsed += delta
	var crit_vfx := _has_active_critical_vfx()
	var moving := _get_moving_piece_diagnostics()
	var blocked := (
		active_projectiles > 0
		or not _pending_chain_blasts.is_empty()
		or registry.has_pending_events()
		or crit_vfx
		or not moving.is_empty()
	)

	if not blocked:
		_settle_stable_elapsed += delta
		if _settle_stable_elapsed >= SETTLE_STABLE_SEC:
			_finalize_resolving()
		return

	_settle_stable_elapsed = 0.0

	# Deadlock-recovery timeout
	if _resolving_elapsed >= RESOLVING_TIMEOUT_SEC:
		push_warning(
			"[EGYSMASH][RESOLVING_TIMEOUT] lv=%d active_balls=%d chains=%d crit_vfx=%s moving=%s"
			% [current_level_id, active_projectiles, _pending_chain_blasts.size(), str(crit_vfx), str(moving)]
		)
		while not _pending_chain_blasts.is_empty():
			var entry: Dictionary = _pending_chain_blasts.pop_front()
			var p := entry.get("piece") as DestructiblePiece
			if p != null and is_instance_valid(p) and not p.destroyed:
				p.destroy_piece("timeout_drain")
			registry.end_pending_event()
		if registry.has_pending_events():
			registry.clear_pending_events()
		var auth_remaining := registry.get_remaining_count()
		if auth_remaining == 0 and registry.get_total_count() > 0:
			_trigger_victory()
		elif balls_left <= 0:
			force_expire_all_projectiles()
			if registry.claim_defeat(balls_left, 0):
				state = GameplayState.DEFEAT
				_trigger_defeat()
		else:
			state = GameplayState.READY


func _finalize_resolving() -> void:
	var remaining := registry.get_remaining_count()
	if remaining == 0 and registry.get_total_count() > 0:
		_trigger_victory()
	elif balls_left <= 0:
		if registry.claim_defeat(balls_left, 0):
			state = GameplayState.DEFEAT
			_trigger_defeat()
	else:
		state = GameplayState.READY


func _tick_pending_chain_blasts(delta: float) -> void:
	if _pending_chain_blasts.is_empty():
		return
	var ready_entries: Array[Dictionary] = []
	var remaining_entries: Array[Dictionary] = []
	for entry in _pending_chain_blasts:
		var d := float(entry["delay"]) - delta
		entry["delay"] = d
		if d <= 0.0:
			ready_entries.append(entry)
		else:
			remaining_entries.append(entry)
	_pending_chain_blasts = remaining_entries

	for entry in ready_entries:
		var piece := entry.get("piece") as DestructiblePiece
		var origin: Vector3 = entry["origin"]
		var radius: float = float(entry["radius"])
		var impulse: float = float(entry["impulse"])
		var dmg: int = int(entry["dmg"])
		var sfx: bool = bool(entry["sfx"])
		var gen: int = int(entry["generation"])
		if piece != null and is_instance_valid(piece) and not piece.destroyed:
			origin = piece.global_position
			piece.destroy_piece("chain_blast")
		_trigger_radial_blast(origin, radius, impulse, dmg, sfx, gen)
		registry.end_pending_event()


func _unhandled_input(event: InputEvent) -> void:
	if state in [GameplayState.RESOLVING, GameplayState.VICTORY, GameplayState.DEFEAT, GameplayState.PAUSED]:
		return
	if not registry.get_outcome().is_empty():
		return
	if _settings_drawer != null and _settings_drawer.visible:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var mb := event as InputEventMouseButton
		if mb.pressed:
			if state in [GameplayState.READY, GameplayState.SIMULATING, GameplayState.AIMING]:
				if registry.get_remaining_count() > 0 and (balls_left > 0 or not _armed_booster.is_empty()):
					if state == GameplayState.READY:
						state = GameplayState.AIMING
					is_pointer_down = true
					_update_aim_from_screen(mb.position)
		else:
			if is_pointer_down:
				_update_aim_from_screen(mb.position)
				var fired := fire_at(aim_world_target)
				if fired == null and state == GameplayState.AIMING:
					state = GameplayState.READY
			is_pointer_down = false
			_hide_trajectory()
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		_update_aim_from_screen(mm.position)


func _update_aim_from_screen(screen_pos: Vector2) -> void:
	var ray_orig := _camera.project_ray_origin(screen_pos)
	var ray_dir := _camera.project_ray_normal(screen_pos)
	var target_pt := Vector3(0.0, 1.1, 0.0)

	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(ray_orig, ray_orig + ray_dir * 42.0, 1 | 2 | 8)
	var hit := space.intersect_ray(q)
	if not hit.is_empty():
		target_pt = hit["position"]
	elif absf(ray_dir.z) > 0.001:
		var t := (0.0 - ray_orig.z) / ray_dir.z
		target_pt = ray_orig + ray_dir * clampf(t, 2.0, 26.0)

	aim_world_target = Vector3(clampf(target_pt.x, -4.5, 4.5), clampf(target_pt.y, -0.4, 5.5), clampf(target_pt.z, -3.5, 3.0))
	var launch_spd := _get_active_launch_speed(-1.0, _armed_booster)
	var aim_res := _solve_aim_with_muzzle(aim_world_target, launch_spd, _armed_booster)
	_apply_cannon_aim(float(aim_res["yaw"]), float(aim_res["pitch"]))
	_update_trajectory_preview(aim_res["muzzle"], aim_res["vel"], float(aim_res["gravity"]), float(aim_res["flight_t"]))


static func solve_ballistic_velocity(origin: Vector3, target: Vector3, speed: float, p_gravity: float = GRAVITY) -> Vector3:
	var disp := target - origin
	var horiz := Vector2(disp.x, disp.z)
	var dist := maxf(0.25, horiz.length())
	var flight_t := clampf(dist / maxf(10.0, speed), 0.12, 1.35)
	var vx := disp.x / flight_t
	var vz := disp.z / flight_t
	var vy := (disp.y - 0.5 * p_gravity * flight_t * flight_t) / flight_t
	return Vector3(vx, vy, vz)


func _update_trajectory_preview(muzzle: Vector3, vel: Vector3, g: float = GRAVITY, flight_t: float = 0.24) -> void:
	var dot_count := int(_gs().call("get_trajectory_dots")) if _gs() != null else 12
	var capped_dots := mini(dot_count, _traj_dots.size())
	var dt_step := maxf(0.012, flight_t / float(maxi(1, capped_dots)))
	for i in range(_traj_dots.size()):
		var dot := _traj_dots[i]
		if i >= capped_dots:
			dot.visible = false
			continue
		var t := float(i + 1) * dt_step
		var pos := muzzle + vel * t + Vector3(0.0, 0.5 * g * t * t, 0.0)
		dot.global_position = pos
		dot.visible = true
	_reticle_ring.global_position = aim_world_target + Vector3(0.0, 0.0, 0.14)
	_reticle_ring.look_at(_camera.global_position, Vector3.UP)
	_reticle_ring.visible = true


func _hide_trajectory() -> void:
	for dot in _traj_dots:
		dot.visible = false
	if _reticle_ring != null:
		_reticle_ring.visible = false


func fire_at(target_world: Vector3, override_speed: float = -1.0) -> ProjectileBall:
	if state in [GameplayState.RESOLVING, GameplayState.VICTORY, GameplayState.DEFEAT, GameplayState.PAUSED]:
		return null
	if not registry.get_outcome().is_empty():
		return null
	if registry.get_remaining_count() <= 0 and registry.get_total_count() > 0:
		return null
	if fire_timer > 0.0:
		return null
	var booster := _armed_booster
	if booster.is_empty() and balls_left <= 0:
		return null

	state = GameplayState.FIRING

	var gs := _gs()
	if not booster.is_empty():
		_booster_counts[booster] = maxi(0, int(_booster_counts.get(booster, 1)) - 1)
		_armed_booster = ""
	else:
		balls_left -= 1
	shots_fired += 1
	fire_timer = float(gs.call("get_fire_cooldown")) if gs != null and gs.has_method("get_fire_cooldown") else FIRE_COOLDOWN

	var speed := _get_active_launch_speed(override_speed, booster)
	var aim_res := _solve_aim_with_muzzle(target_world, speed, booster)
	var muzzle: Vector3 = aim_res["muzzle"]
	var vel: Vector3 = aim_res["vel"]
	_apply_cannon_aim(float(aim_res["yaw"]), float(aim_res["pitch"]))

	# Snappy recoil + muzzle flash burst + micro camera punch
	_recoil_offset = 0.48 if not booster.is_empty() else 0.34
	if not _is_reduce_motion():
		_shake_amp = maxf(_shake_amp, 0.09 if not booster.is_empty() else 0.042)
	if _muzzle_flash != null:
		_muzzle_flash.global_position = muzzle
		_muzzle_flash.scale = Vector3.ONE * (0.95 if not booster.is_empty() else 0.65)
		_muzzle_flash_mat.albedo_color = Color(1.0, 0.72, 0.25, 0.95) if booster in ["bomb", "rocket"] else Color(1.0, 0.94, 0.62, 0.92)
		_muzzle_flash.visible = true
		_muzzle_flash_timer = 0.095
	_play_sfx("cannon_fire")
	_play_sfx("ball_whoosh")

	var ball_prof: Dictionary = gs.call("get_ball_physics_profile") as Dictionary if gs != null and gs.has_method("get_ball_physics_profile") else {}
	var b_rad: float = float(ball_prof.get("radius", BASE_BALL_RADIUS))
	var b_mass: float = float(ball_prof.get("mass", 2.2))
	var b_dmg: int = int(ball_prof.get("damage", 1))
	var b_col: Color = ball_prof.get("color", Color(0.86, 0.14, 0.26)) as Color
	var b_id: String = str(ball_prof.get("id", "royal_blue"))

	var first_ball: ProjectileBall = null
	if booster == "triple":
		for ang: float in [-0.115, 0.0, 0.115]:
			var rvel: Vector3 = vel.rotated(Vector3.UP, ang)
			var b := _spawn_projectile(muzzle, rvel, b_rad, b_mass, b_dmg, b_col, b_id, "")
			if first_ball == null:
				first_ball = b
	else:
		first_ball = _spawn_projectile(muzzle, vel, b_rad, b_mass, b_dmg, b_col, b_id, booster)

	state = GameplayState.SIMULATING
	_refresh_boosters()
	_refresh_trajectory_tint()
	_refresh_hud()
	return first_ball


func _spawn_projectile(
	muzzle: Vector3,
	vel: Vector3,
	b_rad: float,
	b_mass: float,
	b_dmg: int,
	b_col: Color,
	b_id: String,
	special_mode: String
) -> ProjectileBall:
	active_projectiles += 1
	var ball := ProjectileBall.new()
	ball.setup(b_rad, b_mass, b_dmg, b_col, b_id, special_mode)
	ball.position = muzzle
	ball.linear_velocity = vel
	ball.projectile_expired.connect(_on_projectile_expired)
	ball.special_impact.connect(_on_projectile_special_impact)
	_projectiles_root.add_child(ball)
	return ball


func _on_projectile_expired(_ball: ProjectileBall) -> void:
	active_projectiles = maxi(0, active_projectiles - 1)


func _on_projectile_special_impact(_ball: ProjectileBall, pos: Vector3, special_type: String) -> void:
	if special_type == "bomb":
		_trigger_radial_blast(pos, 2.35, 13.5, 2, true, 0)
	elif special_type == "rocket":
		_trigger_radial_blast(pos, 1.45, 9.0, 1, false, 0)
	elif special_type == "rocket_wall":
		_trigger_radial_blast(pos, 1.25, 7.5, 1, false, 0)


func _on_piece_impacted(piece: DestructiblePiece, _intensity: float) -> void:
	if piece == null or not is_instance_valid(piece):
		return
	if piece.kind in ["can", "coneCan", "goldTarget"]:
		if _vfx_spawner != null and _vfx_spawner.has_method("spawn_metal_sparks"):
			_vfx_spawner.call("spawn_metal_sparks", piece.global_position)
		_play_sfx("metal_clang")
	elif piece.kind == "waveBlock":
		_play_sfx("stone_hit")
	elif piece.is_glass_kind():
		_play_sfx("glass_shatter")
	else:
		_play_sfx("wood_hit")


func _on_piece_destroyed(piece: DestructiblePiece, reason: String) -> void:
	_active_pieces.erase(piece)
	var tint: Color = COLOR_MAP.get(piece.color_name, COLOR_MAP["blue"])
	if _vfx_spawner != null and piece.kind != "tntBarrel":
		if piece.kind == "waveBlock" and _vfx_spawner.has_method("spawn_stone_crumble"):
			_vfx_spawner.call("spawn_stone_crumble", piece.global_position, tint)
		elif piece.kind in ["can", "coneCan", "goldTarget"] and _vfx_spawner.has_method("spawn_metal_debris"):
			var metal_tint: Color = Color(0.94, 0.74, 0.24) if piece.kind == "goldTarget" else tint
			_vfx_spawner.call("spawn_metal_debris", piece.global_position, metal_tint)
		elif _vfx_spawner.has_method("spawn_shatter"):
			_vfx_spawner.call("spawn_shatter", piece.global_position, tint, piece.is_glass_kind())
	if piece.kind != "tntBarrel":
		if reason in ["fall_off", "knockdown"]:
			_play_sfx("object_fall")
		elif piece.is_glass_kind():
			_play_sfx("glass_shatter")
		elif piece.kind == "waveBlock":
			_play_sfx("stone_hit")
		elif piece.kind in ["can", "coneCan", "goldTarget"]:
			_play_sfx("metal_clang")
		else:
			_play_sfx("wood_hit")
	if piece.is_target:
		if registry.mark_destroyed(piece.piece_id):
			var gs := _gs()
			if gs != null and gs.has_method("add_smashed_targets"):
				gs.call("add_smashed_targets", 1, true)
		_refresh_hud()


func _on_tnt_detonated(_source: DestructiblePiece, origin: Vector3, radius: float) -> void:
	_trigger_radial_blast(origin, radius, 11.5, 1, true, 0)


func _trigger_radial_blast(
	origin: Vector3,
	radius: float,
	impulse_strength: float,
	dmg: int,
	play_blast_sfx: bool,
	generation: int = 0
) -> void:
	registry.begin_pending_event()
	if not _is_reduce_motion():
		_shake_amp = maxf(_shake_amp, 0.24 if play_blast_sfx else 0.14)
	if play_blast_sfx:
		_play_sfx("tnt_blast")
	if _vfx_spawner != null and _vfx_spawner.has_method("spawn_tnt_explosion"):
		_vfx_spawner.call("spawn_tnt_explosion", origin, radius)
	var w3d := get_world_3d()
	if w3d == null:
		registry.end_pending_event()
		return
	var space := w3d.direct_space_state
	var snapshot := _active_pieces.duplicate()

	for other_var in snapshot:
		var other := other_var as DestructiblePiece
		if other == null or not is_instance_valid(other) or other.destroyed:
			continue
		var diff: Vector3 = other.global_position - origin
		var dist: float = diff.length()
		if dist > radius or dist < 0.001:
			continue

		# Raycast occlusion against static walls/anchors & moving bronze shields (layer 8)
		var q := PhysicsRayQueryParameters3D.create(origin, other.global_position, 8)
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			continue

		var falloff := clampf(1.0 - (dist / radius), 0.15, 1.0)
		var mass_scale := clampf(sqrt(maxf(0.35, other.mass)), 0.65, 1.85)
		other.apply_central_impulse(diff.normalized() * (impulse_strength * mass_scale * falloff) + Vector3(0.0, 4.2 * mass_scale * falloff, 0.0))
		other.apply_torque_impulse(Vector3(randf_range(-1.0, 1.0), randf_range(-0.5, 0.5), randf_range(-1.0, 1.0)) * (1.8 * falloff))

		if other.kind == "tntBarrel":
			if dist <= radius * 0.85 and not other.fuse_ignited:
				if generation < MAX_CHAIN_GENERATION:
					other.fuse_ignited = true
					registry.begin_pending_event()
					_pending_chain_blasts.append({
						"piece": other,
						"origin": other.global_position,
						"radius": other.blast_radius,
						"impulse": 11.5,
						"dmg": 1,
						"sfx": true,
						"delay": CHAIN_BLAST_DELAY_SEC,
						"generation": generation + 1,
					})
				else:
					other.fuse_ignited = true
					other.destroy_piece("chain_cap")
			continue

		if dist <= radius * 0.80:
			other.apply_damage(dmg, "blast")

	registry.end_pending_event()


func _trigger_victory() -> void:
	if not registry.claim_victory():
		return
	state = GameplayState.VICTORY
	_play_sfx("victory_fanfare")
	if _vfx_spawner != null and _vfx_spawner.has_method("spawn_victory_confetti"):
		_vfx_spawner.call("spawn_victory_confetti", Vector3(0.0, 2.2, 0.0))
	var total_balls := int(current_level_data.get("balls", 20))
	var ratio := float(balls_left) / maxf(1.0, float(total_balls))
	var stars := 3 if ratio >= 0.45 else (2 if ratio >= 0.20 else 1)
	var gs := _gs()
	var reward: Dictionary = gs.call("record_level_victory", current_level_id, current_run_id, stars, balls_left) if gs != null else {"gold_awarded": 100, "gems_awarded": 2}

	var is_ar_v := _is_rtl()
	_victory_banner.visible = is_ar_v and _victory_banner.texture != null
	_lbl_overlay_title.text = _tr_text("well_done")
	_lbl_overlay_title.visible = not _victory_banner.visible
	_victory_stars_hbox.visible = true
	for i in range(_victory_star_icons.size()):
		_victory_star_icons[i].modulate = Color.WHITE if i < stars else Color(0.35, 0.35, 0.45, 0.40)

	_lbl_overlay_sub.text = "%s  •  %s" % [
		_tr_text("gold_reward") % int(reward.get("gold_awarded", 0)),
		_tr_text("gems_reward") % int(reward.get("gems_awarded", 0)),
	]
	_btn_overlay_action.text = _tr_text("next_level")
	if _btn_overlay_retry != null:
		_btn_overlay_retry.visible = true
	if _btn_overlay_home != null:
		_btn_overlay_home.visible = true
	_overlay_panel.visible = true
	_refresh_hud()


func _trigger_defeat() -> void:
	state = GameplayState.DEFEAT
	_play_sfx("defeat_tone")
	var gs := _gs()
	if gs != null and gs.has_method("consume_heart"):
		gs.call("consume_heart")
	_victory_banner.visible = false
	_victory_stars_hbox.visible = false
	_lbl_overlay_title.visible = true
	_lbl_overlay_title.text = _tr_text("out_of_balls")
	_lbl_overlay_sub.text = _tr_text("targets") % registry.get_remaining_count()
	_btn_overlay_action.text = _tr_text("retry")
	if _btn_overlay_retry != null:
		_btn_overlay_retry.visible = false
	if _btn_overlay_home != null:
		_btn_overlay_home.visible = true
	_overlay_panel.visible = true
	_refresh_hud()


func _on_overlay_action_pressed() -> void:
	_play_sfx("ui_click")
	if registry.get_outcome() == "won":
		load_level(current_level_id + 1)
	else:
		load_level(current_level_id)


func _on_language_changed(_lang: String) -> void:
	if _hud_root != null:
		_hud_root.theme = UiTheme.build_app_theme(_is_rtl())
	_refresh_hud()


func _refresh_hud() -> void:
	if _lbl_level == null:
		return
	var gs := _gs()
	var is_ar := _is_rtl()
	_lbl_level.text = _tr_text("level") % current_level_id
	_lbl_targets.text = _tr_text("targets") % registry.get_remaining_count()
	_lbl_gold.text = "%s: %s" % [("ذهب" if is_ar else "Gold"), UiTheme.format_int(int(gs.get("gold")) if gs != null else 2500)]
	_lbl_balls_title.text = "الكرات" if is_ar else "BALLS"
	UiTheme.apply_text_style(_lbl_balls_title, "caption", is_ar, Color.WHITE)
	_lbl_balls_title.add_theme_font_size_override("font_size", 20)
	_lbl_balls.text = str(balls_left)
	_lbl_hint.text = _tr_text("aim_hint")
	UiTheme.apply_text_style(_lbl_hint, "subheading", is_ar, Color(1.0, 0.99, 0.94))
	_lbl_hint.visible = (shots_fired == 0 and state in [GameplayState.READY, GameplayState.AIMING] and registry.get_outcome().is_empty())
	if _lbl_pause_title != null:
		_lbl_pause_title.text = _tr_text("pause")
		UiTheme.apply_text_style(_lbl_pause_title, "display", is_ar, UiTheme.TEXT_GOLD)
	if _btn_lang != null:
		_btn_lang.text = _tr_text("lang_btn")
	if _btn_restart != null:
		_btn_restart.text = _tr_text("restart")
	if _btn_close_drawer != null:
		_btn_close_drawer.text = _tr_text("resume")
	if _btn_pause_sound != null:
		var muted := bool(gs.get("muted")) if gs != null else false
		_btn_pause_sound.text = _tr_text("sound_off" if muted else "sound_on")
	if _btn_pause_quality != null:
		var q_key := "quality_" + _get_quality_profile()
		_btn_pause_quality.text = "%s: %s" % [_tr_text("quality_label"), _tr_text(q_key)]
	if _btn_pause_home != null:
		_btn_pause_home.text = _tr_text("home")
	if _btn_prev_level != null:
		_btn_prev_level.text = "السابق" if is_ar else "Prev"
	if _btn_next_level != null:
		_btn_next_level.text = "التالي" if is_ar else "Next"
	if _btn_overlay_retry != null:
		_btn_overlay_retry.text = _tr_text("retry")
	if _btn_overlay_home != null:
		_btn_overlay_home.text = _tr_text("home")
	if _overlay_panel != null and _overlay_panel.visible:
		if registry.get_outcome() == "won":
			_victory_banner.visible = is_ar and _victory_banner.texture != null
			_lbl_overlay_title.visible = not _victory_banner.visible
			_lbl_overlay_title.text = _tr_text("well_done")
			_btn_overlay_action.text = _tr_text("next_level")
		else:
			_lbl_overlay_title.text = _tr_text("out_of_balls")
			_btn_overlay_action.text = _tr_text("retry")
