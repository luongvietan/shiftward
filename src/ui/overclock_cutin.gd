class_name OverclockCutIn
extends Control
## 0.45s Holographic 3D Parallax Legend Cut-In Banner triggered on Faultline Overclock!
## Renders live relight_holo_card.gdshader POM + GGX portrait sweeping dramatically across the HUD
## without blocking player input (mouse_filter = IGNORE).

const RelightHoloShader = preload("res://src/shaders/relight_holo_card.gdshader")
const FrameFoilShader = preload("res://src/shaders/card_frame_foil.gdshader")
const TOTAL_DURATION: float = 0.52 # 0.08s slam-in + 0.32s full holo sweep + 0.12s dissolve

var _active: bool = false
var _age: float = 0.0
var reduce_flashing: bool = false
var _accent: Color = ShiftwardTheme.COL_AMBER
var _legend_name: String = ""
var _ult_name: String = ""
var _sub_line: String = ""
var _mult_text: String = "x3.0"

var _portrait: TextureRect
var _frame_overlay: TextureRect
var _popout_overlay: TextureRect
var _holo_mat: ShaderMaterial
var _frame_mat: ShaderMaterial
var _popout_mat: ShaderMaterial
var _font_bold: Font
var _font_reg: Font


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_font_bold = ShiftwardTheme.get_font_bold()
	_font_reg = ShiftwardTheme.get_font_regular()

	_portrait = TextureRect.new()
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_SCALE
	_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_holo_mat = ShaderMaterial.new()
	_holo_mat.shader = RelightHoloShader
	_portrait.material = _holo_mat
	add_child(_portrait)

	_frame_overlay = TextureRect.new()
	_frame_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame_overlay.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_frame_overlay.stretch_mode = TextureRect.STRETCH_SCALE
	_frame_overlay.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_frame_mat = ShaderMaterial.new()
	_frame_mat.shader = FrameFoilShader
	_frame_overlay.material = _frame_mat
	add_child(_frame_overlay)

	_popout_overlay = TextureRect.new()
	_popout_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_popout_overlay.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_popout_overlay.stretch_mode = TextureRect.STRETCH_SCALE
	_popout_overlay.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_popout_mat = ShaderMaterial.new()
	_popout_mat.shader = RelightHoloShader
	_popout_overlay.material = _popout_mat
	add_child(_popout_overlay)


