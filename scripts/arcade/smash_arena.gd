class_name SmashArena
extends Node3D
## EGYSMASH — Official Godot 4.8 + JoltPhysics Smash Arena Controller.
## Continuous free-fire cannon, ballistic trajectory solver, 24 handcrafted + procedural
## levels, occluded TNT chain reactions, moving shields/rafts, and Cairo RTL/LTR HUD.

const GRAVITY := -18.5
const CANNON_POS := Vector3(0.0, -0.35, 8.2)
const CAM_POS := Vector3(0.0, 2.55, 12.7)
const CAM_LOOK := Vector3(0.0, 1.05, 0.0)
const FIRE_COOLDOWN := 0.18
const BASE_BALL_RADIUS := 0.215

const COLOR_MAP := {
	"blue": Color(0.11, 0.45, 0.96),
	"red": Color(0.93, 0.18, 0.28),
	"orange": Color(0.98, 0.52, 0.10),
	"yellow": Color(0.99, 0.82, 0.12),
	"green": Color(0.12, 0.78, 0.36),
	"purple": Color(0.58, 0.22, 0.92),
	"wood": Color(0.68, 0.42, 0.20),
	"sky": Color(0.18, 0.78, 0.98),
	"pink": Color(0.96, 0.32, 0.66),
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
	"colorBox": "res://assets/arcade/arcade_color_box.glb",
	"woodBox": "res://assets/arcade/arcade_wood_box_w1.glb",
	"jarRound": "res://assets/arcade/arcade_jar_round.glb",
	"jarTall": "res://assets/arcade/arcade_jar_tall.glb",
	"jarWide": "res://assets/arcade/arcade_jar_wide.glb",
	"jamJar": "res://assets/arcade/arcade_jam_jar.glb",
	"woodBeam": "res://assets/arcade/arcade_beam_wood.glb",
	"colorBeam": "res://assets/arcade/arcade_beam.glb",
	"waveBlock": "res://assets/arcade/arcade_wave_block.glb",
}

var registry: TargetRegistry = TargetRegistry.new()
var current_level_id: int = 1
var current_level_data: Dictionary = {}
var current_run_id: String = ""
var balls_left: int = 24
var shots_fired: int = 0
var active_projectiles: int = 0
var fire_timer: float = 0.0
var elapsed_level_time: float = 0.0
var aim_world_target: Vector3 = Vector3(0.0, 1.2, 0.0)
var is_pointer_down: bool = false
var _recoil_offset: float = 0.0
var _shake_amp: float = 0.0
var _defeat_delay_timer: float = 0.0

var _camera: Camera3D
var _world_env: WorldEnvironment
var _sun: DirectionalLight3D
var _backdrop_mesh: MeshInstance3D
var _cannon_pivot: Node3D
var _cannon_barrel: Node3D
var _traj_dots: Array[MeshInstance3D] = []
var _reticle_ring: MeshInstance3D
var _level_root: Node3D
var _projectiles_root: Node3D
var _vfx_root: Node3D
const VfxSpawnerScript := preload("res://scripts/arcade/vfx_spawner.gd")

var _vfx_spawner: Node3D = null
var _moving_bodies: Array[Dictionary] = [] # { body, base_pos, axis, amp, speed, phase }
var _active_pieces: Array[DestructiblePiece] = []
var _glb_cache: Dictionary = {}

# HUD Controls
var _hud_layer: CanvasLayer
var _lbl_level: Label
var _lbl_targets: Label
var _lbl_gold: Label
var _lbl_balls: Label
var _lbl_hint: Label
var _btn_lang: Button
var _btn_restart: Button
var _overlay_panel: PanelContainer
var _lbl_overlay_title: Label
var _lbl_overlay_sub: Label
var _btn_overlay_action: Button


func _gs() -> Node:
	return get_node_or_null("/root/GameState")


func _loc() -> Node:
	return get_node_or_null("/root/Localization")


func _sfx() -> Node:
	return get_node_or_null("/root/AudioSfx")


func _play_sfx(sfx_name: String) -> void:
	var sfx := _sfx()
	if sfx != null and sfx.has_method("play"):
		sfx.call("play", sfx_name)


func _tr_text(key: String) -> String:
	var loc := _loc()
	if loc != null:
		return str(loc.call("tr_key", key))
	return key


