class_name AppShell
extends Control
## Unified 5-Tab Mobile App Shell for EGYSMASH (Godot 4.8).
## Includes Splash overlay, Top Resource Bar (Hearts + Timer + Refill, Gems, Gold,
## Settings/Sound, AR/EN), 5 Bottom Navigation destinations, Home, Rewards
## (Season 1 Eye of Horus + Missions), Tournaments (Daily Wheel + Offline Board),
## Kingdom 3D embed, Collection & Cannon Workshop, and Live SmashArena embed.

const UiTheme := preload("res://scripts/ui/ui_theme.gd")
const CATALOG_PATH := "res://data/meta_catalog.json"
const SMASH_ARENA_PATH := "res://scripts/arcade/smash_arena.gd"
const KINGDOM_WORLD_PATH := "res://scripts/kingdom/kingdom_world.gd"
const LOGO_PATH := "res://assets/branding/egy_logo.png"
const HERO_SPLASH_PATH := "res://assets/arcade/splash_egy.jpg"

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
		var radius: float = minf(size.x, size.y) * 0.44
		if radius <= 10.0:
			return

		# Outer golden rim
		draw_circle(center, radius + 14.0, UiTheme.GOLD_DEEP)
		draw_circle(center, radius + 8.0, UiTheme.RICH_GOLD)

		var count: int = maxi(1, wedges.size())
		var step: float = TAU / float(count)
		var font_res: Font = UiTheme.get_cairo_font()

		for i in range(count):
			var w: Dictionary = wedges[i] as Dictionary if i < wedges.size() else {}
			var a0: float = wheel_angle + float(i) * step - PI * 0.5
			var a1: float = a0 + step
			var col_hex: String = str(w.get("color_hex", "#1b52cc"))
			var col: Color = Color(col_hex)

			var pts := PackedVector2Array()
			pts.append(center)
			var segs: int = 14
			for s in range(segs + 1):
				var ang: float = lerpf(a0, a1, float(s) / float(segs))
				pts.append(center + Vector2(cos(ang), sin(ang)) * radius)
			draw_colored_polygon(pts, col)
			draw_polyline(pts, UiTheme.RICH_GOLD, 3.0)

			# Wedge text
			if font_res != null:
				var mid_ang: float = (a0 + a1) * 0.5
				var text_pos: Vector2 = center + Vector2(cos(mid_ang), sin(mid_ang)) * (radius * 0.62)
				var lbl: String = str(w.get("label_ar", "")) if is_arabic else str(w.get("label_en", ""))
				draw_set_transform(text_pos, mid_ang + PI * 0.5, Vector2.ONE)
				draw_string(font_res, Vector2(-56.0, 6.0), lbl, HORIZONTAL_ALIGNMENT_CENTER, 112.0, 18, UiTheme.TEXT_WHITE)
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# Center hub
		draw_circle(center, 34.0, UiTheme.ROYAL_BLUE_DEEP)
		draw_circle(center, 26.0, UiTheme.RICH_GOLD)
		draw_circle(center, 12.0, UiTheme.TEXT_WHITE)

		# Top pointer triangle
		var tip := Vector2(center.x, center.y - radius + 8.0)
		var ptr := PackedVector2Array([
			tip,
			Vector2(center.x - 18.0, center.y - radius - 26.0),
			Vector2(center.x + 18.0, center.y - radius - 26.0),
		])
		draw_colored_polygon(ptr, UiTheme.RUBY)
		draw_polyline(ptr, UiTheme.RICH_GOLD, 3.0)


var _catalog: Dictionary = {}
var _active_tab: String = "nav_home"
var _active_collection_subtab: String = "cannon"
var _splash_dismissed: bool = false
var _heart_tick_accum: float = 0.0
var _is_spinning_wheel: bool = false
var _last_wheel_reward_text: String = ""

# Root layout layers
var _bg_rect: ColorRect
var _shell_chrome: Control
var _top_bar: PanelContainer
var _content_host: Control
var _bottom_dock: PanelContainer
var _splash_overlay: Control
var _splash_timer: Timer

# Top Bar controls
var _lbl_hearts: Label
var _btn_hearts_plus: Button
var _lbl_gems: Label
var _lbl_gold: Label
var _btn_lang: Button
var _btn_settings: Button

# Nav buttons
var _nav_buttons: Dictionary = {} # tab_id -> Button

# View roots
var _views: Dictionary = {} # tab_id -> Control
var _view_home_content: VBoxContainer
var _view_rewards_content: VBoxContainer
var _view_tournaments_content: VBoxContainer
var _view_kingdom_host: Control
var _view_collection_content: VBoxContainer
var _collection_subtab_buttons: Dictionary = {}
var _collection_list_box: VBoxContainer

# Dynamic Home widgets
var _lbl_home_title: Label
var _lbl_home_stats: Label
var _home_hero_portrait: TextureRect
var _home_xp_bar: ProgressBar
var _lbl_home_xp: Label
var _btn_play: Button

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
var _kingdom_viewport_container: SubViewportContainer = null
var _kingdom_viewport: SubViewport = null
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
	_heart_tick_accum += delta
	if _heart_tick_accum >= 0.5:
		_heart_tick_accum = 0.0
		_refresh_top_bar()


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


func _build_ui() -> void:
	# Royal Blue full background
	_bg_rect = ColorRect.new()
	_bg_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg_rect.color = UiTheme.ROYAL_BLUE_DEEP
	add_child(_bg_rect)

	_arena_host = Node.new()
	_arena_host.name = "ArenaHost"
	add_child(_arena_host)

	# Main Hub Shell Chrome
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


