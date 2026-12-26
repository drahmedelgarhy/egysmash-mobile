class_name SmashArena
extends Node3D
## EGYSMASH — Official Godot 4.8 + JoltPhysics AAA Smash Arena Controller.
## Textured Royal Crimson-Gold Cannonball & trail, snappy ballistic cannon feel,
## real per-submesh Blender GLB materials, all 6 Egyptian 3D pedestal tables,
## 4 interactive circular boosters, and clean commercial HUD with golden "أحسنت!" victory banner.

signal request_exit_home()
signal request_open_kingdom()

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
const FIXED_DT := 1.0 / 60.0
const BALL_SPEED := 28.5
const BALL_SPEED_MIN := 26.0
const BALL_SPEED_MAX := 34.5
const BALL_MASS := 2.65
const BASE_BALL_RADIUS := 0.145
const WATER_Y := -1.18
const CANNON_POS := Vector3(0.0, -1.66, 6.18)
const CAM_POS := Vector3(0.0, 2.55, 12.7)
const CAM_LOOK := Vector3(0.0, 1.15, 0.0)
const CANNON_SCALE := 0.78
const PITCH_LOCAL_Y := 0.65
const MUZZLE_LOCAL_LEN := 1.48
const FIRE_COOLDOWN := 0.18
const RESOLVING_TIMEOUT_SEC := 4.5
const SETTLE_STABLE_SEC := 0.28
const MAX_CHAIN_GENERATION := 8
const CHAIN_BLAST_DELAY_SEC := 0.13

const AIM_COLOR_CLEAR := Color(0.282, 1.0, 0.612, 0.94)     # #48ff9c crisp mint-emerald
const AIM_COLOR_AIR := Color(0.52, 0.98, 0.84, 0.90)        # crisp mint-white open air
const AIM_COLOR_BLOCKED := Color(1.0, 0.302, 0.353, 0.96)   # #ff4d5a coral red (shield/anchor blocked!)
const AIM_CENTER_CLEAR := Color(1.0, 1.0, 1.0, 0.98)
const AIM_CENTER_BLOCKED := Color(1.0, 0.776, 0.722, 0.98)

const UNLOCK_META := {
	"colorBox": {
		"id": "colorBox",
		"icon": "res://assets/arcade/ico_unlock_colorbox_3d.png",
		"name_ar": "صندوق الألوان",
		"name_en": "Color Box",
		"desc_ar": "مكعبات ملكية ملونة تتطاير بضربة مباشرة!",
		"desc_en": "Royal enamel cubes that shatter on direct impact!",
	},
	"woodBox": {
		"id": "woodBox",
		"icon": "res://assets/arcade/ico_unlock_woodbox_3d.png",
		"name_ar": "الصندوق الخشبي",
		"name_en": "Wooden Box",
		"desc_ar": "صناديق خشب متينة تتحمل عدة ضربات قبل التحطم!",
		"desc_en": "Reinforced wooden crates that take multiple heavy hits!",
	},
	"jamJar": {
		"id": "jamJar",
		"icon": "res://assets/arcade/ico_unlock_jamjar_3d.png",
		"name_ar": "جرّة الزجاج",
		"name_en": "Jam Jar",
		"desc_ar": "جرار زجاجية ملونة تتهشم فور لمسها بالكرة!",
		"desc_en": "Candy glass jars that shatter the instant a ball hits them!",
	},
}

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
var _aim_preview_active: bool = false
var _last_aim_screen_pos: Vector2 = Vector2(-1.0, -1.0)
var _last_aim_info: Dictionary = {}
var _recoil_offset: float = 0.0
var _shake_amp: float = 0.0
var _defeat_delay_timer: float = 0.0
var _muzzle_flash_timer: float = 0.0
var _last_yaw: float = 0.0
var _last_pitch: float = 0.22
var _last_victory_reward: Dictionary = {}
var _last_victory_stars: int = 3
var _seen_unlock_items: Dictionary = {}
var _active_unlock_item: String = ""
var _heart_consumed_this_run: bool = false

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
var _bg_layer: CanvasLayer
var _bg_rect: TextureRect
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
var _reticle_center_mat: StandardMaterial3D
var _traj_sphere_shape: SphereShape3D
var _traj_shape_query: PhysicsShapeQueryParameters3D
var _ripple_ring_mesh: ArrayMesh
var _ripple_rings: Array[Dictionary] = [] # { mesh, mat, phase }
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
var _lbl_gold: Label
var _lbl_balls_title: Label
var _lbl_balls: Label
var _btn_settings: Button
var _btn_kingdom_shortcut: Button
var _btn_lang: Button
var _btn_restart: Button
var _btn_prev_level: Button
var _btn_next_level: Button
var _btn_close_drawer: Button
var _pause_backdrop: ColorRect
var _pause_center: CenterContainer
var _settings_drawer: PanelContainer
var _lbl_pause_title: Label
var _btn_pause_sound: Button
var _btn_pause_quality: Button
var _btn_pause_reduce_motion: Button
var _btn_pause_home: Button
var _booster_buttons: Dictionary = {} # id -> { btn, count_lbl, style_normal, style_armed }

# Full-screen Victory Overlay (bl_16_win_ahsen_ar.png parity — no navy modal box!)
var _victory_overlay: Control
var _victory_banner: TextureRect
var _lbl_victory_title_en: Label
var _victory_stars_hbox: HBoxContainer
var _victory_star_icons: Array[TextureRect] = []
var _victory_gold_icon: TextureRect
var _lbl_victory_gold_amt: Label
var _victory_xp_capsule: PanelContainer
var _lbl_victory_xp: Label
var _victory_gems_capsule: PanelContainer
var _lbl_victory_gems: Label
var _victory_progress_card: PanelContainer
var _lbl_victory_prog_title: Label
var _victory_prog_fill: Panel
var _lbl_victory_prog_val: Label
var _victory_unlock_icon: TextureRect
var _btn_victory_home: Button
var _btn_victory_continue: Button
var _btn_victory_retry: Button

# Defeat Overlay (bl_13_arcade_lose_rescue.png parity)
var _defeat_overlay: Control
var _defeat_card: PanelContainer
var _lbl_defeat_title: Label
var _lbl_defeat_sub: Label
var _btn_defeat_rescue: Button
var _btn_defeat_home: Button
var _btn_defeat_retry: Button

# New Item Unlocked Overlay (v8_unlock_woodbox.png parity)
var _unlock_overlay: Control
var _lbl_unlock_head: Label
var _unlock_art_rect: TextureRect
var _lbl_unlock_name: Label
var _lbl_unlock_desc: Label
var _btn_unlock_continue: Button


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


func get_last_aim_info() -> Dictionary:
	return _last_aim_info.duplicate(true)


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


static func _build_annular_ring_mesh(inner_r: float, outer_r: float, segments: int, in_xz: bool) -> ArrayMesh:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var n := Vector3.UP if in_xz else Vector3(0.0, 0.0, 1.0)
	for i in range(segments + 1):
		var a := (float(i) / float(segments)) * TAU
		var c := cos(a)
		var s := sin(a)
		if in_xz:
			verts.append(Vector3(c * inner_r, 0.0, s * inner_r))
			verts.append(Vector3(c * outer_r, 0.0, s * outer_r))
		else:
			verts.append(Vector3(c * inner_r, s * inner_r, 0.0))
			verts.append(Vector3(c * outer_r, s * outer_r, 0.0))
		normals.append(n)
		normals.append(n)
	for i in range(segments):
		var b := i * 2
		indices.append(b)
		indices.append(b + 1)
		indices.append(b + 2)
		indices.append(b + 1)
		indices.append(b + 3)
		indices.append(b + 2)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


static func _build_disc_mesh(radius: float, segments: int) -> ArrayMesh:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var n := Vector3(0.0, 0.0, 1.0)
	verts.append(Vector3.ZERO)
	normals.append(n)
	for i in range(segments + 1):
		var a := (float(i) / float(segments)) * TAU
		verts.append(Vector3(cos(a) * radius, sin(a) * radius, 0.0))
		normals.append(n)
	for i in range(segments):
		indices.append(0)
		indices.append(i + 1)
		indices.append(i + 2)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _setup_scene_nodes() -> void:
	# 1. Camera matching verified Arcade framing
	_camera = Camera3D.new()
	_camera.fov = 42.0
	_camera.near = 0.1
	_camera.far = 120.0
	add_child(_camera)
	_camera.global_position = CAM_POS
	_camera.look_at(CAM_LOOK, Vector3.UP)
	_camera.make_current()

	# 2. Bright gl_compatibility & Vulkan balanced Egyptian Lighting + Canvas Backdrop (zero ACES wash-out!)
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
	env.background_mode = Environment.BG_CANVAS
	env.background_canvas_max_layer = -5
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.84, 0.90, 0.98)
	env.ambient_light_energy = 0.38
	var is_compat := OS.has_feature("web") or RenderingServer.get_current_rendering_method() == "gl_compatibility"
	var init_profile := _get_quality_profile()
	MaterialLib.apply_quality_profile(init_profile)
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED if (is_compat or init_profile == "performance") else Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.85
	_world_env.environment = env
	add_child(_world_env)

	_sun = DirectionalLight3D.new()
	_sun.light_color = Color(1.0, 0.96, 0.88)
	_sun.light_energy = 1.10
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
	fill.light_energy = 0.30
	fill.rotation_degrees = Vector3(-18.0, -140.0, 0.0)
	add_child(fill)

	# 3. Crisp full-screen sRGB Canvas backdrop (rendered behind 3D via BG_CANVAS max_layer=-5!)
	_bg_layer = CanvasLayer.new()
	_bg_layer.name = "ArenaBackdropLayer"
	_bg_layer.layer = -10
	add_child(_bg_layer)

	_bg_rect = TextureRect.new()
	_bg_rect.name = "ArenaBackdropRect"
	_bg_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_bg_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg_layer.add_child(_bg_rect)

	# Shared lightweight annular water-ripple mesh for submerged island/pedestal bases
	_ripple_ring_mesh = _build_annular_ring_mesh(0.45, 0.54, 36, true)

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

	# 5. Royal Cannon (mechanical Blender GLB only — glossy red/blue/gold, decoupled recoil)
	_cannon_pivot = Node3D.new()
	_cannon_pivot.position = CANNON_POS
	_cannon_pivot.scale = Vector3.ONE * CANNON_SCALE
	add_child(_cannon_pivot)

	var cannon_glb := _instantiate_glb("res://assets/arcade/arcade_cannon.glb")
	if cannon_glb != null:
		cannon_glb.rotation_degrees.y = 180.0
		_apply_cannon_materials(cannon_glb)
		# Brighten muzzle lip to royal gold matching p2_01 crown cannon trim
		var muzzle_lip := cannon_glb.find_child("Barrel_Muzzle_Bronze", true, false) as MeshInstance3D
		if muzzle_lip != null and muzzle_lip.mesh != null:
			var gold_m := MaterialLib.get_cannon_material("gold")
			for s in range(muzzle_lip.mesh.get_surface_count()):
				muzzle_lip.set_surface_override_material(s, gold_m)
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
	msm.radius = 0.42
	msm.height = 0.84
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

	# 6. Sleek Discrete-Euler Trajectory Dots (max 16) + Crisp Flat Target Lock Ring + Center Dot
	_traj_dot_mat = StandardMaterial3D.new()
	_traj_dot_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_traj_dot_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_traj_dot_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_traj_dot_mat.render_priority = 6
	_traj_dot_mat.albedo_color = AIM_COLOR_CLEAR
	var shared_dot_mesh := SphereMesh.new()
	shared_dot_mesh.radius = 0.056
	shared_dot_mesh.height = 0.112
	shared_dot_mesh.radial_segments = 12
	shared_dot_mesh.rings = 8
	shared_dot_mesh.material = _traj_dot_mat
	for _i in range(16):
		var dot := MeshInstance3D.new()
		dot.mesh = shared_dot_mesh
		dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		dot.visible = false
		add_child(dot)
		_traj_dots.append(dot)

	_reticle_ring = Node3D.new()
	_reticle_ring.name = "TargetLockRing"

	var reticle_mesh := MeshInstance3D.new()
	_reticle_mat = StandardMaterial3D.new()
	_reticle_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_reticle_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_reticle_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_reticle_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_reticle_mat.render_priority = 7
	_reticle_mat.albedo_color = AIM_COLOR_CLEAR
	reticle_mesh.mesh = _build_annular_ring_mesh(0.155, 0.225, 32, false)
	reticle_mesh.material_override = _reticle_mat
	reticle_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_reticle_ring.add_child(reticle_mesh)

	var center_dot := MeshInstance3D.new()
	_reticle_center_mat = StandardMaterial3D.new()
	_reticle_center_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_reticle_center_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_reticle_center_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_reticle_center_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_reticle_center_mat.render_priority = 8
	_reticle_center_mat.albedo_color = AIM_CENTER_CLEAR
	center_dot.mesh = _build_disc_mesh(0.052, 20)
	center_dot.material_override = _reticle_center_mat
	center_dot.position.z = -0.015
	center_dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_reticle_ring.add_child(center_dot)

	_reticle_ring.visible = false
	add_child(_reticle_ring)

	# Reusable zero-alloc Jolt swept-sphere trajectory query objects
	_traj_sphere_shape = SphereShape3D.new()
	_traj_sphere_shape.radius = BASE_BALL_RADIUS
	_traj_shape_query = PhysicsShapeQueryParameters3D.new()
	_traj_shape_query.shape = _traj_sphere_shape
	_traj_shape_query.collide_with_areas = false
	_traj_shape_query.collide_with_bodies = true


func _make_radial_glow_tex(inner_col: Color, outer_col: Color, sz: int = 128) -> GradientTexture2D:
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	grad.colors = PackedColorArray([
		inner_col,
		Color(inner_col.r, inner_col.g, inner_col.b, inner_col.a * 0.42),
		outer_col,
	])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = sz
	tex.height = sz
	return tex


