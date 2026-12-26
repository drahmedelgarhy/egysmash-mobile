class_name GraphicsShowcase
extends Node3D
## Section 7 Visual Prototype & Material Calibration Showcase for EGYSMASH (Godot 4.8).
## Displays all key hero materials in a sunlit Egyptian courtyard test bay and
## supports live switching between baseline/upgraded rendering, tone mappers
## (ACES / AgX / Filmic), quality profiles, and pooled VFX demo blasts.

const MODE_BASELINE := "baseline"
const MODE_UPGRADED := "upgraded"

const TONEMAP_ACES := "aces"
const TONEMAP_AGX := "agx"
const TONEMAP_FILMIC := "filmic"

const CANNON_GLB := "res://assets/arcade/arcade_cannon.glb"
const TNT_GLB := "res://assets/arcade/prop_tnt_barrel.glb"
const WOOD_BOX_GLB := "res://assets/arcade/arcade_wood_box_w1.glb"
const CAN_GLB := "res://assets/arcade/arcade_can.glb"
const GOLD_RELIC_GLB := "res://assets/arcade/prop_gold_relic.glb"
const JAR_CLASSIC_GLB := "res://assets/arcade/arcade_jar_classic.glb"
const JAR_TALL_GLB := "res://assets/arcade/arcade_jar_tall.glb"
const WAVE_BLOCK_GLB := "res://assets/arcade/arcade_wave_block.glb"
const PEDESTAL_GLB := "res://assets/arcade/tbl_t1_marble_lotus.glb"

var _camera: Camera3D = null
var _world_env: WorldEnvironment = null
var _sun: DirectionalLight3D = null
var _fill: DirectionalLight3D = null
var _vfx: VfxSpawner = null
var _water_mats: Array[ShaderMaterial] = []
var _contact_ao_nodes: Array[MeshInstance3D] = []
var _ground_mesh: MeshInstance3D = null
var _ground_baseline_mat: StandardMaterial3D = null
var _hud_layer: CanvasLayer = null
var _hud_label: Label = null

var _current_mode: String = MODE_UPGRADED
var _current_tonemap: String = TONEMAP_ACES
var _current_profile: String = MaterialLibrary.PROFILE_QUALITY
var _scene_built: bool = false


func _ready() -> void:
	_build_scene()
	_on_viewport_resized()
	var vp := get_viewport()
	if vp != null and not vp.size_changed.is_connected(_on_viewport_resized):
		vp.size_changed.connect(_on_viewport_resized)


func _build_scene() -> void:
	if _scene_built:
		return
	_scene_built = true

	# Ensure MaterialLibrary starts in our showcase default profile.
	MaterialLibrary.apply_quality_profile(_current_profile)

	_setup_lighting_and_camera()
	_build_courtyard_environment()
	_build_hero_props()

	_vfx = VfxSpawner.new()
	_vfx.name = "VfxSpawner"
	add_child(_vfx)

	_build_hud()
	_apply_mode_state()
	set_tonemap(_current_tonemap)
	_refresh_hud()


func _setup_lighting_and_camera() -> void:
	_camera = Camera3D.new()
	_camera.name = "ShowcaseCamera"
	_camera.fov = 44.0
	_camera.near = 0.1
	_camera.far = 140.0
	add_child(_camera)
	_camera.position = Vector3(0.0, 3.6, 8.8)
	_camera.look_at(Vector3(0.0, 0.92, -0.35), Vector3.UP)
	_camera.make_current()

	_world_env = WorldEnvironment.new()
	_world_env.name = "ShowcaseEnv"
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.14, 0.50, 0.94)
	sky_mat.sky_horizon_color = Color(0.64, 0.86, 1.0)
	sky_mat.ground_bottom_color = Color(0.84, 0.70, 0.46)
	sky_mat.ground_horizon_color = Color(0.95, 0.88, 0.70)
	sky.sky_material = sky_mat
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.84, 0.90, 0.98)
	env.ambient_light_energy = 0.36
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED if OS.has_feature("web") else Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.84
	_world_env.environment = env
	add_child(_world_env)

	_sun = DirectionalLight3D.new()
	_sun.name = "SunLight"
	_sun.light_color = Color(1.0, 0.95, 0.85)
	_sun.light_energy = 1.15
	_sun.shadow_enabled = true
	_sun.directional_shadow_max_distance = 28.0
	_sun.shadow_blur = 1.4
	_sun.shadow_bias = 0.025
	_sun.shadow_normal_bias = 1.1
	_sun.rotation_degrees = Vector3(-42.0, 30.0, 0.0)
	add_child(_sun)

	_fill = DirectionalLight3D.new()
	_fill.name = "FillLight"
	_fill.light_color = Color(0.68, 0.86, 1.0)
	_fill.light_energy = 0.30
	_fill.shadow_enabled = false
	_fill.rotation_degrees = Vector3(-20.0, -142.0, 0.0)
	add_child(_fill)