func _build_top_bar(parent: Control) -> void:
	_top_bar = PanelContainer.new()
	_top_bar.name = "TopResourceBar"
	_top_bar.custom_minimum_size = Vector2(0.0, 108.0)
	var bar_sb: StyleBoxFlat = UiTheme.make_panel_style(UiTheme.DOCK_BG, UiTheme.RICH_GOLD, 0, 0, 16, 12)
	bar_sb.border_width_bottom = 3
	bar_sb.corner_radius_bottom_left = 22
	bar_sb.corner_radius_bottom_right = 22
	_top_bar.add_theme_stylebox_override("panel", bar_sb)
	parent.add_child(_top_bar)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 10)
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_top_bar.add_child(hbox)

	# 1. Hearts Pill + separate '+' button
	var heart_pill := PanelContainer.new()
	heart_pill.add_theme_stylebox_override("panel", UiTheme.make_pill_style(UiTheme.ROYAL_BLUE_DARK, UiTheme.RUBY, 20))
	hbox.add_child(heart_pill)

	var heart_row := HBoxContainer.new()
	heart_row.add_theme_constant_override("separation", 6)
	heart_pill.add_child(heart_row)

	var ico_heart := _make_icon_rect("res://assets/icons/ico_heart.png", Vector2(34.0, 34.0))
	heart_row.add_child(ico_heart)

	_lbl_hearts = Label.new()
	_lbl_hearts.text = "5/5"
	UiTheme.style_label(_lbl_hearts, 20, UiTheme.TEXT_WHITE, true)
	heart_row.add_child(_lbl_hearts)

	_btn_hearts_plus = Button.new()
	_btn_hearts_plus.name = "BtnRefillHearts"
	_btn_hearts_plus.text = "+"
	_btn_hearts_plus.custom_minimum_size = Vector2(44.0, 44.0)
	UiTheme.apply_3d_button(_btn_hearts_plus, UiTheme.EMERALD, UiTheme.RICH_GOLD, 22, 16, 8, 4)
	_btn_hearts_plus.pressed.connect(func() -> void:
		_play_sfx("ui_tap")
		_open_refill_modal("")
	)
	hbox.add_child(_btn_hearts_plus)

	# 2. Gems Pill
	var gem_pill := PanelContainer.new()
	gem_pill.add_theme_stylebox_override("panel", UiTheme.make_pill_style(UiTheme.ROYAL_BLUE_DARK, Color(0.45, 0.72, 1.0), 20))
	hbox.add_child(gem_pill)

	var gem_row := HBoxContainer.new()
	gem_row.add_theme_constant_override("separation", 6)
	gem_pill.add_child(gem_row)
	gem_row.add_child(_make_icon_rect("res://assets/icons/icon_diamond.png", Vector2(32.0, 32.0)))
	_lbl_gems = Label.new()
	_lbl_gems.text = "45"
	UiTheme.style_label(_lbl_gems, 20, UiTheme.TEXT_WHITE, true)
	gem_row.add_child(_lbl_gems)

	# 3. Gold Pill
	var gold_pill := PanelContainer.new()
	gold_pill.add_theme_stylebox_override("panel", UiTheme.make_pill_style(Color(0.45, 0.30, 0.04, 0.95), UiTheme.RICH_GOLD, 20))
	hbox.add_child(gold_pill)

	var gold_row := HBoxContainer.new()
	gold_row.add_theme_constant_override("separation", 6)
	gold_pill.add_child(gold_row)
	gold_row.add_child(_make_icon_rect("res://assets/icons/ico_coin.png", Vector2(32.0, 32.0)))
	_lbl_gold = Label.new()
	_lbl_gold.text = "2500"
	UiTheme.style_label(_lbl_gold, 20, UiTheme.TEXT_GOLD, true)
	gold_row.add_child(_lbl_gold)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_child(spacer)

	# 4. AR / EN Language Toggle
	_btn_lang = Button.new()
	_btn_lang.name = "BtnLangToggle"
	_btn_lang.text = "EN"
	_btn_lang.custom_minimum_size = Vector2(76.0, 48.0)
	UiTheme.apply_3d_button(_btn_lang, UiTheme.AMETHYST, UiTheme.RICH_GOLD, 20, 18, 12, 6)
	_btn_lang.pressed.connect(toggle_language)
	hbox.add_child(_btn_lang)

	# 5. Settings / Sound button
	_btn_settings = Button.new()
	_btn_settings.name = "BtnSettings"
	_btn_settings.icon = UiTheme.load_icon("res://assets/icons/ico_gear.png")
	_btn_settings.expand_icon = true
	_btn_settings.custom_minimum_size = Vector2(54.0, 48.0)
	UiTheme.apply_3d_button(_btn_settings, UiTheme.ROYAL_BLUE, UiTheme.RICH_GOLD, 20, 18, 8, 6)
	_btn_settings.pressed.connect(func() -> void:
		_play_sfx("ui_tap")
		_open_settings_modal()
	)
	hbox.add_child(_btn_settings)


