class_name DestructiblePiece
extends RigidBody3D
## Physics-driven destructible object (can, coneCan, colorBox, woodBox, glass jars, beams,
## waveBlock, tntBarrel, goldTarget, rubber blocks) running on Godot 4 Jolt Physics.
##
## Break rules mirror crown-smash-3d src/arcade/ArcadeEngine.js (_handleBallItemImpact,
## body 'collide' listener, topple-glass check, _wakeNearby / _wakeUnsupportedBodies):
##  - Glass jars (jamJar/jarRound/jarTall/jarWide): shatter instantly on ANY cannonball contact,
##    on a hard non-ball impact (>= 6.4 m/s) or when toppled over (tipped + moving / dropped).
##  - Wood W1/W3 (woodBox/woodBeam, hp 2/3) and Stone (waveBlock, hp 2-3): heavy multi-hit.
##    Each solid ball hit (>= 4.8 m/s) chips 1 HP and physically tilts/pushes the block; the final
##    HP only splinters on a strong hit (>= 11.2 m/s), weaker hits just knock it around.
##  - Gold relic: chips while hp > 1, then breaks on the next solid hit (bonus coins).
##  - Multi-HP color blocks/beams: chip then break. Single-HP cans/blocks are knocked off the
##    table (fall elimination) exactly like the reference.
##  - TNT: ball >= 3.4 m/s, crush >= 4.2 m/s (>= 1.45 m/s from a seesaw beam) detonates; chains
##    are orchestrated by SmashArena._trigger_radial_blast.
##  - Rubber: very bouncy physics material, never shatters from impacts (knock-off only).
## Bodies start asleep (reference: body.sleep()) so every level is perfectly at rest before the
## first shot; any destroyed piece immediately wakes its neighbours + the whole column above and
## sleeping pieces re-check their support so nothing can ever float in mid-air.

signal piece_impacted(piece: DestructiblePiece, intensity: float)
signal piece_destroyed(piece: DestructiblePiece, reason: String)
signal tnt_detonated(piece: DestructiblePiece, origin: Vector3, blast_radius: float)

const GROUP := "destructible_piece"
const HIT_DEDUP_SEC := 0.14
const CLEAR_Y := -0.78 # ArcadeEngine.js CLEAR_Y (fall-off elimination plane)
const CLEAR_ABS_X := 7.5
const CLEAR_MAX_Y := 14.0

# Reference impact thresholds (ArcadeEngine.js)
const BALL_SOLID_HIT := 4.8
const BALL_BREAK_BASE := 11.2
const BALL_BREAK_MIN := 7.2
const TNT_BALL_THRESHOLD := 3.4
const TNT_CRUSH_THRESHOLD := 4.2
const TNT_SEESAW_THRESHOLD := 1.45
const GLASS_IMPACT_THRESHOLD := 6.4
const CHIP_COOLDOWN := 0.20

# _wakeNearby(pos, 1.28) column rule + support check window after a destruction
const WAKE_RADIUS := 1.28
const WAKE_COLUMN_HALF := 0.72
const SUPPORT_WINDOW_FRAMES := 60
const SUPPORT_RECHECK_INTERVAL := 4
const SUPPORT_PROBE_DROP := 0.06

const GLASS_KINDS := ["jamJar", "jarRound", "jarTall", "jarWide", "jarClassic"]
const WOOD_KINDS := ["woodBox", "woodBeam"]
const STONE_KINDS := ["waveBlock", "stoneBlock", "marbleBlock"]
const METAL_KINDS := ["can", "coneCan"]
const PLASTIC_KINDS := ["colorBox", "colorBeam"]
const RUBBER_KINDS := ["rubberBlock", "rubberBall", "rubberCan"]

# friction, bounce per material class (ArcadeEngine.js contact materials, rubber added)
const MATERIAL_PHYSICS := {
	"glass": [0.50, 0.02],
	"wood": [0.68, 0.06],
	"stone": [0.66, 0.05],
	"metal": [0.52, 0.12],
	"plastic": [0.60, 0.10],
	"rubber": [0.88, 0.78],
	"tnt": [0.60, 0.10],
	"gold": [0.62, 0.08],
}

# Reference default masses (ArcadeEngine.js piece body creation)
const DEFAULT_MASS := {
	"tnt": 1.4, "gold": 1.65, "glass": 1.2, "wood": 2.0, "stone": 2.3, "metal": 0.78,
	"plastic": 1.25, "rubber": 0.9,
}

