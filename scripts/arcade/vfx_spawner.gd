class_name VfxSpawner
extends Node3D
## Mobile-optimized pooled 3D VFX spawner for EGYSMASH Mobile (Godot 4.8).
## Reuses low-poly shared meshes, caps active instances at 96, and auto-frees
## every expired node in _process() to prevent leaks on mid-range mobile GPUs.

const MAX_ACTIVE_VFX: int = 96
const GRAVITY: float = 14.5
const SPARK_GRAVITY: float = 9.2
const CONFETTI_GRAVITY: float = 4.8


class VfxItem extends RefCounted:
	var node: MeshInstance3D = null
	var mat: StandardMaterial3D = null
	var velocity: Vector3 = Vector3.ZERO
	var angular_vel: Vector3 = Vector3.ZERO
	var gravity: float = 0.0
	var drag: float = 0.0
	var age: float = 0.0
	var lifetime: float = 0.5
	var start_scale: Vector3 = Vector3.ONE
	var end_scale: Vector3 = Vector3.ZERO
	var start_alpha: float = 1.0
	var end_alpha: float = 0.0
	var base_color: Color = Color.WHITE
	var end_color: Color = Color.WHITE
	var use_color_lerp: bool = false
	var shrink_delay: float = 0.0
	var flutter_freq: float = 0.0
	var flutter_phase: float = 0.0
	var align_to_velocity: bool = false


var _active: Array[VfxItem] = []
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _resources_ready: bool = false

var _glass_shard_mesh: BoxMesh = null
var _wood_splinter_mesh: BoxMesh = null
var _spark_mesh: BoxMesh = null
var _sphere_mesh: SphereMesh = null
var _torus_mesh: TorusMesh = null
var _puff_mesh: SphereMesh = null
var _confetti_mesh: BoxMesh = null


func _ready() -> void:
	_ensure_shared_resources()


func _exit_tree() -> void:
	clear_all()


func _ensure_shared_resources() -> void:
	if _resources_ready:
		return
	_resources_ready = true
	_rng.randomize()

	_glass_shard_mesh = BoxMesh.new()
	_glass_shard_mesh.size = Vector3(0.095, 0.145, 0.025)

	_wood_splinter_mesh = BoxMesh.new()
	_wood_splinter_mesh.size = Vector3(0.055, 0.220, 0.040)

	_spark_mesh = BoxMesh.new()
	_spark_mesh.size = Vector3(0.032, 0.032, 0.165)

	_sphere_mesh = SphereMesh.new()
	_sphere_mesh.radius = 0.5
	_sphere_mesh.height = 1.0
	_sphere_mesh.radial_segments = 10
	_sphere_mesh.rings = 6

	_torus_mesh = TorusMesh.new()
	_torus_mesh.inner_radius = 0.36
	_torus_mesh.outer_radius = 0.48
	_torus_mesh.rings = 16
	_torus_mesh.ring_segments = 6

	_puff_mesh = SphereMesh.new()
	_puff_mesh.radius = 0.22
	_puff_mesh.height = 0.44
	_puff_mesh.radial_segments = 6
	_puff_mesh.rings = 4

	_confetti_mesh = BoxMesh.new()
	_confetti_mesh.size = Vector3(0.115, 0.015, 0.072)


func get_active_count() -> int:
	return _active.size()


func clear_all() -> void:
	for item: VfxItem in _active:
		if item != null:
			if is_instance_valid(item.node):
				if item.node.get_parent() == self:
					remove_child(item.node)
				item.node.queue_free()
			item.mat = null
	_active.clear()


func _to_spawn_pos(world_pos: Vector3) -> Vector3:
	if is_inside_tree():
		return to_local(world_pos)
	return world_pos


func _register_item(item: VfxItem) -> void:
	while _active.size() >= MAX_ACTIVE_VFX:
		var oldest: VfxItem = _active.pop_front() as VfxItem
		if oldest != null:
			if is_instance_valid(oldest.node):
				if oldest.node.get_parent() == self:
					remove_child(oldest.node)
				oldest.node.queue_free()
			oldest.mat = null
	add_child(item.node)
	_active.append(item)


