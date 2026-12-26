class_name UiTheme
extends RefCounted
## Approved Sunlit Commercial EGYSMASH Mobile Visual Theme & 3D Glossy Style Helpers.
## Vibrant Azure-Sky & Royal Blue (#1c78f5 / #0f4fc4), Rich Gold (#f7cb38),
## Glossy Emerald (#1ec95c), Bilingual Typography (Cairo AR / Nunito Sans EN & Numeric),
## refined calm commercial borders, rounded clipping, and RTL/LTR helpers.

const ROYAL_BLUE_DEEP := Color("#0d2d73")
const ROYAL_BLUE_DARK := Color("#12429e")
const ROYAL_BLUE := Color("#1a66e0")
const ROYAL_BLUE_LIGHT := Color("#2ea3ff")
const SKY_DOCK := Color(0.11, 0.56, 0.94, 0.98)
const SKY_DOCK_ACTIVE := Color(0.24, 0.72, 0.99, 1.0)
const SKY_TOP := Color("#1e82f5")
const SKY_BOTTOM := Color("#0e3894")

const RICH_GOLD := Color("#f7cb38")
const GOLD_BRIGHT := Color("#ffe56e")
const GOLD_DEEP := Color("#b87505")

const EMERALD := Color("#1ec95c")
const EMERALD_BRIGHT := Color("#36e074")
const EMERALD_DARK := Color("#0c7d36")
const EMERALD_OUTLINE := Color("#074d20")

const RUBY := Color("#ef2d56")
const RUBY_DARK := Color("#a11131")
const AMETHYST := Color("#8b3cf5")
const AMETHYST_DARK := Color("#541ca6")
const ROSE_GIFT := Color("#f2498a")
const ROSE_GIFT_DARK := Color("#b31c58")
const AMBER_TILE := Color("#ffae19")
const AMBER_TILE_DARK := Color("#c76f04")
const CYAN_TILE := Color("#1eb5ff")
const CYAN_TILE_DARK := Color("#0a6cd1")

const SLATE_DISABLED := Color(0.28, 0.36, 0.52, 0.88)

# Brighter sunlit sapphire surfaces for sub-screens (Rewards, Tournaments, Collection)
const PANEL_BG := Color(0.08, 0.27, 0.62, 0.94)
const CARD_BG := Color(0.11, 0.35, 0.74, 0.95)
const DOCK_BG := Color(0.11, 0.56, 0.94, 0.98)
const FROSTED_PILL_BG := Color(0.06, 0.24, 0.56, 0.74)

const TEXT_WHITE := Color(1.0, 1.0, 1.0)
const TEXT_GOLD := Color(1.0, 0.88, 0.32)
const TEXT_MUTED := Color(0.84, 0.92, 1.0)

const FONT_PATH := "res://assets/fonts/Cairo.ttf"
const FONT_AR_PATH := "res://assets/fonts/Cairo.ttf"
const FONT_EN_PATH := "res://assets/fonts/NunitoSans.ttf"
const DEFAULT_OUTLINE_COLOR := Color(0.03, 0.14, 0.36, 0.72)

const TYPE_ROLES := {
	"display": {"size": 34, "weight": 700, "numeric": false},
	"heading": {"size": 26, "weight": 700, "numeric": false},
	"subheading": {"size": 21, "weight": 600, "numeric": false},
	"body": {"size": 18, "weight": 400, "numeric": false},
	"caption": {"size": 15, "weight": 500, "numeric": false},
	"button": {"size": 22, "weight": 700, "numeric": false},
	"numeric": {"size": 22, "weight": 700, "numeric": true},
	"currency": {"size": 20, "weight": 700, "numeric": true},
}

static var _base_font: Font = null
static var _base_en_font: Font = null
static var _font_cache: Dictionary = {}
static var _tex_cache: Dictionary = {}
static var _subscreen_grad_tex: GradientTexture2D = null


