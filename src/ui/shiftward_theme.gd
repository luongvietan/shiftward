class_name ShiftwardTheme
extends RefCounted
## Centralized Godot 4 Theme builder for SHIFTWARD v0.4.
## Uses bundled Be Vietnam Pro TTF fonts for full crisp Vietnamese + English rendering on Desktop & WebGL2!

const COL_VOID := Color("#07090F")
const COL_SURFACE := Color("#101420")
const COL_SURFACE_ELEV := Color("#192033")
const COL_BRASS := Color("#C89B3C")
const COL_BRASS_DIM := Color("#4E4128")
const COL_AMBER := Color("#FF9E2C")
const COL_AMBER_LIGHT := Color("#FFF2C2")
const COL_TEAL := Color("#3CE8D4")
const COL_DANGER := Color("#D63448")
const COL_SLATE_BORDER := Color("#2B354D")
const COL_TEXT := Color("#EFE6D5")
const COL_MUTED := Color("#9AA4B8")
const COL_AETHER := Color("#9D4EDD")
const COL_CORRODE := Color("#7AE582")
const COL_GOLD_BRIGHT := Color("#E8C97A")
const COL_BRASS_BEVEL := Color("#9E7834")
const COL_BRONZE_DEEP := Color("#5C4622")
const COL_OBSIDIAN_INK := Color("#0B0D14")
const COL_OBSIDIAN_BAR := Color(0.032, 0.042, 0.072, 0.84) # Translucent Vespera obsidian cornice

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

	# 2. Button (sculpted carved obsidian & antique brass 9-slice)
	var btn_styles := make_cta_button_styles(Color("#151A24"), COL_BRASS_DIM, false, true)
	t.set_stylebox("normal", "Button", btn_styles["normal"])
	t.set_stylebox("hover", "Button", btn_styles["hover"])
	t.set_stylebox("pressed", "Button", btn_styles["pressed"])
	t.set_stylebox("focus", "Button", btn_styles["focus"])
	t.set_stylebox("disabled", "Button", btn_styles["disabled"])

	t.set_color("font_color", "Button", Color("#EFE6D5"))
	t.set_color("font_hover_color", "Button", COL_AMBER_LIGHT)
	t.set_color("font_focus_color", "Button", COL_GOLD_BRIGHT)
	t.set_color("font_pressed_color", "Button", COL_AMBER)
	t.set_color("font_disabled_color", "Button", Color("#666E7C"))
	t.set_font_size("font_size", "Button", 12)

	# 3. Label & RichTextLabel defaults
	t.set_color("font_color", "Label", COL_TEXT)
	t.set_color("default_color", "RichTextLabel", COL_TEXT)

	# 4. ProgressBar (obsidian recess + brushed antique-gold fill with bright top highlight)
	var pb_bg := StyleBoxFlat.new()
	pb_bg.bg_color = COL_VOID
	pb_bg.border_color = COL_BRONZE_DEEP
	pb_bg.set_border_width_all(1)
	pb_bg.set_corner_radius_all(3)
	var pb_fill := StyleBoxFlat.new()
	pb_fill.bg_color = COL_BRASS
	pb_fill.border_color = COL_GOLD_BRIGHT
	pb_fill.border_width_top = 1
	pb_fill.set_corner_radius_all(2)
	t.set_stylebox("background", "ProgressBar", pb_bg)
	t.set_stylebox("fill", "ProgressBar", pb_fill)

	return t


static func make_9slice(
	tex_key: String,
	pm_l: float, pm_t: float, pm_r: float, pm_b: float,
	pad_l: float, pad_t: float, pad_r: float, pad_b: float,
	tint: Color = Color.WHITE
) -> StyleBoxTexture:
	var tex := ArtRegistry.get_ui_tex(tex_key)
	if tex == null:
		return null
	var sb := StyleBoxTexture.new()
	sb.texture = tex
	sb.texture_margin_left = pm_l
	sb.texture_margin_top = pm_t
	sb.texture_margin_right = pm_r
	sb.texture_margin_bottom = pm_b
	sb.content_margin_left = pad_l
	sb.content_margin_top = pad_t
	sb.content_margin_right = pad_r
	sb.content_margin_bottom = pad_b
	sb.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	sb.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	sb.modulate_color = tint
	return sb


