extends Node
## Unified Persistent GameState for EGYSMASH Mobile (Godot 4.8 + JoltPhysics).
## Manages dual economy (Gold/Gems), Hearts + regen, Cannon/Ball/Skin progression,
## Season 1 (Eye of Horus), Daily/Weekly Missions, Golden Wheel, and Kingdom City layout.

signal state_changed

const SAVE_PATH := "user://egysmash_save.json"
const MAX_HEARTS := 5
const HEART_REGEN_SEC := 900 # 15 minutes per heart
const VALID_QUALITY_PROFILES: Array[String] = ["performance", "balanced", "quality"]

var language: String = "ar"
var muted: bool = false
var quality_profile: String = "balanced"
var reduce_motion: bool = false
var current_level: int = 1
var highest_unlocked_level: int = 1
var gold: int = 2500
var gems: int = 45
var hearts: int = MAX_HEARTS
var next_heart_unix: int = 0
var level_stars: Dictionary = {} # level_id_str -> 1..3
var completed_runs: Dictionary = {} # run_id -> true (duplicate reward guard)

var cannon_upgrades: Dictionary = {
	"power": 1,
	"sight": 1,
	"charge": 1,
}

var equipped_ball: String = "royal_blue"
var owned_balls: Array = ["royal_blue"]
var equipped_cannon: String = "cannon_royal_gold"
var owned_cannons: Array = ["cannon_royal_gold"]
var equipped_skin: String = "pharaoh_default"
var owned_skins: Array = ["pharaoh_default"]

var season_xp: int = 120
var claimed_season_tiers: Array = []
var total_targets_smashed: int = 0
var total_levels_won: int = 0
var claimed_missions: Array = []
var last_wheel_day: String = ""

var city_state: Dictionary = {
	"unlockedZones": ["core_plaza"],
	"visualStyle": "sandstone_classic",
	"timeOfDay": "day",
	"playerPos": {"x": 0.0, "z": 5.5, "yaw": PI},
	"buildings": [],
}


func _ready() -> void:
	load_state()
	tick_heart_regen()


func _process(_delta: float) -> void:
	if hearts < MAX_HEARTS and next_heart_unix > 0:
		if int(Time.get_unix_time_from_system()) >= next_heart_unix:
			tick_heart_regen()


func to_save_dict() -> Dictionary:
	return {
		"version": 3,
		"language": language,
		"muted": muted,
		"quality_profile": quality_profile,
		"reduce_motion": reduce_motion,
		"current_level": current_level,
		"highest_unlocked_level": highest_unlocked_level,
		"gold": gold,
		"gems": gems,
		"hearts": hearts,
		"next_heart_unix": next_heart_unix,
		"level_stars": level_stars,
		"cannon_upgrades": cannon_upgrades,
		"equipped_ball": equipped_ball,
		"owned_balls": owned_balls,
		"equipped_cannon": equipped_cannon,
		"owned_cannons": owned_cannons,
		"equipped_skin": equipped_skin,
		"owned_skins": owned_skins,
		"season_xp": season_xp,
		"claimed_season_tiers": claimed_season_tiers,
		"total_targets_smashed": total_targets_smashed,
		"total_levels_won": total_levels_won,
		"claimed_missions": claimed_missions,
		"last_wheel_day": last_wheel_day,
		"city_state": city_state,
	}