func _ready() -> void:
	_setup_scene_nodes()
	_build_hud()
	var loc := _loc()
	if loc != null and loc.has_signal("language_changed"):
		loc.connect("language_changed", _on_language_changed)
	var gs := _gs()
	if gs != null and gs.has_signal("state_changed"):
		gs.connect("state_changed", _refresh_hud)
	var start_lv := int(gs.get("current_level")) if gs != null else 1
	load_level(start_lv)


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

	# 2. Bright stylized Egyptian Environment + Soft Sun Shadows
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
	env.ambient_light_energy = 0.32
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.78
	_world_env.environment = env
	add_child(_world_env)

	_sun = DirectionalLight3D.new()
	_sun.light_color = Color(1.0, 0.95, 0.85)
	_sun.light_energy = 0.98
	_sun.shadow_enabled = true
	_sun.rotation_degrees = Vector3(-42.0, 28.0, 0.0)
	add_child(_sun)

	var fill := DirectionalLight3D.new()
	fill.light_color = Color(0.68, 0.86, 1.0)
	fill.light_energy = 0.24
	fill.rotation_degrees = Vector3(-18.0, -140.0, 0.0)
	add_child(fill)

	# 3. Backdrop plane displaying our arena backgrounds
	_backdrop_mesh = MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(26.0, 44.0)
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

	# 5. Royal Cannon (Blender GLB + smooth aim pivot + recoil child)
	_cannon_pivot = Node3D.new()
	_cannon_pivot.position = CANNON_POS
	add_child(_cannon_pivot)

	_cannon_barrel = Node3D.new()
	_cannon_pivot.add_child(_cannon_barrel)

	var cannon_glb := _instantiate_glb("res://assets/arcade/arcade_cannon.glb")
	if cannon_glb != null:
		cannon_glb.scale = Vector3.ONE * 0.78
		cannon_glb.rotation_degrees.y = 180.0
		_cannon_barrel.add_child(cannon_glb)
	else:
		var cyl := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.24
		cm.bottom_radius = 0.34
		cm.height = 1.35
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.10, 0.34, 0.85)
		mat.metallic = 0.65
		mat.roughness = 0.28
		cm.material = mat
		cyl.mesh = cm
		cyl.rotation_degrees.x = 90.0
		cyl.position.z = -0.35
		_cannon_barrel.add_child(cyl)

	# 6. 16-dot Ballistic Trajectory Preview + Reticle Ring
	var dot_mat := StandardMaterial3D.new()
	dot_mat.albedo_color = Color(1.0, 0.95, 0.72)
	dot_mat.emission_enabled = true
	dot_mat.emission = Color(1.0, 0.84, 0.25)
	dot_mat.emission_energy_multiplier = 0.8
	for i in range(16):
		var dot := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = lerpf(0.075, 0.038, float(i) / 15.0)
		sm.height = sm.radius * 2.0
		sm.material = dot_mat
		dot.mesh = sm
		dot.visible = false
		add_child(dot)
		_traj_dots.append(dot)

	_reticle_ring = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.20
	tm.outer_radius = 0.28
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(1.0, 0.86, 0.18)
	rmat.emission_enabled = true
	rmat.emission = Color(1.0, 0.78, 0.12)
	rmat.emission_energy_multiplier = 0.9
	tm.material = rmat
	_reticle_ring.mesh = tm
	_reticle_ring.rotation_degrees.x = 90.0
	_reticle_ring.visible = false
	add_child(_reticle_ring)