func trigger_cutin(payload: Dictionary) -> void:
	var lid := String(payload.get("legend_id", "L06"))
	var tag := String(payload.get("tag", "AETHER"))
	var fin := clampi(int(payload.get("finish_tier", 3)), 2, 4)
	var mult := float(payload.get("multiplier", 3.0))
	var ult_id := String(payload.get("ult_id", "OVERCLOCK"))

	var loc_n := CardWidget._get_autoload("Loc")
	_accent = ShiftwardTheme.element_color(tag)
	_legend_name = String(payload.get("name", lid))
	_ult_name = String(loc_n.legend_ult_name(lid, ult_id)) if loc_n != null else ult_id.replace("_", " ")
	_sub_line = String(loc_n.t("cutin_sub")) if loc_n != null else "FAULTLINE OVERCLOCK ULTIMATE"
	_mult_text = String(loc_n.tf("call_overclock_mult", [mult])) if loc_n != null else ("OVERCLOCK ×%.1f!" % mult)

	var gb := ArtRegistry.get_legend_gbuffer(lid)
	if not gb.is_empty():
		_portrait.visible = true
		_portrait.texture = gb["albedo"] as Texture2D
		_holo_mat.set_shader_parameter("depth_tex", gb["depth"])
		_holo_mat.set_shader_parameter("normal_tex", gb["normal"])
		_holo_mat.set_shader_parameter("mask_tex", gb["mask"])
		_holo_mat.set_shader_parameter("finish_tier", fin)
		_holo_mat.set_shader_parameter("depth_amp", 0.068)
		_holo_mat.set_shader_parameter("normal_scale", 1.32)
		_holo_mat.set_shader_parameter("foil_strength", 0.96)
		_holo_mat.set_shader_parameter("aspect_ratio", CardWidget.CARD_ASPECT)
		_holo_mat.set_shader_parameter("corner_radius", 0.036)
		_holo_mat.set_shader_parameter("perspective_amt", 0.12)
		_holo_mat.set_shader_parameter("popout_only", 0.0)
		_holo_mat.set_shader_parameter("debug_mode", 0)
		_holo_mat.set_shader_parameter("rim_color", Vector3(_accent.r, _accent.g, _accent.b))
		var ftex := ArtRegistry.get_legend_frame(lid)
		var pztex := ArtRegistry.get_frame_break_zone()
		_frame_overlay.texture = ftex
		_frame_overlay.visible = (ftex != null)
		if _frame_mat != null:
			_frame_mat.set_shader_parameter("finish_tier", fin)
			_frame_mat.set_shader_parameter("foil_strength", 0.96)
			_frame_mat.set_shader_parameter("aspect_ratio", CardWidget.CARD_ASPECT)
			_frame_mat.set_shader_parameter("perspective_amt", 0.12)
			_frame_mat.set_shader_parameter("rim_color", Vector3(_accent.r, _accent.g, _accent.b))
		_popout_overlay.texture = gb["albedo"] as Texture2D
		_popout_overlay.visible = (ftex != null and pztex != null)
		if _popout_mat != null:
			_popout_mat.set_shader_parameter("depth_tex", gb["depth"])
			_popout_mat.set_shader_parameter("normal_tex", gb["normal"])
			_popout_mat.set_shader_parameter("mask_tex", gb["mask"])
			_popout_mat.set_shader_parameter("popout_zone_tex", pztex)
			_popout_mat.set_shader_parameter("finish_tier", fin)
			_popout_mat.set_shader_parameter("depth_amp", 0.068)
			_popout_mat.set_shader_parameter("normal_scale", 1.32)
			_popout_mat.set_shader_parameter("foil_strength", 0.96)
			_popout_mat.set_shader_parameter("aspect_ratio", CardWidget.CARD_ASPECT)
			_popout_mat.set_shader_parameter("corner_radius", 0.036)
			_popout_mat.set_shader_parameter("perspective_amt", 0.12)
			_popout_mat.set_shader_parameter("popout_only", 1.0)
			_popout_mat.set_shader_parameter("debug_mode", 0)
			_popout_mat.set_shader_parameter("rim_color", Vector3(_accent.r, _accent.g, _accent.b))
	else:
		_portrait.visible = false
		_frame_overlay.visible = false
		_popout_overlay.visible = false

	_active = true
	_age = 0.0
	visible = true
	_update_layout_and_shader()


func _process(delta: float) -> void:
	if not _active:
		return
	_age += delta
	if _age >= TOTAL_DURATION:
		_active = false
		visible = false
		return
	_update_layout_and_shader()
	queue_redraw()


func _update_layout_and_shader() -> void:
	var vp := get_viewport_rect().size
	var t := clampf(_age / TOTAL_DURATION, 0.0, 1.0)
	var enter := clampf(_age / 0.09, 0.0, 1.0)
	var exit := clampf((TOTAL_DURATION - _age) / 0.11, 0.0, 1.0)
	var alpha := minf(enter, exit)
	modulate.a = alpha

	var band_y := vp.y * 0.24
	var band_h := 138.0
	var pw := 132.0
	var ph := 187.0
	var slide_x := lerpf(-180.0, vp.x * 0.5 - 270.0, 1.0 - pow(1.0 - enter, 3.0))
	_portrait.position = Vector2(slide_x, band_y + (band_h - ph) * 0.5)
	_portrait.size = Vector2(pw, ph)
	_frame_overlay.position = _portrait.position
	_frame_overlay.size = _portrait.size
	_popout_overlay.position = _portrait.position
	_popout_overlay.size = _portrait.size

	if _holo_mat != null:
		# Dramatic 3D POM + GGX specular sweep across all 3 layers (Art + Sculpted Frame + Break-Frame Pop-Out)!
		var tx := lerpf(-0.98, 0.98, t)
		var ty := sin(t * PI) * -0.38
		_holo_mat.set_shader_parameter("tilt", Vector2(tx, ty))
		_holo_mat.set_shader_parameter("light_pos_xy", Vector2(0.42 + tx * 0.60, -0.45 - ty * 0.50))
		_holo_mat.set_shader_parameter("wave_pos", t * 1.28)
		if _frame_mat != null:
			_frame_mat.set_shader_parameter("tilt", Vector2(tx, ty))
		if _popout_mat != null:
			_popout_mat.set_shader_parameter("tilt", Vector2(tx, ty))
			_popout_mat.set_shader_parameter("light_pos_xy", Vector2(0.42 + tx * 0.60, -0.45 - ty * 0.50))
			_popout_mat.set_shader_parameter("wave_pos", t * 1.28)


