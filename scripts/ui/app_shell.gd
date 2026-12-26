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

const LOGO_PATH := "res://assets/branding/logo_egysmash_3d.png"
const LOBBY_HERO_PATH := "res://assets/branding/egy_lobby_hero.jpg"
const SPLASH_BG_PATH := "res://assets/branding/egy_loading_mascot.jpg"
const AVATAR_DEFAULT_PATH := "res://assets/branding/egy_avatar.jpg"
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
		var font_res: Font = UiTheme.get_font("ar" if is_arabic else "en", 700)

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
			draw_polyline(pts, UiTheme.GOLD_BRIGHT, 2.0)

			# Rim bulb stud
			var stud_pos: Vector2 = center + Vector2(cos(a0), sin(a0)) * (radius + 9.0)
			draw_circle(stud_pos, 5.0, Color(1.0, 0.96, 0.78))

			# Wedge text (high contrast dark navy ink on bright gold/yellow wedges)
			if font_res != null:
				var mid_ang: float = (a0 + a1) * 0.5
				var text_pos: Vector2 = center + Vector2(cos(mid_ang), sin(mid_ang)) * (radius * 0.62)
				var lbl: String = str(w.get("label_ar", "")) if is_arabic else str(w.get("label_en", ""))
				var is_light: bool = col.get_luminance() > 0.58
				var txt_col: Color = UiTheme.ROYAL_BLUE_DEEP if is_light else UiTheme.TEXT_WHITE
				var out_col: Color = Color(1.0, 1.0, 1.0, 0.45) if is_light else Color(0.04, 0.08, 0.22, 0.72)
				draw_set_transform(text_pos, mid_ang + PI * 0.5, Vector2.ONE)
				draw_string_outline(font_res, Vector2(-60.0, 6.0), lbl, HORIZONTAL_ALIGNMENT_CENTER, 120.0, 18, 2, out_col)
				draw_string(font_res, Vector2(-60.0, 6.0), lbl, HORIZONTAL_ALIGNMENT_CENTER, 120.0, 18, txt_col)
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
var _is_spinning_wheel: bool = false
var _last_wheel_reward_text: String = ""

# Root layout layers
var _bg_rect: ColorRect
var _subscreen_bg: TextureRect
var _home_bg_clip: Control
var _home_bg_art: TextureRect
var _shell_chrome: Control
var _top_bar: PanelContainer
var _top_bar_vignette: TextureRect
var _content_host: Control
var _bottom_dock: PanelContainer
var _splash_overlay: Control
var _splash_bg_art: TextureRect
var _splash_logo: TextureRect
var _lbl_splash_loading: Label
var _splash_timer: Timer

# Top Bar controls
var _avatar_tex: TextureRect
var _lbl_hearts: Label
var _lbl_hearts_timer: Label
var _btn_hearts_plus: Button
var _lbl_gems: Label
var _lbl_gold: Label
var _btn_gold_plus: Button
var _btn_lang: Button = null # Intentionally absent from top bar (language toggle lives in Settings modal)
var _btn_settings: Button

# Nav buttons, visuals & notification badges
var _nav_buttons: Dictionary = {} # tab_id -> Button
var _nav_visuals: Dictionary = {} # tab_id -> Dictionary {dome, divider, icon_holder, label}
var _nav_badges: Dictionary = {} # tab_id -> PanelContainer

# View roots
var _views: Dictionary = {} # tab_id -> Control
var _view_home_root: Control
var _view_home_logo: TextureRect = null # Intentionally null: Home bunting & lion hero stay 100% unobstructed
var _home_badges: Array = [] # Array of Dictionary {lbl, key_ar, key_en, notif, badge_type, dynamic_kind}
var _view_rewards_content: VBoxContainer
var _view_tournaments_content: VBoxContainer
var _view_kingdom_host: Control
var _view_collection_content: VBoxContainer
var _collection_subtab_buttons: Dictionary = {}
var _collection_list_box: VBoxContainer

# Dynamic Home widgets (kept wired & crisp)
var _lbl_home_title: Label = null
var _lbl_home_stats: Label = null
var _home_hero_portrait: TextureRect = null
var _home_xp_bar: ProgressBar = null
var _lbl_home_xp: Label = null
var _kingdom_row: HBoxContainer
var _kingdom_content_row: HBoxContainer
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
var _lbl_settings_audio: Label
var _btn_sound_toggle: Button
var _lbl_settings_lang: Label
var _btn_modal_lang_ar: Button
var _btn_modal_lang_en: Button
var _lbl_quality_title: Label
var _quality_buttons: Dictionary = {} # profile -> Button
var _btn_reduce_motion: Button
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


func _reduce_motion() -> bool:
	var gs: Node = _gs()
	if gs != null and gs.has_method("get_reduce_motion"):
		return bool(gs.call("get_reduce_motion"))
	return false


func _animate_press_down(target: Control) -> void:
	if target == null:
		return
	target.pivot_offset = target.size * 0.5
	if _reduce_motion():
		target.scale = Vector2.ONE
	else:
		target.scale = Vector2(0.97, 0.97)


func _animate_press_up(target: Control) -> void:
	if target == null:
		return
	target.pivot_offset = target.size * 0.5
	if _reduce_motion() or not is_inside_tree():
		target.scale = Vector2.ONE
		return
	var tw := create_tween()
	tw.set_trans(Tween.TRANS_QUAD)
	tw.set_ease(Tween.EASE_OUT)
	tw.tween_property(target, "scale", Vector2.ONE, 0.08)


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UiTheme.build_app_theme(_is_ar())
	_load_catalog()
	_build_ui()
	_connect_autoloads()
	_apply_language_direction()
	refresh_all()
	open_tab("nav_home")

	if not _splash_dismissed:
		_splash_timer = Timer.new()
		_splash_timer.one_shot = true
		_splash_timer.wait_time = 2.6
		_splash_timer.timeout.connect(skip_splash)
		add_child(_splash_timer)
		_splash_timer.start()


func _process(delta: float) -> void:
	if _shell_chrome == null or not _shell_chrome.visible:
		return
	var gs: Node = _gs()
	if gs == null or int(gs.get("hearts")) >= 5:
		return
	_heart_tick_accum += delta
	if _heart_tick_accum >= 0.5:
		_heart_tick_accum = 0.0
		var hearts: int = int(gs.get("hearts"))
		if _lbl_hearts != null:
			_lbl_hearts.text = "%d/5" % hearts
		if _lbl_hearts_timer != null:
			if hearts >= 5:
				_lbl_hearts_timer.visible = false
			else:
				var rem: int = int(gs.call("get_heart_regen_remaining_sec"))
				_lbl_hearts_timer.text = "%02d:%02d" % [rem / 60, rem % 60]
				_lbl_hearts_timer.visible = true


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
	_home_bg_art.scale = Vector2.ONE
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


func _make_empty_button_style(btn: Button) -> void:
	var empty := StyleBoxEmpty.new()
	btn.add_theme_stylebox_override("normal", empty)
	btn.add_theme_stylebox_override("hover", empty)
	btn.add_theme_stylebox_override("pressed", empty)
	btn.add_theme_stylebox_override("focus", empty)
	btn.add_theme_stylebox_override("disabled", empty)


func _make_top_pill_panel(
	top_col: Color,
	mid_col: Color,
	bot_col: Color,
	lip_col: Color,
	border_col: Color = UiTheme.GOLD_RIM
) -> Dictionary:
	var pill := PanelContainer.new()
	pill.custom_minimum_size = Vector2(0.0, 76.0)
	pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pill.add_theme_stylebox_override("panel", StyleBoxEmpty.new())

	var surface := UiTheme.make_glossy_surface(
		top_col,
		mid_col,
		bot_col,
		border_col,
		4,
		lip_col,
		6.5,
		38, 38, 38, 38,
		0.40,
		0.48,
		0.28,
		10
	)
	pill.add_child(surface)

	var content_margin := MarginContainer.new()
	content_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content_margin.add_theme_constant_override("margin_left", 12)
	content_margin.add_theme_constant_override("margin_right", 12)
	content_margin.add_theme_constant_override("margin_top", 6)
	content_margin.add_theme_constant_override("margin_bottom", 6)
	pill.add_child(content_margin)

	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.layout_direction = Control.LAYOUT_DIRECTION_LTR
	row.add_theme_constant_override("separation", 9)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	content_margin.add_child(row)

	return {"pill": pill, "row": row}


func _make_plus_circle_button(node_name: String) -> Button:
	var btn := Button.new()
	btn.name = node_name
	btn.custom_minimum_size = Vector2(44.0, 44.0)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_make_empty_button_style(btn)

	var surface := UiTheme.make_glossy_surface(
		Color("#3ef088"),
		Color("#1cc75e"),
		Color("#0c8f3e"),
		Color("#e4ffef"),
		3,
		Color("#065e27"),
		3.0,
		22, 22, 22, 22,
		0.36,
		0.48,
		0.22,
		4
	)
	btn.add_child(surface)

	var lbl := Label.new()
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	lbl.text = "+"
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.offset_top = -3.0
	var f: Font = UiTheme.get_numeric_font(700)
	if f != null:
		lbl.add_theme_font_override("font", f)
	lbl.add_theme_font_size_override("font_size", 30)
	lbl.add_theme_color_override("font_color", UiTheme.TEXT_WHITE)
	lbl.add_theme_color_override("font_shadow_color", Color(0.02, 0.30, 0.12, 0.72))
	lbl.add_theme_constant_override("shadow_offset_y", 2)
	btn.add_child(lbl)

	btn.button_down.connect(func() -> void: _animate_press_down(btn))
	btn.button_up.connect(func() -> void: _animate_press_up(btn))
	return btn


func _style_top_currency_label(lbl: Label, outline_col: Color) -> void:
	var f: Font = UiTheme.get_numeric_font(700)
	if f != null:
		lbl.add_theme_font_override("font", f)
	lbl.add_theme_font_size_override("font_size", 32)
	lbl.add_theme_color_override("font_color", UiTheme.TEXT_WHITE)
	lbl.add_theme_color_override("font_outline_color", outline_col)
	lbl.add_theme_constant_override("outline_size", 4)
	lbl.add_theme_color_override("font_shadow_color", Color(outline_col.r, outline_col.g, outline_col.b, 0.72))
	lbl.add_theme_constant_override("shadow_offset_x", 0)
	lbl.add_theme_constant_override("shadow_offset_y", 3)
	lbl.add_theme_constant_override("shadow_outline_size", 2)