func from_save_dict(d: Dictionary) -> void:
	language = str(d.get("language", language))
	muted = bool(d.get("muted", muted))
	var loaded_quality: String = str(d.get("quality_profile", "balanced")).strip_edges().to_lower()
	quality_profile = loaded_quality if VALID_QUALITY_PROFILES.has(loaded_quality) else "balanced"
	reduce_motion = bool(d.get("reduce_motion", false))
	current_level = maxi(1, int(d.get("current_level", current_level)))
	highest_unlocked_level = maxi(current_level, int(d.get("highest_unlocked_level", highest_unlocked_level)))
	gold = maxi(0, int(d.get("gold", gold)))
	gems = maxi(0, int(d.get("gems", gems)))
	hearts = clampi(int(d.get("hearts", hearts)), 0, MAX_HEARTS)
	next_heart_unix = maxi(0, int(d.get("next_heart_unix", next_heart_unix)))
	if typeof(d.get("level_stars", null)) == TYPE_DICTIONARY:
		level_stars = d["level_stars"]
	if typeof(d.get("cannon_upgrades", null)) == TYPE_DICTIONARY:
		var up: Dictionary = d["cannon_upgrades"]
		for k in cannon_upgrades.keys():
			cannon_upgrades[k] = clampi(int(up.get(k, cannon_upgrades[k])), 1, 10)
	equipped_ball = str(d.get("equipped_ball", equipped_ball))
	if typeof(d.get("owned_balls", null)) == TYPE_ARRAY:
		owned_balls = d["owned_balls"]
	equipped_cannon = str(d.get("equipped_cannon", equipped_cannon))
	if typeof(d.get("owned_cannons", null)) == TYPE_ARRAY:
		owned_cannons = d["owned_cannons"]
	equipped_skin = str(d.get("equipped_skin", equipped_skin))
	if typeof(d.get("owned_skins", null)) == TYPE_ARRAY:
		owned_skins = d["owned_skins"]
	season_xp = maxi(0, int(d.get("season_xp", season_xp)))
	if typeof(d.get("claimed_season_tiers", null)) == TYPE_ARRAY:
		claimed_season_tiers = d["claimed_season_tiers"]
	total_targets_smashed = maxi(0, int(d.get("total_targets_smashed", total_targets_smashed)))
	total_levels_won = maxi(0, int(d.get("total_levels_won", total_levels_won)))
	if typeof(d.get("claimed_missions", null)) == TYPE_ARRAY:
		claimed_missions = d["claimed_missions"]
	last_wheel_day = str(d.get("last_wheel_day", last_wheel_day))
	if typeof(d.get("city_state", null)) == TYPE_DICTIONARY:
		city_state = d["city_state"]
	state_changed.emit()


func save_state() -> void:
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(to_save_dict(), "\t"))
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
	from_save_dict(parsed as Dictionary)


func set_language(lang: String) -> void:
	language = "en" if lang == "en" else "ar"
	save_state()
	state_changed.emit()


func toggle_muted() -> bool:
	muted = not muted
	save_state()
	state_changed.emit()
	return muted


func set_quality_profile(profile: String) -> void:
	var normalized: String = profile.strip_edges().to_lower()
	if not VALID_QUALITY_PROFILES.has(normalized):
		return
	if quality_profile == normalized:
		return
	quality_profile = normalized
	save_state()
	state_changed.emit()


func get_quality_profile() -> String:
	return quality_profile


func set_reduce_motion(enabled: bool) -> void:
	if reduce_motion == enabled:
		return
	reduce_motion = enabled
	save_state()
	state_changed.emit()


func get_reduce_motion() -> bool:
	return reduce_motion


func add_currency(currency: String, amount: int) -> void:
	if amount <= 0:
		return
	if currency in ["gems", "diamonds"]:
		gems += amount
	else:
		gold += amount
	save_state()
	state_changed.emit()


func can_afford(currency: String, amount: int) -> bool:
	if amount <= 0:
		return true
	if currency in ["gems", "diamonds"]:
		return gems >= amount
	return gold >= amount


func spend_currency(currency: String, amount: int) -> bool:
	if amount <= 0:
		return true
	if not can_afford(currency, amount):
		return false
	if currency in ["gems", "diamonds"]:
		gems -= amount
	else:
		gold -= amount
	save_state()
	state_changed.emit()
	return true


func tick_heart_regen() -> void:
	if hearts >= MAX_HEARTS:
		next_heart_unix = 0
		return
	var now := int(Time.get_unix_time_from_system())
	if next_heart_unix <= 0:
		next_heart_unix = now + HEART_REGEN_SEC
		return
	var changed := false
	while hearts < MAX_HEARTS and now >= next_heart_unix:
		hearts += 1
		changed = true
		if hearts < MAX_HEARTS:
			next_heart_unix += HEART_REGEN_SEC
		else:
			next_heart_unix = 0
	if changed:
		save_state()
		state_changed.emit()


