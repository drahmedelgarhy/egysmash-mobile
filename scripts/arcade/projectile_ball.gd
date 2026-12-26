class_name ProjectileBall
extends RigidBody3D
## High-speed textured royal cannonball with native Jolt continuous collision detection (CCD),
## golden comet trail spheres, rapid spin, and special booster modes (bomb / rocket / mega).

signal projectile_expired(ball: ProjectileBall)
signal special_impact(ball: ProjectileBall, pos: Vector3, special_type: String)

const BALL_TEX_MAP := {
	"royal_blue": "res://assets/arcade/tex_royal_ball.png",
	"solar_gold": "res://assets/arcade/tex_ball_solar.png",
	"horus_amethyst": "res://assets/arcade/tex_ball_amethyst.png",
	"scarab_emerald": "res://assets/arcade/tex_ball_emerald.png",
	"emerald_scarab": "res://assets/arcade/tex_ball_emerald.png",
	"nile_sapphire": "res://assets/arcade/tex_ball_sapphire.png",
	"star_prism": "res://assets/arcade/tex_ball_sapphire.png",
	"pharaoh_ruby": "res://assets/arcade/tex_ball_ruby.png",
	"ruby_meteor": "res://assets/arcade/tex_ball_ruby.png",
}

const TRAIL_COUNT := 6
const TRAIL_ALPHAS := [0.72, 0.56, 0.42, 0.30, 0.20, 0.11]
const TRAIL_SCALES := [0.78, 0.66, 0.55, 0.44, 0.34, 0.24]

static var _tex_cache: Dictionary = {}

var ball_radius: float = 0.215
var ball_id: String = "royal_blue"
var special_mode: String = ""
var impact_damage: int = 1
var max_lifetime: float = 5.5
var _age: float = 0.0
var _hit_once: bool = false
var _special_triggered: bool = false
var _rocket_hits: int = 0
var _settle_time: float = 0.0
var _expired: bool = false

var _trail_nodes: Array[MeshInstance3D] = []
var _pos_history: Array[Vector3] = []
var _trail_sample_acc: float = 0.0


static func _load_ball_texture(p_ball_id: String) -> Texture2D:
	var path: String = str(BALL_TEX_MAP.get(p_ball_id, BALL_TEX_MAP["royal_blue"]))
	if _tex_cache.has(path):
		return _tex_cache[path] as Texture2D
	if ResourceLoader.exists(path):
		var tex := ResourceLoader.load(path) as Texture2D
		_tex_cache[path] = tex
		return tex
	return null


func setup(
	radius: float,
	p_mass: float,
	damage: int,
	color: Color,
	p_ball_id: String = "royal_blue",
	p_special: String = ""
) -> void:
	ball_id = p_ball_id if not p_ball_id.is_empty() else "royal_blue"
	special_mode = p_special
	impact_damage = maxi(1, damage)

	if special_mode == "mega":
		ball_radius = radius * 1.45
		mass = p_mass * 2.45
		impact_damage = maxi(2, impact_damage * 2)
		gravity_scale = 19.0 / 18.5
	elif special_mode == "rocket":
		ball_radius = radius * 0.92
		mass = p_mass * 1.35
		impact_damage = maxi(2, impact_damage)
		gravity_scale = 0.14
		max_lifetime = 2.6
	elif special_mode == "bomb":
		ball_radius = radius * 1.18
		mass = p_mass * 1.25
		impact_damage = maxi(2, impact_damage)
		gravity_scale = 19.0 / 18.5
	else:
		ball_radius = radius
		mass = p_mass
		gravity_scale = 19.0 / 18.5

	continuous_cd = true # Native Jolt swept CCD (zero tunneling!)
	contact_monitor = true
	max_contacts_reported = 8
	linear_damp = 0.0
	angular_damp = 0.05
	collision_layer = 4
	collision_mask = 1 | 2 | 4 | 8
	add_to_group("projectile_ball")

	var pmat := PhysicsMaterial.new()
	pmat.friction = 0.30
	pmat.bounce = 0.12 if special_mode == "bomb" else (0.28 if special_mode == "mega" else 0.42)
	physics_material_override = pmat

	var col := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = ball_radius
	col.shape = sph
	add_child(col)

	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = ball_radius
	sm.height = ball_radius * 2.0
	sm.radial_segments = 28
	sm.rings = 16
	var mat := StandardMaterial3D.new()
	mat.roughness = 0.22
	mat.metallic = 0.18
	mat.clearcoat_enabled = true
	mat.clearcoat = 0.65
	mat.clearcoat_roughness = 0.12

	if special_mode == "bomb":
		mat.albedo_color = Color(0.86, 0.10, 0.18)
		mat.metallic = 0.42
		mat.roughness = 0.20
		mat.emission_enabled = true
		mat.emission = Color(1.0, 0.36, 0.08)
		mat.emission_energy_multiplier = 0.42
		var band := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = ball_radius * 0.90
		tm.outer_radius = ball_radius * 1.10
		var bmat := StandardMaterial3D.new()
		bmat.albedo_color = Color(1.0, 0.84, 0.22)
		bmat.metallic = 0.32
		bmat.roughness = 0.20
		bmat.emission_enabled = true
		bmat.emission = Color(1.0, 0.74, 0.14)
		bmat.emission_energy_multiplier = 0.22
		tm.material = bmat
		band.mesh = tm
		band.rotation_degrees.x = 90.0
		add_child(band)
	elif special_mode == "rocket":
		mat.albedo_color = Color(1.0, 0.38, 0.08)
		mat.metallic = 0.50
		mat.roughness = 0.16
		mat.emission_enabled = true
		mat.emission = Color(1.0, 0.48, 0.10)
		mat.emission_energy_multiplier = 0.85
		var ring := MeshInstance3D.new()
		var rtm := TorusMesh.new()
		rtm.inner_radius = ball_radius * 0.86
		rtm.outer_radius = ball_radius * 1.16
		var rmat := StandardMaterial3D.new()
		rmat.albedo_color = Color(1.0, 0.86, 0.22)
		rmat.emission_enabled = true
		rmat.emission = Color(1.0, 0.65, 0.12)
		rmat.emission_energy_multiplier = 0.9
		rtm.material = rmat
		ring.mesh = rtm
		add_child(ring)
	elif special_mode == "mega":
		var gold_tex := _load_ball_texture("solar_gold")
		if gold_tex != null:
			mat.albedo_texture = gold_tex
		mat.albedo_color = Color(1.0, 0.90, 0.44)
		mat.metallic = 0.34
		mat.roughness = 0.20
		mat.emission_enabled = true
		mat.emission = Color(1.0, 0.78, 0.18)
		mat.emission_energy_multiplier = 0.24
	else:
		var tex := _load_ball_texture(ball_id)
		if tex != null:
			mat.albedo_texture = tex
			mat.albedo_color = Color.WHITE
		else:
			mat.albedo_color = color
		mat.roughness = 0.22
		mat.metallic = 0.18
		mat.clearcoat = 0.65

	sm.material = mat
	mi.mesh = sm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(mi)

	# Crisp rapid spin matching Arcade feel
	angular_velocity = Vector3(-14.0, randf_range(-4.0, 4.0), randf_range(-3.0, 3.0))

	_build_trail()
	body_entered.connect(_on_body_entered)


