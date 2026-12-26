class_name KingdomCamera
extends RefCounted
## 3-Mode Camera Controller & Geometry Solver for EGYSMASH Kingdom 3D World.
## Modes: "explore", "inspect", "build".

const MODE_EXPLORE := "explore"
const MODE_INSPECT := "inspect"
const MODE_BUILD := "build"

# Explore mode presets (straight-north elevated 3rd-person/isometric overview matching reference)
const EXPLORE_DEFAULT_DIST := 18.2
const EXPLORE_MIN_DIST := 7.5
const EXPLORE_MAX_DIST := 26.0
const EXPLORE_ZOOM_PRESETS: Array[float] = [12.5, 18.2, 23.5]
const EXPLORE_PITCH_PRESETS: Array[float] = [0.36, 0.44, 0.62]
const EXPLORE_DEFAULT_PITCH := 0.44
const EXPLORE_MIN_PITCH := 0.18
const EXPLORE_MAX_PITCH := 1.05
const EXPLORE_DEFAULT_YAW := PI
const EXPLORE_LOOK_HEIGHT := 1.55
const EXPLORE_FORWARD_LEAD := 5.6

# Build mode presets (steeper straight-north tactical plaza overview)
const BUILD_DEFAULT_DIST := 18.5
const BUILD_MIN_DIST := 11.0
const BUILD_MAX_DIST := 30.0
const BUILD_DEFAULT_PITCH := 0.66
const BUILD_MIN_PITCH := 0.42
const BUILD_MAX_PITCH := 1.18
const BUILD_LOOK_HEIGHT := 0.90

# Inspect mode defaults
const INSPECT_DEFAULT_PITCH := 0.36
const INSPECT_MIN_PITCH := 0.16
const INSPECT_MAX_PITCH := 0.96

const TYPE_HEIGHTS := {
	"royal_palace": 6.82,
	"golden_obelisk": 5.89,
	"festival_pavilion": 5.62,
	"gem_temple": 5.10,
	"cannon_workshop": 4.64,
	"grand_bazaar": 4.38,
	"royal_manor": 4.33,
	"hero_academy": 4.32,
	"sandstone_arch": 4.30,
	"nile_villa": 3.53,
	"palm_oasis": 3.34,
	"gold_mine": 3.11,
	"sphinx_monument": 2.73,
	"market_stall": 2.41,
	"crystal_fountain": 2.34,
	"lotus_garden": 0.65,
	"sandstone_road": 0.20,
	"royal_carpet_road": 0.22,
}


func estimate_building_height(type_id: String) -> float:
	if TYPE_HEIGHTS.has(type_id):
		return float(TYPE_HEIGHTS[type_id])
	return 3.5


func get_explore_preset(idx: int) -> Dictionary:
	var n: int = EXPLORE_ZOOM_PRESETS.size()
	var i: int = posmod(idx, n)
	return {
		"index": i,
		"dist": EXPLORE_ZOOM_PRESETS[i],
		"pitch": EXPLORE_PITCH_PRESETS[i],
	}


func get_mode_defaults(mode: String) -> Dictionary:
	if mode == MODE_BUILD:
		return {
			"dist": BUILD_DEFAULT_DIST,
			"min_dist": BUILD_MIN_DIST,
			"max_dist": BUILD_MAX_DIST,
			"pitch": BUILD_DEFAULT_PITCH,
			"min_pitch": BUILD_MIN_PITCH,
			"max_pitch": BUILD_MAX_PITCH,
			"yaw": EXPLORE_DEFAULT_YAW,
		}
	return {
		"dist": EXPLORE_DEFAULT_DIST,
		"min_dist": EXPLORE_MIN_DIST,
		"max_dist": EXPLORE_MAX_DIST,
		"pitch": EXPLORE_DEFAULT_PITCH,
		"min_pitch": EXPLORE_MIN_PITCH,
		"max_pitch": EXPLORE_MAX_PITCH,
		"yaw": EXPLORE_DEFAULT_YAW,
	}


func compute_inspect_frame(building: Dictionary, spec: Dictionary) -> Dictionary:
	var bx: float = float(building.get("x", 0.0))
	var bz: float = float(building.get("z", 0.0))
	var rot: float = float(building.get("rotation", 0.0))
	var type_id: String = str(building.get("type", spec.get("type", "")))

	var fp_w: float = 3.0
	var fp_d: float = 3.0
	var fp_var: Variant = spec.get("footprint", null)
	if typeof(fp_var) == TYPE_DICTIONARY:
		var fp: Dictionary = fp_var
		fp_w = maxf(1.2, float(fp.get("w", 3.0)))
		fp_d = maxf(1.2, float(fp.get("d", 3.0)))

	var height: float = estimate_building_height(type_id)
	var span: float = maxf(fp_w, fp_d)
	var radius: float = maxf(span * 0.54, height * 0.44)
	var focus_y: float = clampf(height * 0.44, 0.75, 2.85)
	var focus := Vector3(bx, focus_y, bz)

	var dist: float = clampf(radius * 2.55 + 2.6, 6.8, 15.2)
	var min_dist: float = clampf(radius * 1.55 + 1.6, 4.4, 9.8)
	var max_dist: float = clampf(dist + 8.5, 14.0, 27.0)
	var pitch: float = 0.56 if height < 1.2 else INSPECT_DEFAULT_PITCH
	# Buildings face local +Z; placing yaw at rot + PI + 0.26 puts camera at front 3/4 hero angle
	var yaw: float = rot + PI + 0.26

	return {
		"focus": focus,
		"dist": dist,
		"min_dist": min_dist,
		"max_dist": max_dist,
		"pitch": pitch,
		"min_pitch": INSPECT_MIN_PITCH,
		"max_pitch": INSPECT_MAX_PITCH,
		"yaw": yaw,
	}


