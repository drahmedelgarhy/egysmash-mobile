class_name DestructiblePiece
extends RigidBody3D
## Physics-driven destructible object (can, colorBox, woodBox, glass jars, beams,
## waveBlock, tntBarrel, goldTarget) running on Godot 4 Jolt Physics.

signal piece_destroyed(piece: DestructiblePiece, reason: String)
signal tnt_detonated(piece: DestructiblePiece, origin: Vector3, blast_radius: float)

var piece_id: String = ""
var kind: String = "can"
var color_name: String = "blue"
var is_target: bool = true
var max_hp: int = 1
var hp: int = 1
var blast_radius: float = 1.24
var initial_pos: Vector3 = Vector3.ZERO
var destroyed: bool = false
var _ground_timer: float = 0.0
var _damage_cooldown: float = 0.0
var _visual_root: Node3D = null


func setup(data: Dictionary, mesh_node: Node3D, col_shape: Shape3D, mat_phys: PhysicsMaterial) -> void:
	piece_id = str(data.get("id", ""))
	kind = str(data.get("kind", "can"))
	color_name = str(data.get("color", "blue"))
	is_target = bool(data.get("isTarget", kind != "tntBarrel"))
	max_hp = maxi(1, int(data.get("hp", 1)))
	hp = max_hp
	blast_radius = float(data.get("blastRadius", 1.24))
	mass = maxf(0.25, float(data.get("mass", 0.85)))
	physics_material_override = mat_phys
	linear_damp = 0.14
	angular_damp = 0.18
	can_sleep = true
	contact_monitor = true
	max_contacts_reported = 6
	collision_layer = 2
	collision_mask = 1 | 2 | 4 | 8

	var col := CollisionShape3D.new()
	col.shape = col_shape
	add_child(col)

	_visual_root = mesh_node
	add_child(_visual_root)

	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	if destroyed:
		return
	if _damage_cooldown > 0.0:
		_damage_cooldown -= delta

	# Fall-off-table elimination (matches Arcade rules: below water/ground plane)
	if global_position.y < -1.15:
		destroy_piece("fall")
		return

	# Knocked onto low apron below table deck
	if global_position.y < -0.55 and global_position.distance_to(initial_pos) > 1.4:
		_ground_timer += delta
		if _ground_timer >= 0.45:
			destroy_piece("knockdown")
	else:
		_ground_timer = 0.0


func _on_body_entered(body: Node) -> void:
	if destroyed or _damage_cooldown > 0.0:
		return
	var rel_speed := linear_velocity.length()
	var is_projectile := body.is_in_group("projectile_ball")
	if body is RigidBody3D:
		rel_speed = (linear_velocity - (body as RigidBody3D).linear_velocity).length()

	if kind == "tntBarrel":
		if is_projectile or rel_speed >= 3.6:
			apply_damage(max_hp, "tnt_impact")
		return

	if is_glass_kind():
		if is_projectile or rel_speed >= 2.8:
			apply_damage(1, "shatter")
	elif is_projectile:
		var dmg := 2 if (body.has_method("get_impact_damage") and int(body.call("get_impact_damage")) > 1) else 1
		apply_damage(dmg, "projectile_hit")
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
		# Subtle visual damage feedback on multi-HP wood/stone/gold pieces
		if _visual_root != null:
			var tw := create_tween()
			tw.tween_property(_visual_root, "scale", _visual_root.scale * 0.90, 0.05)
			tw.tween_property(_visual_root, "scale", _visual_root.scale, 0.09)


func destroy_piece(reason: String) -> void:
	if destroyed:
		return
	destroyed = true
	var origin := global_position
	if kind == "tntBarrel":
		tnt_detonated.emit(self, origin, blast_radius)
	piece_destroyed.emit(self, reason)
	queue_free()
