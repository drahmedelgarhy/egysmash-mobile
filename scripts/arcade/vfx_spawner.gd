class_name VfxSpawner
extends Node3D
## Mobile-optimized true object-pooled 3D VFX spawner for EGYSMASH Mobile (Godot 4.8).
## Pre-allocates MAX_POOL (96) MeshInstance3D nodes + StandardMaterial3D instances once
## in _ready() so runtime bursts perform zero allocations and never free pooled slots.

const MAX_POOL: int = 96
const MAX_ACTIVE_VFX: int = MAX_POOL

const BUDGET_PERFORMANCE: int = 48
const BUDGET_BALANCED: int = 76
const BUDGET_QUALITY: int = 96

const MULT_PERFORMANCE: float = 0.55
const MULT_BALANCED: float = 0.80
const MULT_QUALITY: float = 1.0

const GRAVITY: float = 14.5
const SPARK_GRAVITY: float = 9.2
const CONFETTI_GRAVITY: float = 4.8


class VfxSlot extends RefCounted:
	var node: MeshInstance3D = null
	var mat: StandardMaterial3D = null
	var active: bool = false
	var spawn_seq: int = 0
	var critical: bool = false
	var critical_time_left: float = 0.0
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


var _slots: Array[VfxSlot] = []
var _active_count: int = 0
var _alloc_cursor: int = 0
var _next_seq: int = 1
var _runtime_allocations: int = 0
var _pool_ready: bool = false
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

var _mesh_shard: BoxMesh = null
var _mesh_splinter: BoxMesh = null
var _mesh_chunk: BoxMesh = null
var _mesh_metal_flake: BoxMesh = null
var _mesh_spark: BoxMesh = null
var _mesh_sphere: SphereMesh = null
var _mesh_ring: TorusMesh = null
var _mesh_puff: SphereMesh = null
var _mesh_confetti: BoxMesh = null
var _confetti_palette: Array[Color] = []

var _col_core_start: Color = Color(1.0, 0.86, 0.28, 0.96)
var _col_core_end: Color = Color(0.92, 0.20, 0.04, 0.0)
var _col_ring_start: Color = Color(1.0, 0.72, 0.22, 0.92)
var _col_ring_end: Color = Color(1.0, 0.42, 0.10, 0.0)
var _col_spark_end: Color = Color(1.0, 0.38, 0.05, 0.0)
var _col_dust_end: Color = Color(0.78, 0.72, 0.62, 0.0)
var _col_smoke_dark: Color = Color(0.64, 0.58, 0.52, 0.60)
var _col_smoke_warm: Color = Color(0.92, 0.56, 0.24, 0.72)
var _col_smoke_end: Color = Color(0.84, 0.80, 0.76, 0.0)


func _ready() -> void:
	_ensure_pool()


func _exit_tree() -> void:
	clear_all()


func _ensure_pool() -> void:
	if _pool_ready:
		return
	_pool_ready = true
	_rng.randomize()

	_mesh_shard = BoxMesh.new()
	_mesh_shard.size = Vector3(0.095, 0.145, 0.025)

	_mesh_splinter = BoxMesh.new()
	_mesh_splinter.size = Vector3(0.055, 0.220, 0.040)

	_mesh_chunk = BoxMesh.new()
	_mesh_chunk.size = Vector3(0.115, 0.095, 0.095)

	_mesh_metal_flake = BoxMesh.new()
	_mesh_metal_flake.size = Vector3(0.085, 0.025, 0.065)

	_mesh_spark = BoxMesh.new()
	_mesh_spark.size = Vector3(0.032, 0.032, 0.165)

	_mesh_sphere = SphereMesh.new()
	_mesh_sphere.radius = 0.5
	_mesh_sphere.height = 1.0
	_mesh_sphere.radial_segments = 10
	_mesh_sphere.rings = 6

	_mesh_ring = TorusMesh.new()
	_mesh_ring.inner_radius = 0.36
	_mesh_ring.outer_radius = 0.48
	_mesh_ring.rings = 16
	_mesh_ring.ring_segments = 6

	_mesh_puff = SphereMesh.new()
	_mesh_puff.radius = 0.22
	_mesh_puff.height = 0.44
	_mesh_puff.radial_segments = 6
	_mesh_puff.rings = 4

	_mesh_confetti = BoxMesh.new()
	_mesh_confetti.size = Vector3(0.115, 0.015, 0.072)

	_confetti_palette = [
		Color(1.0, 0.80, 0.16, 1.0), # Gold
		Color(0.14, 0.52, 0.98, 1.0), # Royal Blue
		Color(0.10, 0.80, 0.44, 1.0), # Emerald
		Color(0.95, 0.18, 0.30, 1.0), # Ruby
	]

	_slots.resize(MAX_POOL)
	for i: int in range(MAX_POOL):
		var node := MeshInstance3D.new()
		node.name = "VfxSlot_%02d" % i
		node.mesh = _mesh_shard
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.visible = false

		var mat := StandardMaterial3D.new()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		node.material_override = mat
		add_child(node)

		var slot := VfxSlot.new()
		slot.node = node
		slot.mat = mat
		_slots[i] = slot

	_active_count = 0
	_alloc_cursor = 0
	_runtime_allocations = 0