func _build_top_bar(parent: Control) -> void:
	_top_bar = PanelContainer.new()
	_top_bar.name = "TopResourceBar"
	_top_bar.custom_minimum_size = Vector2(0.0, 126.0)
	_top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_bar.layout_direction = Control.LAYOUT_DIRECTION_LTR
	_top_bar.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	parent.add_child(_top_bar)

	# Subtle sunlit sky-to-clear vignette behind Home top pills (matching bl_02_lobby_ar.png)
	_top_bar_vignette = TextureRect.new()
	_top_bar_vignette.name = "TopBarVignette"
	_top_bar_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_bar_vignette.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_top_bar_vignette.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_top_bar_vignette.texture = UiTheme.get_vertical_gradient(
		Color(0.03, 0.11, 0.34, 0.44),
		Color(0.03, 0.11, 0.34, 0.0)
	)
	_top_bar_vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_top_bar_vignette.stretch_mode = TextureRect.STRETCH_SCALE
	_top_bar.add_child(_top_bar_vignette)

	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 8)
	_top_bar.add_child(margin)

	# Strict LTR layout: Avatar Left | Gold/Gems/Hearts Strip Center | Gear Right (zero purple EN button)
	var hbox := HBoxContainer.new()
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.layout_direction = Control.LAYOUT_DIRECTION_LTR
	hbox.add_theme_constant_override("separation", 12)
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	margin.add_child(hbox)

	# 1. Circular Lion Avatar (egy_avatar.jpg) with gold-blue ring
	var avatar_wrap := Control.new()
	avatar_wrap.name = "TopAvatarWrap"
	avatar_wrap.custom_minimum_size = Vector2(100.0, 100.0)
	avatar_wrap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hbox.add_child(avatar_wrap)

	var avatar_ring := Panel.new()
	avatar_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	avatar_ring.set_anchors_preset(Control.PRESET_FULL_RECT)
	var ring_sb := StyleBoxFlat.new()
	ring_sb.bg_color = Color("#1648b8")
	ring_sb.border_color = UiTheme.GOLD_RIM
	ring_sb.set_border_width_all(5)
	ring_sb.set_corner_radius_all(50)
	ring_sb.shadow_color = Color(0.02, 0.08, 0.28, 0.45)
	ring_sb.shadow_size = 10
	ring_sb.shadow_offset = Vector2(0.0, 5.0)
	ring_sb.anti_aliasing = true
	avatar_ring.add_theme_stylebox_override("panel", ring_sb)
	avatar_wrap.add_child(avatar_ring)

	var avatar_frame := UiTheme.make_clipped_image(
		AVATAR_DEFAULT_PATH,
		Vector2(88.0, 88.0),
		44,
		Color("#2a7bff"),
		3,
		TextureRect.STRETCH_KEEP_ASPECT_COVERED
	)
	avatar_frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	avatar_frame.offset_left = 5.0
	avatar_frame.offset_top = 5.0
	avatar_frame.offset_right = -5.0
	avatar_frame.offset_bottom = -5.0
	avatar_wrap.add_child(avatar_frame)
	_avatar_tex = avatar_frame.find_child("ClippedTexture", true, false) as TextureRect

	var avatar_btn := Button.new()
	avatar_btn.name = "BtnAvatarSkins"
	avatar_btn.flat = true
	avatar_btn.set_anchors_preset(Control.PRESET_FULL_RECT)
	_make_empty_button_style(avatar_btn)
	avatar_btn.pressed.connect(func() -> void:
		_play_sfx("ui_tap")
		_active_collection_subtab = "skins"
		open_tab("nav_collection")
	)
	avatar_btn.button_down.connect(func() -> void: _animate_press_down(avatar_wrap))
	avatar_btn.button_up.connect(func() -> void: _animate_press_up(avatar_wrap))
	avatar_wrap.add_child(avatar_btn)

	# Centered resource strip
	var res_strip := HBoxContainer.new()
	res_strip.name = "TopResourceStrip"
	res_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	res_strip.layout_direction = Control.LAYOUT_DIRECTION_LTR
	res_strip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	res_strip.alignment = BoxContainer.ALIGNMENT_CENTER
	res_strip.add_theme_constant_override("separation", 14)
	hbox.add_child(res_strip)

	# 2. Gold Capsule (royal blue glossy pill with gold rim, ico_coin.png, Fredoka number, green '+')
	var gold_pack := _make_top_pill_panel(
		UiTheme.PILL_GOLD_TOP,
		UiTheme.PILL_GOLD_MID,
		UiTheme.PILL_GOLD_BOT,
		UiTheme.PILL_GOLD_LIP,
		UiTheme.GOLD_RIM
	)
	var gold_pill: PanelContainer = gold_pack["pill"] as PanelContainer
	gold_pill.name = "GoldCapsule"
	var gold_row: HBoxContainer = gold_pack["row"] as HBoxContainer
	res_strip.add_child(gold_pill)

	gold_row.add_child(_make_icon_rect("res://assets/icons/ico_coin.png", Vector2(52.0, 52.0)))
	_lbl_gold = Label.new()
	_lbl_gold.text = "2,500"
	_style_top_currency_label(_lbl_gold, Color("#0a3b82"))
	gold_row.add_child(_lbl_gold)

	_btn_gold_plus = _make_plus_circle_button("BtnGoldWorkshop")
	_btn_gold_plus.pressed.connect(func() -> void:
		_play_sfx("ui_tap")
		_active_collection_subtab = "cannon"
		open_tab("nav_collection")
	)
	gold_row.add_child(_btn_gold_plus)

	# 3. Gems Capsule (sky-blue glossy pill with gold rim, icon_diamond.png, Fredoka number)
	var gem_pack := _make_top_pill_panel(
		UiTheme.PILL_GEMS_TOP,
		UiTheme.PILL_GEMS_MID,
		UiTheme.PILL_GEMS_BOT,
		UiTheme.PILL_GEMS_LIP,
		UiTheme.GOLD_RIM
	)
	var gem_pill: PanelContainer = gem_pack["pill"] as PanelContainer
	gem_pill.name = "GemsCapsule"
	var gem_row: HBoxContainer = gem_pack["row"] as HBoxContainer
	res_strip.add_child(gem_pill)

	gem_row.add_child(_make_icon_rect("res://assets/icons/icon_diamond.png", Vector2(50.0, 50.0)))
	_lbl_gems = Label.new()
	_lbl_gems.text = "45"
	_style_top_currency_label(_lbl_gems, Color("#074d7a"))
	gem_row.add_child(_lbl_gems)

	# 4. Hearts Capsule (ruby-pink glossy pill with gold rim, ico_heart.png, '5/5', green '+')
	var heart_pack := _make_top_pill_panel(
		UiTheme.PILL_HEARTS_TOP,
		UiTheme.PILL_HEARTS_MID,
		UiTheme.PILL_HEARTS_BOT,
		UiTheme.PILL_HEARTS_LIP,
		UiTheme.GOLD_RIM
	)
	var heart_pill: PanelContainer = heart_pack["pill"] as PanelContainer
	heart_pill.name = "HeartsCapsule"
	var heart_row: HBoxContainer = heart_pack["row"] as HBoxContainer
	res_strip.add_child(heart_pill)

	heart_row.add_child(_make_icon_rect("res://assets/icons/ico_heart.png", Vector2(52.0, 52.0)))

	var hearts_stack := VBoxContainer.new()
	hearts_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hearts_stack.alignment = BoxContainer.ALIGNMENT_CENTER
	hearts_stack.add_theme_constant_override("separation", -4)
	heart_row.add_child(hearts_stack)

	_lbl_hearts = Label.new()
	_lbl_hearts.text = "5/5"
	_lbl_hearts.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_top_currency_label(_lbl_hearts, Color("#7d0d30"))
	hearts_stack.add_child(_lbl_hearts)

	_lbl_hearts_timer = Label.new()
	_lbl_hearts_timer.text = ""
	_lbl_hearts_timer.visible = false
	_lbl_hearts_timer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var tf: Font = UiTheme.get_numeric_font(700)
	if tf != null:
		_lbl_hearts_timer.add_theme_font_override("font", tf)
	_lbl_hearts_timer.add_theme_font_size_override("font_size", 18)
	_lbl_hearts_timer.add_theme_color_override("font_color", UiTheme.GOLD_RIM_BRIGHT)
	hearts_stack.add_child(_lbl_hearts_timer)

	_btn_hearts_plus = _make_plus_circle_button("BtnRefillHearts")
	_btn_hearts_plus.pressed.connect(func() -> void:
		_play_sfx("ui_tap")
		_open_refill_modal("")
	)
	heart_row.add_child(_btn_hearts_plus)

	# 5. Right: Glossy Bright Sky-Blue Gear Button with Gold Border (opens Settings modal)
	_btn_lang = null
	_btn_settings = Button.new()
	_btn_settings.name = "BtnSettings"
	_btn_settings.custom_minimum_size = Vector2(90.0, 90.0)
	_btn_settings.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_make_empty_button_style(_btn_settings)

	var gear_surface := UiTheme.make_glossy_surface(
		UiTheme.GEAR_TOP,
		UiTheme.GEAR_MID,
		UiTheme.GEAR_BOT,
		UiTheme.GOLD_RIM,
		5,
		UiTheme.GEAR_LIP,
		6.5,
		26, 26, 26, 26,
		0.44,
		0.48,
		0.30,
		10
	)
	_btn_settings.add_child(gear_surface)

	var gear_icon := _make_icon_rect("res://assets/icons/ico_gear.png", Vector2(58.0, 58.0))
	gear_icon.set_anchors_preset(Control.PRESET_FULL_RECT)
	gear_icon.offset_left = 14.0
	gear_icon.offset_right = -14.0
	gear_icon.offset_top = 14.0
	gear_icon.offset_bottom = -14.0
	_btn_settings.add_child(gear_icon)

	_btn_settings.pressed.connect(func() -> void:
		_play_sfx("ui_tap")
		_open_settings_modal()
	)
	_btn_settings.button_down.connect(func() -> void: _animate_press_down(_btn_settings))
	_btn_settings.button_up.connect(func() -> void: _animate_press_up(_btn_settings))
	hbox.add_child(_btn_settings)


func _update_top_bar_chrome() -> void:
	if _top_bar == null:
		return
	if _active_tab == "nav_home":
		_top_bar.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		if _top_bar_vignette != null:
			_top_bar_vignette.visible = true
	else:
		if _top_bar_vignette != null:
			_top_bar_vignette.visible = false
		var bar_sb: StyleBoxFlat = UiTheme.make_panel_style(Color(0.11, 0.54, 0.94, 0.96), UiTheme.GOLD_RIM, 0, 0, 0, 0)
		bar_sb.border_width_bottom = 4
		bar_sb.corner_radius_bottom_left = 28
		bar_sb.corner_radius_bottom_right = 28
		bar_sb.shadow_color = Color(0.04, 0.18, 0.48, 0.34)
		bar_sb.shadow_size = 10
		bar_sb.shadow_offset = Vector2(0.0, 4.0)
		_top_bar.add_theme_stylebox_override("panel", bar_sb)