func _build_hud() -> void:
	_hud_layer = CanvasLayer.new()
	add_child(_hud_layer)

	var root_ctl := Control.new()
	root_ctl.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_ctl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(root_ctl)

	# Top Bar Container
	var top_margin := MarginContainer.new()
	top_margin.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_margin.add_theme_constant_override("margin_top", 28)
	top_margin.add_theme_constant_override("margin_left", 24)
	top_margin.add_theme_constant_override("margin_right", 24)
	top_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctl.add_child(top_margin)

	var top_hbox := HBoxContainer.new()
	top_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_hbox.add_theme_constant_override("separation", 14)
	top_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	top_margin.add_child(top_hbox)

	var btn_prev := _make_pill_button("<", Color(0.10, 0.28, 0.68))
	btn_prev.pressed.connect(func(): load_level(maxi(1, current_level_id - 1)))
	top_hbox.add_child(btn_prev)

	_lbl_level = _make_pill_label("الدور 1", Color(0.11, 0.34, 0.82), 34)
	top_hbox.add_child(_lbl_level)

	var btn_next := _make_pill_button(">", Color(0.10, 0.28, 0.68))
	btn_next.pressed.connect(func(): load_level(current_level_id + 1))
	top_hbox.add_child(btn_next)

	_lbl_targets = _make_pill_label("الأهداف: 14", Color(0.08, 0.56, 0.36), 30)
	top_hbox.add_child(_lbl_targets)

	_lbl_gold = _make_pill_label("2500", Color(0.76, 0.52, 0.06), 30)
	top_hbox.add_child(_lbl_gold)

	_btn_lang = _make_pill_button("EN", Color(0.36, 0.18, 0.68))
	_btn_lang.pressed.connect(func():
		var gs := _gs()
		var loc := _loc()
		if gs != null and loc != null:
			loc.call("apply_language", "en" if str(gs.get("language")) == "ar" else "ar")
	)
	top_hbox.add_child(_btn_lang)

	_btn_restart = _make_pill_button("إعادة", Color(0.76, 0.22, 0.26))
	_btn_restart.pressed.connect(func(): load_level(current_level_id))
	top_hbox.add_child(_btn_restart)

	# Bottom Ball Counter + Hint
	var bot_vbox := VBoxContainer.new()
	bot_vbox.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bot_vbox.offset_top = -170
	bot_vbox.offset_bottom = -36
	bot_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	bot_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctl.add_child(bot_vbox)

	_lbl_hint = Label.new()
	_lbl_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_hint.add_theme_font_size_override("font_size", 28)
	_lbl_hint.add_theme_color_override("font_color", Color(1.0, 0.98, 0.90))
	_lbl_hint.add_theme_color_override("font_outline_color", Color(0.06, 0.14, 0.32))
	_lbl_hint.add_theme_constant_override("outline_size", 6)
	bot_vbox.add_child(_lbl_hint)

	var ball_center := CenterContainer.new()
	ball_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bot_vbox.add_child(ball_center)
	_lbl_balls = _make_pill_label("الكرات: 24", Color(0.08, 0.24, 0.62), 36)
	ball_center.add_child(_lbl_balls)

	# Victory / Defeat Overlay Card
	var center_overlay := CenterContainer.new()
	center_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	center_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctl.add_child(center_overlay)

	_overlay_panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.18, 0.44, 0.96)
	sb.border_color = Color(0.98, 0.80, 0.22)
	sb.set_border_width_all(5)
	sb.set_corner_radius_all(32)
	sb.set_content_margin_all(42)
	_overlay_panel.add_theme_stylebox_override("panel", sb)
	_overlay_panel.visible = false
	center_overlay.add_child(_overlay_panel)

	var ov_vbox := VBoxContainer.new()
	ov_vbox.add_theme_constant_override("separation", 24)
	ov_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_overlay_panel.add_child(ov_vbox)

	_lbl_overlay_title = Label.new()
	_lbl_overlay_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_overlay_title.add_theme_font_size_override("font_size", 58)
	_lbl_overlay_title.add_theme_color_override("font_color", Color(1.0, 0.86, 0.24))
	ov_vbox.add_child(_lbl_overlay_title)

	_lbl_overlay_sub = Label.new()
	_lbl_overlay_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_overlay_sub.add_theme_font_size_override("font_size", 34)
	_lbl_overlay_sub.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0))
	ov_vbox.add_child(_lbl_overlay_sub)

	_btn_overlay_action = _make_pill_button("الدور التالي", Color(0.10, 0.68, 0.34))
	_btn_overlay_action.add_theme_font_size_override("font_size", 36)
	_btn_overlay_action.pressed.connect(_on_overlay_action_pressed)
	ov_vbox.add_child(_btn_overlay_action)


func _make_pill_label(text: String, bg: Color, font_size: int) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", Color.WHITE)
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = Color(0.98, 0.82, 0.28, 0.85)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(22)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	lbl.add_theme_stylebox_override("normal", sb)
	return lbl


func _make_pill_button(text: String, bg: Color) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.add_theme_font_size_override("font_size", 30)
	btn.add_theme_color_override("font_color", Color.WHITE)
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = Color(0.98, 0.82, 0.28, 0.9)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(22)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	btn.add_theme_stylebox_override("normal", sb)
	var sb_h := sb.duplicate() as StyleBoxFlat
	sb_h.bg_color = bg.lightened(0.14)
	btn.add_theme_stylebox_override("hover", sb_h)
	btn.add_theme_stylebox_override("pressed", sb)
	return btn


