class_name AppShell
extends Control
## Unified 5-Tab Sunlit Commercial Mobile App Shell for EGYSMASH (Godot 4.8).
## Features a full-screen living sunlit Pharaoh Lion lobby, floating glossy top
## resource pills, left/right 3D edge action badges, glossy emerald Play CTA,
## bright sky-azure 5-tab bottom dock, rich banner-backed sub-screens (Rewards,
## Tournaments/Daily Wheel, Collection/Workshop), Kingdom 3D embed, and SmashArena.

const UiTheme := preload("res://scripts/ui/ui_theme.gd")
const CATALOG_PATH := "res://data/meta_catalog.json"
const SMASH_ARENA_PATH := "res://scripts/arcade/smash_arena.gd"
const KINGDOM_WORLD_PATH := "res://scripts/kingdom/kingdom_world.gd"

const LOGO_PATH := "res://assets/branding/egy_logo.png"
const LOBBY_HERO_PATH := "res://assets/branding/egy_lobby_hero.jpg"
const LOADING_MASCOT_PATH := "res://assets/branding/egy_loading_mascot.jpg"
const MISSIONS_BANNER_PATH := "res://assets/branding/egy_missions_banner.jpg"
const WHEEL_BG_PATH := "res://assets/branding/egy_streak_wheel_bg.jpg"
const RANKS_BANNER_PATH := "res://assets/branding/egy_ranks_banner.jpg"
const SHOP_BANNER_PATH := "res://assets/branding/egy_shop_banner.jpg"

const NAV_DEFS := [
	{"id": "nav_rewards", "icon": "res://assets/icons/nav_rewards.png"},
	{"id": "nav_tournaments", "icon": "res://assets/icons/nav_tournaments.png"},
	{"id": "nav_home", "icon": "res://assets/icons/nav_home.png"},
	{"id": "nav_kingdom", "icon": "res://assets/icons/nav_kingdom.png"},
	{"id": "nav_collection", "icon": "res://assets/icons/nav_collection.png"},
]

const COLLECTION_SUBTABS := ["cannon", "balls", "skins"]


class GoldenWheelCanvas extends Control:
	var wedges: Array = []
	var wheel_angle: float = 0.0
	var is_arabic: bool = true

	func _init() -> void:
		custom_minimum_size = Vector2(460.0, 460.0)

	func _draw() -> void:
		var center: Vector2 = size * 0.5
		var radius: float = minf(size.x, size.y) * 0.43
		if radius <= 10.0:
			return

		# Soft drop shadow + double golden rim
		draw_circle(center + Vector2(0.0, 8.0), radius + 16.0, Color(0.04, 0.02, 0.0, 0.45))
		draw_circle(center, radius + 16.0, UiTheme.GOLD_DEEP)
		draw_circle(center, radius + 10.0, UiTheme.GOLD_BRIGHT)
		draw_circle(center, radius + 3.0, UiTheme.RICH_GOLD)

		var count: int = maxi(1, wedges.size())
		var step: float = TAU / float(count)
		var font_res: Font = UiTheme.get_cairo_bold(800)

		for i in range(count):
			var w: Dictionary = wedges[i] as Dictionary if i < wedges.size() else {}
			var a0: float = wheel_angle + float(i) * step - PI * 0.5
			var a1: float = a0 + step
			var col_hex: String = str(w.get("color_hex", "#1a66e0"))
			var col: Color = Color(col_hex)

			var pts := PackedVector2Array()
			pts.append(center)
			var segs: int = 14
			for s in range(segs + 1):
				var ang: float = lerpf(a0, a1, float(s) / float(segs))
				pts.append(center + Vector2(cos(ang), sin(ang)) * radius)
			draw_colored_polygon(pts, col)
			draw_polyline(pts, UiTheme.GOLD_BRIGHT, 3.0)

			# Rim bulb stud
			var stud_pos: Vector2 = center + Vector2(cos(a0), sin(a0)) * (radius + 9.0)
			draw_circle(stud_pos, 5.5, Color(1.0, 0.96, 0.78))

			# Wedge text (high contrast dark navy ink on bright gold/yellow wedges)
			if font_res != null:
				var mid_ang: float = (a0 + a1) * 0.5
				var text_pos: Vector2 = center + Vector2(cos(mid_ang), sin(mid_ang)) * (radius * 0.62)
				var lbl: String = str(w.get("label_ar", "")) if is_arabic else str(w.get("label_en", ""))
				var is_light: bool = col.get_luminance() > 0.58
				var txt_col: Color = UiTheme.ROYAL_BLUE_DEEP if is_light else UiTheme.TEXT_WHITE
				var out_col: Color = Color(1.0, 1.0, 1.0, 0.55) if is_light else Color(0.04, 0.08, 0.22, 0.85)
				draw_set_transform(text_pos, mid_ang + PI * 0.5, Vector2.ONE)
				draw_string_outline(font_res, Vector2(-60.0, 6.0), lbl, HORIZONTAL_ALIGNMENT_CENTER, 120.0, 19, 4, out_col)
				draw_string(font_res, Vector2(-60.0, 6.0), lbl, HORIZONTAL_ALIGNMENT_CENTER, 120.0, 19, txt_col)
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# Center medallion hub
		draw_circle(center, 36.0, UiTheme.ROYAL_BLUE_DEEP)
		draw_circle(center, 29.0, UiTheme.GOLD_BRIGHT)
		draw_circle(center, 20.0, UiTheme.RICH_GOLD)
		draw_circle(center, 11.0, Color.WHITE)

		# Top ruby-gold pointer triangle
		var tip := Vector2(center.x, center.y - radius + 12.0)
		var ptr := PackedVector2Array([
			tip,
			Vector2(center.x - 20.0, center.y - radius - 26.0),
			Vector2(center.x + 20.0, center.y - radius - 26.0),
		])
		draw_colored_polygon(ptr, UiTheme.RUBY)
		draw_polyline(ptr, UiTheme.GOLD_BRIGHT, 4.0)


var _catalog: Dictionary = {}
var _active_tab: String = "nav_home"
var _active_collection_subtab: String = "cannon"
var _splash_dismissed: bool = false
var _heart_tick_accum: float = 0.0
var _anim_time: float = 0.0
var _is_spinning_wheel: bool = false
var _last_wheel_reward_text: String = ""

# Root layout layers
var _bg_rect: ColorRect
var _subscreen_bg: TextureRect
var _home_bg_clip: Control
var _home_bg_art: TextureRect
var _shell_chrome: Control
var _top_bar: PanelContainer
var _content_host: Control
var _bottom_dock: PanelContainer
var _splash_overlay: Control
var _splash_timer: Timer

# Top Bar controls
var _avatar_tex: TextureRect
var _lbl_hearts: Label
var _btn_hearts_plus: Button
var _lbl_gems: Label
var _lbl_gold: Label
var _btn_gold_plus: Button
var _btn_lang: Button
var _btn_settings: Button

# Nav buttons & notification badges
var _nav_buttons: Dictionary = {} # tab_id -> Button
var _nav_badges: Dictionary = {} # tab_id -> PanelContainer

# View roots
var _views: Dictionary = {} # tab_id -> Control
var _view_home_root: Control
var _view_home_logo: TextureRect
var _home_badges: Array = [] # Array of Dictionary {lbl, key_ar, key_en, notif, badge_type}
var _view_rewards_content: VBoxContainer
var _view_tournaments_content: VBoxContainer
var _view_kingdom_host: Control
var _view_collection_content: VBoxContainer
var _collection_subtab_buttons: Dictionary = {}
var _collection_list_box: VBoxContainer

# Dynamic Home widgets (kept wired & crisp)
var _lbl_home_title: Label
var _lbl_home_stats: Label
var _home_hero_portrait: TextureRect
var _home_xp_bar: ProgressBar
var _lbl_home_xp: Label
var _btn_kingdom_banner: Button
var _lbl_kingdom_banner_title: Label
var _lbl_kingdom_banner_sub: Label
var _btn_play: Button
var _lbl_play_text: Label

# Dynamic Wheel widgets
var _wheel_canvas: GoldenWheelCanvas
var _btn_spin_wheel: Button
var _lbl_wheel_result: Label
var _wheel_tween: Tween

# Modals
var _modal_backdrop: ColorRect
var _refill_modal: PanelContainer
var _lbl_refill_msg: Label
var _btn_refill_confirm: Button
var _btn_refill_close: Button

var _settings_modal: PanelContainer
var _lbl_settings_title: Label
var _btn_sound_toggle: Button
var _btn_modal_lang_ar: Button
var _btn_modal_lang_en: Button
var _btn_settings_close: Button

# Embedded 3D worlds
var _arena_host: Node
var _active_arena: Node = null
var _arena_overlay_layer: CanvasLayer = null
var _btn_arena_back: Button
var _kingdom_world_node: Node = null
var _kingdom_fallback_panel: PanelContainer = null


func _gs() -> Node:
	return get_node_or_null("/root/GameState")


func _loc() -> Node:
	return get_node_or_null("/root/Localization")


func _sfx() -> Node:
	return get_node_or_null("/root/AudioSfx")


func _tr(key: String) -> String:
	var loc: Node = _loc()
	if loc != null and loc.has_method("tr_key"):
		return str(loc.call("tr_key", key))
	return key


func _is_ar() -> bool:
	var gs: Node = _gs()
	if gs != null:
		return str(gs.get("language")) != "en"
	return true


func _play_sfx(event_name: String) -> void:
	var sfx: Node = _sfx()
	if sfx == null:
		return
	if sfx.has_method("play_sfx"):
		sfx.call("play_sfx", event_name)
	elif sfx.has_method("play"):
		sfx.call("play", event_name)


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UiTheme.build_app_theme()
	_load_catalog()
	_build_ui()
	_connect_autoloads()
	_apply_language_direction()
	refresh_all()
	open_tab("nav_home")

	if not _splash_dismissed:
		_splash_timer = Timer.new()
		_splash_timer.one_shot = true
		_splash_timer.wait_time = 1.5
		_splash_timer.timeout.connect(skip_splash)
		add_child(_splash_timer)
		_splash_timer.start()


func _process(delta: float) -> void:
	_anim_time += delta
	_heart_tick_accum += delta
	if _heart_tick_accum >= 0.5:
		_heart_tick_accum = 0.0
		_refresh_top_bar()

	# Living idle animations on the sunlit Home lobby
	if _active_tab == "nav_home" and _active_arena == null and _shell_chrome != null and _shell_chrome.visible:
		if _home_bg_art != null and _home_bg_art.size.x > 1.0:
			_home_bg_art.pivot_offset = _home_bg_art.size * 0.5
			var bg_scale: float = 1.028 + sin(_anim_time * 1.05) * 0.016
			_home_bg_art.scale = Vector2(bg_scale, bg_scale)
		if _view_home_logo != null:
			var bob: float = sin(_anim_time * 1.75) * 5.0
			_view_home_logo.offset_top = 2.0 + bob
			_view_home_logo.offset_bottom = 286.0 + bob
		if _btn_play != null and _btn_play.size.x > 1.0 and not _btn_play.is_pressed():
			_btn_play.pivot_offset = _btn_play.size * 0.5
			var p_scale: float = 1.0 + sin(_anim_time * 3.1) * 0.022
			_btn_play.scale = Vector2(p_scale, p_scale)


func _connect_autoloads() -> void:
	var gs: Node = _gs()
	if gs != null and gs.has_signal("state_changed"):
		if not gs.is_connected("state_changed", _on_game_state_changed):
			gs.connect("state_changed", _on_game_state_changed)
	var loc: Node = _loc()
	if loc != null and loc.has_signal("language_changed"):
		if not loc.is_connected("language_changed", _on_language_changed):
			loc.connect("language_changed", _on_language_changed)


func _load_catalog() -> void:
	if not FileAccess.file_exists(CATALOG_PATH):
		_catalog = {}
		return
	var f: FileAccess = FileAccess.open(CATALOG_PATH, FileAccess.READ)
	if f == null:
		_catalog = {}
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) == TYPE_DICTIONARY:
		_catalog = parsed as Dictionary
	else:
		_catalog = {}


func get_catalog() -> Dictionary:
	return _catalog


func get_active_tab() -> String:
	return _active_tab


func _has_claimable_season_tier() -> bool:
	var gs: Node = _gs()
	if gs == null:
		return false
	var xp: int = int(gs.get("season_xp"))
	var claimed: Array = gs.get("claimed_season_tiers") as Array if typeof(gs.get("claimed_season_tiers")) == TYPE_ARRAY else []
	var season_dict: Dictionary = _catalog.get("season", {}) as Dictionary
	for tier_var in season_dict.get("tiers", []) as Array:
		var t: Dictionary = tier_var as Dictionary
		if not claimed.has(str(t.get("id", ""))) and xp >= int(t.get("required_xp", 999999)):
			return true
	return false


func _has_claimable_mission() -> bool:
	var gs: Node = _gs()
	if gs == null:
		return false
	var claimed: Array = gs.get("claimed_missions") as Array if typeof(gs.get("claimed_missions")) == TYPE_ARRAY else []
	var smashed: int = int(gs.get("total_targets_smashed"))
	var wins: int = int(gs.get("total_levels_won"))
	for m_var in _catalog.get("missions", []) as Array:
		var m: Dictionary = m_var as Dictionary
		var mid: String = str(m.get("id", ""))
		if claimed.has(mid):
			continue
		var cur_val: int = smashed if str(m.get("metric", "targets_smashed")) == "targets_smashed" else wins
		if cur_val >= maxi(1, int(m.get("target", 10))):
			return true
	return false


func _can_spin_wheel() -> bool:
	var gs: Node = _gs()
	return bool(gs.call("can_spin_daily_wheel")) if gs != null else true


func _build_ui() -> void:
	# 1. Base fallback solid fill
	_bg_rect = ColorRect.new()
	_bg_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg_rect.color = UiTheme.SKY_BOTTOM
	add_child(_bg_rect)

	# 2. Bright sunlit azure-royal gradient for sub-screens
	_subscreen_bg = TextureRect.new()
	_subscreen_bg.name = "SubscreenGradientBg"
	_subscreen_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_subscreen_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_subscreen_bg.texture = UiTheme.get_subscreen_bg_texture()
	_subscreen_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_subscreen_bg.stretch_mode = TextureRect.STRETCH_SCALE
	_subscreen_bg.visible = false
	add_child(_subscreen_bg)

	# 3. Full-bleed living sunlit Palace + Pharaoh Lion Hero Art for Home Lobby
	_home_bg_clip = Control.new()
	_home_bg_clip.name = "HomeHeroBgClip"
	_home_bg_clip.set_anchors_preset(Control.PRESET_FULL_RECT)
	_home_bg_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_home_bg_clip.clip_contents = true
	add_child(_home_bg_clip)

	_home_bg_art = TextureRect.new()
	_home_bg_art.name = "HomeHeroBgArt"
	_home_bg_art.set_anchors_preset(Control.PRESET_FULL_RECT)
	_home_bg_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_home_bg_art.texture = UiTheme.load_icon(LOBBY_HERO_PATH)
	_home_bg_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_home_bg_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_home_bg_art.scale = Vector2(1.028, 1.028)
	_home_bg_clip.add_child(_home_bg_art)

	# 4. 3D world host (Kingdom / SmashArena)
	_arena_host = Node.new()
	_arena_host.name = "ArenaHost"
	add_child(_arena_host)

	# 5. Main Hub Shell Chrome
	_shell_chrome = Control.new()
	_shell_chrome.name = "ShellChrome"
	_shell_chrome.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shell_chrome.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_shell_chrome)

	var main_vbox := VBoxContainer.new()
	main_vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	main_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main_vbox.add_theme_constant_override("separation", 0)
	_shell_chrome.add_child(main_vbox)

	_build_top_bar(main_vbox)

	_content_host = Control.new()
	_content_host.name = "ContentHost"
	_content_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_vbox.add_child(_content_host)

	_build_home_view()
	_build_rewards_view()
	_build_tournaments_view()
	_build_kingdom_view()
	_build_collection_view()

	_build_bottom_dock(main_vbox)
	_build_modals()
	_build_splash_overlay()