func _build_bottom_dock(parent: Control) -> void:
	# Outer host reserves 32px transparent headroom at top so the raised active tab dome
	# rises gracefully above the curved gold top border of the sky-blue dock bar.
	_bottom_dock = PanelContainer.new()
	_bottom_dock.name = "BottomNavBar"
	_bottom_dock.custom_minimum_size = Vector2(0.0, 212.0)
	_bottom_dock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bottom_dock.layout_direction = Control.LAYOUT_DIRECTION_LTR
	_bottom_dock.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	parent.add_child(_bottom_dock)

	var dock_stack := Control.new()
	dock_stack.name = "DockStack"
	dock_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dock_stack.layout_direction = Control.LAYOUT_DIRECTION_LTR
	dock_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dock_stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_bottom_dock.add_child(dock_stack)

	# Curved bright sky-blue bar occupying the lower 178px (starts at offset_top = 34)
	var bar_bg := Panel.new()
	bar_bg.name = "DockBarBg"
	bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bar_bg.offset_top = 34.0
	var bar_sb := StyleBoxFlat.new()
	bar_sb.bg_color = UiTheme.DOCK_BOT
	bar_sb.border_color = UiTheme.GOLD_RIM
	bar_sb.border_width_top = 5
	bar_sb.border_width_left = 0
	bar_sb.border_width_right = 0
	bar_sb.border_width_bottom = 0
	bar_sb.corner_radius_top_left = 48
	bar_sb.corner_radius_top_right = 48
	bar_sb.shadow_color = Color(0.04, 0.24, 0.62, 0.34)
	bar_sb.shadow_size = 18
	bar_sb.shadow_offset = Vector2(0.0, -5.0)
	bar_sb.anti_aliasing = true
	bar_bg.add_theme_stylebox_override("panel", bar_sb)
	dock_stack.add_child(bar_bg)

	var bar_clip := Panel.new()
	bar_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_clip.set_anchors_preset(Control.PRESET_FULL_RECT)
	bar_clip.offset_top = 5.0
	bar_clip.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	var bclip_sb := StyleBoxFlat.new()
	bclip_sb.bg_color = Color.WHITE
	bclip_sb.corner_radius_top_left = 44
	bclip_sb.corner_radius_top_right = 44
	bclip_sb.anti_aliasing = true
	bar_clip.add_theme_stylebox_override("panel", bclip_sb)
	bar_bg.add_child(bar_clip)

	var bar_grad := TextureRect.new()
	bar_grad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_grad.set_anchors_preset(Control.PRESET_FULL_RECT)
	bar_grad.texture = UiTheme.get_3stop_vertical_gradient(UiTheme.DOCK_TOP, UiTheme.DOCK_MID, UiTheme.DOCK_BOT, 0.54)
	bar_grad.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bar_grad.stretch_mode = TextureRect.STRETCH_SCALE
	bar_clip.add_child(bar_grad)

	var bar_sheen := TextureRect.new()
	bar_sheen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_sheen.anchor_left = 0.0
	bar_sheen.anchor_right = 1.0
	bar_sheen.anchor_top = 0.0
	bar_sheen.anchor_bottom = 0.34
	bar_sheen.texture = UiTheme.get_gloss_sheen_texture(0.28, 0.0)
	bar_sheen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bar_sheen.stretch_mode = TextureRect.STRETCH_SCALE
	bar_clip.add_child(bar_sheen)

	# 5-Tab HBox forced strictly LTR so visual screen order matches bl_02_lobby_ar.png & bl_03_lobby_en.png:
	# [المكافآت | البطولات | الرئيسية | مملكتي | مجموعتي]
	var hbox := HBoxContainer.new()
	hbox.name = "BottomNavButtons"
	hbox.layout_direction = Control.LAYOUT_DIRECTION_LTR
	hbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	hbox.offset_left = 10.0
	hbox.offset_right = -10.0
	hbox.offset_top = 0.0
	hbox.offset_bottom = 0.0
	hbox.add_theme_constant_override("separation", 0)
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	dock_stack.add_child(hbox)

	_nav_visuals.clear()
	for idx: int in range(NAV_DEFS.size()):
		var item: Dictionary = NAV_DEFS[idx] as Dictionary
		var tab_id: String = str(item.get("id", ""))
		var icon_path: String = str(item.get("icon", ""))

		var btn := Button.new()
		btn.name = tab_id
		btn.layout_direction = Control.LAYOUT_DIRECTION_LTR
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(120.0, 178.0)
		btn.text = _tr(tab_id)
		btn.clip_text = false
		_make_empty_button_style(btn)
		btn.add_theme_color_override("font_color", Color(0.0, 0.0, 0.0, 0.0))
		btn.add_theme_color_override("font_hover_color", Color(0.0, 0.0, 0.0, 0.0))
		btn.add_theme_color_override("font_pressed_color", Color(0.0, 0.0, 0.0, 0.0))
		btn.add_theme_color_override("font_focus_color", Color(0.0, 0.0, 0.0, 0.0))
		btn.pressed.connect(func() -> void:
			_play_sfx("ui_tab")
			open_tab(tab_id)
		)
		hbox.add_child(btn)
		_nav_buttons[tab_id] = btn

		# Raised glowing lighter sky-blue arch dome (visible only when active)
		var dome_wrap := Control.new()
		dome_wrap.name = "ActiveDome"
		dome_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dome_wrap.set_anchors_preset(Control.PRESET_FULL_RECT)
		dome_wrap.offset_left = 4.0
		dome_wrap.offset_right = -4.0
		dome_wrap.offset_top = 2.0
		dome_wrap.offset_bottom = 0.0
		dome_wrap.visible = false
		btn.add_child(dome_wrap)

		var dome_border := Panel.new()
		dome_border.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dome_border.set_anchors_preset(Control.PRESET_FULL_RECT)
		var d_sb := StyleBoxFlat.new()
		d_sb.bg_color = UiTheme.DOCK_ACTIVE_BOT
		d_sb.border_color = Color("#ffef9c")
		d_sb.border_width_top = 5
		d_sb.border_width_left = 3
		d_sb.border_width_right = 3
		d_sb.border_width_bottom = 0
		d_sb.corner_radius_top_left = 96
		d_sb.corner_radius_top_right = 96
		d_sb.shadow_color = Color(0.24, 0.78, 1.0, 0.42)
		d_sb.shadow_size = 16
		d_sb.shadow_offset = Vector2(0.0, -4.0)
		d_sb.anti_aliasing = true
		dome_border.add_theme_stylebox_override("panel", d_sb)
		dome_wrap.add_child(dome_border)

		var dome_clip := Panel.new()
		dome_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dome_clip.set_anchors_preset(Control.PRESET_FULL_RECT)
		dome_clip.offset_left = 3.0
		dome_clip.offset_right = -3.0
		dome_clip.offset_top = 5.0
		dome_clip.offset_bottom = 0.0
		dome_clip.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
		var dc_sb := StyleBoxFlat.new()
		dc_sb.bg_color = Color.WHITE
		dc_sb.corner_radius_top_left = 92
		dc_sb.corner_radius_top_right = 92
		dc_sb.anti_aliasing = true
		dome_clip.add_theme_stylebox_override("panel", dc_sb)
		dome_border.add_child(dome_clip)

		var dome_grad := TextureRect.new()
		dome_grad.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dome_grad.set_anchors_preset(Control.PRESET_FULL_RECT)
		dome_grad.texture = UiTheme.get_3stop_vertical_gradient(
			UiTheme.DOCK_ACTIVE_TOP,
			UiTheme.DOCK_ACTIVE_MID,
			UiTheme.DOCK_ACTIVE_BOT,
			0.54
		)
		dome_grad.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		dome_grad.stretch_mode = TextureRect.STRETCH_SCALE
		dome_clip.add_child(dome_grad)

		var dome_sheen := TextureRect.new()
		dome_sheen.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dome_sheen.anchor_left = 0.0
		dome_sheen.anchor_right = 1.0
		dome_sheen.anchor_top = 0.0
		dome_sheen.anchor_bottom = 0.42
		dome_sheen.texture = UiTheme.get_gloss_sheen_texture(0.34, 0.0)
		dome_sheen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		dome_sheen.stretch_mode = TextureRect.STRETCH_SCALE
		dome_clip.add_child(dome_sheen)

		# Subtle bottom gold indicator strip cleanly tucked at the very bottom edge
		var active_glow := Panel.new()
		active_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		active_glow.anchor_left = 0.24
		active_glow.anchor_right = 0.76
		active_glow.anchor_top = 1.0
		active_glow.anchor_bottom = 1.0
		active_glow.offset_top = -6.0
		active_glow.offset_bottom = -1.0
		var ag_sb := StyleBoxFlat.new()
		ag_sb.bg_color = Color(1.0, 0.92, 0.56, 0.78)
		ag_sb.set_corner_radius_all(3)
		active_glow.add_theme_stylebox_override("panel", ag_sb)
		dome_wrap.add_child(active_glow)

		# Subtle vertical separator on right edge between inactive tabs
		var divider: ColorRect = null
		if idx < NAV_DEFS.size() - 1:
			divider = ColorRect.new()
			divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
			divider.anchor_left = 1.0
			divider.anchor_right = 1.0
			divider.anchor_top = 0.34
			divider.anchor_bottom = 0.88
			divider.offset_left = -2.0
			divider.offset_right = 0.0
			divider.color = Color(0.86, 0.96, 1.0, 0.24)
			btn.add_child(divider)

		# Centered icon + crisp outlined label stack
		var tab_vbox := VBoxContainer.new()
		tab_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tab_vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
		tab_vbox.offset_top = 6.0
		tab_vbox.offset_bottom = -19.0
		tab_vbox.alignment = BoxContainer.ALIGNMENT_END
		tab_vbox.add_theme_constant_override("separation", 3)
		btn.add_child(tab_vbox)

		var ico_center := CenterContainer.new()
		ico_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tab_vbox.add_child(ico_center)

		var icon_holder := Control.new()
		icon_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon_holder.custom_minimum_size = Vector2(92.0, 92.0)
		ico_center.add_child(icon_holder)

		var ico_rect := _make_icon_rect(icon_path, Vector2(92.0, 92.0))
		ico_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		icon_holder.add_child(ico_rect)

		# Notification dot tightly hugging top-right of the 3D tab icon
		if tab_id == "nav_rewards" or tab_id == "nav_tournaments":
			var badge_col: Color = Color("#24d64c") if tab_id == "nav_rewards" else Color("#ff2540")
			var badge_txt: String = "!" if tab_id == "nav_rewards" else "1"
			var badge: PanelContainer = UiTheme.make_notif_badge(badge_txt, badge_col, 44.0)
			badge.anchor_left = 1.0
			badge.anchor_right = 1.0
			badge.anchor_top = 0.0
			badge.anchor_bottom = 0.0
			badge.offset_left = -38.0
			badge.offset_right = 6.0
			badge.offset_top = -4.0
			badge.offset_bottom = 40.0
			badge.visible = false
			icon_holder.add_child(badge)
			_nav_badges[tab_id] = badge

		var lbl := Label.new()
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.text = _tr(tab_id)
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		tab_vbox.add_child(lbl)

		_nav_visuals[tab_id] = {
			"dome": dome_wrap,
			"divider": divider,
			"icon_holder": icon_holder,
			"label": lbl,
			"idx": idx,
		}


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
	tile_top: Color,
	tile_mid: Color,
	tile_bot: Color,
	tile_lip: Color,
	pill_top: Color,
	pill_bot: Color,
	badge_type: String,
	on_press: Callable,
	dynamic_kind: String = ""
) -> Control:
	var wrap := Control.new()
	wrap.name = node_name
	wrap.custom_minimum_size = Vector2(204.0, 162.0)
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var btn := Button.new()
	btn.name = node_name + "_Btn"
	btn.set_anchors_preset(Control.PRESET_FULL_RECT)
	btn.flat = true
	_make_empty_button_style(btn)
	btn.pressed.connect(func() -> void:
		_play_sfx("ui_tap")
		on_press.call()
	)
	btn.button_down.connect(func() -> void:
		_animate_press_down(wrap)
	)
	btn.button_up.connect(func() -> void:
		_animate_press_up(wrap)
	)
	wrap.add_child(btn)

	# Glossy 3D rounded-square jewel gradient tile (132x132) with gold rim & top sheen
	var tile_wrap := Control.new()
	tile_wrap.name = "JewelTile"
	tile_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile_wrap.anchor_left = 0.5
	tile_wrap.anchor_right = 0.5
	tile_wrap.anchor_top = 0.0
	tile_wrap.anchor_bottom = 0.0
	tile_wrap.offset_left = -66.0
	tile_wrap.offset_right = 66.0
	tile_wrap.offset_top = 8.0
	tile_wrap.offset_bottom = 140.0
	wrap.add_child(tile_wrap)

	var tile_surface := UiTheme.make_glossy_surface(
		tile_top,
		tile_mid,
		tile_bot,
		UiTheme.GOLD_RIM,
		5,
		tile_lip,
		7.5,
		36, 36, 36, 36,
		0.44,
		0.48,
		0.32,
		9
	)
	tile_wrap.add_child(tile_surface)

	var icon_rect := _make_icon_rect(icon_path, Vector2(96.0, 96.0))
	icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	icon_rect.offset_left = 13.0
	icon_rect.offset_right = -13.0
	icon_rect.offset_top = 10.0
	icon_rect.offset_bottom = -18.0
	tile_wrap.add_child(icon_rect)

	# Overlapping glossy rounded label ribbon snugly hugging its text across bottom of tile
	var pill_center := CenterContainer.new()
	pill_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill_center.anchor_left = 0.0
	pill_center.anchor_right = 1.0
	pill_center.anchor_top = 1.0
	pill_center.anchor_bottom = 1.0
	pill_center.offset_top = -48.0
	pill_center.offset_bottom = -2.0
	wrap.add_child(pill_center)

	var pill := PanelContainer.new()
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	pill_center.add_child(pill)

	var pill_surface := UiTheme.make_glossy_surface(
		pill_top,
		pill_top.lerp(pill_bot, 0.52),
		pill_bot,
		UiTheme.GOLD_RIM,
		3,
		pill_bot.darkened(0.42),
		4.0,
		21, 21, 21, 21,
		0.30,
		0.46,
		0.32,
		5
	)
	pill.add_child(pill_surface)

	var pill_pad := MarginContainer.new()
	pill_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill_pad.add_theme_constant_override("margin_left", 16)
	pill_pad.add_theme_constant_override("margin_right", 16)
	pill_pad.add_theme_constant_override("margin_top", 3)
	pill_pad.add_theme_constant_override("margin_bottom", 4)
	pill.add_child(pill_pad)

	var lbl := Label.new()
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.text = label_ar if _is_ar() else label_en
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pill_pad.add_child(lbl)

	# Optional red circular '!' badge hugging top-right corner of the jewel tile
	var notif: PanelContainer = null
	if not badge_type.is_empty():
		notif = UiTheme.make_notif_badge("!", Color("#ff2540"), 48.0)
		notif.anchor_left = 0.5
		notif.anchor_right = 0.5
		notif.anchor_top = 0.0
		notif.anchor_bottom = 0.0
		notif.offset_left = 30.0
		notif.offset_right = 78.0
		notif.offset_top = 0.0
		notif.offset_bottom = 48.0
		notif.visible = false
		wrap.add_child(notif)

	_home_badges.append({
		"lbl": lbl,
		"label_ar": label_ar,
		"label_en": label_en,
		"notif": notif,
		"badge_type": badge_type,
		"dynamic_kind": dynamic_kind,
		"pill_outline": pill_bot.darkened(0.55),
	})
	return wrap