func _build_bottom_dock(parent: Control) -> void:
	_bottom_dock = PanelContainer.new()
	_bottom_dock.name = "BottomNavBar"
	_bottom_dock.custom_minimum_size = Vector2(0.0, 146.0)
	var dock_sb: StyleBoxFlat = UiTheme.make_panel_style(UiTheme.DOCK_BG, UiTheme.RICH_GOLD, 0, 0, 10, 10)
	dock_sb.border_width_top = 4
	dock_sb.corner_radius_top_left = 26
	dock_sb.corner_radius_top_right = 26
	_bottom_dock.add_theme_stylebox_override("panel", dock_sb)
	parent.add_child(_bottom_dock)

	var hbox := HBoxContainer.new()
	hbox.name = "BottomNavButtons"
	hbox.add_theme_constant_override("separation", 8)
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_bottom_dock.add_child(hbox)

	for item_var in NAV_DEFS:
		var item: Dictionary = item_var as Dictionary
		var tab_id: String = str(item.get("id", ""))
		var icon_path: String = str(item.get("icon", ""))

		var btn := Button.new()
		btn.name = tab_id
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(120.0, 118.0)
		btn.icon = UiTheme.load_icon(icon_path)
		btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		btn.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		btn.expand_icon = true
		btn.add_theme_constant_override("icon_max_width", 56)
		btn.text = _tr(tab_id)
		btn.clip_text = false
		UiTheme.apply_3d_button(btn, UiTheme.ROYAL_BLUE_DARK, Color(0.28, 0.46, 0.86, 0.7), 19, 20, 6, 8)
		btn.pressed.connect(func() -> void:
			_play_sfx("ui_tab")
			open_tab(tab_id)
		)
		hbox.add_child(btn)
		_nav_buttons[tab_id] = btn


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
	margin.add_theme_constant_override("margin_bottom", 24)
	scroll.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 18)
	margin.add_child(vbox)
	return vbox


func _build_home_view() -> void:
	_view_home_content = _make_scroll_view("nav_home")

	# Official approved logo header (always visible regardless of language)
	var logo_center := CenterContainer.new()
	_view_home_content.add_child(logo_center)
	var logo_rect := _make_icon_rect(LOGO_PATH, Vector2(360.0, 148.0))
	logo_rect.name = "OfficialLogo"
	logo_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo_center.add_child(logo_rect)

	# Hero Illustration Card
	var hero_card := PanelContainer.new()
	hero_card.add_theme_stylebox_override("panel", UiTheme.make_panel_style(UiTheme.CARD_BG, UiTheme.RICH_GOLD, 28, 3, 18, 18))
	_view_home_content.add_child(hero_card)

	var hero_vbox := VBoxContainer.new()
	hero_vbox.add_theme_constant_override("separation", 14)
	hero_card.add_child(hero_vbox)

	var banner_row := HBoxContainer.new()
	banner_row.add_theme_constant_override("separation", 16)
	banner_row.alignment = BoxContainer.ALIGNMENT_CENTER
	hero_vbox.add_child(banner_row)

	var splash_thumb := _make_icon_rect(HERO_SPLASH_PATH, Vector2(260.0, 175.0))
	splash_thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	banner_row.add_child(splash_thumb)

	_home_hero_portrait = _make_icon_rect("res://assets/icons/hero_young_pharaoh.png", Vector2(175.0, 175.0))
	_home_hero_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	banner_row.add_child(_home_hero_portrait)

	_lbl_home_title = Label.new()
	_lbl_home_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.style_label(_lbl_home_title, 34, UiTheme.TEXT_GOLD, true)
	hero_vbox.add_child(_lbl_home_title)

	_lbl_home_stats = Label.new()
	_lbl_home_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_home_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiTheme.style_label(_lbl_home_stats, 22, UiTheme.TEXT_WHITE)
	hero_vbox.add_child(_lbl_home_stats)

	# Season mini progress on Home
	var xp_box := VBoxContainer.new()
	xp_box.add_theme_constant_override("separation", 6)
	hero_vbox.add_child(xp_box)

	_lbl_home_xp = Label.new()
	_lbl_home_xp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.style_label(_lbl_home_xp, 20, UiTheme.TEXT_MUTED)
	xp_box.add_child(_lbl_home_xp)

	_home_xp_bar = ProgressBar.new()
	_home_xp_bar.custom_minimum_size = Vector2(0.0, 24.0)
	_home_xp_bar.show_percentage = false
	UiTheme.apply_progress_style(_home_xp_bar, UiTheme.RICH_GOLD)
	xp_box.add_child(_home_xp_bar)

	# Prominent Emerald Green Play CTA
	_btn_play = Button.new()
	_btn_play.name = "BtnPlayLevel"
	_btn_play.custom_minimum_size = Vector2(0.0, 110.0)
	UiTheme.apply_3d_button(_btn_play, UiTheme.EMERALD, UiTheme.RICH_GOLD, 38, 28, 24, 18)
	_btn_play.pressed.connect(func() -> void:
		_play_sfx("ui_play")
		launch_arena(-1)
	)
	_view_home_content.add_child(_btn_play)

	# Quick Shortcuts Card
	var quick_card := PanelContainer.new()
	quick_card.add_theme_stylebox_override("panel", UiTheme.make_panel_style(UiTheme.PANEL_BG, Color(0.28, 0.48, 0.90, 0.8), 24, 2, 16, 16))
	_view_home_content.add_child(quick_card)

	var quick_grid := GridContainer.new()
	quick_grid.columns = 2
	quick_grid.add_theme_constant_override("h_separation", 12)
	quick_grid.add_theme_constant_override("v_separation", 12)
	quick_card.add_child(quick_grid)

	var shortcuts := [
		{"tab": "nav_rewards", "key": "season_title", "icon": "res://assets/icons/ico_eye_horus.png", "col": UiTheme.ROYAL_BLUE},
		{"tab": "nav_tournaments", "key": "wheel_title", "icon": "res://assets/icons/ico_gift.png", "col": UiTheme.AMETHYST},
		{"tab": "nav_kingdom", "key": "kingdom_title", "icon": "res://assets/icons/nav_kingdom.png", "col": UiTheme.GOLD_DEEP},
		{"tab": "nav_collection", "key": "tab_cannon", "icon": "res://assets/icons/cannon_royal_gold.png", "col": UiTheme.ROYAL_BLUE_DARK},
	]
	for sc_var in shortcuts:
		var sc: Dictionary = sc_var as Dictionary
		var sbtn := Button.new()
		sbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sbtn.custom_minimum_size = Vector2(0.0, 82.0)
		sbtn.text = _tr(str(sc["key"]))
		sbtn.icon = UiTheme.load_icon(str(sc["icon"]))
		sbtn.expand_icon = true
		sbtn.add_theme_constant_override("icon_max_width", 42)
		sbtn.set_meta("tr_key", str(sc["key"]))
		UiTheme.apply_3d_button(sbtn, sc["col"] as Color, UiTheme.RICH_GOLD, 20, 20, 14, 10)
		var target_tab: String = str(sc["tab"])
		sbtn.pressed.connect(func() -> void:
			_play_sfx("ui_tap")
			open_tab(target_tab)
		)
		quick_grid.add_child(sbtn)


