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
		gs.set("current_level", 1)
		gs.set("highest_unlocked_level", 1)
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

	# 2a. Verify Splash uses egy_loading_mascot.jpg + logo_egysmash_3d.png + timer >= 2.5s BEFORE skip_splash()
	var splash_bg_art: TextureRect = shell.get("_splash_bg_art") as TextureRect
	var splash_logo: TextureRect = shell.get("_splash_logo") as TextureRect
	var splash_timer: Timer = shell.get("_splash_timer") as Timer
	var splash_loading_lbl: Label = shell.get("_lbl_splash_loading") as Label
	var splash_bg_path: String = splash_bg_art.texture.resource_path if (splash_bg_art != null and splash_bg_art.texture != null) else ""
	var splash_logo_path: String = splash_logo.texture.resource_path if (splash_logo != null and splash_logo.texture != null) else ""
	var splash_wait: float = splash_timer.wait_time if splash_timer != null else 0.0
	var proc_header: Node = shell.find_child("SplashHeaderBanner", true, false)
	_assert(
		bool(shell.get_shell_snapshot().get("splash_visible", false))
		and splash_bg_path.ends_with("egy_loading_mascot.jpg")
		and splash_logo_path.ends_with("logo_egysmash_3d.png")
		and proc_header == null
		and splash_wait >= 2.5
		and splash_loading_lbl != null
		and splash_loading_lbl.text == "جارٍ التحميل...",
		"Splash uses egy_loading_mascot.jpg + logo_egysmash_3d.png (no procedural header) + timer >= 2.5s (%.2fs) + Arabic loading text" % splash_wait
	)

	# 2b. Verify Splash skip & exact 5 bottom-nav buttons with Arabic labels + LTR screen ordering
	shell.skip_splash()
	var snap: Dictionary = shell.get_shell_snapshot()
	var nav_labels: Dictionary = snap.get("nav_labels", {}) as Dictionary
	var nav_hbox: HBoxContainer = shell.find_child("BottomNavButtons", true, false) as HBoxContainer
	_assert(
		not bool(snap.get("splash_visible", true))
		and nav_labels.size() == 5
		and str(nav_labels.get("nav_rewards", "")) == "المكافآت"
		and str(nav_labels.get("nav_tournaments", "")) == "البطولات"
		and str(nav_labels.get("nav_home", "")) == "الرئيسية"
		and str(nav_labels.get("nav_kingdom", "")) == "مملكتي"
		and str(nav_labels.get("nav_collection", "")) == "مجموعتي"
		and nav_hbox != null
		and nav_hbox.layout_direction == Control.LAYOUT_DIRECTION_LTR
		and nav_hbox.get_child_count() == 5
		and nav_hbox.get_child(0).name == "nav_rewards"
		and nav_hbox.get_child(2).name == "nav_home"
		and nav_hbox.get_child(4).name == "nav_collection",
		"AppShell builds exact 5 bottom-nav buttons in LTR screen order with Arabic labels (المكافآت, البطولات, الرئيسية, مملكتي, مجموعتي)"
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

	# 8. Verify switching AR <-> EN updates button labels & Play CTA ('الدور 1' <-> 'Level 1') cleanly
	shell.set_language("en")
	var en_labels: Dictionary = shell.get_shell_snapshot().get("nav_labels", {}) as Dictionary
	var lbl_play: Label = shell.get("_lbl_play_text") as Label
	var play_en: String = lbl_play.text if lbl_play != null else ""
	shell.set_language("ar")
	var ar_labels: Dictionary = shell.get_shell_snapshot().get("nav_labels", {}) as Dictionary
	var play_ar: String = lbl_play.text if lbl_play != null else ""
	_assert(
		str(en_labels.get("nav_rewards", "")) == "Rewards"
		and str(en_labels.get("nav_tournaments", "")) == "Tournaments"
		and str(en_labels.get("nav_home", "")) == "Home"
		and str(en_labels.get("nav_kingdom", "")) == "Kingdom"
		and str(en_labels.get("nav_collection", "")) == "Collection"
		and str(ar_labels.get("nav_rewards", "")) == "المكافآت"
		and str(ar_labels.get("nav_home", "")) == "الرئيسية"
		and str(ar_labels.get("nav_collection", "")) == "مجموعتي"
		and play_ar == "الدور 1"
		and play_en == "Level 1",
		"Switching AR <-> EN updates all 5 nav labels and Play CTA ('%s' <-> '%s') cleanly" % [play_ar, play_en]
	)

	# 9. Zero-idle-motion test on Home lobby (60 ticks of _process)
	shell.open_tab("nav_home")
	await process_frame
	var btn_play: Button = shell.get("_btn_play") as Button
	var home_bg: TextureRect = shell.get("_home_bg_art") as TextureRect
	for _t: int in range(60):
		shell._process(0.05)
	_assert(
		btn_play != null and btn_play.scale == Vector2.ONE
		and home_bg != null and home_bg.scale == Vector2.ONE,
		"Zero-idle-motion holds on Home over 60 ticks (btn_play.scale=%s, bg.scale=%s)" % [
			str(btn_play.scale if btn_play != null else Vector2.ZERO),
			str(home_bg.scale if home_bg != null else Vector2.ZERO),
		]
	)

	# 10. Home Lobby v2.0 Visual Parity Structure Check:
	#     - NO logo over the sky bunting
	#     - NO top-bar purple EN button
	#     - NO dark navy XP status card
	#     - Exactly 7 side jewel icon buttons (3 left + 4 right)
	#     - Top avatar uses egy_avatar.jpg
	var home_logo: TextureRect = shell.get("_view_home_logo") as TextureRect
	var top_lang_btn: Button = shell.get("_btn_lang") as Button
	var home_badges: Array = shell.get("_home_badges") as Array
	var left_badges_box: Node = shell.find_child("HomeLeftBadges", true, false)
	var right_badges_box: Node = shell.find_child("HomeRightBadges", true, false)
	var avatar_tex: TextureRect = shell.get("_avatar_tex") as TextureRect
	var avatar_path: String = avatar_tex.texture.resource_path if (avatar_tex != null and avatar_tex.texture != null) else ""
	_assert(
		home_logo == null
		and shell.find_child("OfficialLogo", true, false) == null
		and top_lang_btn == null
		and shell.find_child("BtnLangToggle", true, false) == null
		and shell.find_child("HomeFrostedStatsPill", true, false) == null
		and home_badges.size() == 7
		and left_badges_box != null and left_badges_box.get_child_count() == 3
		and right_badges_box != null and right_badges_box.get_child_count() == 4
		and avatar_path.ends_with("egy_avatar.jpg")
		and shell.get_nav_button("nav_home") != null,
		"Home v2.0 parity: no bunting logo, no top EN button, no XP bar, 7 side jewel icons (3L+4R), egy_avatar.jpg active"
	)

	# 10b. Settings Modal functional check (Sound, Language AR/EN, Quality, Reduce Motion, Close)
	shell._open_settings_modal()
	var settings_modal: PanelContainer = shell.get("_settings_modal") as PanelContainer
	var opened_ok: bool = settings_modal != null and settings_modal.visible
	var btn_lang_en: Button = shell.get("_btn_modal_lang_en") as Button
	if btn_lang_en != null:
		btn_lang_en.pressed.emit()
	var switched_en: bool = str(gs.get("language")) == "en"
	var btn_lang_ar: Button = shell.get("_btn_modal_lang_ar") as Button
	if btn_lang_ar != null:
		btn_lang_ar.pressed.emit()
	var switched_ar: bool = str(gs.get("language")) == "ar"
	shell._close_modals()
	var closed_ok: bool = settings_modal != null and not settings_modal.visible
	_assert(
		opened_ok and switched_en and switched_ar and closed_ok,
		"Settings modal opens cleanly, switches AR <-> EN live, and closes cleanly"
	)

	# 11. Quality Profile & Reduce Motion persistence + v2 migration test (isolated fresh GameState instances)
	var gs_script: GDScript = load("res://scripts/autoload/game_state.gd") as GDScript
	var gs_src: Node = gs_script.new()
	gs_src.set("gold", 4321)
	gs_src.set("gems", 77)
	gs_src.set("current_level", 9)
	gs_src.set("level_stars", {"1": 3, "2": 2})
	gs_src.set("city_state", {"unlockedZones": ["core_plaza"], "buildings": [{"id": "b1", "type": "royal_palace"}]})
	gs_src.set("quality_profile", "performance")
	gs_src.set("reduce_motion", true)
	var saved_dict: Dictionary = gs_src.call("to_save_dict") as Dictionary

	var gs_dst: Node = gs_script.new()
	gs_dst.call("from_save_dict", saved_dict)
	var dst_city: Dictionary = gs_dst.get("city_state") as Dictionary
	var dst_stars: Dictionary = gs_dst.get("level_stars") as Dictionary
	var persist_ok: bool = (
		str(gs_dst.call("get_quality_profile")) == "performance"
		and bool(gs_dst.call("get_reduce_motion")) == true
		and int(gs_dst.get("gold")) == 4321
		and int(gs_dst.get("gems")) == 77
		and int(gs_dst.get("current_level")) == 9
		and int(dst_stars.get("1", 0)) == 3
		and (dst_city.get("buildings", []) as Array).size() == 1
	)

	var v2_dict: Dictionary = saved_dict.duplicate(true)
	v2_dict["version"] = 2
	v2_dict.erase("quality_profile")
	v2_dict.erase("reduce_motion")
	var gs_mig: Node = gs_script.new()
	gs_mig.set("quality_profile", "quality")
	gs_mig.set("reduce_motion", true)
	gs_mig.call("from_save_dict", v2_dict)
	var mig_ok: bool = (
		str(gs_mig.call("get_quality_profile")) == "balanced"
		and bool(gs_mig.call("get_reduce_motion")) == false
	)
	gs_src.free()
	gs_dst.free()
	gs_mig.free()
	_assert(persist_ok and mig_ok,
		"Quality Profile & Reduce Motion persist across save dict without altering progression, and v2 saves migrate cleanly to balanced/false")

	# 12. Bilingual Font Switch test (Baloo Bhaijaan 2 AR vs Fredoka EN/numerals)
	const UiThemeScript := preload("res://scripts/ui/ui_theme.gd")
	var font_ar: Font = UiThemeScript.get_font("ar", 700)
	var font_en: Font = UiThemeScript.get_font("en", 700)
	var base_ar: Font = (font_ar as FontVariation).base_font if font_ar is FontVariation else font_ar
	var base_en: Font = (font_en as FontVariation).base_font if font_en is FontVariation else font_en
	var ar_path: String = base_ar.resource_path if base_ar != null else ""
	var en_path: String = base_en.resource_path if base_en != null else ""
	_assert(
		font_ar != null and font_en != null
		and font_ar != font_en
		and base_ar != null and base_en != null and base_ar != base_en
		and ar_path.ends_with("BalooBhaijaan2.ttf") and en_path.ends_with("Fredoka.ttf")
		and UiThemeScript._clamp_font_weight(900, "ar") == 800
		and UiThemeScript._clamp_font_weight(900, "en") == 700
		and UiThemeScript._clamp_font_weight(400, "ar") == 600,
		"UiTheme.get_font('ar') = Baloo Bhaijaan 2 (600..800) and get_font('en') = Fredoka (600..700) with snapped weights"
	)

	# 13. P1-1 & P1-2 Regression: AppShell modals sit on CanvasLayer layer=15 above Kingdom HUD,
	#     and Kingdom -> Arena -> Exit Home / Exit Kingdom transitions cleanly with zero double-HUD
	var modal_layer: CanvasLayer = shell.get_node_or_null("AppShellModalLayer") as CanvasLayer
	var modal_layer_ok: bool = modal_layer != null and modal_layer.layer >= 15 and shell._modal_backdrop.get_parent() == modal_layer
	shell.open_tab("nav_kingdom")
	await process_frame
	var launched_from_kingdom: bool = shell.launch_arena(1)
	await process_frame
	shell.exit_arena("nav_home")
	await process_frame
	var exited_to_home_ok: bool = (
		shell.get_active_tab() == "nav_home"
		and (shell._kingdom_world_node == null or shell._kingdom_world_node.get_parent() == null)
		and shell._shell_chrome.visible
	)
	shell.open_tab("nav_kingdom")
	await process_frame
	shell.launch_arena(1)
	await process_frame
	var active_arena_node: Node = shell._active_arena
	if active_arena_node != null and active_arena_node.has_signal("request_open_kingdom"):
		active_arena_node.emit_signal("request_open_kingdom")
	await process_frame
	var returned_to_kingdom_ok: bool = (
		shell.get_active_tab() == "nav_kingdom"
		and shell._kingdom_world_node != null
		and shell._kingdom_world_node.get_parent() != null
		and not shell._shell_chrome.visible
	)
	shell.open_tab("nav_home")
	await process_frame
	_assert(
		modal_layer_ok and launched_from_kingdom and exited_to_home_ok and returned_to_kingdom_ok,
		"AppShellModalLayer (layer>=15) & Kingdom<->Arena exit transitions cleanly without double-HUD"
	)

	# Clean up test save file
	shell.queue_free()
	await process_frame
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))

	print("=== SUMMARY: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
