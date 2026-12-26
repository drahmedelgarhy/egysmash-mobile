class_name LevelLoader
extends RefCounted
## Loads the 24 handcrafted balanced levels from res://data/levels_handcrafted.json
## and deterministically synthesizes levels 25+ with unique piece IDs.

const LEVELS_PATH := "res://data/levels_handcrafted.json"

static var _cache: Array = []


static func _ensure_loaded() -> void:
	if not _cache.is_empty():
		return
	var file := FileAccess.open(LEVELS_PATH, FileAccess.READ)
	if file == null:
		push_error("LevelLoader: missing %s" % LEVELS_PATH)
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if typeof(parsed) == TYPE_ARRAY:
		_cache = parsed


static func get_handcrafted_count() -> int:
	_ensure_loaded()
	return _cache.size()


static func get_level(level_id: int) -> Dictionary:
	_ensure_loaded()
	var lid := maxi(1, level_id)
	if lid <= _cache.size():
		return (_cache[lid - 1] as Dictionary).duplicate(true)

	# Deterministic procedural scaling for levels 25+ based on audited archetypes (Lv 11..24)
	var template_idx := 10 + ((lid - 25) % 14)
	var base: Dictionary = (_cache[template_idx] as Dictionary).duplicate(true)
	base["id"] = lid
	base["tutorial"] = false
	base["unlockItem"] = null
	var envs := ["oasis", "lagoon", "beach", "waterfall", "alpine"]
	base["env"] = envs[(lid - 1) % envs.size()]

	# Tighten ammo slightly at higher tiers while keeping guaranteed solvability
	var base_balls := int(base.get("balls", 20))
	var reduction := mini(4, int((lid - 25) / 35))
	base["balls"] = maxi(12, base_balls - reduction)

	# Re-stamp unique piece IDs for the procedural level
	var pieces: Array = base.get("pieces", [])
	for i in range(pieces.size()):
		var p: Dictionary = pieces[i]
		p["id"] = "lv%d_p%d" % [lid, i]
	return base