func get_active_count() -> int:
	return _active_count


func get_pool_capacity() -> int:
	return MAX_POOL


func get_runtime_allocations() -> int:
	return _runtime_allocations


func has_active_critical_vfx() -> bool:
	if _active_count <= 0:
		return false
	for i: int in range(_slots.size()):
		var slot: VfxSlot = _slots[i]
		if slot != null and slot.active and slot.critical and slot.critical_time_left > 0.0:
			return true
	return false


func clear_all() -> void:
	for i: int in range(_slots.size()):
		var slot: VfxSlot = _slots[i]
		if slot != null:
			_deactivate_slot(slot)
	_active_count = 0


func _deactivate_slot(slot: VfxSlot) -> void:
	if slot.active:
		_active_count = maxi(0, _active_count - 1)
	slot.active = false
	slot.critical = false
	slot.critical_time_left = 0.0
	slot.age = 0.0
	slot.spawn_seq = 0
	if is_instance_valid(slot.node):
		slot.node.visible = false


func _get_quality_profile() -> String:
	if not is_inside_tree():
		return "quality"
	var gs: Node = get_node_or_null("/root/GameState")
	if gs == null or not gs.has_method("get_quality_profile"):
		return "quality"
	return str(gs.call("get_quality_profile"))


func _get_quality_budget() -> int:
	match _get_quality_profile():
		"performance":
			return BUDGET_PERFORMANCE
		"balanced":
			return BUDGET_BALANCED
		_:
			return BUDGET_QUALITY


func _get_count_multiplier() -> float:
	match _get_quality_profile():
		"performance":
			return MULT_PERFORMANCE
		"balanced":
			return MULT_BALANCED
		_:
			return MULT_QUALITY


func _scaled_count(base_count: int) -> int:
	var mult: float = _get_count_multiplier()
	if mult >= 0.999:
		return base_count
	return maxi(4, int(round(float(base_count) * mult)))


func _to_spawn_pos(world_pos: Vector3) -> Vector3:
	if is_inside_tree():
		return to_local(world_pos)
	return world_pos


func _trim_to_budget(max_active: int) -> void:
	while _active_count > max_active:
		var victim: VfxSlot = _find_eviction_slot()
		if victim == null:
			break
		_deactivate_slot(victim)


func _find_eviction_slot() -> VfxSlot:
	var oldest_noncrit: VfxSlot = null
	var oldest_noncrit_seq: int = 0
	var oldest_any: VfxSlot = null
	var oldest_any_seq: int = 0
	for i: int in range(_slots.size()):
		var slot: VfxSlot = _slots[i]
		if slot == null or not slot.active:
			continue
		if oldest_any == null or slot.spawn_seq < oldest_any_seq:
			oldest_any = slot
			oldest_any_seq = slot.spawn_seq
		if not slot.critical:
			if oldest_noncrit == null or slot.spawn_seq < oldest_noncrit_seq:
				oldest_noncrit = slot
				oldest_noncrit_seq = slot.spawn_seq
	return oldest_noncrit if oldest_noncrit != null else oldest_any


