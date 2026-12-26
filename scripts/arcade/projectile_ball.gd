class_name ProjectileBall
extends RigidBody3D
## High-speed cannon projectile with native Jolt continuous collision detection (CCD)
## so fast shots never tunnel through thin pillars or moving bronze shields.

signal projectile_expired(ball: ProjectileBall)

var ball_radius: float = 0.215
var impact_damage: int = 1
var max_lifetime: float = 5.5
var _age: float = 0.0
var _hit_once: bool = false
var _settle_time: float = 0.0
var _expired: bool = false


func setup(radius: float, p_mass: float, damage: int, color: Color) -> void:
	ball_radius = radius
	mass = p_mass
	impact_damage = damage
	continuous_cd = true # Native Jolt swept CCD (zero tunneling!)
	contact_monitor = true
	max_contacts_reported = 6
	linear_damp = 0.02
	angular_damp = 0.05
	collision_layer = 4
	collision_mask = 1 | 2 | 4 | 8
	add_to_group("projectile_ball")

	var pmat := PhysicsMaterial.new()
	pmat.friction = 0.32
	pmat.bounce = 0.42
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
	sm.radial_segments = 24
	sm.rings = 14
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = 0.72
	mat.roughness = 0.22
	mat.clearcoat = 0.85
	mat.clearcoat_roughness = 0.12
	sm.material = mat
	mi.mesh = sm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(mi)

	body_entered.connect(_on_body_entered)


func get_impact_damage() -> int:
	return impact_damage


func _on_body_entered(_body: Node) -> void:
	_hit_once = true


func _physics_process(delta: float) -> void:
	if _expired:
		return
	_age += delta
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
	projectile_expired.emit(self)
	queue_free()