func _on_viewport_resized() -> void:
	if _camera == null or get_viewport() == null:
		return
	var sz := get_viewport().get_visible_rect().size
	if sz.x <= 0.0 or sz.y <= 0.0:
		return
	var aspect := sz.x / sz.y
	if aspect < 1.0:
		# Portrait 1080x1920 framing: pull back & widen slightly so full bay fits cleanly.
		var narrow_boost := maxf(0.0, 0.62 - aspect) * 28.0
		_camera.fov = minf(56.0, 44.0 + narrow_boost)
		_camera.position = Vector3(0.0, 4.1, 10.6)
		_camera.look_at(Vector3(0.0, 0.95, -0.35), Vector3.UP)
	else:
		# Landscape 1280x720 framing: intimate hero showcase distance.
		_camera.fov = 42.0
		_camera.position = Vector3(0.0, 3.25, 8.2)
		_camera.look_at(Vector3(0.0, 0.92, -0.35), Vector3.UP)


func _build_courtyard_environment() -> void:
	# Main sandstone courtyard floor (top surface flush at Y = 0.0).
	_ground_mesh = MeshInstance3D.new()
	_ground_mesh.name = "SandstoneFloor"
	var floor_bm := BoxMesh.new()
	floor_bm.size = Vector3(18.0, 0.4, 14.0)
	_ground_mesh.mesh = floor_bm
	_ground_mesh.position = Vector3(0.0, -0.2, 0.8)
	_ground_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ground_mesh.material_override = MaterialLibrary.get_ground_sandstone_material()
	add_child(_ground_mesh)

	_ground_baseline_mat = StandardMaterial3D.new()
	_ground_baseline_mat.albedo_texture = MaterialLibrary.get_texture(MaterialLibrary.TEX_SANDSTONE_EGY)
	_ground_baseline_mat.albedo_color = Color(0.96, 0.89, 0.76)
	_ground_baseline_mat.roughness = 0.84
	_ground_baseline_mat.metallic = 0.02
	_ground_baseline_mat.uv1_scale = Vector3(5.0, 5.0, 1.0)

	# Sandstone curbs framing rear Oasis water strip.
	var curb_mat := MaterialLibrary.get_table_material("Sand")
	var gold_mat := MaterialLibrary.get_table_material("Gold")

	var rear_curb := MeshInstance3D.new()
	rear_curb.name = "OasisCurbFront"
	var rcbm := BoxMesh.new()
	rcbm.size = Vector3(18.0, 0.16, 0.28)
	rcbm.material = curb_mat
	rear_curb.mesh = rcbm
	rear_curb.position = Vector3(0.0, 0.08, -2.05)
	rear_curb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(rear_curb)

	var rear_trim := MeshInstance3D.new()
	rear_trim.name = "OasisCurbGoldTrim"
	var rtbm := BoxMesh.new()
	rtbm.size = Vector3(18.0, 0.035, 0.30)
	rtbm.material = gold_mat
	rear_trim.mesh = rtbm
	rear_trim.position = Vector3(0.0, 0.165, -2.05)
	add_child(rear_trim)

	# Rear Oasis Water strip with dual-scrolling caustics shader.
	var rear_water := _create_water_strip("OasisWaterRear", Vector2(18.0, 4.4), Vector3(0.0, 0.06, -4.35), 4.8)
	add_child(rear_water)

	# Foreground shallow reflection canal strip so caustics read clearly in portrait too.
	var front_curb := MeshInstance3D.new()
	front_curb.name = "CanalCurbBack"
	var fcbm := BoxMesh.new()
	fcbm.size = Vector3(18.0, 0.12, 0.22)
	fcbm.material = curb_mat
	front_curb.mesh = fcbm
	front_curb.position = Vector3(0.0, 0.06, 3.82)
	front_curb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(front_curb)

	var front_water := _create_water_strip("OasisWaterFront", Vector2(18.0, 2.2), Vector3(0.0, 0.03, 5.02), 5.6)
	add_child(front_water)

	# Subtle Egyptian back parapet wall with flanking low sandstone piers.
	var back_wall := MeshInstance3D.new()
	back_wall.name = "CourtyardBackWall"
	var bwbm := BoxMesh.new()
	bwbm.size = Vector3(18.0, 1.35, 0.6)
	bwbm.material = curb_mat
	back_wall.mesh = bwbm
	back_wall.position = Vector3(0.0, 0.675, -6.75)
	back_wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(back_wall)

	var back_cap := MeshInstance3D.new()
	var bcbm := BoxMesh.new()
	bcbm.size = Vector3(18.2, 0.14, 0.72)
	bcbm.material = MaterialLibrary.get_table_material("Marble")
	back_cap.mesh = bcbm
	back_cap.position = Vector3(0.0, 1.40, -6.75)
	add_child(back_cap)