func _acquire_slot(max_active: int) -> VfxSlot:
	if _active_count >= max_active:
		if _active_count > max_active:
			_trim_to_budget(max_active)
		var victim: VfxSlot = _find_eviction_slot()
		if victim != null:
			_deactivate_slot(victim)
			return victim

	for offset: int in range(MAX_POOL):
		var idx: int = (_alloc_cursor + offset) % MAX_POOL
		var slot: VfxSlot = _slots[idx]
		if slot != null and not slot.active:
			_alloc_cursor = (idx + 1) % MAX_POOL
			return slot

	return _find_eviction_slot()


func _activate_slot(
	slot: VfxSlot,
	mesh: Mesh,
	color: Color,
	unshaded: bool,
	double_sided: bool,
	emit_strength: float,
	lifetime: float,
	is_critical: bool,
	critical_cap: float
) -> void:
	var mat: StandardMaterial3D = slot.mat
	mat.albedo_color = color
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.14 if emit_strength > 0.0 else 0.72
	mat.metallic = 0.18 if emit_strength > 0.0 else 0.0
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if unshaded else BaseMaterial3D.SHADING_MODE_PER_PIXEL
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED if double_sided else BaseMaterial3D.CULL_BACK
	if emit_strength > 0.0 and not unshaded:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = emit_strength
	else:
		mat.emission_enabled = false
		mat.emission_energy_multiplier = 0.0

	var node: MeshInstance3D = slot.node
	node.mesh = mesh
	node.visible = true

	if not slot.active:
		slot.active = true
		_active_count += 1
	slot.spawn_seq = _next_seq
	_next_seq += 1
	slot.age = 0.0
	slot.lifetime = maxf(0.01, lifetime)
	slot.critical = is_critical
	slot.critical_time_left = minf(slot.lifetime, critical_cap) if is_critical else 0.0
	slot.velocity = Vector3.ZERO
	slot.angular_vel = Vector3.ZERO
	slot.gravity = 0.0
	slot.drag = 0.0
	slot.start_scale = Vector3.ONE
	slot.end_scale = Vector3.ZERO
	slot.start_alpha = color.a
	slot.end_alpha = 0.0
	slot.base_color = color
	slot.end_color = color
	slot.use_color_lerp = false
	slot.shrink_delay = 0.0
	slot.flutter_freq = 0.0
	slot.flutter_phase = 0.0
	slot.align_to_velocity = false


func _random_unit_dir() -> Vector3:
	var theta: float = _rng.randf_range(0.0, TAU)
	var z: float = _rng.randf_range(-1.0, 1.0)
	var r: float = sqrt(maxf(0.0, 1.0 - z * z))
	return Vector3(r * cos(theta), z, r * sin(theta))


func spawn_shatter(origin: Vector3, tint: Color, is_glass: bool) -> void:
	_ensure_pool()
	var local_origin: Vector3 = _to_spawn_pos(origin)
	var budget: int = _get_quality_budget()
	var count: int = _scaled_count(10 if is_glass else 8)
	var shard_mesh: Mesh = _mesh_shard if is_glass else _mesh_splinter
	var emit_strength: float = 0.45 if is_glass else 0.0

	for _i: int in range(count):
		var slot: VfxSlot = _acquire_slot(budget)
		if slot == null:
			break
		var dir: Vector3 = _random_unit_dir()
		dir.y = absf(dir.y) * 0.85 + 0.35
		dir = dir.normalized()
		var speed: float = _rng.randf_range(2.8, 6.2) if is_glass else _rng.randf_range(2.2, 5.1)

		var shard_color: Color = tint.lightened(_rng.randf_range(0.05, 0.25)) if is_glass else tint.darkened(_rng.randf_range(0.0, 0.18))
		var start_alpha: float = 0.86 if is_glass else 1.0
		shard_color.a = start_alpha

		var life: float = _rng.randf_range(0.42, 0.68) if is_glass else _rng.randf_range(0.46, 0.74)
		_activate_slot(slot, shard_mesh, shard_color, false, is_glass, emit_strength, life, true, 0.42)

		var node: MeshInstance3D = slot.node
		node.position = local_origin + dir * _rng.randf_range(0.03, 0.16)
		node.rotation = Vector3(_rng.randf_range(0.0, TAU), _rng.randf_range(0.0, TAU), _rng.randf_range(0.0, TAU))
		var start_sc := Vector3(
			_rng.randf_range(0.70, 1.30),
			_rng.randf_range(0.68, 1.38),
			_rng.randf_range(0.75, 1.25)
		)
		node.scale = start_sc

		slot.velocity = dir * speed
		slot.angular_vel = Vector3(
			_rng.randf_range(-14.0, 14.0),
			_rng.randf_range(-14.0, 14.0),
			_rng.randf_range(-14.0, 14.0)
		)
		slot.gravity = GRAVITY
		slot.drag = 0.9 if is_glass else 1.25
		slot.start_scale = start_sc
		slot.end_scale = Vector3.ZERO
		slot.start_alpha = start_alpha
		slot.end_alpha = 0.0
		slot.shrink_delay = 0.25