func _build_rewards_view() -> void:
	_view_rewards_content = _make_scroll_view("nav_rewards")


func _build_tournaments_view() -> void:
	_view_tournaments_content = _make_scroll_view("nav_tournaments")


func _build_kingdom_view() -> void:
	_view_kingdom_host = Control.new()
	_view_kingdom_host.name = "View_nav_kingdom"
	_view_kingdom_host.set_anchors_preset(Control.PRESET_FULL_RECT)
	_view_kingdom_host.visible = false
	_content_host.add_child(_view_kingdom_host)
	_views["nav_kingdom"] = _view_kingdom_host


func _build_collection_view() -> void:
	_view_collection_content = _make_scroll_view("nav_collection")


func _build_modals() -> void:
	_modal_backdrop = ColorRect.new()
	_modal_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_modal_backdrop.color = Color(0.02, 0.05, 0.14, 0.72)
	_modal_backdrop.visible = false
	add_child(_modal_backdrop)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_modal_backdrop.add_child(center)

	# Refill Hearts Modal
	_refill_modal = PanelContainer.new()
	_refill_modal.custom_minimum_size = Vector2(560.0, 0.0)
	_refill_modal.add_theme_stylebox_override("panel", UiTheme.make_panel_style(UiTheme.PANEL_BG, UiTheme.RICH_GOLD, 28, 4, 28, 28))
	_refill_modal.visible = false
	center.add_child(_refill_modal)

	var rf_vbox := VBoxContainer.new()
	rf_vbox.add_theme_constant_override("separation", 18)
	_refill_modal.add_child(rf_vbox)

	var rf_ico_center := CenterContainer.new()
	rf_vbox.add_child(rf_ico_center)
	rf_ico_center.add_child(_make_icon_rect("res://assets/icons/ico_heart.png", Vector2(88.0, 88.0)))

	_lbl_refill_msg = Label.new()
	_lbl_refill_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_refill_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiTheme.style_label(_lbl_refill_msg, 26, UiTheme.TEXT_WHITE)
	rf_vbox.add_child(_lbl_refill_msg)

	_btn_refill_confirm = Button.new()
	_btn_refill_confirm.custom_minimum_size = Vector2(0.0, 74.0)
	UiTheme.apply_3d_button(_btn_refill_confirm, UiTheme.EMERALD, UiTheme.RICH_GOLD, 24, 22)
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
	_btn_refill_close.custom_minimum_size = Vector2(0.0, 62.0)
	UiTheme.apply_3d_button(_btn_refill_close, UiTheme.ROYAL_BLUE_DARK, UiTheme.RICH_GOLD, 22, 20)
	_btn_refill_close.pressed.connect(_close_modals)
	rf_vbox.add_child(_btn_refill_close)

	# Settings Modal
	_settings_modal = PanelContainer.new()
	_settings_modal.custom_minimum_size = Vector2(560.0, 0.0)
	_settings_modal.add_theme_stylebox_override("panel", UiTheme.make_panel_style(UiTheme.PANEL_BG, UiTheme.RICH_GOLD, 28, 4, 28, 28))
	_settings_modal.visible = false
	center.add_child(_settings_modal)

	var st_vbox := VBoxContainer.new()
	st_vbox.add_theme_constant_override("separation", 18)
	_settings_modal.add_child(st_vbox)

	_lbl_settings_title = Label.new()
	_lbl_settings_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.style_label(_lbl_settings_title, 32, UiTheme.TEXT_GOLD, true)
	st_vbox.add_child(_lbl_settings_title)

	_btn_sound_toggle = Button.new()
	_btn_sound_toggle.custom_minimum_size = Vector2(0.0, 72.0)
	UiTheme.apply_3d_button(_btn_sound_toggle, UiTheme.ROYAL_BLUE, UiTheme.RICH_GOLD, 24, 22)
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
	_btn_modal_lang_ar.custom_minimum_size = Vector2(0.0, 66.0)
	UiTheme.apply_3d_button(_btn_modal_lang_ar, UiTheme.ROYAL_BLUE_DARK, UiTheme.RICH_GOLD, 22, 20)
	_btn_modal_lang_ar.pressed.connect(func() -> void:
		set_language("ar")
		_refresh_settings_modal()
	)
	lang_row.add_child(_btn_modal_lang_ar)

	_btn_modal_lang_en = Button.new()
	_btn_modal_lang_en.text = "English (LTR)"
	_btn_modal_lang_en.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_modal_lang_en.custom_minimum_size = Vector2(0.0, 66.0)
	UiTheme.apply_3d_button(_btn_modal_lang_en, UiTheme.ROYAL_BLUE_DARK, UiTheme.RICH_GOLD, 22, 20)
	_btn_modal_lang_en.pressed.connect(func() -> void:
		set_language("en")
		_refresh_settings_modal()
	)
	lang_row.add_child(_btn_modal_lang_en)

	_btn_settings_close = Button.new()
	_btn_settings_close.custom_minimum_size = Vector2(0.0, 64.0)
	UiTheme.apply_3d_button(_btn_settings_close, UiTheme.EMERALD, UiTheme.RICH_GOLD, 24, 20)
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
	art_rect.texture = UiTheme.load_icon(HERO_SPLASH_PATH)
	art_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art_rect.modulate = Color(0.55, 0.70, 1.0, 0.35)
	_splash_overlay.add_child(art_rect)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_splash_overlay.add_child(center)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 24)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(vbox)

	var logo := _make_icon_rect(LOGO_PATH, Vector2(520.0, 220.0))
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	vbox.add_child(logo)

	var lbl := Label.new()
	lbl.text = "EGYSMASH"
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.style_label(lbl, 42, UiTheme.TEXT_GOLD, true)
	vbox.add_child(lbl)

	var btn_skip := Button.new()
	btn_skip.text = "ابدأ اللعب • Play"
	btn_skip.custom_minimum_size = Vector2(280.0, 72.0)
	UiTheme.apply_3d_button(btn_skip, UiTheme.EMERALD, UiTheme.RICH_GOLD, 26, 24)
	btn_skip.pressed.connect(skip_splash)
	vbox.add_child(btn_skip)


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