func _build_home_view() -> void:
	# Full-screen sunlit lobby (ZERO logo over bunting, ZERO XP card, ZERO idle motion)
	_view_home_root = Control.new()
	_view_home_root.name = "View_nav_home"
	_view_home_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_view_home_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view_home_root.layout_direction = Control.LAYOUT_DIRECTION_LTR
	_content_host.add_child(_view_home_root)
	_views["nav_home"] = _view_home_root

	# Intentionally NO logo over the sky bunting / Pharaoh Lion hero!
	_view_home_logo = null
	_home_badges.clear()

	# 1. Left Edge Glossy 3D Jewel Column (3 items: Missions, Boat Race, Pharaoh Tower)
	var left_col := VBoxContainer.new()
	left_col.name = "HomeLeftBadges"
	left_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_col.anchor_left = 0.0
	left_col.anchor_right = 0.0
	left_col.anchor_top = 0.0
	left_col.anchor_bottom = 0.0
	left_col.offset_left = 8.0
	left_col.offset_right = 212.0
	left_col.offset_top = 14.0
	left_col.add_theme_constant_override("separation", 14)
	_view_home_root.add_child(left_col)

	left_col.add_child(_make_lobby_badge(
		"BadgeMissions",
		"res://assets/icons/ico_chest.png",
		"المهام",
		"Missions",
		Color("#43c8ff"), Color("#178df5"), Color("#0f67cf"), Color("#0b4a9c"),
		Color("#259df7"), Color("#1271d6"),
		"rewards",
		func() -> void: open_tab("nav_rewards")
	))
	left_col.add_child(_make_lobby_badge(
		"BadgeBoatRace",
		"res://assets/icons/ico_nile_boat.png",
		"سباق المراكب",
		"Boat Race",
		UiTheme.TEAL_TILE_TOP, UiTheme.TEAL_TILE_MID, UiTheme.TEAL_TILE_BOT, UiTheme.TEAL_TILE_LIP,
		Color("#259df7"), Color("#1271d6"),
		"",
		func() -> void: open_tab("nav_tournaments")
	))
	left_col.add_child(_make_lobby_badge(
		"BadgePharaohTower",
		"res://assets/icons/ico_pyramid.png",
		"برج الفراعنة",
		"Pharaoh Tower",
		Color("#b873ff"), Color("#8638f5"), Color("#6620cc"), Color("#481396"),
		Color("#a659ff"), Color("#7726db"),
		"",
		func() -> void: open_tab("nav_tournaments")
	))

	# 2. Right Edge Glossy 3D Jewel Column (4 items: Daily Gift, x1 Streak, Cannon Level, Season)
	var right_col := VBoxContainer.new()
	right_col.name = "HomeRightBadges"
	right_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_col.anchor_left = 1.0
	right_col.anchor_right = 1.0
	right_col.anchor_top = 0.0
	right_col.anchor_bottom = 0.0
	right_col.offset_left = -212.0
	right_col.offset_right = -8.0
	right_col.offset_top = 14.0
	right_col.add_theme_constant_override("separation", 14)
	_view_home_root.add_child(right_col)

	right_col.add_child(_make_lobby_badge(
		"BadgeDailyGift",
		"res://assets/icons/ico_gift.png",
		"هدية يومية",
		"Daily Gift",
		Color("#ff7096"), Color("#f0386b"), Color("#c91e50"), Color("#911238"),
		Color("#259df7"), Color("#1271d6"),
		"wheel",
		func() -> void: open_tab("nav_tournaments")
	))
	right_col.add_child(_make_lobby_badge(
		"BadgeStreak",
		"res://assets/icons/ico_flame.png",
		"x1",
		"x1",
		Color("#ffdf59"), Color("#ff9f1c"), Color("#e07600"), Color("#9e4f00"),
		Color("#ffbd2e"), Color("#eb7d00"),
		"",
		func() -> void: open_tab("nav_tournaments"),
		"streak"
	))
	right_col.add_child(_make_lobby_badge(
		"BadgeCannonLevel",
		"res://assets/icons/cannon_royal_gold.png",
		"المستوى 1",
		"Lv. 1",
		Color("#4df07a"), Color("#19c44f"), Color("#0e993b"), Color("#086b27"),
		Color("#2ee066"), Color("#12a642"),
		"",
		func() -> void:
			_active_collection_subtab = "cannon"
			open_tab("nav_collection"),
		"cannon_lv"
	))
	right_col.add_child(_make_lobby_badge(
		"BadgeSeason",
		"res://assets/icons/ico_eye_horus.png",
		"السيزون",
		"Season",
		Color("#ffdf59"), Color("#ff9f1c"), Color("#e07600"), Color("#9e4f00"),
		Color("#ffbd2e"), Color("#eb7d00"),
		"",
		func() -> void: open_tab("nav_rewards")
	))

	# 3. Lower Hero Action Zone (Compact Kingdom Capsule + Glossy Emerald Play CTA)
	var bottom_zone := VBoxContainer.new()
	bottom_zone.name = "HomeActionZone"
	bottom_zone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_zone.anchor_left = 0.0
	bottom_zone.anchor_right = 1.0
	bottom_zone.anchor_top = 1.0
	bottom_zone.anchor_bottom = 1.0
	bottom_zone.offset_left = 34.0
	bottom_zone.offset_right = -34.0
	bottom_zone.offset_top = -294.0
	bottom_zone.offset_bottom = -12.0
	bottom_zone.alignment = BoxContainer.ALIGNMENT_END
	bottom_zone.add_theme_constant_override("separation", 14)
	_view_home_root.add_child(bottom_zone)

	# 3a. Compact Kingdom Capsule (~50% width, anchored bottom-right in AR, bottom-left in EN)
	_kingdom_row = HBoxContainer.new()
	_kingdom_row.name = "KingdomCapsuleRow"
	_kingdom_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_kingdom_row.layout_direction = Control.LAYOUT_DIRECTION_LTR
	_kingdom_row.alignment = BoxContainer.ALIGNMENT_END if _is_ar() else BoxContainer.ALIGNMENT_BEGIN
	bottom_zone.add_child(_kingdom_row)

	_btn_kingdom_banner = Button.new()
	_btn_kingdom_banner.name = "BtnKingdom3DBanner"
	_btn_kingdom_banner.custom_minimum_size = Vector2(536.0, 106.0)
	_make_empty_button_style(_btn_kingdom_banner)

	var king_surface := UiTheme.make_glossy_surface(
		Color("#34beff"),
		Color("#1484eb"),
		Color("#0e63c4"),
		UiTheme.GOLD_RIM,
		5,
		Color("#0a448c"),
		8.0,
		32, 32, 32, 32,
		0.36,
		0.48,
		0.34,
		12
	)
	_btn_kingdom_banner.add_child(king_surface)

	_btn_kingdom_banner.pressed.connect(func() -> void:
		_play_sfx("ui_tap")
		open_tab("nav_kingdom")
	)
	_btn_kingdom_banner.button_down.connect(func() -> void:
		_animate_press_down(_btn_kingdom_banner)
	)
	_btn_kingdom_banner.button_up.connect(func() -> void:
		_animate_press_up(_btn_kingdom_banner)
	)
	_kingdom_row.add_child(_btn_kingdom_banner)

	_kingdom_content_row = HBoxContainer.new()
	_kingdom_content_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_kingdom_content_row.set_anchors_preset(Control.PRESET_FULL_RECT)
	_kingdom_content_row.offset_left = 20.0
	_kingdom_content_row.offset_right = -20.0
	_kingdom_content_row.offset_top = 6.0
	_kingdom_content_row.offset_bottom = -8.0
	_kingdom_content_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_kingdom_content_row.add_theme_constant_override("separation", 14)
	_btn_kingdom_banner.add_child(_kingdom_content_row)

	_kingdom_content_row.add_child(_make_icon_rect("res://assets/icons/nav_kingdom.png", Vector2(78.0, 78.0)))

	var king_text_v := VBoxContainer.new()
	king_text_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	king_text_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	king_text_v.alignment = BoxContainer.ALIGNMENT_CENTER
	king_text_v.add_theme_constant_override("separation", -2)
	_kingdom_content_row.add_child(king_text_v)

	_lbl_kingdom_banner_title = Label.new()
	_lbl_kingdom_banner_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	king_text_v.add_child(_lbl_kingdom_banner_title)

	_lbl_kingdom_banner_sub = Label.new()
	_lbl_kingdom_banner_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	king_text_v.add_child(_lbl_kingdom_banner_sub)

	# 3b. Glossy 3D Emerald Play Pill reading 'الدور X' (AR) / 'Level X' (EN)
	var play_center := CenterContainer.new()
	play_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_zone.add_child(play_center)

	_btn_play = Button.new()
	_btn_play.name = "BtnPlayLevel"
	_btn_play.custom_minimum_size = Vector2(648.0, 140.0)
	_btn_play.scale = Vector2.ONE
	_make_empty_button_style(_btn_play)

	var play_surface := UiTheme.make_glossy_surface(
		UiTheme.PLAY_TOP,
		UiTheme.PLAY_MID,
		UiTheme.PLAY_BOT,
		UiTheme.GOLD_RIM_BRIGHT,
		7,
		UiTheme.PLAY_LIP,
		11.0,
		70, 70, 70, 70,
		0.50,
		0.50,
		0.38,
		16
	)
	_btn_play.add_child(play_surface)

	_btn_play.pressed.connect(func() -> void:
		_play_sfx("ui_play")
		launch_arena(-1)
	)
	_btn_play.button_down.connect(func() -> void:
		_animate_press_down(_btn_play)
	)
	_btn_play.button_up.connect(func() -> void:
		_animate_press_up(_btn_play)
	)
	play_center.add_child(_btn_play)

	_lbl_play_text = Label.new()
	_lbl_play_text.name = "LblPlayText"
	_lbl_play_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lbl_play_text.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lbl_play_text.offset_bottom = -4.0
	_lbl_play_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_play_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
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
	var is_ar: bool = _is_ar()
	var frame := UiTheme.make_clipped_image(img_path, Vector2(0.0, height), 26, UiTheme.GOLD_BRIGHT, 2, TextureRect.STRETCH_KEEP_ASPECT_COVERED)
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
			overlay_row.add_child(_make_icon_rect(icon_path, Vector2(64.0, 64.0)))

		var tv := VBoxContainer.new()
		tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.alignment = BoxContainer.ALIGNMENT_END
		tv.add_theme_constant_override("separation", 2)
		overlay_row.add_child(tv)

		var t_lbl := Label.new()
		t_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		t_lbl.text = title
		UiTheme.apply_text_style(t_lbl, "heading", is_ar, UiTheme.TEXT_GOLD, UiTheme.ROYAL_BLUE_DEEP, 0)
		tv.add_child(t_lbl)

		if not subtitle.is_empty():
			var s_lbl := Label.new()
			s_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			s_lbl.text = subtitle
			UiTheme.apply_text_style(s_lbl, "body", is_ar, UiTheme.TEXT_WHITE, UiTheme.ROYAL_BLUE_DEEP, 0)
			tv.add_child(s_lbl)

	return frame


func _build_modals() -> void:
	var modal_layer := CanvasLayer.new()
	modal_layer.name = "AppShellModalLayer"
	modal_layer.layer = 15
	add_child(modal_layer)

	_modal_backdrop = ColorRect.new()
	_modal_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_modal_backdrop.color = Color(0.03, 0.09, 0.24, 0.72)
	_modal_backdrop.visible = false
	modal_layer.add_child(_modal_backdrop)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_modal_backdrop.add_child(center)

	# Refill Hearts Modal (bright sunlit sky-blue + gold glossy modal)
	_refill_modal = PanelContainer.new()
	_refill_modal.custom_minimum_size = Vector2(760.0, 0.0)
	_refill_modal.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_refill_modal.visible = false
	center.add_child(_refill_modal)

	_refill_modal.add_child(UiTheme.make_glossy_surface(
		Color("#34b4ff"), Color("#1678eb"), Color("#0e55bd"),
		UiTheme.GOLD_RIM, 6, Color("#083885"), 10.0,
		38, 38, 38, 38, 0.34, 0.36, 0.44, 18
	))

	var rf_margin := MarginContainer.new()
	rf_margin.add_theme_constant_override("margin_left", 36)
	rf_margin.add_theme_constant_override("margin_right", 36)
	rf_margin.add_theme_constant_override("margin_top", 34)
	rf_margin.add_theme_constant_override("margin_bottom", 34)
	_refill_modal.add_child(rf_margin)

	var rf_vbox := VBoxContainer.new()
	rf_vbox.add_theme_constant_override("separation", 20)
	rf_margin.add_child(rf_vbox)

	var rf_ico_center := CenterContainer.new()
	rf_vbox.add_child(rf_ico_center)
	rf_ico_center.add_child(_make_icon_rect("res://assets/icons/ico_heart.png", Vector2(104.0, 104.0)))

	_lbl_refill_msg = Label.new()
	_lbl_refill_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_refill_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiTheme.apply_text_style(_lbl_refill_msg, "heading", _is_ar(), UiTheme.TEXT_WHITE, UiTheme.ROYAL_BLUE_DEEP, 0)
	rf_vbox.add_child(_lbl_refill_msg)

	_btn_refill_confirm = Button.new()
	_btn_refill_confirm.custom_minimum_size = Vector2(0.0, 82.0)
	UiTheme.apply_3d_button(_btn_refill_confirm, UiTheme.EMERALD, UiTheme.GOLD_RIM, 28, 28, 24, 12, 3, _is_ar())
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
	_btn_refill_close.custom_minimum_size = Vector2(0.0, 72.0)
	UiTheme.apply_3d_button(_btn_refill_close, UiTheme.ROYAL_BLUE, UiTheme.GOLD_RIM, 26, 26, 24, 12, 3, _is_ar())
	_btn_refill_close.pressed.connect(_close_modals)
	rf_vbox.add_child(_btn_refill_close)

	# Settings Modal (bright polished sky-blue & gold glossy card with warm cream interior)
	_settings_modal = PanelContainer.new()
	_settings_modal.name = "SettingsModal"
	_settings_modal.custom_minimum_size = Vector2(840.0, 0.0)
	_settings_modal.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_settings_modal.visible = false
	center.add_child(_settings_modal)

	_settings_modal.add_child(UiTheme.make_glossy_surface(
		Color("#34b4ff"), Color("#1678eb"), Color("#0e55bd"),
		UiTheme.GOLD_RIM, 6, Color("#083885"), 10.0,
		40, 40, 40, 40, 0.34, 0.32, 0.44, 20
	))

	var st_outer_margin := MarginContainer.new()
	st_outer_margin.add_theme_constant_override("margin_left", 28)
	st_outer_margin.add_theme_constant_override("margin_right", 28)
	st_outer_margin.add_theme_constant_override("margin_top", 26)
	st_outer_margin.add_theme_constant_override("margin_bottom", 30)
	_settings_modal.add_child(st_outer_margin)

	var st_vbox := VBoxContainer.new()
	st_vbox.add_theme_constant_override("separation", 18)
	st_outer_margin.add_child(st_vbox)

	# Title row with gear icon
	var st_title_row := HBoxContainer.new()
	st_title_row.alignment = BoxContainer.ALIGNMENT_CENTER
	st_title_row.add_theme_constant_override("separation", 14)
	st_vbox.add_child(st_title_row)

	st_title_row.add_child(_make_icon_rect("res://assets/icons/ico_gear.png", Vector2(56.0, 56.0)))

	_lbl_settings_title = Label.new()
	_lbl_settings_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.apply_text_style(_lbl_settings_title, "display", _is_ar(), UiTheme.GOLD_RIM_BRIGHT, Color("#0a2f78"), 4)
	st_title_row.add_child(_lbl_settings_title)

	# Bright warm cream inner card housing settings controls (matching crown-smash-3d v15)
	var st_inner_card := PanelContainer.new()
	var inner_sb := StyleBoxFlat.new()
	inner_sb.bg_color = Color("#fff8ec")
	inner_sb.border_color = Color("#ffd55c")
	inner_sb.set_border_width_all(4)
	inner_sb.set_corner_radius_all(28)
	inner_sb.content_margin_left = 26
	inner_sb.content_margin_right = 26
	inner_sb.content_margin_top = 22
	inner_sb.content_margin_bottom = 24
	inner_sb.anti_aliasing = true
	st_inner_card.add_theme_stylebox_override("panel", inner_sb)
	st_vbox.add_child(st_inner_card)

	var card_vbox := VBoxContainer.new()
	card_vbox.add_theme_constant_override("separation", 14)
	st_inner_card.add_child(card_vbox)

	# Audio section
	_lbl_settings_audio = Label.new()
	card_vbox.add_child(_lbl_settings_audio)

	_btn_sound_toggle = Button.new()
	_btn_sound_toggle.name = "BtnSoundToggle"
	_btn_sound_toggle.custom_minimum_size = Vector2(0.0, 74.0)
	_btn_sound_toggle.pressed.connect(func() -> void:
		var gs: Node = _gs()
		if gs != null:
			var is_muted: bool = bool(gs.call("toggle_muted"))
			var sfx: Node = _sfx()
			if sfx != null and sfx.has_method("set_muted"):
				sfx.call("set_muted", is_muted)
		_refresh_settings_modal()
	)
	card_vbox.add_child(_btn_sound_toggle)

	# Language section (AR / EN toggle)
	_lbl_settings_lang = Label.new()
	card_vbox.add_child(_lbl_settings_lang)

	var lang_row := HBoxContainer.new()
	lang_row.layout_direction = Control.LAYOUT_DIRECTION_LTR
	lang_row.add_theme_constant_override("separation", 14)
	card_vbox.add_child(lang_row)

	_btn_modal_lang_ar = Button.new()
	_btn_modal_lang_ar.name = "BtnModalLangAR"
	_btn_modal_lang_ar.text = "العربية (RTL)"
	_btn_modal_lang_ar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_modal_lang_ar.custom_minimum_size = Vector2(0.0, 72.0)
	_btn_modal_lang_ar.pressed.connect(func() -> void:
		_play_sfx("ui_tap")
		set_language("ar")
		_refresh_settings_modal()
	)
	lang_row.add_child(_btn_modal_lang_ar)

	_btn_modal_lang_en = Button.new()
	_btn_modal_lang_en.name = "BtnModalLangEN"
	_btn_modal_lang_en.text = "English (LTR)"
	_btn_modal_lang_en.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_modal_lang_en.custom_minimum_size = Vector2(0.0, 72.0)
	_btn_modal_lang_en.pressed.connect(func() -> void:
		_play_sfx("ui_tap")
		set_language("en")
		_refresh_settings_modal()
	)
	lang_row.add_child(_btn_modal_lang_en)

	# Quality Profile segmented selector (أداء / متوازن / عالية)
	_lbl_quality_title = Label.new()
	card_vbox.add_child(_lbl_quality_title)

	var quality_row := HBoxContainer.new()
	quality_row.name = "QualityProfileRow"
	quality_row.add_theme_constant_override("separation", 12)
	card_vbox.add_child(quality_row)

	_quality_buttons.clear()
	for prof_var in ["performance", "balanced", "quality"]:
		var prof: String = str(prof_var)
		var qbtn := Button.new()
		qbtn.name = "BtnQuality_" + prof
		qbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		qbtn.custom_minimum_size = Vector2(0.0, 68.0)
		qbtn.pressed.connect(func() -> void:
			_play_sfx("ui_tap")
			var gs: Node = _gs()
			if gs != null and gs.has_method("set_quality_profile"):
				gs.call("set_quality_profile", prof)
			_refresh_settings_modal()
		)
		quality_row.add_child(qbtn)
		_quality_buttons[prof] = qbtn

	# Reduce Motion toggle
	_btn_reduce_motion = Button.new()
	_btn_reduce_motion.name = "BtnReduceMotion"
	_btn_reduce_motion.custom_minimum_size = Vector2(0.0, 72.0)
	_btn_reduce_motion.pressed.connect(func() -> void:
		_play_sfx("ui_tap")
		var gs: Node = _gs()
		if gs != null and gs.has_method("get_reduce_motion") and gs.has_method("set_reduce_motion"):
			var cur: bool = bool(gs.call("get_reduce_motion"))
			gs.call("set_reduce_motion", not cur)
		_refresh_settings_modal()
	)
	card_vbox.add_child(_btn_reduce_motion)

	# Close button below cream card
	_btn_settings_close = Button.new()
	_btn_settings_close.name = "BtnSettingsClose"
	_btn_settings_close.custom_minimum_size = Vector2(0.0, 80.0)
	_btn_settings_close.pressed.connect(_close_modals)
	st_vbox.add_child(_btn_settings_close)