func _make_rainbow_badge_tex() -> ImageTexture:
	const SZ := 96
	const RAD := 20.0
	var img := Image.create(SZ, SZ, false, Image.FORMAT_RGBA8)
	var stops := [
		Color("#9844ff"),
		Color("#2798ff"),
		Color("#34dc66"),
		Color("#ffe23b"),
		Color("#ff4769"),
	]
	var half := float(SZ) * 0.5
	var inner_half := half - RAD
	for y in range(SZ):
		for x in range(SZ):
			var px := absf(float(x) + 0.5 - half) - inner_half
			var py := absf(float(y) + 0.5 - half) - inner_half
			var dist := Vector2(maxf(px, 0.0), maxf(py, 0.0)).length() + minf(maxf(px, py), 0.0) - RAD
			var alpha := clampf(0.5 - dist, 0.0, 1.0)
			if alpha <= 0.001:
				img.set_pixel(x, y, Color(0.0, 0.0, 0.0, 0.0))
				continue
			var t := clampf((float(x) + float(y)) / float(2 * (SZ - 1)), 0.0, 1.0)
			var seg := t * float(stops.size() - 1)
			var idx := mini(int(floor(seg)), stops.size() - 2)
			var frac := seg - float(idx)
			var col: Color = (stops[idx] as Color).lerp(stops[idx + 1] as Color, frac)
			col.a = alpha
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)


func _make_candy_button(
	text: String,
	bg: Color,
	border_col: Color = Color("#ffd859"),
	font_sz: int = 30,
	radius: int = 30,
	min_sz: Vector2 = Vector2(180.0, 88.0),
	outline_col: Color = Color(0.04, 0.14, 0.34, 0.90),
	outline_sz: int = 6,
	text_col: Color = Color.WHITE
) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = min_sz
	var is_ar := _is_rtl()
	var f: Font = UiTheme.get_font("ar" if is_ar else "en", 700)
	if f != null:
		btn.add_theme_font_override("font", f)
	btn.add_theme_font_size_override("font_size", font_sz)
	btn.add_theme_color_override("font_color", text_col)
	btn.add_theme_color_override("font_hover_color", text_col)
	btn.add_theme_color_override("font_pressed_color", text_col)
	btn.add_theme_color_override("font_disabled_color", Color(0.82, 0.86, 0.92, 0.80))
	btn.add_theme_color_override("font_outline_color", outline_col)
	btn.add_theme_constant_override("outline_size", outline_sz)

	var lip_col := bg.darkened(0.46)
	lip_col.a = 0.96
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border_col
	sb.border_width_left = 4
	sb.border_width_top = 4
	sb.border_width_right = 4
	sb.border_width_bottom = 9
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 10
	sb.content_margin_bottom = 14
	sb.shadow_color = lip_col
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0.0, 5.0)
	sb.anti_aliasing = true

	var sb_h := sb.duplicate() as StyleBoxFlat
	sb_h.bg_color = bg.lightened(0.08)
	var sb_p := sb.duplicate() as StyleBoxFlat
	sb_p.bg_color = bg.darkened(0.08)
	sb_p.border_width_bottom = 5
	var sb_d := sb.duplicate() as StyleBoxFlat
	sb_d.bg_color = Color(0.42, 0.48, 0.58, 0.85)
	sb_d.border_color = Color(0.68, 0.74, 0.82, 0.72)

	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_stylebox_override("hover", sb_h)
	btn.add_theme_stylebox_override("pressed", sb_p)
	btn.add_theme_stylebox_override("focus", sb_h)
	btn.add_theme_stylebox_override("disabled", sb_d)
	UiTheme.add_top_gloss(btn, 0.42, maxi(12, radius - 6), 0.24, 14.0, 7.0)
	return btn


func _find_app_shell() -> Node:
	var cur: Node = get_parent()
	while cur != null:
		if cur.has_method("open_tab") and cur.has_method("exit_arena"):
			return cur
		cur = cur.get_parent()
	return null


func _on_kingdom_shortcut_pressed() -> void:
	_play_sfx("ui_click")
	if is_paused():
		set_paused(false)
	if request_open_kingdom.get_connections().size() > 0:
		request_open_kingdom.emit()
		return
	var shell := _find_app_shell()
	if shell != null and is_instance_valid(shell):
		shell.call("exit_arena", "nav_kingdom")
	else:
		request_exit_home.emit()