func spawn_metal_sparks(origin: Vector3) -> void:
	_ensure_pool()
	var local_origin: Vector3 = _to_spawn_pos(origin)
	var budget: int = _get_quality_budget()
	var count: int = _scaled_count(10)

	for _i: int in range(count):
		var slot: VfxSlot = _acquire_slot(budget)
		if slot == null:
			break
		var dir: Vector3 = _random_unit_dir()
		dir.y = dir.y * 0.65 + 0.35
		dir = dir.normalized()
		var speed: float = _rng.randf_range(5.2, 10.2)

		var hot_col := Color(1.0, _rng.randf_range(0.78, 0.96), _rng.randf_range(0.18, 0.56), 1.0)
		var life: float = _rng.randf_range(0.22, 0.36)
		_activate_slot(slot, _mesh_spark, hot_col, true, false, 0.0, life, false, 0.0)

		var node: MeshInstance3D = slot.node
		node.position = local_origin + dir * 0.06
		var up_ref: Vector3 = Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
		var start_sc := Vector3(1.0, 1.0, _rng.randf_range(0.95, 1.65))
		node.basis = Basis.looking_at(dir, up_ref).scaled(start_sc)

		slot.velocity = dir * speed
		slot.gravity = SPARK_GRAVITY
		slot.drag = 2.6
		slot.start_scale = start_sc
		slot.end_scale = Vector3(0.12, 0.12, 0.08)
		slot.start_alpha = 1.0
		slot.end_alpha = 0.0
		slot.end_color = _col_spark_end
		slot.use_color_lerp = true
		slot.align_to_velocity = true


func spawn_stone_crumble(origin: Vector3, tint: Color = Color(0.76, 0.72, 0.64)) -> void:
	_ensure_pool()
	var local_origin: Vector3 = _to_spawn_pos(origin)
	var budget: int = _get_quality_budget()
	var chunk_count: int = _scaled_count(7)

	for _i: int in range(chunk_count):
		var slot: VfxSlot = _acquire_slot(budget)
		if slot == null:
			break
		var dir: Vector3 = _random_unit_dir()
		dir.y = absf(dir.y) * 0.75 + 0.30
		dir = dir.normalized()
		var speed: float = _rng.randf_range(2.0, 4.4)

		var chunk_col: Color = tint.darkened(_rng.randf_range(0.05, 0.24))
		chunk_col.a = 1.0
		var life: float = _rng.randf_range(0.46, 0.72)
		_activate_slot(slot, _mesh_chunk, chunk_col, false, false, 0.0, life, true, 0.38)
		slot.mat.roughness = 0.84
		slot.mat.metallic = 0.0

		var node: MeshInstance3D = slot.node
		node.position = local_origin + dir * _rng.randf_range(0.04, 0.16)
		node.rotation = Vector3(_rng.randf_range(0.0, TAU), _rng.randf_range(0.0, TAU), _rng.randf_range(0.0, TAU))
		var start_sc := Vector3(
			_rng.randf_range(0.72, 1.32),
			_rng.randf_range(0.68, 1.24),
			_rng.randf_range(0.70, 1.30)
		)
		node.scale = start_sc

		slot.velocity = dir * speed
		slot.angular_vel = Vector3(
			_rng.randf_range(-11.0, 11.0),
			_rng.randf_range(-11.0, 11.0),
			_rng.randf_range(-11.0, 11.0)
		)
		slot.gravity = 15.5
		slot.drag = 1.1
		slot.start_scale = start_sc
		slot.end_scale = Vector3.ZERO
		slot.start_alpha = 1.0
		slot.end_alpha = 0.0
		slot.shrink_delay = 0.30

	# 3 warm sandstone dust puffs rising slightly then drifting
	for _i: int in range(3):
		var puff_slot: VfxSlot = _acquire_slot(budget)
		if puff_slot == null:
			break
		var angle: float = _rng.randf_range(0.0, TAU)
		var radial: float = _rng.randf_range(0.55, 1.55)
		var dust_col: Color = tint.lerp(Color(0.86, 0.78, 0.62), 0.45)
		dust_col.a = 0.52
		var life: float = _rng.randf_range(0.42, 0.64)
		_activate_slot(puff_slot, _mesh_puff, dust_col, true, false, 0.0, life, false, 0.0)

		var p_start_sc: Vector3 = Vector3.ONE * _rng.randf_range(0.45, 0.70)
		puff_slot.node.position = local_origin + Vector3(cos(angle) * 0.12, _rng.randf_range(-0.04, 0.12), sin(angle) * 0.12)
		puff_slot.node.rotation = Vector3.ZERO
		puff_slot.node.scale = p_start_sc
		puff_slot.velocity = Vector3(cos(angle) * radial, _rng.randf_range(0.95, 1.75), sin(angle) * radial)
		puff_slot.gravity = 1.6
		puff_slot.drag = 2.8
		puff_slot.start_scale = p_start_sc
		puff_slot.end_scale = Vector3.ONE * _rng.randf_range(1.15, 1.55)
		puff_slot.start_alpha = 0.52
		puff_slot.end_alpha = 0.0
		puff_slot.end_color = _col_dust_end
		puff_slot.use_color_lerp = true