static var _last_disturb_frame: int = -100000
static var _ball_vel_frame: int = -1
static var _ball_vel_prev: Dictionary = {} # ball instance_id -> linear_velocity from previous tick
static var _ball_vel_cur: Dictionary = {} # ball instance_id -> linear_velocity from current tick

var piece_id: String = ""
var kind: String = "can"
var color_name: String = "blue"
var variant: String = "w1"
var material_class: String = "metal"
var is_target: bool = true
var is_seesaw: bool = false
var bonus_coins: int = 0
var max_hp: int = 1
var hp: int = 1
var blast_radius: float = 1.24
var initial_pos: Vector3 = Vector3.ZERO
var destroyed: bool = false
var fuse_ignited: bool = false
var last_destroy_reason: String = ""
var _ground_timer: float = 0.0
var _damage_cooldown: float = 0.0
var _chip_cooldown: float = 0.0
var _hit_by_ball_ts: Dictionary = {} # ball instance_id -> last hit timestamp (sec)
var _visual_root: Node3D = null
var _base_visual_scale: Vector3 = Vector3.ONE
var _spark_node: Node3D = null
var _jewel_node: Node3D = null
var _anim_time: float = 0.0
var _col_shape: Shape3D = null
var _prev_lin_vel: Vector3 = Vector3.ZERO
var _prev2_lin_vel: Vector3 = Vector3.ZERO
var _support_checked_frame: int = -100000
var _spawn_ticks: int = 0
var _start_asleep: bool = true
var _disturbed: bool = false
var _on_moving_platform: bool = false
var _ride_platform: AnimatableBody3D = null
var _ride_last_plat_pos: Vector3 = Vector3.ZERO
var _initial_basis: Basis = Basis.IDENTITY


static func material_class_for_kind(p_kind: String, data_material: String = "") -> String:
	if not data_material.is_empty() and MATERIAL_PHYSICS.has(data_material):
		return data_material
	if p_kind in GLASS_KINDS:
		return "glass"
	if p_kind in WOOD_KINDS:
		return "wood"
	if p_kind in STONE_KINDS:
		return "stone"
	if p_kind in RUBBER_KINDS:
		return "rubber"
	if p_kind in PLASTIC_KINDS:
		return "plastic"
	if p_kind == "tntBarrel":
		return "tnt"
	if p_kind == "goldTarget":
		return "gold"
	return "metal"


func setup(data: Dictionary, mesh_node: Node3D, col_shape: Shape3D, mat_phys: PhysicsMaterial) -> void:
	piece_id = str(data.get("id", ""))
	kind = str(data.get("kind", "can"))
	color_name = str(data.get("color", "blue"))
	variant = str(data.get("variant", "w1"))
	material_class = material_class_for_kind(kind, str(data.get("material", "")))
	is_target = bool(data.get("isTarget", kind != "tntBarrel"))
	is_seesaw = bool(data.get("isSeesaw", false))
	bonus_coins = int(data.get("bonusCoins", 15 if kind == "goldTarget" else 0))
	var default_hp := 2 if kind == "goldTarget" else 1
	max_hp = maxi(1, int(data.get("hp", default_hp)))
	hp = max_hp
	blast_radius = float(data.get("blastRadius", 1.24))
	mass = maxf(0.25, float(data.get("mass", DEFAULT_MASS.get(material_class, 1.25))))
	_start_asleep = bool(data.get("startAsleep", true))

	var mp := mat_phys if mat_phys != null else PhysicsMaterial.new()
	var phys: Array = MATERIAL_PHYSICS.get(material_class, [0.6, 0.1])
	mp.friction = float(phys[0])
	mp.bounce = float(phys[1])
	mp.rough = false
	mp.absorbent = false
	physics_material_override = mp

	# Reference damping (cannon-es per-second damping) mapped onto Godot damping.
	match material_class:
		"glass":
			linear_damp = 0.14
			angular_damp = 0.24
		"wood", "stone":
			linear_damp = 0.15
			angular_damp = 0.26
		"rubber":
			linear_damp = 0.08
			angular_damp = 0.12
		_:
			linear_damp = 0.11
			angular_damp = 0.20
	if is_seesaw:
		angular_damp = 0.14

	can_sleep = true
	contact_monitor = true
	max_contacts_reported = 6
	collision_layer = 2
	collision_mask = 1 | 2 | 4 | 8
	add_to_group(GROUP)
	if _start_asleep:
		sleeping = true

	_col_shape = col_shape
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