func _build_hud() -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.name = "ArenaHudLayer"
	_hud_layer.layer = 5
	add_child(_hud_layer)

	var root_ctl := Control.new()
	_hud_root = root_ctl
	root_ctl.name = "ArenaHudRoot"
	root_ctl.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_ctl.layout_direction = Control.LAYOUT_DIRECTION_LTR
	root_ctl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctl.theme = UiTheme.build_app_theme(_is_rtl())
	_hud_layer.add_child(root_ctl)

	# ==================== TOP BAR (Exact p2_01_lv11_twin_islands_aim.png parity!) ====================
	# 1. Top-Left: Round crimson/ruby Gear button with gold rim & ico_gear_3d.png
	_btn_settings = Button.new()
	_btn_settings.name = "BtnPause"
	_btn_settings.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_btn_settings.offset_left = 30.0
	_btn_settings.offset_top = 30.0
	_btn_settings.offset_right = 152.0
	_btn_settings.offset_bottom = 152.0
	var gear_sb := StyleBoxFlat.new()
	gear_sb.bg_color = Color("#a81235")
	gear_sb.border_color = Color("#ffd859")
	gear_sb.set_border_width_all(6)
	gear_sb.set_corner_radius_all(61)
	gear_sb.shadow_color = Color(0.24, 0.02, 0.08, 0.56)
	gear_sb.shadow_size = 7
	gear_sb.shadow_offset = Vector2(0.0, 5.0)
	gear_sb.anti_aliasing = true
	var gear_h := gear_sb.duplicate() as StyleBoxFlat
	gear_h.bg_color = Color("#c81a44")
	_btn_settings.add_theme_stylebox_override("normal", gear_sb)
	_btn_settings.add_theme_stylebox_override("hover", gear_h)
	_btn_settings.add_theme_stylebox_override("pressed", gear_sb)
	_btn_settings.add_theme_stylebox_override("focus", gear_h)
	_btn_settings.text = ""
	_btn_settings.pressed.connect(func():
		_play_sfx("ui_click")
		set_paused(not is_paused())
	)
	var gear_ico := TextureRect.new()
	gear_ico.name = "GearIcon"
	gear_ico.texture = _get_tex("res://assets/arcade/ico_gear_3d.png")
	gear_ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	gear_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	gear_ico.set_anchors_preset(Control.PRESET_FULL_RECT)
	gear_ico.offset_left = 18.0
	gear_ico.offset_top = 18.0
	gear_ico.offset_right = -18.0
	gear_ico.offset_bottom = -18.0
	gear_ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_btn_settings.add_child(gear_ico)
	root_ctl.add_child(_btn_settings)

	# 2. Top-Center: Royal-navy rounded pill with gold border reading 'الدور X' / 'Level X'
	var level_wrap := CenterContainer.new()
	level_wrap.name = "TopCenterLevelWrap"
	level_wrap.set_anchors_preset(Control.PRESET_TOP_WIDE)
	level_wrap.offset_left = 190.0
	level_wrap.offset_right = -270.0
	level_wrap.offset_top = 36.0
	level_wrap.offset_bottom = 124.0
	level_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctl.add_child(level_wrap)

	_lbl_level = Label.new()
	_lbl_level.name = "LevelPill"
	_lbl_level.text = "الدور 1"
	_lbl_level.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_level.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lbl_level.custom_minimum_size = Vector2(204.0, 78.0)
	_lbl_level.add_theme_font_size_override("font_size", 38)
	_lbl_level.add_theme_color_override("font_color", Color.WHITE)
	_lbl_level.add_theme_color_override("font_outline_color", Color("#051440"))
	_lbl_level.add_theme_constant_override("outline_size", 6)
	_lbl_level.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lvl_sb := StyleBoxFlat.new()
	lvl_sb.bg_color = Color("#0c2a75")
	lvl_sb.border_color = Color("#ffd84f")
	lvl_sb.set_border_width_all(4)
	lvl_sb.set_corner_radius_all(34)
	lvl_sb.content_margin_left = 26
	lvl_sb.content_margin_right = 26
	lvl_sb.content_margin_top = 6
	lvl_sb.content_margin_bottom = 8
	lvl_sb.shadow_color = Color(0.02, 0.06, 0.18, 0.42)
	lvl_sb.shadow_size = 6
	lvl_sb.shadow_offset = Vector2(0.0, 4.0)
	lvl_sb.anti_aliasing = true
	_lbl_level.add_theme_stylebox_override("normal", lvl_sb)
	level_wrap.add_child(_lbl_level)

	# 3. Top-Right: Crisp white-welled ruby 'الكرات' (Balls) card + compact sky-blue Kingdom shortcut button
	var top_right := HBoxContainer.new()
	top_right.name = "TopRightHudGroup"
	top_right.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	top_right.layout_direction = Control.LAYOUT_DIRECTION_LTR
	top_right.offset_left = -352.0
	top_right.offset_right = -26.0
	top_right.offset_top = 24.0
	top_right.offset_bottom = 186.0
	top_right.alignment = BoxContainer.ALIGNMENT_END
	top_right.add_theme_constant_override("separation", 16)
	top_right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctl.add_child(top_right)

	var balls_card := PanelContainer.new()
	balls_card.name = "BallsCard"
	balls_card.custom_minimum_size = Vector2(168.0, 124.0)
	balls_card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	balls_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bcard_sb := StyleBoxFlat.new()
	bcard_sb.bg_color = Color("#9f1030")
	bcard_sb.border_color = Color("#ffd859")
	bcard_sb.set_border_width_all(5)
	bcard_sb.border_width_bottom = 7
	bcard_sb.set_corner_radius_all(30)
	bcard_sb.content_margin_left = 10
	bcard_sb.content_margin_right = 10
	bcard_sb.content_margin_top = 3
	bcard_sb.content_margin_bottom = 8
	bcard_sb.shadow_color = Color(0.24, 0.02, 0.08, 0.50)
	bcard_sb.shadow_size = 7
	bcard_sb.shadow_offset = Vector2(0.0, 5.0)
	bcard_sb.anti_aliasing = true
	balls_card.add_theme_stylebox_override("panel", bcard_sb)
	top_right.add_child(balls_card)

	var bc_vbox := VBoxContainer.new()
	bc_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	bc_vbox.add_theme_constant_override("separation", 1)
	bc_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	balls_card.add_child(bc_vbox)

	_lbl_balls_title = Label.new()
	_lbl_balls_title.name = "BallsTitleLabel"
	_lbl_balls_title.text = "الكرات"
	_lbl_balls_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_balls_title.add_theme_font_size_override("font_size", 24)
	_lbl_balls_title.add_theme_color_override("font_color", Color.WHITE)
	_lbl_balls_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bc_vbox.add_child(_lbl_balls_title)

	var balls_num_box := PanelContainer.new()
	balls_num_box.name = "BallsWell"
	balls_num_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	balls_num_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bnum_sb := StyleBoxFlat.new()
	bnum_sb.bg_color = Color("#ffffff")
	bnum_sb.border_color = Color("#f5d6de")
	bnum_sb.set_border_width_all(2)
	bnum_sb.set_corner_radius_all(20)
	bnum_sb.content_margin_left = 8
	bnum_sb.content_margin_right = 8
	bnum_sb.content_margin_top = 0
	bnum_sb.content_margin_bottom = 0
	bnum_sb.anti_aliasing = true
	balls_num_box.add_theme_stylebox_override("panel", bnum_sb)
	bc_vbox.add_child(balls_num_box)

	_lbl_balls = Label.new()
	_lbl_balls.name = "BallsCountLabel"
	_lbl_balls.text = "20"
	_lbl_balls.text_direction = Control.TEXT_DIRECTION_LTR
	_lbl_balls.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_balls.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lbl_balls.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var num_font: Font = UiTheme.get_numeric_font(700)
	if num_font != null:
		_lbl_balls.add_theme_font_override("font", num_font)
	_lbl_balls.add_theme_font_size_override("font_size", 58)
	_lbl_balls.add_theme_color_override("font_color", Color("#fff6f8"))
	_lbl_balls.add_theme_color_override("font_outline_color", Color("#7f0a25"))
	_lbl_balls.add_theme_constant_override("outline_size", 12)
	_lbl_balls.add_theme_color_override("font_shadow_color", Color(0.32, 0.02, 0.10, 0.45))
	_lbl_balls.add_theme_constant_override("shadow_offset_x", 0)
	_lbl_balls.add_theme_constant_override("shadow_offset_y", 2)
	balls_num_box.add_child(_lbl_balls)

	# Compact square rounded sky-blue/gold Kingdom shortcut button immediately to right of Balls card
	var kingdom_wrap := MarginContainer.new()
	kingdom_wrap.add_theme_constant_override("margin_top", 4)
	kingdom_wrap.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	kingdom_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_right.add_child(kingdom_wrap)

	_btn_kingdom_shortcut = Button.new()
	_btn_kingdom_shortcut.name = "BtnKingdomShortcut"
	_btn_kingdom_shortcut.custom_minimum_size = Vector2(118.0, 118.0)
	var king_sb := StyleBoxFlat.new()
	king_sb.bg_color = Color("#98e8f8")
	king_sb.border_color = Color("#ffd84f")
	king_sb.set_border_width_all(5)
	king_sb.border_width_bottom = 8
	king_sb.set_corner_radius_all(28)
	king_sb.shadow_color = Color(0.05, 0.24, 0.34, 0.52)
	king_sb.shadow_size = 6
	king_sb.shadow_offset = Vector2(0.0, 4.0)
	king_sb.anti_aliasing = true
	var king_h := king_sb.duplicate() as StyleBoxFlat
	king_h.bg_color = Color("#b8f2ff")
	_btn_kingdom_shortcut.add_theme_stylebox_override("normal", king_sb)
	_btn_kingdom_shortcut.add_theme_stylebox_override("hover", king_h)
	_btn_kingdom_shortcut.add_theme_stylebox_override("pressed", king_sb)
	_btn_kingdom_shortcut.add_theme_stylebox_override("focus", king_h)
	_btn_kingdom_shortcut.text = ""
	UiTheme.add_top_gloss(_btn_kingdom_shortcut, 0.42, 20, 0.35, 8.0, 6.0)
	var king_ico := TextureRect.new()
	king_ico.name = "KingdomIcon"
	king_ico.texture = _get_tex("res://assets/icons/nav_kingdom.png")
	king_ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	king_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	king_ico.set_anchors_preset(Control.PRESET_FULL_RECT)
	king_ico.offset_left = 12.0
	king_ico.offset_top = 12.0
	king_ico.offset_right = -12.0
	king_ico.offset_bottom = -12.0
	king_ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_btn_kingdom_shortcut.add_child(king_ico)
	_btn_kingdom_shortcut.pressed.connect(_on_kingdom_shortcut_pressed)
	kingdom_wrap.add_child(_btn_kingdom_shortcut)

	# ==================== 4 BOTTOM-CORNER CIRCULAR 3D BOOSTERS (Exact p2_01 parity!) ====================
	# Bottom-Left: Bomb/Mega (upper) & Rocket (lower)
	_add_booster_button(root_ctl, "bomb", "res://assets/icons/ico_mega.png", true, -206.0)
	_add_booster_button(root_ctl, "rocket", "res://assets/icons/ico_rocket.png", true, -44.0)
	# Bottom-Right: Triple (upper) & Star (lower)
	_add_booster_button(root_ctl, "triple", "res://assets/icons/ico_triple.png", false, -206.0)
	_add_booster_button(root_ctl, "mega", "res://assets/icons/ico_star.png", false, -44.0)

	# ==================== PAUSE / SETTINGS MODAL (Real Physics Freeze + Reduce Motion) ====================
	_pause_backdrop = ColorRect.new()
	_pause_backdrop.name = "PauseBackdrop"
	_pause_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_backdrop.color = Color(0.03, 0.06, 0.16, 0.78)
	_pause_backdrop.visible = false
	root_ctl.add_child(_pause_backdrop)

	_pause_center = CenterContainer.new()
	_pause_center.name = "PauseCenter"
	_pause_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pause_center.visible = false
	root_ctl.add_child(_pause_center)

	_settings_drawer = PanelContainer.new()
	_settings_drawer.name = "PauseModal"
	_settings_drawer.custom_minimum_size = Vector2(740.0, 0.0)
	_settings_drawer.visible = false
	var pause_card_sb := StyleBoxFlat.new()
	pause_card_sb.bg_color = Color("#a8123c")
	pause_card_sb.border_color = Color("#ffd84a")
	pause_card_sb.set_border_width_all(6)
	pause_card_sb.set_corner_radius_all(44)
	pause_card_sb.content_margin_left = 30
	pause_card_sb.content_margin_right = 30
	pause_card_sb.content_margin_top = 26
	pause_card_sb.content_margin_bottom = 28
	pause_card_sb.shadow_color = Color(0.02, 0.04, 0.12, 0.60)
	pause_card_sb.shadow_size = 18
	pause_card_sb.shadow_offset = Vector2(0.0, 10.0)
	pause_card_sb.anti_aliasing = true
	_settings_drawer.add_theme_stylebox_override("panel", pause_card_sb)
	_pause_center.add_child(_settings_drawer)

	var dr_vbox := VBoxContainer.new()
	dr_vbox.add_theme_constant_override("separation", 16)
	_settings_drawer.add_child(dr_vbox)

	# Pause Header Row with Title + 3D Close X button
	var pause_head := Control.new()
	pause_head.custom_minimum_size = Vector2(0.0, 74.0)
	dr_vbox.add_child(pause_head)

	_lbl_pause_title = Label.new()
	_lbl_pause_title.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lbl_pause_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_pause_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lbl_pause_title.add_theme_font_size_override("font_size", 48)
	_lbl_pause_title.add_theme_color_override("font_color", Color.WHITE)
	_lbl_pause_title.add_theme_color_override("font_outline_color", Color("#5e041e"))
	_lbl_pause_title.add_theme_constant_override("outline_size", 10)
	pause_head.add_child(_lbl_pause_title)

	var btn_pause_x := Button.new()
	btn_pause_x.name = "BtnPauseCloseX"
	btn_pause_x.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	btn_pause_x.offset_left = -74.0
	btn_pause_x.offset_right = 0.0
	btn_pause_x.offset_top = 0.0
	btn_pause_x.offset_bottom = 74.0
	var x_sb := StyleBoxFlat.new()
	x_sb.bg_color = Color("#dc1834")
	x_sb.border_color = Color("#ffd84a")
	x_sb.set_border_width_all(4)
	x_sb.set_corner_radius_all(37)
	x_sb.shadow_color = Color(0.28, 0.02, 0.06, 0.55)
	x_sb.shadow_size = 5
	x_sb.shadow_offset = Vector2(0.0, 3.0)
	btn_pause_x.add_theme_stylebox_override("normal", x_sb)
	btn_pause_x.add_theme_stylebox_override("hover", x_sb)
	btn_pause_x.add_theme_stylebox_override("pressed", x_sb)
	btn_pause_x.add_theme_stylebox_override("focus", x_sb)
	var x_ico := TextureRect.new()
	x_ico.texture = _get_tex("res://assets/arcade/ico_close_x_3d.png")
	x_ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	x_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	x_ico.set_anchors_preset(Control.PRESET_FULL_RECT)
	x_ico.offset_left = 12.0
	x_ico.offset_top = 12.0
	x_ico.offset_right = -12.0
	x_ico.offset_bottom = -12.0
	x_ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn_pause_x.add_child(x_ico)
	btn_pause_x.pressed.connect(func():
		_play_sfx("ui_click")
		set_paused(false)
	)
	pause_head.add_child(btn_pause_x)

	# Cream inner surface inside Pause card for high brightness & clarity
	var pause_inner := PanelContainer.new()
	var pi_sb := StyleBoxFlat.new()
	pi_sb.bg_color = Color("#fff5e6")
	pi_sb.set_corner_radius_all(28)
	pi_sb.content_margin_left = 22
	pi_sb.content_margin_right = 22
	pi_sb.content_margin_top = 20
	pi_sb.content_margin_bottom = 20
	pause_inner.add_theme_stylebox_override("panel", pi_sb)
	dr_vbox.add_child(pause_inner)

	var pi_vbox := VBoxContainer.new()
	pi_vbox.add_theme_constant_override("separation", 14)
	pause_inner.add_child(pi_vbox)

	_lbl_gold = _make_pill_label("2,500", Color("#d98b06"), 26, 3, 22)
	pi_vbox.add_child(_lbl_gold)

	var prefs_row := HBoxContainer.new()
	prefs_row.add_theme_constant_override("separation", 14)
	pi_vbox.add_child(prefs_row)

	_btn_pause_sound = _make_candy_button(_tr_text("sound_on"), Color("#1b78e8"), Color("#ffd859"), 24, 22, Vector2(0.0, 74.0))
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

	_btn_lang = _make_candy_button("EN", Color("#8734eb"), Color("#ffd859"), 24, 22, Vector2(0.0, 74.0))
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

	_btn_pause_quality = _make_candy_button(_tr_text("quality_balanced"), Color("#1152c4"), Color("#ffd859"), 24, 22, Vector2(0.0, 72.0))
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
	pi_vbox.add_child(_btn_pause_quality)

	_btn_pause_reduce_motion = _make_candy_button(_tr_text("reduce_motion_off"), Color("#1668b8"), Color("#ffd859"), 24, 22, Vector2(0.0, 72.0))
	_btn_pause_reduce_motion.name = "BtnPauseReduceMotion"
	_btn_pause_reduce_motion.pressed.connect(func():
		_play_sfx("ui_click")
		var gs := _gs()
		if gs != null and gs.has_method("set_reduce_motion"):
			gs.call("set_reduce_motion", not _is_reduce_motion())
		_refresh_hud()
	)
	pi_vbox.add_child(_btn_pause_reduce_motion)

	var nav_row := HBoxContainer.new()
	nav_row.add_theme_constant_override("separation", 14)
	pi_vbox.add_child(nav_row)

	_btn_restart = _make_candy_button(_tr_text("restart"), Color("#df284c"), Color("#ffd859"), 26, 22, Vector2(0.0, 74.0))
	_btn_restart.name = "BtnPauseRestart"
	_btn_restart.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_restart.pressed.connect(func():
		_play_sfx("ui_click")
		load_level(current_level_id, false)
	)
	nav_row.add_child(_btn_restart)

	_btn_pause_home = _make_candy_button(_tr_text("home"), Color("#1a66d8"), Color("#ffd859"), 26, 22, Vector2(0.0, 74.0))
	_btn_pause_home.name = "BtnPauseHome"
	_btn_pause_home.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_pause_home.pressed.connect(func():
		_play_sfx("ui_click")
		set_paused(false)
		request_exit_home.emit()
	)
	nav_row.add_child(_btn_pause_home)

	# Compact level navigation row (strictly guarded by highest_unlocked_level!)
	var lvl_row := HBoxContainer.new()
	lvl_row.add_theme_constant_override("separation", 12)
	pi_vbox.add_child(lvl_row)

	_btn_prev_level = _make_candy_button("السابق", Color("#17469e"), Color("#ffd859"), 22, 18, Vector2(0.0, 60.0))
	_btn_prev_level.name = "BtnPausePrevLevel"
	_btn_prev_level.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_prev_level.pressed.connect(func():
		_play_sfx("ui_click")
		load_level(maxi(1, current_level_id - 1), false)
	)
	lvl_row.add_child(_btn_prev_level)

	_btn_next_level = _make_candy_button("التالي", Color("#17469e"), Color("#ffd859"), 22, 18, Vector2(0.0, 60.0))
	_btn_next_level.name = "BtnPauseNextLevel"
	_btn_next_level.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_next_level.pressed.connect(func():
		_play_sfx("ui_click")
		var gs_n := _gs()
		var max_lv := int(gs_n.get("highest_unlocked_level")) if gs_n != null else current_level_id
		if current_level_id < max_lv:
			load_level(current_level_id + 1, false)
	)
	lvl_row.add_child(_btn_next_level)

	# Primary glossy Emerald Resume button below inner card
	_btn_close_drawer = _make_candy_button(_tr_text("resume"), Color("#24c91f"), Color("#ffd859"), 34, 30, Vector2(0.0, 92.0), Color("#0b5706"), 8)
	_btn_close_drawer.name = "BtnPauseResume"
	_btn_close_drawer.pressed.connect(func():
		_play_sfx("ui_click")
		set_paused(false)
	)
	dr_vbox.add_child(_btn_close_drawer)

	# ==================== FULL-SCREEN VICTORY OVERLAY (Exact bl_16_win_ahsen_ar.png parity!) ====================
	_build_victory_overlay(root_ctl)

	# ==================== DEFEAT OVERLAY (Exact bl_13_arcade_lose_rescue.png parity!) ====================
	_build_defeat_overlay(root_ctl)

	# ==================== NEW ITEM UNLOCKED OVERLAY (Exact v8_unlock_woodbox.png parity!) ====================
	_build_unlock_overlay(root_ctl)