static func _panel_tint_for(bg: Color, border: Color) -> Color:
	var alpha := clampf(bg.a, 0.90, 1.0)
	if border == COL_DANGER or (bg.r > bg.g * 1.55 and bg.r > bg.b * 1.35 and bg.r > 0.10):
		return Color(1.06, 0.88, 0.88, alpha)
	if border == Color("#FFE28A") or border == COL_AMBER_LIGHT or (bg.r > 0.095 and bg.r > bg.b * 1.35 and bg.g > bg.b * 1.15):
		return Color(1.05, 1.00, 0.90, alpha)
	if border == COL_TEAL or border == Color("#34D399"):
		return Color(0.95, 1.01, 1.01, alpha)
	if border == COL_AETHER:
		return Color(0.98, 0.95, 1.03, alpha)
	if border == COL_BRASS or border == COL_GOLD_BRIGHT or border == COL_AMBER:
		return Color(1.02, 1.00, 0.96, alpha)
	if border == COL_SLATE_BORDER or border == COL_BRASS_DIM or border == Color("#242D3E") or border == Color("#2B364A") or border == Color("#253045"):
		return Color(0.96, 0.97, 1.00, alpha)
	return Color.WHITE.lerp(Color(maxf(0.76, border.r), maxf(0.76, border.g), maxf(0.76, border.b), 1.0), 0.18) * Color(1.0, 1.0, 1.0, alpha)


static func _is_gold_cta(bg: Color, use_ornate_gold: bool) -> bool:
	if use_ornate_gold:
		return true
	if bg == COL_AMBER or bg == Color("#D8A646") or bg == COL_BRASS or bg == COL_GOLD_BRIGHT:
		return true
	if bg.r >= 0.72 and bg.g >= 0.55 and bg.b <= 0.35 and (bg.r - bg.b) >= 0.45:
		return true
	return false


static func _button_obsidian_tint(bg: Color, border: Color) -> Color:
	if bg.r > bg.g * 1.35 and bg.r > bg.b * 1.25 and bg.r > 0.13:
		return Color(1.16, 0.90, 0.90, 1.0) # Subtle crimson-obsidian glaze
	if (bg.g > bg.r * 1.35 and bg.b > bg.r * 1.15 and bg.g > 0.16) or border == Color("#34D399"):
		return Color(0.92, 1.14, 1.10, 1.0) # Refined gilded jade-obsidian glaze
	if border == COL_AETHER or (bg.b > bg.g * 1.4 and bg.r > bg.g):
		return Color(1.04, 0.96, 1.10, 1.0) # Subtle royal amethyst-obsidian glaze
	if border == COL_BRASS or border == COL_GOLD_BRIGHT or border == COL_AMBER:
		return Color(1.04, 1.00, 0.94, 1.0) # Warm antique-brass glaze
	return Color(0.98, 0.98, 1.00, 1.0) # Pure carved obsidian-slate


static func make_obsidian_panel(
	bg: Color = COL_SURFACE,
	border: Color = COL_SLATE_BORDER,
	radius: int = 6,
	margin: int = 10,
	accent_top: bool = false,
	patch_margin: float = 34.0
) -> StyleBox:
	var pad_x := maxf(float(margin), 14.0)
	var pad_y := maxf(float(margin), 12.0)
	var tint := _panel_tint_for(bg, border)
	var tex_sb := make_9slice("panel_obsidian", patch_margin, patch_margin, patch_margin, patch_margin, pad_x, pad_y, pad_x, pad_y, tint)
	if tex_sb != null:
		return tex_sb
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	if accent_top:
		sb.border_width_top = 2
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.42)
	sb.shadow_size = 5
	sb.shadow_offset = Vector2(0, 3)
	return sb


static func make_floating_dock_style(pad_x: float = 12.0, pad_top: float = 4.0, pad_bottom: float = 6.0) -> StyleBoxEmpty:
	var sb := StyleBoxEmpty.new()
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_top
	sb.content_margin_bottom = pad_bottom
	return sb