func spawn_metal_debris(origin: Vector3, tint: Color = Color(0.94, 0.74, 0.24)) -> void:
	_ensure_pool()
	var local_origin: Vector3 = _to_spawn_pos(origin)
	var budget: int = _get_quality_budget()
	var shard_count: int = _scaled_count(6)

	for _i: int in range(shard_count):
		var slot: VfxSlot = _acquire_slot(budget)
		if slot == null:
			break
		var dir: Vector3 = _random_unit_dir()
		dir.y = absf(dir.y) * 0.80 + 0.32
		dir = dir.normalized()
		var speed: float = _rng.randf_range(4.0, 7.8)

		var flake_col: Color = tint.lightened(_rng.randf_range(0.0, 0.18))
		flake_col.a = 1.0
		var life: float = _rng.randf_range(0.38, 0.62)
		_activate_slot(slot, _mesh_metal_flake, flake_col, false, true, 0.0, life, true, 0.35)
		slot.mat.metallic = 0.55
		slot.mat.roughness = 0.24

		var node: MeshInstance3D = slot.node
		node.position = local_origin + dir * _rng.randf_range(0.04, 0.14)
		node.rotation = Vector3(_rng.randf_range(0.0, TAU), _rng.randf_range(0.0, TAU), _rng.randf_range(0.0, TAU))
		var start_sc := Vector3(
			_rng.randf_range(0.75, 1.30),
			_rng.randf_range(0.85, 1.20),
			_rng.randf_range(0.75, 1.25)
		)
		node.scale = start_sc

		slot.velocity = dir * speed
		slot.angular_vel = Vector3(
			_rng.randf_range(-16.0, 16.0),
			_rng.randf_range(-16.0, 16.0),
			_rng.randf_range(-16.0, 16.0)
		)
		slot.gravity = GRAVITY
		slot.drag = 0.90
		slot.start_scale = start_sc
		slot.end_scale = Vector3.ZERO
		slot.start_alpha = 1.0
		slot.end_alpha = 0.0
		slot.shrink_delay = 0.25

	# 5 crisp golden impact sparks
	for _i: int in range(5):
		var sp_slot: VfxSlot = _acquire_slot(budget)
		if sp_slot == null:
			break
		var sdir: Vector3 = _random_unit_dir()
		sdir.y = sdir.y * 0.65 + 0.35
		sdir = sdir.normalized()
		var sspeed: float = _rng.randf_range(5.4, 10.4)

		var hot_col := Color(1.0, _rng.randf_range(0.78, 0.96), _rng.randf_range(0.18, 0.52), 1.0)
		var slife: float = _rng.randf_range(0.18, 0.32)
		_activate_slot(sp_slot, _mesh_spark, hot_col, true, false, 0.0, slife, false, 0.0)

		var snode: MeshInstance3D = sp_slot.node
		snode.position = local_origin + sdir * 0.06
		var up_ref: Vector3 = Vector3.UP if absf(sdir.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
		var s_start_sc := Vector3(1.0, 1.0, _rng.randf_range(0.95, 1.55))
		snode.basis = Basis.looking_at(sdir, up_ref).scaled(s_start_sc)

		sp_slot.velocity = sdir * sspeed
		sp_slot.gravity = SPARK_GRAVITY
		sp_slot.drag = 2.6
		sp_slot.start_scale = s_start_sc
		sp_slot.end_scale = Vector3(0.12, 0.12, 0.08)
		sp_slot.start_alpha = 1.0
		sp_slot.end_alpha = 0.0
		sp_slot.end_color = _col_spark_end
		sp_slot.use_color_lerp = true
		sp_slot.align_to_velocity = true


func spawn_tnt_explosion(origin: Vector3, radius: float = 1.6) -> void:
	_ensure_pool()
	var local_origin: Vector3 = _to_spawn_pos(origin)
	var safe_r: float = maxf(0.5, radius)
	var budget: int = _get_quality_budget()

	# 1. Fiery core sphere
	var core_slot: VfxSlot = _acquire_slot(budget)
	if core_slot != null:
		_activate_slot(core_slot, _mesh_sphere, _col_core_start, true, false, 0.0, 0.34, true, 0.65)
		var core_start_sc: Vector3 = Vector3.ONE * (0.45 * safe_r)
		core_slot.node.position = local_origin
		core_slot.node.rotation = Vector3.ZERO
		core_slot.node.scale = core_start_sc
		core_slot.start_scale = core_start_sc
		core_slot.end_scale = Vector3.ONE * (1.75 * safe_r)
		core_slot.start_alpha = 0.96
		core_slot.end_alpha = 0.0
		core_slot.end_color = _col_core_end
		core_slot.use_color_lerp = true

	# 2. Horizontal shockwave torus ring
	var ring_slot: VfxSlot = _acquire_slot(budget)
	if ring_slot != null:
		_activate_slot(ring_slot, _mesh_ring, _col_ring_start, true, false, 0.0, 0.38, true, 0.65)
		var ring_start_sc := Vector3(0.45 * safe_r, 0.55, 0.45 * safe_r)
		ring_slot.node.position = local_origin + Vector3(0.0, 0.06, 0.0)
		ring_slot.node.rotation = Vector3.ZERO
		ring_slot.node.scale = ring_start_sc
		ring_slot.start_scale = ring_start_sc
		ring_slot.end_scale = Vector3(2.85 * safe_r, 0.14, 2.85 * safe_r)
		ring_slot.start_alpha = 0.92
		ring_slot.end_alpha = 0.0
		ring_slot.end_color = _col_ring_end
		ring_slot.use_color_lerp = true

	# 3. Debris / smoke puff cluster
	var puff_count: int = _scaled_count(6)
	for i: int in range(puff_count):
		var puff_slot: VfxSlot = _acquire_slot(budget)
		if puff_slot == null:
			break
		var angle: float = (float(i) / float(puff_count)) * TAU + _rng.randf_range(-0.35, 0.35)
		var dir := Vector3(cos(angle), _rng.randf_range(0.35, 0.90), sin(angle)).normalized()
		var warm_smoke: Color = _col_smoke_dark if (i % 2 == 0) else _col_smoke_warm
		var life: float = _rng.randf_range(0.52, 0.78)
		_activate_slot(puff_slot, _mesh_puff, warm_smoke, true, false, 0.0, life, true, 0.65)

		var p_start_sc: Vector3 = Vector3.ONE * _rng.randf_range(0.55, 0.85)
		puff_slot.node.position = local_origin + dir * (0.18 * safe_r)
		puff_slot.node.rotation = Vector3.ZERO
		puff_slot.node.scale = p_start_sc
		puff_slot.velocity = dir * _rng.randf_range(1.6, 3.8) * maxf(0.8, safe_r * 0.72)
		puff_slot.gravity = -1.6
		puff_slot.drag = 2.8
		puff_slot.start_scale = p_start_sc
		puff_slot.end_scale = Vector3.ONE * (1.35 + safe_r * 0.38)
		puff_slot.start_alpha = 0.85
		puff_slot.end_alpha = 0.0
		puff_slot.end_color = _col_smoke_end
		puff_slot.use_color_lerp = true


func spawn_victory_confetti(origin: Vector3) -> void:
	_ensure_pool()
	var local_origin: Vector3 = _to_spawn_pos(origin)
	var budget: int = _get_quality_budget()
	var count: int = _scaled_count(28)
	var pal_size: int = _confetti_palette.size()

	for i: int in range(count):
		var slot: VfxSlot = _acquire_slot(budget)
		if slot == null:
			break
		var col: Color = _confetti_palette[i % pal_size]
		var angle: float = _rng.randf_range(0.0, TAU)
		var radial: float = _rng.randf_range(1.6, 4.9)
		var life: float = _rng.randf_range(1.45, 2.25)
		_activate_slot(slot, _mesh_confetti, col, true, true, 0.0, life, false, 0.0)

		var node: MeshInstance3D = slot.node
		node.position = local_origin + Vector3(
			_rng.randf_range(-0.55, 0.55),
			_rng.randf_range(-0.1, 0.35),
			_rng.randf_range(-0.55, 0.55)
		)
		node.rotation = Vector3(
			_rng.randf_range(0.0, TAU),
			_rng.randf_range(0.0, TAU),
			_rng.randf_range(0.0, TAU)
		)
		var start_sc: Vector3 = Vector3.ONE * _rng.randf_range(0.85, 1.35)
		node.scale = start_sc

		slot.velocity = Vector3(cos(angle) * radial, _rng.randf_range(5.4, 9.6), sin(angle) * radial)
		slot.angular_vel = Vector3(
			_rng.randf_range(-9.5, 9.5),
			_rng.randf_range(-10.5, 10.5),
			_rng.randf_range(-9.5, 9.5)
		)
		slot.gravity = CONFETTI_GRAVITY
		slot.drag = 1.9
		slot.start_scale = start_sc
		slot.end_scale = Vector3.ZERO
		slot.start_alpha = 1.0
		slot.end_alpha = 0.0
		slot.shrink_delay = 0.72
		slot.flutter_freq = _rng.randf_range(5.0, 9.5)
		slot.flutter_phase = _rng.randf_range(0.0, TAU)


func _process(delta: float) -> void:
	if _active_count <= 0:
		return
	var dt: float = maxf(0.0, delta)
	for i: int in range(_slots.size()):
		var slot: VfxSlot = _slots[i]
		if slot == null or not slot.active:
			continue

		if slot.critical:
			slot.critical_time_left = maxf(0.0, slot.critical_time_left - dt)
			if slot.critical_time_left <= 0.0:
				slot.critical = false

		slot.age += dt
		if slot.age >= slot.lifetime:
			_deactivate_slot(slot)
			continue

		var t: float = clampf(slot.age / slot.lifetime, 0.0, 1.0)
		slot.velocity.y -= slot.gravity * dt
		if slot.drag > 0.0:
			slot.velocity *= maxf(0.0, 1.0 - slot.drag * dt)

		var step_pos: Vector3 = slot.velocity * dt
		if slot.flutter_freq > 0.0:
			step_pos.x += sin(slot.age * slot.flutter_freq + slot.flutter_phase) * 0.95 * dt
		var node: MeshInstance3D = slot.node
		node.position += step_pos

		var scale_t: float = 0.0
		if t > slot.shrink_delay:
			scale_t = clampf((t - slot.shrink_delay) / maxf(0.001, 1.0 - slot.shrink_delay), 0.0, 1.0)
		var cur_scale: Vector3 = slot.start_scale.lerp(slot.end_scale, scale_t)

		if slot.align_to_velocity and slot.velocity.length_squared() > 0.0004:
			var dir: Vector3 = slot.velocity.normalized()
			var up_ref: Vector3 = Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
			node.basis = Basis.looking_at(dir, up_ref).scaled(cur_scale)
		else:
			node.rotation += slot.angular_vel * dt
			node.scale = cur_scale

		var c: Color = slot.base_color.lerp(slot.end_color, t) if slot.use_color_lerp else slot.base_color
		c.a = lerpf(slot.start_alpha, slot.end_alpha, scale_t if slot.shrink_delay > 0.0 else t)
		slot.mat.albedo_color = c
