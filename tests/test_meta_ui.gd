extends SceneTree
## Automated Headless Verification Suite for EGYSMASH Phase 3B Meta UI & AppShell.

var _passed: int = 0
var _failed: int = 0


func _assert(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("PASS: %s" % label)
	else:
		_failed += 1
		printerr("FAIL: %s" % label)


func _initialize() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	print("=== EGYSMASH PHASE 3B META & UI VERIFICATION SUITE ===")

	# Ensure clean save state for deterministic test run
	var save_path: String = "user://egysmash_save.json"
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))

	var gs: Node = root.get_node_or_null("GameState")
	if gs == null:
		gs = (load("res://scripts/autoload/game_state.gd") as GDScript).new()
		gs.name = "GameState"
		root.add_child(gs)
	else:
		gs.set("language", "ar")
		gs.set("gold", 2500)
		gs.set("gems", 45)
		gs.set("hearts", 5)
		gs.set("season_xp", 120)
		gs.set("claimed_season_tiers", [])
		gs.set("claimed_missions", [])
		gs.set("last_wheel_day", "")
		gs.set("cannon_upgrades", {"power": 1, "sight": 1, "charge": 1})
		gs.set("owned_balls", ["royal_blue"])
		gs.set("equipped_ball", "royal_blue")
		gs.set("owned_skins", ["pharaoh_default"])
		gs.set("equipped_skin", "pharaoh_default")
		gs.set("total_targets_smashed", 0)
		gs.set("total_levels_won", 0)

	var loc: Node = root.get_node_or_null("Localization")
	if loc == null:
		loc = (load("res://scripts/autoload/localization.gd") as GDScript).new()
		loc.name = "Localization"
		root.add_child(loc)
	loc.call("apply_language", "ar")

	# 1. Verify meta_catalog.json loads cleanly
	const AppShellScript := preload("res://scripts/ui/app_shell.gd")
	var shell: AppShellScript = AppShellScript.new()
	root.add_child(shell)
	await process_frame

	var cat: Dictionary = shell.get_catalog()
	var balls: Array = cat.get("balls", []) as Array
	var skins: Array = cat.get("skins", []) as Array
	var missions: Array = cat.get("missions", []) as Array
	var wedges: Array = cat.get("wheel_wedges", []) as Array
	var season: Dictionary = cat.get("season", {}) as Dictionary
	var tiers: Array = season.get("tiers", []) as Array
	var board: Array = cat.get("leaderboard", []) as Array
	_assert(
		balls.size() == 6 and skins.size() == 4 and missions.size() == 5 and wedges.size() == 8 and tiers.size() == 6 and board.size() >= 5 and not bool(season.get("premium_enabled", true)),
		"meta_catalog.json loads cleanly (6 balls, 4 skins, 5 missions, 8 wheel wedges, 6 season tiers, offline board)"
	)

	# 2. Verify Splash skip & exact 5 bottom-nav buttons with Arabic labels
	shell.skip_splash()
	var snap: Dictionary = shell.get_shell_snapshot()
	var nav_labels: Dictionary = snap.get("nav_labels", {}) as Dictionary
	_assert(
		not bool(snap.get("splash_visible", true))
		and nav_labels.size() == 5
		and str(nav_labels.get("nav_rewards", "")) == "المكافآت"
		and str(nav_labels.get("nav_tournaments", "")) == "البطولات"
		and str(nav_labels.get("nav_home", "")) == "الرئيسية"
		and str(nav_labels.get("nav_kingdom", "")) == "مملكتي"
		and str(nav_labels.get("nav_collection", "")) == "مجموعتي",
		"AppShell builds exact 5 bottom-nav buttons with Arabic labels (المكافآت, البطولات, الرئيسية, مملكتي, مجموعتي)"
	)

	# 3. Verify Cannon Power upgrade deducts Gold & increases GameState.get_launch_speed()
	shell.open_tab("nav_collection")
	var gold_before: int = int(gs.get("gold"))
	var speed_before: float = float(gs.call("get_launch_speed"))
	var upg_cost: int = int(gs.call("get_upgrade_cost", "power"))
	var upg_res: Dictionary = shell.upgrade_cannon_stat("power")
	var gold_after: int = int(gs.get("gold"))
	var speed_after: float = float(gs.call("get_launch_speed"))
	_assert(
		bool(upg_res.get("ok", false))
		and gold_after == gold_before - upg_cost
		and speed_after > speed_before,
		"Upgrading Cannon Power deducts %d Gold (%d -> %d) and increases launch speed (%.2f -> %.2f)" % [upg_cost, gold_before, gold_after, speed_before, speed_after]
	)

	# 4. Verify buying/equipping solar_gold ball updates GameState.get_ball_physics_profile()
	var gold_pre_ball: int = int(gs.get("gold"))
	var ball_res: Dictionary = shell.select_ball("solar_gold")
	var profile: Dictionary = gs.call("get_ball_physics_profile") as Dictionary
	var gold_post_ball: int = int(gs.get("gold"))
	_assert(
		bool(ball_res.get("ok", false))
		and str(ball_res.get("action", "")) == "purchased"
		and gold_post_ball == gold_pre_ball - 650
		and str(profile.get("id", "")) == "solar_gold"
		and int(profile.get("damage", 0)) == 2,
		"Buying/equipping solar_gold ball deducts 650 Gold and updates GameState.get_ball_physics_profile() (id=%s, dmg=%d)" % [str(profile.get("id", "")), int(profile.get("damage", 0))]
	)

	# 5. Verify Season 1 Tier 1 claims once & blocks duplicate claim
	shell.open_tab("nav_rewards")
	var gold_pre_s1: int = int(gs.get("gold"))
	var s1_first: Dictionary = shell.claim_season_tier_by_id("s1_t1")
	var gold_post_s1: int = int(gs.get("gold"))
	var s1_dup: Dictionary = shell.claim_season_tier_by_id("s1_t1")
	_assert(
		bool(s1_first.get("ok", false))
		and gold_post_s1 == gold_pre_s1 + 250
		and not bool(s1_dup.get("ok", true))
		and str(s1_dup.get("reason", "")) == "already_claimed",
		"Season 1 Tier 1 claims 250 Gold once and blocks duplicate claim"
	)

	# 6. Verify Daily Wheel spins once & blocks second spin same day
	shell.open_tab("nav_tournaments")
	var wheel_first: Dictionary = shell.spin_daily_wheel(0)
	var wheel_second: Dictionary = shell.spin_daily_wheel(2)
	_assert(
		bool(wheel_first.get("ok", false))
		and not bool(wheel_second.get("ok", true))
		and str(wheel_second.get("reason", "")) == "already_spun_today",
		"Daily Golden Wheel spins once and blocks second spin same day"
	)

	# 7. Verify Kingdom tab & Home tab switching cleanly
	shell.open_tab("nav_kingdom")
	var snap_king: Dictionary = shell.get_shell_snapshot()
	shell.open_tab("nav_home")
	var snap_home: Dictionary = shell.get_shell_snapshot()
	_assert(
		str(snap_king.get("active_tab", "")) == "nav_kingdom"
		and str(snap_home.get("active_tab", "")) == "nav_home",
		"AppShell switches cleanly across all tabs including Kingdom and Home"
	)

	# 8. Verify switching AR <-> EN updates button labels cleanly
	shell.set_language("en")
	var en_labels: Dictionary = shell.get_shell_snapshot().get("nav_labels", {}) as Dictionary
	shell.set_language("ar")
	var ar_labels: Dictionary = shell.get_shell_snapshot().get("nav_labels", {}) as Dictionary
	_assert(
		str(en_labels.get("nav_rewards", "")) == "Rewards"
		and str(en_labels.get("nav_tournaments", "")) == "Tournaments"
		and str(en_labels.get("nav_home", "")) == "Home"
		and str(en_labels.get("nav_kingdom", "")) == "Kingdom"
		and str(en_labels.get("nav_collection", "")) == "Collection"
		and str(ar_labels.get("nav_rewards", "")) == "المكافآت"
		and str(ar_labels.get("nav_home", "")) == "الرئيسية"
		and str(ar_labels.get("nav_collection", "")) == "مجموعتي",
		"Switching AR <-> EN updates all 5 bottom-nav button labels cleanly"
	)

	# Clean up test save file
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))

	print("=== SUMMARY: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