func _create_water_strip(node_name: String, size_xz: Vector2, pos: Vector3, uv_scale: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var pm := PlaneMesh.new()
	pm.size = size_xz
	var wm := MaterialLibrary.create_water_caustics_material(
		Color(0.05, 0.36, 0.54, 1.0),
		Color(0.14, 0.72, 0.79, 1.0),
		0.32,
		0.045
	)
	wm.set_shader_parameter("uv_scale", uv_scale)
	pm.material = wm
	mi.mesh = pm
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_water_mats.append(wm)
	return mi


func _add_contact_ao(pos: Vector3, rx: float, rz: float, opacity: float = 0.92) -> void:
	var ao := MaterialLibrary.create_contact_ao_mesh(rx, rz, opacity)
	ao.position = Vector3(pos.x, pos.y + 0.006, pos.z)
	add_child(ao)
	_contact_ao_nodes.append(ao)


func _instantiate_glb(path: String) -> Node3D:
	if not ResourceLoader.exists(path):
		return null
	var ps := ResourceLoader.load(path) as PackedScene
	if ps == null:
		return null
	return ps.instantiate() as Node3D


func _build_hero_props() -> void:
	# 1. Egyptian Marble Lotus Pedestal Platform (deck top at Y = 1.24).
	var pedestal := _instantiate_glb(PEDESTAL_GLB)
	var deck_top_y := 1.24
	if pedestal != null:
		pedestal.name = "HeroPedestal"
		pedestal.scale = Vector3(0.96, 0.72, 0.92)
		pedestal.position = Vector3(0.0, deck_top_y, -0.78)
		MaterialLibrary.apply_table_materials(pedestal)
		add_child(pedestal)
		_add_contact_ao(Vector3(0.0, 0.0, -0.78), 1.55, 1.05, 0.95)

	# 2. Pedestal Targets Lineup (left -> right across deck top Y = 1.24):
	#    a) Classic Ruby Glass Jar
	var jar_classic := _instantiate_glb(JAR_CLASSIC_GLB)
	if jar_classic != null:
		jar_classic.name = "RubyGlassJar"
		jar_classic.scale = Vector3.ONE * 0.68
		jar_classic.position = Vector3(-1.22, deck_top_y + 0.34, -0.68)
		MaterialLibrary.apply_piece_materials(jar_classic, "jamJar", "red")
		add_child(jar_classic)
		_add_contact_ao(Vector3(-1.22, deck_top_y, -0.68), 0.34, 0.34, 0.78)

	#    b) Tall Sapphire Glass Jar
	var jar_tall := _instantiate_glb(JAR_TALL_GLB)
	if jar_tall != null:
		jar_tall.name = "SapphireTallJar"
		jar_tall.scale = Vector3.ONE * 0.56
		jar_tall.position = Vector3(-0.46, deck_top_y + 0.98 * 0.56, -0.82)
		MaterialLibrary.apply_piece_materials(jar_tall, "jarTall", "blue")
		add_child(jar_tall)
		_add_contact_ao(Vector3(-0.46, deck_top_y, -0.82), 0.28, 0.28, 0.78)

	#    c) Gold Relic Metallic Target
	var relic := _instantiate_glb(GOLD_RELIC_GLB)
	if relic != null:
		relic.name = "GoldRelicTarget"
		relic.scale = Vector3.ONE * 0.74
		relic.position = Vector3(0.36, deck_top_y + 0.37, -0.68)
		relic.rotation_degrees.y = -18.0
		MaterialLibrary.enhance_glb_pbr_materials(relic, "goldTarget")
		add_child(relic)
		_add_contact_ao(Vector3(0.36, deck_top_y, -0.68), 0.44, 0.38, 0.88)

	#    d) Metallic Can Target
	var can := _instantiate_glb(CAN_GLB)
	if can != null:
		can.name = "MetallicCanTarget"
		can.scale = Vector3.ONE * 0.72
		can.position = Vector3(1.22, deck_top_y + 0.36, -0.70)
		MaterialLibrary.apply_piece_materials(can, "can", "blue")
		add_child(can)
		_add_contact_ao(Vector3(1.22, deck_top_y, -0.70), 0.33, 0.33, 0.82)

	# 3. Left Courtyard Floor Props: Wooden Crate + Sculpted TNT Barrel.
	var crate := _instantiate_glb(WOOD_BOX_GLB)
	if crate != null:
		crate.name = "WoodenCrate"
		crate.scale = Vector3.ONE * 0.82
		crate.position = Vector3(-2.15, 0.445, 0.45)
		crate.rotation_degrees.y = 24.0
		MaterialLibrary.apply_piece_materials(crate, "woodBox", "wood", "w1")
		add_child(crate)
		_add_contact_ao(Vector3(-2.15, 0.0, 0.45), 0.62, 0.62, 0.92)

	var tnt := _instantiate_glb(TNT_GLB)
	if tnt != null:
		tnt.name = "TntBarrel"
		tnt.scale = Vector3.ONE * 0.86
		tnt.position = Vector3(-1.35, 0.43, 1.25)
		tnt.rotation_degrees.y = -20.0
		MaterialLibrary.enhance_glb_pbr_materials(tnt, "tntBarrel")
		add_child(tnt)
		_add_contact_ao(Vector3(-1.35, 0.0, 1.25), 0.50, 0.50, 0.92)

	# 4. Right Courtyard Floor Props: Carved Stone Block + Bronze Shield.
	var stone := _instantiate_glb(WAVE_BLOCK_GLB)
	if stone != null:
		stone.name = "CarvedStoneBlock"
		stone.scale = Vector3.ONE * 0.84
		stone.position = Vector3(2.12, 0.42, 0.45)
		stone.rotation_degrees.y = -22.0
		MaterialLibrary.apply_piece_materials(stone, "waveBlock", "sky")
		add_child(stone)
		_add_contact_ao(Vector3(2.12, 0.0, 0.45), 0.58, 0.58, 0.90)

	var shield := _build_bronze_shield()
	shield.position = Vector3(1.38, 0.46, 1.18)
	shield.rotation_degrees.y = -26.0
	add_child(shield)
	_add_contact_ao(Vector3(1.38, 0.0, 1.18), 0.64, 0.34, 0.88)

	# 5. Foreground Center: Sandstone Plinth + Upgraded Mechanical Royal Cannon.
	var plinth := MeshInstance3D.new()
	plinth.name = "CannonPlinth"
	var pbm := BoxMesh.new()
	pbm.size = Vector3(1.62, 0.22, 1.62)
	pbm.material = MaterialLibrary.get_table_material("Sand")
	plinth.mesh = pbm
	plinth.position = Vector3(0.0, 0.11, 2.55)
	plinth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(plinth)

	var plinth_trim := MeshInstance3D.new()
	plinth_trim.name = "CannonPlinthTrim"
	var ptbm := BoxMesh.new()
	ptbm.size = Vector3(1.70, 0.04, 1.70)
	ptbm.material = MaterialLibrary.get_table_material("Gold")
	plinth_trim.mesh = ptbm
	plinth_trim.position = Vector3(0.0, 0.21, 2.55)
	add_child(plinth_trim)
	_add_contact_ao(Vector3(0.0, 0.0, 2.55), 1.08, 1.08, 0.94)

	var cannon := _instantiate_glb(CANNON_GLB)
	if cannon != null:
		cannon.name = "RoyalCannon"
		cannon.scale = Vector3.ONE * 0.68
		cannon.position = Vector3(0.0, 0.22, 2.55)
		cannon.rotation_degrees.y = 148.0
		MaterialLibrary.apply_cannon_materials(cannon)
		add_child(cannon)
		_add_contact_ao(Vector3(0.0, 0.22, 2.55), 0.72, 0.84, 0.85)


func _build_bronze_shield() -> Node3D:
	var root := Node3D.new()
	root.name = "BronzeShield"

	var frame_mi := MeshInstance3D.new()
	var fbm := BoxMesh.new()
	fbm.size = Vector3(1.04, 0.82, 0.22)
	fbm.material = MaterialLibrary.get_shield_material("frame")
	frame_mi.mesh = fbm
	frame_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(frame_mi)

	var plate_mi := MeshInstance3D.new()
	var pbm := BoxMesh.new()
	pbm.size = Vector3(0.84, 0.64, 0.245)
	pbm.material = MaterialLibrary.get_shield_material("plate")
	plate_mi.mesh = pbm
	plate_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(plate_mi)

	var boss := MeshInstance3D.new()
	var oct := SphereMesh.new()
	oct.radius = 0.14
	oct.height = 0.28
	oct.radial_segments = 4
	oct.rings = 1
	oct.material = MaterialLibrary.get_shield_material("gem")
	boss.mesh = oct
	boss.position.z = 0.14
	root.add_child(boss)

	var stand := MeshInstance3D.new()
	var sbm := BoxMesh.new()
	sbm.size = Vector3(0.68, 0.08, 0.36)
	sbm.material = MaterialLibrary.get_shield_material("plate")
	stand.mesh = sbm
	stand.position.y = -0.42
	stand.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(stand)

	return root


func _build_hud() -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.name = "ShowcaseHUD"
	add_child(_hud_layer)

	var panel := PanelContainer.new()
	panel.layout_direction = Control.LAYOUT_DIRECTION_LTR
	panel.position = Vector2(14, 14)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.08, 0.14, 0.78)
	style.set_corner_radius_all(10)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	panel.add_theme_stylebox_override("panel", style)
	_hud_layer.add_child(panel)

	_hud_label = Label.new()
	_hud_label.add_theme_color_override("font_color", Color(0.98, 0.94, 0.84))
	_hud_label.add_theme_font_size_override("font_size", 15)
	panel.add_child(_hud_label)