func _build_victory_overlay(parent_ctl: Control) -> void:
	_victory_overlay = Control.new()
	_victory_overlay.name = "VictoryOverlay"
	_victory_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_victory_overlay.layout_direction = Control.LAYOUT_DIRECTION_LTR
	_victory_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_victory_overlay.visible = false
	parent_ctl.add_child(_victory_overlay)

	# Full-screen dark celebration backdrop (NO big navy modal box!)
	var v_bg := ColorRect.new()
	v_bg.name = "VictoryBackdrop"
	v_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	v_bg.color = Color(0.02, 0.05, 0.13, 0.90)
	v_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_victory_overlay.add_child(v_bg)

	var v_center := CenterContainer.new()
	v_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	v_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_victory_overlay.add_child(v_center)

	var v_vbox := VBoxContainer.new()
	v_vbox.name = "VictoryStack"
	v_vbox.custom_minimum_size = Vector2(920.0, 0.0)
	v_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	v_vbox.add_theme_constant_override("separation", 18)
	v_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v_center.add_child(v_vbox)

	# 1. Huge 3D 'أحسنت!' banner (AR) / bold styled 'WELL DONE!' (EN)
	_victory_banner = TextureRect.new()
	_victory_banner.name = "VictoryBannerAr"
	_victory_banner.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_victory_banner.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_victory_banner.texture = _get_tex("res://assets/arcade/title_ahsen_ar.png")
	_victory_banner.custom_minimum_size = Vector2(840.0, 355.0)
	_victory_banner.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_victory_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v_vbox.add_child(_victory_banner)

	_lbl_victory_title_en = Label.new()
	_lbl_victory_title_en.name = "VictoryTitleEn"
	_lbl_victory_title_en.text = "WELL DONE!"
	_lbl_victory_title_en.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var en_f: Font = UiTheme.get_font("en", 700)
	if en_f != null:
		_lbl_victory_title_en.add_theme_font_override("font", en_f)
	_lbl_victory_title_en.add_theme_font_size_override("font_size", 96)
	_lbl_victory_title_en.add_theme_color_override("font_color", Color("#ffe388"))
	_lbl_victory_title_en.add_theme_color_override("font_outline_color", Color("#065756"))
	_lbl_victory_title_en.add_theme_constant_override("outline_size", 16)
	_lbl_victory_title_en.add_theme_color_override("font_shadow_color", Color("#023030"))
	_lbl_victory_title_en.add_theme_constant_override("shadow_offset_y", 8)
	_lbl_victory_title_en.visible = false
	v_vbox.add_child(_lbl_victory_title_en)

	# 2. 3 Jewel Stars (middle star larger & raised!)
	_victory_stars_hbox = HBoxContainer.new()
	_victory_stars_hbox.name = "VictoryStars"
	_victory_stars_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_victory_stars_hbox.add_theme_constant_override("separation", 20)
	_victory_stars_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v_vbox.add_child(_victory_stars_hbox)

	var star_tex := _get_tex("res://assets/icons/ico_star.png")
	_victory_star_icons.clear()
	for s_idx in range(3):
		var star_wrap := MarginContainer.new()
		star_wrap.size_flags_vertical = Control.SIZE_SHRINK_END
		star_wrap.add_theme_constant_override("margin_bottom", 28 if s_idx == 1 else 0)
		star_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var srect := TextureRect.new()
		srect.name = "VictoryStar_%d" % s_idx
		srect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		srect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		srect.texture = star_tex
		var s_dim := 146.0 if s_idx == 1 else 112.0
		srect.custom_minimum_size = Vector2(s_dim, s_dim)
		srect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		star_wrap.add_child(srect)
		_victory_stars_hbox.add_child(star_wrap)
		_victory_star_icons.append(srect)

	# 3. Gold Coin Pile Showcase + radial glow + bold Fredoka outlined reward number underneath
	var gold_showcase := Control.new()
	gold_showcase.name = "VictoryGoldShowcase"
	gold_showcase.custom_minimum_size = Vector2(440.0, 324.0)
	gold_showcase.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	gold_showcase.layout_direction = Control.LAYOUT_DIRECTION_LTR
	gold_showcase.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v_vbox.add_child(gold_showcase)

	var coin_glow := TextureRect.new()
	coin_glow.name = "VictoryGoldGlow"
	coin_glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin_glow.stretch_mode = TextureRect.STRETCH_SCALE
	coin_glow.texture = _make_radial_glow_tex(Color(1.0, 0.88, 0.36, 0.62), Color(1.0, 0.74, 0.12, 0.0), 128)
	coin_glow.set_anchors_preset(Control.PRESET_FULL_RECT)
	coin_glow.offset_left = 20.0
	coin_glow.offset_top = -18.0
	coin_glow.offset_right = -20.0
	coin_glow.offset_bottom = 18.0
	coin_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gold_showcase.add_child(coin_glow)

	_victory_gold_icon = TextureRect.new()
	_victory_gold_icon.name = "VictoryGoldStack"
	_victory_gold_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_victory_gold_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_victory_gold_icon.texture = _get_tex("res://assets/icons/ico_gold_stack.png")
	_victory_gold_icon.set_anchors_preset(Control.PRESET_FULL_RECT)
	_victory_gold_icon.offset_left = 82.0
	_victory_gold_icon.offset_top = 0.0
	_victory_gold_icon.offset_right = -82.0
	_victory_gold_icon.offset_bottom = -64.0
	_victory_gold_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gold_showcase.add_child(_victory_gold_icon)

	_lbl_victory_gold_amt = Label.new()
	_lbl_victory_gold_amt.name = "VictoryGoldAmount"
	_lbl_victory_gold_amt.text = "231"
	_lbl_victory_gold_amt.text_direction = Control.TEXT_DIRECTION_LTR
	_lbl_victory_gold_amt.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_lbl_victory_gold_amt.offset_top = -100.0
	_lbl_victory_gold_amt.offset_bottom = 8.0
	_lbl_victory_gold_amt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_victory_gold_amt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var gnum_f: Font = UiTheme.get_numeric_font(700)
	if gnum_f != null:
		_lbl_victory_gold_amt.add_theme_font_override("font", gnum_f)
	_lbl_victory_gold_amt.add_theme_font_size_override("font_size", 90)
	_lbl_victory_gold_amt.add_theme_color_override("font_color", Color.WHITE)
	_lbl_victory_gold_amt.add_theme_color_override("font_outline_color", Color("#9a4700"))
	_lbl_victory_gold_amt.add_theme_constant_override("outline_size", 18)
	_lbl_victory_gold_amt.add_theme_color_override("font_shadow_color", Color(0.28, 0.12, 0.0, 0.55))
	_lbl_victory_gold_amt.add_theme_constant_override("shadow_offset_y", 4)
	_lbl_victory_gold_amt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gold_showcase.add_child(_lbl_victory_gold_amt)

	# 4. Two sleek dark-navy gold-rimmed reward capsules side-by-side (+XP & +gems)
	var capsules_row := HBoxContainer.new()
	capsules_row.name = "VictoryRewardCapsules"
	capsules_row.alignment = BoxContainer.ALIGNMENT_CENTER
	capsules_row.layout_direction = Control.LAYOUT_DIRECTION_LTR
	capsules_row.add_theme_constant_override("separation", 24)
	capsules_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v_vbox.add_child(capsules_row)

	var cap_sb := StyleBoxFlat.new()
	cap_sb.bg_color = Color(0.03, 0.17, 0.22, 0.94)
	cap_sb.border_color = Color("#ffd84f")
	cap_sb.set_border_width_all(4)
	cap_sb.set_corner_radius_all(34)
	cap_sb.content_margin_left = 22
	cap_sb.content_margin_right = 26
	cap_sb.content_margin_top = 10
	cap_sb.content_margin_bottom = 10
	cap_sb.anti_aliasing = true

	_victory_xp_capsule = PanelContainer.new()
	_victory_xp_capsule.name = "VictoryXpCapsule"
	_victory_xp_capsule.add_theme_stylebox_override("panel", cap_sb)
	var xp_hb := HBoxContainer.new()
	xp_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	xp_hb.layout_direction = Control.LAYOUT_DIRECTION_LTR
	xp_hb.add_theme_constant_override("separation", 10)
	var xp_ico := TextureRect.new()
	xp_ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	xp_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	xp_ico.texture = _get_tex("res://assets/icons/ico_royal_seal.png")
	xp_ico.custom_minimum_size = Vector2(44.0, 44.0)
	xp_hb.add_child(xp_ico)
	_lbl_victory_xp = Label.new()
	_lbl_victory_xp.text = "+90 XP"
	_lbl_victory_xp.text_direction = Control.TEXT_DIRECTION_LTR
	if gnum_f != null:
		_lbl_victory_xp.add_theme_font_override("font", gnum_f)
	_lbl_victory_xp.add_theme_font_size_override("font_size", 32)
	_lbl_victory_xp.add_theme_color_override("font_color", Color("#fff6c9"))
	xp_hb.add_child(_lbl_victory_xp)
	_victory_xp_capsule.add_child(xp_hb)
	capsules_row.add_child(_victory_xp_capsule)

	_victory_gems_capsule = PanelContainer.new()
	_victory_gems_capsule.name = "VictoryGemsCapsule"
	_victory_gems_capsule.add_theme_stylebox_override("panel", cap_sb)
	var gem_hb := HBoxContainer.new()
	gem_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	gem_hb.layout_direction = Control.LAYOUT_DIRECTION_LTR
	gem_hb.add_theme_constant_override("separation", 10)
	var gem_ico := TextureRect.new()
	gem_ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	gem_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	gem_ico.texture = _get_tex("res://assets/icons/icon_diamond.png")
	gem_ico.custom_minimum_size = Vector2(44.0, 44.0)
	gem_hb.add_child(gem_ico)
	_lbl_victory_gems = Label.new()
	_lbl_victory_gems.text = "+2"
	_lbl_victory_gems.text_direction = Control.TEXT_DIRECTION_LTR
	if gnum_f != null:
		_lbl_victory_gems.add_theme_font_override("font", gnum_f)
	_lbl_victory_gems.add_theme_font_size_override("font_size", 32)
	_lbl_victory_gems.add_theme_color_override("font_color", Color("#fff6c9"))
	gem_hb.add_child(_lbl_victory_gems)
	_victory_gems_capsule.add_child(gem_hb)
	capsules_row.add_child(_victory_gems_capsule)

	# 5. Crimson/ruby rounded progress card with gold rim + glossy green bar + glowing 3D unlock preview badge
	_victory_progress_card = PanelContainer.new()
	_victory_progress_card.name = "VictoryProgressCard"
	_victory_progress_card.custom_minimum_size = Vector2(860.0, 0.0)
	_victory_progress_card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var prog_card_sb := StyleBoxFlat.new()
	prog_card_sb.bg_color = Color("#a8103a")
	prog_card_sb.border_color = Color("#ffd64a")
	prog_card_sb.set_border_width_all(6)
	prog_card_sb.set_corner_radius_all(44)
	prog_card_sb.content_margin_left = 34
	prog_card_sb.content_margin_right = 34
	prog_card_sb.content_margin_top = 24
	prog_card_sb.content_margin_bottom = 26
	prog_card_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	prog_card_sb.shadow_size = 14
	prog_card_sb.shadow_offset = Vector2(0.0, 8.0)
	prog_card_sb.anti_aliasing = true
	_victory_progress_card.add_theme_stylebox_override("panel", prog_card_sb)
	v_vbox.add_child(_victory_progress_card)

	var pc_vbox := VBoxContainer.new()
	pc_vbox.add_theme_constant_override("separation", 18)
	_victory_progress_card.add_child(pc_vbox)

	_lbl_victory_prog_title = Label.new()
	_lbl_victory_prog_title.name = "VictoryProgressTitle"
	_lbl_victory_prog_title.text = "أكمل الأدوار لفتح عنصر جديد!"
	_lbl_victory_prog_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_victory_prog_title.add_theme_font_size_override("font_size", 36)
	_lbl_victory_prog_title.add_theme_color_override("font_color", Color.WHITE)
	_lbl_victory_prog_title.add_theme_color_override("font_shadow_color", Color("#59041f"))
	_lbl_victory_prog_title.add_theme_constant_override("shadow_offset_y", 3)
	pc_vbox.add_child(_lbl_victory_prog_title)

	var track_host := Control.new()
	track_host.name = "VictoryProgressHost"
	track_host.custom_minimum_size = Vector2(780.0, 118.0)
	track_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	track_host.layout_direction = Control.LAYOUT_DIRECTION_LTR
	pc_vbox.add_child(track_host)

	# Purple gold-rimmed progress track anchored across left 88% of track_host
	var prog_track := Panel.new()
	prog_track.name = "VictoryProgressTrack"
	prog_track.anchor_left = 0.0
	prog_track.anchor_right = 1.0
	prog_track.anchor_top = 0.5
	prog_track.anchor_bottom = 0.5
	prog_track.offset_left = 0.0
	prog_track.offset_right = -64.0
	prog_track.offset_top = -30.0
	prog_track.offset_bottom = 30.0
	var track_sb := StyleBoxFlat.new()
	track_sb.bg_color = Color("#421285")
	track_sb.border_color = Color("#ffd64a")
	track_sb.set_border_width_all(5)
	track_sb.set_corner_radius_all(30)
	track_sb.anti_aliasing = true
	prog_track.add_theme_stylebox_override("panel", track_sb)
	track_host.add_child(prog_track)

	# Glossy green fill bar inside track
	_victory_prog_fill = Panel.new()
	_victory_prog_fill.name = "VictoryProgressFill"
	_victory_prog_fill.anchor_left = 0.0
	_victory_prog_fill.anchor_top = 0.0
	_victory_prog_fill.anchor_bottom = 1.0
	_victory_prog_fill.anchor_right = 0.34
	_victory_prog_fill.offset_left = 5.0
	_victory_prog_fill.offset_top = 5.0
	_victory_prog_fill.offset_right = -5.0
	_victory_prog_fill.offset_bottom = -5.0
	var fill_sb := StyleBoxFlat.new()
	fill_sb.bg_color = Color("#2ad43a")
	fill_sb.set_corner_radius_all(24)
	fill_sb.anti_aliasing = true
	_victory_prog_fill.add_theme_stylebox_override("panel", fill_sb)
	UiTheme.add_top_gloss(_victory_prog_fill, 0.45, 20, 0.34, 8.0, 4.0)
	prog_track.add_child(_victory_prog_fill)

	_lbl_victory_prog_val = Label.new()
	_lbl_victory_prog_val.name = "VictoryProgressValue"
	_lbl_victory_prog_val.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lbl_victory_prog_val.text = "1/3"
	_lbl_victory_prog_val.text_direction = Control.TEXT_DIRECTION_LTR
	_lbl_victory_prog_val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_victory_prog_val.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if gnum_f != null:
		_lbl_victory_prog_val.add_theme_font_override("font", gnum_f)
	_lbl_victory_prog_val.add_theme_font_size_override("font_size", 32)
	_lbl_victory_prog_val.add_theme_color_override("font_color", Color.WHITE)
	_lbl_victory_prog_val.add_theme_color_override("font_outline_color", Color("#1c053d"))
	_lbl_victory_prog_val.add_theme_constant_override("outline_size", 6)
	prog_track.add_child(_lbl_victory_prog_val)

	# Glowing 3D unlock preview square badge overlapping right end of progress track (Panel, zero clip_children quirks!)
	var unlock_badge := Panel.new()
	unlock_badge.name = "VictoryUnlockBadge"
	unlock_badge.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	unlock_badge.offset_left = -114.0
	unlock_badge.offset_right = 0.0
	unlock_badge.offset_top = -57.0
	unlock_badge.offset_bottom = 57.0
	var ubadge_sb := StyleBoxFlat.new()
	ubadge_sb.bg_color = Color("#ffbe22")
	ubadge_sb.border_color = Color("#ffe066")
	ubadge_sb.set_border_width_all(6)
	ubadge_sb.set_corner_radius_all(26)
	ubadge_sb.shadow_color = Color(1.0, 0.90, 0.34, 0.78)
	ubadge_sb.shadow_size = 18
	ubadge_sb.anti_aliasing = true
	unlock_badge.add_theme_stylebox_override("panel", ubadge_sb)
	track_host.add_child(unlock_badge)

	var ubadge_grad := TextureRect.new()
	ubadge_grad.name = "VictoryUnlockRainbow"
	ubadge_grad.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ubadge_grad.stretch_mode = TextureRect.STRETCH_SCALE
	ubadge_grad.texture = _make_rainbow_badge_tex()
	ubadge_grad.set_anchors_preset(Control.PRESET_FULL_RECT)
	ubadge_grad.offset_left = 6.0
	ubadge_grad.offset_top = 6.0
	ubadge_grad.offset_right = -6.0
	ubadge_grad.offset_bottom = -6.0
	ubadge_grad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	unlock_badge.add_child(ubadge_grad)

	_victory_unlock_icon = TextureRect.new()
	_victory_unlock_icon.name = "VictoryUnlockPreviewIcon"
	_victory_unlock_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_victory_unlock_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_victory_unlock_icon.texture = _get_tex("res://assets/arcade/ico_crown_3d.png")
	_victory_unlock_icon.set_anchors_preset(Control.PRESET_FULL_RECT)
	_victory_unlock_icon.offset_left = 12.0
	_victory_unlock_icon.offset_top = 12.0
	_victory_unlock_icon.offset_right = -12.0
	_victory_unlock_icon.offset_bottom = -12.0
	_victory_unlock_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	unlock_badge.add_child(_victory_unlock_icon)

	# 6. Bottom action row: glossy royal-blue Home + larger glossy emerald Continue + compact Retry
	var v_btn_row := HBoxContainer.new()
	v_btn_row.name = "VictoryButtonRow"
	v_btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	v_btn_row.layout_direction = Control.LAYOUT_DIRECTION_LTR
	v_btn_row.add_theme_constant_override("separation", 18)
	v_vbox.add_child(v_btn_row)

	_btn_victory_home = _make_candy_button("الرئيسية", Color("#1972e4"), Color("#ffd859"), 30, 30, Vector2(210.0, 96.0), Color("#082c6e"), 5)
	_btn_victory_home.name = "BtnVictoryHome"
	_btn_victory_home.pressed.connect(func():
		_play_sfx("ui_click")
		request_exit_home.emit()
	)
	v_btn_row.add_child(_btn_victory_home)

	_btn_victory_continue = _make_candy_button("متابعة", Color("#28cf1f"), Color("#ffd859"), 48, 36, Vector2(396.0, 114.0), Color("#0b5706"), 10)
	_btn_victory_continue.name = "BtnVictoryContinue"
	_btn_victory_continue.pressed.connect(func():
		_play_sfx("ui_click")
		load_level(current_level_id + 1)
	)
	v_btn_row.add_child(_btn_victory_continue)

	_btn_victory_retry = _make_candy_button("إعادة", Color("#1b62c8"), Color("#ffd859"), 28, 30, Vector2(180.0, 96.0), Color("#082c6e"), 5)
	_btn_victory_retry.name = "BtnVictoryRetry"
	_btn_victory_retry.pressed.connect(func():
		_play_sfx("ui_click")
		load_level(current_level_id, false)
	)
	v_btn_row.add_child(_btn_victory_retry)