func _ready() -> void:
	_initial_basis = global_transform.basis
	if initial_pos == Vector3.ZERO and global_position != Vector3.ZERO:
		initial_pos = global_position
	if _start_asleep:
		call_deferred("_bind_initial_platform")


func get_material_class() -> String:
	return material_class


func is_glass_kind() -> bool:
	return kind in GLASS_KINDS


func is_wood_kind() -> bool:
	return kind in WOOD_KINDS


func is_stone_kind() -> bool:
	return material_class == "stone"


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
	_snapshot_projectile_velocities(get_tree())
	if _damage_cooldown > 0.0:
		_damage_cooldown -= delta
	if _chip_cooldown > 0.0:
		_chip_cooldown -= delta

	if _spawn_ticks == 0:
		_spawn_ticks = 1
		_spawn_support_check()
	elif _spawn_ticks == 1:
		_spawn_ticks = 2
		if _start_asleep and not _disturbed and _ride_platform == null:
			# Quiet sleep pass: no transform/velocity writes so Jolt never re-activates neighbours.
			sleeping = true
			PhysicsServer3D.body_set_state(get_rid(), PhysicsServer3D.BODY_STATE_SLEEPING, true)
			_prev2_lin_vel = Vector3.ZERO
			_prev_lin_vel = Vector3.ZERO
			return

	# Reference ArcadeEngine.js _stepKinematics: carry undisturbed stacks smoothly with moving
	# rafts/ferries/islands until hit or woken by a nearby disturbance.
	if not _disturbed and _ride_platform != null and is_instance_valid(_ride_platform):
		var cur_plat_pos := _ride_platform.global_position
		var delta_p := cur_plat_pos - _ride_last_plat_pos
		_ride_last_plat_pos = cur_plat_pos
		if delta_p.length_squared() > 0.0:
			initial_pos += delta_p
		_put_to_rest(initial_pos)
		_prev2_lin_vel = Vector3.ZERO
		_prev_lin_vel = Vector3.ZERO
		return

	# Fall-off-table elimination (ArcadeEngine.js CLEAR_Y / out-of-bounds rules)
	var gp := global_position
	if gp.y < CLEAR_Y or absf(gp.x) > CLEAR_ABS_X or gp.y > CLEAR_MAX_Y:
		destroy_piece("fall_off")
		return

	# Knocked onto low apron below table deck
	if gp.y < -0.55 and gp.distance_to(initial_pos) > 1.4:
		_ground_timer += delta
		if _ground_timer >= 0.45:
			destroy_piece("knockdown")
			return
	else:
		_ground_timer = 0.0

	if sleeping:
		# After any destruction nearby, sleeping pieces periodically re-verify their support (no floating!)
		var frame := Engine.get_physics_frames()
		var since := frame - _last_disturb_frame
		if since >= 1 and since <= SUPPORT_WINDOW_FRAMES and (frame - _support_checked_frame) >= SUPPORT_RECHECK_INTERVAL:
			_support_checked_frame = frame
			if not has_support():
				wake()
		_prev2_lin_vel = _prev_lin_vel
		_prev_lin_vel = Vector3.ZERO
		return

	# Reference topple-glass rule: tipped over + genuinely moving/dropped => shatter
	if is_glass_kind():
		var up_y := global_transform.basis.y.normalized().y
		if up_y < 0.16 and (linear_velocity.length_squared() > 1.2 or (initial_pos.y - gp.y) > 0.30):
			apply_damage(max_hp, "topple_glass")
			return

	_prev2_lin_vel = _prev_lin_vel
	_prev_lin_vel = linear_velocity


func wake() -> void:
	if destroyed:
		return
	_disturbed = true
	_ride_platform = null
	sleeping = false
	if is_inside_tree():
		PhysicsServer3D.body_set_state(get_rid(), PhysicsServer3D.BODY_STATE_SLEEPING, false)


## Detect the moving kinematic table/raft/island (layer 1) underneath this stack, if any.
func _find_moving_platform() -> AnimatableBody3D:
	var w3d := get_world_3d()
	if w3d == null:
		return null
	var space := w3d.direct_space_state
	var gp := initial_pos if initial_pos != Vector3.ZERO else global_position
	var probe_off := minf(_half_extent_x() * 0.75, 0.60)
	var xs: Array[float] = [0.0]
	if probe_off > 0.18:
		xs.append(-probe_off)
		xs.append(probe_off)
	for ox: float in xs:
		var from := Vector3(gp.x + ox, gp.y + 0.05, gp.z)
		var to := Vector3(gp.x + ox, gp.y - 4.5, gp.z)
		var q := PhysicsRayQueryParameters3D.create(from, to, 1)
		q.collide_with_areas = false
		var hit := space.intersect_ray(q)
		if not hit.is_empty() and hit.get("collider") is AnimatableBody3D:
			return hit.get("collider") as AnimatableBody3D
	return null