func _build_trail() -> void:
	var base_col := Color(1.0, 0.84, 0.24)
	if special_mode == "rocket":
		base_col = Color(1.0, 0.42, 0.08)
	elif special_mode == "bomb":
		base_col = Color(1.0, 0.52, 0.14)

	var scale_mult := 1.25 if special_mode == "rocket" else 1.0
	for i in range(TRAIL_COUNT):
		var tdot := MeshInstance3D.new()
		var tsm := SphereMesh.new()
		var r: float = ball_radius * float(TRAIL_SCALES[i]) * scale_mult
		tsm.radius = r
		tsm.height = r * 2.0
		tsm.radial_segments = 10
		tsm.rings = 6
		var tmat := StandardMaterial3D.new()
		tmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		tmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		var col := base_col
		if special_mode == "rocket" and i <= 1:
			col = Color(1.0, 0.90, 0.36)
		col.a = TRAIL_ALPHAS[i]
		tmat.albedo_color = col
		tsm.material = tmat
		tdot.mesh = tsm
		tdot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tdot.top_level = true
		tdot.visible = false
		add_child(tdot)
		_trail_nodes.append(tdot)


func get_impact_damage() -> int:
	return impact_damage


func get_special_mode() -> String:
	return special_mode


func _on_body_entered(body: Node) -> void:
	_hit_once = true
	if _expired:
		return
	if special_mode == "bomb" and not _special_triggered:
		_special_triggered = true
		special_impact.emit(self, global_position, "bomb")
		call_deferred("_expire")
	elif special_mode == "rocket":
		_rocket_hits += 1
		if not _special_triggered:
			_special_triggered = true
			special_impact.emit(self, global_position, "rocket")
		elif body is StaticBody3D or body is AnimatableBody3D:
			special_impact.emit(self, global_position, "rocket_wall")
			call_deferred("_expire")
		elif _rocket_hits >= 4:
			call_deferred("_expire")


func _physics_process(delta: float) -> void:
	if _expired:
		return
	_age += delta

	# Record smooth world-space comet trail chain behind ball
	_trail_sample_acc += delta
	if _trail_sample_acc >= 0.012 or _pos_history.is_empty():
		_trail_sample_acc = 0.0
		_pos_history.push_front(global_position)
		if _pos_history.size() > TRAIL_COUNT + 2:
			_pos_history.resize(TRAIL_COUNT + 2)
	for i in range(_trail_nodes.size()):
		var tdot := _trail_nodes[i]
		var idx := mini(i + 1, _pos_history.size() - 1)
		if _pos_history.size() > i + 1 and linear_velocity.length_squared() > 0.25:
			tdot.global_position = _pos_history[idx]
			tdot.visible = true
		else:
			tdot.visible = false

	if _hit_once and linear_velocity.length() < 0.75:
		_settle_time += delta
	else:
		_settle_time = 0.0

	if _age >= max_lifetime or _settle_time >= 0.85 or global_position.y < -6.0 or global_position.z < -18.0:
		_expire()


func _expire() -> void:
	if _expired:
		return
	_expired = true
	for tdot in _trail_nodes:
		if is_instance_valid(tdot):
			tdot.visible = false
	projectile_expired.emit(self)
	queue_free()