func _build_splash_overlay() -> void:
	_splash_overlay = Control.new()
	_splash_overlay.name = "SplashOverlay"
	_splash_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_splash_overlay.layout_direction = Control.LAYOUT_DIRECTION_LTR
	_splash_overlay.visible = not _splash_dismissed
	add_child(_splash_overlay)

	var splash_bg := ColorRect.new()
	splash_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	splash_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	splash_bg.color = Color("#10214a")
	_splash_overlay.add_child(splash_bg)

	# 1. Fullscreen egy_loading_mascot.jpg background artwork (includes painted Egyptian navy-gold hieroglyphic header)
	_splash_bg_art = TextureRect.new()
	_splash_bg_art.name = "SplashBgArt"
	_splash_bg_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_splash_bg_art.set_anchors_preset(Control.PRESET_FULL_RECT)
	_splash_bg_art.texture = UiTheme.load_icon(SPLASH_BG_PATH)
	_splash_bg_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_splash_bg_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_splash_overlay.add_child(_splash_bg_art)

	# 2. Prominent centered 3D EGYSMASH logo inside the top 28% painted navy hieroglyphic band
	#    (same logo in AR, EN, and all languages!)
	_splash_logo = TextureRect.new()
	_splash_logo.name = "SplashLogo"
	_splash_logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_splash_logo.texture = UiTheme.load_icon(LOGO_PATH)
	_splash_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_splash_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_splash_logo.anchor_left = 0.09
	_splash_logo.anchor_right = 0.91
	_splash_logo.anchor_top = 0.056
	_splash_logo.anchor_bottom = 0.258
	_splash_logo.offset_left = 0.0
	_splash_logo.offset_right = 0.0
	_splash_logo.offset_top = 0.0
	_splash_logo.offset_bottom = 0.0
	_splash_overlay.add_child(_splash_logo)

	# 3. Soft warm bottom scrim so outlined white loading text stands out crisply
	var bot_scrim := TextureRect.new()
	bot_scrim.name = "SplashBottomScrim"
	bot_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bot_scrim.anchor_left = 0.0
	bot_scrim.anchor_right = 1.0
	bot_scrim.anchor_top = 0.78
	bot_scrim.anchor_bottom = 1.0
	bot_scrim.texture = UiTheme.get_vertical_gradient(Color(0.09, 0.04, 0.02, 0.0), Color(0.09, 0.04, 0.02, 0.50))
	bot_scrim.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bot_scrim.stretch_mode = TextureRect.STRETCH_SCALE
	_splash_overlay.add_child(bot_scrim)

	# 5. Bottom centered white outlined text: 'جارٍ التحميل...' (AR) / 'Loading...' (EN)
	_lbl_splash_loading = Label.new()
	_lbl_splash_loading.name = "SplashLoadingLabel"
	_lbl_splash_loading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lbl_splash_loading.anchor_left = 0.06
	_lbl_splash_loading.anchor_right = 0.94
	_lbl_splash_loading.anchor_top = 1.0
	_lbl_splash_loading.anchor_bottom = 1.0
	_lbl_splash_loading.offset_top = -144.0
	_lbl_splash_loading.offset_bottom = -38.0
	_lbl_splash_loading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_splash_loading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_splash_overlay.add_child(_lbl_splash_loading)

	# 6. Invisible tap-anywhere-to-skip button (keeps clean bl_01_splash.png visual while supporting tap-to-skip)
	var btn_tap_skip := Button.new()
	btn_tap_skip.name = "BtnSplashTapSkip"
	btn_tap_skip.set_anchors_preset(Control.PRESET_FULL_RECT)
	btn_tap_skip.flat = true
	_make_empty_button_style(btn_tap_skip)
	btn_tap_skip.pressed.connect(skip_splash)
	_splash_overlay.add_child(btn_tap_skip)

	_refresh_splash()


func _refresh_splash() -> void:
	if _lbl_splash_loading == null:
		return
	var is_ar: bool = _is_ar()
	_lbl_splash_loading.text = _tr("loading_status")
	var f: Font = UiTheme.get_font("ar" if is_ar else "en", 800 if is_ar else 700)
	if f != null:
		_lbl_splash_loading.add_theme_font_override("font", f)
	_lbl_splash_loading.add_theme_font_size_override("font_size", 66)
	_lbl_splash_loading.add_theme_color_override("font_color", Color.WHITE)
	_lbl_splash_loading.add_theme_color_override("font_outline_color", Color("#1e156e"))
	_lbl_splash_loading.add_theme_constant_override("outline_size", 15)
	_lbl_splash_loading.add_theme_color_override("font_shadow_color", Color("#110a45"))
	_lbl_splash_loading.add_theme_constant_override("shadow_offset_x", 0)
	_lbl_splash_loading.add_theme_constant_override("shadow_offset_y", 7)
	_lbl_splash_loading.add_theme_constant_override("shadow_outline_size", 10)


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
	var is_ar: bool = _is_ar()
	theme = UiTheme.build_app_theme(is_ar)
	UiTheme.apply_rtl_layout(_shell_chrome, is_ar)
	# Preserve exact screen LTR order on Top Bar, Home Side Columns, and 5-Tab Bottom Dock
	if _top_bar != null:
		_top_bar.layout_direction = Control.LAYOUT_DIRECTION_LTR
	if _bottom_dock != null:
		_bottom_dock.layout_direction = Control.LAYOUT_DIRECTION_LTR
	if _view_home_root != null:
		_view_home_root.layout_direction = Control.LAYOUT_DIRECTION_LTR
	if _refill_modal != null:
		UiTheme.apply_rtl_layout(_refill_modal, is_ar)
	if _settings_modal != null:
		UiTheme.apply_rtl_layout(_settings_modal, is_ar)


func _on_game_state_changed() -> void:
	refresh_all()


func _on_language_changed(_lang: String) -> void:
	_apply_language_direction()
	refresh_all()


func refresh_all() -> void:
	_refresh_splash()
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
		_lbl_hearts.text = "%d/%d" % [hearts, max_hearts]
		_style_top_currency_label(_lbl_hearts, Color("#7d0d30"))
	if _lbl_hearts_timer != null:
		if hearts >= max_hearts:
			_lbl_hearts_timer.visible = false
		else:
			var rem: int = int(gs.call("get_heart_regen_remaining_sec")) if gs != null else 0
			_lbl_hearts_timer.text = "%02d:%02d" % [rem / 60, rem % 60]
			_lbl_hearts_timer.visible = true
	if _lbl_gems != null:
		_lbl_gems.text = UiTheme.format_int(gems)
		_style_top_currency_label(_lbl_gems, Color("#074d7a"))
	if _lbl_gold != null:
		_lbl_gold.text = UiTheme.format_int(gold)
		_style_top_currency_label(_lbl_gold, Color("#0a3b82"))
	if _btn_arena_back != null:
		_btn_arena_back.text = _tr("back_home")
	if _avatar_tex != null:
		var equipped_skin: String = str(gs.get("equipped_skin")) if gs != null else "pharaoh_default"
		var portrait_path: String = AVATAR_DEFAULT_PATH
		if equipped_skin != "pharaoh_default" and not equipped_skin.is_empty():
			var skin_entry: Dictionary = _find_entry("skins", equipped_skin)
			portrait_path = str(skin_entry.get("icon", AVATAR_DEFAULT_PATH))
		_avatar_tex.texture = UiTheme.load_icon(portrait_path)