func _put_to_rest(target_pos: Vector3) -> void:
	var xf := Transform3D(_initial_basis, target_pos)
	global_transform = xf
	var rid := get_rid()
	PhysicsServer3D.body_set_state(rid, PhysicsServer3D.BODY_STATE_TRANSFORM, xf)
	PhysicsServer3D.body_set_state(rid, PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY, Vector3.ZERO)
	PhysicsServer3D.body_set_state(rid, PhysicsServer3D.BODY_STATE_ANGULAR_VELOCITY, Vector3.ZERO)
	sleeping = true
	PhysicsServer3D.body_set_state(rid, PhysicsServer3D.BODY_STATE_SLEEPING, true)


func _bind_initial_platform() -> void:
	if destroyed or not is_inside_tree() or not _start_asleep or _disturbed:
		return
	var plat := _find_moving_platform()
	if plat != null:
		_on_moving_platform = true
		_ride_platform = plat
		_ride_last_plat_pos = plat.global_position


## First physics tick: bind any moving platform carrier and align static bodies before the quiet sleep tick.
func _spawn_support_check() -> void:
	if not _start_asleep or _disturbed:
		return
	if _ride_platform == null:
		var plat := _find_moving_platform()
		if plat != null:
			_on_moving_platform = true
			_ride_platform = plat
			_ride_last_plat_pos = plat.global_position
	_put_to_rest(initial_pos)


func _probe_below(drop: float) -> Array[Dictionary]:
	var w3d := get_world_3d()
	if w3d == null or _col_shape == null:
		return []
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _col_shape
	var xf := global_transform
	xf.origin.y -= drop
	q.transform = xf
	q.collision_mask = 1 | 2 | 8
	q.exclude = [get_rid()]
	q.collide_with_areas = false
	return w3d.direct_space_state.intersect_shape(q, 8)


## True if a static deck/shelf/anchor or a live piece is directly underneath this piece.
func has_support() -> bool:
	for h in _probe_below(SUPPORT_PROBE_DROP):
		var c: Object = h.get("collider")
		if c == null:
			continue
		if c is DestructiblePiece:
			var other := c as DestructiblePiece
			if other.destroyed:
				continue
			# Only bodies below us count as support (side neighbours do not hold us up).
			if other.global_position.y < global_position.y - 0.02:
				return true
			continue
		return true
	return false


static func notify_disturbance() -> void:
	_last_disturb_frame = Engine.get_physics_frames()


## Reference _wakeNearby(pos, radius): wake every piece within radius plus the full column above
## (including wide beams spanning over pos, moving-platform riders, and everything on woken beams).
static func wake_nearby(tree: SceneTree, pos: Vector3, radius: float = WAKE_RADIUS, exclude: Node = null) -> int:
	if tree == null:
		return 0
	var woken := 0
	var beams: Array[DestructiblePiece] = []
	var woken_platforms: Array[AnimatableBody3D] = []
	for n in tree.get_nodes_in_group(GROUP):
		var p := n as DestructiblePiece
		if p == null or p == exclude or p.destroyed or not p.is_inside_tree():
			continue
		var bp := p.global_position
		var dx := absf(bp.x - pos.x)
		var dz := absf(bp.z - pos.z)
		var dy := bp.y - pos.y
		var ext_x := p._half_extent_x()
		var ext_z := p._half_extent_z()
		var near := Vector3(dx, dy, dz).length() <= radius
		var column := dx <= maxf(WAKE_COLUMN_HALF, ext_x + 0.32) and dz <= maxf(WAKE_COLUMN_HALF, ext_z + 0.32) and dy > -0.25
		if near or column:
			if p._ride_platform != null and not (p._ride_platform in woken_platforms):
				woken_platforms.append(p._ride_platform)
			if p.sleeping:
				woken += 1
			p.wake()
			if p.is_seesaw or ext_x >= 0.65:
				beams.append(p)
	# Wide beams & seesaws: wake everything resting anywhere on their span
	for beam in beams:
		var sp := beam.global_position
		var half_w := beam._half_extent_x() * 1.12
		for n in tree.get_nodes_in_group(GROUP):
			var p := n as DestructiblePiece
			if p == null or p == beam or p.destroyed:
				continue
			var bp := p.global_position
			if absf(bp.x - sp.x) <= half_w and absf(bp.z - sp.z) <= 0.9 and bp.y >= sp.y - 0.12:
				if p.sleeping:
					woken += 1
				p.wake()
	# Moving platforms: wake any remaining pieces sharing a disturbed raft/ferry platform
	for plat in woken_platforms:
		for n in tree.get_nodes_in_group(GROUP):
			var p := n as DestructiblePiece
			if p == null or p == exclude or p.destroyed:
				continue
			if p._ride_platform == plat:
				if p.sleeping:
					woken += 1
				p.wake()
	notify_disturbance()
	return woken