func _build_defeat_overlay(parent_ctl: Control) -> void:
	_defeat_overlay = Control.new()
	_defeat_overlay.name = "DefeatOverlay"
	_defeat_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_defeat_overlay.layout_direction = Control.LAYOUT_DIRECTION_LTR
	_defeat_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_defeat_overlay.visible = false
	parent_ctl.add_child(_defeat_overlay)

	var d_bg := ColorRect.new()
	d_bg.name = "DefeatBackdrop"
	d_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	d_bg.color = Color(0.03, 0.06, 0.14, 0.80)
	d_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_defeat_overlay.add_child(d_bg)

	var d_center := CenterContainer.new()
	d_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	d_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_defeat_overlay.add_child(d_center)

	_defeat_card = PanelContainer.new()
	_defeat_card.name = "DefeatCard"
	_defeat_card.custom_minimum_size = Vector2(780.0, 0.0)
	var dc_sb := StyleBoxFlat.new()
	dc_sb.bg_color = Color("#ad123d")
	dc_sb.border_color = Color("#ffd84a")
	dc_sb.set_border_width_all(6)
	dc_sb.set_corner_radius_all(48)
	dc_sb.content_margin_left = 34
	dc_sb.content_margin_right = 34
	dc_sb.content_margin_top = 30
	dc_sb.content_margin_bottom = 34
	dc_sb.shadow_color = Color(0.02, 0.03, 0.10, 0.58)
	dc_sb.shadow_size = 20
	dc_sb.shadow_offset = Vector2(0.0, 12.0)
	dc_sb.anti_aliasing = true
	_defeat_card.add_theme_stylebox_override("panel", dc_sb)
	d_center.add_child(_defeat_card)

	var d_vbox := VBoxContainer.new()
	d_vbox.add_theme_constant_override("separation", 22)
	d_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_defeat_card.add_child(d_vbox)

	_lbl_defeat_title = Label.new()
	_lbl_defeat_title.name = "DefeatTitle"
	_lbl_defeat_title.text = "انتهت الكرات!"
	_lbl_defeat_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_defeat_title.add_theme_font_size_override("font_size", 58)
	_lbl_defeat_title.add_theme_color_override("font_color", Color.WHITE)
	_lbl_defeat_title.add_theme_color_override("font_outline_color", Color("#5e041e"))
	_lbl_defeat_title.add_theme_constant_override("outline_size", 12)
	d_vbox.add_child(_lbl_defeat_title)

	# Gold divider accent matching bl_13_arcade_lose_rescue.png
	var gold_line := ColorRect.new()
	gold_line.custom_minimum_size = Vector2(0.0, 5.0)
	gold_line.color = Color("#ffd84a")
	d_vbox.add_child(gold_line)

	# Cream rounded inner panel
	var cream_box := PanelContainer.new()
	var cr_sb := StyleBoxFlat.new()
	cr_sb.bg_color = Color("#fff4e4")
	cr_sb.set_corner_radius_all(32)
	cr_sb.content_margin_left = 34
	cr_sb.content_margin_right = 34
	cr_sb.content_margin_top = 34
	cr_sb.content_margin_bottom = 34
	cream_box.add_theme_stylebox_override("panel", cr_sb)
	d_vbox.add_child(cream_box)

	_lbl_defeat_sub = Label.new()
	_lbl_defeat_sub.name = "DefeatSubtitle"
	_lbl_defeat_sub.text = "احصل على 5 كرات إضافية أو أعد المحاولة!"
	_lbl_defeat_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_defeat_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_defeat_sub.add_theme_font_size_override("font_size", 36)
	_lbl_defeat_sub.add_theme_color_override("font_color", Color("#6b2418"))
	cream_box.add_child(_lbl_defeat_sub)

	# Gold +5 Balls Rescue pill button
	_btn_defeat_rescue = _make_candy_button("5 كرات إضافية (150 ذهب)", Color("#f5b818"), Color("#ffe678"), 30, 30, Vector2(540.0, 88.0), Color("#ffe99c"), 0, Color("#421f00"))
	_btn_defeat_rescue.name = "BtnDefeatRescue"
	_btn_defeat_rescue.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_btn_defeat_rescue.icon = _get_tex("res://assets/icons/ico_coin.png")
	_btn_defeat_rescue.expand_icon = true
	_btn_defeat_rescue.pressed.connect(_on_defeat_rescue_pressed)
	d_vbox.add_child(_btn_defeat_rescue)

	var d_btn_row := HBoxContainer.new()
	d_btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	d_btn_row.layout_direction = Control.LAYOUT_DIRECTION_LTR
	d_btn_row.add_theme_constant_override("separation", 20)
	d_vbox.add_child(d_btn_row)

	_btn_defeat_home = _make_candy_button("الرئيسية", Color("#1972e4"), Color("#ffd859"), 30, 30, Vector2(228.0, 96.0), Color("#082c6e"), 5)
	_btn_defeat_home.name = "BtnDefeatHome"
	_btn_defeat_home.pressed.connect(func():
		_play_sfx("ui_click")
		request_exit_home.emit()
	)
	d_btn_row.add_child(_btn_defeat_home)

	_btn_defeat_retry = _make_candy_button("إعادة", Color("#28cf1f"), Color("#ffd859"), 40, 34, Vector2(336.0, 104.0), Color("#0b5706"), 8)
	_btn_defeat_retry.name = "BtnDefeatRetry"
	_btn_defeat_retry.pressed.connect(func():
		_play_sfx("ui_click")
		load_level(current_level_id, false)
	)
	d_btn_row.add_child(_btn_defeat_retry)


func _build_unlock_overlay(parent_ctl: Control) -> void:
	_unlock_overlay = Control.new()
	_unlock_overlay.name = "UnlockOverlay"
	_unlock_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_unlock_overlay.layout_direction = Control.LAYOUT_DIRECTION_LTR
	_unlock_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_unlock_overlay.visible = false
	_unlock_overlay.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
			_play_sfx("ui_click")
			dismiss_unlock_overlay()
	)
	parent_ctl.add_child(_unlock_overlay)

	var u_bg := ColorRect.new()
	u_bg.name = "UnlockBackdrop"
	u_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	u_bg.color = Color(0.02, 0.05, 0.14, 0.84)
	u_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_unlock_overlay.add_child(u_bg)

	var u_margin := MarginContainer.new()
	u_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	u_margin.add_theme_constant_override("margin_left", 48)
	u_margin.add_theme_constant_override("margin_right", 48)
	u_margin.add_theme_constant_override("margin_top", 140)
	u_margin.add_theme_constant_override("margin_bottom", 130)
	u_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_unlock_overlay.add_child(u_margin)

	var u_vbox := VBoxContainer.new()
	u_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	u_vbox.add_theme_constant_override("separation", 34)
	u_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	u_margin.add_child(u_vbox)

	_lbl_unlock_head = Label.new()
	_lbl_unlock_head.name = "UnlockHeader"
	_lbl_unlock_head.text = "تم فتح\nعنصر جديد!"
	_lbl_unlock_head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_unlock_head.add_theme_font_size_override("font_size", 76)
	_lbl_unlock_head.add_theme_color_override("font_color", Color("#fff5ea"))
	_lbl_unlock_head.add_theme_color_override("font_outline_color", Color("#b50c5e"))
	_lbl_unlock_head.add_theme_constant_override("outline_size", 18)
	_lbl_unlock_head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	u_vbox.add_child(_lbl_unlock_head)

	var art_wrap := Control.new()
	art_wrap.custom_minimum_size = Vector2(520.0, 460.0)
	art_wrap.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	art_wrap.layout_direction = Control.LAYOUT_DIRECTION_LTR
	art_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	u_vbox.add_child(art_wrap)

	var halo := TextureRect.new()
	halo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	halo.stretch_mode = TextureRect.STRETCH_SCALE
	halo.texture = _make_radial_glow_tex(Color(1.0, 0.90, 0.42, 0.92), Color(1.0, 0.72, 0.12, 0.0), 128)
	halo.set_anchors_preset(Control.PRESET_FULL_RECT)
	halo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art_wrap.add_child(halo)

	_unlock_art_rect = TextureRect.new()
	_unlock_art_rect.name = "UnlockItemArt"
	_unlock_art_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_unlock_art_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_unlock_art_rect.texture = _get_tex("res://assets/arcade/ico_unlock_woodbox_3d.png")
	_unlock_art_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_unlock_art_rect.offset_left = 48.0
	_unlock_art_rect.offset_top = 34.0
	_unlock_art_rect.offset_right = -48.0
	_unlock_art_rect.offset_bottom = -34.0
	_unlock_art_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art_wrap.add_child(_unlock_art_rect)

	_lbl_unlock_name = Label.new()
	_lbl_unlock_name.name = "UnlockItemName"
	_lbl_unlock_name.text = "الصندوق الخشبي"
	_lbl_unlock_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_unlock_name.add_theme_font_size_override("font_size", 66)
	_lbl_unlock_name.add_theme_color_override("font_color", Color("#ffde26"))
	_lbl_unlock_name.add_theme_color_override("font_outline_color", Color("#a80c59"))
	_lbl_unlock_name.add_theme_constant_override("outline_size", 16)
	_lbl_unlock_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	u_vbox.add_child(_lbl_unlock_name)

	_lbl_unlock_desc = Label.new()
	_lbl_unlock_desc.name = "UnlockItemDesc"
	_lbl_unlock_desc.text = ""
	_lbl_unlock_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_unlock_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_unlock_desc.custom_minimum_size = Vector2(760.0, 0.0)
	_lbl_unlock_desc.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_lbl_unlock_desc.add_theme_font_size_override("font_size", 28)
	_lbl_unlock_desc.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0, 0.94))
	_lbl_unlock_desc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	u_vbox.add_child(_lbl_unlock_desc)

	_btn_unlock_continue = _make_candy_button("اضغط للمتابعة", Color("#28cf1f"), Color("#ffd859"), 38, 34, Vector2(420.0, 102.0), Color("#0b5706"), 8)
	_btn_unlock_continue.name = "BtnUnlockContinue"
	_btn_unlock_continue.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_btn_unlock_continue.pressed.connect(func():
		_play_sfx("ui_click")
		dismiss_unlock_overlay()
	)
	u_vbox.add_child(_btn_unlock_continue)


func _add_booster_button(parent_ctl: Control, booster_id: String, icon_path: String, is_left: bool, bottom_offset: float) -> void:
	const BTN_SIZE := 138.0
	var wrap := Control.new()
	wrap.name = "BoosterWrap_%s" % booster_id
	wrap.layout_direction = Control.LAYOUT_DIRECTION_LTR
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if is_left:
		wrap.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
		wrap.offset_left = 34.0
		wrap.offset_right = 34.0 + BTN_SIZE
	else:
		wrap.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		wrap.offset_right = -34.0
		wrap.offset_left = -34.0 - BTN_SIZE
	wrap.offset_bottom = bottom_offset
	wrap.offset_top = bottom_offset - BTN_SIZE
	parent_ctl.add_child(wrap)

	var btn := Button.new()
	btn.name = "BtnBooster_%s" % booster_id
	btn.set_anchors_preset(Control.PRESET_FULL_RECT)
	btn.pivot_offset = Vector2(BTN_SIZE * 0.5, BTN_SIZE * 0.5)

	var sb_norm := StyleBoxFlat.new()
	sb_norm.bg_color = Color("#095562")
	sb_norm.border_color = Color("#ffd84a")
	sb_norm.set_border_width_all(6)
	sb_norm.set_corner_radius_all(int(BTN_SIZE * 0.5))
	sb_norm.shadow_color = Color(0.02, 0.11, 0.14, 0.58)
	sb_norm.shadow_size = 8
	sb_norm.shadow_offset = Vector2(0, 6)
	sb_norm.anti_aliasing = true

	var sb_armed := sb_norm.duplicate() as StyleBoxFlat
	sb_armed.bg_color = Color("#e89a0c")
	sb_armed.border_color = Color.WHITE
	sb_armed.set_border_width_all(7)
	sb_armed.shadow_color = Color(1.0, 0.84, 0.24, 0.78)
	sb_armed.shadow_size = 14

	btn.add_theme_stylebox_override("normal", sb_norm)
	btn.add_theme_stylebox_override("hover", sb_armed)
	btn.add_theme_stylebox_override("pressed", sb_armed)
	btn.add_theme_stylebox_override("focus", sb_norm)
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

	# White circular count badge at bottom-right corner (Fredoka numeric font)
	var badge := PanelContainer.new()
	badge.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	badge.offset_left = -46.0
	badge.offset_top = -44.0
	badge.offset_right = 4.0
	badge.offset_bottom = 6.0
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var badge_sb := StyleBoxFlat.new()
	badge_sb.bg_color = Color.WHITE
	badge_sb.border_color = Color("#0b4a52")
	badge_sb.set_border_width_all(4)
	badge_sb.set_corner_radius_all(25)
	badge_sb.anti_aliasing = true
	badge.add_theme_stylebox_override("panel", badge_sb)
	wrap.add_child(badge)

	var count_lbl := Label.new()
	count_lbl.text = str(int(_booster_counts.get(booster_id, 5)))
	count_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	count_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var nf: Font = UiTheme.get_numeric_font(700)
	if nf != null:
		count_lbl.add_theme_font_override("font", nf)
	count_lbl.add_theme_font_size_override("font_size", 26)
	count_lbl.add_theme_color_override("font_color", Color("#0b395c"))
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


