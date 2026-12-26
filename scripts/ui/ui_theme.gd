class_name UiTheme
extends RefCounted
## Approved EGYSMASH Mobile Visual Theme & 3D-Depth UI Style Helpers.
## Royal Blue (#12388c / #1b52cc), Rich Gold (#f5c028), Emerald Green (#12a858),
## Cairo font, soft rounded 3D-depth panels/buttons, and RTL/LTR helpers.

const ROYAL_BLUE_DEEP := Color("#0a1d4d")
const ROYAL_BLUE_DARK := Color("#12388c")
const ROYAL_BLUE := Color("#1b52cc")
const ROYAL_BLUE_LIGHT := Color("#2e6ef5")
const RICH_GOLD := Color("#f5c028")
const GOLD_DEEP := Color("#b87b08")
const EMERALD := Color("#12a858")
const EMERALD_DARK := Color("#0b6f38")
const RUBY := Color("#e02a46")
const AMETHYST := Color("#7b32d4")
const SLATE_DISABLED := Color(0.24, 0.30, 0.44, 0.85)

const PANEL_BG := Color(0.07, 0.16, 0.38, 0.96)
const CARD_BG := Color(0.10, 0.22, 0.50, 0.96)
const DOCK_BG := Color(0.06, 0.14, 0.36, 0.98)

const TEXT_WHITE := Color(0.98, 0.99, 1.0)
const TEXT_GOLD := Color(1.0, 0.86, 0.28)
const TEXT_MUTED := Color(0.76, 0.85, 0.98)

const FONT_PATH := "res://assets/fonts/Cairo.ttf"
static var _cached_font: Font = null
static var _tex_cache: Dictionary = {}


static func get_cairo_font() -> Font:
	if _cached_font != null:
		return _cached_font
	if ResourceLoader.exists(FONT_PATH):
		var res: Resource = ResourceLoader.load(FONT_PATH)
		if res is Font:
			_cached_font = res as Font
	return _cached_font


static func load_icon(path: String) -> Texture2D:
	if path.is_empty():
		return null
	if _tex_cache.has(path):
		return _tex_cache[path] as Texture2D
	if not ResourceLoader.exists(path):
		return null
	var res: Resource = ResourceLoader.load(path)
	if res is Texture2D:
		var tex: Texture2D = res as Texture2D
		_tex_cache[path] = tex
		return tex
	return null


static func make_panel_style(
	bg: Color = CARD_BG,
	border: Color = RICH_GOLD,
	radius: int = 24,
	border_w: int = 3,
	pad_h: int = 20,
	pad_v: int = 16
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = border_w
	sb.border_width_top = border_w
	sb.border_width_right = border_w
	sb.border_width_bottom = border_w + 3
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_left = radius
	sb.corner_radius_bottom_right = radius
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	sb.shadow_color = Color(0.02, 0.05, 0.14, 0.42)
	sb.shadow_size = 8
	sb.shadow_offset = Vector2(0.0, 4.0)
	return sb


static func make_button_style(
	bg: Color,
	border: Color = RICH_GOLD,
	radius: int = 22,
	depth: int = 6,
	pad_h: int = 20,
	pad_v: int = 12
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = 2
	sb.border_width_top = 2
	sb.border_width_right = 2
	sb.border_width_bottom = maxi(2, depth)
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_left = radius
	sb.corner_radius_bottom_right = radius
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v + 2
	sb.shadow_color = Color(0.02, 0.05, 0.16, 0.45)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0.0, 3.0)
	return sb


static func make_pill_style(bg: Color, border: Color = RICH_GOLD, radius: int = 20) -> StyleBoxFlat:
	return make_button_style(bg, border, radius, 3, 14, 8)


static func apply_3d_button(
	btn: Button,
	bg: Color,
	border: Color = RICH_GOLD,
	font_size: int = 24,
	radius: int = 22,
	pad_h: int = 20,
	pad_v: int = 12
) -> void:
	var normal_sb: StyleBoxFlat = make_button_style(bg, border, radius, 6, pad_h, pad_v)
	var hover_sb: StyleBoxFlat = make_button_style(bg.lightened(0.10), border, radius, 6, pad_h, pad_v)
	var pressed_sb: StyleBoxFlat = make_button_style(bg.darkened(0.14), border, radius, 2, pad_h, pad_v)
	var disabled_sb: StyleBoxFlat = make_button_style(SLATE_DISABLED, Color(0.45, 0.52, 0.68, 0.55), radius, 3, pad_h, pad_v)

	btn.add_theme_stylebox_override("normal", normal_sb)
	btn.add_theme_stylebox_override("hover", hover_sb)
	btn.add_theme_stylebox_override("pressed", pressed_sb)
	btn.add_theme_stylebox_override("focus", hover_sb)
	btn.add_theme_stylebox_override("disabled", disabled_sb)
	btn.add_theme_color_override("font_color", TEXT_WHITE)
	btn.add_theme_color_override("font_hover_color", TEXT_WHITE)
	btn.add_theme_color_override("font_pressed_color", TEXT_WHITE)
	btn.add_theme_color_override("font_disabled_color", Color(0.75, 0.80, 0.90, 0.85))
	btn.add_theme_font_size_override("font_size", font_size)
	var f: Font = get_cairo_font()
	if f != null:
		btn.add_theme_font_override("font", f)


static func style_label(
	lbl: Label,
	font_size: int = 24,
	color: Color = TEXT_WHITE,
	outline: bool = false
) -> void:
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	var f: Font = get_cairo_font()
	if f != null:
		lbl.add_theme_font_override("font", f)
	if outline:
		lbl.add_theme_color_override("font_outline_color", ROYAL_BLUE_DEEP)
		lbl.add_theme_constant_override("outline_size", 4)


static func apply_progress_style(bar: ProgressBar, fill_color: Color = EMERALD) -> void:
	var bg_sb := StyleBoxFlat.new()
	bg_sb.bg_color = Color(0.05, 0.11, 0.26, 0.95)
	bg_sb.border_color = Color(0.24, 0.42, 0.78, 0.85)
	bg_sb.set_border_width_all(2)
	bg_sb.set_corner_radius_all(12)

	var fg_sb := StyleBoxFlat.new()
	fg_sb.bg_color = fill_color
	fg_sb.border_color = fill_color.lightened(0.25)
	fg_sb.set_border_width_all(1)
	fg_sb.set_corner_radius_all(10)

	bar.add_theme_stylebox_override("background", bg_sb)
	bar.add_theme_stylebox_override("fill", fg_sb)


static func build_app_theme() -> Theme:
	var th := Theme.new()
	var f: Font = get_cairo_font()
	if f != null:
		th.default_font = f
	th.default_font_size = 24
	return th


static func apply_rtl_layout(root: Control, rtl: bool) -> void:
	if root == null:
		return
	root.layout_direction = Control.LAYOUT_DIRECTION_RTL if rtl else Control.LAYOUT_DIRECTION_LTR