static func _load_font_resource(path: String) -> Font:
	if ResourceLoader.exists(path):
		var res: Resource = ResourceLoader.load(path)
		if res is Font:
			return res as Font
	# Fallback for unimported raw TTF during headless checks
	if FileAccess.file_exists(path):
		var ff := FontFile.new()
		var err: Error = ff.load_dynamic_font(path)
		if err == OK:
			return ff
	return null


static func get_cairo_font() -> Font:
	if _base_font != null:
		return _base_font
	_base_font = _load_font_resource(FONT_AR_PATH)
	return _base_font


static func get_nunito_font() -> Font:
	if _base_en_font != null:
		return _base_en_font
	_base_en_font = _load_font_resource(FONT_EN_PATH)
	return _base_en_font


static func _clamp_font_weight(weight: int) -> int:
	if weight <= 450:
		return 400
	if weight <= 550:
		return 500
	if weight <= 650:
		return 600
	return 700


static func get_font(lang: String = "ar", weight: int = 700) -> Font:
	var norm_lang: String = "en" if lang == "en" else "ar"
	var w: int = _clamp_font_weight(weight)
	var cache_key: String = "%s:%d" % [norm_lang, w]
	if _font_cache.has(cache_key):
		return _font_cache[cache_key] as Font

	var cairo_base: Font = get_cairo_font()
	var base: Font = cairo_base
	if norm_lang == "en":
		var nunito_base: Font = get_nunito_font()
		if nunito_base != null:
			base = nunito_base
	if base == null:
		return null

	var fv := FontVariation.new()
	fv.base_font = base
	var ts := TextServerManager.get_primary_interface()
	if ts != null:
		var wght_tag: int = ts.name_to_tag("wght")
		fv.variation_opentype = {wght_tag: w}
	if norm_lang == "en" and cairo_base != null and base != cairo_base:
		fv.fallbacks = [cairo_base]
	_font_cache[cache_key] = fv
	return fv


static func get_numeric_font(weight: int = 700) -> Font:
	return get_font("en", _clamp_font_weight(weight))


static func get_cairo_bold(weight: int = 700) -> Font:
	# Clamped to crisp 400..700 to prevent variable-font distortion at 800/900
	return get_font("ar", _clamp_font_weight(weight))


static func apply_text_style(
	ctrl: Control,
	role: String,
	is_ar: bool = true,
	color: Color = TEXT_WHITE,
	outline_color: Color = DEFAULT_OUTLINE_COLOR,
	outline_size: int = 0
) -> void:
	if ctrl == null:
		return
	var spec: Dictionary = TYPE_ROLES.get(role, TYPE_ROLES["body"]) as Dictionary
	var font_sz: int = int(spec.get("size", 18))
	var weight: int = int(spec.get("weight", 400))
	var is_numeric: bool = bool(spec.get("numeric", false))

	var f: Font = get_numeric_font(weight) if is_numeric else get_font("ar" if is_ar else "en", weight)
	if f != null:
		ctrl.add_theme_font_override("font", f)
	ctrl.add_theme_font_size_override("font_size", font_sz)
	ctrl.add_theme_color_override("font_color", color)
	ctrl.add_theme_color_override("font_outline_color", outline_color)
	ctrl.add_theme_constant_override("outline_size", maxi(0, outline_size))

	if ctrl is Label:
		if role in ["display", "heading", "numeric", "currency"] and outline_color.a > 0.0:
			ctrl.add_theme_color_override("font_shadow_color", Color(outline_color.r, outline_color.g, outline_color.b, minf(outline_color.a, 0.56)))
			ctrl.add_theme_constant_override("shadow_offset_x", 0)
			ctrl.add_theme_constant_override("shadow_offset_y", 2)
			ctrl.add_theme_constant_override("shadow_outline_size", 2)
		else:
			ctrl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.0))
			ctrl.add_theme_constant_override("shadow_outline_size", 0)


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