func load_level(level_id: int) -> void:
	_clear_level()
	current_level_id = maxi(1, level_id)
	current_level_data = LevelLoader.get_level(current_level_id)
	current_run_id = "lv%d_%d" % [current_level_id, Time.get_ticks_msec()]
	balls_left = int(current_level_data.get("balls", 20))
	shots_fired = 0
	active_projectiles = 0
	elapsed_level_time = 0.0
	_defeat_delay_timer = 0.0
	registry.reset()
	if _overlay_panel != null:
		_overlay_panel.visible = false

	_apply_environment(str(current_level_data.get("env", "oasis")))
	_spawn_tables(current_level_data.get("tables", []))
	_spawn_anchors(current_level_data.get("anchors", []))
	_spawn_shields(current_level_data.get("shields", []))
	_spawn_pieces(current_level_data.get("pieces", []))
	_refresh_hud()


func _clear_level() -> void:
	_moving_bodies.clear()
	_active_pieces.clear()
	for child in _level_root.get_children():
		child.queue_free()
	for child in _projectiles_root.get_children():
		child.queue_free()
	if _vfx_spawner != null and _vfx_spawner.has_method("clear_all"):
		_vfx_spawner.call("clear_all")


func _apply_environment(env_name: String) -> void:
	var bg_path: String = str(ENV_BG_MAP.get(env_name, ENV_BG_MAP["oasis"]))
	if ResourceLoader.exists(bg_path):
		var tex := ResourceLoader.load(bg_path) as Texture2D
		if tex != null:
			var mat := StandardMaterial3D.new()
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.albedo_texture = tex
			_backdrop_mesh.material_override = mat


func _spawn_tables(tables: Array) -> void:
	var table_mat := StandardMaterial3D.new()
	table_mat.albedo_color = Color(0.88, 0.82, 0.72)
	table_mat.roughness = 0.48
	table_mat.metallic = 0.04
	if ResourceLoader.exists("res://assets/arcade/tex_marble_cream.jpg"):
		table_mat.albedo_texture = ResourceLoader.load("res://assets/arcade/tex_marble_cream.jpg") as Texture2D

	var trim_mat := StandardMaterial3D.new()
	trim_mat.albedo_color = Color(0.96, 0.76, 0.16)
	trim_mat.metallic = 0.82
	trim_mat.roughness = 0.26

	var phys := PhysicsMaterial.new()
	phys.friction = 0.68
	phys.bounce = 0.14

	for t_var in tables:
		var t: Dictionary = t_var
		var w := float(t.get("w", 3.3))
		var d := float(t.get("d", 1.5))
		var h := 0.36
		var base_pos := Vector3(float(t.get("x", 0.0)), float(t.get("y", 0.0)) - h * 0.5, float(t.get("z", 0.0)))
		var move_amp := float(t.get("moveAmp", 0.0))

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

		var top_mi := MeshInstance3D.new()
		var top_bm := BoxMesh.new()
		top_bm.size = Vector3(w, h, d)
		top_bm.material = table_mat
		top_mi.mesh = top_bm
		top_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		body.add_child(top_mi)

		var trim_mi := MeshInstance3D.new()
		var trim_bm := BoxMesh.new()
		trim_bm.size = Vector3(w + 0.08, 0.09, d + 0.08)
		trim_bm.material = trim_mat
		trim_mi.mesh = trim_bm
		trim_mi.position.y = h * 0.35
		body.add_child(trim_mi)

		# Support pedestal beneath non-moving tables
		if move_amp <= 0.001:
			var leg_mi := MeshInstance3D.new()
			var leg_bm := BoxMesh.new()
			leg_bm.size = Vector3(w * 0.62, 1.4, d * 0.62)
			leg_bm.material = table_mat
			leg_mi.mesh = leg_bm
			leg_mi.position.y = -0.88
			body.add_child(leg_mi)

		_level_root.add_child(body)
		if move_amp > 0.001:
			_moving_bodies.append({
				"body": body,
				"base_pos": base_pos,
				"axis": str(t.get("moveAxis", "x")),
				"amp": move_amp,
				"speed": float(t.get("moveSpeed", 1.25)),
				"phase": float(t.get("movePhase", 0.0)),
			})