func _refresh_trajectory_tint(is_blocked: bool = false, hit_detected: bool = false) -> void:
	if _traj_dot_mat == null or _reticle_mat == null:
		return
	var col := AIM_COLOR_CLEAR if hit_detected else AIM_COLOR_AIR
	var center_col := AIM_CENTER_CLEAR
	if is_blocked:
		col = AIM_COLOR_BLOCKED
		center_col = AIM_CENTER_BLOCKED
	elif not _armed_booster.is_empty():
		match _armed_booster:
			"bomb":
				col = Color(1.0, 0.36, 0.18, 0.94)
			"rocket":
				col = Color(1.0, 0.44, 0.14, 0.94)
			"triple":
				col = Color(0.28, 0.94, 1.0, 0.94)
			"mega":
				col = Color(1.0, 0.84, 0.16, 0.94)
	_traj_dot_mat.albedo_color = col
	_reticle_mat.albedo_color = col
	if _reticle_center_mat != null:
		_reticle_center_mat.albedo_color = center_col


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


func show_unlock_overlay(item_id: String = "") -> bool:
	var key := item_id
	if key.is_empty():
		var raw_u: Variant = current_level_data.get("unlockItem", null)
		key = str(raw_u) if raw_u != null else ""
	if key.is_empty() or not UNLOCK_META.has(key):
		return false
	_active_unlock_item = key
	_seen_unlock_items[key] = true
	_refresh_unlock_overlay()
	if _unlock_overlay != null:
		_unlock_overlay.visible = true
	return true


func dismiss_unlock_overlay() -> void:
	if _unlock_overlay != null and _unlock_overlay.visible:
		_unlock_overlay.visible = false
	_active_unlock_item = ""


func is_unlock_overlay_visible() -> bool:
	return _unlock_overlay != null and _unlock_overlay.visible


func _refresh_unlock_overlay() -> void:
	if _unlock_overlay == null or _active_unlock_item.is_empty():
		return
	var meta: Dictionary = UNLOCK_META.get(_active_unlock_item, {}) as Dictionary
	if meta.is_empty():
		return
	var is_ar := _is_rtl()
	var f_bold: Font = UiTheme.get_font("ar" if is_ar else "en", 800)
	if f_bold != null:
		_lbl_unlock_head.add_theme_font_override("font", f_bold)
		_lbl_unlock_name.add_theme_font_override("font", f_bold)
		_lbl_unlock_desc.add_theme_font_override("font", UiTheme.get_font("ar" if is_ar else "en", 600))
		_btn_unlock_continue.add_theme_font_override("font", f_bold)
	_lbl_unlock_head.text = "تم فتح\nعنصر جديد!" if is_ar else "New Item\nUnlocked!"
	_unlock_art_rect.texture = _get_tex(str(meta.get("icon", "")))
	_lbl_unlock_name.text = str(meta.get("name_ar" if is_ar else "name_en", ""))
	_lbl_unlock_desc.text = str(meta.get("desc_ar" if is_ar else "desc_en", ""))
	_btn_unlock_continue.text = "اضغط للمتابعة" if is_ar else "Tap to Continue"


func load_level(level_id: int, allow_unlock_modal: bool = true) -> void:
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
	_aim_preview_active = false
	_last_aim_screen_pos = Vector2(-1.0, -1.0)
	_last_aim_info.clear()
	_defeat_delay_timer = 0.0
	_resolving_elapsed = 0.0
	_settle_stable_elapsed = 0.0
	_pending_chain_blasts.clear()
	_armed_booster = ""
	_muzzle_flash_timer = 0.0
	_heart_consumed_this_run = false
	_state_before_pause = GameplayState.READY
	state = GameplayState.READY
	if _muzzle_flash != null:
		_muzzle_flash.visible = false
	_hide_trajectory()
	registry.reset()
	if _victory_overlay != null:
		_victory_overlay.visible = false
	if _defeat_overlay != null:
		_defeat_overlay.visible = false
	dismiss_unlock_overlay()
	if _pause_backdrop != null:
		_pause_backdrop.visible = false
	if _pause_center != null:
		_pause_center.visible = false
	if _settings_drawer != null:
		_settings_drawer.visible = false

	_apply_quality_profile(false)
	_apply_cannon_aim(0.0, 0.22)
	var env_name := str(current_level_data.get("env", "oasis"))
	var tables_arr: Array = current_level_data.get("tables", []) as Array
	_apply_environment(env_name)
	_spawn_tables(tables_arr)
	_build_ripple_rings(tables_arr, env_name)
	_spawn_anchors(current_level_data.get("anchors", []))
	_spawn_shields(current_level_data.get("shields", []))
	_spawn_pieces(current_level_data.get("pieces", []))
	_refresh_boosters()
	_refresh_trajectory_tint()
	_refresh_hud()

	# Show New Item Unlocked celebration card on interactive levels with an unseen unlockItem
	var raw_unlock: Variant = current_level_data.get("unlockItem", null)
	var unlock_key := str(raw_unlock) if raw_unlock != null else ""
	if (
		allow_unlock_modal
		and not unlock_key.is_empty()
		and UNLOCK_META.has(unlock_key)
		and not _seen_unlock_items.has(unlock_key)
		and DisplayServer.get_name() != "headless"
	):
		show_unlock_overlay(unlock_key)


func _clear_level() -> void:
	_pending_chain_blasts.clear()
	_moving_bodies.clear()
	_ripple_rings.clear()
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
		_level_root.remove_child(child)
		child.queue_free()
	for child in _projectiles_root.get_children():
		if child is ProjectileBall:
			var pb := child as ProjectileBall
			if pb.projectile_expired.is_connected(_on_projectile_expired):
				pb.projectile_expired.disconnect(_on_projectile_expired)
			if pb.special_impact.is_connected(_on_projectile_special_impact):
				pb.special_impact.disconnect(_on_projectile_special_impact)
		_projectiles_root.remove_child(child)
		child.queue_free()
	if _vfx_spawner != null and _vfx_spawner.has_method("clear_all"):
		_vfx_spawner.call("clear_all")


func _apply_environment(env_name: String) -> void:
	var bg_path: String = str(ENV_BG_MAP.get(env_name, ENV_BG_MAP["oasis"]))
	var tex := _get_tex(bg_path)
	if _bg_rect != null and tex != null:
		_bg_rect.texture = tex


func _build_ripple_rings(tables: Array, env_name: String) -> void:
	_ripple_rings.clear()
	if _ripple_ring_mesh == null or _level_root == null:
		return
	if env_name != "lagoon" and env_name != "waterfall":
		return
	var ti := 0
	for t_var in tables:
		var t: Dictionary = t_var
		var mv: Variant = t.get("move", null)
		var move_amp := float((mv as Dictionary).get("amp", 0.0)) if typeof(mv) == TYPE_DICTIONARY else float(t.get("moveAmp", 0.0))
		if move_amp > 0.001:
			ti += 1
			continue
		var tx := float(t.get("x", 0.0))
		var tz := float(t.get("z", 0.0))
		for r in range(2):
			var rmat := StandardMaterial3D.new()
			rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			rmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
			rmat.cull_mode = BaseMaterial3D.CULL_DISABLED
			rmat.render_priority = -1
			rmat.albedo_color = Color(0.90, 1.0, 1.0, 0.48)
			var rmesh := MeshInstance3D.new()
			rmesh.name = "WaterRipple_%d_%d" % [ti, r]
			rmesh.mesh = _ripple_ring_mesh
			rmesh.material_override = rmat
			rmesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			rmesh.position = Vector3(tx, WATER_Y + 0.02, tz)
			var phase := float(r) * 0.5 + float(ti) * 0.25
			var u := fposmod(phase, 1.0)
			var sc := 0.95 + u * 2.55
			rmesh.scale = Vector3(sc, 1.0, sc)
			rmat.albedo_color.a = (1.0 - u) * 0.48
			_level_root.add_child(rmesh)
			_ripple_rings.append({
				"mesh": rmesh,
				"mat": rmat,
				"phase": phase,
			})
		ti += 1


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


# ==================== SIMULATION, DISCRETE-EULER AIMING & SHOOTING ====================

func _get_active_launch_speed(override_speed: float = -1.0, booster: String = "") -> float:
	if override_speed > 0.0:
		return override_speed
	var gs := _gs()
	var raw_spd := float(gs.call("get_launch_speed")) if gs != null and gs.has_method("get_launch_speed") else BALL_SPEED
	var base := clampf(raw_spd, BALL_SPEED_MIN, BALL_SPEED_MAX)
	if booster == "rocket":
		return minf(BALL_SPEED_MAX, base * 1.18)
	if booster == "mega":
		return maxf(BALL_SPEED_MIN, base * 0.94)
	return base


func get_resolved_ball_loadout(booster: String = "") -> Dictionary:
	var gs := _gs()
	var ball_prof: Dictionary = gs.call("get_ball_physics_profile") as Dictionary if gs != null and gs.has_method("get_ball_physics_profile") else {}
	var raw_rad := float(ball_prof.get("radius", 0.215))
	var raw_mass := float(ball_prof.get("mass", 2.20))
	var sleek_rad := clampf(raw_rad * (BASE_BALL_RADIUS / 0.215), 0.140, 0.168)
	var tuned_mass := clampf(BALL_MASS * (raw_mass / 2.20), 2.30, 6.60)
	return {
		"id": str(ball_prof.get("id", "royal_blue")),
		"radius": sleek_rad,
		"mass": tuned_mass,
		"speed": _get_active_launch_speed(-1.0, booster),
		"damage": int(ball_prof.get("damage", 1)),
		"color": ball_prof.get("color", Color(0.14, 0.54, 0.98)) as Color,
	}


func _get_active_ball_radius(booster: String = "") -> float:
	var lo := get_resolved_ball_loadout(booster)
	var base_r := float(lo["radius"])
	if booster == "mega":
		return maxf(0.24, base_r * 1.65)
	if booster == "bomb":
		return maxf(0.175, base_r * 1.25)
	if booster == "rocket":
		return maxf(0.160, base_r * 1.12)
	return base_r


func _compute_muzzle_pos(yaw: float, pitch: float) -> Vector3:
	var pitch_origin := CANNON_POS + Vector3(0.0, PITCH_LOCAL_Y * CANNON_SCALE, 0.0)
	var dir := Vector3(-sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch))
	return pitch_origin + dir * (MUZZLE_LOCAL_LEN * CANNON_SCALE)


func _apply_cannon_aim(yaw: float, pitch: float) -> void:
	_last_yaw = clampf(yaw, -0.82, 0.82)
	_last_pitch = clampf(pitch, -0.26, 1.08)
	if _cannon_yaw_node != null:
		_cannon_yaw_node.rotation.y = _last_yaw
	if _cannon_pitch_node != null:
		_cannon_pitch_node.rotation.x = -_last_pitch


static func solve_arcade_velocity(
	origin: Vector3,
	target: Vector3,
	speed: float = BALL_SPEED,
	g: float = GRAVITY,
	dt: float = FIXED_DT
) -> Dictionary:
	var dx := target.x - origin.x
	var dy := target.y - origin.y
	var dz := target.z - origin.z
	var R := sqrt(dx * dx + dz * dz)
	if R < 0.0001:
		return {
			"vel": Vector3(0.0, speed, -0.01),
			"vx": 0.0,
			"vy": speed,
			"vz": -0.01,
			"yaw": 0.0,
			"pitch": 0.4,
			"flight_time": 0.4,
			"steps": 24,
		}
	var yaw := atan2(-dx, -dz)
	var abs_g := absf(g)
	var v2 := speed * speed
	var raw_pitch := 0.0
	if abs_g > 0.0001:
		var a := (abs_g * R * R) / (2.0 * v2)
		var disc := R * R - 4.0 * a * (a + dy)
		var tan_p := (R - sqrt(disc)) / (2.0 * a) if disc >= 0.0 else (v2 / (abs_g * R))
		raw_pitch = clampf(atan(tan_p), -0.22, 1.05)
	else:
		raw_pitch = clampf(atan2(dy, R), -0.22, 1.05)
	var vh_approx := maxf(4.0, speed * cos(raw_pitch))
	var raw_flight_time := clampf(R / vh_approx, dt * 4.0, 1.6)
	var steps := maxi(4, int(round(raw_flight_time / dt)))
	var T := float(steps) * dt

	# Exact semi-implicit Euler launch velocity matching Jolt/cannon-es step-by-step
	var vx := dx / T
	var vz := dz / T
	var vy := (dy - 0.5 * g * T * (T + dt)) / T
	var actual_horiz := sqrt(vx * vx + vz * vz)
	var pitch := clampf(atan2(vy, maxf(0.0001, actual_horiz)), -0.26, 1.08)
	return {
		"vel": Vector3(vx, vy, vz),
		"vx": vx,
		"vy": vy,
		"vz": vz,
		"yaw": yaw,
		"pitch": pitch,
		"flight_time": T,
		"steps": steps,
	}