func get_heart_regen_remaining_sec() -> int:
	if hearts >= MAX_HEARTS or next_heart_unix <= 0:
		return 0
	return maxi(0, next_heart_unix - int(Time.get_unix_time_from_system()))


func consume_heart() -> bool:
	tick_heart_regen()
	if hearts <= 0:
		return false
	hearts -= 1
	if hearts < MAX_HEARTS and next_heart_unix <= 0:
		next_heart_unix = int(Time.get_unix_time_from_system()) + HEART_REGEN_SEC
	save_state()
	state_changed.emit()
	return true


func refill_hearts_with_gold(cost: int = 250) -> bool:
	if hearts >= MAX_HEARTS:
		return false
	if not spend_currency("gold", cost):
		return false
	hearts = MAX_HEARTS
	next_heart_unix = 0
	save_state()
	state_changed.emit()
	return true


var _dirty_save: bool = false


func add_smashed_targets(count: int, defer_save: bool = false) -> void:
	if count <= 0:
		return
	total_targets_smashed += count
	if defer_save:
		_dirty_save = true
		return
	_dirty_save = false
	save_state()
	state_changed.emit()


func flush_pending_save() -> void:
	if not _dirty_save:
		return
	_dirty_save = false
	save_state()
	state_changed.emit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		flush_pending_save()


func _exit_tree() -> void:
	flush_pending_save()


func record_level_victory(level_id: int, run_id: String, stars: int, bonus_balls: int) -> Dictionary:
	_dirty_save = false
	if completed_runs.has(run_id):
		return {"duplicate": true, "gold_awarded": 0, "gems_awarded": 0, "xp_awarded": 0}
	completed_runs[run_id] = true
	var clamped_stars := clampi(stars, 1, 3)
	var key := str(level_id)
	var prev_stars := int(level_stars.get(key, 0))
	if clamped_stars > prev_stars:
		level_stars[key] = clamped_stars
	var gold_awarded := 60 + clamped_stars * 25 + maxi(0, bonus_balls) * 4
	var gems_awarded := 2 if prev_stars == 0 else 0
	var xp_awarded := 45 + clamped_stars * 15
	gold += gold_awarded
	gems += gems_awarded
	season_xp += xp_awarded
	total_levels_won += 1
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
		"xp_awarded": xp_awarded,
	}


func get_upgrade_cost(stat: String) -> int:
	var lv := int(cannon_upgrades.get(stat, 1))
	return int(round(180.0 * pow(1.55, float(lv - 1))))


func upgrade_cannon(stat: String) -> Dictionary:
	if not cannon_upgrades.has(stat):
		return {"ok": false, "reason": "invalid_stat"}
	var lv := int(cannon_upgrades[stat])
	if lv >= 10:
		return {"ok": false, "reason": "max_level"}
	var cost := get_upgrade_cost(stat)
	if not spend_currency("gold", cost):
		return {"ok": false, "reason": "insufficient_gold", "cost": cost}
	cannon_upgrades[stat] = lv + 1
	save_state()
	state_changed.emit()
	return {"ok": true, "stat": stat, "new_level": lv + 1, "cost": cost}


func buy_or_equip_ball(ball_id: String, cost: int, currency: String = "gold") -> Dictionary:
	if owned_balls.has(ball_id):
		equipped_ball = ball_id
		save_state()
		state_changed.emit()
		return {"ok": true, "action": "equipped"}
	if not spend_currency(currency, cost):
		return {"ok": false, "reason": "insufficient_funds"}
	owned_balls.append(ball_id)
	equipped_ball = ball_id
	save_state()
	state_changed.emit()
	return {"ok": true, "action": "purchased"}