func _spawn_anchors(anchors: Array) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.54, 0.36, 0.16)
	mat.metallic = 0.72
	mat.roughness = 0.34

	var phys := PhysicsMaterial.new()
	phys.friction = 0.45
	phys.bounce = 0.48

	for a_var in anchors:
		var a: Dictionary = a_var
		var body := StaticBody3D.new()
		var w := float(a.get("w", 0.38))
		var h := float(a.get("h", 0.82))
		var d := float(a.get("d", 0.42))
		body.position = Vector3(float(a.get("x", 0.0)), float(a.get("y", 0.4)), float(a.get("z", 0.0)))
		body.collision_layer = 8
		body.collision_mask = 2 | 4
		body.physics_material_override = phys

		var col := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(w, h, d)
		col.shape = box
		body.add_child(col)

		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(w, h, d)
		bm.material = mat
		mi.mesh = bm
		body.add_child(mi)
		_level_root.add_child(body)


func _spawn_shields(shields: Array) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.84, 0.62, 0.20)
	mat.metallic = 0.85
	mat.roughness = 0.24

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

		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(w, h, d)
		bm.material = mat
		mi.mesh = bm
		body.add_child(mi)
		_level_root.add_child(body)

		var amp := float(s.get("moveAmp", s.get("amp", 1.4)))
		if amp > 0.001:
			_moving_bodies.append({
				"body": body,
				"base_pos": base_pos,
				"axis": str(s.get("moveAxis", "x")),
				"amp": amp,
				"speed": float(s.get("moveSpeed", s.get("speed", 1.35))),
				"phase": float(s.get("movePhase", s.get("phase", 0.0))),
			})


func _spawn_pieces(pieces: Array) -> void:
	for p_var in pieces:
		var p: Dictionary = p_var
		var piece := DestructiblePiece.new()
		var kind := str(p.get("kind", "can"))
		var w := float(p.get("w", 0.5))
		var h := float(p.get("h", 0.6))
		var d := float(p.get("d", 0.5))
		var col_name := str(p.get("color", "blue"))
		var tint: Color = COLOR_MAP.get(col_name, COLOR_MAP["blue"])
		if kind == "tntBarrel":
			tint = Color(0.88, 0.14, 0.14)
		elif kind == "goldTarget":
			tint = Color(1.0, 0.80, 0.12)

		var shape: Shape3D
		if kind in ["can", "jarRound", "jarTall", "jarWide", "jamJar", "tntBarrel"]:
			var cs := CylinderShape3D.new()
			cs.radius = maxf(w, d) * 0.48
			cs.height = h
			shape = cs
		else:
			var bs := BoxShape3D.new()
			bs.size = Vector3(w, h, d)
			shape = bs

		var pmat := PhysicsMaterial.new()
		pmat.friction = 0.62 if kind in ["woodBox", "woodBeam", "colorBox"] else 0.50
		pmat.bounce = 0.08 if kind in ["jarRound", "jarTall", "jarWide", "jamJar"] else 0.16

		var visual := _create_piece_visual(kind, Vector3(w, h, d), tint)
		piece.setup(p, visual, shape, pmat)

		var pos := Vector3(float(p.get("x", 0.0)), float(p.get("y", 0.3)), float(p.get("z", 0.0)))
		piece.position = pos
		piece.initial_pos = pos
		piece.rotation = Vector3(float(p.get("rotX", 0.0)), float(p.get("rotY", 0.0)), float(p.get("rotZ", 0.0)))
		piece.piece_destroyed.connect(_on_piece_destroyed)
		piece.tnt_detonated.connect(_on_tnt_detonated)
		_level_root.add_child(piece)
		_active_pieces.append(piece)

		registry.register_target(piece.piece_id, piece.kind, piece.is_target)


