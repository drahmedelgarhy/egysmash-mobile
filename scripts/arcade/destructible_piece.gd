class_name DestructiblePiece
extends RigidBody3D
## Physics-driven destructible object (can, coneCan, colorBox, woodBox, glass jars, beams,
## waveBlock, tntBarrel, goldTarget) running on Godot 4 Jolt Physics.

signal piece_impacted(piece: DestructiblePiece, intensity: float)
signal piece_destroyed(piece: DestructiblePiece, reason: String)
signal tnt_detonated(piece: DestructiblePiece, origin: Vector3, blast_radius: float)

const HIT_DEDUP_SEC := 0.14

var piece_id: String = ""
var kind: String = "can"
var color_name: String = "blue"
var variant: String = "w1"
var is_target: bool = true
var max_hp: int = 1
var hp: int = 1
var blast_radius: float = 1.24
var initial_pos: Vector3 = Vector3.ZERO
var destroyed: bool = false
var fuse_ignited: bool = false
var _ground_timer: float = 0.0
var _damage_cooldown: float = 0.0
var _hit_by_ball_ts: Dictionary = {} # ball instance_id -> last hit timestamp (sec)
var _visual_root: Node3D = null
var _base_visual_scale: Vector3 = Vector3.ONE
var _spark_node: Node3D = null
var _jewel_node: Node3D = null
var _anim_time: float = 0.0


func setup(data: Dictionary, mesh_node: Node3D, col_shape: Shape3D, mat_phys: PhysicsMaterial) -> void:
	piece_id = str(data.get("id", ""))
	kind = str(data.get("kind", "can"))
	color_name = str(data.get("color", "blue"))
	variant = str(data.get("variant", "w1"))
	is_target = bool(data.get("isTarget", kind != "tntBarrel"))
	max_hp = maxi(1, int(data.get("hp", 1)))
	hp = max_hp
	blast_radius = float(data.get("blastRadius", 1.24))
	mass = maxf(0.25, float(data.get("mass", 0.85)))
	physics_material_override = mat_phys
	linear_damp = 0.18
	angular_damp = 0.22
	can_sleep = true
	contact_monitor = true
	max_contacts_reported = 6
	collision_layer = 2
	collision_mask = 1 | 2 | 4 | 8

	var col := CollisionShape3D.new()
	col.shape = col_shape
	add_child(col)

	_visual_root = mesh_node
	if _visual_root != null:
		_base_visual_scale = _visual_root.scale
		add_child(_visual_root)
		_spark_node = _visual_root.find_child("TntSpark", true, false) as Node3D
		_jewel_node = _visual_root.find_child("RelicJewel", true, false) as Node3D
	_anim_time = randf_range(0.0, TAU)

	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	if destroyed:
		return
	if _spark_node != null and is_instance_valid(_spark_node):
		var rate := 38.0 if fuse_ignited else 14.0
		_anim_time += delta * rate
		var base_p := 1.32 if fuse_ignited else 0.82
		var amp_p := 0.42 if fuse_ignited else 0.24
		var pulse := base_p + sin(_anim_time) * amp_p + cos(_anim_time * 1.7) * 0.12
		_spark_node.scale = Vector3.ONE * pulse
		_spark_node.rotation.y += delta * (12.0 if fuse_ignited else 5.0)
	elif _jewel_node != null and is_instance_valid(_jewel_node):
		_anim_time += delta * 3.2
		_jewel_node.rotation.y += delta * 2.1
		var j_pulse := 0.94 + sin(_anim_time) * 0.10
		_jewel_node.scale = Vector3.ONE * j_pulse


func _physics_process(delta: float) -> void:
	if destroyed:
		return
	if _damage_cooldown > 0.0:
		_damage_cooldown -= delta

	# Fall-off-table elimination (matches Arcade rules: below water/ground plane)
	if global_position.y < -1.15:
		destroy_piece("fall_off")
		return

	# Knocked onto low apron below table deck
	if global_position.y < -0.55 and global_position.distance_to(initial_pos) > 1.4:
		_ground_timer += delta
		if _ground_timer >= 0.45:
			destroy_piece("knockdown")
	else:
		_ground_timer = 0.0


func _on_body_entered(body: Node) -> void:
	if destroyed:
		return
	var is_projectile := body.is_in_group("projectile_ball")
	if is_projectile:
		var now_sec := float(Time.get_ticks_msec()) * 0.001
		var bid := body.get_instance_id()
		var last_ts := float(_hit_by_ball_ts.get(bid, -1.0))
		if last_ts >= 0.0 and (now_sec - last_ts) < HIT_DEDUP_SEC:
			return
		_hit_by_ball_ts[bid] = now_sec
		if _hit_by_ball_ts.size() > 24:
			for k in _hit_by_ball_ts.keys():
				if (now_sec - float(_hit_by_ball_ts[k])) > 1.0:
					_hit_by_ball_ts.erase(k)
	elif _damage_cooldown > 0.0:
		return

	var rel_speed := linear_velocity.length()
	if body is RigidBody3D:
		rel_speed = (linear_velocity - (body as RigidBody3D).linear_velocity).length()
	var intensity := clampf(rel_speed / 22.0, 0.2, 1.0)

	if kind == "tntBarrel":
		if fuse_ignited:
			return
		if is_projectile or rel_speed >= 3.6:
			apply_damage(max_hp, "tnt_impact")
		return

	if is_glass_kind():
		if is_projectile or rel_speed >= 2.8:
			apply_damage(max_hp, "shatter")
			if is_projectile and not destroyed:
				piece_impacted.emit(self, intensity)
	elif is_projectile:
		var dmg := 1
		if body.has_method("get_impact_damage"):
			dmg = maxi(1, int(body.call("get_impact_damage")))
		apply_damage(dmg, "projectile_hit")
		if not destroyed:
			piece_impacted.emit(self, intensity)
	elif rel_speed >= 5.8:
		apply_damage(1, "crush")


func is_glass_kind() -> bool:
	return kind in ["jarRound", "jarTall", "jarWide", "jamJar"]


func apply_damage(amount: int, reason: String = "hit") -> void:
	if destroyed or amount <= 0:
		return
	_damage_cooldown = 0.08
	hp -= amount
	if hp <= 0:
		destroy_piece(reason)
	else:
		# Subtle visual damage feedback on multi-HP wood/stone/gold pieces (always restores base scale)
		if _visual_root != null:
			var tw := create_tween()
			tw.tween_property(_visual_root, "scale", _base_visual_scale * 0.90, 0.05)
			tw.tween_property(_visual_root, "scale", _base_visual_scale, 0.09)


func destroy_piece(reason: String) -> void:
	if destroyed:
		return
	destroyed = true
	var origin := global_position
	if kind == "tntBarrel" and not fuse_ignited:
		fuse_ignited = true
		tnt_detonated.emit(self, origin, blast_radius)
	piece_destroyed.emit(self, reason)
	queue_free()