static func make_gothic_cta_button_styles() -> Dictionary:
	# Burnished antique bronze-gold sculpted plaque with generous vertical padding so 2-line VI/EN text never clips finials!
	var n_tex := make_9slice("btn_gold_ornate", 46.0, 26.0, 46.0, 26.0, 20.0, 16.0, 20.0, 16.0, Color(0.86, 0.78, 0.64, 1.0))
	if n_tex != null:
		var h_tex := n_tex.duplicate() as StyleBoxTexture
		h_tex.modulate_color = Color(1.02, 0.94, 0.78, 1.0)
		var p_tex := n_tex.duplicate() as StyleBoxTexture
		p_tex.modulate_color = Color(0.70, 0.62, 0.50, 1.0)
		var f_tex := n_tex.duplicate() as StyleBoxTexture
		f_tex.modulate_color = Color(1.06, 0.96, 0.80, 1.0)
		var d_tex := make_9slice("btn_obsidian", 20.0, 12.0, 20.0, 12.0, 16.0, 12.0, 16.0, 12.0, Color(0.78, 0.80, 0.88, 0.90))
		if d_tex == null:
			d_tex = n_tex.duplicate() as StyleBoxTexture
			d_tex.modulate_color = Color(0.45, 0.45, 0.50, 0.86)
		return { "normal": n_tex, "hover": h_tex, "pressed": p_tex, "focus": f_tex, "disabled": d_tex }
	return make_cta_button_styles(COL_BRASS, COL_GOLD_BRIGHT, false)


static func make_architectural_bar_style(
	is_top: bool,
	pad_x: float = 10.0,
	pad_top: float = 4.0,
	pad_bottom: float = 4.0
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = COL_OBSIDIAN_BAR
	sb.border_color = COL_BRONZE_DEEP
	if is_top:
		sb.border_width_bottom = 2
	else:
		sb.border_width_top = 2
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_top
	sb.content_margin_bottom = pad_bottom
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.48)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0, 2 if is_top else -2)
	return sb


class _BrassTrimOverlay extends Control:
	var is_top: bool = true

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		focus_mode = Control.FOCUS_NONE

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w <= 8.0 or h <= 4.0:
			return
		var y_outer := h - 1.0 if is_top else 1.0
		var y_inner := h - 4.0 if is_top else 4.0
		# Deep bronze base shadow hairline
		draw_line(Vector2(0.0, y_outer), Vector2(w, y_outer), Color(COL_BRONZE_DEEP.r, COL_BRONZE_DEEP.g, COL_BRONZE_DEEP.b, 0.96), 1.5)
		# Main antique-brass architectural bevel line
		var y_mid := h - 2.0 if is_top else 2.0
		draw_line(Vector2(0.0, y_mid), Vector2(w, y_mid), Color(COL_BRASS_BEVEL.r, COL_BRASS_BEVEL.g, COL_BRASS_BEVEL.b, 0.94), 1.0)
		# Warm champagne-gold center filament highlight fading softly toward flanks
		var inset := minf(160.0, w * 0.14)
		draw_line(Vector2(inset, y_mid), Vector2(w - inset, y_mid), Color(COL_GOLD_BRIGHT.r, COL_GOLD_BRIGHT.g, COL_GOLD_BRIGHT.b, 0.58), 1.0)
		# Recessed inner bronze double hairline
		draw_line(Vector2(14.0, y_inner), Vector2(w - 14.0, y_inner), Color(COL_BRASS_BEVEL.r, COL_BRASS_BEVEL.g, COL_BRASS_BEVEL.b, 0.34), 1.0)
		# Subtle beveled brass corner ticks anchoring architectural bar ends
		var y_tick_end := y_inner + (-3.0 if is_top else 3.0)
		for tx in [10.0, w - 10.0]:
			draw_line(Vector2(tx, y_outer), Vector2(tx, y_tick_end), Color(COL_GOLD_BRIGHT.r, COL_GOLD_BRIGHT.g, COL_GOLD_BRIGHT.b, 0.42), 1.0)


static func attach_double_brass_trim(bar: Control, is_top: bool) -> Control:
	var trim := _BrassTrimOverlay.new()
	trim.name = "BrassBevelTrim"
	trim.is_top = is_top
	trim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	trim.z_index = 2
	bar.add_child(trim)
	return trim


static func make_obsidian_pill_panel(tint: Color = Color.WHITE, pad_x: float = 14.0, pad_y: float = 6.0) -> StyleBox:
	var tex_sb := make_9slice("btn_obsidian", 14.0, 10.0, 14.0, 10.0, pad_x, pad_y, pad_x, pad_y, tint)
	if tex_sb != null:
		return tex_sb
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#101520")
	sb.border_color = COL_BRASS
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb


static func make_modal_panel(pad: int = 18, tint: Color = Color.WHITE, patch_margin: float = 40.0) -> StyleBox:
	var pad_x := maxf(float(pad), 26.0)
	var pad_y := maxf(float(pad), 22.0)
	var tex_sb := make_9slice("panel_modal", patch_margin, patch_margin, patch_margin, patch_margin, pad_x, pad_y, pad_x, pad_y, tint)
	if tex_sb != null:
		return tex_sb
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#101520")
	sb.border_color = COL_BRASS
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
	sb.shadow_size = 10
	sb.shadow_offset = Vector2(0, 4)
	return sb


static func make_hud_button_styles(accent: Color = COL_SLATE_BORDER, is_tiny: bool = false) -> Dictionary:
	var pm_x := 10.0 if is_tiny else 16.0
	var pm_y := 9.0 if is_tiny else 10.0
	var pad_x := 3.0 if is_tiny else 6.0
	var tint := _button_obsidian_tint(Color("#151A24"), accent)
	var st := make_9slice("btn_obsidian", pm_x, pm_y, pm_x, pm_y, pad_x, 3.0, pad_x, 3.0, tint)
	if st != null:
		var hov := st.duplicate() as StyleBoxTexture
		hov.modulate_color = Color(minf(1.32, tint.r * 1.22), minf(1.28, tint.g * 1.16), minf(1.18, tint.b * 1.04), 1.0)
		var foc := st.duplicate() as StyleBoxTexture
		foc.modulate_color = Color(minf(1.36, tint.r * 1.28), minf(1.32, tint.g * 1.22), minf(1.18, tint.b * 1.06), 1.0)
		var prs := st.duplicate() as StyleBoxTexture
		prs.modulate_color = Color(tint.r * 0.76, tint.g * 0.76, tint.b * 0.80, 1.0)
		var dis := st.duplicate() as StyleBoxTexture
		dis.modulate_color = Color(0.55, 0.57, 0.62, 0.78)
		return { "normal": st, "hover": hov, "focus": foc, "pressed": prs, "disabled": dis }
	var fb := StyleBoxFlat.new()
	fb.bg_color = Color("#161E2C")
	fb.border_color = COL_BRASS_DIM
	fb.set_border_width_all(1)
	fb.border_width_bottom = 2
	fb.set_corner_radius_all(4)
	fb.content_margin_left = pad_x
	fb.content_margin_right = pad_x
	var hov_fb := fb.duplicate() as StyleBoxFlat
	hov_fb.bg_color = Color("#243148")
	hov_fb.border_color = COL_AMBER
	var foc_fb := fb.duplicate() as StyleBoxFlat
	foc_fb.border_color = COL_GOLD_BRIGHT
	foc_fb.set_border_width_all(2)
	var prs_fb := fb.duplicate() as StyleBoxFlat
	prs_fb.bg_color = Color("#101622")
	var dis_fb := fb.duplicate() as StyleBoxFlat
	dis_fb.bg_color = Color("#121720")
	dis_fb.border_color = Color("#2B3342")
	return { "normal": fb, "hover": hov_fb, "focus": foc_fb, "pressed": prs_fb, "disabled": dis_fb }


static func make_compact_metal_chip_styles(is_active_gold: bool = false) -> Dictionary:
	var n := StyleBoxFlat.new()
	n.set_border_width_all(1)
	n.set_corner_radius_all(3)
	n.content_margin_left = 5.0
	n.content_margin_right = 5.0
	n.content_margin_top = 3.0
	n.content_margin_bottom = 3.0
	n.shadow_size = 0
	n.shadow_offset = Vector2(0, 2)
	if is_active_gold:
		n.bg_color = Color("#D6A546")
		n.border_color = Color("#FFF0B8")
		n.shadow_color = Color("#805B1C")
		var h := n.duplicate() as StyleBoxFlat
		h.bg_color = Color("#E5B85A")
		h.border_color = Color("#FFF6D2")
		var p := n.duplicate() as StyleBoxFlat
		p.bg_color = Color("#B5862F")
		p.border_color = Color("#E8C97A")
		p.shadow_offset = Vector2(0, 1)
		var f := n.duplicate() as StyleBoxFlat
		f.bg_color = Color("#E5B85A")
		f.border_color = Color("#FFF8DC")
		var d := n.duplicate() as StyleBoxFlat
		d.bg_color = Color("#3D3422")
		d.border_color = Color("#6B5B3E")
		d.shadow_color = Color("#241F14")
		return { "normal": n, "hover": h, "pressed": p, "focus": f, "disabled": d }
	n.bg_color = Color("#101520")
	n.border_color = Color("#B88E38")
	n.shadow_color = Color("#6A4F20")
	var hi := n.duplicate() as StyleBoxFlat
	hi.bg_color = Color("#1A2232")
	hi.border_color = Color("#E8C97A")
	hi.shadow_color = Color("#805B1C")
	var pi := n.duplicate() as StyleBoxFlat
	pi.bg_color = Color("#0B0E15")
	pi.border_color = Color("#9E7834")
	pi.shadow_offset = Vector2(0, 1)
	var fi := n.duplicate() as StyleBoxFlat
	fi.bg_color = Color("#1A2232")
	fi.border_color = Color("#FFF0B8")
	var di := n.duplicate() as StyleBoxFlat
	di.bg_color = Color("#0D111A")
	di.border_color = Color("#463E2F")
	di.shadow_color = Color("#241F14")
	return { "normal": n, "hover": hi, "pressed": pi, "focus": fi, "disabled": di }