func _make_material(color: Color, unshaded: bool, double_sided: bool, emit_strength: float = 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.14 if emit_strength > 0.0 else 0.72
	mat.metallic = 0.18 if emit_strength > 0.0 else 0.0
	if unshaded:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if double_sided:
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if emit_strength > 0.0 and not unshaded:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = emit_strength
	return mat


func _random_unit_dir() -> Vector3:
	var theta: float = _rng.randf_range(0.0, TAU)
	var z: float = _rng.randf_range(-1.0, 1.0)
	var r: float = sqrt(maxf(0.0, 1.0 - z * z))
	return Vector3(r * cos(theta), z, r * sin(theta))


func spawn_shatter(pos: Vector3, color: Color, is_glass: bool) -> void:
	_ensure_shared_resources()
	var origin: Vector3 = _to_spawn_pos(pos)
	var count: int = 10 if is_glass else 8
	var shard_mesh: Mesh = _glass_shard_mesh if is_glass else _wood_splinter_mesh

	for _i: int in range(count):
		var dir: Vector3 = _random_unit_dir()
		dir.y = absf(dir.y) * 0.85 + 0.35
		dir = dir.normalized()
		var speed: float = _rng.randf_range(2.8, 6.2) if is_glass else _rng.randf_range(2.2, 5.1)

		var shard_color: Color = color.lightened(_rng.randf_range(0.05, 0.25)) if is_glass else color.darkened(_rng.randf_range(0.0, 0.18))
		var start_alpha: float = 0.86 if is_glass else 1.0
		shard_color.a = start_alpha

		var node := MeshInstance3D.new()
		node.mesh = shard_mesh
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.position = origin + dir * _rng.randf_range(0.03, 0.16)
		node.rotation = Vector3(_rng.randf_range(0.0, TAU), _rng.randf_range(0.0, TAU), _rng.randf_range(0.0, TAU))

		var mat: StandardMaterial3D = _make_material(shard_color, false, is_glass, 0.45 if is_glass else 0.0)
		node.material_override = mat

		var sx: float = _rng.randf_range(0.70, 1.30)
		var sy: float = _rng.randf_range(0.68, 1.38)
		var sz: float = _rng.randf_range(0.75, 1.25)
		var start_sc := Vector3(sx, sy, sz)
		node.scale = start_sc

		var item := VfxItem.new()
		item.node = node
		item.mat = mat
		item.velocity = dir * speed
		item.angular_vel = Vector3(_rng.randf_range(-14.0, 14.0), _rng.randf_range(-14.0, 14.0), _rng.randf_range(-14.0, 14.0))
		item.gravity = GRAVITY
		item.drag = 0.9 if is_glass else 1.25
		item.lifetime = _rng.randf_range(0.42, 0.68) if is_glass else _rng.randf_range(0.46, 0.74)
		item.start_scale = start_sc
		item.end_scale = Vector3.ZERO
		item.start_alpha = start_alpha
		item.end_alpha = 0.0
		item.base_color = shard_color
		item.shrink_delay = 0.25
		_register_item(item)


func spawn_metal_sparks(pos: Vector3) -> void:
	_ensure_shared_resources()
	var origin: Vector3 = _to_spawn_pos(pos)
	var count: int = 10

	for _i: int in range(count):
		var dir: Vector3 = _random_unit_dir()
		dir.y = dir.y * 0.65 + 0.35
		dir = dir.normalized()
		var speed: float = _rng.randf_range(5.2, 10.2)

		var hot_col: Color = Color(1.0, _rng.randf_range(0.78, 0.96), _rng.randf_range(0.18, 0.56), 1.0)
		var node := MeshInstance3D.new()
		node.mesh = _spark_mesh
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.position = origin + dir * 0.06

		var mat: StandardMaterial3D = _make_material(hot_col, true, false)
		node.material_override = mat

		var up_ref: Vector3 = Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
		var start_sc := Vector3(1.0, 1.0, _rng.randf_range(0.95, 1.65))
		node.basis = Basis.looking_at(dir, up_ref).scaled(start_sc)

		var item := VfxItem.new()
		item.node = node
		item.mat = mat
		item.velocity = dir * speed
		item.gravity = SPARK_GRAVITY
		item.drag = 2.6
		item.lifetime = _rng.randf_range(0.22, 0.36)
		item.start_scale = start_sc
		item.end_scale = Vector3(0.12, 0.12, 0.08)
		item.start_alpha = 1.0
		item.end_alpha = 0.0
		item.base_color = hot_col
		item.end_color = Color(1.0, 0.38, 0.05, 0.0)
		item.use_color_lerp = true
		item.align_to_velocity = true
		_register_item(item)


func spawn_tnt_explosion(pos: Vector3, radius: float) -> void:
	_ensure_shared_resources()
	var origin: Vector3 = _to_spawn_pos(pos)
	var safe_r: float = maxf(0.5, radius)

	# 1. Fiery core sphere
	var core_node := MeshInstance3D.new()
	core_node.mesh = _sphere_mesh
	core_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	core_node.position = origin
	var core_start_col := Color(1.0, 0.86, 0.28, 0.96)
	var core_mat: StandardMaterial3D = _make_material(core_start_col, true, false)
	core_node.material_override = core_mat
	var core_start_sc: Vector3 = Vector3.ONE * (0.45 * safe_r)
	core_node.scale = core_start_sc

	var core_item := VfxItem.new()
	core_item.node = core_node
	core_item.mat = core_mat
	core_item.lifetime = 0.34
	core_item.start_scale = core_start_sc
	core_item.end_scale = Vector3.ONE * (1.75 * safe_r)
	core_item.start_alpha = 0.96
	core_item.end_alpha = 0.0
	core_item.base_color = core_start_col
	core_item.end_color = Color(0.92, 0.20, 0.04, 0.0)
	core_item.use_color_lerp = true
	_register_item(core_item)

	# 2. Horizontal shockwave torus ring
	var ring_node := MeshInstance3D.new()
	ring_node.mesh = _torus_mesh
	ring_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring_node.position = origin + Vector3(0.0, 0.06, 0.0)
	var ring_col := Color(1.0, 0.72, 0.22, 0.92)
	var ring_mat: StandardMaterial3D = _make_material(ring_col, true, false)
	ring_node.material_override = ring_mat
	var ring_start_sc := Vector3(0.45 * safe_r, 0.55, 0.45 * safe_r)
	ring_node.scale = ring_start_sc

	var ring_item := VfxItem.new()
	ring_item.node = ring_node
	ring_item.mat = ring_mat
	ring_item.lifetime = 0.38
	ring_item.start_scale = ring_start_sc
	ring_item.end_scale = Vector3(2.85 * safe_r, 0.14, 2.85 * safe_r)
	ring_item.start_alpha = 0.92
	ring_item.end_alpha = 0.0
	ring_item.base_color = ring_col
	ring_item.end_color = Color(1.0, 0.42, 0.10, 0.0)
	ring_item.use_color_lerp = true
	_register_item(ring_item)

	# 3. Debris / smoke puff cluster (6 lightweight spheres)
	var puff_count: int = 6
	for i: int in range(puff_count):
		var angle: float = (float(i) / float(puff_count)) * TAU + _rng.randf_range(-0.35, 0.35)
		var dir := Vector3(cos(angle), _rng.randf_range(0.35, 0.90), sin(angle)).normalized()
		var puff_node := MeshInstance3D.new()
		puff_node.mesh = _puff_mesh
		puff_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		puff_node.position = origin + dir * (0.18 * safe_r)

		var warm_smoke: Color = Color(0.28, 0.22, 0.18, 0.85) if (i % 2 == 0) else Color(0.68, 0.30, 0.10, 0.85)
		var puff_mat: StandardMaterial3D = _make_material(warm_smoke, true, false)
		puff_node.material_override = puff_mat
		var p_start_sc: Vector3 = Vector3.ONE * _rng.randf_range(0.55, 0.85)
		puff_node.scale = p_start_sc

		var puff_item := VfxItem.new()
		puff_item.node = puff_node
		puff_item.mat = puff_mat
		puff_item.velocity = dir * _rng.randf_range(1.6, 3.8) * maxf(0.8, safe_r * 0.72)
		puff_item.gravity = -1.6
		puff_item.drag = 2.8
		puff_item.lifetime = _rng.randf_range(0.52, 0.78)
		puff_item.start_scale = p_start_sc
		puff_item.end_scale = Vector3.ONE * (1.35 + safe_r * 0.38)
		puff_item.start_alpha = 0.85
		puff_item.end_alpha = 0.0
		puff_item.base_color = warm_smoke
		puff_item.end_color = Color(0.16, 0.14, 0.14, 0.0)
		puff_item.use_color_lerp = true
		_register_item(puff_item)


func spawn_victory_confetti(center: Vector3) -> void:
	_ensure_shared_resources()
	var origin: Vector3 = _to_spawn_pos(center)
	var palette: Array[Color] = [
		Color(1.0, 0.80, 0.16, 1.0), # Gold
		Color(0.14, 0.52, 0.98, 1.0), # Royal Blue
		Color(0.10, 0.80, 0.44, 1.0), # Emerald
		Color(0.95, 0.18, 0.30, 1.0), # Ruby
	]
	var count: int = 28

	for i: int in range(count):
		var col: Color = palette[i % palette.size()]
		var angle: float = _rng.randf_range(0.0, TAU)
		var radial: float = _rng.randf_range(1.6, 4.9)
		var vel := Vector3(cos(angle) * radial, _rng.randf_range(5.4, 9.6), sin(angle) * radial)

		var node := MeshInstance3D.new()
		node.mesh = _confetti_mesh
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.position = origin + Vector3(_rng.randf_range(-0.55, 0.55), _rng.randf_range(-0.1, 0.35), _rng.randf_range(-0.55, 0.55))
		node.rotation = Vector3(_rng.randf_range(0.0, TAU), _rng.randf_range(0.0, TAU), _rng.randf_range(0.0, TAU))

		var mat: StandardMaterial3D = _make_material(col, true, true)
		node.material_override = mat
		var start_sc: Vector3 = Vector3.ONE * _rng.randf_range(0.85, 1.35)
		node.scale = start_sc

		var item := VfxItem.new()
		item.node = node
		item.mat = mat
		item.velocity = vel
		item.angular_vel = Vector3(_rng.randf_range(-9.5, 9.5), _rng.randf_range(-10.5, 10.5), _rng.randf_range(-9.5, 9.5))
		item.gravity = CONFETTI_GRAVITY
		item.drag = 1.9
		item.lifetime = _rng.randf_range(1.45, 2.25)
		item.start_scale = start_sc
		item.end_scale = Vector3.ZERO
		item.start_alpha = 1.0
		item.end_alpha = 0.0
		item.base_color = col
		item.shrink_delay = 0.72
		item.flutter_freq = _rng.randf_range(5.0, 9.5)
		item.flutter_phase = _rng.randf_range(0.0, TAU)
		_register_item(item)


func _process(delta: float) -> void:
	var dt: float = maxf(0.0, delta)
	var i: int = _active.size() - 1
	while i >= 0:
		var item: VfxItem = _active[i]
		if item == null or not is_instance_valid(item.node):
			_active.remove_at(i)
			i -= 1
			continue

		item.age += dt
		if item.age >= item.lifetime:
			if item.node.get_parent() == self:
				remove_child(item.node)
			item.node.queue_free()
			item.mat = null
			_active.remove_at(i)
			i -= 1
			continue

		var t: float = clampf(item.age / item.lifetime, 0.0, 1.0)
		item.velocity.y -= item.gravity * dt
		if item.drag > 0.0:
			item.velocity *= maxf(0.0, 1.0 - item.drag * dt)

		var step_pos: Vector3 = item.velocity * dt
		if item.flutter_freq > 0.0:
			var sway: float = sin(item.age * item.flutter_freq + item.flutter_phase) * 0.95 * dt
			step_pos.x += sway
		item.node.position += step_pos

		var scale_t: float = 0.0
		if t > item.shrink_delay:
			scale_t = clampf((t - item.shrink_delay) / maxf(0.001, 1.0 - item.shrink_delay), 0.0, 1.0)
		var cur_scale: Vector3 = item.start_scale.lerp(item.end_scale, scale_t)

		if item.align_to_velocity and item.velocity.length_squared() > 0.0004:
			var dir: Vector3 = item.velocity.normalized()
			var up_ref: Vector3 = Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
			item.node.basis = Basis.looking_at(dir, up_ref).scaled(cur_scale)
		else:
			item.node.rotation += item.angular_vel * dt
			item.node.scale = cur_scale

		if item.mat != null:
			var c: Color = item.base_color.lerp(item.end_color, t) if item.use_color_lerp else item.base_color
			c.a = lerpf(item.start_alpha, item.end_alpha, scale_t if item.shrink_delay > 0.0 else t)
			item.mat.albedo_color = c

		i -= 1
