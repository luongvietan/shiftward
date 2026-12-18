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
	var enter := clampf(_age / 0.09, 0.0, 1.0)
	var ease_in := 1.0 - pow(1.0 - enter, 3.0)
	var band_y := vp.y * 0.24
	var band_h := 138.0

	# Diagonal obsidian-and-accent slash ribbon across screen
	var skew := 36.0
	var pts := PackedVector2Array([
		Vector2(0.0, band_y + 12.0),
		Vector2(vp.x, band_y - 10.0),
		Vector2(vp.x, band_y + band_h - 12.0),
		Vector2(0.0, band_y + band_h + 10.0),
	])
	draw_colored_polygon(pts, Color(0.04, 0.06, 0.11, 0.90))
	draw_line(pts[0], pts[1], _accent, 3.5)
	draw_line(pts[3], pts[2], ShiftwardTheme.COL_AMBER_LIGHT, 3.0)
	# Speed-lines
	var sx := lerpf(vp.x * 0.2, vp.x * 0.85, _age / TOTAL_DURATION)
	draw_line(Vector2(sx - 120.0, band_y + 28.0), Vector2(sx + 180.0, band_y + 22.0), Color(_accent.r, _accent.g, _accent.b, 0.35), 2.0)
	draw_line(Vector2(sx - 80.0, band_y + band_h - 24.0), Vector2(sx + 210.0, band_y + band_h - 30.0), Color(1.0, 0.92, 0.72, 0.32), 2.0)

	# Portrait frame gold border
	if _portrait.visible:
		var pr := Rect2(_portrait.position, _portrait.size)
		draw_rect(pr.grow(3.0), ShiftwardTheme.COL_AMBER_LIGHT, false, 3.0)
		draw_rect(pr.grow(5.5), _accent, false, 1.5)

	# Typography sliding in from right
	var text_x := lerpf(vp.x * 0.5 + 120.0, vp.x * 0.5 - 120.0, ease_in)
	draw_string(_font_bold, Vector2(text_x, band_y + 34.0), _sub_line, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, _accent)
	draw_string(_font_bold, Vector2(text_x, band_y + 76.0), _legend_name + "  •  " + _ult_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color("#FFFFFF"))
	draw_string(_font_bold, Vector2(text_x, band_y + 114.0), _mult_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, ShiftwardTheme.COL_AMBER_LIGHT)