func _refresh_badges() -> void:
	var gs: Node = _gs()
	var is_ar: bool = _is_ar()
	var rewards_ready: bool = _has_claimable_season_tier() or _has_claimable_mission()
	var season_ready: bool = _has_claimable_season_tier()
	var wheel_ready: bool = _can_spin_wheel()

	var cannon_lv: int = 1
	if gs != null and typeof(gs.get("cannon_upgrades")) == TYPE_DICTIONARY:
		var upg: Dictionary = gs.get("cannon_upgrades") as Dictionary
		cannon_lv = maxi(1, int(upg.get("power", 1)))
	var streak_mult: int = 1
	if gs != null:
		streak_mult = clampi(1 + int(gs.get("total_levels_won")) / 3, 1, 5)

	if _nav_badges.has("nav_rewards"):
		(_nav_badges["nav_rewards"] as PanelContainer).visible = rewards_ready
	if _nav_badges.has("nav_tournaments"):
		(_nav_badges["nav_tournaments"] as PanelContainer).visible = wheel_ready

	var f_ar: Font = UiTheme.get_font("ar", 800)
	var f_en: Font = UiTheme.get_font("en", 700)
	var f_num: Font = UiTheme.get_numeric_font(700)

	for entry_var in _home_badges:
		var entry: Dictionary = entry_var as Dictionary
		var lbl: Label = entry.get("lbl", null) as Label
		if lbl != null:
			var dkind: String = str(entry.get("dynamic_kind", ""))
			var use_font: Font = f_ar if is_ar else f_en
			if dkind == "streak":
				lbl.text = "x%d" % streak_mult
				use_font = f_num
			elif dkind == "cannon_lv":
				lbl.text = _tr("badge_cannon_lv") % cannon_lv
			else:
				lbl.text = str(entry["label_ar"] if is_ar else entry["label_en"])
			if use_font != null:
				lbl.add_theme_font_override("font", use_font)
			lbl.add_theme_font_size_override("font_size", 24 if is_ar else 22)
			lbl.add_theme_color_override("font_color", UiTheme.TEXT_WHITE)
			var out_c: Color = entry.get("pill_outline", UiTheme.ROYAL_BLUE_DEEP) as Color
			lbl.add_theme_color_override("font_outline_color", out_c)
			lbl.add_theme_constant_override("outline_size", 4)
			lbl.add_theme_color_override("font_shadow_color", Color(out_c.r, out_c.g, out_c.b, 0.78))
			lbl.add_theme_constant_override("shadow_offset_x", 0)
			lbl.add_theme_constant_override("shadow_offset_y", 2)
			lbl.add_theme_constant_override("shadow_outline_size", 2)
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
	var is_ar: bool = _is_ar()
	var f: Font = UiTheme.get_font("ar" if is_ar else "en", 800 if is_ar else 700)
	var active_idx: int = -1
	for i: int in range(NAV_DEFS.size()):
		if str((NAV_DEFS[i] as Dictionary).get("id", "")) == _active_tab:
			active_idx = i
			break

	for tab_id_var in _nav_buttons.keys():
		var tab_id: String = str(tab_id_var)
		var btn: Button = _nav_buttons[tab_id] as Button
		if btn == null:
			continue
		var label_str: String = _tr(tab_id)
		btn.text = label_str
		var active: bool = (tab_id == _active_tab)

		var vis: Dictionary = _nav_visuals.get(tab_id, {}) as Dictionary
		var dome: Control = vis.get("dome", null) as Control
		var divider: ColorRect = vis.get("divider", null) as ColorRect
		var icon_holder: Control = vis.get("icon_holder", null) as Control
		var lbl: Label = vis.get("label", null) as Label
		var idx: int = int(vis.get("idx", 0))

		if dome != null:
			dome.visible = active
		if divider != null:
			divider.visible = (not active) and (idx + 1 != active_idx)
		if icon_holder != null:
			var ico_sz: float = 114.0 if active else 90.0
			icon_holder.custom_minimum_size = Vector2(ico_sz, ico_sz)
		if lbl != null:
			lbl.text = label_str
			if f != null:
				lbl.add_theme_font_override("font", f)
			lbl.add_theme_font_size_override("font_size", 29 if active else 26)
			lbl.add_theme_color_override("font_color", Color("#fff099") if active else Color("#eef7ff"))
			lbl.add_theme_color_override("font_outline_color", Color("#092b75"))
			lbl.add_theme_constant_override("outline_size", 4)
			lbl.add_theme_color_override("font_shadow_color", Color(0.03, 0.14, 0.42, 0.85))
			lbl.add_theme_constant_override("shadow_offset_x", 0)
			lbl.add_theme_constant_override("shadow_offset_y", 3)
			lbl.add_theme_constant_override("shadow_outline_size", 2)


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
	var is_ar: bool = _is_ar()
	var current_lv: int = int(gs.get("current_level")) if gs != null else 1

	# Mirror Kingdom capsule: bottom-right with icon on right in AR; bottom-left with icon on left in EN
	if _kingdom_row != null:
		_kingdom_row.alignment = BoxContainer.ALIGNMENT_END if is_ar else BoxContainer.ALIGNMENT_BEGIN
	if _kingdom_content_row != null:
		_kingdom_content_row.layout_direction = Control.LAYOUT_DIRECTION_RTL if is_ar else Control.LAYOUT_DIRECTION_LTR

	var f_bold: Font = UiTheme.get_font("ar" if is_ar else "en", 800 if is_ar else 700)
	var f_semi: Font = UiTheme.get_font("ar" if is_ar else "en", 600)
	# In Godot 4, inside a parent with RTL layout_direction, HORIZONTAL_ALIGNMENT_LEFT aligns
	# to logical start (visually RIGHT in RTL, visually LEFT in LTR), hugging the adjacent icon.
	var text_align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT

	if _lbl_kingdom_banner_title != null:
		_lbl_kingdom_banner_title.text = _tr("kingdom_banner_title")
		_lbl_kingdom_banner_title.horizontal_alignment = text_align
		if f_bold != null:
			_lbl_kingdom_banner_title.add_theme_font_override("font", f_bold)
		_lbl_kingdom_banner_title.add_theme_font_size_override("font_size", 31 if is_ar else 28)
		_lbl_kingdom_banner_title.add_theme_color_override("font_color", Color("#fffef5"))
		_lbl_kingdom_banner_title.add_theme_color_override("font_outline_color", Color("#093580"))
		_lbl_kingdom_banner_title.add_theme_constant_override("outline_size", 3)
		_lbl_kingdom_banner_title.add_theme_color_override("font_shadow_color", Color(0.03, 0.16, 0.45, 0.80))
		_lbl_kingdom_banner_title.add_theme_constant_override("shadow_offset_y", 2)

	if _lbl_kingdom_banner_sub != null:
		_lbl_kingdom_banner_sub.text = _tr("kingdom_banner_sub")
		_lbl_kingdom_banner_sub.horizontal_alignment = text_align
		if f_semi != null:
			_lbl_kingdom_banner_sub.add_theme_font_override("font", f_semi)
		_lbl_kingdom_banner_sub.add_theme_font_size_override("font_size", 22 if is_ar else 21)
		_lbl_kingdom_banner_sub.add_theme_color_override("font_color", Color("#d2f0ff"))
		_lbl_kingdom_banner_sub.add_theme_color_override("font_outline_color", Color("#093580"))
		_lbl_kingdom_banner_sub.add_theme_constant_override("outline_size", 2)
		_lbl_kingdom_banner_sub.add_theme_color_override("font_shadow_color", Color(0.03, 0.16, 0.45, 0.65))
		_lbl_kingdom_banner_sub.add_theme_constant_override("shadow_offset_y", 2)

	if _lbl_play_text != null:
		_lbl_play_text.text = _tr("play_level") % current_lv
		if f_bold != null:
			_lbl_play_text.add_theme_font_override("font", f_bold)
		_lbl_play_text.add_theme_font_size_override("font_size", 62 if is_ar else 58)
		_lbl_play_text.add_theme_color_override("font_color", UiTheme.TEXT_WHITE)
		_lbl_play_text.add_theme_color_override("font_outline_color", Color("#074d14"))
		_lbl_play_text.add_theme_constant_override("outline_size", 4)
		_lbl_play_text.add_theme_color_override("font_shadow_color", Color(0.02, 0.28, 0.08, 0.90))
		_lbl_play_text.add_theme_constant_override("shadow_offset_x", 0)
		_lbl_play_text.add_theme_constant_override("shadow_offset_y", 5)
		_lbl_play_text.add_theme_constant_override("shadow_outline_size", 3)
	if _btn_play != null:
		_btn_play.tooltip_text = _tr("play_level") % current_lv


func _clear_children(container: Node) -> void:
	for c in container.get_children():
		c.queue_free()