static func get_vertical_gradient(top_col: Color, bottom_col: Color) -> GradientTexture2D:
	var grad := Gradient.new()
	grad.set_color(0, top_col)
	grad.set_color(1, bottom_col)
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_LINEAR
	tex.fill_from = Vector2(0.5, 0.0)
	tex.fill_to = Vector2(0.5, 1.0)
	tex.width = 16
	tex.height = 128
	return tex


static func get_subscreen_bg_texture() -> GradientTexture2D:
	if _subscreen_grad_tex != null:
		return _subscreen_grad_tex
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.42, 1.0])
	grad.colors = PackedColorArray([
		Color("#248eff"),
		Color("#1459cf"),
		Color("#0c3388"),
	])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_LINEAR
	tex.fill_from = Vector2(0.5, 0.0)
	tex.fill_to = Vector2(0.5, 1.0)
	tex.width = 32
	tex.height = 256
	_subscreen_grad_tex = tex
	return _subscreen_grad_tex


static func make_panel_style(
	bg: Color = CARD_BG,
	border: Color = RICH_GOLD,
	radius: int = 24,
	border_w: int = 2,
	pad_h: int = 20,
	pad_v: int = 16
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = border_w
	sb.border_width_top = border_w
	sb.border_width_right = border_w
	sb.border_width_bottom = border_w + (2 if border_w > 0 else 0)
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_left = radius
	sb.corner_radius_bottom_right = radius
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	sb.shadow_color = Color(0.03, 0.10, 0.28, 0.28)
	sb.shadow_size = 8
	sb.shadow_offset = Vector2(0.0, 3.0)
	sb.anti_aliasing = true
	return sb


static func make_button_style(
	bg: Color,
	border: Color = RICH_GOLD,
	radius: int = 22,
	depth: int = 4,
	pad_h: int = 20,
	pad_v: int = 12,
	border_w: int = 2
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = border_w
	sb.border_width_top = border_w
	sb.border_width_right = border_w
	sb.border_width_bottom = maxi(border_w, depth)
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_left = radius
	sb.corner_radius_bottom_right = radius
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v + 1
	sb.shadow_color = Color(0.02, 0.09, 0.26, 0.32)
	sb.shadow_size = 5
	sb.shadow_offset = Vector2(0.0, 3.0)
	sb.anti_aliasing = true
	return sb


static func make_gloss_pill_style(
	bg: Color,
	border: Color = RICH_GOLD,
	lip_color: Color = Color(0.02, 0.12, 0.34, 0.56),
	radius: int = 28,
	border_w: int = 2,
	lip_offset: float = 3.5,
	pad_h: int = 16,
	pad_v: int = 8
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	sb.shadow_color = lip_color
	sb.shadow_size = 2
	sb.shadow_offset = Vector2(0.0, lip_offset)
	sb.anti_aliasing = true
	return sb


static func make_pill_style(bg: Color, border: Color = RICH_GOLD, radius: int = 24) -> StyleBoxFlat:
	return make_gloss_pill_style(bg, border, Color(0.02, 0.09, 0.28, 0.48), radius, 2, 3.0, 14, 6)


static func add_top_gloss(parent: Control, top_frac: float = 0.44, radius: int = 20, alpha: float = 0.22, inset_h: float = 8.0, inset_top: float = 5.0) -> Panel:
	var sheen := Panel.new()
	sheen.name = "GlossSheen"
	sheen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheen.anchor_left = 0.0
	sheen.anchor_right = 1.0
	sheen.anchor_top = 0.0
	sheen.anchor_bottom = top_frac
	sheen.offset_left = inset_h
	sheen.offset_right = -inset_h
	sheen.offset_top = inset_top
	sheen.offset_bottom = 0.0
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1.0, 1.0, 1.0, alpha)
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_left = maxi(6, int(radius * 0.55))
	sb.corner_radius_bottom_right = maxi(6, int(radius * 0.55))
	sb.anti_aliasing = true
	sheen.add_theme_stylebox_override("panel", sb)
	parent.add_child(sheen)
	return sheen


static func make_clipped_image(
	texture_path: String,
	min_size: Vector2,
	radius: int = 24,
	border_color: Color = RICH_GOLD,
	border_w: int = 2,
	stretch_mode: TextureRect.StretchMode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
) -> PanelContainer:
	var frame := PanelContainer.new()
	frame.custom_minimum_size = min_size
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var frame_sb := StyleBoxFlat.new()
	frame_sb.bg_color = ROYAL_BLUE_DEEP
	frame_sb.border_color = border_color
	frame_sb.set_border_width_all(border_w)
	frame_sb.set_corner_radius_all(radius)
	frame_sb.content_margin_left = float(border_w)
	frame_sb.content_margin_right = float(border_w)
	frame_sb.content_margin_top = float(border_w)
	frame_sb.content_margin_bottom = float(border_w)
	frame_sb.shadow_color = Color(0.02, 0.08, 0.25, 0.34)
	frame_sb.shadow_size = 7
	frame_sb.shadow_offset = Vector2(0.0, 3.0)
	frame_sb.anti_aliasing = true
	frame.add_theme_stylebox_override("panel", frame_sb)

	var clip := Panel.new()
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clip.size_flags_vertical = Control.SIZE_EXPAND_FILL
	clip.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	var clip_sb := StyleBoxFlat.new()
	clip_sb.bg_color = Color.WHITE
	clip_sb.set_corner_radius_all(maxi(4, radius - border_w))
	clip_sb.anti_aliasing = true
	clip.add_theme_stylebox_override("panel", clip_sb)
	frame.add_child(clip)

	var tr := TextureRect.new()
	tr.name = "ClippedTexture"
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.set_anchors_preset(Control.PRESET_FULL_RECT)
	tr.texture = load_icon(texture_path)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = stretch_mode
	clip.add_child(tr)

	return frame


static func apply_3d_button(
	btn: Button,
	bg: Color,
	border: Color = RICH_GOLD,
	font_size: int = 22,
	radius: int = 22,
	pad_h: int = 20,
	pad_v: int = 12,
	border_w: int = 2,
	is_ar: bool = true
) -> void:
	var lip_col: Color = bg.darkened(0.42)
	lip_col.a = 0.92
	var normal_sb: StyleBoxFlat = make_gloss_pill_style(bg, border, lip_col, radius, border_w, 4.0, pad_h, pad_v)
	var hover_sb: StyleBoxFlat = make_gloss_pill_style(bg.lightened(0.08), border.lightened(0.06), lip_col, radius, border_w, 4.0, pad_h, pad_v)
	var pressed_sb: StyleBoxFlat = make_gloss_pill_style(bg.darkened(0.10), border, lip_col, radius, border_w, 2.0, pad_h, pad_v)
	var disabled_sb: StyleBoxFlat = make_gloss_pill_style(SLATE_DISABLED, Color(0.55, 0.64, 0.80, 0.55), Color(0.14, 0.18, 0.28, 0.78), radius, maxi(1, border_w - 1), 2.0, pad_h, pad_v)

	btn.add_theme_stylebox_override("normal", normal_sb)
	btn.add_theme_stylebox_override("hover", hover_sb)
	btn.add_theme_stylebox_override("pressed", pressed_sb)
	btn.add_theme_stylebox_override("focus", hover_sb)
	btn.add_theme_stylebox_override("disabled", disabled_sb)
	btn.add_theme_color_override("font_color", TEXT_WHITE)
	btn.add_theme_color_override("font_hover_color", TEXT_WHITE)
	btn.add_theme_color_override("font_pressed_color", TEXT_WHITE)
	btn.add_theme_color_override("font_disabled_color", Color(0.88, 0.92, 0.98, 0.90))
	var outline_c := bg.darkened(0.65)
	btn.add_theme_color_override("font_outline_color", Color(outline_c.r, outline_c.g, outline_c.b, 0.78))
	btn.add_theme_constant_override("outline_size", 0)
	btn.add_theme_font_size_override("font_size", font_size)
	var f: Font = get_font("ar" if is_ar else "en", 700)
	if f != null:
		btn.add_theme_font_override("font", f)


static func style_label(
	lbl: Label,
	font_size: int = 22,
	color: Color = TEXT_WHITE,
	outline: bool = false,
	outline_color: Color = ROYAL_BLUE_DEEP,
	outline_size: int = 0,
	is_ar: bool = true
) -> void:
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	var f: Font = get_font("ar" if is_ar else "en", 700 if outline else 600)
	if f != null:
		lbl.add_theme_font_override("font", f)
	if outline:
		var use_out: int = mini(outline_size, 2) if outline_size > 0 else 0
		lbl.add_theme_color_override("font_outline_color", outline_color)
		lbl.add_theme_constant_override("outline_size", use_out)
		lbl.add_theme_color_override("font_shadow_color", Color(outline_color.r, outline_color.g, outline_color.b, 0.58))
		lbl.add_theme_constant_override("shadow_offset_x", 0)
		lbl.add_theme_constant_override("shadow_offset_y", 2)
		lbl.add_theme_constant_override("shadow_outline_size", 2)


static func apply_progress_style(bar: ProgressBar, fill_color: Color = EMERALD) -> void:
	var bg_sb := StyleBoxFlat.new()
	bg_sb.bg_color = Color(0.04, 0.14, 0.36, 0.92)
	bg_sb.border_color = Color(0.55, 0.80, 1.0, 0.78)
	bg_sb.set_border_width_all(2)
	bg_sb.set_corner_radius_all(12)

	var fg_sb := StyleBoxFlat.new()
	fg_sb.bg_color = fill_color
	fg_sb.border_color = fill_color.lightened(0.28)
	fg_sb.set_border_width_all(1)
	fg_sb.set_corner_radius_all(10)

	bar.add_theme_stylebox_override("background", bg_sb)
	bar.add_theme_stylebox_override("fill", fg_sb)


static func make_notif_badge(text: String = "!", bg_col: Color = RUBY) -> PanelContainer:
	var badge := PanelContainer.new()
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.custom_minimum_size = Vector2(36.0, 36.0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.border_color = Color.WHITE
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(18)
	sb.content_margin_left = 4
	sb.content_margin_right = 4
	sb.content_margin_top = 0
	sb.content_margin_bottom = 2
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.38)
	sb.shadow_size = 4
	sb.shadow_offset = Vector2(0.0, 2.0)
	sb.anti_aliasing = true
	badge.add_theme_stylebox_override("panel", sb)

	var lbl := Label.new()
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.text = text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 20)
	lbl.add_theme_color_override("font_color", TEXT_WHITE)
	lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.42))
	lbl.add_theme_constant_override("shadow_offset_y", 1)
	lbl.add_theme_constant_override("outline_size", 0)
	var f: Font = get_numeric_font(700)
	if f != null:
		lbl.add_theme_font_override("font", f)
	badge.add_child(lbl)
	return badge


static func format_int(val: int) -> String:
	var neg: bool = val < 0
	var s: String = str(absi(val))
	var out: String = ""
	var count: int = 0
	for i in range(s.length() - 1, -1, -1):
		if count > 0 and count % 3 == 0:
			out = "," + out
		out = s[i] + out
		count += 1
	return ("-" + out) if neg else out


static func build_app_theme(is_ar: bool = true) -> Theme:
	var th := Theme.new()
	var f: Font = get_font("ar" if is_ar else "en", 600)
	if f != null:
		th.default_font = f
	th.default_font_size = 20
	return th


static func apply_rtl_layout(root: Control, rtl: bool) -> void:
	if root == null:
		return
	root.layout_direction = Control.LAYOUT_DIRECTION_RTL if rtl else Control.LAYOUT_DIRECTION_LTR