func _make_top_pill_panel(border_col: Color, bg_col: Color = Color(0.06, 0.25, 0.68, 0.94)) -> PanelContainer:
	var pill := PanelContainer.new()
	pill.custom_minimum_size = Vector2(0.0, 62.0)
	pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pill.add_theme_stylebox_override("panel", UiTheme.make_gloss_pill_style(
		bg_col,
		border_col,
		Color(0.02, 0.10, 0.30, 0.55),
		31,
		3,
		4.0,
		10,
		4
	))
	return pill


func _make_plus_circle_button(node_name: String) -> Button:
	var btn := Button.new()
	btn.name = node_name
	btn.text = "+"
	btn.custom_minimum_size = Vector2(46.0, 46.0)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UiTheme.apply_3d_button(btn, UiTheme.EMERALD, Color.WHITE, 26, 23, 0, 0, 2)
	return btn


func _build_top_bar(parent: Control) -> void:
	_top_bar = PanelContainer.new()
	_top_bar.name = "TopResourceBar"
	_top_bar.custom_minimum_size = Vector2(0.0, 118.0)
	_top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_bar.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	parent.add_child(_top_bar)

	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 8)
	_top_bar.add_child(margin)

	# Keep LTR bar symmetry matching bl_02_lobby_ar.png (Avatar left, Pills center, Gear right)
	var hbox := HBoxContainer.new()
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.layout_direction = Control.LAYOUT_DIRECTION_LTR
	hbox.add_theme_constant_override("separation", 10)
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	margin.add_child(hbox)

	# 1. Circular Golden-Rimmed Pharaoh Avatar (tappable -> Skins)
	var avatar_wrap := Control.new()
	avatar_wrap.name = "TopAvatarWrap"
	avatar_wrap.custom_minimum_size = Vector2(88.0, 88.0)
	avatar_wrap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hbox.add_child(avatar_wrap)

	var avatar_frame := UiTheme.make_clipped_image(
		"res://assets/icons/hero_young_pharaoh.png",
		Vector2(88.0, 88.0),
		44,
		UiTheme.GOLD_BRIGHT,
		4,
		TextureRect.STRETCH_KEEP_ASPECT_COVERED
	)
	avatar_frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	avatar_wrap.add_child(avatar_frame)
	_avatar_tex = avatar_frame.find_child("ClippedTexture", true, false) as TextureRect

	var avatar_btn := Button.new()
	avatar_btn.name = "BtnAvatarSkins"
	avatar_btn.flat = true
	avatar_btn.set_anchors_preset(Control.PRESET_FULL_RECT)
	avatar_btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	avatar_btn.pressed.connect(func() -> void:
		_play_sfx("ui_tap")
		_active_collection_subtab = "skins"
		open_tab("nav_collection")
	)
	avatar_wrap.add_child(avatar_btn)

	# 2. Gold Pill + Green '+'
	var gold_pill := _make_top_pill_panel(UiTheme.GOLD_BRIGHT, Color(0.05, 0.27, 0.72, 0.94))
	hbox.add_child(gold_pill)

	var gold_row := HBoxContainer.new()
	gold_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gold_row.layout_direction = Control.LAYOUT_DIRECTION_LTR
	gold_row.add_theme_constant_override("separation", 8)
	gold_row.alignment = BoxContainer.ALIGNMENT_CENTER
	gold_pill.add_child(gold_row)

	gold_row.add_child(_make_icon_rect("res://assets/icons/ico_coin.png", Vector2(44.0, 44.0)))
	_lbl_gold = Label.new()
	_lbl_gold.text = "2,500"
	UiTheme.style_label(_lbl_gold, 22, UiTheme.TEXT_WHITE, true, UiTheme.ROYAL_BLUE_DEEP, 4)
	gold_row.add_child(_lbl_gold)

	_btn_gold_plus = _make_plus_circle_button("BtnGoldWorkshop")
	_btn_gold_plus.pressed.connect(func() -> void:
		_play_sfx("ui_tap")
		_active_collection_subtab = "cannon"
		open_tab("nav_collection")
	)
	gold_row.add_child(_btn_gold_plus)

	# 3. Gems Pill
	var gem_pill := _make_top_pill_panel(Color(0.55, 0.86, 1.0), Color(0.06, 0.30, 0.74, 0.94))
	hbox.add_child(gem_pill)

	var gem_row := HBoxContainer.new()
	gem_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gem_row.layout_direction = Control.LAYOUT_DIRECTION_LTR
	gem_row.add_theme_constant_override("separation", 8)
	gem_row.alignment = BoxContainer.ALIGNMENT_CENTER
	gem_pill.add_child(gem_row)

	gem_row.add_child(_make_icon_rect("res://assets/icons/icon_diamond.png", Vector2(42.0, 42.0)))
	_lbl_gems = Label.new()
	_lbl_gems.text = "45"
	UiTheme.style_label(_lbl_gems, 22, UiTheme.TEXT_WHITE, true, UiTheme.ROYAL_BLUE_DEEP, 4)
	gem_row.add_child(_lbl_gems)

	# 4. Ruby Heart Pill + Green '+' Refill button
	var heart_pill := _make_top_pill_panel(Color(1.0, 0.72, 0.80), Color(0.66, 0.08, 0.28, 0.94))
	hbox.add_child(heart_pill)

	var heart_row := HBoxContainer.new()
	heart_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	heart_row.layout_direction = Control.LAYOUT_DIRECTION_LTR
	heart_row.add_theme_constant_override("separation", 8)
	heart_row.alignment = BoxContainer.ALIGNMENT_CENTER
	heart_pill.add_child(heart_row)

	heart_row.add_child(_make_icon_rect("res://assets/icons/ico_heart.png", Vector2(44.0, 44.0)))
	_lbl_hearts = Label.new()
	_lbl_hearts.text = "5/5"
	UiTheme.style_label(_lbl_hearts, 22, UiTheme.TEXT_WHITE, true, UiTheme.RUBY_DARK, 4)
	heart_row.add_child(_lbl_hearts)

	_btn_hearts_plus = _make_plus_circle_button("BtnRefillHearts")
	_btn_hearts_plus.pressed.connect(func() -> void:
		_play_sfx("ui_tap")
		_open_refill_modal("")
	)
	heart_row.add_child(_btn_hearts_plus)

	var spacer := Control.new()
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_child(spacer)

	# 5. Compact EN / عربي Toggle Pill
	_btn_lang = Button.new()
	_btn_lang.name = "BtnLangToggle"
	_btn_lang.text = "EN"
	_btn_lang.custom_minimum_size = Vector2(78.0, 62.0)
	_btn_lang.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UiTheme.apply_3d_button(_btn_lang, UiTheme.AMETHYST, UiTheme.GOLD_BRIGHT, 20, 20, 10, 6, 3)
	_btn_lang.pressed.connect(toggle_language)
	hbox.add_child(_btn_lang)

	# 6. Glossy Royal-Blue Square Settings Button
	_btn_settings = Button.new()
	_btn_settings.name = "BtnSettings"
	_btn_settings.icon = UiTheme.load_icon("res://assets/icons/ico_gear.png")
	_btn_settings.expand_icon = true
	_btn_settings.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_btn_settings.add_theme_constant_override("icon_max_width", 44)
	_btn_settings.custom_minimum_size = Vector2(72.0, 72.0)
	_btn_settings.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UiTheme.apply_3d_button(_btn_settings, UiTheme.ROYAL_BLUE, UiTheme.GOLD_BRIGHT, 20, 20, 8, 8, 3)
	_btn_settings.pressed.connect(func() -> void:
		_play_sfx("ui_tap")
		_open_settings_modal()
	)
	hbox.add_child(_btn_settings)


func _update_top_bar_chrome() -> void:
	if _top_bar == null:
		return
	if _active_tab == "nav_home":
		_top_bar.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	else:
		var bar_sb: StyleBoxFlat = UiTheme.make_panel_style(Color(0.08, 0.36, 0.80, 0.94), UiTheme.GOLD_BRIGHT, 0, 0, 0, 0)
		bar_sb.border_width_bottom = 3
		bar_sb.corner_radius_bottom_left = 26
		bar_sb.corner_radius_bottom_right = 26
		bar_sb.shadow_color = Color(0.02, 0.08, 0.28, 0.38)
		bar_sb.shadow_size = 10
		bar_sb.shadow_offset = Vector2(0.0, 5.0)
		_top_bar.add_theme_stylebox_override("panel", bar_sb)


func _build_bottom_dock(parent: Control) -> void:
	_bottom_dock = PanelContainer.new()
	_bottom_dock.name = "BottomNavBar"
	_bottom_dock.custom_minimum_size = Vector2(0.0, 160.0)
	var dock_sb: StyleBoxFlat = StyleBoxFlat.new()
	dock_sb.bg_color = UiTheme.SKY_DOCK
	dock_sb.border_color = UiTheme.GOLD_BRIGHT
	dock_sb.border_width_top = 4
	dock_sb.corner_radius_top_left = 30
	dock_sb.corner_radius_top_right = 30
	dock_sb.content_margin_left = 10
	dock_sb.content_margin_right = 10
	dock_sb.content_margin_top = 6
	dock_sb.content_margin_bottom = 8
	dock_sb.shadow_color = Color(0.02, 0.14, 0.38, 0.42)
	dock_sb.shadow_size = 14
	dock_sb.shadow_offset = Vector2(0.0, -4.0)
	dock_sb.anti_aliasing = true
	_bottom_dock.add_theme_stylebox_override("panel", dock_sb)
	parent.add_child(_bottom_dock)

	var dock_stack := Control.new()
	dock_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dock_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dock_stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_bottom_dock.add_child(dock_stack)

	# Subtle top sky gloss highlight bar
	UiTheme.add_top_gloss(dock_stack, 0.34, 24, 0.14, 12.0, 2.0)

	var hbox := HBoxContainer.new()
	hbox.name = "BottomNavButtons"
	hbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	hbox.add_theme_constant_override("separation", 6)
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	dock_stack.add_child(hbox)

	for item_var in NAV_DEFS:
		var item: Dictionary = item_var as Dictionary
		var tab_id: String = str(item.get("id", ""))
		var icon_path: String = str(item.get("icon", ""))

		var btn := Button.new()
		btn.name = tab_id
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.size_flags_vertical = Control.SIZE_SHRINK_END
		btn.custom_minimum_size = Vector2(120.0, 122.0)
		btn.icon = UiTheme.load_icon(icon_path)
		btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		btn.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		btn.expand_icon = true
		btn.add_theme_constant_override("icon_max_width", 56)
		btn.text = _tr(tab_id)
		btn.clip_text = false
		btn.pressed.connect(func() -> void:
			_play_sfx("ui_tab")
			open_tab(tab_id)
		)
		hbox.add_child(btn)
		_nav_buttons[tab_id] = btn

		# Notification dot overlay (non-blocking)
		if tab_id == "nav_rewards" or tab_id == "nav_tournaments":
			var badge_col: Color = UiTheme.EMERALD if tab_id == "nav_rewards" else UiTheme.RUBY
			var badge_txt: String = "!" if tab_id == "nav_rewards" else "1"
			var badge: PanelContainer = UiTheme.make_notif_badge(badge_txt, badge_col)
			badge.anchor_left = 1.0
			badge.anchor_right = 1.0
			badge.anchor_top = 0.0
			badge.anchor_bottom = 0.0
			badge.offset_left = -64.0
			badge.offset_right = -26.0
			badge.offset_top = 4.0
			badge.offset_bottom = 42.0
			badge.visible = false
			btn.add_child(badge)
			_nav_badges[tab_id] = badge


func _make_scroll_view(tab_id: String) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.name = "View_" + tab_id
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.visible = false
	_content_host.add_child(scroll)
	_views[tab_id] = scroll

	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 26)
	scroll.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 18)
	margin.add_child(vbox)
	return vbox


