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
static var _shared_trail_mesh: SphereMesh = null
static var _trail_mat_cache: Dictionary = {} # "ball_id|special_mode|idx" -> StandardMaterial3D
static var _ball_mesh_cache: Dictionary = {} # "ball_id|special_mode|radius|color" -> SphereMesh
static var _ring_mesh_cache: Dictionary = {} # "special_mode|radius" -> TorusMesh
static var _phys_mat_cache: Dictionary = {} # special_mode -> PhysicsMaterial

const BASE_BALL_RADIUS := 0.145

var ball_radius: float = BASE_BALL_RADIUS
var ball_id: String = "royal_blue"
var special_mode: String = ""
var impact_damage: int = 1
var max_lifetime: float = 3.2
var _age: float = 0.0
var _post_hit_age: float = 0.0
var _has_hit: bool = false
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


static func _get_shared_trail_mesh() -> SphereMesh:
	if _shared_trail_mesh == null:
		_shared_trail_mesh = SphereMesh.new()
		_shared_trail_mesh.radius = 1.0
		_shared_trail_mesh.height = 2.0
		_shared_trail_mesh.radial_segments = 10
		_shared_trail_mesh.rings = 6
	return _shared_trail_mesh


static func _get_trail_material(p_ball_id: String, p_special: String, idx: int) -> StandardMaterial3D:
	var key := "%s|%s|%d" % [p_ball_id, p_special, idx]
	if _trail_mat_cache.has(key):
		return _trail_mat_cache[key] as StandardMaterial3D
	var base_col := Color(1.0, 0.84, 0.24)
	if p_special == "rocket":
		base_col = Color(1.0, 0.42, 0.08)
	elif p_special == "bomb":
		base_col = Color(1.0, 0.52, 0.14)
	var tmat := StandardMaterial3D.new()
	tmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var col := base_col
	if p_special == "rocket" and idx <= 1:
		col = Color(1.0, 0.90, 0.36)
	col.a = float(TRAIL_ALPHAS[idx])
	tmat.albedo_color = col
	_trail_mat_cache[key] = tmat
	return tmat


static func _get_phys_material(p_special: String) -> PhysicsMaterial:
	if _phys_mat_cache.has(p_special):
		return _phys_mat_cache[p_special] as PhysicsMaterial
	var pmat := PhysicsMaterial.new()
	pmat.friction = 0.30
	pmat.bounce = 0.12 if p_special == "bomb" else (0.28 if p_special == "mega" else 0.42)
	_phys_mat_cache[p_special] = pmat
	return pmat


static func _get_ball_mesh(p_ball_id: String, p_special: String, p_radius: float, p_color: Color) -> SphereMesh:
	var is_compat := OS.has_feature("web") or RenderingServer.get_current_rendering_method() == "gl_compatibility"
	var use_clearcoat := (MaterialLibrary.get_current_profile() == MaterialLibrary.PROFILE_QUALITY)
	var key := "%s|%s|%.4f|%s|%s" % [p_ball_id, p_special, p_radius, p_color.to_html(false), "cc" if use_clearcoat else "no"]
	if _ball_mesh_cache.has(key):
		return _ball_mesh_cache[key] as SphereMesh
	var sm := SphereMesh.new()
	sm.radius = p_radius
	sm.height = p_radius * 2.0
	sm.radial_segments = 28
	sm.rings = 16
	var mat := StandardMaterial3D.new()
	mat.roughness = 0.22
	mat.metallic = 0.14 if is_compat else 0.18
	mat.clearcoat_enabled = use_clearcoat
	if use_clearcoat:
		mat.clearcoat = 0.65
		mat.clearcoat_roughness = 0.12

	if p_special == "bomb":
		mat.albedo_color = Color(0.86, 0.10, 0.18)
		mat.metallic = 0.24 if is_compat else 0.42
		mat.roughness = 0.24 if is_compat else 0.20
		mat.emission_enabled = true
		mat.emission = Color(1.0, 0.36, 0.08)
		mat.emission_energy_multiplier = 0.42
	elif p_special == "rocket":
		mat.albedo_color = Color(1.0, 0.38, 0.08)
		mat.metallic = 0.26 if is_compat else 0.50
		mat.roughness = 0.20 if is_compat else 0.16
		mat.emission_enabled = true
		mat.emission = Color(1.0, 0.48, 0.10)
		mat.emission_energy_multiplier = 0.85
	elif p_special == "mega":
		var gold_tex := _load_ball_texture("solar_gold")
		if gold_tex != null:
			mat.albedo_texture = gold_tex
		mat.albedo_color = Color(1.0, 0.90, 0.44)
		mat.metallic = 0.24 if is_compat else 0.34
		mat.roughness = 0.22 if is_compat else 0.20
		mat.emission_enabled = true
		mat.emission = Color(1.0, 0.78, 0.18)
		mat.emission_energy_multiplier = 0.24
	else:
		var tex := _load_ball_texture(p_ball_id)
		if tex != null:
			mat.albedo_texture = tex
			mat.albedo_color = Color.WHITE
		else:
			mat.albedo_color = p_color

	sm.material = mat
	_ball_mesh_cache[key] = sm
	return sm


