extends Node
## Persistent player state, dual economy (Gold/Gems/Hearts), and level progression.

signal state_changed

const SAVE_PATH := "user://egysmash_save.json"
const MAX_HEARTS := 5

var language: String = "ar"
var current_level: int = 1
var highest_unlocked_level: int = 1
var gold: int = 2500
var gems: int = 45
var hearts: int = MAX_HEARTS
var level_stars: Dictionary = {} # level_id_str -> 1..3
var completed_runs: Dictionary = {} # run_id -> true (duplicate reward guard)

var cannon_upgrades: Dictionary = {
	"power": 1,
	"sight": 1,
	"charge": 1,
}


func _ready() -> void:
	load_state()


func save_state() -> void:
	var payload := {
		"version": 1,
		"language": language,
		"current_level": current_level,
		"highest_unlocked_level": highest_unlocked_level,
		"gold": gold,
		"gems": gems,
		"hearts": hearts,
		"level_stars": level_stars,
		"cannon_upgrades": cannon_upgrades,
	}
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(payload, "\t"))
		file.close()


func load_state() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	language = str(parsed.get("language", language))
	current_level = maxi(1, int(parsed.get("current_level", current_level)))
	highest_unlocked_level = maxi(current_level, int(parsed.get("highest_unlocked_level", highest_unlocked_level)))
	gold = maxi(0, int(parsed.get("gold", gold)))
	gems = maxi(0, int(parsed.get("gems", gems)))
	hearts = clampi(int(parsed.get("hearts", hearts)), 0, MAX_HEARTS)
	var saved_stars: Variant = parsed.get("level_stars", {})
	if typeof(saved_stars) == TYPE_DICTIONARY:
		level_stars = saved_stars
	var saved_up: Variant = parsed.get("cannon_upgrades", {})
	if typeof(saved_up) == TYPE_DICTIONARY:
		for k in cannon_upgrades.keys():
			cannon_upgrades[k] = maxi(1, int(saved_up.get(k, cannon_upgrades[k])))
	state_changed.emit()


func set_language(lang: String) -> void:
	language = "en" if lang == "en" else "ar"
	save_state()
	state_changed.emit()


func record_level_victory(level_id: int, run_id: String, stars: int, bonus_balls: int) -> Dictionary:
	if completed_runs.has(run_id):
		return {"duplicate": true, "gold_awarded": 0, "gems_awarded": 0}
	completed_runs[run_id] = true
	var clamped_stars := clampi(stars, 1, 3)
	var key := str(level_id)
	var prev_stars := int(level_stars.get(key, 0))
	if clamped_stars > prev_stars:
		level_stars[key] = clamped_stars
	var gold_awarded := 60 + clamped_stars * 25 + maxi(0, bonus_balls) * 4
	var gems_awarded := 2 if prev_stars == 0 else 0
	gold += gold_awarded
	gems += gems_awarded
	if level_id >= highest_unlocked_level:
		highest_unlocked_level = level_id + 1
	current_level = level_id + 1
	save_state()
	state_changed.emit()
	return {
		"duplicate": false,
		"stars": clamped_stars,
		"gold_awarded": gold_awarded,
		"gems_awarded": gems_awarded,
	}


func get_launch_speed() -> float:
	var power_lv := int(cannon_upgrades.get("power", 1))
	return 28.5 + float(power_lv - 1) * 1.1


func get_trajectory_dots() -> int:
	var sight_lv := int(cannon_upgrades.get("sight", 1))
	return clampi(10 + (sight_lv - 1) * 2, 10, 16)