func _make_lobby_badge(
	node_name: String,
	icon_path: String,
	label_ar: String,
	label_en: String,
	top_col: Color,
	bottom_col: Color,
	badge_type: String,
	on_press: Callable
) -> Control:
	var wrap := Control.new()
	wrap.name = node_name
	wrap.custom_minimum_size = Vector2(156.0, 158.0)
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var btn := Button.new()
	btn.name = node_name + "_Btn"
	btn.set_anchors_preset(Control.PRESET_FULL_RECT)
	btn.flat = true
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	btn.pressed.connect(func() -> void:
		_play_sfx("ui_tap")
		on_press.call()
	)
	btn.button_down.connect(func() -> void:
		wrap.pivot_offset = wrap.size * 0.5
		wrap.scale = Vector2(0.92, 0.92)
	)
	btn.button_up.connect(func() -> void:
		wrap.pivot_offset = wrap.size * 0.5
		var tw := create_tween()
		tw.set_trans(Tween.TRANS_BACK)
		tw.set_ease(Tween.EASE_OUT)
		tw.tween_property(wrap, "scale", Vector2.ONE, 0.18)
	)
	wrap.add_child(btn)

	# Glossy 3D rounded square icon tile
	var tile_frame := PanelContainer.new()
	tile_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile_frame.anchor_left = 0.5
	tile_frame.anchor_right = 0.5
	tile_frame.anchor_top = 0.0
	tile_frame.anchor_bottom = 0.0
	tile_frame.offset_left = -59.0
	tile_frame.offset_right = 59.0
	tile_frame.offset_top = 10.0
	tile_frame.offset_bottom = 128.0
	var tile_sb := UiTheme.make_gloss_pill_style(
		bottom_col,
		UiTheme.GOLD_BRIGHT,
		bottom_col.darkened(0.45),
		28,
		4,
		5.0,
		4,
		4
	)
	tile_frame.add_theme_stylebox_override("panel", tile_sb)
	wrap.add_child(tile_frame)

	var tile_clip := Panel.new()
	tile_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile_clip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile_clip.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tile_clip.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	var clip_sb := StyleBoxFlat.new()
	clip_sb.bg_color = Color.WHITE
	clip_sb.set_corner_radius_all(23)
	clip_sb.anti_aliasing = true
	tile_clip.add_theme_stylebox_override("panel", clip_sb)
	tile_frame.add_child(tile_clip)

	var grad_rect := TextureRect.new()
	grad_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grad_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	grad_rect.texture = UiTheme.get_vertical_gradient(top_col, bottom_col)
	grad_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	grad_rect.stretch_mode = TextureRect.STRETCH_SCALE
	tile_clip.add_child(grad_rect)

	UiTheme.add_top_gloss(tile_clip, 0.48, 22, 0.30, 5.0, 3.0)

	var icon_rect := _make_icon_rect(icon_path, Vector2(86.0, 86.0))
	icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	icon_rect.offset_left = 6.0
	icon_rect.offset_right = -6.0
	icon_rect.offset_top = 4.0
	icon_rect.offset_bottom = -14.0
	tile_clip.add_child(icon_rect)

	# Overlapping crisp dark royal-blue label pill across bottom of tile
	var pill := PanelContainer.new()
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.anchor_left = 0.5
	pill.anchor_right = 0.5
	pill.anchor_top = 1.0
	pill.anchor_bottom = 1.0
	pill.offset_left = -74.0
	pill.offset_right = 74.0
	pill.offset_top = -42.0
	pill.offset_bottom = -4.0
	var pill_sb := UiTheme.make_gloss_pill_style(
		Color(0.05, 0.22, 0.60, 0.96),
		Color(0.95, 0.98, 1.0, 0.92),
		Color(0.02, 0.08, 0.26, 0.65),
		18,
		2,
		3.0,
		10,
		2
	)
	pill.add_theme_stylebox_override("panel", pill_sb)
	wrap.add_child(pill)

	var lbl := Label.new()
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.text = label_ar if _is_ar() else label_en
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UiTheme.style_label(lbl, 20, UiTheme.TEXT_WHITE, true, UiTheme.ROYAL_BLUE_DEEP, 0)
	pill.add_child(lbl)

	# Optional red '!' notification badge at top-right corner
	var notif: PanelContainer = null
	if not badge_type.is_empty():
		notif = UiTheme.make_notif_badge("!", UiTheme.RUBY)
		notif.anchor_left = 1.0
		notif.anchor_right = 1.0
		notif.anchor_top = 0.0
		notif.anchor_bottom = 0.0
		notif.offset_left = -46.0
		notif.offset_right = -10.0
		notif.offset_top = 0.0
		notif.offset_bottom = 36.0
		notif.visible = false
		wrap.add_child(notif)

	_home_badges.append({
		"lbl": lbl,
		"label_ar": label_ar,
		"label_en": label_en,
		"notif": notif,
		"badge_type": badge_type,
	})
	return wrap


func _build_home_view() -> void:
	# Full-screen locked living lobby (ZERO scrolling into empty dark void!)
	_view_home_root = Control.new()
	_view_home_root.name = "View_nav_home"
	_view_home_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_view_home_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Keep physical left/right symmetry around the center Pharaoh Lion in both AR and EN
	_view_home_root.layout_direction = Control.LAYOUT_DIRECTION_LTR
	_content_host.add_child(_view_home_root)
	_views["nav_home"] = _view_home_root

	# 1. Floating official approved 3D EGYSMASH logo in the bright upper sky
	_view_home_logo = TextureRect.new()
	_view_home_logo.name = "OfficialLogo"
	_view_home_logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view_home_logo.texture = UiTheme.load_icon(LOGO_PATH)
	_view_home_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_view_home_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_view_home_logo.anchor_left = 0.5
	_view_home_logo.anchor_right = 0.5
	_view_home_logo.anchor_top = 0.0
	_view_home_logo.anchor_bottom = 0.0
	_view_home_logo.offset_left = -252.0
	_view_home_logo.offset_right = 252.0
	_view_home_logo.offset_top = 2.0
	_view_home_logo.offset_bottom = 286.0
	_view_home_root.add_child(_view_home_logo)

	# 2. Left Edge Glossy 3D Action Column
	var left_col := VBoxContainer.new()
	left_col.name = "HomeLeftBadges"
	left_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_col.anchor_left = 0.0
	left_col.anchor_right = 0.0
	left_col.anchor_top = 0.0
	left_col.anchor_bottom = 0.0
	left_col.offset_left = 18.0
	left_col.offset_right = 174.0
	left_col.offset_top = 34.0
	left_col.add_theme_constant_override("separation", 18)
	_view_home_root.add_child(left_col)

	left_col.add_child(_make_lobby_badge(
		"BadgeMissions",
		"res://assets/icons/ico_missions.png",
		"المهام",
		"Missions",
		UiTheme.CYAN_TILE,
		UiTheme.CYAN_TILE_DARK,
		"rewards",
		func() -> void: open_tab("nav_rewards")
	))
	left_col.add_child(_make_lobby_badge(
		"BadgeWheel",
		"res://assets/icons/ico_trophy.png",
		"عجلة الحظ",
		"Wheel",
		UiTheme.AMETHYST.lightened(0.14),
		UiTheme.AMETHYST_DARK,
		"",
		func() -> void: open_tab("nav_tournaments")
	))
	left_col.add_child(_make_lobby_badge(
		"BadgeHeroes",
		"res://assets/icons/hero_young_pharaoh.png",
		"الأبطال",
		"Heroes",
		UiTheme.ROYAL_BLUE_LIGHT,
		UiTheme.ROYAL_BLUE_DARK,
		"",
		func() -> void:
			_active_collection_subtab = "skins"
			open_tab("nav_collection")
	))

	# 3. Right Edge Glossy 3D Action Column
	var right_col := VBoxContainer.new()
	right_col.name = "HomeRightBadges"
	right_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_col.anchor_left = 1.0
	right_col.anchor_right = 1.0
	right_col.anchor_top = 0.0
	right_col.anchor_bottom = 0.0
	right_col.offset_left = -174.0
	right_col.offset_right = -18.0
	right_col.offset_top = 34.0
	right_col.add_theme_constant_override("separation", 18)
	_view_home_root.add_child(right_col)

	right_col.add_child(_make_lobby_badge(
		"BadgeDailyGift",
		"res://assets/icons/ico_gift.png",
		"هدية يومية",
		"Daily Gift",
		UiTheme.ROSE_GIFT,
		UiTheme.ROSE_GIFT_DARK,
		"wheel",
		func() -> void: open_tab("nav_tournaments")
	))
	right_col.add_child(_make_lobby_badge(
		"BadgeSeason1",
		"res://assets/icons/ico_eye_horus.png",
		"الموسم 1",
		"Season 1",
		UiTheme.AMBER_TILE,
		UiTheme.AMBER_TILE_DARK,
		"season",
		func() -> void: open_tab("nav_rewards")
	))
	right_col.add_child(_make_lobby_badge(
		"BadgeWorkshop",
		"res://assets/icons/cannon_royal_gold.png",
		"الورشة",
		"Workshop",
		UiTheme.EMERALD_BRIGHT,
		UiTheme.EMERALD_DARK,
		"",
		func() -> void:
			_active_collection_subtab = "cannon"
			open_tab("nav_collection")
	))

	# 4. Lower Hero Action Zone (floating cleanly over the grass above the sky-blue dock)
	var bottom_zone := VBoxContainer.new()
	bottom_zone.name = "HomeActionZone"
	bottom_zone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_zone.anchor_left = 0.0
	bottom_zone.anchor_right = 1.0
	bottom_zone.anchor_top = 1.0
	bottom_zone.anchor_bottom = 1.0
	bottom_zone.offset_left = 36.0
	bottom_zone.offset_right = -36.0
	bottom_zone.offset_top = -328.0
	bottom_zone.offset_bottom = -20.0
	bottom_zone.alignment = BoxContainer.ALIGNMENT_END
	bottom_zone.add_theme_constant_override("separation", 14)
	_view_home_root.add_child(bottom_zone)

	# 4a. Compact Frosted Translucent Stats & Mini Season XP Pill
	var stats_pill := PanelContainer.new()
	stats_pill.name = "HomeFrostedStatsPill"
	stats_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stats_pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	stats_pill.add_theme_stylebox_override("panel", UiTheme.make_gloss_pill_style(
		UiTheme.FROSTED_PILL_BG,
		UiTheme.GOLD_BRIGHT,
		Color(0.02, 0.10, 0.28, 0.48),
		28,
		2,
		3.0,
		24,
		8
	))
	bottom_zone.add_child(stats_pill)

	var stats_vbox := VBoxContainer.new()
	stats_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stats_vbox.add_theme_constant_override("separation", 4)
	stats_pill.add_child(stats_vbox)

	var stats_row := HBoxContainer.new()
	stats_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stats_row.alignment = BoxContainer.ALIGNMENT_CENTER
	stats_row.add_theme_constant_override("separation", 10)
	stats_vbox.add_child(stats_row)

	_home_hero_portrait = _make_icon_rect("res://assets/icons/hero_young_pharaoh.png", Vector2(30.0, 30.0))
	stats_row.add_child(_home_hero_portrait)

	_lbl_home_title = Label.new()
	_lbl_home_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiTheme.style_label(_lbl_home_title, 19, UiTheme.TEXT_GOLD, true, UiTheme.ROYAL_BLUE_DEEP, 3)
	stats_row.add_child(_lbl_home_title)

	stats_row.add_child(_make_icon_rect("res://assets/icons/ico_star.png", Vector2(24.0, 24.0)))

	_lbl_home_stats = Label.new()
	_lbl_home_stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiTheme.style_label(_lbl_home_stats, 19, UiTheme.TEXT_WHITE, true, UiTheme.ROYAL_BLUE_DEEP, 3)
	stats_row.add_child(_lbl_home_stats)

	var xp_row := HBoxContainer.new()
	xp_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	xp_row.alignment = BoxContainer.ALIGNMENT_CENTER
	xp_row.add_theme_constant_override("separation", 10)
	stats_vbox.add_child(xp_row)

	_lbl_home_xp = Label.new()
	_lbl_home_xp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiTheme.style_label(_lbl_home_xp, 15, UiTheme.TEXT_MUTED, true, UiTheme.ROYAL_BLUE_DEEP, 2)
	xp_row.add_child(_lbl_home_xp)

	_home_xp_bar = ProgressBar.new()
	_home_xp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_home_xp_bar.custom_minimum_size = Vector2(220.0, 12.0)
	_home_xp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_home_xp_bar.show_percentage = false
	UiTheme.apply_progress_style(_home_xp_bar, UiTheme.RICH_GOLD)
	xp_row.add_child(_home_xp_bar)

	# 4b. Sleek Glossy Royal-Blue + Gold Kingdom 3D Banner Pill
	var king_center := CenterContainer.new()
	king_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_zone.add_child(king_center)

	_btn_kingdom_banner = Button.new()
	_btn_kingdom_banner.name = "BtnKingdom3DBanner"
	_btn_kingdom_banner.custom_minimum_size = Vector2(740.0, 96.0)
	UiTheme.apply_3d_button(_btn_kingdom_banner, UiTheme.ROYAL_BLUE, UiTheme.GOLD_BRIGHT, 24, 48, 22, 10, 4)
	_btn_kingdom_banner.pressed.connect(func() -> void:
		_play_sfx("ui_tap")
		open_tab("nav_kingdom")
	)
	_btn_kingdom_banner.button_down.connect(func() -> void:
		_btn_kingdom_banner.pivot_offset = _btn_kingdom_banner.size * 0.5
		_btn_kingdom_banner.scale = Vector2(0.96, 0.96)
	)
	_btn_kingdom_banner.button_up.connect(func() -> void:
		_btn_kingdom_banner.scale = Vector2.ONE
	)
	king_center.add_child(_btn_kingdom_banner)

	UiTheme.add_top_gloss(_btn_kingdom_banner, 0.44, 42, 0.22, 18.0, 5.0)

	var king_content := HBoxContainer.new()
	king_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	king_content.set_anchors_preset(Control.PRESET_FULL_RECT)
	king_content.offset_left = 26.0
	king_content.offset_right = -26.0
	king_content.alignment = BoxContainer.ALIGNMENT_CENTER
	king_content.add_theme_constant_override("separation", 18)
	_btn_kingdom_banner.add_child(king_content)

	king_content.add_child(_make_icon_rect("res://assets/icons/nav_kingdom.png", Vector2(70.0, 70.0)))

	var king_text_v := VBoxContainer.new()
	king_text_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	king_text_v.alignment = BoxContainer.ALIGNMENT_CENTER
	king_text_v.add_theme_constant_override("separation", 0)
	king_content.add_child(king_text_v)

	_lbl_kingdom_banner_title = Label.new()
	_lbl_kingdom_banner_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lbl_kingdom_banner_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.style_label(_lbl_kingdom_banner_title, 27, UiTheme.GOLD_BRIGHT, true, UiTheme.ROYAL_BLUE_DEEP, 0)
	king_text_v.add_child(_lbl_kingdom_banner_title)

	_lbl_kingdom_banner_sub = Label.new()
	_lbl_kingdom_banner_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lbl_kingdom_banner_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.style_label(_lbl_kingdom_banner_sub, 19, UiTheme.TEXT_WHITE, true, UiTheme.ROYAL_BLUE_DEEP, 0)
	king_text_v.add_child(_lbl_kingdom_banner_sub)

	# 4c. Giant Premium 3D Glossy Emerald Play Pill
	var play_center := CenterContainer.new()
	play_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_zone.add_child(play_center)

	_btn_play = Button.new()
	_btn_play.name = "BtnPlayLevel"
	_btn_play.custom_minimum_size = Vector2(700.0, 114.0)
	var play_normal := UiTheme.make_gloss_pill_style(
		UiTheme.EMERALD,
		UiTheme.GOLD_BRIGHT,
		UiTheme.EMERALD_DARK,
		57,
		4,
		8.0,
		28,
		14
	)
	var play_hover := UiTheme.make_gloss_pill_style(
		UiTheme.EMERALD_BRIGHT,
		UiTheme.GOLD_BRIGHT,
		UiTheme.EMERALD_DARK,
		57,
		4,
		8.0,
		28,
		14
	)
	var play_pressed := UiTheme.make_gloss_pill_style(
		UiTheme.EMERALD.darkened(0.08),
		UiTheme.GOLD_BRIGHT,
		UiTheme.EMERALD_DARK,
		57,
		4,
		3.0,
		28,
		14
	)
	_btn_play.add_theme_stylebox_override("normal", play_normal)
	_btn_play.add_theme_stylebox_override("hover", play_hover)
	_btn_play.add_theme_stylebox_override("focus", play_hover)
	_btn_play.add_theme_stylebox_override("pressed", play_pressed)
	_btn_play.pressed.connect(func() -> void:
		_play_sfx("ui_play")
		launch_arena(-1)
	)
	_btn_play.button_down.connect(func() -> void:
		_btn_play.pivot_offset = _btn_play.size * 0.5
		_btn_play.scale = Vector2(0.95, 0.95)
	)
	_btn_play.button_up.connect(func() -> void:
		_btn_play.scale = Vector2.ONE
	)
	play_center.add_child(_btn_play)

	# Upper specular sheen inside Play pill
	UiTheme.add_top_gloss(_btn_play, 0.46, 48, 0.28, 22.0, 6.0)

	# Crisp Black-weight pure-white text drawn ABOVE sheen
	_lbl_play_text = Label.new()
	_lbl_play_text.name = "LblPlayText"
	_lbl_play_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lbl_play_text.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lbl_play_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_play_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lbl_play_text.add_theme_font_size_override("font_size", 46)
	_lbl_play_text.add_theme_color_override("font_color", UiTheme.TEXT_WHITE)
	_lbl_play_text.add_theme_color_override("font_shadow_color", Color(0.02, 0.30, 0.12, 0.90))
	_lbl_play_text.add_theme_constant_override("shadow_offset_x", 0)
	_lbl_play_text.add_theme_constant_override("shadow_offset_y", 4)
	_lbl_play_text.add_theme_constant_override("shadow_outline_size", 8)
	_lbl_play_text.add_theme_constant_override("outline_size", 0)
	var play_font: Font = UiTheme.get_cairo_bold(900)
	if play_font != null:
		_lbl_play_text.add_theme_font_override("font", play_font)
	_btn_play.add_child(_lbl_play_text)