func _create_piece_visual(kind: String, dims: Vector3, tint: Color) -> Node3D:
	var glb_path: String = str(PIECE_GLB_MAP.get(kind, ""))
	var inst := _instantiate_glb(glb_path) if not glb_path.is_empty() else null
	if inst != null:
		# Normalize GLB bounds to match exact physics dimensions
		var aabb := _compute_hierarchy_aabb(inst)
		if aabb.size.x > 0.01 and aabb.size.y > 0.01 and aabb.size.z > 0.01:
			inst.scale = Vector3(dims.x / aabb.size.x, dims.y / aabb.size.y, dims.z / aabb.size.z)
			var center_offset := aabb.get_center() * inst.scale
			inst.position = -center_offset
		if kind in ["can", "colorBox", "colorBeam", "jarRound", "jarTall", "jarWide", "jamJar", "waveBlock"]:
			_tint_meshes(inst, tint, kind in ["jarRound", "jarTall", "jarWide", "jamJar"])
		return inst

	# Fallback procedural stylized mesh (e.g. TNT barrel, goldTarget, or headless mode)
	var mi := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.roughness = 0.24 if kind == "goldTarget" else 0.42
	mat.metallic = 0.88 if kind == "goldTarget" else 0.08
	if kind in ["can", "jarRound", "jarTall", "jarWide", "jamJar", "tntBarrel"]:
		var cm := CylinderMesh.new()
		cm.top_radius = dims.x * 0.48
		cm.bottom_radius = dims.x * 0.48
		cm.height = dims.y
		cm.material = mat
		mi.mesh = cm
	else:
		var bm := BoxMesh.new()
		bm.size = dims
		bm.material = mat
		mi.mesh = bm
	return mi


func _instantiate_glb(path: String) -> Node3D:
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	if not _glb_cache.has(path):
		var res := ResourceLoader.load(path)
		_glb_cache[path] = res
	var packed: Variant = _glb_cache[path]
	if packed is PackedScene:
		return (packed as PackedScene).instantiate() as Node3D
	return null


func _compute_hierarchy_aabb(node: Node3D) -> AABB:
	var combined := AABB()
	var first := true
	for child in node.find_children("*", "MeshInstance3D", true, false):
		var mi := child as MeshInstance3D
		if mi.mesh == null:
			continue
		var a := mi.transform * mi.mesh.get_aabb()
		if first:
			combined = a
			first = false
		else:
			combined = combined.merge(a)
	return combined


func _tint_meshes(node: Node3D, tint: Color, glossy: bool) -> void:
	for child in node.find_children("*", "MeshInstance3D", true, false):
		var mi := child as MeshInstance3D
		var mat := StandardMaterial3D.new()
		mat.albedo_color = tint
		mat.roughness = 0.14 if glossy else 0.34
		mat.metallic = 0.08
		mat.clearcoat = 0.85 if glossy else 0.25
		mi.material_override = mat


func _physics_process(delta: float) -> void:
	elapsed_level_time += delta
	if fire_timer > 0.0:
		fire_timer = maxf(0.0, fire_timer - delta)

	# Update kinematic moving rafts & bronze shields
	for m in _moving_bodies:
		var body: AnimatableBody3D = m["body"]
		if not is_instance_valid(body):
			continue
		var base_pos: Vector3 = m["base_pos"]
		var offset := sin(elapsed_level_time * float(m["speed"]) + float(m["phase"])) * float(m["amp"])
		var next_pos := base_pos
		if str(m["axis"]) == "z":
			next_pos.z += offset
		else:
			next_pos.x += offset
		body.position = next_pos

	# Smooth cannon recoil recovery + camera shake decay
	_recoil_offset = lerpf(_recoil_offset, 0.0, minf(1.0, delta * 14.0))
	_cannon_barrel.position.z = _recoil_offset
	if _shake_amp > 0.001:
		_shake_amp = maxf(0.0, _shake_amp - delta * 1.4)
		_camera.position = CAM_POS + Vector3(randf_range(-_shake_amp, _shake_amp), randf_range(-_shake_amp, _shake_amp), 0.0)
		_camera.look_at(CAM_LOOK, Vector3.UP)
	else:
		_camera.position = CAM_POS

	# Evaluate win/loss deterministically from authoritative TargetRegistry
	if registry.get_outcome().is_empty():
		if registry.can_declare_victory():
			_trigger_victory()
		elif balls_left <= 0 and active_projectiles <= 0 and not registry.has_pending_events():
			_defeat_delay_timer += delta
			if _defeat_delay_timer >= 1.15 and registry.claim_defeat(balls_left, active_projectiles):
				_trigger_defeat()
		else:
			_defeat_delay_timer = 0.0


func _unhandled_input(event: InputEvent) -> void:
	if not registry.get_outcome().is_empty():
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var mb := event as InputEventMouseButton
		if mb.pressed:
			is_pointer_down = true
			_update_aim_from_screen(mb.position)
		else:
			if is_pointer_down:
				_update_aim_from_screen(mb.position)
				fire_at(aim_world_target)
			is_pointer_down = false
			_hide_trajectory()
	elif event is InputEventMouseMotion and is_pointer_down:
		_update_aim_from_screen((event as InputEventMouseMotion).position)


