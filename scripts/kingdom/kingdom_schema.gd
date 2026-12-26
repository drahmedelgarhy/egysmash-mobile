class_name KingdomSchema
extends RefCounted
## Data schema, grid snapping, OBB/circle collision geometry, and placement
## validation rules for EGYSMASH Kingdom 3D World.

const SCHEMA_PATH := "res://data/kingdom_schema.json"
const DEFAULT_OBB_PAD := 0.25
const DEFAULT_CIRCLE_PAD := 0.15

var grid_cell: float = 0.5
var player_radius: float = 0.65
var fountain: Dictionary = {
	"id": "central_fountain",
	"x": 0.0,
	"z": 0.0,
	"radius": 2.65,
}
var visual_styles: Array = []
var land_zones: Array = []
var catalog: Dictionary = {}
var default_city: Dictionary = {}
var loaded: bool = false


func _init() -> void:
	load_schema(SCHEMA_PATH)


func load_schema(path: String = SCHEMA_PATH) -> bool:
	loaded = false
	if not FileAccess.file_exists(path):
		push_warning("KingdomSchema: missing schema file at %s" % path)
		return false
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_warning("KingdomSchema: unable to open %s" % path)
		return false
	var raw_text: String = file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(raw_text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("KingdomSchema: invalid JSON object in %s" % path)
		return false
	var root_dict: Dictionary = parsed
	grid_cell = maxf(0.1, float(root_dict.get("gridCell", 0.5)))
	player_radius = maxf(0.2, float(root_dict.get("playerRadius", 0.65)))
	if typeof(root_dict.get("fountain", null)) == TYPE_DICTIONARY:
		var f_dict: Dictionary = root_dict["fountain"]
		fountain = f_dict.duplicate(true)
	if typeof(root_dict.get("visualStyles", null)) == TYPE_ARRAY:
		var styles_arr: Array = root_dict["visualStyles"]
		visual_styles = styles_arr.duplicate(true)
	if typeof(root_dict.get("landZones", null)) == TYPE_ARRAY:
		var zones_arr: Array = root_dict["landZones"]
		land_zones = zones_arr.duplicate(true)
	if typeof(root_dict.get("catalog", null)) == TYPE_DICTIONARY:
		var cat_dict: Dictionary = root_dict["catalog"]
		catalog = cat_dict.duplicate(true)
	if typeof(root_dict.get("defaultCity", null)) == TYPE_DICTIONARY:
		var city_dict: Dictionary = root_dict["defaultCity"]
		default_city = city_dict.duplicate(true)
	loaded = true
	return true


func get_catalog_count() -> int:
	return catalog.size()


func get_spec(type_id: String) -> Dictionary:
	var entry: Variant = catalog.get(type_id, null)
	if typeof(entry) == TYPE_DICTIONARY:
		var d: Dictionary = entry
		return d
	return {}


func get_zones() -> Array:
	return land_zones.duplicate(true)


func get_zone(zone_id: String) -> Dictionary:
	for item: Variant in land_zones:
		if typeof(item) == TYPE_DICTIONARY:
			var z: Dictionary = item
			if str(z.get("id", "")) == zone_id:
				return z
	return {}


func get_visual_styles() -> Array:
	return visual_styles.duplicate(true)


func get_visual_style(style_id: String) -> Dictionary:
	for item: Variant in visual_styles:
		if typeof(item) == TYPE_DICTIONARY:
			var s: Dictionary = item
			if str(s.get("id", "")) == style_id:
				return s
	return {}


func get_default_city() -> Dictionary:
	return default_city.duplicate(true)


func get_buildable_types() -> Array[String]:
	var order: Array[String] = [
		"sandstone_road",
		"royal_carpet_road",
		"nile_villa",
		"grand_bazaar",
		"market_stall",
		"festival_pavilion",
		"lotus_garden",
		"palm_oasis",
		"sandstone_arch",
		"royal_manor",
		"golden_obelisk",
		"crystal_fountain",
		"sphinx_monument",
	]
	var result: Array[String] = []
	for tid: String in order:
		var spec: Dictionary = get_spec(tid)
		if not spec.is_empty() and bool(spec.get("buildable", false)):
			result.append(tid)
	for key_var: Variant in catalog.keys():
		var key_str: String = str(key_var)
		if result.has(key_str):
			continue
		var extra_spec: Dictionary = get_spec(key_str)
		if bool(extra_spec.get("buildable", false)):
			result.append(key_str)
	return result


func get_buildable_types_by_category(category: String = "all") -> Array[String]:
	var all_types: Array[String] = get_buildable_types()
	if category.is_empty() or category == "all":
		return all_types
	var out: Array[String] = []
	for tid: String in all_types:
		var spec: Dictionary = get_spec(tid)
		if str(spec.get("category", "")) == category:
			out.append(tid)
	return out


func get_footprint(type_id: String) -> Vector2:
	var spec: Dictionary = get_spec(type_id)
	var fp_var: Variant = spec.get("footprint", null)
	if typeof(fp_var) == TYPE_DICTIONARY:
		var fp: Dictionary = fp_var
		return Vector2(float(fp.get("w", 2.5)), float(fp.get("d", 2.5)))
	return Vector2(2.5, 2.5)


func get_build_cost(type_id: String) -> Dictionary:
	var spec: Dictionary = get_spec(type_id)
	return {
		"currency": str(spec.get("costCurrency", "coins")),
		"cost": maxi(0, int(spec.get("cost", 0))),
	}


func get_upgrade_cost(type_id: String, current_level: int) -> int:
	var spec: Dictionary = get_spec(type_id)
	if spec.is_empty():
		return 0
	var max_lv: int = maxi(1, int(spec.get("maxLevel", 1)))
	if current_level >= max_lv:
		return 0
	var base_cost: float = float(spec.get("upgradeBaseCost", 0))
	if base_cost <= 0.0:
		return 0
	var step_mult: float = float(spec.get("upgradeStepMult", 1.5))
	var exp_idx: float = float(maxi(0, current_level - 1))
	return int(round(base_cost * pow(step_mult, exp_idx)))


func snap_to_grid(pos: Vector2) -> Vector2:
	var cell: float = maxf(0.05, grid_cell)
	return Vector2(
		roundf(pos.x / cell) * cell,
		roundf(pos.y / cell) * cell
	)


func make_obb(x: float, z: float, rot_rad: float, w: float, d: float) -> Dictionary:
	return {
		"x": x,
		"z": z,
		"hw": w * 0.5,
		"hd": d * 0.5,
		"rot": rot_rad,
	}


func _normalize_obb(raw: Dictionary) -> Dictionary:
	var ox: float = float(raw.get("x", raw.get("cx", 0.0)))
	var oz: float = float(raw.get("z", raw.get("cz", 0.0)))
	var hw: float = 0.0
	var hd: float = 0.0
	if raw.has("hw"):
		hw = float(raw.get("hw", 0.0))
	else:
		hw = float(raw.get("w", raw.get("width", 1.0))) * 0.5
	if raw.has("hd"):
		hd = float(raw.get("hd", 0.0))
	else:
		hd = float(raw.get("d", raw.get("depth", 1.0))) * 0.5
	var rot: float = float(raw.get("rot", raw.get("rotation", 0.0)))
	return {
		"x": ox,
		"z": oz,
		"hw": maxf(0.0, hw),
		"hd": maxf(0.0, hd),
		"rot": rot,
	}


func get_obb_corners(obb_raw: Dictionary) -> Array[Vector2]:
	var obb: Dictionary = _normalize_obb(obb_raw)
	var ox: float = float(obb["x"])
	var oz: float = float(obb["z"])
	var hw: float = float(obb["hw"])
	var hd: float = float(obb["hd"])
	var rot: float = float(obb["rot"])
	var c: float = cos(rot)
	var s: float = sin(rot)
	# Godot +Y rotation: local +X -> (cos, -sin), local +Z -> (sin, cos)
	var ax := Vector2(c, -s)
	var az := Vector2(s, c)
	var center := Vector2(ox, oz)
	return [
		center + ax * hw + az * hd,
		center - ax * hw + az * hd,
		center - ax * hw - az * hd,
		center + ax * hw - az * hd,
	]


func obb_overlaps_obb(a_raw: Dictionary, b_raw: Dictionary, pad: float = DEFAULT_OBB_PAD) -> bool:
	var a: Dictionary = _normalize_obb(a_raw)
	var b: Dictionary = _normalize_obb(b_raw)
	var ahw: float = float(a["hw"])
	var ahd: float = float(a["hd"])
	var arot: float = float(a["rot"])
	var bhw: float = float(b["hw"])
	var bhd: float = float(b["hd"])
	var brot: float = float(b["rot"])

	var ax := Vector2(cos(arot), -sin(arot))
	var az := Vector2(sin(arot), cos(arot))
	var bx := Vector2(cos(brot), -sin(brot))
	var bz := Vector2(sin(brot), cos(brot))
	var diff := Vector2(float(b["x"]) - float(a["x"]), float(b["z"]) - float(a["z"]))

	var axes: Array[Vector2] = [ax, az, bx, bz]
	for axis: Vector2 in axes:
		var dist: float = absf(diff.dot(axis))
		var proj_a: float = ahw * absf(ax.dot(axis)) + ahd * absf(az.dot(axis))
		var proj_b: float = bhw * absf(bx.dot(axis)) + bhd * absf(bz.dot(axis))
		if dist >= proj_a + proj_b + pad:
			return false
	return true


func circle_overlaps_obb(cx: float, cz: float, r: float, obb_raw: Dictionary, pad: float = DEFAULT_CIRCLE_PAD) -> bool:
	var obb: Dictionary = _normalize_obb(obb_raw)
	var dx: float = cx - float(obb["x"])
	var dz: float = cz - float(obb["z"])
	var rot: float = float(obb["rot"])
	var c: float = cos(rot)
	var s: float = sin(rot)
	# Project into OBB local space using dot with ax=(cos,-sin) and az=(sin,cos)
	var lx: float = dx * c - dz * s
	var lz: float = dx * s + dz * c
	var hw: float = float(obb["hw"])
	var hd: float = float(obb["hd"])
	var clamped_x: float = clampf(lx, -hw, hw)
	var clamped_z: float = clampf(lz, -hd, hd)
	var ex: float = lx - clamped_x
	var ez: float = lz - clamped_z
	var rad: float = maxf(0.0, r + pad)
	return (ex * ex + ez * ez) < (rad * rad)


func resolve_circle_against_obb(cx: float, cz: float, r: float, obb_raw: Dictionary, pad: float = 0.0) -> Vector2:
	var obb: Dictionary = _normalize_obb(obb_raw)
	var ox: float = float(obb["x"])
	var oz: float = float(obb["z"])
	var hw: float = float(obb["hw"])
	var hd: float = float(obb["hd"])
	var rot: float = float(obb["rot"])
	var c: float = cos(rot)
	var s: float = sin(rot)
	var dx: float = cx - ox
	var dz: float = cz - oz
	var lx: float = dx * c - dz * s
	var lz: float = dx * s + dz * c
	var clamped_x: float = clampf(lx, -hw, hw)
	var clamped_z: float = clampf(lz, -hd, hd)
	var ex: float = lx - clamped_x
	var ez: float = lz - clamped_z
	var rad: float = maxf(0.05, r + pad)
	var dist_sq: float = ex * ex + ez * ez
	if dist_sq >= rad * rad:
		return Vector2(cx, cz)
	var new_lx: float = lx
	var new_lz: float = lz
	if dist_sq > 0.00001:
		var dist: float = sqrt(dist_sq)
		var push: float = rad - dist
		new_lx += (ex / dist) * push
		new_lz += (ez / dist) * push
	else:
		# Inside box: push out along nearest face
		var pen_x: float = hw - absf(lx)
		var pen_z: float = hd - absf(lz)
		if pen_x < pen_z:
			new_lx = (hw + rad) if lx >= 0.0 else -(hw + rad)
		else:
			new_lz = (hd + rad) if lz >= 0.0 else -(hd + rad)
	# Convert back to world XZ
	var wx: float = ox + new_lx * c + new_lz * s
	var wz: float = oz - new_lx * s + new_lz * c
	return Vector2(wx, wz)


func is_point_in_unlocked_zones(px: float, pz: float, unlocked_zones: Array) -> bool:
	const EPS := 0.001
	for item: Variant in land_zones:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var z: Dictionary = item
		var zid: String = str(z.get("id", ""))
		if not unlocked_zones.has(zid):
			continue
		var min_x: float = float(z.get("minX", 0.0)) - EPS
		var max_x: float = float(z.get("maxX", 0.0)) + EPS
		var min_z: float = float(z.get("minZ", 0.0)) - EPS
		var max_z: float = float(z.get("maxZ", 0.0)) + EPS
		if px >= min_x and px <= max_x and pz >= min_z and pz <= max_z:
			return true
	return false


func get_unlocked_bounds(unlocked_zones: Array) -> Rect2:
	var found: bool = false
	var min_x: float = -17.5
	var max_x: float = 13.5
	var min_z: float = -17.5
	var max_z: float = 17.5
	for item: Variant in land_zones:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var z: Dictionary = item
		if not unlocked_zones.has(str(z.get("id", ""))):
			continue
		var zminx: float = float(z.get("minX", 0.0))
		var zmaxx: float = float(z.get("maxX", 0.0))
		var zminz: float = float(z.get("minZ", 0.0))
		var zmaxz: float = float(z.get("maxZ", 0.0))
		if not found:
			min_x = zminx
			max_x = zmaxx
			min_z = zminz
			max_z = zmaxz
			found = true
		else:
			min_x = minf(min_x, zminx)
			max_x = maxf(max_x, zmaxx)
			min_z = minf(min_z, zminz)
			max_z = maxf(max_z, zmaxz)
	return Rect2(min_x, min_z, max_x - min_x, max_z - min_z)


func validate_placement(
	type_id: String,
	x: float,
	z: float,
	rot_rad: float,
	existing_buildings: Array,
	unlocked_zones: Array,
	ignore_id: String = ""
) -> Dictionary:
	var spec: Dictionary = get_spec(type_id)
	if spec.is_empty():
		return {"valid": false, "reason": "invalid_type"}

	# Max count enforcement
	var max_count: int = int(spec.get("maxCount", 99))
	var current_count: int = 0
	for b_var: Variant in existing_buildings:
		if typeof(b_var) != TYPE_DICTIONARY:
			continue
		var b: Dictionary = b_var
		if not ignore_id.is_empty() and str(b.get("id", "")) == ignore_id:
			continue
		if str(b.get("type", "")) == type_id:
			current_count += 1
	if current_count >= max_count:
		return {"valid": false, "reason": "max_count"}

	var fp: Vector2 = get_footprint(type_id)
	var cand_obb: Dictionary = make_obb(x, z, rot_rad, fp.x, fp.y)

	# Zone containment: center, 4 corners, and 4 edge midpoints
	if not is_point_in_unlocked_zones(x, z, unlocked_zones):
		return {"valid": false, "reason": "outside_unlocked_zone"}
	var corners: Array[Vector2] = get_obb_corners(cand_obb)
	for i: int in range(corners.size()):
		var pt: Vector2 = corners[i]
		if not is_point_in_unlocked_zones(pt.x, pt.y, unlocked_zones):
			return {"valid": false, "reason": "outside_unlocked_zone"}
		var next_pt: Vector2 = corners[(i + 1) % corners.size()]
		var mid: Vector2 = (pt + next_pt) * 0.5
		if not is_point_in_unlocked_zones(mid.x, mid.y, unlocked_zones):
			return {"valid": false, "reason": "outside_unlocked_zone"}

	# Central fountain clearance
	var fx: float = float(fountain.get("x", 0.0))
	var fz: float = float(fountain.get("z", 0.0))
	var fr: float = float(fountain.get("radius", 2.65))
	if circle_overlaps_obb(fx, fz, fr, cand_obb, DEFAULT_CIRCLE_PAD):
		return {"valid": false, "reason": "fountain_overlap"}

	# Overlap against existing non-walkable buildings
	var cand_walkable: bool = bool(spec.get("walkable", false))
	if not cand_walkable:
		for b_var: Variant in existing_buildings:
			if typeof(b_var) != TYPE_DICTIONARY:
				continue
			var b: Dictionary = b_var
			var bid: String = str(b.get("id", ""))
			if not ignore_id.is_empty() and bid == ignore_id:
				continue
			var b_type: String = str(b.get("type", ""))
			var b_spec: Dictionary = get_spec(b_type)
			if bool(b_spec.get("walkable", false)):
				continue
			var b_fp: Vector2 = get_footprint(b_type)
			var b_obb: Dictionary = make_obb(
				float(b.get("x", 0.0)),
				float(b.get("z", 0.0)),
				float(b.get("rotation", 0.0)),
				b_fp.x,
				b_fp.y
			)
			if obb_overlaps_obb(cand_obb, b_obb, DEFAULT_OBB_PAD):
				return {"valid": false, "reason": "building_overlap"}
	else:
		# Avoid stacking two identical road tiles on the exact same snapped cell
		for b_var: Variant in existing_buildings:
			if typeof(b_var) != TYPE_DICTIONARY:
				continue
			var b: Dictionary = b_var
			var bid: String = str(b.get("id", ""))
			if not ignore_id.is_empty() and bid == ignore_id:
				continue
			var b_type: String = str(b.get("type", ""))
			var b_spec: Dictionary = get_spec(b_type)
			if not bool(b_spec.get("walkable", false)):
				continue
			var dx: float = absf(float(b.get("x", 0.0)) - x)
			var dz: float = absf(float(b.get("z", 0.0)) - z)
			if dx < 0.75 and dz < 0.75:
				return {"valid": false, "reason": "road_overlap"}

	return {"valid": true, "reason": "ok"}