func open_tab(tab_id: String) -> void:
	var norm_id: String = _normalize_tab_id(tab_id)
	_active_tab = norm_id

	for key_var in _views.keys():
		var k: String = str(key_var)
		var v: Control = _views[k] as Control
		if v != null:
			v.visible = (k == norm_id)

	if norm_id == "nav_kingdom":
		if _bg_rect != null:
			_bg_rect.visible = false
		if _shell_chrome != null:
			_shell_chrome.visible = false
		_ensure_kingdom_mounted()
	else:
		if _bg_rect != null and _active_arena == null:
			_bg_rect.visible = true
		if _shell_chrome != null and _active_arena == null:
			_shell_chrome.visible = true
		_detach_kingdom_node()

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
			_lbl_hearts.text = "%d/%d  %s" % [hearts, max_hearts, _tr("hearts_full")]
		else:
			var rem: int = int(gs.call("get_heart_regen_remaining_sec")) if gs != null else 0
			var mins: int = rem / 60
			var secs: int = rem % 60
			_lbl_hearts.text = "%d/%d  %02d:%02d" % [hearts, max_hearts, mins, secs]
	if _lbl_gems != null:
		_lbl_gems.text = str(gems)
	if _lbl_gold != null:
		_lbl_gold.text = str(gold)
	if _btn_lang != null:
		_btn_lang.text = _tr("lang_btn")
	if _btn_arena_back != null:
		_btn_arena_back.text = _tr("back_home")