static func solve_ballistic_velocity(origin: Vector3, target: Vector3, speed: float, p_gravity: float = GRAVITY) -> Vector3:
	var sol := solve_arcade_velocity(origin, target, speed, p_gravity, FIXED_DT)
	return sol["vel"] as Vector3


func _solve_aim_with_muzzle(target: Vector3, speed: float, booster: String = "") -> Dictionary:
	var g := GRAVITY * 0.14 if booster == "rocket" else GRAVITY
	var sol := solve_arcade_velocity(CANNON_POS, target, speed, g, FIXED_DT)
	var muzzle := _compute_muzzle_pos(float(sol["yaw"]), float(sol["pitch"]))
	for _iter in range(3):
		sol = solve_arcade_velocity(muzzle, target, speed, g, FIXED_DT)
		muzzle = _compute_muzzle_pos(float(sol["yaw"]), float(sol["pitch"]))
	sol = solve_arcade_velocity(muzzle, target, speed, g, FIXED_DT)
	return {
		"muzzle": muzzle,
		"vel": sol["vel"],
		"sol": sol,
		"yaw": float(sol["yaw"]),
		"pitch": float(sol["pitch"]),
		"gravity": g,
		"flight_t": float(sol["flight_time"]),
		"steps": int(sol["steps"]),
	}


func _sweep_trajectory_segment(
	space: PhysicsDirectSpaceState3D,
	p0: Vector3,
	p1: Vector3,
	ball_radius: float
) -> Dictionary:
	if space == null or _traj_sphere_shape == null or _traj_shape_query == null:
		return {}
	var motion := p1 - p0
	if motion.length_squared() < 0.0000001:
		return {}
	_traj_shape_query.transform = Transform3D(Basis.IDENTITY, p0)
	_traj_shape_query.motion = motion

	# 1. Shields & static anchor pillars / fulcrums (Layer 8) — true blockers!
	_traj_sphere_shape.radius = maxf(0.05, ball_radius * 0.90)
	_traj_shape_query.collision_mask = 8
	var res_block := space.cast_motion(_traj_shape_query)
	var t_block := float(res_block[0]) if res_block.size() >= 2 and float(res_block[0]) < 0.9999 else 2.0

	# 2. Destructible target pieces & TNT barrels (Layer 2)
	_traj_sphere_shape.radius = maxf(0.05, ball_radius * 0.92)
	_traj_shape_query.collision_mask = 2
	var res_piece := space.cast_motion(_traj_shape_query)
	var t_piece := float(res_piece[0]) if res_piece.size() >= 2 and float(res_piece[0]) < 0.9999 else 2.0

	# 3. Tables & elevated shelves (Layer 1)
	_traj_sphere_shape.radius = maxf(0.05, ball_radius * 0.62)
	_traj_shape_query.collision_mask = 1
	var res_table := space.cast_motion(_traj_shape_query)
	var t_table := float(res_table[0]) if res_table.size() >= 2 and float(res_table[0]) < 0.9999 else 2.0

	if t_block >= 1.5 and t_piece >= 1.5 and t_table >= 1.5:
		return {}
	if t_block <= t_piece + 0.02 and t_block <= t_table + 0.02:
		return {"hit": true, "is_target": false, "kind": "blocker", "point": p0.lerp(p1, t_block)}
	if t_piece <= t_table + 0.02:
		return {"hit": true, "is_target": true, "kind": "target", "point": p0.lerp(p1, t_piece)}
	return {"hit": true, "is_target": false, "kind": "table", "point": p0.lerp(p1, t_table)}