func _half_extent_x() -> float:
	if _col_shape is BoxShape3D:
		return (_col_shape as BoxShape3D).size.x * 0.5
	if _col_shape is CylinderShape3D:
		return (_col_shape as CylinderShape3D).radius
	return 0.5


func _half_extent_z() -> float:
	if _col_shape is BoxShape3D:
		return (_col_shape as BoxShape3D).size.z * 0.5
	if _col_shape is CylinderShape3D:
		return (_col_shape as CylinderShape3D).radius
	return 0.5


static func _snapshot_projectile_velocities(tree: SceneTree) -> void:
	if tree == null:
		return
	var frame := Engine.get_physics_frames()
	if frame == _ball_vel_frame:
		return
	_ball_vel_frame = frame
	_ball_vel_prev = _ball_vel_cur.duplicate()
	_ball_vel_cur.clear()
	for n in tree.get_nodes_in_group("projectile_ball"):
		var rb := n as RigidBody3D
		if rb != null and is_instance_valid(rb):
			_ball_vel_cur[rb.get_instance_id()] = rb.linear_velocity


func _estimate_impact_speed(body: Node) -> float:
	# For CCD projectiles hitting braced blocks, Jolt resolves the rebound before body_entered
	# fires; check our 2-frame pre-step projectile velocity buffer first, then Jolt direct state.
	var my_pre := _prev_lin_vel
	var my_post := linear_velocity
	var best_speed := 0.0
	var bid := body.get_instance_id()
	if _ball_vel_prev.has(bid):
		var v_prev: Vector3 = _ball_vel_prev[bid] as Vector3
		best_speed = maxf(best_speed, (v_prev - _prev2_lin_vel).length())
	if _ball_vel_cur.has(bid):
		var v_cur: Vector3 = _ball_vel_cur[bid] as Vector3
		best_speed = maxf(best_speed, (v_cur - my_pre).length())
	if is_inside_tree():
		var st := PhysicsServer3D.body_get_direct_state(get_rid())
		if st != null:
			for i in range(st.get_contact_count()):
				if st.get_contact_collider_id(i) == bid:
					var other_vel := st.get_contact_collider_velocity_at_position(i)
					var rel := (other_vel - my_pre).length()
					if rel > best_speed:
						best_speed = rel
					if body is RigidBody3D:
						var rb_mass := maxf(0.05, (body as RigidBody3D).mass)
						var imp_v := st.get_contact_impulse(i).length() / rb_mass
						if imp_v > best_speed:
							best_speed = imp_v
	if best_speed > 0.01:
		return best_speed
	if body is DestructiblePiece:
		var o := body as DestructiblePiece
		return maxf((my_pre - o._prev_lin_vel).length(), (my_post - o.linear_velocity).length())
	if body is RigidBody3D:
		var rb := body as RigidBody3D
		var other_post := rb.linear_velocity
		var other_pre := other_post + (my_post - my_pre) * (mass / maxf(0.05, rb.mass))
		return maxf((other_pre - my_pre).length(), (other_post - my_post).length())
	if body is AnimatableBody3D or body is StaticBody3D:
		return my_pre.length()
	return (my_post - my_pre).length()


func _on_body_entered(body: Node) -> void:
	if destroyed:
		return
	var is_projectile := body.is_in_group("projectile_ball")
	if is_projectile:
		_disturbed = true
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
		# Reference: ball impact wakes the surrounding structure (_wakeNearby(ball, 1.35))
		wake_nearby(get_tree(), (body as Node3D).global_position, 1.35)
		_handle_ball_impact(body, _estimate_impact_speed(body))
		return
	_handle_crush_impact(body, _estimate_impact_speed(body))