func _refresh_nav_styles() -> void:
	for tab_id_var in _nav_buttons.keys():
		var tab_id: String = str(tab_id_var)
		var btn: Button = _nav_buttons[tab_id] as Button
		if btn == null:
			continue
		btn.text = _tr(tab_id)
		var active: bool = (tab_id == _active_tab)
		var bg: Color = UiTheme.ROYAL_BLUE_LIGHT if active else UiTheme.ROYAL_BLUE_DARK
		var border: Color = UiTheme.RICH_GOLD if active else Color(0.28, 0.46, 0.86, 0.7)
		UiTheme.apply_3d_button(btn, bg, border, 19, 20, 6, 8)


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
	var levels_won: int = int(gs.get("total_levels_won")) if gs != null else 0
	var smashed: int = int(gs.get("total_targets_smashed")) if gs != null else 0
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
			_lbl_home_stats.text = "الدور الحالي: %d  •  النجوم: %d  •  الأهداف المحطمة: %d  •  الانتصارات: %d" % [current_lv, total_stars, smashed, levels_won]
		else:
			_lbl_home_stats.text = "Level %d  •  Stars: %d  •  Smashed: %d  •  Wins: %d" % [current_lv, total_stars, smashed, levels_won]

	var season_dict: Dictionary = _catalog.get("season", {}) as Dictionary
	var max_xp: int = maxi(100, int(season_dict.get("max_xp", 600)))
	if _home_xp_bar != null:
		_home_xp_bar.max_value = float(max_xp)
		_home_xp_bar.value = clampf(float(season_xp), 0.0, float(max_xp))
	if _lbl_home_xp != null:
		_lbl_home_xp.text = "%s  (%d / %d XP)" % [_tr("season_title"), season_xp, max_xp]

	if _btn_play != null:
		_btn_play.text = _tr("play_level") % current_lv

	# Update quick shortcut labels on language switch
	for node in _view_home_content.find_children("*", "Button", true, false):
		var b: Button = node as Button
		if b != null and b.has_meta("tr_key"):
			b.text = _tr(str(b.get_meta("tr_key")))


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

	# Season 1 Card
	var season_dict: Dictionary = _catalog.get("season", {}) as Dictionary
	var max_xp: int = maxi(100, int(season_dict.get("max_xp", 600)))

	var season_panel := PanelContainer.new()
	season_panel.add_theme_stylebox_override("panel", UiTheme.make_panel_style(UiTheme.CARD_BG, UiTheme.RICH_GOLD, 26, 3, 20, 18))
	_view_rewards_content.add_child(season_panel)

	var s_vbox := VBoxContainer.new()
	s_vbox.add_theme_constant_override("separation", 12)
	season_panel.add_child(s_vbox)

	var s_head := HBoxContainer.new()
	s_head.add_theme_constant_override("separation", 12)
	s_vbox.add_child(s_head)
	s_head.add_child(_make_icon_rect("res://assets/icons/ico_eye_horus.png", Vector2(54.0, 54.0)))

	var s_title := Label.new()
	s_title.text = str(season_dict.get("title_ar" if _is_ar() else "title_en", _tr("season_title")))
	s_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.style_label(s_title, 28, UiTheme.TEXT_GOLD, true)
	s_head.add_child(s_title)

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
	prem_card.add_theme_stylebox_override("panel", UiTheme.make_panel_style(Color(0.14, 0.10, 0.28, 0.90), Color(0.55, 0.45, 0.78, 0.65), 18, 2, 14, 10))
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
		var border_col: Color = UiTheme.EMERALD if can_claim else (UiTheme.RICH_GOLD if is_claimed else Color(0.28, 0.46, 0.85, 0.7))
		row_card.add_theme_stylebox_override("panel", UiTheme.make_panel_style(UiTheme.PANEL_BG, border_col, 20, 2, 16, 12))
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
		hbox.add_child(_make_icon_rect(ico_path, Vector2(46.0, 46.0)))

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
		UiTheme.style_label(lbl_req, 18, UiTheme.TEXT_GOLD)
		info_v.add_child(lbl_req)

		var btn := Button.new()
		btn.name = "BtnTier_" + tid
		btn.custom_minimum_size = Vector2(150.0, 56.0)
		if is_claimed:
			btn.text = _tr("claimed")
			btn.disabled = true
			UiTheme.apply_3d_button(btn, UiTheme.SLATE_DISABLED, UiTheme.RICH_GOLD, 20, 18)
		elif can_claim:
			btn.text = _tr("claim")
			UiTheme.apply_3d_button(btn, UiTheme.EMERALD, UiTheme.RICH_GOLD, 20, 18)
			btn.pressed.connect(func() -> void:
				_play_sfx("ui_reward")
				claim_season_tier_by_id(tid)
			)
		else:
			btn.text = _tr("locked")
			btn.disabled = true
			UiTheme.apply_3d_button(btn, UiTheme.SLATE_DISABLED, Color(0.4, 0.5, 0.7, 0.5), 20, 18)
		hbox.add_child(btn)

	# Daily & Weekly Missions Header
	var m_header := Label.new()
	m_header.text = _tr("missions_title")
	UiTheme.style_label(m_header, 30, UiTheme.TEXT_GOLD, true)
	_view_rewards_content.add_child(m_header)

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
		var m_border: Color = UiTheme.EMERALD if m_ready else UiTheme.RICH_GOLD
		m_card.add_theme_stylebox_override("panel", UiTheme.make_panel_style(UiTheme.CARD_BG, m_border, 22, 2, 18, 14))
		_view_rewards_content.add_child(m_card)

		var mh := HBoxContainer.new()
		mh.add_theme_constant_override("separation", 12)
		m_card.add_child(mh)

		mh.add_child(_make_icon_rect("res://assets/icons/ico_missions.png", Vector2(50.0, 50.0)))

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
		UiTheme.style_label(m_sub, 18, UiTheme.TEXT_GOLD)
		mv.add_child(m_sub)

		var m_btn := Button.new()
		m_btn.name = "BtnMission_" + mid
		m_btn.custom_minimum_size = Vector2(146.0, 56.0)
		if m_claimed:
			m_btn.text = _tr("claimed")
			m_btn.disabled = true
			UiTheme.apply_3d_button(m_btn, UiTheme.SLATE_DISABLED, UiTheme.RICH_GOLD, 20, 18)
		elif m_ready:
			m_btn.text = _tr("claim")
			UiTheme.apply_3d_button(m_btn, UiTheme.EMERALD, UiTheme.RICH_GOLD, 20, 18)
			m_btn.pressed.connect(func() -> void:
				_play_sfx("ui_reward")
				claim_mission_by_id(mid)
			)
		else:
			m_btn.text = "%d/%d" % [mini(cur_val, target_val), target_val]
			m_btn.disabled = true
			UiTheme.apply_3d_button(m_btn, UiTheme.SLATE_DISABLED, Color(0.4, 0.5, 0.7, 0.5), 18, 18)
		mh.add_child(m_btn)