func _build_rewards_view() -> void:
	_view_rewards_content = _make_scroll_view("nav_rewards")


func _build_tournaments_view() -> void:
	_view_tournaments_content = _make_scroll_view("nav_tournaments")


func _build_kingdom_view() -> void:
	_view_kingdom_host = Control.new()
	_view_kingdom_host.name = "View_nav_kingdom"
	_view_kingdom_host.set_anchors_preset(Control.PRESET_FULL_RECT)
	_view_kingdom_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view_kingdom_host.visible = false
	_content_host.add_child(_view_kingdom_host)
	_views["nav_kingdom"] = _view_kingdom_host


func _build_collection_view() -> void:
	_view_collection_content = _make_scroll_view("nav_collection")


func _make_banner_card(img_path: String, title: String, subtitle: String, height: float = 235.0, icon_path: String = "", top_crop: bool = false) -> PanelContainer:
	var frame := UiTheme.make_clipped_image(img_path, Vector2(0.0, height), 28, UiTheme.GOLD_BRIGHT, 4, TextureRect.STRETCH_KEEP_ASPECT_COVERED)
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var clip: Panel = frame.get_child(0) as Panel
	if clip != null:
		if top_crop:
			var tex_rect: TextureRect = clip.get_node_or_null("ClippedTexture") as TextureRect
			if tex_rect != null:
				# Expand bottom slightly so keep-aspect-covered shows top of image (character heads/ears)
				tex_rect.anchor_left = 0.0
				tex_rect.anchor_right = 1.0
				tex_rect.anchor_top = 0.0
				tex_rect.anchor_bottom = 1.55
				tex_rect.offset_left = 0.0
				tex_rect.offset_right = 0.0
				tex_rect.offset_top = 0.0
				tex_rect.offset_bottom = 0.0
		# Bottom rich blue scrim for high-contrast crisp typography
		var scrim := TextureRect.new()
		scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
		scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
		scrim.texture = UiTheme.get_vertical_gradient(Color(0.04, 0.14, 0.40, 0.02), Color(0.04, 0.14, 0.40, 0.88))
		scrim.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		scrim.stretch_mode = TextureRect.STRETCH_SCALE
		clip.add_child(scrim)

		var overlay_row := HBoxContainer.new()
		overlay_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		overlay_row.anchor_left = 0.0
		overlay_row.anchor_right = 1.0
		overlay_row.anchor_top = 1.0
		overlay_row.anchor_bottom = 1.0
		overlay_row.offset_left = 24.0
		overlay_row.offset_right = -24.0
		overlay_row.offset_top = -104.0
		overlay_row.offset_bottom = -16.0
		overlay_row.add_theme_constant_override("separation", 14)
		overlay_row.alignment = BoxContainer.ALIGNMENT_BEGIN
		clip.add_child(overlay_row)

		if not icon_path.is_empty():
			overlay_row.add_child(_make_icon_rect(icon_path, Vector2(68.0, 68.0)))

		var tv := VBoxContainer.new()
		tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.alignment = BoxContainer.ALIGNMENT_END
		tv.add_theme_constant_override("separation", 2)
		overlay_row.add_child(tv)

		var t_lbl := Label.new()
		t_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		t_lbl.text = title
		UiTheme.style_label(t_lbl, 31, UiTheme.TEXT_GOLD, true, UiTheme.ROYAL_BLUE_DEEP, 0)
		tv.add_child(t_lbl)

		if not subtitle.is_empty():
			var s_lbl := Label.new()
			s_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			s_lbl.text = subtitle
			UiTheme.style_label(s_lbl, 20, UiTheme.TEXT_WHITE, true, UiTheme.ROYAL_BLUE_DEEP, 0)
			tv.add_child(s_lbl)

	return frame


func _build_modals() -> void:
	_modal_backdrop = ColorRect.new()
	_modal_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_modal_backdrop.color = Color(0.03, 0.09, 0.24, 0.72)
	_modal_backdrop.visible = false
	add_child(_modal_backdrop)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_modal_backdrop.add_child(center)

	# Refill Hearts Modal
	_refill_modal = PanelContainer.new()
	_refill_modal.custom_minimum_size = Vector2(580.0, 0.0)
	_refill_modal.add_theme_stylebox_override("panel", UiTheme.make_panel_style(UiTheme.CARD_BG, UiTheme.GOLD_BRIGHT, 30, 4, 28, 28))
	_refill_modal.visible = false
	center.add_child(_refill_modal)

	var rf_vbox := VBoxContainer.new()
	rf_vbox.add_theme_constant_override("separation", 18)
	_refill_modal.add_child(rf_vbox)

	var rf_ico_center := CenterContainer.new()
	rf_vbox.add_child(rf_ico_center)
	rf_ico_center.add_child(_make_icon_rect("res://assets/icons/ico_heart.png", Vector2(96.0, 96.0)))

	_lbl_refill_msg = Label.new()
	_lbl_refill_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_refill_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiTheme.style_label(_lbl_refill_msg, 26, UiTheme.TEXT_WHITE, true)
	rf_vbox.add_child(_lbl_refill_msg)

	_btn_refill_confirm = Button.new()
	_btn_refill_confirm.custom_minimum_size = Vector2(0.0, 78.0)
	UiTheme.apply_3d_button(_btn_refill_confirm, UiTheme.EMERALD, UiTheme.GOLD_BRIGHT, 24, 26, 20, 10, 3)
	_btn_refill_confirm.pressed.connect(func() -> void:
		var gs: Node = _gs()
		if gs != null and gs.call("refill_hearts_with_gold", 250):
			_play_sfx("ui_reward")
			_close_modals()
			refresh_all()
		else:
			_refresh_refill_modal()
	)
	rf_vbox.add_child(_btn_refill_confirm)

	_btn_refill_close = Button.new()
	_btn_refill_close.custom_minimum_size = Vector2(0.0, 64.0)
	UiTheme.apply_3d_button(_btn_refill_close, UiTheme.ROYAL_BLUE, UiTheme.GOLD_BRIGHT, 22, 22, 20, 10, 3)
	_btn_refill_close.pressed.connect(_close_modals)
	rf_vbox.add_child(_btn_refill_close)

	# Settings Modal
	_settings_modal = PanelContainer.new()
	_settings_modal.custom_minimum_size = Vector2(580.0, 0.0)
	_settings_modal.add_theme_stylebox_override("panel", UiTheme.make_panel_style(UiTheme.CARD_BG, UiTheme.GOLD_BRIGHT, 30, 4, 28, 28))
	_settings_modal.visible = false
	center.add_child(_settings_modal)

	var st_vbox := VBoxContainer.new()
	st_vbox.add_theme_constant_override("separation", 18)
	_settings_modal.add_child(st_vbox)

	_lbl_settings_title = Label.new()
	_lbl_settings_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.style_label(_lbl_settings_title, 34, UiTheme.TEXT_GOLD, true)
	st_vbox.add_child(_lbl_settings_title)

	_btn_sound_toggle = Button.new()
	_btn_sound_toggle.custom_minimum_size = Vector2(0.0, 74.0)
	UiTheme.apply_3d_button(_btn_sound_toggle, UiTheme.ROYAL_BLUE, UiTheme.GOLD_BRIGHT, 24, 24, 20, 10, 3)
	_btn_sound_toggle.pressed.connect(func() -> void:
		var gs: Node = _gs()
		if gs != null:
			var is_muted: bool = bool(gs.call("toggle_muted"))
			var sfx: Node = _sfx()
			if sfx != null and sfx.has_method("set_muted"):
				sfx.call("set_muted", is_muted)
		_refresh_settings_modal()
	)
	st_vbox.add_child(_btn_sound_toggle)

	var lang_row := HBoxContainer.new()
	lang_row.add_theme_constant_override("separation", 12)
	st_vbox.add_child(lang_row)

	_btn_modal_lang_ar = Button.new()
	_btn_modal_lang_ar.text = "العربية (RTL)"
	_btn_modal_lang_ar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_modal_lang_ar.custom_minimum_size = Vector2(0.0, 68.0)
	UiTheme.apply_3d_button(_btn_modal_lang_ar, UiTheme.ROYAL_BLUE_DARK, UiTheme.GOLD_BRIGHT, 22, 22, 16, 10, 3)
	_btn_modal_lang_ar.pressed.connect(func() -> void:
		set_language("ar")
		_refresh_settings_modal()
	)
	lang_row.add_child(_btn_modal_lang_ar)

	_btn_modal_lang_en = Button.new()
	_btn_modal_lang_en.text = "English (LTR)"
	_btn_modal_lang_en.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_modal_lang_en.custom_minimum_size = Vector2(0.0, 68.0)
	UiTheme.apply_3d_button(_btn_modal_lang_en, UiTheme.ROYAL_BLUE_DARK, UiTheme.GOLD_BRIGHT, 22, 22, 16, 10, 3)
	_btn_modal_lang_en.pressed.connect(func() -> void:
		set_language("en")
		_refresh_settings_modal()
	)
	lang_row.add_child(_btn_modal_lang_en)

	_btn_settings_close = Button.new()
	_btn_settings_close.custom_minimum_size = Vector2(0.0, 68.0)
	UiTheme.apply_3d_button(_btn_settings_close, UiTheme.EMERALD, UiTheme.GOLD_BRIGHT, 24, 24, 20, 10, 3)
	_btn_settings_close.pressed.connect(_close_modals)
	st_vbox.add_child(_btn_settings_close)


func _build_splash_overlay() -> void:
	_splash_overlay = Control.new()
	_splash_overlay.name = "SplashOverlay"
	_splash_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_splash_overlay.visible = not _splash_dismissed
	add_child(_splash_overlay)

	var splash_bg := ColorRect.new()
	splash_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	splash_bg.color = UiTheme.ROYAL_BLUE_DEEP
	_splash_overlay.add_child(splash_bg)

	var art_rect := TextureRect.new()
	art_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	art_rect.texture = UiTheme.load_icon(LOADING_MASCOT_PATH)
	art_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_splash_overlay.add_child(art_rect)

	# Place official EGYSMASH logo cleanly inside the top royal-blue hieroglyphic banner slot
	var logo := _make_icon_rect(LOGO_PATH, Vector2(560.0, 314.0))
	logo.anchor_left = 0.5
	logo.anchor_right = 0.5
	logo.anchor_top = 0.0
	logo.anchor_bottom = 0.0
	logo.offset_left = -280.0
	logo.offset_right = 280.0
	logo.offset_top = 74.0
	logo.offset_bottom = 388.0
	_splash_overlay.add_child(logo)

	var btn_skip := Button.new()
	btn_skip.text = "ابدأ اللعب • Play"
	btn_skip.anchor_left = 0.5
	btn_skip.anchor_right = 0.5
	btn_skip.anchor_top = 1.0
	btn_skip.anchor_bottom = 1.0
	btn_skip.offset_left = -220.0
	btn_skip.offset_right = 220.0
	btn_skip.offset_top = -170.0
	btn_skip.offset_bottom = -78.0
	UiTheme.apply_3d_button(btn_skip, UiTheme.EMERALD, UiTheme.GOLD_BRIGHT, 30, 46, 28, 12, 4)
	btn_skip.pressed.connect(skip_splash)
	_splash_overlay.add_child(btn_skip)


func skip_splash() -> void:
	_splash_dismissed = true
	if _splash_timer != null and not _splash_timer.is_stopped():
		_splash_timer.stop()
	if _splash_overlay != null:
		_splash_overlay.visible = false


func _normalize_tab_id(tab_id: String) -> String:
	match tab_id:
		"rewards", "nav_rewards":
			return "nav_rewards"
		"tournaments", "nav_tournaments":
			return "nav_tournaments"
		"kingdom", "nav_kingdom":
			return "nav_kingdom"
		"collection", "nav_collection":
			return "nav_collection"
		_:
			return "nav_home"


func _sync_background_visibility() -> void:
	var arena_running: bool = (_active_arena != null)
	if arena_running or _active_tab == "nav_kingdom":
		if _bg_rect != null:
			_bg_rect.visible = false
		if _home_bg_clip != null:
			_home_bg_clip.visible = false
		if _subscreen_bg != null:
			_subscreen_bg.visible = false
	elif _active_tab == "nav_home":
		if _bg_rect != null:
			_bg_rect.visible = true
		if _home_bg_clip != null:
			_home_bg_clip.visible = true
		if _subscreen_bg != null:
			_subscreen_bg.visible = false
	else:
		if _bg_rect != null:
			_bg_rect.visible = true
		if _home_bg_clip != null:
			_home_bg_clip.visible = false
		if _subscreen_bg != null:
			_subscreen_bg.visible = true


func open_tab(tab_id: String) -> void:
	var norm_id: String = _normalize_tab_id(tab_id)
	_active_tab = norm_id

	for key_var in _views.keys():
		var k: String = str(key_var)
		var v: Control = _views[k] as Control
		if v != null:
			v.visible = (k == norm_id)

	if norm_id == "nav_kingdom":
		if _shell_chrome != null:
			_shell_chrome.visible = false
		_sync_background_visibility()
		_ensure_kingdom_mounted()
	else:
		if _shell_chrome != null and _active_arena == null:
			_shell_chrome.visible = true
		_sync_background_visibility()
		_detach_kingdom_node()

	_update_top_bar_chrome()
	_refresh_nav_styles()
	_refresh_active_view()


func toggle_language() -> void:
	var next_lang: String = "en" if _is_ar() else "ar"
	set_language(next_lang)


func set_language(lang: String) -> void:
	var norm: String = "en" if lang == "en" else "ar"
	var loc: Node = _loc()
	if loc != null and loc.has_method("apply_language"):
		loc.call("apply_language", norm)
	else:
		var gs: Node = _gs()
		if gs != null and gs.has_method("set_language"):
			gs.call("set_language", norm)
	_apply_language_direction()
	refresh_all()


func _apply_language_direction() -> void:
	UiTheme.apply_rtl_layout(_shell_chrome, _is_ar())
	if _view_home_root != null:
		_view_home_root.layout_direction = Control.LAYOUT_DIRECTION_LTR
	if _refill_modal != null:
		UiTheme.apply_rtl_layout(_refill_modal, _is_ar())
	if _settings_modal != null:
		UiTheme.apply_rtl_layout(_settings_modal, _is_ar())