func _handle_ball_impact(ball: Node, rel_speed: float) -> void:
	var intensity := clampf(rel_speed / 22.0, 0.2, 1.0)
	var special := ""
	if ball.has_method("get_special_mode"):
		special = str(ball.call("get_special_mode"))
	var dmg := 1
	if ball.has_method("get_impact_damage"):
		dmg = maxi(1, int(ball.call("get_impact_damage")))
	var power_mult := clampf(float(dmg), 1.0, 2.0)

	if kind == "tntBarrel":
		if fuse_ignited:
			return
		if rel_speed >= TNT_BALL_THRESHOLD or special == "mega":
			apply_damage(max_hp, "tnt_impact")
		return

	if special == "mega":
		apply_damage(hp, "mega_break")
		return

	if is_glass_kind():
		# Any cannonball contact shatters candy glass instantly.
		apply_damage(max_hp, "shatter")
		return

	if material_class == "rubber":
		piece_impacted.emit(self, intensity)
		return

	if rel_speed >= BALL_SOLID_HIT and _chip_cooldown <= 0.0:
		var break_threshold := maxf(BALL_BREAK_MIN, BALL_BREAK_BASE / sqrt(power_mult))
		var hp_damage := 2 if (power_mult >= 1.45 and rel_speed >= 10.2) else 1
		if max_hp >= 2 and hp > hp_damage:
			hp -= hp_damage
			_chip_cooldown = CHIP_COOLDOWN
			_play_hit_punch()
			piece_impacted.emit(self, intensity)
		elif kind == "goldTarget":
			apply_damage(hp, "ball_gold")
		elif (is_wood_kind() or is_stone_kind()) and rel_speed >= break_threshold:
			apply_damage(hp, "splinter" if is_wood_kind() else "crumble")
		elif not is_wood_kind() and not is_stone_kind() and max_hp >= 2:
			apply_damage(hp, "ball_break")
		else:
			piece_impacted.emit(self, intensity)
	else:
		piece_impacted.emit(self, intensity * 0.6)


func _handle_crush_impact(body: Node, rel_speed: float) -> void:
	if kind == "tntBarrel":
		if fuse_ignited:
			return
		var other_seesaw := body is DestructiblePiece and (body as DestructiblePiece).is_seesaw
		var threshold := TNT_SEESAW_THRESHOLD if other_seesaw else TNT_CRUSH_THRESHOLD
		if rel_speed >= threshold:
			apply_damage(max_hp, "tnt_crush")
		return
	if is_glass_kind() and rel_speed >= GLASS_IMPACT_THRESHOLD:
		apply_damage(max_hp, "impact_glass")


func _play_hit_punch() -> void:
	if _visual_root == null or not is_inside_tree():
		return
	var tw := create_tween()
	tw.tween_property(_visual_root, "scale", _base_visual_scale * 0.92, 0.06)
	tw.tween_property(_visual_root, "scale", _base_visual_scale, 0.10)


func apply_damage(amount: int, reason: String = "hit") -> void:
	if destroyed or amount <= 0:
		return
	_disturbed = true
	_damage_cooldown = 0.08
	if reason == "blast":
		# Rubber pieces bounce/launch on blasts without shattering (knock-off only).
		if material_class == "rubber":
			_play_hit_punch()
			return
		# Reference _triggerExplosion: glass in range shatters; single-HP pieces break; multi-HP
		# wood/stone/gold blocks lose 1 HP but never below 1 (they get launched instead).
		if is_glass_kind() or hp <= 1:
			destroy_piece("blast")
		else:
			hp = maxi(1, hp - 1)
			_play_hit_punch()
		return
	hp -= amount
	if hp <= 0:
		destroy_piece(reason)
	else:
		_play_hit_punch()


func destroy_piece(reason: String) -> void:
	if destroyed:
		return
	destroyed = true
	_disturbed = true
	last_destroy_reason = reason
	var origin := global_position
	# Leave the simulation immediately so pieces resting on us start falling this very step.
	remove_from_group(GROUP)
	PhysicsServer3D.body_set_collision_layer(get_rid(), 0)
	PhysicsServer3D.body_set_collision_mask(get_rid(), 0)
	if _visual_root != null:
		_visual_root.visible = false
	if is_inside_tree():
		var wake_r := maxf(WAKE_RADIUS, blast_radius + 0.55) if kind == "tntBarrel" else WAKE_RADIUS
		wake_nearby(get_tree(), origin, wake_r, self)
	if kind == "tntBarrel" and not fuse_ignited:
		fuse_ignited = true
		tnt_detonated.emit(self, origin, blast_radius)
	piece_destroyed.emit(self, reason)
	queue_free()