func simulate_discrete_trajectory(
	origin: Vector3,
	sol: Dictionary,
	dot_count: int = 10,
	g: float = GRAVITY,
	dt: float = FIXED_DT,
	ball_radius: float = BASE_BALL_RADIUS,
	use_physics_hit: bool = true,
	max_steps: int = 96
) -> Dictionary:
	var count := clampi(dot_count, 4, 16)
	var target_steps := maxi(4, int(sol.get("steps", 24)))
	var limit_steps := mini(max_steps, target_steps + (10 if use_physics_hit else 0))

	var pos := origin
	var vx := float(sol.get("vx", 0.0))
	var vy := float(sol.get("vy", 0.0))
	var vz := float(sol.get("vz", 0.0))

	var w3d := get_world_3d()
	var space: PhysicsDirectSpaceState3D = w3d.direct_space_state if (use_physics_hit and w3d != null) else null

	var path: Array[Vector3] = []
	var hit_point: Vector3 = origin
	var hit_is_target := true
	var hit_detected := false
	var hit_kind := ""

	for s in range(1, limit_steps + 1):
		var prev_pos := pos
		vy += g * dt
		pos = Vector3(pos.x + vx * dt, pos.y + vy * dt, pos.z + vz * dt)

		if space != null:
			var hit := _sweep_trajectory_segment(space, prev_pos, pos, ball_radius)
			if not hit.is_empty():
				hit_point = hit["point"] as Vector3
				hit_is_target = bool(hit["is_target"])
				hit_kind = str(hit["kind"])
				hit_detected = true
				path.append(hit_point)
				break

		path.append(pos)
		if space == null and s >= target_steps:
			hit_point = pos
			break

	if not hit_detected and path.size() > target_steps:
		path.resize(target_steps)
	if not hit_detected and not path.is_empty():
		hit_point = path[path.size() - 1]

	var pts: Array[Dictionary] = []
	var total_len := path.size()
	if total_len > 0:
		for i in range(1, count + 1):
			var frac := float(i) / (float(count) + 0.35)
			var idx := clampi(int(round(frac * float(total_len - 1))), 0, total_len - 1)
			pts.append({"pos": path[idx], "frac": frac})

	return {
		"pts": pts,
		"hit_point": hit_point,
		"hit_is_target": hit_is_target,
		"hit_detected": hit_detected,
		"hit_kind": hit_kind,
		"is_blocked": hit_detected and not hit_is_target,
		"steps_simulated": path.size(),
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

	# Animate subtle concentric water ripple rings around submerged island/pedestal bases
	var reduce_m := _is_reduce_motion()
	for rr in _ripple_rings:
		var rmesh := rr.get("mesh") as MeshInstance3D
		var rmat := rr.get("mat") as StandardMaterial3D
		if rmesh == null or not is_instance_valid(rmesh) or rmat == null:
			continue
		var phase := float(rr.get("phase", 0.0))
		var u := fposmod(phase if reduce_m else (elapsed_level_time * 0.42 + phase), 1.0)
		var sc := 0.95 + u * 2.55
		rmesh.scale = Vector3(sc, 1.0, sc)
		rmat.albedo_color.a = (1.0 - u) * 0.48

	# Live-update trajectory preview when aiming on moving-shield / moving-platform stages
	if (
		(is_pointer_down or _aim_preview_active)
		and _last_aim_screen_pos.x >= 0.0
		and state in [GameplayState.READY, GameplayState.AIMING, GameplayState.SIMULATING]
		and registry.get_outcome().is_empty()
		and not _moving_bodies.is_empty()
	):
		_update_aim_from_screen(_last_aim_screen_pos, true)

	# Snappy cannon recoil kick recovery (decoupled from aim pivot)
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

	# Keep target lock ring facing camera cleanly while aiming
	if _reticle_ring != null and _reticle_ring.visible:
		var pulse := 1.0 if reduce_m else (1.0 + sin(elapsed_level_time * 9.0) * 0.07)
		_reticle_ring.scale = Vector3.ONE * pulse
		_reticle_ring.look_at(_camera.global_position, Vector3.UP)

	# Micro camera punch / TNT shake decay (respects reduce_motion)
	if reduce_m:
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
	if is_unlock_overlay_visible():
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var mb := event as InputEventMouseButton
		if mb.pressed:
			if state in [GameplayState.READY, GameplayState.SIMULATING, GameplayState.AIMING]:
				if registry.get_remaining_count() > 0 and (balls_left > 0 or not _armed_booster.is_empty()):
					if state == GameplayState.READY:
						state = GameplayState.AIMING
					is_pointer_down = true
					_last_aim_screen_pos = mb.position
					_update_aim_from_screen(mb.position, true)
		else:
			if is_pointer_down:
				_last_aim_screen_pos = mb.position
				_update_aim_from_screen(mb.position, false)
				var fired := fire_at(aim_world_target)
				if fired == null and state == GameplayState.AIMING:
					state = GameplayState.READY
			is_pointer_down = false
			_hide_trajectory()
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		_last_aim_screen_pos = mm.position
		_update_aim_from_screen(mm.position, is_pointer_down or _aim_preview_active)


func _update_aim_from_screen(screen_pos: Vector2, show_preview: bool = true) -> void:
	_last_aim_screen_pos = screen_pos
	var ray_orig := _camera.project_ray_origin(screen_pos)
	var ray_dir := _camera.project_ray_normal(screen_pos)
	var target_pt := Vector3(0.0, 1.15, 0.0)

	var w3d := get_world_3d()
	if w3d != null:
		var space := w3d.direct_space_state
		var q := PhysicsRayQueryParameters3D.create(ray_orig, ray_orig + ray_dir * 42.0, 1 | 2 | 8)
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			target_pt = hit["position"] as Vector3
			var col_obj: Variant = hit.get("collider", null)
			if col_obj is DestructiblePiece:
				target_pt += ray_dir * 0.03
		elif absf(ray_dir.z) > 0.001:
			var t := (0.0 - ray_orig.z) / ray_dir.z
			target_pt = ray_orig + ray_dir * clampf(t, 2.0, 26.0)
	elif absf(ray_dir.z) > 0.001:
		var t := (0.0 - ray_orig.z) / ray_dir.z
		target_pt = ray_orig + ray_dir * clampf(t, 2.0, 26.0)

	aim_at_world_point(target_pt, show_preview)


func aim_at_world_point(target_pt: Vector3, show_preview: bool = true) -> Dictionary:
	aim_world_target = Vector3(
		clampf(target_pt.x, -4.4, 4.4),
		clampf(target_pt.y, -0.55, 6.2),
		clampf(target_pt.z, -1.6, 1.35)
	)
	var launch_spd := _get_active_launch_speed(-1.0, _armed_booster)
	var aim_res := _solve_aim_with_muzzle(aim_world_target, launch_spd, _armed_booster)
	_apply_cannon_aim(float(aim_res["yaw"]), float(aim_res["pitch"]))
	var sim: Dictionary = _update_trajectory_preview(
		aim_res["muzzle"] as Vector3,
		aim_res["sol"] as Dictionary,
		float(aim_res["gravity"]),
		show_preview
	)
	_last_aim_info = {
		"target": aim_world_target,
		"muzzle": aim_res["muzzle"],
		"vel": aim_res["vel"],
		"yaw": float(aim_res["yaw"]),
		"pitch": float(aim_res["pitch"]),
		"steps": int(aim_res["steps"]),
		"flight_time": float(aim_res["flight_t"]),
		"hit_detected": bool(sim.get("hit_detected", false)),
		"hit_is_target": bool(sim.get("hit_is_target", true)),
		"is_blocked": bool(sim.get("is_blocked", false)),
		"hit_kind": str(sim.get("hit_kind", "")),
		"hit_point": sim.get("hit_point", aim_world_target),
		"dot_count": (sim.get("pts", []) as Array).size(),
		"reticle_color": _reticle_mat.albedo_color if _reticle_mat != null else AIM_COLOR_CLEAR,
	}
	return _last_aim_info


func _update_trajectory_preview(
	muzzle: Vector3,
	sol: Dictionary,
	g: float = GRAVITY,
	show_visuals: bool = true
) -> Dictionary:
	var gs := _gs()
	var dot_count := int(gs.call("get_trajectory_dots")) if gs != null and gs.has_method("get_trajectory_dots") else 10
	dot_count = clampi(dot_count, 4, mini(16, _traj_dots.size()))
	var ball_r := _get_active_ball_radius(_armed_booster)
	var sim := simulate_discrete_trajectory(muzzle, sol, dot_count, g, FIXED_DT, ball_r, true, 96)
	var is_blocked := bool(sim.get("is_blocked", false))
	var hit_detected := bool(sim.get("hit_detected", false))
	_refresh_trajectory_tint(is_blocked, hit_detected)

	if not show_visuals:
		return sim

	_aim_preview_active = true
	var pts: Array = sim.get("pts", []) as Array
	for i in range(_traj_dots.size()):
		var dot := _traj_dots[i]
		if i >= pts.size():
			dot.visible = false
			continue
		var pt: Dictionary = pts[i] as Dictionary
		var frac := float(pt.get("frac", 0.0))
		dot.global_position = pt["pos"] as Vector3
		var sc := maxf(0.46, 1.04 - frac * 0.48)
		dot.scale = Vector3.ONE * sc
		dot.visible = true

	var reticle_pos: Vector3 = sim.get("hit_point", aim_world_target) as Vector3
	var to_cam := (_camera.global_position - reticle_pos).normalized()
	_reticle_ring.global_position = reticle_pos + to_cam * 0.22
	_reticle_ring.look_at(_camera.global_position, Vector3.UP)
	_reticle_ring.visible = true
	return sim


func _hide_trajectory() -> void:
	_aim_preview_active = false
	for dot in _traj_dots:
		dot.visible = false
	if _reticle_ring != null:
		_reticle_ring.visible = false


func fire_at(target_world: Vector3, override_speed: float = -1.0) -> ProjectileBall:
	dismiss_unlock_overlay()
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

	# Soft recoil decoupled from aim pivot + muzzle flash + micro camera punch
	_recoil_offset = 0.36 if not booster.is_empty() else 0.24
	if not _is_reduce_motion():
		_shake_amp = maxf(_shake_amp, 0.08 if not booster.is_empty() else 0.036)
	if _muzzle_flash != null:
		_muzzle_flash.global_position = muzzle
		_muzzle_flash.scale = Vector3.ONE * (0.95 if not booster.is_empty() else 0.65)
		_muzzle_flash_mat.albedo_color = Color(1.0, 0.72, 0.25, 0.95) if booster in ["bomb", "rocket"] else Color(1.0, 0.94, 0.62, 0.92)
		_muzzle_flash.visible = true
		_muzzle_flash_timer = 0.095
	_play_sfx("cannon_fire")
	_play_sfx("ball_whoosh")

	var lo := get_resolved_ball_loadout(booster)
	var b_rad: float = float(lo["radius"])
	var b_mass: float = float(lo["mass"])
	var b_dmg: int = int(lo["damage"])
	var b_col: Color = lo["color"] as Color
	var b_id: String = str(lo["id"])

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

	var chain_radius: float = radius * 1.08
	var max_blast_dist: float = maxf(radius, chain_radius)
	DestructiblePiece.wake_nearby(get_tree(), origin, max_blast_dist + 0.55)
	for other_var in snapshot:
		if not is_instance_valid(other_var):
			continue
		var other := other_var as DestructiblePiece
		if other == null or other.destroyed:
			continue
		var diff: Vector3 = other.global_position - origin
		var dist: float = diff.length()
		if dist > max_blast_dist or dist < 0.001:
			continue

		# Raycast occlusion against static walls/anchors & moving bronze shields (layer 8)
		var q := PhysicsRayQueryParameters3D.create(origin, other.global_position, 8)
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			continue

		if other.kind == "tntBarrel":
			if dist <= chain_radius and not other.fuse_ignited:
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

		if dist > radius:
			continue

		other.wake()
		var falloff := clampf(1.0 - (dist / radius), 0.15, 1.0)
		var mass_scale := clampf(sqrt(maxf(0.35, other.mass)), 0.65, 1.85)
		other.apply_central_impulse(diff.normalized() * (impulse_strength * mass_scale * falloff) + Vector3(0.0, 4.2 * mass_scale * falloff, 0.0))
		other.apply_torque_impulse(Vector3(randf_range(-1.0, 1.0), randf_range(-0.5, 0.5), randf_range(-1.0, 1.0)) * (1.8 * falloff))

		if dist <= radius * 0.80:
			other.apply_damage(dmg, "blast")

	registry.end_pending_event()


func _resolve_next_unlock_icon_path() -> String:
	if current_level_id <= 3:
		return "res://assets/arcade/ico_unlock_colorbox_3d.png"
	if current_level_id <= 5:
		return "res://assets/arcade/ico_unlock_woodbox_3d.png"
	if current_level_id <= 7:
		return "res://assets/arcade/ico_unlock_jamjar_3d.png"
	return "res://assets/arcade/ico_crown_3d.png"


func _trigger_victory() -> void:
	if not registry.claim_victory():
		return
	state = GameplayState.VICTORY
	_hide_trajectory()
	dismiss_unlock_overlay()
	_play_sfx("victory_fanfare")
	if _vfx_spawner != null and _vfx_spawner.has_method("spawn_victory_confetti"):
		_vfx_spawner.call("spawn_victory_confetti", Vector3(0.0, 2.2, 0.0))
	var total_balls := int(current_level_data.get("balls", 20))
	var ratio := float(balls_left) / maxf(1.0, float(total_balls))
	_last_victory_stars = 3 if ratio >= 0.45 else (2 if ratio >= 0.20 else 1)
	var gs := _gs()
	if gs != null and gs.has_method("flush_pending_save"):
		gs.call("flush_pending_save")
	_last_victory_reward = gs.call("record_level_victory", current_level_id, current_run_id, _last_victory_stars, balls_left) if gs != null else {
		"gold_awarded": 100,
		"gems_awarded": 2,
		"xp_awarded": 90,
	}

	if _defeat_overlay != null:
		_defeat_overlay.visible = false
	if _victory_overlay != null:
		_victory_overlay.visible = true
	_refresh_victory_overlay()
	_refresh_hud()


func _refresh_victory_overlay() -> void:
	if _victory_overlay == null:
		return
	var is_ar := _is_rtl()
	var f_ui: Font = UiTheme.get_font("ar" if is_ar else "en", 800)
	var f_num: Font = UiTheme.get_numeric_font(700)

	if _victory_banner != null:
		_victory_banner.visible = is_ar and _victory_banner.texture != null
	if _lbl_victory_title_en != null:
		_lbl_victory_title_en.text = _tr_text("well_done")
		_lbl_victory_title_en.visible = not (_victory_banner != null and _victory_banner.visible)

	if _victory_stars_hbox != null:
		_victory_stars_hbox.visible = true
	for i in range(_victory_star_icons.size()):
		_victory_star_icons[i].modulate = Color.WHITE if i < _last_victory_stars else Color(0.26, 0.30, 0.42, 0.44)

	var gold_aw := int(_last_victory_reward.get("gold_awarded", 100))
	var gems_aw := int(_last_victory_reward.get("gems_awarded", 2))
	var xp_aw := int(_last_victory_reward.get("xp_awarded", 45 + _last_victory_stars * 15))
	if _lbl_victory_gold_amt != null:
		_lbl_victory_gold_amt.text = UiTheme.format_int(gold_aw)
		if f_num != null:
			_lbl_victory_gold_amt.add_theme_font_override("font", f_num)
	if _lbl_victory_xp != null:
		_lbl_victory_xp.text = "+%d XP" % xp_aw
		if f_num != null:
			_lbl_victory_xp.add_theme_font_override("font", f_num)
	if _lbl_victory_gems != null:
		_lbl_victory_gems.text = "+%d" % gems_aw
		if f_num != null:
			_lbl_victory_gems.add_theme_font_override("font", f_num)
	if _victory_gems_capsule != null:
		_victory_gems_capsule.visible = true

	var step := clampi(int(current_level_data.get("progressStep", ((current_level_id - 1) % 3) + 1)), 1, 3)
	if _lbl_victory_prog_title != null:
		_lbl_victory_prog_title.text = "أكمل الأدوار لفتح عنصر جديد!" if is_ar else "Complete levels to unlock a new item!"
		if f_ui != null:
			_lbl_victory_prog_title.add_theme_font_override("font", f_ui)
	if _victory_prog_fill != null:
		_victory_prog_fill.anchor_right = clampf(float(step) / 3.0, 0.14, 1.0)
	if _lbl_victory_prog_val != null:
		_lbl_victory_prog_val.text = "%d/3" % step
		if f_num != null:
			_lbl_victory_prog_val.add_theme_font_override("font", f_num)
	if _victory_unlock_icon != null:
		var u_tex := _get_tex(_resolve_next_unlock_icon_path())
		if u_tex != null:
			_victory_unlock_icon.texture = u_tex

	if _btn_victory_home != null:
		_btn_victory_home.text = "الرئيسية" if is_ar else "Home"
		if f_ui != null:
			_btn_victory_home.add_theme_font_override("font", f_ui)
	if _btn_victory_continue != null:
		_btn_victory_continue.text = "متابعة" if is_ar else "Continue"
		if f_ui != null:
			_btn_victory_continue.add_theme_font_override("font", f_ui)
	if _btn_victory_retry != null:
		_btn_victory_retry.text = "إعادة" if is_ar else "Retry"
		if f_ui != null:
			_btn_victory_retry.add_theme_font_override("font", f_ui)


func _trigger_defeat() -> void:
	state = GameplayState.DEFEAT
	_hide_trajectory()
	dismiss_unlock_overlay()
	_play_sfx("defeat_tone")
	var gs := _gs()
	if gs != null and gs.has_method("flush_pending_save"):
		gs.call("flush_pending_save")
	if not _heart_consumed_this_run and gs != null and gs.has_method("consume_heart"):
		_heart_consumed_this_run = true
		gs.call("consume_heart")
	if _victory_overlay != null:
		_victory_overlay.visible = false
	if _defeat_overlay != null:
		_defeat_overlay.visible = true
	_refresh_defeat_overlay()
	_refresh_hud()


func _refresh_defeat_overlay() -> void:
	if _defeat_overlay == null:
		return
	var is_ar := _is_rtl()
	var f_ui: Font = UiTheme.get_font("ar" if is_ar else "en", 800)
	var gs := _gs()
	var can_rescue := true if gs == null else int(gs.get("gold")) >= 150
	if _lbl_defeat_title != null:
		_lbl_defeat_title.text = "انتهت الكرات!" if is_ar else "Out of Balls!"
		if f_ui != null:
			_lbl_defeat_title.add_theme_font_override("font", f_ui)
	if _lbl_defeat_sub != null:
		_lbl_defeat_sub.text = "احصل على 5 كرات إضافية أو أعد المحاولة!" if is_ar else "Get 5 extra balls or try again!"
		if f_ui != null:
			_lbl_defeat_sub.add_theme_font_override("font", UiTheme.get_font("ar" if is_ar else "en", 600))
	if _btn_defeat_rescue != null:
		_btn_defeat_rescue.text = "5 كرات إضافية (150 ذهب)" if is_ar else "+5 Balls (150 Gold)"
		_btn_defeat_rescue.disabled = not can_rescue
		_btn_defeat_rescue.modulate = Color.WHITE if can_rescue else Color(0.62, 0.62, 0.68, 0.80)
		if f_ui != null:
			_btn_defeat_rescue.add_theme_font_override("font", f_ui)
	if _btn_defeat_home != null:
		_btn_defeat_home.text = "الرئيسية" if is_ar else "Home"
		if f_ui != null:
			_btn_defeat_home.add_theme_font_override("font", f_ui)
	if _btn_defeat_retry != null:
		_btn_defeat_retry.text = "إعادة" if is_ar else "Retry"
		if f_ui != null:
			_btn_defeat_retry.add_theme_font_override("font", f_ui)


func _on_defeat_rescue_pressed() -> void:
	if state != GameplayState.DEFEAT:
		return
	var gs := _gs()
	if gs != null and gs.has_method("spend_currency"):
		if not bool(gs.call("spend_currency", "gold", 150)):
			_refresh_defeat_overlay()
			return
	_play_sfx("coin_ding")
	balls_left += 5
	registry.reopen_after_rescue()
	_defeat_delay_timer = 0.0
	_resolving_elapsed = 0.0
	_settle_stable_elapsed = 0.0
	state = GameplayState.READY
	if _defeat_overlay != null:
		_defeat_overlay.visible = false
	_refresh_hud()


func _on_language_changed(_lang: String) -> void:
	if _hud_root != null:
		_hud_root.theme = UiTheme.build_app_theme(_is_rtl())
	_refresh_hud()


func _refresh_hud() -> void:
	if _lbl_level == null:
		return
	var gs := _gs()
	var is_ar := _is_rtl()
	var f_ui: Font = UiTheme.get_font("ar" if is_ar else "en", 800)
	var f_num: Font = UiTheme.get_numeric_font(700)

	# Top-Center level pill: exact 'الدور X' (AR) / 'Level X' (EN)
	_lbl_level.text = ("الدور %d" % current_level_id) if is_ar else ("Level %d" % current_level_id)
	if f_ui != null:
		_lbl_level.add_theme_font_override("font", f_ui)

	# Top-Right Balls card
	if _lbl_balls_title != null:
		_lbl_balls_title.text = "الكرات" if is_ar else "BALLS"
		if f_ui != null:
			_lbl_balls_title.add_theme_font_override("font", f_ui)
	if _lbl_balls != null:
		_lbl_balls.text = str(balls_left)
		if f_num != null:
			_lbl_balls.add_theme_font_override("font", f_num)

	# Pause modal controls & labels
	if _lbl_gold != null:
		_lbl_gold.text = "%s: %s" % [("ذهب" if is_ar else "Gold"), UiTheme.format_int(int(gs.get("gold")) if gs != null else 2500)]
		if f_ui != null:
			_lbl_gold.add_theme_font_override("font", f_ui)
	if _lbl_pause_title != null:
		_lbl_pause_title.text = _tr_text("pause")
		if f_ui != null:
			_lbl_pause_title.add_theme_font_override("font", f_ui)
	if _btn_lang != null:
		_btn_lang.text = _tr_text("lang_btn")
		if f_ui != null:
			_btn_lang.add_theme_font_override("font", f_ui)
	if _btn_restart != null:
		_btn_restart.text = _tr_text("restart")
		if f_ui != null:
			_btn_restart.add_theme_font_override("font", f_ui)
	if _btn_close_drawer != null:
		_btn_close_drawer.text = _tr_text("resume")
		if f_ui != null:
			_btn_close_drawer.add_theme_font_override("font", f_ui)
	if _btn_pause_sound != null:
		var muted := bool(gs.get("muted")) if gs != null else false
		_btn_pause_sound.text = _tr_text("sound_off" if muted else "sound_on")
		if f_ui != null:
			_btn_pause_sound.add_theme_font_override("font", f_ui)
	if _btn_pause_quality != null:
		var q_key := "quality_" + _get_quality_profile()
		_btn_pause_quality.text = "%s: %s" % [_tr_text("quality_label"), _tr_text(q_key)]
		if f_ui != null:
			_btn_pause_quality.add_theme_font_override("font", f_ui)
	if _btn_pause_reduce_motion != null:
		_btn_pause_reduce_motion.text = _tr_text("reduce_motion_on" if _is_reduce_motion() else "reduce_motion_off")
		if f_ui != null:
			_btn_pause_reduce_motion.add_theme_font_override("font", f_ui)
	if _btn_pause_home != null:
		_btn_pause_home.text = _tr_text("home")
		if f_ui != null:
			_btn_pause_home.add_theme_font_override("font", f_ui)
	if _btn_prev_level != null:
		_btn_prev_level.text = "السابق" if is_ar else "Prev"
		_btn_prev_level.disabled = current_level_id <= 1
		if f_ui != null:
			_btn_prev_level.add_theme_font_override("font", f_ui)
	if _btn_next_level != null:
		var max_lv := int(gs.get("highest_unlocked_level")) if gs != null else current_level_id
		_btn_next_level.text = "التالي" if is_ar else "Next"
		_btn_next_level.disabled = current_level_id >= max_lv
		if f_ui != null:
			_btn_next_level.add_theme_font_override("font", f_ui)

	if _victory_overlay != null and _victory_overlay.visible:
		_refresh_victory_overlay()
	if _defeat_overlay != null and _defeat_overlay.visible:
		_refresh_defeat_overlay()
	if _unlock_overlay != null and _unlock_overlay.visible:
		_refresh_unlock_overlay()