func _draw() -> void:
	if not _active:
		return
	var vp := get_viewport_rect().size
	var t := clampf(_age / TOTAL_DURATION, 0.0, 1.0)
	var enter := clampf(_age / 0.09, 0.0, 1.0)
	var ease_in := 1.0 - pow(1.0 - enter, 3.0)
	var band_y := vp.y * 0.24
	var band_h := 138.0
	var fx_gain := 0.55 if reduce_flashing else 1.0

	# Diagonal obsidian-and-accent slash ribbon across screen
	var pts := PackedVector2Array([
		Vector2(0.0, band_y + 12.0),
		Vector2(vp.x, band_y - 10.0),
		Vector2(vp.x, band_y + band_h - 12.0),
		Vector2(0.0, band_y + band_h + 10.0),
	])
	draw_colored_polygon(pts, Color(0.03, 0.05, 0.10, 0.92))

	# Dynamic multi-layer diagonal prism spotlight glow sweeping behind the 3-layer Holo card!
	if _portrait.visible:
		var pc := _portrait.position + _portrait.size * 0.5
		var sweep_off := lerpf(-42.0, 48.0, t)
		var spot_a := PackedVector2Array([
			Vector2(pc.x - 165.0 + sweep_off * 0.4, band_y + 12.0),
			Vector2(pc.x + 155.0 + sweep_off * 0.4, band_y + 2.0),
			Vector2(pc.x + 250.0 + sweep_off, band_y + band_h - 2.0),
			Vector2(pc.x - 75.0 + sweep_off, band_y + band_h + 8.0),
		])
		draw_colored_polygon(spot_a, Color(_accent.r, _accent.g, _accent.b, 0.16 * fx_gain))
		var spot_b := PackedVector2Array([
			Vector2(pc.x - 78.0 + sweep_off * 0.7, band_y + 8.0),
			Vector2(pc.x + 68.0 + sweep_off * 0.7, band_y + 4.0),
			Vector2(pc.x + 138.0 + sweep_off, band_y + band_h - 4.0),
			Vector2(pc.x - 18.0 + sweep_off, band_y + band_h + 4.0),
		])
		draw_colored_polygon(spot_b, Color(ShiftwardTheme.COL_AMBER_LIGHT.r, ShiftwardTheme.COL_AMBER_LIGHT.g, ShiftwardTheme.COL_AMBER_LIGHT.b, 0.14 * fx_gain))
		var spot_c := PackedVector2Array([
			Vector2(pc.x - 26.0 + sweep_off, band_y + 6.0),
			Vector2(pc.x + 24.0 + sweep_off, band_y + 4.0),
			Vector2(pc.x + 58.0 + sweep_off * 1.15, band_y + band_h - 4.0),
			Vector2(pc.x + 6.0 + sweep_off * 1.15, band_y + band_h + 2.0),
		])
		draw_colored_polygon(spot_c, Color(0.95, 0.98, 1.0, 0.12 * fx_gain))

	# 8 layered velocity-varied elemental slash streaks across the obsidian ribbon (non-strobing!)
	var streak_specs := [
		[0.14, 0.85, 290.0, 2.2, 0.42, 0],
		[0.24, 1.35, 340.0, 1.2, 0.28, 2],
		[0.35, 0.62, 220.0, 3.4, 0.20, 1],
		[0.49, 1.55, 310.0, 1.4, 0.30, 0],
		[0.60, 0.95, 260.0, 2.8, 0.22, 1],
		[0.72, 1.25, 360.0, 1.6, 0.34, 2],
		[0.82, 0.75, 240.0, 2.4, 0.30, 0],
		[0.90, 1.15, 290.0, 1.2, 0.26, 1],
	]
	for spec in streak_specs:
		var y_frac := float(spec[0])
		var spd := float(spec[1])
		var s_len := float(spec[2])
		var s_w := float(spec[3])
		var s_alpha := float(spec[4]) * fx_gain
		var c_kind := int(spec[5])
		var sx_base := fposmod(t * vp.x * spd + y_frac * vp.x * 1.3, vp.x + s_len * 1.4) - s_len * 0.7
		var sy_l := band_y + 10.0 + y_frac * (band_h - 14.0)
		var sy_r := sy_l - 8.0
		var scol := _accent if c_kind == 0 else (ShiftwardTheme.COL_AMBER_LIGHT if c_kind == 1 else Color("#F8FAFC"))
		draw_line(Vector2(sx_base, sy_l), Vector2(sx_base + s_len, sy_r), Color(scol.r, scol.g, scol.b, s_alpha), s_w, true)

	# Ribbon luminous outer accent rails
	draw_line(pts[0], pts[1], Color(_accent.r, _accent.g, _accent.b, 0.40 * fx_gain), 7.5)
	draw_line(pts[0], pts[1], _accent, 3.2)
	draw_line(pts[3], pts[2], Color(ShiftwardTheme.COL_AMBER_LIGHT.r, ShiftwardTheme.COL_AMBER_LIGHT.g, ShiftwardTheme.COL_AMBER_LIGHT.b, 0.36 * fx_gain), 6.5)
	draw_line(pts[3], pts[2], ShiftwardTheme.COL_AMBER_LIGHT, 2.6)

	# Luminous elemental aura halo + sleek angled corner accent brackets (zero boxy closed border!)
	if _portrait.visible:
		var pr := Rect2(_portrait.position, _portrait.size)
		draw_rect(pr.grow(11.0), Color(_accent.r, _accent.g, _accent.b, 0.14 * fx_gain), true)
		draw_rect(pr.grow(6.5), Color(ShiftwardTheme.COL_AMBER_LIGHT.r, ShiftwardTheme.COL_AMBER_LIGHT.g, ShiftwardTheme.COL_AMBER_LIGHT.b, 0.18 * fx_gain), true)
		draw_rect(pr.grow(2.5), Color(_accent.r, _accent.g, _accent.b, 0.34 * fx_gain), true)

		var bk := pr.grow(5.5)
		var arm := 20.0
		var brk_col := ShiftwardTheme.COL_AMBER_LIGHT
		var brk_sub := _accent
		# Top-Left bracket
		draw_polyline(PackedVector2Array([
			Vector2(bk.position.x, bk.position.y + arm),
			bk.position,
			Vector2(bk.position.x + arm, bk.position.y),
		]), brk_col, 2.8, true)
		# Top-Right bracket
		var tr := Vector2(bk.end.x, bk.position.y)
		draw_polyline(PackedVector2Array([
			Vector2(tr.x - arm, tr.y),
			tr,
			Vector2(tr.x, tr.y + arm),
		]), brk_sub, 2.8, true)
		# Bottom-Left bracket
		var bl := Vector2(bk.position.x, bk.end.y)
		draw_polyline(PackedVector2Array([
			Vector2(bl.x, bl.y - arm),
			bl,
			Vector2(bl.x + arm, bl.y),
		]), brk_sub, 2.8, true)
		# Bottom-Right bracket
		draw_polyline(PackedVector2Array([
			Vector2(bk.end.x - arm, bk.end.y),
			bk.end,
			Vector2(bk.end.x, bk.end.y - arm),
		]), brk_col, 2.8, true)

	# Crisp drop-shadowed typography sliding in from right
	var text_x := lerpf(vp.x * 0.5 + 120.0, vp.x * 0.5 - 120.0, ease_in)
	var shadow_col := Color(0.02, 0.03, 0.06, 0.88)
	var title_txt := _legend_name + "  •  " + _ult_name
	draw_string(_font_bold, Vector2(text_x + 1.5, band_y + 35.5), _sub_line, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, shadow_col)
	draw_string(_font_bold, Vector2(text_x, band_y + 34.0), _sub_line, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, _accent)
	draw_string(_font_bold, Vector2(text_x + 2.5, band_y + 78.5), title_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, shadow_col)
	draw_string(_font_bold, Vector2(text_x, band_y + 76.0), title_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color("#FFFFFF"))
	draw_string(_font_bold, Vector2(text_x + 2.0, band_y + 116.0), _mult_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, shadow_col)
	draw_string(_font_bold, Vector2(text_x, band_y + 114.0), _mult_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, ShiftwardTheme.COL_AMBER_LIGHT)