func _refresh_hud() -> void:
	if _hud_label != null:
		if _current_mode == MODE_BASELINE:
			_hud_label.text = "MODE: BASELINE  |  TONEMAP: LINEAR  |  PROFILE: BASELINE (OFF)"
		else:
			_hud_label.text = "MODE: %s  |  TONEMAP: %s  |  PROFILE: %s" % [
				_current_mode.to_upper(),
				_current_tonemap.to_upper(),
				_current_profile.to_upper(),
			]


func _apply_mode_state() -> void:
	var is_upgraded := (_current_mode == MODE_UPGRADED)
	var is_compat := OS.has_feature("web") or RenderingServer.get_current_rendering_method() == "gl_compatibility"

	if is_upgraded:
		MaterialLibrary.apply_quality_profile(_current_profile)
		if _ground_mesh != null:
			_ground_mesh.material_override = MaterialLibrary.get_ground_sandstone_material()
		if _sun != null:
			_sun.shadow_enabled = (_current_profile != MaterialLibrary.PROFILE_PERFORMANCE)
			_sun.directional_shadow_max_distance = 28.0
			_sun.shadow_blur = 1.6
			_sun.directional_shadow_mode = (
				DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
				if (_current_profile == MaterialLibrary.PROFILE_QUALITY and not is_compat)
				else DirectionalLight3D.SHADOW_ORTHOGONAL
			)
		if _world_env != null and _world_env.environment != null:
			_world_env.environment.reflected_light_source = (
				Environment.REFLECTION_SOURCE_DISABLED if (is_compat or _current_profile == MaterialLibrary.PROFILE_PERFORMANCE) else Environment.REFLECTION_SOURCE_SKY
			)
			set_tonemap(_current_tonemap)
	else:
		MaterialLibrary.apply_quality_profile(MaterialLibrary.PROFILE_PERFORMANCE)
		if _ground_mesh != null and _ground_baseline_mat != null:
			_ground_mesh.material_override = _ground_baseline_mat
		if _sun != null:
			_sun.shadow_enabled = true
			_sun.directional_shadow_max_distance = 100.0
			_sun.shadow_blur = 0.0
			_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		if _world_env != null and _world_env.environment != null:
			_world_env.environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
			_world_env.environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
			_world_env.environment.tonemap_exposure = 1.0

	for ao in _contact_ao_nodes:
		if is_instance_valid(ao):
			ao.visible = is_upgraded and (_current_profile != MaterialLibrary.PROFILE_PERFORMANCE)

	for wm in _water_mats:
		if wm != null:
			wm.set_shader_parameter("enabled", 1.0 if is_upgraded else 0.0)