func buy_or_equip_skin(skin_id: String, cost: int, currency: String = "gems") -> Dictionary:
	if owned_skins.has(skin_id):
		equipped_skin = skin_id
		save_state()
		state_changed.emit()
		return {"ok": true, "action": "equipped"}
	if not spend_currency(currency, cost):
		return {"ok": false, "reason": "insufficient_funds"}
	owned_skins.append(skin_id)
	equipped_skin = skin_id
	save_state()
	state_changed.emit()
	return {"ok": true, "action": "purchased"}


func claim_season_tier(tier_id: String, required_xp: int, reward: Dictionary) -> Dictionary:
	if claimed_season_tiers.has(tier_id):
		return {"ok": false, "reason": "already_claimed"}
	if season_xp < required_xp:
		return {"ok": false, "reason": "insufficient_xp"}
	claimed_season_tiers.append(tier_id)
	var r_type := str(reward.get("type", "gold"))
	var r_val: Variant = reward.get("value", 0)
	if r_type == "gold":
		gold += int(r_val)
	elif r_type == "gems":
		gems += int(r_val)
	elif r_type == "ball":
		var bid := str(r_val)
		if not owned_balls.has(bid):
			owned_balls.append(bid)
	elif r_type == "skin":
		var sid := str(r_val)
		if not owned_skins.has(sid):
			owned_skins.append(sid)
	save_state()
	state_changed.emit()
	return {"ok": true, "reward": reward}


func claim_mission(mission_id: String, reward_gold: int, reward_gems: int = 0) -> bool:
	if claimed_missions.has(mission_id):
		return false
	claimed_missions.append(mission_id)
	gold += maxi(0, reward_gold)
	gems += maxi(0, reward_gems)
	save_state()
	state_changed.emit()
	return true


func can_spin_daily_wheel() -> bool:
	var today := Time.get_date_string_from_system()
	return last_wheel_day != today


func record_wheel_spin(reward_type: String, amount: int) -> Dictionary:
	var today := Time.get_date_string_from_system()
	if last_wheel_day == today:
		return {"ok": false, "reason": "already_spun_today"}
	last_wheel_day = today
	if reward_type == "gems":
		gems += amount
	elif reward_type == "hearts":
		hearts = MAX_HEARTS
		next_heart_unix = 0
	else:
		gold += amount
	save_state()
	state_changed.emit()
	return {"ok": true, "type": reward_type, "amount": amount}


func update_city_state(new_city: Dictionary) -> void:
	city_state = new_city.duplicate(true)
	save_state()
	state_changed.emit()


func get_launch_speed() -> float:
	var power_lv := int(cannon_upgrades.get("power", 1))
	return 28.5 + float(power_lv - 1) * 1.15


func get_trajectory_dots() -> int:
	var sight_lv := int(cannon_upgrades.get("sight", 1))
	return clampi(10 + (sight_lv - 1) * 2, 10, 16)


func get_fire_cooldown() -> float:
	var charge_lv := int(cannon_upgrades.get("charge", 1))
	return maxf(0.09, 0.18 - float(charge_lv - 1) * 0.012)


func get_ball_physics_profile() -> Dictionary:
	match equipped_ball:
		"solar_gold":
			return {"id": "solar_gold", "radius": 0.228, "mass": 2.75, "damage": 2, "color": Color(1.0, 0.78, 0.14)}
		"horus_amethyst":
			return {"id": "horus_amethyst", "radius": 0.220, "mass": 2.45, "damage": 2, "color": Color(0.68, 0.24, 0.96)}
		"emerald_scarab":
			return {"id": "emerald_scarab", "radius": 0.215, "mass": 2.35, "damage": 1, "color": Color(0.08, 0.80, 0.44)}
		"ruby_meteor":
			return {"id": "ruby_meteor", "radius": 0.240, "mass": 3.10, "damage": 2, "color": Color(0.95, 0.16, 0.28)}
		"star_prism":
			return {"id": "star_prism", "radius": 0.225, "mass": 2.60, "damage": 2, "color": Color(0.20, 0.86, 1.0)}
		_:
			return {"id": "royal_blue", "radius": 0.215, "mass": 2.20, "damage": 1, "color": Color(0.14, 0.54, 0.98)}