func clamp_for_mode(
	mode: String,
	dist: float,
	pitch: float,
	inspect_bounds: Dictionary = {}
) -> Dictionary:
	var min_d: float = EXPLORE_MIN_DIST
	var max_d: float = EXPLORE_MAX_DIST
	var min_p: float = EXPLORE_MIN_PITCH
	var max_p: float = EXPLORE_MAX_PITCH

	if mode == MODE_BUILD:
		min_d = BUILD_MIN_DIST
		max_d = BUILD_MAX_DIST
		min_p = BUILD_MIN_PITCH
		max_p = BUILD_MAX_PITCH
	elif mode == MODE_INSPECT:
		min_d = float(inspect_bounds.get("min_dist", 4.6))
		max_d = float(inspect_bounds.get("max_dist", 24.0))
		min_p = float(inspect_bounds.get("min_pitch", INSPECT_MIN_PITCH))
		max_p = float(inspect_bounds.get("max_pitch", INSPECT_MAX_PITCH))

	return {
		"dist": clampf(dist, min_d, max_d),
		"pitch": clampf(pitch, min_p, max_p),
		"min_dist": min_d,
		"max_dist": max_d,
		"min_pitch": min_p,
		"max_pitch": max_p,
	}


func get_forward_xz(yaw: float) -> Vector3:
	return Vector3(sin(yaw), 0.0, cos(yaw))


func compute_explore_focus(player_pos: Vector3, view_yaw: float) -> Vector3:
	var lead: Vector3 = get_forward_xz(view_yaw) * EXPLORE_FORWARD_LEAD
	return Vector3(player_pos.x + lead.x, player_pos.y + EXPLORE_LOOK_HEIGHT, player_pos.z + lead.z)


func compute_camera_position(focus: Vector3, yaw: float, pitch: float, dist: float) -> Vector3:
	var cp: float = cos(pitch)
	var sp: float = sin(pitch)
	var offset := Vector3(-sin(yaw) * cp, sp, -cos(yaw) * cp) * dist
	var pos: Vector3 = focus + offset
	pos.y = maxf(pos.y, 1.15)
	return pos


func compute_collision_safe_dist(
	look_target: Vector3,
	yaw: float,
	pitch: float,
	desired_dist: float,
	buildings: Array,
	spec_fn: Callable,
	ignore_id: String = "",
	min_safe_dist: float = 4.2
) -> float:
	var safe_dist: float = maxf(min_safe_dist, desired_dist)
	var cp: float = cos(pitch)
	var sp: float = sin(pitch)
	var ray_dir := Vector3(-sin(yaw) * cp, sp, -cos(yaw) * cp).normalized()
	const CAM_MARGIN := 0.65
	const STEPS := 24

	for b_var: Variant in buildings:
		if typeof(b_var) != TYPE_DICTIONARY:
			continue
		var b: Dictionary = b_var
		var bid: String = str(b.get("id", ""))
		if not ignore_id.is_empty() and bid == ignore_id:
			continue
		var b_type: String = str(b.get("type", ""))
		var spec_var: Variant = spec_fn.call(b_type) if spec_fn.is_valid() else {}
		if typeof(spec_var) != TYPE_DICTIONARY:
			continue
		var spec: Dictionary = spec_var
		if bool(spec.get("walkable", false)):
			continue

		var bx: float = float(b.get("x", 0.0))
		var bz: float = float(b.get("z", 0.0))
		var rot: float = float(b.get("rotation", 0.0))
		var fp_var: Variant = spec.get("footprint", null)
		var hw: float = 1.6
		var hd: float = 1.6
		if typeof(fp_var) == TYPE_DICTIONARY:
			var fp: Dictionary = fp_var
			hw = float(fp.get("w", 3.2)) * 0.5 + CAM_MARGIN
			hd = float(fp.get("d", 3.2)) * 0.5 + CAM_MARGIN
		var b_height: float = estimate_building_height(b_type) + 0.35

		var c: float = cos(rot)
		var s: float = sin(rot)
		for step_i: int in range(1, STEPS + 1):
			var d: float = (float(step_i) / float(STEPS)) * safe_dist
			if d < 1.2:
				continue
			var pt: Vector3 = look_target + ray_dir * d
			if pt.y > b_height or pt.y < 0.0:
				continue
			var dx: float = pt.x - bx
			var dz: float = pt.z - bz
			var lx: float = dx * c - dz * s
			var lz: float = dx * s + dz * c
			if absf(lx) <= hw and absf(lz) <= hd:
				safe_dist = minf(safe_dist, maxf(min_safe_dist, d - 0.55))
				break

	return maxf(min_safe_dist, safe_dist)