func _rebuild_tournaments_view() -> void:
	_clear_children(_view_tournaments_content)
	var gs: Node = _gs()
	var can_spin: bool = bool(gs.call("can_spin_daily_wheel")) if gs != null else true
	var wedges: Array = _catalog.get("wheel_wedges", []) as Array

	# Golden Streak Wheel Card
	var wheel_card := PanelContainer.new()
	wheel_card.add_theme_stylebox_override("panel", UiTheme.make_panel_style(UiTheme.CARD_BG, UiTheme.RICH_GOLD, 28, 3, 20, 20))
	_view_tournaments_content.add_child(wheel_card)

	var wv := VBoxContainer.new()
	wv.add_theme_constant_override("separation", 14)
	wv.alignment = BoxContainer.ALIGNMENT_CENTER
	wheel_card.add_child(wv)

	var w_title := Label.new()
	w_title.text = _tr("wheel_title")
	w_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.style_label(w_title, 30, UiTheme.TEXT_GOLD, true)
	wv.add_child(w_title)

	var w_center := CenterContainer.new()
	wv.add_child(w_center)
	_wheel_canvas = GoldenWheelCanvas.new()
	_wheel_canvas.wedges = wedges
	_wheel_canvas.is_arabic = _is_ar()
	w_center.add_child(_wheel_canvas)

	_lbl_wheel_result = Label.new()
	_lbl_wheel_result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_wheel_result.text = _last_wheel_reward_text
	_lbl_wheel_result.visible = not _last_wheel_reward_text.is_empty()
	UiTheme.style_label(_lbl_wheel_result, 24, UiTheme.TEXT_GOLD, true)
	wv.add_child(_lbl_wheel_result)

	_btn_spin_wheel = Button.new()
	_btn_spin_wheel.name = "BtnSpinWheel"
	_btn_spin_wheel.custom_minimum_size = Vector2(0.0, 78.0)
	if can_spin and not _is_spinning_wheel:
		_btn_spin_wheel.text = _tr("spin_free")
		_btn_spin_wheel.disabled = false
		UiTheme.apply_3d_button(_btn_spin_wheel, UiTheme.EMERALD, UiTheme.RICH_GOLD, 26, 24)
		_btn_spin_wheel.pressed.connect(func() -> void:
			_play_sfx("ui_wheel")
			spin_daily_wheel(-1)
		)
	else:
		_btn_spin_wheel.text = _tr("spun_today")
		_btn_spin_wheel.disabled = true
		UiTheme.apply_3d_button(_btn_spin_wheel, UiTheme.SLATE_DISABLED, UiTheme.RICH_GOLD, 24, 24)
	wv.add_child(_btn_spin_wheel)

	# Offline Local Champions Leaderboard
	var lb_card := PanelContainer.new()
	lb_card.add_theme_stylebox_override("panel", UiTheme.make_panel_style(UiTheme.PANEL_BG, UiTheme.RICH_GOLD, 26, 2, 18, 18))
	_view_tournaments_content.add_child(lb_card)

	var lb_v := VBoxContainer.new()
	lb_v.add_theme_constant_override("separation", 10)
	lb_card.add_child(lb_v)

	var lb_head := HBoxContainer.new()
	lb_head.add_theme_constant_override("separation", 10)
	lb_v.add_child(lb_head)
	lb_head.add_child(_make_icon_rect("res://assets/icons/ico_trophy.png", Vector2(46.0, 46.0)))

	var lb_title := Label.new()
	lb_title.text = _tr("leaderboard_offline")
	lb_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.style_label(lb_title, 24, UiTheme.TEXT_GOLD, true)
	lb_head.add_child(lb_title)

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

	# Player's local row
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
	var bg: Color = Color(0.10, 0.42, 0.28, 0.92) if highlight else UiTheme.CARD_BG
	var border: Color = UiTheme.EMERALD if highlight else Color(0.28, 0.48, 0.88, 0.65)
	pc.add_theme_stylebox_override("panel", UiTheme.make_panel_style(bg, border, 18, 2, 14, 10))

	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	pc.add_child(h)

	var r_lbl := Label.new()
	r_lbl.text = "#%d" % rank
	r_lbl.custom_minimum_size = Vector2(46.0, 0.0)
	UiTheme.style_label(r_lbl, 22, UiTheme.TEXT_GOLD, true)
	h.add_child(r_lbl)

	h.add_child(_make_icon_rect(icon_path, Vector2(42.0, 42.0)))

	var n_lbl := Label.new()
	n_lbl.text = title
	n_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.style_label(n_lbl, 21, UiTheme.TEXT_WHITE, true)
	h.add_child(n_lbl)

	var s_lbl := Label.new()
	s_lbl.text = ("%d نقطة  •  دور %d" % [score, level]) if _is_ar() else ("%d pts  •  Lv %d" % [score, level])
	UiTheme.style_label(s_lbl, 19, UiTheme.TEXT_GOLD)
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
		_kingdom_fallback_panel.add_theme_stylebox_override("panel", UiTheme.make_panel_style(UiTheme.CARD_BG, UiTheme.RICH_GOLD, 28, 3, 28, 28))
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
		UiTheme.style_label(ks, 22, UiTheme.TEXT_WHITE)
		kv.add_child(ks)