func _on_game_state_changed() -> void:
	refresh_all()


func _on_language_changed(_lang: String) -> void:
	_apply_language_direction()
	refresh_all()


func refresh_all() -> void:
	_refresh_top_bar()
	_refresh_nav_styles()
	_refresh_badges()
	_refresh_active_view()
	if _refill_modal != null and _refill_modal.visible:
		_refresh_refill_modal()
	if _settings_modal != null and _settings_modal.visible:
		_refresh_settings_modal()


func _refresh_top_bar() -> void:
	var gs: Node = _gs()
	var hearts: int = int(gs.get("hearts")) if gs != null else 5
	var max_hearts: int = 5
	var gems: int = int(gs.get("gems")) if gs != null else 45
	var gold: int = int(gs.get("gold")) if gs != null else 2500

	if _lbl_hearts != null:
		if hearts >= max_hearts:
			_lbl_hearts.text = "%d/%d" % [hearts, max_hearts]
		else:
			var rem: int = int(gs.call("get_heart_regen_remaining_sec")) if gs != null else 0
			var mins: int = rem / 60
			var secs: int = rem % 60
			_lbl_hearts.text = "%d/%d %02d:%02d" % [hearts, max_hearts, mins, secs]
	if _lbl_gems != null:
		_lbl_gems.text = UiTheme.format_int(gems)
	if _lbl_gold != null:
		_lbl_gold.text = UiTheme.format_int(gold)
	if _btn_lang != null:
		_btn_lang.text = _tr("lang_btn")
	if _btn_arena_back != null:
		_btn_arena_back.text = _tr("back_home")
	if _avatar_tex != null and gs != null:
		var equipped_skin: String = str(gs.get("equipped_skin"))
		var skin_entry: Dictionary = _find_entry("skins", equipped_skin)
		var portrait_path: String = str(skin_entry.get("icon", "res://assets/icons/hero_young_pharaoh.png"))
		_avatar_tex.texture = UiTheme.load_icon(portrait_path)


func _refresh_badges() -> void:
	var rewards_ready: bool = _has_claimable_season_tier() or _has_claimable_mission()
	var season_ready: bool = _has_claimable_season_tier()
	var wheel_ready: bool = _can_spin_wheel()

	if _nav_badges.has("nav_rewards"):
		(_nav_badges["nav_rewards"] as PanelContainer).visible = rewards_ready
	if _nav_badges.has("nav_tournaments"):
		(_nav_badges["nav_tournaments"] as PanelContainer).visible = wheel_ready

	for entry_var in _home_badges:
		var entry: Dictionary = entry_var as Dictionary
		var lbl: Label = entry.get("lbl", null) as Label
		if lbl != null:
			lbl.text = str(entry["label_ar"] if _is_ar() else entry["label_en"])
		var notif: PanelContainer = entry.get("notif", null) as PanelContainer
		if notif != null:
			var btype: String = str(entry.get("badge_type", ""))
			if btype == "wheel":
				notif.visible = wheel_ready
			elif btype == "season":
				notif.visible = season_ready
			elif btype == "rewards":
				notif.visible = rewards_ready


func _refresh_nav_styles() -> void:
	for tab_id_var in _nav_buttons.keys():
		var tab_id: String = str(tab_id_var)
		var btn: Button = _nav_buttons[tab_id] as Button
		if btn == null:
			continue
		btn.text = _tr(tab_id)
		var active: bool = (tab_id == _active_tab)
		var f: Font = UiTheme.get_cairo_bold(800)
		if f != null:
			btn.add_theme_font_override("font", f)

		if active:
			btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
			btn.custom_minimum_size = Vector2(128.0, 146.0)
			btn.add_theme_constant_override("icon_max_width", 70)
			var act_sb := StyleBoxFlat.new()
			act_sb.bg_color = UiTheme.SKY_DOCK_ACTIVE
			act_sb.border_color = Color(1.0, 0.96, 0.78)
			act_sb.border_width_left = 3
			act_sb.border_width_top = 4
			act_sb.border_width_right = 3
			act_sb.border_width_bottom = 3
			act_sb.corner_radius_top_left = 34
			act_sb.corner_radius_top_right = 34
			act_sb.corner_radius_bottom_left = 18
			act_sb.corner_radius_bottom_right = 18
			act_sb.content_margin_left = 4
			act_sb.content_margin_right = 4
			act_sb.content_margin_top = 6
			act_sb.content_margin_bottom = 6
			act_sb.shadow_color = Color(0.22, 0.78, 1.0, 0.48)
			act_sb.shadow_size = 10
			act_sb.shadow_offset = Vector2(0.0, -2.0)
			act_sb.anti_aliasing = true
			btn.add_theme_stylebox_override("normal", act_sb)
			btn.add_theme_stylebox_override("hover", act_sb)
			btn.add_theme_stylebox_override("pressed", act_sb)
			btn.add_theme_stylebox_override("focus", act_sb)
			btn.add_theme_font_size_override("font_size", 22)
		else:
			btn.size_flags_vertical = Control.SIZE_SHRINK_END
			btn.custom_minimum_size = Vector2(120.0, 124.0)
			btn.add_theme_constant_override("icon_max_width", 58)
			var idle_sb := StyleBoxFlat.new()
			idle_sb.bg_color = Color(0.05, 0.40, 0.78, 0.22)
			idle_sb.border_color = Color(0.75, 0.92, 1.0, 0.28)
			idle_sb.border_width_left = 1
			idle_sb.border_width_right = 1
			idle_sb.corner_radius_top_left = 20
			idle_sb.corner_radius_top_right = 20
			idle_sb.corner_radius_bottom_left = 14
			idle_sb.corner_radius_bottom_right = 14
			idle_sb.content_margin_left = 4
			idle_sb.content_margin_right = 4
			idle_sb.content_margin_top = 8
			idle_sb.content_margin_bottom = 6
			idle_sb.anti_aliasing = true
			var hover_sb := idle_sb.duplicate() as StyleBoxFlat
			hover_sb.bg_color = Color(0.16, 0.58, 0.96, 0.48)
			btn.add_theme_stylebox_override("normal", idle_sb)
			btn.add_theme_stylebox_override("hover", hover_sb)
			btn.add_theme_stylebox_override("pressed", hover_sb)
			btn.add_theme_stylebox_override("focus", hover_sb)
			btn.add_theme_font_size_override("font_size", 20)

		btn.add_theme_color_override("font_color", UiTheme.TEXT_WHITE)
		btn.add_theme_color_override("font_hover_color", UiTheme.TEXT_WHITE)
		btn.add_theme_color_override("font_pressed_color", UiTheme.TEXT_GOLD)
		btn.add_theme_color_override("font_outline_color", Color(0.04, 0.20, 0.56))
		btn.add_theme_constant_override("outline_size", 0)


func _refresh_active_view() -> void:
	match _active_tab:
		"nav_home":
			_refresh_home_view()
		"nav_rewards":
			_rebuild_rewards_view()
		"nav_tournaments":
			_rebuild_tournaments_view()
		"nav_kingdom":
			_ensure_kingdom_mounted()
		"nav_collection":
			_rebuild_collection_view()


func _refresh_home_view() -> void:
	var gs: Node = _gs()
	var current_lv: int = int(gs.get("current_level")) if gs != null else 1
	var season_xp: int = int(gs.get("season_xp")) if gs != null else 0
	var stars_dict: Dictionary = gs.get("level_stars") as Dictionary if gs != null and typeof(gs.get("level_stars")) == TYPE_DICTIONARY else {}
	var total_stars: int = 0
	for k in stars_dict.keys():
		total_stars += int(stars_dict[k])

	var equipped_skin: String = str(gs.get("equipped_skin")) if gs != null else "pharaoh_default"
	var skin_entry: Dictionary = _find_entry("skins", equipped_skin)
	var portrait_path: String = str(skin_entry.get("icon", "res://assets/icons/hero_young_pharaoh.png"))
	if _home_hero_portrait != null:
		_home_hero_portrait.texture = UiTheme.load_icon(portrait_path)

	if _lbl_home_title != null:
		var skin_name: String = str(skin_entry.get("name_ar" if _is_ar() else "name_en", "EGYSMASH"))
		_lbl_home_title.text = skin_name

	if _lbl_home_stats != null:
		if _is_ar():
			_lbl_home_stats.text = "الدور %d  •  النجوم %d  •  الموسم 1" % [current_lv, total_stars]
		else:
			_lbl_home_stats.text = "Level %d  •  Stars %d  •  Season 1" % [current_lv, total_stars]

	var season_dict: Dictionary = _catalog.get("season", {}) as Dictionary
	var max_xp: int = maxi(100, int(season_dict.get("max_xp", 600)))
	if _home_xp_bar != null:
		_home_xp_bar.max_value = float(max_xp)
		_home_xp_bar.value = clampf(float(season_xp), 0.0, float(max_xp))
	if _lbl_home_xp != null:
		_lbl_home_xp.text = "%d / %d XP" % [season_xp, max_xp]

	if _lbl_kingdom_banner_title != null:
		_lbl_kingdom_banner_title.text = "مملكة إيجي سماش 3D" if _is_ar() else "EGYSMASH Kingdom 3D"
	if _lbl_kingdom_banner_sub != null:
		_lbl_kingdom_banner_sub.text = "استكشف المدينة وابنِ مملكتك" if _is_ar() else "Explore the city & build your kingdom"

	if _lbl_play_text != null:
		_lbl_play_text.text = _tr("play_level") % current_lv
	if _btn_play != null:
		_btn_play.tooltip_text = _tr("play_level") % current_lv


func _clear_children(container: Node) -> void:
	for c in container.get_children():
		c.queue_free()