# ==================== PUBLIC API ====================

func set_mode(mode_name: String) -> void:
	var norm := mode_name.strip_edges().to_lower()
	_current_mode = MODE_BASELINE if norm == MODE_BASELINE else MODE_UPGRADED
	_apply_mode_state()
	_refresh_hud()


func set_tonemap(tm_name: String) -> void:
	var norm := tm_name.strip_edges().to_lower()
	match norm:
		TONEMAP_AGX:
			_current_tonemap = TONEMAP_AGX
		TONEMAP_FILMIC:
			_current_tonemap = TONEMAP_FILMIC
		_:
			_current_tonemap = TONEMAP_ACES
	if _world_env == null or _world_env.environment == null:
		return
	var env := _world_env.environment
	if _current_mode == MODE_BASELINE:
		env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
		env.tonemap_exposure = 1.0
	else:
		match _current_tonemap:
			TONEMAP_AGX:
				env.tonemap_mode = Environment.TONE_MAPPER_AGX
				env.tonemap_exposure = 0.94
			TONEMAP_FILMIC:
				env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
				env.tonemap_exposure = 0.86
			_:
				env.tonemap_mode = Environment.TONE_MAPPER_ACES
				env.tonemap_exposure = 0.82
	_refresh_hud()


func set_profile(profile_name: String) -> void:
	var norm := profile_name.strip_edges().to_lower()
	if norm != MaterialLibrary.PROFILE_PERFORMANCE and norm != MaterialLibrary.PROFILE_QUALITY and norm != MaterialLibrary.PROFILE_BALANCED:
		norm = MaterialLibrary.PROFILE_BALANCED
	_current_profile = norm
	_apply_mode_state()
	_refresh_hud()


func set_hud_visible(visible_flag: bool) -> void:
	if _hud_layer != null:
		_hud_layer.visible = visible_flag


func trigger_demo_blast() -> void:
	if _vfx == null:
		return
	_vfx.spawn_tnt_explosion(Vector3(-1.35, 0.55, 1.25), 1.35)
	_vfx.spawn_shatter(Vector3(-0.46, 1.78, -0.82), Color(0.08, 0.42, 0.96), true)
	_vfx.spawn_shatter(Vector3(-2.15, 0.65, 0.45), Color(0.84, 0.54, 0.28), false)
	_vfx.spawn_metal_sparks(Vector3(1.22, 1.65, -0.70))


func get_showcase_snapshot() -> Dictionary:
	return {
		"mode": _current_mode,
		"tonemap": _current_tonemap,
		"profile": _current_profile,
		"material_count": MaterialLibrary.get_material_count(),
		"active_vfx": _vfx.get_active_count() if _vfx != null else 0,
		"static_mem_mb": float(OS.get_static_memory_usage()) / (1024.0 * 1024.0),
	}