func _rebuild_collection_view() -> void:
	_clear_children(_view_collection_content)
	_collection_subtab_buttons.clear()

	var header := Label.new()
	header.text = _tr("collection_title")
	UiTheme.style_label(header, 28, UiTheme.TEXT_GOLD, true)
	_view_collection_content.add_child(header)

	# 3 Sub-tab buttons: Cannon Upgrades / Balls / Pharaoh Lion Skins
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
		btn.custom_minimum_size = Vector2(0.0, 64.0)
		btn.text = _tr(str(sub_keys[sub_id]))
		var is_sel: bool = (sub_id == _active_collection_subtab)
		var bg: Color = UiTheme.EMERALD if is_sel else UiTheme.ROYAL_BLUE_DARK
		UiTheme.apply_3d_button(btn, bg, UiTheme.RICH_GOLD, 21, 18, 10, 8)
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
		card.add_theme_stylebox_override("panel", UiTheme.make_panel_style(UiTheme.CARD_BG, UiTheme.RICH_GOLD, 22, 2, 18, 14))
		box.add_child(card)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		card.add_child(row)

		row.add_child(_make_icon_rect(str(sd["icon"]), Vector2(62.0, 62.0)))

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
		UiTheme.style_label(lbl_stat, 20, UiTheme.TEXT_GOLD)
		info.add_child(lbl_stat)

		var btn := Button.new()
		btn.name = "BtnUpgrade_" + stat_id
		btn.custom_minimum_size = Vector2(180.0, 64.0)
		if is_max:
			btn.text = "MAX"
			btn.disabled = true
			UiTheme.apply_3d_button(btn, UiTheme.SLATE_DISABLED, UiTheme.RICH_GOLD, 20, 18)
		else:
			btn.text = "%d %s" % [cost, "ذهب" if _is_ar() else "Gold"]
			btn.disabled = gold < cost
			var bcol: Color = UiTheme.EMERALD if gold >= cost else UiTheme.SLATE_DISABLED
			UiTheme.apply_3d_button(btn, bcol, UiTheme.RICH_GOLD, 20, 18)
			btn.pressed.connect(func() -> void:
				_play_sfx("ui_upgrade")
				upgrade_cannon_stat(stat_id)
			)
		row.add_child(btn)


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
		var border: Color = UiTheme.EMERALD if is_equipped else UiTheme.RICH_GOLD
		card.add_theme_stylebox_override("panel", UiTheme.make_panel_style(UiTheme.CARD_BG, border, 22, 3 if is_equipped else 2, 18, 14))
		box.add_child(card)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		card.add_child(row)

		row.add_child(_make_icon_rect(str(b.get("icon", "res://assets/icons/ico_star.png")), Vector2(60.0, 60.0)))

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
		UiTheme.style_label(lbl_sum, 18, UiTheme.TEXT_GOLD)
		info.add_child(lbl_sum)

		var btn := Button.new()
		btn.name = "BtnBall_" + bid
		btn.custom_minimum_size = Vector2(170.0, 62.0)
		if is_equipped:
			btn.text = _tr("equipped")
			btn.disabled = true
			UiTheme.apply_3d_button(btn, UiTheme.EMERALD_DARK, UiTheme.RICH_GOLD, 20, 18)
		elif is_owned:
			btn.text = _tr("equip")
			UiTheme.apply_3d_button(btn, UiTheme.ROYAL_BLUE, UiTheme.RICH_GOLD, 20, 18)
			btn.pressed.connect(func() -> void:
				_play_sfx("ui_tap")
				select_ball(bid)
			)
		else:
			var cur_lbl: String = ("جوهرة" if _is_ar() else "Gems") if currency == "gems" else ("ذهب" if _is_ar() else "Gold")
			btn.text = "%s (%d %s)" % [_tr("buy"), cost, cur_lbl]
			btn.disabled = not affordable
			UiTheme.apply_3d_button(btn, UiTheme.EMERALD if affordable else UiTheme.SLATE_DISABLED, UiTheme.RICH_GOLD, 18, 18)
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
		var border: Color = UiTheme.EMERALD if is_equipped else UiTheme.RICH_GOLD
		card.add_theme_stylebox_override("panel", UiTheme.make_panel_style(UiTheme.CARD_BG, border, 22, 3 if is_equipped else 2, 18, 14))
		box.add_child(card)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		card.add_child(row)

		row.add_child(_make_icon_rect(str(s.get("icon", "res://assets/icons/hero_young_pharaoh.png")), Vector2(72.0, 72.0)))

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
		btn.custom_minimum_size = Vector2(170.0, 62.0)
		if is_equipped:
			btn.text = _tr("equipped")
			btn.disabled = true
			UiTheme.apply_3d_button(btn, UiTheme.EMERALD_DARK, UiTheme.RICH_GOLD, 20, 18)
		elif is_owned:
			btn.text = _tr("equip")
			UiTheme.apply_3d_button(btn, UiTheme.ROYAL_BLUE, UiTheme.RICH_GOLD, 20, 18)
			btn.pressed.connect(func() -> void:
				_play_sfx("ui_tap")
				select_skin(sid)
			)
		else:
			var cur_lbl: String = ("جوهرة" if _is_ar() else "Gems") if currency == "gems" else ("ذهب" if _is_ar() else "Gold")
			btn.text = "%s (%d %s)" % [_tr("buy"), cost, cur_lbl]
			btn.disabled = not affordable
			UiTheme.apply_3d_button(btn, UiTheme.EMERALD if affordable else UiTheme.SLATE_DISABLED, UiTheme.RICH_GOLD, 18, 18)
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
	_detach_kingdom_node()
	_active_arena = (arena_script as GDScript).new() as Node
	_arena_host.add_child(_active_arena)
	if level_id > 0 and _active_arena.has_method("load_level"):
		_active_arena.call_deferred("load_level", level_id)

	# Non-intrusive Back Home button at bottom-left on higher CanvasLayer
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
	_btn_arena_back.offset_bottom = -36.0
	_btn_arena_back.offset_right = 210.0
	_btn_arena_back.offset_top = -104.0
	_btn_arena_back.text = _tr("back_home")
	UiTheme.apply_3d_button(_btn_arena_back, UiTheme.ROYAL_BLUE_DARK, UiTheme.RICH_GOLD, 22, 20)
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
	if _bg_rect != null:
		_bg_rect.visible = true
	_shell_chrome.visible = true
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