func _rebuild_rewards_view() -> void:
	_clear_children(_view_rewards_content)
	var gs: Node = _gs()
	var is_ar: bool = _is_ar()
	var season_xp: int = int(gs.get("season_xp")) if gs != null else 0
	var claimed_tiers: Array = gs.get("claimed_season_tiers") as Array if gs != null and typeof(gs.get("claimed_season_tiers")) == TYPE_ARRAY else []
	var claimed_missions: Array = gs.get("claimed_missions") as Array if gs != null and typeof(gs.get("claimed_missions")) == TYPE_ARRAY else []
	var smashed: int = int(gs.get("total_targets_smashed")) if gs != null else 0
	var wins: int = int(gs.get("total_levels_won")) if gs != null else 0

	var season_dict: Dictionary = _catalog.get("season", {}) as Dictionary
	var max_xp: int = maxi(100, int(season_dict.get("max_xp", 600)))
	var s_title_str: String = str(season_dict.get("title_ar" if is_ar else "title_en", _tr("season_title")))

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
	season_panel.add_theme_stylebox_override("panel", UiTheme.make_panel_style(UiTheme.CARD_BG, UiTheme.GOLD_BRIGHT, 26, 2, 20, 18))
	_view_rewards_content.add_child(season_panel)

	var s_vbox := VBoxContainer.new()
	s_vbox.add_theme_constant_override("separation", 12)
	season_panel.add_child(s_vbox)

	var s_head := HBoxContainer.new()
	s_head.add_theme_constant_override("separation", 12)
	s_vbox.add_child(s_head)

	var s_prog_lbl := Label.new()
	s_prog_lbl.text = "مسار الموسم المجاني" if is_ar else "Free Season Track"
	s_prog_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.apply_text_style(s_prog_lbl, "heading", is_ar, UiTheme.TEXT_GOLD, UiTheme.ROYAL_BLUE_DEEP, 0)
	s_head.add_child(s_prog_lbl)

	var s_xp_lbl := Label.new()
	s_xp_lbl.text = "%d / %d XP" % [season_xp, max_xp]
	UiTheme.apply_text_style(s_xp_lbl, "numeric", is_ar, UiTheme.TEXT_WHITE, UiTheme.ROYAL_BLUE_DEEP, 0)
	s_head.add_child(s_xp_lbl)

	var s_bar := ProgressBar.new()
	s_bar.custom_minimum_size = Vector2(0.0, 24.0)
	s_bar.max_value = float(max_xp)
	s_bar.value = clampf(float(season_xp), 0.0, float(max_xp))
	s_bar.show_percentage = false
	UiTheme.apply_progress_style(s_bar, UiTheme.RICH_GOLD)
	s_vbox.add_child(s_bar)

	# Honest Premium Pass Disabled Notice
	var prem_card := PanelContainer.new()
	prem_card.add_theme_stylebox_override("panel", UiTheme.make_panel_style(Color(0.24, 0.14, 0.48, 0.90), Color(0.76, 0.62, 1.0, 0.65), 18, 2, 14, 10))
	s_vbox.add_child(prem_card)

	var prem_row := HBoxContainer.new()
	prem_row.add_theme_constant_override("separation", 12)
	prem_card.add_child(prem_row)

	var prem_lbl := Label.new()
	prem_lbl.text = str(season_dict.get("premium_note_ar" if is_ar else "premium_note_en", ""))
	prem_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prem_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiTheme.apply_text_style(prem_lbl, "body", is_ar, UiTheme.TEXT_MUTED, UiTheme.ROYAL_BLUE_DEEP, 0)
	prem_row.add_child(prem_lbl)

	var prem_btn := Button.new()
	prem_btn.text = _tr("locked")
	prem_btn.disabled = true
	UiTheme.apply_3d_button(prem_btn, UiTheme.SLATE_DISABLED, UiTheme.SLATE_DISABLED, 18, 16, 14, 8, 2, is_ar)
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
		var border_col: Color = UiTheme.EMERALD_BRIGHT if can_claim else (UiTheme.GOLD_BRIGHT if is_claimed else Color(0.45, 0.76, 1.0, 0.58))
		var row_bg: Color = Color(0.08, 0.42, 0.34, 0.94) if can_claim else UiTheme.PANEL_BG
		row_card.add_theme_stylebox_override("panel", UiTheme.make_panel_style(row_bg, border_col, 20, 2, 16, 12))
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
		var r_name: String = str(tier.get("label_ar" if is_ar else "label_en", ""))
		lbl_r.text = ("%s %d: %s" % ["المستوى" if is_ar else "Tier", t_num, r_name])
		UiTheme.apply_text_style(lbl_r, "subheading", is_ar, UiTheme.TEXT_WHITE, UiTheme.ROYAL_BLUE_DEEP, 0)
		info_v.add_child(lbl_r)

		var lbl_req := Label.new()
		lbl_req.text = "%d XP" % req_xp
		UiTheme.apply_text_style(lbl_req, "currency", is_ar, UiTheme.TEXT_GOLD, UiTheme.ROYAL_BLUE_DEEP, 0)
		info_v.add_child(lbl_req)

		var btn := Button.new()
		btn.name = "BtnTier_" + tid
		btn.custom_minimum_size = Vector2(154.0, 56.0)
		if is_claimed:
			btn.text = _tr("claimed")
			btn.disabled = true
			UiTheme.apply_3d_button(btn, UiTheme.SLATE_DISABLED, UiTheme.RICH_GOLD, 20, 18, 14, 8, 2, is_ar)
		elif can_claim:
			btn.text = _tr("claim")
			UiTheme.apply_3d_button(btn, UiTheme.EMERALD, UiTheme.GOLD_BRIGHT, 20, 18, 14, 8, 2, is_ar)
			btn.pressed.connect(func() -> void:
				_play_sfx("ui_reward")
				claim_season_tier_by_id(tid)
			)
		else:
			btn.text = _tr("locked")
			btn.disabled = true
			UiTheme.apply_3d_button(btn, UiTheme.SLATE_DISABLED, Color(0.55, 0.72, 0.94, 0.50), 20, 18, 14, 8, 2, is_ar)
		hbox.add_child(btn)

	# Daily & Weekly Missions Header Pill
	var m_header_card := PanelContainer.new()
	m_header_card.add_theme_stylebox_override("panel", UiTheme.make_gloss_pill_style(
		Color(0.08, 0.44, 0.92, 0.92),
		UiTheme.GOLD_BRIGHT,
		Color(0.02, 0.14, 0.36, 0.48),
		20,
		2,
		3.0,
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
	UiTheme.apply_text_style(m_header, "heading", is_ar, UiTheme.TEXT_GOLD, UiTheme.ROYAL_BLUE_DEEP, 0)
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
		m_card.add_theme_stylebox_override("panel", UiTheme.make_panel_style(UiTheme.CARD_BG, m_border, 22, 2, 18, 14))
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
		var scope_tag: String = ("[يومي] " if str(m.get("scope", "daily")) == "daily" else "[أسبوعي] ") if is_ar else ("[Daily] " if str(m.get("scope", "daily")) == "daily" else "[Weekly] ")
		m_title.text = scope_tag + str(m.get("title_ar" if is_ar else "title_en", mid))
		m_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		UiTheme.apply_text_style(m_title, "subheading", is_ar, UiTheme.TEXT_WHITE, UiTheme.ROYAL_BLUE_DEEP, 0)
		mv.add_child(m_title)

		var mbar := ProgressBar.new()
		mbar.custom_minimum_size = Vector2(0.0, 18.0)
		mbar.max_value = float(target_val)
		mbar.value = clampf(float(cur_val), 0.0, float(target_val))
		mbar.show_percentage = false
		UiTheme.apply_progress_style(mbar, UiTheme.EMERALD)
		mv.add_child(mbar)

		var reward_str: String = "%d/%d" % [mini(cur_val, target_val), target_val]
		if r_gold > 0:
			reward_str += "  •  +" + str(r_gold) + (" ذهب" if is_ar else " Gold")
		if r_gems > 0:
			reward_str += "  •  +" + str(r_gems) + (" جوهرة" if is_ar else " Gems")
		var m_sub := Label.new()
		m_sub.text = reward_str
		UiTheme.apply_text_style(m_sub, "currency", is_ar, UiTheme.TEXT_GOLD, UiTheme.ROYAL_BLUE_DEEP, 0)
		mv.add_child(m_sub)

		var m_btn := Button.new()
		m_btn.name = "BtnMission_" + mid
		m_btn.custom_minimum_size = Vector2(150.0, 56.0)
		if m_claimed:
			m_btn.text = _tr("claimed")
			m_btn.disabled = true
			UiTheme.apply_3d_button(m_btn, UiTheme.SLATE_DISABLED, UiTheme.RICH_GOLD, 20, 18, 12, 8, 2, is_ar)
		elif m_ready:
			m_btn.text = _tr("claim")
			UiTheme.apply_3d_button(m_btn, UiTheme.EMERALD, UiTheme.GOLD_BRIGHT, 20, 18, 12, 8, 2, is_ar)
			m_btn.pressed.connect(func() -> void:
				_play_sfx("ui_reward")
				claim_mission_by_id(mid)
			)
		else:
			m_btn.text = "%d/%d" % [mini(cur_val, target_val), target_val]
			m_btn.disabled = true
			UiTheme.apply_3d_button(m_btn, UiTheme.SLATE_DISABLED, Color(0.55, 0.72, 0.94, 0.50), 18, 18, 12, 8, 2, false)
		mh.add_child(m_btn)


func _rebuild_tournaments_view() -> void:
	_clear_children(_view_tournaments_content)
	var gs: Node = _gs()
	var is_ar: bool = _is_ar()
	var can_spin: bool = bool(gs.call("can_spin_daily_wheel")) if gs != null else true
	var wedges: Array = _catalog.get("wheel_wedges", []) as Array

	# Golden Streak Wheel Card framed over warm Egyptian lantern hall art
	var wheel_frame := UiTheme.make_clipped_image(
		WHEEL_BG_PATH,
		Vector2(0.0, 690.0),
		28,
		UiTheme.GOLD_BRIGHT,
		2,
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
		UiTheme.apply_text_style(w_title, "heading", is_ar, UiTheme.TEXT_GOLD, Color(0.20, 0.04, 0.08, 0.80), 0)
		wv.add_child(w_title)

		var w_center := CenterContainer.new()
		w_center.size_flags_vertical = Control.SIZE_EXPAND_FILL
		wv.add_child(w_center)
		_wheel_canvas = GoldenWheelCanvas.new()
		_wheel_canvas.wedges = wedges
		_wheel_canvas.is_arabic = is_ar
		w_center.add_child(_wheel_canvas)

		_lbl_wheel_result = Label.new()
		_lbl_wheel_result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_lbl_wheel_result.text = _last_wheel_reward_text
		_lbl_wheel_result.visible = not _last_wheel_reward_text.is_empty()
		UiTheme.apply_text_style(_lbl_wheel_result, "subheading", is_ar, UiTheme.TEXT_GOLD, Color(0.18, 0.04, 0.06, 0.80), 0)
		wv.add_child(_lbl_wheel_result)

		_btn_spin_wheel = Button.new()
		_btn_spin_wheel.name = "BtnSpinWheel"
		_btn_spin_wheel.custom_minimum_size = Vector2(0.0, 78.0)
		if can_spin and not _is_spinning_wheel:
			_btn_spin_wheel.text = _tr("spin_free")
			_btn_spin_wheel.disabled = false
			UiTheme.apply_3d_button(_btn_spin_wheel, UiTheme.EMERALD, UiTheme.GOLD_BRIGHT, 22, 39, 24, 10, 2, is_ar)
			_btn_spin_wheel.pressed.connect(func() -> void:
				_play_sfx("ui_wheel")
				spin_daily_wheel(-1)
			)
		else:
			_btn_spin_wheel.text = _tr("spun_today")
			_btn_spin_wheel.disabled = true
			UiTheme.apply_3d_button(_btn_spin_wheel, UiTheme.SLATE_DISABLED, UiTheme.RICH_GOLD, 22, 39, 24, 10, 2, is_ar)
		wv.add_child(_btn_spin_wheel)

	# Sunlit Trophy Hall Banner for Offline Champions Leaderboard
	_view_tournaments_content.add_child(_make_banner_card(
		RANKS_BANNER_PATH,
		_tr("leaderboard_offline"),
		"تحدى أرقامك المحلية وارفع رصيدك" if is_ar else "Beat your local score & climb higher",
		215.0,
		"res://assets/icons/ico_trophy.png"
	))

	var lb_card := PanelContainer.new()
	lb_card.add_theme_stylebox_override("panel", UiTheme.make_panel_style(UiTheme.CARD_BG, UiTheme.GOLD_BRIGHT, 24, 2, 18, 18))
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
			str(entry.get("name_ar" if is_ar else "name_en", "")),
			int(entry.get("score", 0)),
			int(entry.get("level", 1)),
			str(entry.get("icon", "res://assets/icons/hero_young_pharaoh.png")),
			false
		)
		lb_v.add_child(row)

	var player_row := _make_leaderboard_row(
		board.size() + 1,
		"أنت (البطل)" if is_ar else "You (Hero)",
		player_score,
		player_lv,
		"res://assets/icons/hero_young_pharaoh.png",
		true
	)
	lb_v.add_child(player_row)


func _make_leaderboard_row(rank: int, title: String, score: int, level: int, icon_path: String, highlight: bool) -> PanelContainer:
	var is_ar: bool = _is_ar()
	var pc := PanelContainer.new()
	var bg: Color = Color(0.08, 0.50, 0.34, 0.96) if highlight else UiTheme.PANEL_BG
	var border: Color = UiTheme.EMERALD_BRIGHT if highlight else Color(0.45, 0.78, 1.0, 0.55)
	pc.add_theme_stylebox_override("panel", UiTheme.make_panel_style(bg, border, 18, 2, 14, 10))

	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	pc.add_child(h)

	var r_lbl := Label.new()
	r_lbl.text = "#%d" % rank
	r_lbl.custom_minimum_size = Vector2(52.0, 0.0)
	UiTheme.apply_text_style(r_lbl, "numeric", is_ar, UiTheme.TEXT_GOLD, UiTheme.ROYAL_BLUE_DEEP, 0)
	h.add_child(r_lbl)

	h.add_child(_make_icon_rect(icon_path, Vector2(46.0, 46.0)))

	var n_lbl := Label.new()
	n_lbl.text = title
	n_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.apply_text_style(n_lbl, "subheading", is_ar, UiTheme.TEXT_WHITE, UiTheme.ROYAL_BLUE_DEEP, 0)
	h.add_child(n_lbl)

	var s_lbl := Label.new()
	s_lbl.text = ("%s نقطة  •  دور %d" % [UiTheme.format_int(score), level]) if is_ar else ("%s pts  •  Lv %d" % [UiTheme.format_int(score), level])
	UiTheme.apply_text_style(s_lbl, "currency", is_ar, UiTheme.TEXT_GOLD, UiTheme.ROYAL_BLUE_DEEP, 0)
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
		var is_ar: bool = _is_ar()
		var center := CenterContainer.new()
		center.set_anchors_preset(Control.PRESET_FULL_RECT)
		_view_kingdom_host.add_child(center)

		_kingdom_fallback_panel = PanelContainer.new()
		_kingdom_fallback_panel.custom_minimum_size = Vector2(560.0, 0.0)
		_kingdom_fallback_panel.add_theme_stylebox_override("panel", UiTheme.make_panel_style(UiTheme.CARD_BG, UiTheme.GOLD_BRIGHT, 26, 2, 28, 28))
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
		UiTheme.apply_text_style(kt, "heading", is_ar, UiTheme.TEXT_GOLD, UiTheme.ROYAL_BLUE_DEEP, 0)
		kv.add_child(kt)

		var gs: Node = _gs()
		var city: Dictionary = gs.get("city_state") as Dictionary if gs != null and typeof(gs.get("city_state")) == TYPE_DICTIONARY else {}
		var zones: Array = city.get("unlockedZones", ["core_plaza"]) as Array
		var blds: Array = city.get("buildings", []) as Array
		var ks := Label.new()
		ks.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ks.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if is_ar:
			ks.text = "المناطق المفتوحة: %d  •  المباني المشيدة: %d\nمسرح المملكة ثلاثي الأبعاد جاهز للربط التلقائي." % [zones.size(), blds.size()]
		else:
			ks.text = "Unlocked Zones: %d  •  Buildings Placed: %d\n3D Kingdom Builder attaches here automatically." % [zones.size(), blds.size()]
		UiTheme.apply_text_style(ks, "body", is_ar, UiTheme.TEXT_WHITE, UiTheme.ROYAL_BLUE_DEEP, 0)
		kv.add_child(ks)


func _rebuild_collection_view() -> void:
	_clear_children(_view_collection_content)
	_collection_subtab_buttons.clear()
	var is_ar: bool = _is_ar()

	# Lion Banker Shop & Workshop Illustrated Banner Card
	_view_collection_content.add_child(_make_banner_card(
		SHOP_BANNER_PATH,
		_tr("collection_title"),
		"طوّر مدفعك واجمع الكرات والأبطال" if is_ar else "Upgrade your cannon & collect balls and heroes",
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
		btn.custom_minimum_size = Vector2(0.0, 66.0)
		btn.text = _tr(str(sub_keys[sub_id]))
		var is_sel: bool = (sub_id == _active_collection_subtab)
		var bg: Color = UiTheme.EMERALD if is_sel else UiTheme.ROYAL_BLUE
		UiTheme.apply_3d_button(btn, bg, UiTheme.GOLD_BRIGHT, 20, 20, 10, 8, 2, is_ar)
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
	var is_ar: bool = _is_ar()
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
			cur_txt = "%d %s" % [cur_dots, "نقاط" if is_ar else "dots"]
			nxt_txt = "%d %s" % [nxt_dots, "نقاط" if is_ar else "dots"]
		else:
			var cur_cd: float = float(gs.call("get_fire_cooldown")) if gs != null else maxf(0.09, 0.18 - float(lv - 1) * 0.012)
			var nxt_cd: float = maxf(0.09, 0.18 - float(lv) * 0.012)
			cur_txt = "%.3f s" % cur_cd
			nxt_txt = "%.3f s" % nxt_cd

		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UiTheme.make_panel_style(UiTheme.CARD_BG, UiTheme.GOLD_BRIGHT, 24, 2, 18, 16))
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
		UiTheme.apply_text_style(lbl_name, "subheading", is_ar, UiTheme.TEXT_WHITE, UiTheme.ROYAL_BLUE_DEEP, 0)
		info.add_child(lbl_name)

		var lbl_stat := Label.new()
		lbl_stat.text = cur_txt if is_max else ("%s  >  %s" % [cur_txt, nxt_txt])
		UiTheme.apply_text_style(lbl_stat, "numeric", is_ar, UiTheme.TEXT_GOLD, UiTheme.ROYAL_BLUE_DEEP, 0)
		info.add_child(lbl_stat)

		var btn := Button.new()
		btn.name = "BtnUpgrade_" + stat_id
		btn.custom_minimum_size = Vector2(186.0, 64.0)
		if is_max:
			btn.text = "MAX"
			btn.disabled = true
			UiTheme.apply_3d_button(btn, UiTheme.SLATE_DISABLED, UiTheme.RICH_GOLD, 20, 18, 14, 10, 2, false)
		else:
			btn.text = "%s %s" % [UiTheme.format_int(cost), "ذهب" if is_ar else "Gold"]
			btn.disabled = gold < cost
			var bcol: Color = UiTheme.EMERALD if gold >= cost else UiTheme.SLATE_DISABLED
			UiTheme.apply_3d_button(btn, bcol, UiTheme.GOLD_BRIGHT, 20, 18, 14, 10, 2, is_ar)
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
	preview_card.add_theme_stylebox_override("panel", UiTheme.make_panel_style(Color(0.08, 0.25, 0.62, 0.96), UiTheme.GOLD_BRIGHT, 26, 2, 22, 20))
	box.add_child(preview_card)

	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 16)
	preview_card.add_child(pv)

	var p_head := Label.new()
	p_head.text = "تجهيزك الحالي في الساحة" if is_ar else "Active Arena Loadout"
	p_head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.apply_text_style(p_head, "heading", is_ar, UiTheme.TEXT_GOLD, UiTheme.ROYAL_BLUE_DEEP, 0)
	pv.add_child(p_head)

	var p_row := HBoxContainer.new()
	p_row.alignment = BoxContainer.ALIGNMENT_CENTER
	p_row.add_theme_constant_override("separation", 16)
	pv.add_child(p_row)

	var loadout_items := [
		{"icon": "res://assets/icons/cannon_royal_gold.png", "lbl": "المدفع الملكي" if is_ar else "Royal Cannon"},
		{"icon": str(ball_entry.get("icon", "res://assets/icons/ico_star.png")), "lbl": str(ball_entry.get("name_ar" if is_ar else "name_en", eq_ball_id))},
		{"icon": str(skin_entry.get("icon", "res://assets/icons/hero_young_pharaoh.png")), "lbl": str(skin_entry.get("name_ar" if is_ar else "name_en", eq_skin_id))},
	]
	for li_var in loadout_items:
		var li: Dictionary = li_var as Dictionary
		var slot := PanelContainer.new()
		slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slot.add_theme_stylebox_override("panel", UiTheme.make_panel_style(UiTheme.CARD_BG, Color(0.55, 0.84, 1.0, 0.65), 20, 2, 12, 14))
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
		UiTheme.apply_text_style(lt, "body", is_ar, UiTheme.TEXT_WHITE, UiTheme.ROYAL_BLUE_DEEP, 0)
		sv.add_child(lt)

	var stat_summary := PanelContainer.new()
	stat_summary.add_theme_stylebox_override("panel", UiTheme.make_gloss_pill_style(Color(0.05, 0.20, 0.50, 0.90), UiTheme.RICH_GOLD, Color(0.02, 0.08, 0.24, 0.48), 20, 2, 2.0, 16, 10))
	pv.add_child(stat_summary)

	var s_lbl := Label.new()
	if is_ar:
		s_lbl.text = "السرعة: %.1f m/s   •   النقاط: %d   •   الشحن: %.2fs" % [spd_now, dots_now, cd_now]
	else:
		s_lbl.text = "Speed: %.1f m/s   •   Sight: %d dots   •   Cooldown: %.2fs" % [spd_now, dots_now, cd_now]
	s_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.apply_text_style(s_lbl, "numeric", is_ar, UiTheme.TEXT_GOLD, UiTheme.ROYAL_BLUE_DEEP, 0)
	stat_summary.add_child(s_lbl)

	var btn_test := Button.new()
	btn_test.name = "BtnTestCannonArena"
	btn_test.text = "جرّب المدفع في الساحة!" if is_ar else "Test Cannon in Arena!"
	btn_test.custom_minimum_size = Vector2(0.0, 78.0)
	UiTheme.apply_3d_button(btn_test, UiTheme.EMERALD, UiTheme.GOLD_BRIGHT, 22, 39, 24, 10, 2, is_ar)
	btn_test.pressed.connect(func() -> void:
		_play_sfx("ui_play")
		launch_arena(-1)
	)
	pv.add_child(btn_test)


func _populate_balls_catalog(box: VBoxContainer) -> void:
	var gs: Node = _gs()
	var is_ar: bool = _is_ar()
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
		card.add_theme_stylebox_override("panel", UiTheme.make_panel_style(bg_col, border, 24, 2, 18, 16))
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
		lbl_name.text = str(b.get("name_ar" if is_ar else "name_en", bid))
		UiTheme.apply_text_style(lbl_name, "subheading", is_ar, UiTheme.TEXT_WHITE, UiTheme.ROYAL_BLUE_DEEP, 0)
		info.add_child(lbl_name)

		var lbl_sum := Label.new()
		lbl_sum.text = str(b.get("summary_ar" if is_ar else "summary_en", ""))
		lbl_sum.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		UiTheme.apply_text_style(lbl_sum, "body", is_ar, UiTheme.TEXT_GOLD, UiTheme.ROYAL_BLUE_DEEP, 0)
		info.add_child(lbl_sum)

		var btn := Button.new()
		btn.name = "BtnBall_" + bid
		btn.custom_minimum_size = Vector2(178.0, 62.0)
		if is_equipped:
			btn.text = _tr("equipped")
			btn.disabled = true
			UiTheme.apply_3d_button(btn, UiTheme.EMERALD_DARK, UiTheme.GOLD_BRIGHT, 20, 18, 12, 8, 2, is_ar)
		elif is_owned:
			btn.text = _tr("equip")
			UiTheme.apply_3d_button(btn, UiTheme.ROYAL_BLUE, UiTheme.GOLD_BRIGHT, 20, 18, 12, 8, 2, is_ar)
			btn.pressed.connect(func() -> void:
				_play_sfx("ui_tap")
				select_ball(bid)
			)
		else:
			var cur_lbl: String = ("جوهرة" if is_ar else "Gems") if currency == "gems" else ("ذهب" if is_ar else "Gold")
			btn.text = "%s (%d %s)" % [_tr("buy"), cost, cur_lbl]
			btn.disabled = not affordable
			UiTheme.apply_3d_button(btn, UiTheme.EMERALD if affordable else UiTheme.SLATE_DISABLED, UiTheme.GOLD_BRIGHT, 18, 18, 12, 8, 2, is_ar)
			btn.pressed.connect(func() -> void:
				_play_sfx("ui_purchase")
				select_ball(bid)
			)
		row.add_child(btn)


func _populate_skins_catalog(box: VBoxContainer) -> void:
	var gs: Node = _gs()
	var is_ar: bool = _is_ar()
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
		card.add_theme_stylebox_override("panel", UiTheme.make_panel_style(bg_col, border, 24, 2, 18, 16))
		box.add_child(card)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		card.add_child(row)

		row.add_child(UiTheme.make_clipped_image(
			str(s.get("icon", "res://assets/icons/hero_young_pharaoh.png")),
			Vector2(78.0, 78.0),
			20,
			UiTheme.GOLD_BRIGHT,
			2,
			TextureRect.STRETCH_KEEP_ASPECT_COVERED
		))

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 4)
		row.add_child(info)

		var lbl_name := Label.new()
		lbl_name.text = str(s.get("name_ar" if is_ar else "name_en", sid))
		UiTheme.apply_text_style(lbl_name, "subheading", is_ar, UiTheme.TEXT_WHITE, UiTheme.ROYAL_BLUE_DEEP, 0)
		info.add_child(lbl_name)

		var lbl_desc := Label.new()
		lbl_desc.text = str(s.get("desc_ar" if is_ar else "desc_en", ""))
		lbl_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		UiTheme.apply_text_style(lbl_desc, "body", is_ar, UiTheme.TEXT_MUTED, UiTheme.ROYAL_BLUE_DEEP, 0)
		info.add_child(lbl_desc)

		var btn := Button.new()
		btn.name = "BtnSkin_" + sid
		btn.custom_minimum_size = Vector2(178.0, 62.0)
		if is_equipped:
			btn.text = _tr("equipped")
			btn.disabled = true
			UiTheme.apply_3d_button(btn, UiTheme.EMERALD_DARK, UiTheme.GOLD_BRIGHT, 20, 18, 12, 8, 2, is_ar)
		elif is_owned:
			btn.text = _tr("equip")
			UiTheme.apply_3d_button(btn, UiTheme.ROYAL_BLUE, UiTheme.GOLD_BRIGHT, 20, 18, 12, 8, 2, is_ar)
			btn.pressed.connect(func() -> void:
				_play_sfx("ui_tap")
				select_skin(sid)
			)
		else:
			var cur_lbl: String = ("جوهرة" if is_ar else "Gems") if currency == "gems" else ("ذهب" if is_ar else "Gold")
			btn.text = "%s (%d %s)" % [_tr("buy"), cost, cur_lbl]
			btn.disabled = not affordable
			UiTheme.apply_3d_button(btn, UiTheme.EMERALD if affordable else UiTheme.SLATE_DISABLED, UiTheme.GOLD_BRIGHT, 18, 18, 12, 8, 2, is_ar)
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
	if level_id > 0:
		_active_arena.set("initial_level_id", level_id)
	_arena_host.add_child(_active_arena)

	if _active_arena.has_signal("request_open_kingdom"):
		_active_arena.connect("request_open_kingdom", func(): exit_arena("nav_kingdom"))
	if _active_arena.has_signal("request_exit_home"):
		_active_arena.connect("request_exit_home", func(): exit_arena("nav_home"))
	else:
		# Fallback overlay ONLY when an arena lacks native Pause/Home exit signal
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
		UiTheme.apply_3d_button(_btn_arena_back, UiTheme.ROYAL_BLUE, UiTheme.GOLD_BRIGHT, 22, 26, 16, 8, 2, _is_ar())
		_btn_arena_back.pressed.connect(func(): exit_arena("nav_home"))
		root_ctl.add_child(_btn_arena_back)
	return true


func exit_arena(target_tab: String = "nav_home") -> void:
	if _active_arena != null and is_instance_valid(_active_arena):
		_active_arena.queue_free()
	_active_arena = null
	if _arena_overlay_layer != null and is_instance_valid(_arena_overlay_layer):
		_arena_overlay_layer.queue_free()
	_arena_overlay_layer = null
	_btn_arena_back = null
	_shell_chrome.visible = true
	open_tab(target_tab)


func _open_refill_modal(custom_msg: String) -> void:
	_modal_backdrop.visible = true
	_settings_modal.visible = false
	_refill_modal.visible = true
	_refresh_refill_modal(custom_msg)


func _refresh_refill_modal(custom_msg: String = "") -> void:
	var gs: Node = _gs()
	var is_ar: bool = _is_ar()
	var hearts: int = int(gs.get("hearts")) if gs != null else 5
	var gold: int = int(gs.get("gold")) if gs != null else 0
	UiTheme.apply_text_style(_lbl_refill_msg, "heading", is_ar, UiTheme.TEXT_WHITE, UiTheme.ROYAL_BLUE_DEEP, 0)
	if not custom_msg.is_empty():
		_lbl_refill_msg.text = custom_msg
	elif hearts >= 5:
		_lbl_refill_msg.text = ("القلوب ممتلئة بالفعل (5/5)" if is_ar else "Hearts are already full (5/5)")
	else:
		_lbl_refill_msg.text = _tr("refill_hearts")
	_btn_refill_confirm.text = _tr("refill_hearts")
	_btn_refill_confirm.disabled = (hearts >= 5 or gold < 250)
	UiTheme.apply_3d_button(_btn_refill_confirm, UiTheme.EMERALD, UiTheme.GOLD_BRIGHT, 22, 22, 20, 10, 2, is_ar)
	_btn_refill_close.text = _tr("close")
	UiTheme.apply_3d_button(_btn_refill_close, UiTheme.ROYAL_BLUE, UiTheme.GOLD_BRIGHT, 22, 20, 20, 10, 2, is_ar)


func _open_settings_modal() -> void:
	_modal_backdrop.visible = true
	_refill_modal.visible = false
	_settings_modal.visible = true
	_refresh_settings_modal()


func _refresh_settings_modal() -> void:
	var gs: Node = _gs()
	var is_ar: bool = _is_ar()
	var muted: bool = bool(gs.get("muted")) if gs != null else false
	var cur_quality: String = str(gs.call("get_quality_profile")) if (gs != null and gs.has_method("get_quality_profile")) else "balanced"
	var reduce_motion: bool = _reduce_motion()

	var f_bold: Font = UiTheme.get_font("ar" if is_ar else "en", 800 if is_ar else 700)
	if _lbl_settings_title != null:
		_lbl_settings_title.text = _tr("settings")
		if f_bold != null:
			_lbl_settings_title.add_theme_font_override("font", f_bold)
		_lbl_settings_title.add_theme_font_size_override("font_size", 42)
		_lbl_settings_title.add_theme_color_override("font_color", UiTheme.GOLD_RIM_BRIGHT)
		_lbl_settings_title.add_theme_color_override("font_outline_color", Color("#0a2f78"))
		_lbl_settings_title.add_theme_constant_override("outline_size", 5)

	var section_ink := Color("#4d2208")
	# Logical start: visually RIGHT inside RTL _settings_modal (AR), visually LEFT in LTR (EN)
	var sec_align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT
	for pair in [
		[_lbl_settings_audio, "settings_audio"],
		[_lbl_settings_lang, "settings_language"],
		[_lbl_quality_title, "quality_label"],
	]:
		var slbl: Label = pair[0] as Label
		if slbl != null:
			slbl.text = _tr(str(pair[1]))
			slbl.horizontal_alignment = sec_align
			if f_bold != null:
				slbl.add_theme_font_override("font", f_bold)
			slbl.add_theme_font_size_override("font_size", 26)
			slbl.add_theme_color_override("font_color", section_ink)
			slbl.add_theme_constant_override("outline_size", 0)
			slbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.0))

	_btn_sound_toggle.text = _tr("sound_off" if muted else "sound_on")
	UiTheme.apply_3d_button(
		_btn_sound_toggle,
		Color("#e82c58") if muted else Color("#198bf2"),
		UiTheme.GOLD_RIM if not muted else Color("#ffc4d2"),
		26, 24, 22, 12, 3, is_ar
	)

	if _btn_modal_lang_ar != null:
		var ar_bg: Color = Color("#20c74c") if is_ar else Color("#2886e8")
		var ar_bd: Color = UiTheme.GOLD_RIM_BRIGHT if is_ar else Color("#bde4ff")
		UiTheme.apply_3d_button(_btn_modal_lang_ar, ar_bg, ar_bd, 25, 22, 16, 12, 3, true)
	if _btn_modal_lang_en != null:
		var en_bg: Color = Color("#20c74c") if not is_ar else Color("#2886e8")
		var en_bd: Color = UiTheme.GOLD_RIM_BRIGHT if not is_ar else Color("#bde4ff")
		UiTheme.apply_3d_button(_btn_modal_lang_en, en_bg, en_bd, 25, 22, 16, 12, 3, false)

	var quality_keys := {
		"performance": "quality_performance",
		"balanced": "quality_balanced",
		"quality": "quality_quality",
	}
	for prof_var in ["performance", "balanced", "quality"]:
		var prof: String = str(prof_var)
		var qbtn: Button = _quality_buttons.get(prof, null) as Button
		if qbtn == null:
			continue
		qbtn.text = _tr(str(quality_keys[prof]))
		var is_sel: bool = (cur_quality == prof)
		var q_bg: Color = Color("#20c74c") if is_sel else Color("#2886e8")
		var q_bd: Color = UiTheme.GOLD_RIM_BRIGHT if is_sel else Color("#bde4ff")
		UiTheme.apply_3d_button(qbtn, q_bg, q_bd, 24, 20, 12, 10, 3, is_ar)

	if _btn_reduce_motion != null:
		_btn_reduce_motion.text = _tr("reduce_motion_on" if reduce_motion else "reduce_motion_off")
		var rm_bg: Color = Color("#20c74c") if reduce_motion else Color("#2886e8")
		var rm_bd: Color = UiTheme.GOLD_RIM_BRIGHT if reduce_motion else Color("#bde4ff")
		UiTheme.apply_3d_button(_btn_reduce_motion, rm_bg, rm_bd, 25, 22, 18, 12, 3, is_ar)

	_btn_settings_close.text = _tr("close")
	UiTheme.apply_3d_button(_btn_settings_close, Color("#ff9f1c"), UiTheme.GOLD_RIM_BRIGHT, 28, 36, 26, 12, 3, is_ar)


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