static func make_cta_button_styles(bg: Color, border: Color, use_ornate_gold: bool = false, compact_pm: bool = false) -> Dictionary:
	var is_gold := _is_gold_cta(bg, use_ornate_gold)
	var pad_x := 6.0 if compact_pm else 8.0
	var pad_y := 3.0 if compact_pm else 5.0

	if is_gold:
		var tex_key := "btn_gold_ornate" if use_ornate_gold else "btn_gold_primary"
		var pm_x := 16.0 if compact_pm else (48.0 if use_ornate_gold else 34.0)
		var pm_y := 10.0 if compact_pm else (18.0 if use_ornate_gold else 18.0)
		# Refined tarnished antique-gold tint (replaces harsh flat yellow-mustard shine when wide!)
		var n_tex := make_9slice(tex_key, pm_x, pm_y, pm_x, pm_y, pad_x, pad_y, pad_x, pad_y, Color(0.90, 0.84, 0.72, 1.0))
		if n_tex != null:
			n_tex.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
			var h_tex := n_tex.duplicate() as StyleBoxTexture
			h_tex.modulate_color = Color(1.04, 0.98, 0.86, 1.0)
			var p_tex := n_tex.duplicate() as StyleBoxTexture
			p_tex.modulate_color = Color(0.76, 0.70, 0.60, 1.0)
			var f_tex := n_tex.duplicate() as StyleBoxTexture
			f_tex.modulate_color = Color(1.08, 1.02, 0.88, 1.0)
			var d_pm_x := 14.0 if compact_pm else 24.0
			var d_pm_y := 10.0 if compact_pm else 14.0
			var d_tex := make_9slice("btn_obsidian", d_pm_x, d_pm_y, d_pm_x, d_pm_y, pad_x, pad_y, pad_x, pad_y, Color(0.55, 0.56, 0.62, 0.92))
			if d_tex == null:
				d_tex = n_tex.duplicate() as StyleBoxTexture
				d_tex.modulate_color = Color(0.50, 0.50, 0.54, 0.85)
			return { "normal": n_tex, "hover": h_tex, "pressed": p_tex, "focus": f_tex, "disabled": d_tex }
	else:
		var pm_x := 14.0 if compact_pm else 24.0
		var pm_y := 10.0 if compact_pm else 14.0
		var base_tint := _button_obsidian_tint(bg, border)
		var n_tex := make_9slice("btn_obsidian", pm_x, pm_y, pm_x, pm_y, pad_x, pad_y, pad_x, pad_y, base_tint)
		if n_tex != null:
			var h_tex := n_tex.duplicate() as StyleBoxTexture
			h_tex.modulate_color = Color(minf(1.32, base_tint.r * 1.22), minf(1.28, base_tint.g * 1.16), minf(1.18, base_tint.b * 1.04), 1.0)
			var p_tex := n_tex.duplicate() as StyleBoxTexture
			p_tex.modulate_color = Color(base_tint.r * 0.76, base_tint.g * 0.76, base_tint.b * 0.80, 1.0)
			var f_tex := n_tex.duplicate() as StyleBoxTexture
			f_tex.modulate_color = Color(minf(1.36, base_tint.r * 1.28), minf(1.32, base_tint.g * 1.22), minf(1.18, base_tint.b * 1.06), 1.0)
			var d_tex := n_tex.duplicate() as StyleBoxTexture
			d_tex.modulate_color = Color(0.55, 0.57, 0.62, 0.80)
			return { "normal": n_tex, "hover": h_tex, "pressed": p_tex, "focus": f_tex, "disabled": d_tex }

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