func _rebuild_rewards_view() -> void:
	_clear_children(_view_rewards_content)
	var gs: Node = _gs()
	var season_xp: int = int(gs.get("season_xp")) if gs != null else 0
	var claimed_tiers: Array = gs.get("claimed_season_tiers") as Array if gs != null and typeof(gs.get("claimed_season_tiers")) == TYPE_ARRAY else []
	var claimed_missions: Array = gs.get("claimed_missions") as Array if gs != null and typeof(gs.get("claimed_missions")) == TYPE_ARRAY else []
	var smashed: int = int(gs.get("total_targets_smashed")) if gs != null else 0
	var wins: int = int(gs.get("total_levels_won")) if gs != null else 0

	var season_dict: Dictionary = _catalog.get("season", {}) as Dictionary
	var max_xp: int = maxi(100, int(season_dict.get("max_xp", 600)))
	var s_title_str: String = str(season_dict.get("title_ar" if _is_ar() else "title_en", _tr("season_title")))

	# Sunlit Illustrated Rewards Banner Card
	_view_rewards_content.add_child(_make_banner_card(
		MISSIONS_BANNER_PATH,
		s_title_str,
		"%d / %d XP" % [season_xp, max_xp],
		240.0,
		"res://assets/icons/ico_eye_horus.png"
	))

	# Season 1 Progress & Free Tiers Card
	var season_panel := PanelContainer.new()
	season_panel.add_theme_stylebox_override("panel", UiTheme.make_panel_style(UiTheme.CARD_BG, UiTheme.GOLD_BRIGHT, 28, 3, 20, 18))
	_view_rewards_content.add_child(season_panel)

	var s_vbox := VBoxContainer.new()
	s_vbox.add_theme_constant_override("separation", 12)
	season_panel.add_child(s_vbox)

	var s_head := HBoxContainer.new()
	s_head.add_theme_constant_override("separation", 12)
	s_vbox.add_child(s_head)

	var s_prog_lbl := Label.new()
	s_prog_lbl.text = "مسار الموسم المجاني" if _is_ar() else "Free Season Track"
	s_prog_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.style_label(s_prog_lbl, 24, UiTheme.TEXT_GOLD, true)
	s_head.add_child(s_prog_lbl)

	var s_xp_lbl := Label.new()
	s_xp_lbl.text = "%d / %d XP" % [season_xp, max_xp]
	UiTheme.style_label(s_xp_lbl, 22, UiTheme.TEXT_WHITE, true)
	s_head.add_child(s_xp_lbl)

	var s_bar := ProgressBar.new()
	s_bar.custom_minimum_size = Vector2(0.0, 26.0)
	s_bar.max_value = float(max_xp)
	s_bar.value = clampf(float(season_xp), 0.0, float(max_xp))
	s_bar.show_percentage = false
	UiTheme.apply_progress_style(s_bar, UiTheme.RICH_GOLD)
	s_vbox.add_child(s_bar)

	# Honest Premium Pass Disabled Notice
	var prem_card := PanelContainer.new()
	prem_card.add_theme_stylebox_override("panel", UiTheme.make_panel_style(Color(0.24, 0.14, 0.48, 0.90), Color(0.76, 0.62, 1.0, 0.72), 18, 2, 14, 10))
	s_vbox.add_child(prem_card)

	var prem_row := HBoxContainer.new()
	prem_row.add_theme_constant_override("separation", 12)
	prem_card.add_child(prem_row)

	var prem_lbl := Label.new()
	prem_lbl.text = str(season_dict.get("premium_note_ar" if _is_ar() else "premium_note_en", ""))
	prem_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prem_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiTheme.style_label(prem_lbl, 18, UiTheme.TEXT_MUTED)
	prem_row.add_child(prem_lbl)

	var prem_btn := Button.new()
	prem_btn.text = _tr("locked")
	prem_btn.disabled = true
	UiTheme.apply_3d_button(prem_btn, UiTheme.SLATE_DISABLED, UiTheme.SLATE_DISABLED, 18, 16, 14, 8)
	prem_row.add_child(prem_btn)

	# 6 Free Season Tiers
	var tiers: Array = season_dict.get("tiers", []) as Array
	for tier_var in tiers:
		var tier: Dictionary = tier_var as Dictionary
		var tid: String = str(tier.get("id", ""))
		var req_xp: int = int(tier.get("required_xp", 100))
		var reward: Dictionary = tier.get("reward", {}) as Dictionary
		var is_claimed: bool = claimed_tiers.has(tid)
		var can_claim: bool = (not is_claimed) and (season_xp >= req_xp)

		var row_card := PanelContainer.new()
		var border_col: Color = UiTheme.EMERALD_BRIGHT if can_claim else (UiTheme.GOLD_BRIGHT if is_claimed else Color(0.45, 0.76, 1.0, 0.75))
		var row_bg: Color = Color(0.08, 0.42, 0.34, 0.94) if can_claim else UiTheme.PANEL_BG
		row_card.add_theme_stylebox_override("panel", UiTheme.make_panel_style(row_bg, border_col, 22, 3 if can_claim else 2, 16, 12))
		s_vbox.add_child(row_card)

		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 12)
		row_card.add_child(hbox)

		var r_type: String = str(reward.get("type", "gold"))
		var ico_path: String = "res://assets/icons/ico_coin.png"
		if r_type == "gems":
			ico_path = "res://assets/icons/icon_diamond.png"
		elif r_type == "ball":
			ico_path = "res://assets/icons/ico_eye_horus.png"
		elif r_type == "skin":
			ico_path = "res://assets/icons/hero_karnak_engineer.png"
		hbox.add_child(_make_icon_rect(ico_path, Vector2(52.0, 52.0)))

		var info_v := VBoxContainer.new()
		info_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hbox.add_child(info_v)

		var lbl_r := Label.new()
		var t_num: int = int(tier.get("tier", 1))
		var r_name: String = str(tier.get("label_ar" if _is_ar() else "label_en", ""))
		lbl_r.text = ("%s %d: %s" % ["المستوى" if _is_ar() else "Tier", t_num, r_name])
		UiTheme.style_label(lbl_r, 22, UiTheme.TEXT_WHITE, true)
		info_v.add_child(lbl_r)

		var lbl_req := Label.new()
		lbl_req.text = "%d XP" % req_xp
		UiTheme.style_label(lbl_req, 18, UiTheme.TEXT_GOLD, true)
		info_v.add_child(lbl_req)

		var btn := Button.new()
		btn.name = "BtnTier_" + tid
		btn.custom_minimum_size = Vector2(154.0, 58.0)
		if is_claimed:
			btn.text = _tr("claimed")
			btn.disabled = true
			UiTheme.apply_3d_button(btn, UiTheme.SLATE_DISABLED, UiTheme.RICH_GOLD, 20, 20)
		elif can_claim:
			btn.text = _tr("claim")
			UiTheme.apply_3d_button(btn, UiTheme.EMERALD, UiTheme.GOLD_BRIGHT, 21, 20)
			btn.pressed.connect(func() -> void:
				_play_sfx("ui_reward")
				claim_season_tier_by_id(tid)
			)
		else:
			btn.text = _tr("locked")
			btn.disabled = true
			UiTheme.apply_3d_button(btn, UiTheme.SLATE_DISABLED, Color(0.55, 0.72, 0.94, 0.55), 20, 20)
		hbox.add_child(btn)

	# Daily & Weekly Missions Header Pill
	var m_header_card := PanelContainer.new()
	m_header_card.add_theme_stylebox_override("panel", UiTheme.make_gloss_pill_style(
		Color(0.08, 0.44, 0.92, 0.92),
		UiTheme.GOLD_BRIGHT,
		Color(0.02, 0.14, 0.36, 0.55),
		22,
		3,
		4.0,
		20,
		10
	))
	_view_rewards_content.add_child(m_header_card)

	var m_hrow := HBoxContainer.new()
	m_hrow.add_theme_constant_override("separation", 12)
	m_header_card.add_child(m_hrow)
	m_hrow.add_child(_make_icon_rect("res://assets/icons/ico_missions.png", Vector2(44.0, 44.0)))

	var m_header := Label.new()
	m_header.text = _tr("missions_title")
	UiTheme.style_label(m_header, 28, UiTheme.TEXT_GOLD, true)
	m_hrow.add_child(m_header)

	var missions: Array = _catalog.get("missions", []) as Array
	for m_var in missions:
		var m: Dictionary = m_var as Dictionary
		var mid: String = str(m.get("id", ""))
		var metric: String = str(m.get("metric", "targets_smashed"))
		var target_val: int = maxi(1, int(m.get("target", 10)))
		var cur_val: int = smashed if metric == "targets_smashed" else wins
		var r_gold: int = int(m.get("reward_gold", 0))
		var r_gems: int = int(m.get("reward_gems", 0))
		var m_claimed: bool = claimed_missions.has(mid)
		var m_ready: bool = (not m_claimed) and (cur_val >= target_val)

		var m_card := PanelContainer.new()
		var m_border: Color = UiTheme.EMERALD_BRIGHT if m_ready else UiTheme.GOLD_BRIGHT
		m_card.add_theme_stylebox_override("panel", UiTheme.make_panel_style(UiTheme.CARD_BG, m_border, 24, 3, 18, 14))
		_view_rewards_content.add_child(m_card)

		var mh := HBoxContainer.new()
		mh.add_theme_constant_override("separation", 12)
		m_card.add_child(mh)

		mh.add_child(_make_icon_rect("res://assets/icons/ico_missions.png", Vector2(54.0, 54.0)))

		var mv := VBoxContainer.new()
		mv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mv.add_theme_constant_override("separation", 6)
		mh.add_child(mv)

		var m_title := Label.new()
		var scope_tag: String = ("[يومي] " if str(m.get("scope", "daily")) == "daily" else "[أسبوعي] ") if _is_ar() else ("[Daily] " if str(m.get("scope", "daily")) == "daily" else "[Weekly] ")
		m_title.text = scope_tag + str(m.get("title_ar" if _is_ar() else "title_en", mid))
		m_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		UiTheme.style_label(m_title, 21, UiTheme.TEXT_WHITE, true)
		mv.add_child(m_title)

		var mbar := ProgressBar.new()
		mbar.custom_minimum_size = Vector2(0.0, 20.0)
		mbar.max_value = float(target_val)
		mbar.value = clampf(float(cur_val), 0.0, float(target_val))
		mbar.show_percentage = false
		UiTheme.apply_progress_style(mbar, UiTheme.EMERALD)
		mv.add_child(mbar)

		var reward_str: String = "%d/%d" % [mini(cur_val, target_val), target_val]
		if r_gold > 0:
			reward_str += "  •  +" + str(r_gold) + (" ذهب" if _is_ar() else " Gold")
		if r_gems > 0:
			reward_str += "  •  +" + str(r_gems) + (" جوهرة" if _is_ar() else " Gems")
		var m_sub := Label.new()
		m_sub.text = reward_str
		UiTheme.style_label(m_sub, 18, UiTheme.TEXT_GOLD, true)
		mv.add_child(m_sub)

		var m_btn := Button.new()
		m_btn.name = "BtnMission_" + mid
		m_btn.custom_minimum_size = Vector2(150.0, 58.0)
		if m_claimed:
			m_btn.text = _tr("claimed")
			m_btn.disabled = true
			UiTheme.apply_3d_button(m_btn, UiTheme.SLATE_DISABLED, UiTheme.RICH_GOLD, 20, 20)
		elif m_ready:
			m_btn.text = _tr("claim")
			UiTheme.apply_3d_button(m_btn, UiTheme.EMERALD, UiTheme.GOLD_BRIGHT, 20, 20)
			m_btn.pressed.connect(func() -> void:
				_play_sfx("ui_reward")
				claim_mission_by_id(mid)
			)
		else:
			m_btn.text = "%d/%d" % [mini(cur_val, target_val), target_val]
			m_btn.disabled = true
			UiTheme.apply_3d_button(m_btn, UiTheme.SLATE_DISABLED, Color(0.55, 0.72, 0.94, 0.55), 18, 20)
		mh.add_child(m_btn)


func _rebuild_tournaments_view() -> void:
	_clear_children(_view_tournaments_content)
	var gs: Node = _gs()
	var can_spin: bool = bool(gs.call("can_spin_daily_wheel")) if gs != null else true
	var wedges: Array = _catalog.get("wheel_wedges", []) as Array

	# Golden Streak Wheel Card framed over warm Egyptian lantern hall art
	var wheel_frame := UiTheme.make_clipped_image(
		WHEEL_BG_PATH,
		Vector2(0.0, 690.0),
		30,
		UiTheme.GOLD_BRIGHT,
		4,
		TextureRect.STRETCH_KEEP_ASPECT_COVERED
	)
	wheel_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_view_tournaments_content.add_child(wheel_frame)

	var wheel_clip: Panel = wheel_frame.get_child(0) as Panel
	if wheel_clip != null:
		var scrim := ColorRect.new()
		scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
		scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
		scrim.color = Color(0.14, 0.05, 0.24, 0.44)
		wheel_clip.add_child(scrim)

		var wm := MarginContainer.new()
		wm.set_anchors_preset(Control.PRESET_FULL_RECT)
		wm.add_theme_constant_override("margin_left", 22)
		wm.add_theme_constant_override("margin_right", 22)
		wm.add_theme_constant_override("margin_top", 20)
		wm.add_theme_constant_override("margin_bottom", 22)
		wheel_clip.add_child(wm)

		var wv := VBoxContainer.new()
		wv.add_theme_constant_override("separation", 12)
		wv.alignment = BoxContainer.ALIGNMENT_CENTER
		wm.add_child(wv)

		var w_title := Label.new()
		w_title.text = _tr("wheel_title")
		w_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UiTheme.style_label(w_title, 32, UiTheme.TEXT_GOLD, true, Color(0.20, 0.04, 0.08), 5)
		wv.add_child(w_title)

		var w_center := CenterContainer.new()
		w_center.size_flags_vertical = Control.SIZE_EXPAND_FILL
		wv.add_child(w_center)
		_wheel_canvas = GoldenWheelCanvas.new()
		_wheel_canvas.wedges = wedges
		_wheel_canvas.is_arabic = _is_ar()
		w_center.add_child(_wheel_canvas)

		_lbl_wheel_result = Label.new()
		_lbl_wheel_result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_lbl_wheel_result.text = _last_wheel_reward_text
		_lbl_wheel_result.visible = not _last_wheel_reward_text.is_empty()
		UiTheme.style_label(_lbl_wheel_result, 25, UiTheme.TEXT_GOLD, true, Color(0.18, 0.04, 0.06), 4)
		wv.add_child(_lbl_wheel_result)

		_btn_spin_wheel = Button.new()
		_btn_spin_wheel.name = "BtnSpinWheel"
		_btn_spin_wheel.custom_minimum_size = Vector2(0.0, 82.0)
		if can_spin and not _is_spinning_wheel:
			_btn_spin_wheel.text = _tr("spin_free")
			_btn_spin_wheel.disabled = false
			UiTheme.apply_3d_button(_btn_spin_wheel, UiTheme.EMERALD, UiTheme.GOLD_BRIGHT, 28, 41, 24, 10, 4)
			_btn_spin_wheel.pressed.connect(func() -> void:
				_play_sfx("ui_wheel")
				spin_daily_wheel(-1)
			)
		else:
			_btn_spin_wheel.text = _tr("spun_today")
			_btn_spin_wheel.disabled = true
			UiTheme.apply_3d_button(_btn_spin_wheel, UiTheme.SLATE_DISABLED, UiTheme.RICH_GOLD, 24, 41)
		wv.add_child(_btn_spin_wheel)

	# Sunlit Trophy Hall Banner for Offline Champions Leaderboard
	_view_tournaments_content.add_child(_make_banner_card(
		RANKS_BANNER_PATH,
		_tr("leaderboard_offline"),
		"تحدى أرقامك المحلية وارفع رصيدك" if _is_ar() else "Beat your local score & climb higher",
		215.0,
		"res://assets/icons/ico_trophy.png"
	))

	var lb_card := PanelContainer.new()
	lb_card.add_theme_stylebox_override("panel", UiTheme.make_panel_style(UiTheme.CARD_BG, UiTheme.GOLD_BRIGHT, 26, 3, 18, 18))
	_view_tournaments_content.add_child(lb_card)

	var lb_v := VBoxContainer.new()
	lb_v.add_theme_constant_override("separation", 10)
	lb_card.add_child(lb_v)

	var player_score: int = (int(gs.get("total_levels_won")) * 180 + int(gs.get("total_targets_smashed")) * 12) if gs != null else 0
	var player_lv: int = int(gs.get("current_level")) if gs != null else 1
	var board: Array = _catalog.get("leaderboard", []) as Array
	for entry_var in board:
		var entry: Dictionary = entry_var as Dictionary
		var row := _make_leaderboard_row(
			int(entry.get("rank", 1)),
			str(entry.get("name_ar" if _is_ar() else "name_en", "")),
			int(entry.get("score", 0)),
			int(entry.get("level", 1)),
			str(entry.get("icon", "res://assets/icons/hero_young_pharaoh.png")),
			false
		)
		lb_v.add_child(row)

	var player_row := _make_leaderboard_row(
		board.size() + 1,
		"أنت (البطل)" if _is_ar() else "You (Hero)",
		player_score,
		player_lv,
		"res://assets/icons/hero_young_pharaoh.png",
		true
	)
	lb_v.add_child(player_row)


func _make_leaderboard_row(rank: int, title: String, score: int, level: int, icon_path: String, highlight: bool) -> PanelContainer:
	var pc := PanelContainer.new()
	var bg: Color = Color(0.08, 0.50, 0.34, 0.96) if highlight else UiTheme.PANEL_BG
	var border: Color = UiTheme.EMERALD_BRIGHT if highlight else Color(0.45, 0.78, 1.0, 0.72)
	pc.add_theme_stylebox_override("panel", UiTheme.make_panel_style(bg, border, 20, 2, 14, 10))

	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	pc.add_child(h)

	var r_lbl := Label.new()
	r_lbl.text = "#%d" % rank
	r_lbl.custom_minimum_size = Vector2(52.0, 0.0)
	UiTheme.style_label(r_lbl, 22, UiTheme.TEXT_GOLD, true)
	h.add_child(r_lbl)

	h.add_child(_make_icon_rect(icon_path, Vector2(46.0, 46.0)))

	var n_lbl := Label.new()
	n_lbl.text = title
	n_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.style_label(n_lbl, 21, UiTheme.TEXT_WHITE, true)
	h.add_child(n_lbl)

	var s_lbl := Label.new()
	s_lbl.text = ("%d نقطة  •  دور %d" % [score, level]) if _is_ar() else ("%d pts  •  Lv %d" % [score, level])
	UiTheme.style_label(s_lbl, 19, UiTheme.TEXT_GOLD, true)
	h.add_child(s_lbl)
	return pc


func _exit_tree() -> void:
	if _kingdom_world_node != null and is_instance_valid(_kingdom_world_node) and _kingdom_world_node.get_parent() == null:
		_kingdom_world_node.queue_free()


func _detach_kingdom_node() -> void:
	if _kingdom_world_node != null and is_instance_valid(_kingdom_world_node):
		if _kingdom_world_node.get_parent() == _arena_host:
			_arena_host.remove_child(_kingdom_world_node)


