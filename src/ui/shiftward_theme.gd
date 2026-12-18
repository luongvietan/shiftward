class_name ShiftwardTheme
extends RefCounted
## Centralized Godot 4 Theme builder for SHIFTWARD v0.4.
## Uses bundled Be Vietnam Pro TTF fonts for full crisp Vietnamese + English rendering on Desktop & WebGL2!

const COL_VOID := Color("#0A0D13")
const COL_SURFACE := Color("#121722")
const COL_SURFACE_ELEV := Color("#1A2232")
const COL_BRASS := Color("#C89B3C")
const COL_BRASS_DIM := Color("#4E4229")
const COL_AMBER := Color("#FF9E2C")
const COL_AMBER_LIGHT := Color("#FFF2C2")
const COL_TEAL := Color("#2EE6D6")
const COL_DANGER := Color("#E63946")
const COL_SLATE_BORDER := Color("#2F3B52")
const COL_TEXT := Color("#F1F5F9")
const COL_MUTED := Color("#94A3B8")
const COL_AETHER := Color("#9D4EDD")
const COL_CORRODE := Color("#7AE582")

const FONT_REGULAR_PATH := "res://assets/fonts/BeVietnamPro-Regular.ttf"
const FONT_BOLD_PATH := "res://assets/fonts/BeVietnamPro-Bold.ttf"

static var _font_reg: Font = null
static var _font_bold: Font = null


static func get_font_regular() -> Font:
	if _font_reg == null:
		if ResourceLoader.exists(FONT_REGULAR_PATH):
			_font_reg = load(FONT_REGULAR_PATH) as Font
		if _font_reg == null:
			_font_reg = ThemeDB.fallback_font
	return _font_reg


static func get_font_bold() -> Font:
	if _font_bold == null:
		if ResourceLoader.exists(FONT_BOLD_PATH):
			_font_bold = load(FONT_BOLD_PATH) as Font
		if _font_bold == null:
			_font_bold = get_font_regular()
	return _font_bold


static func element_color(tag: String) -> Color:
	match tag:
		"PYRO": return Color("#FF5A1F")
		"VOLT": return Color("#00F0FF")
		"CRYO": return Color("#6EC1FF")
		"KINETIC": return Color("#F4C430")
		"CORRODE": return Color("#7AE582")
		"AETHER": return Color("#9D4EDD")
	return COL_TEAL


static func build_theme() -> Theme:
	var t := Theme.new()
	var f_reg := get_font_regular()
	var f_bold := get_font_bold()
	t.default_font = f_reg
	t.default_font_size = 13

	# Bold font overrides for RichTextLabel [b] tags & Buttons!
	t.set_font("normal_font", "RichTextLabel", f_reg)
	t.set_font("bold_font", "RichTextLabel", f_bold)
	t.set_font("font", "Button", f_bold)
	t.set_font("font", "Label", f_reg)

	# 1. PanelContainer
	var panel_sb := make_obsidian_panel(COL_SURFACE, COL_SLATE_BORDER, 6, 10)
	t.set_stylebox("panel", "PanelContainer", panel_sb)

	# 2. Button
	var btn_normal := StyleBoxFlat.new()
	btn_normal.bg_color = Color("#182030")
	btn_normal.border_color = Color("#3A4863")
	btn_normal.set_border_width_all(1)
	btn_normal.border_width_bottom = 2
	btn_normal.set_corner_radius_all(5)
	btn_normal.set_content_margin_all(6)

	var btn_hover := btn_normal.duplicate()
	btn_hover.bg_color = Color("#243149")
	btn_hover.border_color = COL_AMBER

	var btn_pressed := btn_normal.duplicate()
	btn_pressed.bg_color = Color("#101622")
	btn_pressed.border_color = COL_AMBER_LIGHT

	var btn_focus := btn_normal.duplicate()
	btn_focus.bg_color = Color("#1A2D38")
	btn_focus.border_color = COL_TEAL
	btn_focus.set_border_width_all(2)

	var btn_disabled := btn_normal.duplicate()
	btn_disabled.bg_color = Color("#11151E")
	btn_disabled.border_color = Color("#212938")

	t.set_stylebox("normal", "Button", btn_normal)
	t.set_stylebox("hover", "Button", btn_hover)
	t.set_stylebox("pressed", "Button", btn_pressed)
	t.set_stylebox("focus", "Button", btn_focus)
	t.set_stylebox("disabled", "Button", btn_disabled)

	t.set_color("font_color", "Button", COL_TEXT)
	t.set_color("font_hover_color", "Button", COL_AMBER_LIGHT)
	t.set_color("font_focus_color", "Button", COL_TEAL)
	t.set_color("font_pressed_color", "Button", COL_AMBER)
	t.set_color("font_disabled_color", "Button", Color("#566378"))
	t.set_font_size("font_size", "Button", 12)

	# 3. Label & RichTextLabel defaults
	t.set_color("font_color", "Label", COL_TEXT)
	t.set_color("default_color", "RichTextLabel", COL_TEXT)

	# 4. ProgressBar
	var pb_bg := StyleBoxFlat.new()
	pb_bg.bg_color = Color("#0D1119")
	pb_bg.border_color = COL_SLATE_BORDER
	pb_bg.set_border_width_all(1)
	pb_bg.set_corner_radius_all(4)
	var pb_fill := StyleBoxFlat.new()
	pb_fill.bg_color = COL_AMBER
	pb_fill.set_corner_radius_all(3)
	t.set_stylebox("background", "ProgressBar", pb_bg)
	t.set_stylebox("fill", "ProgressBar", pb_fill)

	return t


static func make_obsidian_panel(bg: Color = COL_SURFACE, border: Color = COL_SLATE_BORDER, radius: int = 6, margin: int = 10, accent_top: bool = false) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	if accent_top:
		sb.border_width_top = 2
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(margin)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.42)
	sb.shadow_size = 5
	sb.shadow_offset = Vector2(0, 3)
	return sb


static func make_cta_button_styles(bg: Color, border: Color) -> Dictionary:
	var n := StyleBoxFlat.new()
	n.bg_color = bg
	n.border_color = border
	n.set_border_width_all(2)
	n.border_width_bottom = 3
	n.set_corner_radius_all(7)
	n.set_content_margin_all(8)
	n.shadow_color = Color(bg.r, bg.g, bg.b, 0.28)
	n.shadow_size = 8

	var h := n.duplicate()
	h.bg_color = bg.lightened(0.14)
	h.border_color = COL_AMBER_LIGHT

	var p := n.duplicate()
	p.bg_color = bg.darkened(0.12)

	var f := n.duplicate()
	f.border_color = COL_TEAL
	f.set_border_width_all(3)

	var d := n.duplicate()
	d.bg_color = Color("#18202D")
	d.border_color = Color("#2E3A4E")
	d.shadow_size = 0

	return { "normal": n, "hover": h, "pressed": p, "focus": f, "disabled": d }