func _update_aim_from_screen(screen_pos: Vector2) -> void:
	var ray_orig := _camera.project_ray_origin(screen_pos)
	var ray_dir := _camera.project_ray_normal(screen_pos)
	var target_pt := Vector3(0.0, 1.1, 0.0)

	# First raycast against targets/obstacles for pinpoint aiming
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(ray_orig, ray_orig + ray_dir * 40.0, 1 | 2 | 8)
	var hit := space.intersect_ray(q)
	if not hit.is_empty():
		target_pt = hit["position"]
	elif absf(ray_dir.z) > 0.001:
		var t := (0.0 - ray_orig.z) / ray_dir.z
		target_pt = ray_orig + ray_dir * clampf(t, 2.0, 26.0)

	aim_world_target = Vector3(clampf(target_pt.x, -4.5, 4.5), clampf(target_pt.y, -0.4, 5.5), clampf(target_pt.z, -3.5, 3.0))
	var launch_spd := float(_gs().call("get_launch_speed")) if _gs() != null else 28.5
	var launch_vel := solve_ballistic_velocity(CANNON_POS, aim_world_target, launch_spd)
	if launch_vel.length_squared() > 0.01:
		_cannon_pivot.look_at(CANNON_POS + launch_vel.normalized() * 6.0, Vector3.UP)
	_update_trajectory_preview(launch_vel)


static func solve_ballistic_velocity(origin: Vector3, target: Vector3, speed: float) -> Vector3:
	var disp := target - origin
	var horiz := Vector2(disp.x, disp.z)
	var dist := maxf(0.25, horiz.length())
	var flight_t := clampf(dist / maxf(10.0, speed), 0.14, 1.35)
	var vx := disp.x / flight_t
	var vz := disp.z / flight_t
	var vy := (disp.y - 0.5 * GRAVITY * flight_t * flight_t) / flight_t
	return Vector3(vx, vy, vz)


func _update_trajectory_preview(vel: Vector3) -> void:
	var dot_count := int(_gs().call("get_trajectory_dots")) if _gs() != null else 12
	var dt_step := 0.036
	for i in range(_traj_dots.size()):
		var dot := _traj_dots[i]
		if i >= dot_count:
			dot.visible = false
			continue
		var t := float(i + 1) * dt_step
		var pos := CANNON_POS + vel * t + Vector3(0.0, 0.5 * GRAVITY * t * t, 0.0)
		dot.global_position = pos
		dot.visible = true
	_reticle_ring.global_position = aim_world_target
	_reticle_ring.visible = true


func _hide_trajectory() -> void:
	for dot in _traj_dots:
		dot.visible = false
	_reticle_ring.visible = false


func fire_at(target_world: Vector3, override_speed: float = -1.0) -> ProjectileBall:
	if not registry.get_outcome().is_empty():
		return null
	if balls_left <= 0 or fire_timer > 0.0:
		return null

	var gs := _gs()
	balls_left -= 1
	shots_fired += 1
	fire_timer = float(gs.call("get_fire_cooldown")) if gs != null and gs.has_method("get_fire_cooldown") else FIRE_COOLDOWN
	active_projectiles += 1
	_recoil_offset = 0.42
	_play_sfx("cannon_fire")

	var default_spd := float(gs.call("get_launch_speed")) if gs != null else 28.5
	var speed := override_speed if override_speed > 0.0 else default_spd
	var vel := solve_ballistic_velocity(CANNON_POS, target_world, speed)
	if vel.length_squared() > 0.01:
		_cannon_pivot.look_at(CANNON_POS + vel.normalized() * 6.0, Vector3.UP)

	var ball_prof: Dictionary = gs.call("get_ball_physics_profile") as Dictionary if gs != null and gs.has_method("get_ball_physics_profile") else {}
	var b_rad: float = float(ball_prof.get("radius", BASE_BALL_RADIUS))
	var b_mass: float = float(ball_prof.get("mass", 2.2))
	var b_dmg: int = int(ball_prof.get("damage", 1))
	var b_col: Color = ball_prof.get("color", Color(0.14, 0.54, 0.98)) as Color

	var ball := ProjectileBall.new()
	ball.setup(b_rad, b_mass, b_dmg, b_col)
	ball.position = CANNON_POS + vel.normalized() * 0.72
	ball.linear_velocity = vel
	ball.projectile_expired.connect(_on_projectile_expired)
	_projectiles_root.add_child(ball)
	_refresh_hud()
	return ball