func _ensure_kingdom_mounted() -> void:
	if ResourceLoader.exists(KINGDOM_WORLD_PATH):
		if _kingdom_world_node == null or not is_instance_valid(_kingdom_world_node):
			_clear_children(_view_kingdom_host)
			_view_kingdom_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var script_res: Resource = ResourceLoader.load(KINGDOM_WORLD_PATH)
			if script_res is GDScript:
				_kingdom_world_node = (script_res as GDScript).new() as Node
				if _kingdom_world_node != null:
					_arena_host.add_child(_kingdom_world_node)
					if _kingdom_world_node.has_signal("request_navigate"):
						_kingdom_world_node.connect("request_navigate", _on_kingdom_navigate)
		elif _kingdom_world_node.get_parent() == null:
			_arena_host.add_child(_kingdom_world_node)
		if _kingdom_world_node != null and is_instance_valid(_kingdom_world_node):
			var kcam: Node = _kingdom_world_node.get_node_or_null("KingdomCamera3D")
			if kcam is Camera3D:
				(kcam as Camera3D).make_current()
	else:
		_clear_children(_view_kingdom_host)
		var center := CenterContainer.new()
		center.set_anchors_preset(Control.PRESET_FULL_RECT)
		_view_kingdom_host.add_child(center)

		_kingdom_fallback_panel = PanelContainer.new()
		_kingdom_fallback_panel.custom_minimum_size = Vector2(560.0, 0.0)
		_kingdom_fallback_panel.add_theme_stylebox_override("panel", UiTheme.make_panel_style(UiTheme.CARD_BG, UiTheme.GOLD_BRIGHT, 28, 3, 28, 28))
		center.add_child(_kingdom_fallback_panel)

		var kv := VBoxContainer.new()
		kv.add_theme_constant_override("separation", 16)
		kv.alignment = BoxContainer.ALIGNMENT_CENTER
		_kingdom_fallback_panel.add_child(kv)

		var ic := CenterContainer.new()
		kv.add_child(ic)
		ic.add_child(_make_icon_rect("res://assets/icons/nav_kingdom.png", Vector2(110.0, 110.0)))

		var kt := Label.new()
		kt.text = _tr("kingdom_title")
		kt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UiTheme.style_label(kt, 32, UiTheme.TEXT_GOLD, true)
		kv.add_child(kt)

		var gs: Node = _gs()
		var city: Dictionary = gs.get("city_state") as Dictionary if gs != null and typeof(gs.get("city_state")) == TYPE_DICTIONARY else {}
		var zones: Array = city.get("unlockedZones", ["core_plaza"]) as Array
		var blds: Array = city.get("buildings", []) as Array
		var ks := Label.new()
		ks.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ks.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if _is_ar():
			ks.text = "المناطق المفتوحة: %d  •  المباني المشيدة: %d\nمسرح المملكة ثلاثي الأبعاد جاهز للربط التلقائي." % [zones.size(), blds.size()]
		else:
			ks.text = "Unlocked Zones: %d  •  Buildings Placed: %d\n3D Kingdom Builder attaches here automatically." % [zones.size(), blds.size()]
		UiTheme.style_label(ks, 22, UiTheme.TEXT_WHITE, true)
		kv.add_child(ks)


func _rebuild_collection_view() -> void:
	_clear_children(_view_collection_content)
	_collection_subtab_buttons.clear()

	# Lion Banker Shop & Workshop Illustrated Banner Card
	_view_collection_content.add_child(_make_banner_card(
		SHOP_BANNER_PATH,
		_tr("collection_title"),
		"طوّر مدفعك واجمع الكرات والأبطال" if _is_ar() else "Upgrade your cannon & collect balls and heroes",
		285.0,
		"res://assets/icons/ico_shop.png",
		true
	))

	# 3 Glossy Sub-tab buttons: Cannon Upgrades / Balls / Pharaoh Lion Skins
	var sub_hbox := HBoxContainer.new()
	sub_hbox.add_theme_constant_override("separation", 10)
	_view_collection_content.add_child(sub_hbox)

	var sub_keys := {
		"cannon": "tab_cannon",
		"balls": "tab_balls",
		"skins": "tab_skins",
	}
	for sub_id_var in COLLECTION_SUBTABS:
		var sub_id: String = str(sub_id_var)
		var btn := Button.new()
		btn.name = "SubTab_" + sub_id
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0.0, 68.0)
		btn.text = _tr(str(sub_keys[sub_id]))
		var is_sel: bool = (sub_id == _active_collection_subtab)
		var bg: Color = UiTheme.EMERALD if is_sel else UiTheme.ROYAL_BLUE
		UiTheme.apply_3d_button(btn, bg, UiTheme.GOLD_BRIGHT, 21, 22, 10, 8, 3)
		btn.pressed.connect(func() -> void:
			_play_sfx("ui_tap")
			_active_collection_subtab = sub_id
			_rebuild_collection_view()
		)
		sub_hbox.add_child(btn)
		_collection_subtab_buttons[sub_id] = btn

	_collection_list_box = VBoxContainer.new()
	_collection_list_box.add_theme_constant_override("separation", 14)
	_view_collection_content.add_child(_collection_list_box)

	match _active_collection_subtab:
		"cannon":
			_populate_cannon_upgrades(_collection_list_box)
		"balls":
			_populate_balls_catalog(_collection_list_box)
		"skins":
			_populate_skins_catalog(_collection_list_box)


func _populate_cannon_upgrades(box: VBoxContainer) -> void:
	var gs: Node = _gs()
	var upgrades: Dictionary = gs.get("cannon_upgrades") as Dictionary if gs != null and typeof(gs.get("cannon_upgrades")) == TYPE_DICTIONARY else {"power": 1, "sight": 1, "charge": 1}
	var gold: int = int(gs.get("gold")) if gs != null else 0

	var stat_defs := [
		{"id": "power", "key": "stat_power", "icon": "res://assets/icons/cannon_royal_gold.png"},
		{"id": "sight", "key": "stat_sight", "icon": "res://assets/icons/ico_eye_horus.png"},
		{"id": "charge", "key": "stat_charge", "icon": "res://assets/icons/ico_rocket.png"},
	]

	for sd_var in stat_defs:
		var sd: Dictionary = sd_var as Dictionary
		var stat_id: String = str(sd["id"])
		var lv: int = int(upgrades.get(stat_id, 1))
		var is_max: bool = lv >= 10
		var cost: int = int(gs.call("get_upgrade_cost", stat_id)) if gs != null else 180

		var cur_txt: String = ""
		var nxt_txt: String = ""
		if stat_id == "power":
			var cur_spd: float = float(gs.call("get_launch_speed")) if gs != null else (28.5 + float(lv - 1) * 1.15)
			var nxt_spd: float = 28.5 + float(lv) * 1.15
			cur_txt = "%.2f m/s" % cur_spd
			nxt_txt = "%.2f m/s" % nxt_spd
		elif stat_id == "sight":
			var cur_dots: int = int(gs.call("get_trajectory_dots")) if gs != null else clampi(10 + (lv - 1) * 2, 10, 16)
			var nxt_dots: int = clampi(10 + lv * 2, 10, 16)
			cur_txt = "%d %s" % [cur_dots, "نقاط" if _is_ar() else "dots"]
			nxt_txt = "%d %s" % [nxt_dots, "نقاط" if _is_ar() else "dots"]
		else:
			var cur_cd: float = float(gs.call("get_fire_cooldown")) if gs != null else maxf(0.09, 0.18 - float(lv - 1) * 0.012)
			var nxt_cd: float = maxf(0.09, 0.18 - float(lv) * 0.012)
			cur_txt = "%.3f s" % cur_cd
			nxt_txt = "%.3f s" % nxt_cd

		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UiTheme.make_panel_style(UiTheme.CARD_BG, UiTheme.GOLD_BRIGHT, 24, 3, 18, 16))
		box.add_child(card)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		card.add_child(row)

		row.add_child(_make_icon_rect(str(sd["icon"]), Vector2(68.0, 68.0)))

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 4)
		row.add_child(info)

		var lbl_name := Label.new()
		lbl_name.text = "%s  (Lv %d / 10)" % [_tr(str(sd["key"])), lv]
		UiTheme.style_label(lbl_name, 23, UiTheme.TEXT_WHITE, true)
		info.add_child(lbl_name)

		var lbl_stat := Label.new()
		lbl_stat.text = cur_txt if is_max else ("%s  >  %s" % [cur_txt, nxt_txt])
		UiTheme.style_label(lbl_stat, 20, UiTheme.TEXT_GOLD, true)
		info.add_child(lbl_stat)

		var btn := Button.new()
		btn.name = "BtnUpgrade_" + stat_id
		btn.custom_minimum_size = Vector2(186.0, 66.0)
		if is_max:
			btn.text = "MAX"
			btn.disabled = true
			UiTheme.apply_3d_button(btn, UiTheme.SLATE_DISABLED, UiTheme.RICH_GOLD, 20, 20)
		else:
			btn.text = "%s %s" % [UiTheme.format_int(cost), "ذهب" if _is_ar() else "Gold"]
			btn.disabled = gold < cost
			var bcol: Color = UiTheme.EMERALD if gold >= cost else UiTheme.SLATE_DISABLED
			UiTheme.apply_3d_button(btn, bcol, UiTheme.GOLD_BRIGHT, 20, 20)
			btn.pressed.connect(func() -> void:
				_play_sfx("ui_upgrade")
				upgrade_cannon_stat(stat_id)
			)
		row.add_child(btn)

	# Equipped Arsenal & Live Physics Preview Card (eliminates dead space below upgrades)
	var eq_ball_id: String = str(gs.get("equipped_ball")) if gs != null else "royal_blue"
	var eq_skin_id: String = str(gs.get("equipped_skin")) if gs != null else "pharaoh_default"
	var ball_entry: Dictionary = _find_entry("balls", eq_ball_id)
	var skin_entry: Dictionary = _find_entry("skins", eq_skin_id)
	var spd_now: float = float(gs.call("get_launch_speed")) if gs != null else 28.5
	var dots_now: int = int(gs.call("get_trajectory_dots")) if gs != null else 10
	var cd_now: float = float(gs.call("get_fire_cooldown")) if gs != null else 0.18

	var preview_card := PanelContainer.new()
	preview_card.add_theme_stylebox_override("panel", UiTheme.make_panel_style(Color(0.08, 0.25, 0.62, 0.96), UiTheme.GOLD_BRIGHT, 28, 3, 22, 20))
	box.add_child(preview_card)

	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 16)
	preview_card.add_child(pv)

	var p_head := Label.new()
	p_head.text = "تجهيزك الحالي في الساحة" if _is_ar() else "Active Arena Loadout"
	p_head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.style_label(p_head, 26, UiTheme.TEXT_GOLD, true)
	pv.add_child(p_head)

	var p_row := HBoxContainer.new()
	p_row.alignment = BoxContainer.ALIGNMENT_CENTER
	p_row.add_theme_constant_override("separation", 16)
	pv.add_child(p_row)

	var loadout_items := [
		{"icon": "res://assets/icons/cannon_royal_gold.png", "lbl": "المدفع الملكي" if _is_ar() else "Royal Cannon"},
		{"icon": str(ball_entry.get("icon", "res://assets/icons/ico_star.png")), "lbl": str(ball_entry.get("name_ar" if _is_ar() else "name_en", eq_ball_id))},
		{"icon": str(skin_entry.get("icon", "res://assets/icons/hero_young_pharaoh.png")), "lbl": str(skin_entry.get("name_ar" if _is_ar() else "name_en", eq_skin_id))},
	]
	for li_var in loadout_items:
		var li: Dictionary = li_var as Dictionary
		var slot := PanelContainer.new()
		slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slot.add_theme_stylebox_override("panel", UiTheme.make_panel_style(UiTheme.CARD_BG, Color(0.55, 0.84, 1.0, 0.78), 22, 2, 12, 14))
		p_row.add_child(slot)
		var sv := VBoxContainer.new()
		sv.alignment = BoxContainer.ALIGNMENT_CENTER
		sv.add_theme_constant_override("separation", 8)
		slot.add_child(sv)
		var ic := CenterContainer.new()
		sv.add_child(ic)
		ic.add_child(_make_icon_rect(str(li["icon"]), Vector2(78.0, 78.0)))
		var lt := Label.new()
		lt.text = str(li["lbl"])
		lt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		UiTheme.style_label(lt, 18, UiTheme.TEXT_WHITE, true)
		sv.add_child(lt)

	var stat_summary := PanelContainer.new()
	stat_summary.add_theme_stylebox_override("panel", UiTheme.make_gloss_pill_style(Color(0.05, 0.20, 0.50, 0.90), UiTheme.RICH_GOLD, Color(0.02, 0.08, 0.24, 0.5), 22, 2, 2.0, 16, 10))
	pv.add_child(stat_summary)

	var s_lbl := Label.new()
	if _is_ar():
		s_lbl.text = "السرعة: %.1f m/s   •   النقاط: %d   •   الشحن: %.2fs" % [spd_now, dots_now, cd_now]
	else:
		s_lbl.text = "Speed: %.1f m/s   •   Sight: %d dots   •   Cooldown: %.2fs" % [spd_now, dots_now, cd_now]
	s_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.style_label(s_lbl, 20, UiTheme.TEXT_GOLD, true)
	stat_summary.add_child(s_lbl)

	var btn_test := Button.new()
	btn_test.name = "BtnTestCannonArena"
	btn_test.text = "جرّب المدفع في الساحة!" if _is_ar() else "Test Cannon in Arena!"
	btn_test.custom_minimum_size = Vector2(0.0, 82.0)
	UiTheme.apply_3d_button(btn_test, UiTheme.EMERALD, UiTheme.GOLD_BRIGHT, 26, 41, 24, 10, 4)
	btn_test.pressed.connect(func() -> void:
		_play_sfx("ui_play")
		launch_arena(-1)
	)
	pv.add_child(btn_test)


func _populate_balls_catalog(box: VBoxContainer) -> void:
	var gs: Node = _gs()
	var owned: Array = gs.get("owned_balls") as Array if gs != null and typeof(gs.get("owned_balls")) == TYPE_ARRAY else ["royal_blue"]
	var equipped: String = str(gs.get("equipped_ball")) if gs != null else "royal_blue"
	var balls: Array = _catalog.get("balls", []) as Array

	for b_var in balls:
		var b: Dictionary = b_var as Dictionary
		var bid: String = str(b.get("id", ""))
		var cost: int = int(b.get("cost", 0))
		var currency: String = str(b.get("currency", "gold"))
		var is_owned: bool = owned.has(bid)
		var is_equipped: bool = (equipped == bid)
		var affordable: bool = bool(gs.call("can_afford", currency, cost)) if gs != null else false

		var card := PanelContainer.new()
		var border: Color = UiTheme.EMERALD_BRIGHT if is_equipped else UiTheme.GOLD_BRIGHT
		var bg_col: Color = Color(0.08, 0.42, 0.34, 0.94) if is_equipped else UiTheme.CARD_BG
		card.add_theme_stylebox_override("panel", UiTheme.make_panel_style(bg_col, border, 24, 3, 18, 16))
		box.add_child(card)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		card.add_child(row)

		row.add_child(_make_icon_rect(str(b.get("icon", "res://assets/icons/ico_star.png")), Vector2(64.0, 64.0)))

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 4)
		row.add_child(info)

		var lbl_name := Label.new()
		lbl_name.text = str(b.get("name_ar" if _is_ar() else "name_en", bid))
		UiTheme.style_label(lbl_name, 22, UiTheme.TEXT_WHITE, true)
		info.add_child(lbl_name)

		var lbl_sum := Label.new()
		lbl_sum.text = str(b.get("summary_ar" if _is_ar() else "summary_en", ""))
		lbl_sum.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		UiTheme.style_label(lbl_sum, 18, UiTheme.TEXT_GOLD, true)
		info.add_child(lbl_sum)

		var btn := Button.new()
		btn.name = "BtnBall_" + bid
		btn.custom_minimum_size = Vector2(178.0, 64.0)
		if is_equipped:
			btn.text = _tr("equipped")
			btn.disabled = true
			UiTheme.apply_3d_button(btn, UiTheme.EMERALD_DARK, UiTheme.GOLD_BRIGHT, 20, 20)
		elif is_owned:
			btn.text = _tr("equip")
			UiTheme.apply_3d_button(btn, UiTheme.ROYAL_BLUE, UiTheme.GOLD_BRIGHT, 20, 20)
			btn.pressed.connect(func() -> void:
				_play_sfx("ui_tap")
				select_ball(bid)
			)
		else:
			var cur_lbl: String = ("جوهرة" if _is_ar() else "Gems") if currency == "gems" else ("ذهب" if _is_ar() else "Gold")
			btn.text = "%s (%d %s)" % [_tr("buy"), cost, cur_lbl]
			btn.disabled = not affordable
			UiTheme.apply_3d_button(btn, UiTheme.EMERALD if affordable else UiTheme.SLATE_DISABLED, UiTheme.GOLD_BRIGHT, 18, 20)
			btn.pressed.connect(func() -> void:
				_play_sfx("ui_purchase")
				select_ball(bid)
			)
		row.add_child(btn)