static func _get_ring_mesh(p_special: String, p_radius: float) -> TorusMesh:
	var key := "%s|%.4f" % [p_special, p_radius]
	if _ring_mesh_cache.has(key):
		return _ring_mesh_cache[key] as TorusMesh
	var tm := TorusMesh.new()
	if p_special == "bomb":
		tm.inner_radius = p_radius * 0.90
		tm.outer_radius = p_radius * 1.10
		var bmat := StandardMaterial3D.new()
		bmat.albedo_color = Color(1.0, 0.84, 0.22)
		bmat.metallic = 0.32
		bmat.roughness = 0.20
		bmat.emission_enabled = true
		bmat.emission = Color(1.0, 0.74, 0.14)
		bmat.emission_energy_multiplier = 0.22
		tm.material = bmat
	else:
		tm.inner_radius = p_radius * 0.86
		tm.outer_radius = p_radius * 1.16
		var rmat := StandardMaterial3D.new()
		rmat.albedo_color = Color(1.0, 0.86, 0.22)
		rmat.emission_enabled = true
		rmat.emission = Color(1.0, 0.65, 0.12)
		rmat.emission_energy_multiplier = 0.9
		tm.material = rmat
	_ring_mesh_cache[key] = tm
	return tm


func setup(
	radius: float = BASE_BALL_RADIUS,
	p_mass: float = 2.65,
	damage: int = 1,
	color: Color = Color(0.14, 0.54, 0.98),
	p_ball_id: String = "royal_blue",
	p_special: String = ""
) -> void:
	ball_id = p_ball_id if not p_ball_id.is_empty() else "royal_blue"
	special_mode = p_special
	impact_damage = maxi(1, damage)

	if special_mode == "mega":
		ball_radius = maxf(0.24, radius * 1.65)
		mass = p_mass * 2.45
		impact_damage = maxi(2, impact_damage * 2)
		gravity_scale = 1.0
		max_lifetime = 3.2
	elif special_mode == "rocket":
		ball_radius = maxf(0.160, radius * 1.12)
		mass = p_mass * 1.25
		impact_damage = maxi(2, impact_damage)
		gravity_scale = 0.14
		max_lifetime = 2.6
	elif special_mode == "bomb":
		ball_radius = maxf(0.175, radius * 1.25)
		mass = p_mass * 1.30
		impact_damage = maxi(2, impact_damage)
		gravity_scale = 1.0
		max_lifetime = 3.2
	else:
		ball_radius = radius
		mass = p_mass
		gravity_scale = 1.0
		max_lifetime = 3.2

	continuous_cd = true # Native Jolt swept CCD (zero tunneling!)
	contact_monitor = true
	max_contacts_reported = 8
	# Exact zero linear drag (DAMP_MODE_REPLACE ignores project default_linear_damp)
	# so Jolt flight matches solve_arcade_velocity discrete semi-implicit Euler!
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = 0.0
	angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	angular_damp = 0.05
	collision_layer = 4
	collision_mask = 1 | 2 | 4 | 8
	add_to_group("projectile_ball")

	physics_material_override = _get_phys_material(special_mode)

	var col := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = ball_radius
	col.shape = sph
	add_child(col)

	var mi := MeshInstance3D.new()
	mi.mesh = _get_ball_mesh(ball_id, special_mode, ball_radius, color)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(mi)

	if special_mode == "bomb":
		var band := MeshInstance3D.new()
		band.mesh = _get_ring_mesh("bomb", ball_radius)
		band.rotation_degrees.x = 90.0
		add_child(band)
	elif special_mode == "rocket":
		var ring := MeshInstance3D.new()
		ring.mesh = _get_ring_mesh("rocket", ball_radius)
		add_child(ring)

	# Crisp rapid spin matching Arcade feel
	angular_velocity = Vector3(-14.0, randf_range(-4.0, 4.0), randf_range(-3.0, 3.0))

	_build_trail()
	body_entered.connect(_on_body_entered)


func _build_trail() -> void:
	var shared_mesh := _get_shared_trail_mesh()
	var scale_mult := 1.25 if special_mode == "rocket" else 1.0
	for i in range(TRAIL_COUNT):
		var tdot := MeshInstance3D.new()
		var r: float = ball_radius * float(TRAIL_SCALES[i]) * scale_mult
		tdot.mesh = shared_mesh
		tdot.material_override = _get_trail_material(ball_id, special_mode, i)
		tdot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tdot.top_level = true
		tdot.scale = Vector3.ONE * r
		tdot.visible = false
		add_child(tdot)
		_trail_nodes.append(tdot)


func get_impact_damage() -> int:
	return impact_damage


func get_special_mode() -> String:
	return special_mode


func force_expire() -> void:
	_expire()


func _on_body_entered(body: Node) -> void:
	_has_hit = true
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
	if _has_hit:
		_post_hit_age += delta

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

	if _has_hit and linear_velocity.length() < 1.1:
		_settle_time += delta
	else:
		_settle_time = 0.0

	if (
		_age >= max_lifetime
		or (_has_hit and _post_hit_age >= 2.2)
		or _settle_time >= 0.35
		or global_position.y < -4.2
		or global_position.z < -18.0
	):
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