func _on_projectile_expired(_ball: ProjectileBall) -> void:
	active_projectiles = maxi(0, active_projectiles - 1)


func _on_piece_destroyed(piece: DestructiblePiece, _reason: String) -> void:
	_active_pieces.erase(piece)
	var tint: Color = COLOR_MAP.get(piece.color_name, COLOR_MAP["blue"])
	if _vfx_spawner != null and _vfx_spawner.has_method("spawn_shatter"):
		_vfx_spawner.call("spawn_shatter", piece.global_position, tint, piece.is_glass_kind())
	if piece.kind != "tntBarrel":
		_play_sfx("glass_shatter" if piece.is_glass_kind() else "wood_hit")
	if piece.is_target:
		if registry.mark_destroyed(piece.piece_id):
			var gs := _gs()
			if gs != null and gs.has_method("add_smashed_targets"):
				gs.call("add_smashed_targets", 1)
		_refresh_hud()


func _on_tnt_detonated(_source: DestructiblePiece, origin: Vector3, radius: float) -> void:
	registry.begin_pending_event()
	_shake_amp = maxf(_shake_amp, 0.22)
	_play_sfx("tnt_blast")
	if _vfx_spawner != null and _vfx_spawner.has_method("spawn_tnt_explosion"):
		_vfx_spawner.call("spawn_tnt_explosion", origin, radius)
	var space := get_world_3d().direct_space_state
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
		other.apply_central_impulse(diff.normalized() * (11.5 * falloff) + Vector3(0.0, 4.2 * falloff, 0.0))
		if dist <= radius * 0.78:
			other.apply_damage(1, "tnt_blast")

	registry.end_pending_event()


func _trigger_victory() -> void:
	if not registry.claim_victory():
		return
	_play_sfx("victory_fanfare")
	if _vfx_spawner != null and _vfx_spawner.has_method("spawn_victory_confetti"):
		_vfx_spawner.call("spawn_victory_confetti", Vector3(0.0, 2.2, 0.0))
	var total_balls := int(current_level_data.get("balls", 20))
	var ratio := float(balls_left) / maxf(1.0, float(total_balls))
	var stars := 3 if ratio >= 0.45 else (2 if ratio >= 0.20 else 1)
	var gs := _gs()
	var reward: Dictionary = gs.call("record_level_victory", current_level_id, current_run_id, stars, balls_left) if gs != null else {"gold_awarded": 100, "gems_awarded": 2}
	_lbl_overlay_title.text = _tr_text("well_done")
	var is_ar_v := (_loc() != null and bool(_loc().call("is_rtl")))
	var stars_str := ("%d / 3 نجوم" % stars) if is_ar_v else ("%d / 3 Stars" % stars)
	_lbl_overlay_sub.text = "%s\n%s  •  %s" % [
		stars_str,
		_tr_text("gold_reward") % int(reward.get("gold_awarded", 0)),
		_tr_text("gems_reward") % int(reward.get("gems_awarded", 0)),
	]
	_btn_overlay_action.text = _tr_text("next_level")
	_overlay_panel.visible = true
	_refresh_hud()


func _trigger_defeat() -> void:
	_play_sfx("defeat_tone")
	var gs := _gs()
	if gs != null and gs.has_method("consume_heart"):
		gs.call("consume_heart")
	_lbl_overlay_title.text = _tr_text("out_of_balls")
	_lbl_overlay_sub.text = _tr_text("targets") % registry.get_remaining_count()
	_btn_overlay_action.text = _tr_text("retry")
	_overlay_panel.visible = true
	_refresh_hud()


func _on_overlay_action_pressed() -> void:
	if registry.get_outcome() == "won":
		load_level(current_level_id + 1)
	else:
		load_level(current_level_id)


func _on_language_changed(_lang: String) -> void:
	_refresh_hud()


func _refresh_hud() -> void:
	if _lbl_level == null:
		return
	var gs := _gs()
	_lbl_level.text = _tr_text("level") % current_level_id
	_lbl_targets.text = _tr_text("targets") % registry.get_remaining_count()
	_lbl_gold.text = str(int(gs.get("gold")) if gs != null else 2500)
	_lbl_balls.text = _tr_text("balls") % balls_left
	_lbl_hint.text = _tr_text("aim_hint")
	_btn_lang.text = _tr_text("lang_btn")
	if _btn_restart != null:
		_btn_restart.text = _tr_text("retry")