func _populate_skins_catalog(box: VBoxContainer) -> void:
	var gs: Node = _gs()
	var owned: Array = gs.get("owned_skins") as Array if gs != null and typeof(gs.get("owned_skins")) == TYPE_ARRAY else ["pharaoh_default"]
	var equipped: String = str(gs.get("equipped_skin")) if gs != null else "pharaoh_default"
	var skins: Array = _catalog.get("skins", []) as Array

	for s_var in skins:
		var s: Dictionary = s_var as Dictionary
		var sid: String = str(s.get("id", ""))
		var cost: int = int(s.get("cost", 0))
		var currency: String = str(s.get("currency", "gems"))
		var is_owned: bool = owned.has(sid)
		var is_equipped: bool = (equipped == sid)
		var affordable: bool = bool(gs.call("can_afford", currency, cost)) if gs != null else false

		var card := PanelContainer.new()
		var border: Color = UiTheme.EMERALD_BRIGHT if is_equipped else UiTheme.GOLD_BRIGHT
		var bg_col: Color = Color(0.08, 0.42, 0.34, 0.94) if is_equipped else UiTheme.CARD_BG
		card.add_theme_stylebox_override("panel", UiTheme.make_panel_style(bg_col, border, 24, 3, 18, 16))
		box.add_child(card)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		card.add_child(row)

		row.add_child(UiTheme.make_clipped_image(
			str(s.get("icon", "res://assets/icons/hero_young_pharaoh.png")),
			Vector2(78.0, 78.0),
			20,
			UiTheme.GOLD_BRIGHT,
			3,
			TextureRect.STRETCH_KEEP_ASPECT_COVERED
		))

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 4)
		row.add_child(info)

		var lbl_name := Label.new()
		lbl_name.text = str(s.get("name_ar" if _is_ar() else "name_en", sid))
		UiTheme.style_label(lbl_name, 22, UiTheme.TEXT_WHITE, true)
		info.add_child(lbl_name)

		var lbl_desc := Label.new()
		lbl_desc.text = str(s.get("desc_ar" if _is_ar() else "desc_en", ""))
		lbl_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		UiTheme.style_label(lbl_desc, 18, UiTheme.TEXT_MUTED)
		info.add_child(lbl_desc)

		var btn := Button.new()
		btn.name = "BtnSkin_" + sid
		btn.custom_minimum_size = Vector2(178.0, 64.0)
		if is_equipped:
			btn.text = _tr("equipped")
			btn.disabled = true
			UiTheme.apply_3d_button(btn, UiTheme.EMERALD_DARK, UiTheme.GOLD_BRIGHT, 20, 20)
		elif is_owned:
			btn.text = _tr("equip")
			UiTheme.apply_3d_button(btn, UiTheme.ROYAL_BLUE, UiTheme.GOLD_BRIGHT, 20, 20)
			btn.pressed.connect(func() -> void:
				_play_sfx("ui_tap")
				select_skin(sid)
			)
		else:
			var cur_lbl: String = ("جوهرة" if _is_ar() else "Gems") if currency == "gems" else ("ذهب" if _is_ar() else "Gold")
			btn.text = "%s (%d %s)" % [_tr("buy"), cost, cur_lbl]
			btn.disabled = not affordable
			UiTheme.apply_3d_button(btn, UiTheme.EMERALD if affordable else UiTheme.SLATE_DISABLED, UiTheme.GOLD_BRIGHT, 18, 20)
			btn.pressed.connect(func() -> void:
				_play_sfx("ui_purchase")
				select_skin(sid)
			)
		row.add_child(btn)


# --- Action APIs (shared by UI controls and automated verification tests) ---

func upgrade_cannon_stat(stat: String) -> Dictionary:
	var gs: Node = _gs()
	if gs == null:
		return {"ok": false, "reason": "no_game_state"}
	var res: Dictionary = gs.call("upgrade_cannon", stat) as Dictionary
	refresh_all()
	return res


func select_ball(ball_id: String) -> Dictionary:
	var gs: Node = _gs()
	if gs == null:
		return {"ok": false, "reason": "no_game_state"}
	var entry: Dictionary = _find_entry("balls", ball_id)
	var cost: int = int(entry.get("cost", 0))
	var currency: String = str(entry.get("currency", "gold"))
	var res: Dictionary = gs.call("buy_or_equip_ball", ball_id, cost, currency) as Dictionary
	refresh_all()
	return res


func select_skin(skin_id: String) -> Dictionary:
	var gs: Node = _gs()
	if gs == null:
		return {"ok": false, "reason": "no_game_state"}
	var entry: Dictionary = _find_entry("skins", skin_id)
	var cost: int = int(entry.get("cost", 0))
	var currency: String = str(entry.get("currency", "gems"))
	var res: Dictionary = gs.call("buy_or_equip_skin", skin_id, cost, currency) as Dictionary
	refresh_all()
	return res


func claim_season_tier_by_id(tier_id: String) -> Dictionary:
	var gs: Node = _gs()
	if gs == null:
		return {"ok": false, "reason": "no_game_state"}
	var season_dict: Dictionary = _catalog.get("season", {}) as Dictionary
	var tiers: Array = season_dict.get("tiers", []) as Array
	for tier_var in tiers:
		var t: Dictionary = tier_var as Dictionary
		if str(t.get("id", "")) == tier_id:
			var req_xp: int = int(t.get("required_xp", 0))
			var reward: Dictionary = t.get("reward", {}) as Dictionary
			var res: Dictionary = gs.call("claim_season_tier", tier_id, req_xp, reward) as Dictionary
			refresh_all()
			return res
	return {"ok": false, "reason": "tier_not_found"}


func claim_mission_by_id(mission_id: String) -> bool:
	var gs: Node = _gs()
	if gs == null:
		return false
	var missions: Array = _catalog.get("missions", []) as Array
	for m_var in missions:
		var m: Dictionary = m_var as Dictionary
		if str(m.get("id", "")) == mission_id:
			var metric: String = str(m.get("metric", "targets_smashed"))
			var target_val: int = int(m.get("target", 1))
			var cur_val: int = int(gs.get("total_targets_smashed")) if metric == "targets_smashed" else int(gs.get("total_levels_won"))
			if cur_val < target_val:
				return false
			var ok: bool = bool(gs.call("claim_mission", mission_id, int(m.get("reward_gold", 0)), int(m.get("reward_gems", 0))))
			refresh_all()
			return ok
	return false


func spin_daily_wheel(forced_index: int = -1) -> Dictionary:
	var gs: Node = _gs()
	if gs == null:
		return {"ok": false, "reason": "no_game_state"}
	if not bool(gs.call("can_spin_daily_wheel")):
		return {"ok": false, "reason": "already_spun_today"}

	var wedges: Array = _catalog.get("wheel_wedges", []) as Array
	if wedges.is_empty():
		return {"ok": false, "reason": "no_wedges"}

	var idx: int = forced_index if (forced_index >= 0 and forced_index < wedges.size()) else randi() % wedges.size()
	var w: Dictionary = wedges[idx] as Dictionary
	var w_type: String = str(w.get("type", "gold"))
	var w_amt: int = int(w.get("amount", 150))
	var res: Dictionary = gs.call("record_wheel_spin", w_type, w_amt) as Dictionary
	if not bool(res.get("ok", false)):
		return res

	var w_lbl: String = str(w.get("label_ar" if _is_ar() else "label_en", ""))
	_last_wheel_reward_text = ("ربحت: %s!" % w_lbl) if _is_ar() else ("Won: %s!" % w_lbl)

	if _wheel_canvas != null and is_inside_tree():
		_is_spinning_wheel = true
		var step: float = TAU / float(wedges.size())
		var target_angle: float = TAU * 4.0 - (float(idx) + 0.5) * step
		if _wheel_tween != null:
			_wheel_tween.kill()
		_wheel_tween = create_tween()
		_wheel_tween.set_ease(Tween.EASE_OUT)
		_wheel_tween.set_trans(Tween.TRANS_CUBIC)
		_wheel_tween.tween_method(_set_wheel_angle, _wheel_canvas.wheel_angle, target_angle, 1.8)
		_wheel_tween.finished.connect(func() -> void:
			_is_spinning_wheel = false
			refresh_all()
		)
	else:
		refresh_all()

	res["wedge"] = w
	return res


func _set_wheel_angle(ang: float) -> void:
	if _wheel_canvas != null:
		_wheel_canvas.wheel_angle = ang
		_wheel_canvas.queue_redraw()


func _on_kingdom_navigate(screen_name: String) -> void:
	match screen_name:
		"arena":
			launch_arena()
		"collection":
			open_tab("nav_collection")
		"rewards":
			open_tab("nav_rewards")
		"tournaments":
			open_tab("nav_tournaments")
		_:
			open_tab("nav_home")


func launch_arena(level_id: int = -1) -> bool:
	if _active_arena != null:
		return true
	var gs: Node = _gs()
	if gs != null:
		gs.call("tick_heart_regen")
		if int(gs.get("hearts")) <= 0:
			_open_refill_modal(_tr("no_hearts_msg"))
			return false
		if level_id > 0:
			gs.set("current_level", level_id)

	if not ResourceLoader.exists(SMASH_ARENA_PATH):
		return false
	var arena_script: Resource = ResourceLoader.load(SMASH_ARENA_PATH)
	if not (arena_script is GDScript):
		return false

	_shell_chrome.visible = false
	if _bg_rect != null:
		_bg_rect.visible = false
	if _home_bg_clip != null:
		_home_bg_clip.visible = false
	if _subscreen_bg != null:
		_subscreen_bg.visible = false
	_detach_kingdom_node()

	_active_arena = (arena_script as GDScript).new() as Node
	_arena_host.add_child(_active_arena)
	if level_id > 0 and _active_arena.has_method("load_level"):
		_active_arena.call_deferred("load_level", level_id)

	# Non-intrusive Back Home button tucked neatly at bottom-left on higher CanvasLayer
	_arena_overlay_layer = CanvasLayer.new()
	_arena_overlay_layer.layer = 20
	add_child(_arena_overlay_layer)

	var root_ctl := Control.new()
	root_ctl.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_ctl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arena_overlay_layer.add_child(root_ctl)

	_btn_arena_back = Button.new()
	_btn_arena_back.name = "BtnArenaBackHome"
	_btn_arena_back.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_btn_arena_back.offset_left = 24.0
	_btn_arena_back.offset_bottom = -32.0
	_btn_arena_back.offset_right = 208.0
	_btn_arena_back.offset_top = -100.0
	_btn_arena_back.text = _tr("back_home")
	UiTheme.apply_3d_button(_btn_arena_back, UiTheme.ROYAL_BLUE, UiTheme.GOLD_BRIGHT, 22, 26, 16, 8, 3)
	_btn_arena_back.pressed.connect(exit_arena)
	root_ctl.add_child(_btn_arena_back)
	return true


func exit_arena() -> void:
	if _active_arena != null and is_instance_valid(_active_arena):
		_active_arena.queue_free()
	_active_arena = null
	if _arena_overlay_layer != null and is_instance_valid(_arena_overlay_layer):
		_arena_overlay_layer.queue_free()
	_arena_overlay_layer = null
	_btn_arena_back = null
	_shell_chrome.visible = true
	_sync_background_visibility()
	refresh_all()


func _open_refill_modal(custom_msg: String) -> void:
	_modal_backdrop.visible = true
	_settings_modal.visible = false
	_refill_modal.visible = true
	_refresh_refill_modal(custom_msg)


func _refresh_refill_modal(custom_msg: String = "") -> void:
	var gs: Node = _gs()
	var hearts: int = int(gs.get("hearts")) if gs != null else 5
	var gold: int = int(gs.get("gold")) if gs != null else 0
	if not custom_msg.is_empty():
		_lbl_refill_msg.text = custom_msg
	elif hearts >= 5:
		_lbl_refill_msg.text = ("القلوب ممتلئة بالفعل (5/5)" if _is_ar() else "Hearts are already full (5/5)")
	else:
		_lbl_refill_msg.text = _tr("refill_hearts")
	_btn_refill_confirm.text = _tr("refill_hearts")
	_btn_refill_confirm.disabled = (hearts >= 5 or gold < 250)
	_btn_refill_close.text = _tr("close")


func _open_settings_modal() -> void:
	_modal_backdrop.visible = true
	_refill_modal.visible = false
	_settings_modal.visible = true
	_refresh_settings_modal()


func _refresh_settings_modal() -> void:
	var gs: Node = _gs()
	var muted: bool = bool(gs.get("muted")) if gs != null else false
	_lbl_settings_title.text = _tr("settings")
	_btn_sound_toggle.text = _tr("sound_off" if muted else "sound_on")
	_btn_settings_close.text = _tr("close")


func _close_modals() -> void:
	_modal_backdrop.visible = false
	_refill_modal.visible = false
	_settings_modal.visible = false


func _find_entry(section: String, entry_id: String) -> Dictionary:
	var arr: Array = _catalog.get(section, []) as Array
	for item_var in arr:
		var item: Dictionary = item_var as Dictionary
		if str(item.get("id", "")) == entry_id:
			return item
	return {}


func _make_icon_rect(path: String, min_size: Vector2) -> TextureRect:
	var tr := TextureRect.new()
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.texture = UiTheme.load_icon(path)
	tr.custom_minimum_size = min_size
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	return tr


func get_nav_button(tab_id: String) -> Button:
	return _nav_buttons.get(tab_id, null) as Button


func get_shell_snapshot() -> Dictionary:
	var gs: Node = _gs()
	var nav_labels: Dictionary = {}
	for k_var in _nav_buttons.keys():
		var k: String = str(k_var)
		var b: Button = _nav_buttons[k] as Button
		if b != null:
			nav_labels[k] = b.text
	return {
		"active_tab": _active_tab,
		"splash_visible": _splash_overlay.visible if _splash_overlay != null else false,
		"language": str(gs.get("language")) if gs != null else "ar",
		"gold": int(gs.get("gold")) if gs != null else 0,
		"gems": int(gs.get("gems")) if gs != null else 0,
		"hearts": int(gs.get("hearts")) if gs != null else 5,
		"equipped_ball": str(gs.get("equipped_ball")) if gs != null else "",
		"equipped_skin": str(gs.get("equipped_skin")) if gs != null else "",
		"nav_labels": nav_labels,
		"arena_active": _active_arena != null,
	}
