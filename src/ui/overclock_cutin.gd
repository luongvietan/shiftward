class_name OverclockCutIn
extends Control
## 0.45s Holographic 3D Parallax Legend Cut-In Banner triggered on Faultline Overclock.
## Renders live relight_holo_card.gdshader POM + GGX portrait sweeping across the HUD
## on a real-time wall clock without blocking player input (mouse_filter = IGNORE).

const RelightHoloShader = preload("res://src/shaders/relight_holo_card.gdshader")
const FrameFoilShader = preload("res://src/shaders/card_frame_foil.gdshader")
const AstralSwirlShader = preload("res://src/shaders/astral_swirl.gdshader")
const TOTAL_DURATION: float = 0.45
const ENTER_DURATION: float = 0.08
const EXIT_DURATION: float = 0.10
const SETTLE_DURATION: float = 0.16
const MAX_REAL_DT_SEC: float = 0.1
const STATIC_REDUCED_TILT: Vector2 = Vector2(0.18, -0.08)

const STREAK_SPECS: Array[Dictionary] = [
	{ "y_frac": 0.14, "speed": 0.85, "length": 290.0, "width": 2.2, "alpha": 0.42, "color_kind": 0 },
	{ "y_frac": 0.24, "speed": 1.35, "length": 340.0, "width": 1.2, "alpha": 0.28, "color_kind": 2 },
	{ "y_frac": 0.35, "speed": 0.62, "length": 220.0, "width": 3.4, "alpha": 0.20, "color_kind": 1 },
	{ "y_frac": 0.49, "speed": 1.55, "length": 310.0, "width": 1.4, "alpha": 0.30, "color_kind": 0 },
	{ "y_frac": 0.60, "speed": 0.95, "length": 260.0, "width": 2.8, "alpha": 0.22, "color_kind": 1 },
	{ "y_frac": 0.72, "speed": 1.25, "length": 360.0, "width": 1.6, "alpha": 0.34, "color_kind": 2 },
	{ "y_frac": 0.82, "speed": 0.75, "length": 240.0, "width": 2.4, "alpha": 0.30, "color_kind": 0 },
	{ "y_frac": 0.90, "speed": 1.15, "length": 290.0, "width": 1.2, "alpha": 0.26, "color_kind": 1 },
]

var _active: bool = false
var _age: float = 0.0
var _last_tick_usec: int = 0
var _flash_allowed: bool = true
var reduce_flashing: bool = false
var reduce_camera_motion: bool = false
var flash_gate: Callable = Callable()
var manual_clock: bool = false
var _accent: Color = ShiftwardTheme.COL_AMBER
var _legend_name: String = ""
var _ult_name: String = ""
var _sub_line: String = ""
var _mult_val: float = 3.0
var _mult_text: String = "x3.0"
var _bark_line: String = ""

var _swirl_ribbon: ColorRect
var _swirl_mat: ShaderMaterial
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

	# Selective Balatro-inspired Gothic Astral Swirl ribbon strictly inside Overclock Cut-In!
	_swirl_ribbon = ColorRect.new()
	_swirl_ribbon.name = "OverclockAstralSwirl"
	_swirl_ribbon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_swirl_ribbon.show_behind_parent = true
	_swirl_ribbon.color = Color(1.0, 1.0, 1.0, 0.96)
	_swirl_mat = ShaderMaterial.new()
	_swirl_mat.shader = AstralSwirlShader
	# Exact slope alignment: ribbon height = band_h + 22 = 160px, slant = 22px -> 22/160 = 0.1375
	_swirl_mat.set_shader_parameter("diagonal_skew", 0.1375)
	_swirl_ribbon.material = _swirl_mat
	add_child(_swirl_ribbon)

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


func _exit_tree() -> void:
	reset_cutin()


func reset_cutin() -> void:
	_active = false
	_age = 0.0
	_last_tick_usec = 0
	_flash_allowed = true
	_bark_line = ""
	visible = false
	modulate.a = 1.0
	if _portrait != null:
		_portrait.scale = Vector2.ONE
	if _frame_overlay != null:
		_frame_overlay.scale = Vector2.ONE
	if _popout_overlay != null:
		_popout_overlay.scale = Vector2.ONE


func get_active_exclusion_rects() -> Array[Rect2]:
	var rects: Array[Rect2] = []
	if not _active or not visible:
		return rects
	var vp := get_viewport_rect().size
	var band_y := vp.y * 0.24
	var band_h := 138.0
	rects.append(Rect2(0.0, band_y - 16.0, vp.x, band_h + 32.0))
	if _portrait != null and _portrait.visible:
		rects.append(Rect2(_portrait.position, _portrait.size).grow(12.0))
	return rects


func _apply_holo_params(
	mat: ShaderMaterial,
	gb: Dictionary,
	fin: int,
	popout_only: bool,
	pztex: Texture2D,
	foil_strength: float
) -> void:
	if mat == null:
		return
	mat.set_shader_parameter("depth_tex", gb["depth"])
	mat.set_shader_parameter("normal_tex", gb["normal"])
	mat.set_shader_parameter("mask_tex", gb["mask"])
	if popout_only and pztex != null:
		mat.set_shader_parameter("popout_zone_tex", pztex)
	mat.set_shader_parameter("finish_tier", fin)
	mat.set_shader_parameter("depth_amp", 0.068)
	mat.set_shader_parameter("normal_scale", 1.32)
	mat.set_shader_parameter("foil_strength", foil_strength)
	mat.set_shader_parameter("aspect_ratio", CardWidget.CARD_ASPECT)
	mat.set_shader_parameter("corner_radius", 0.036)
	mat.set_shader_parameter("perspective_amt", 0.12)
	mat.set_shader_parameter("popout_only", 1.0 if popout_only else 0.0)
	mat.set_shader_parameter("debug_mode", 0)
	mat.set_shader_parameter("rim_color", Vector3(_accent.r, _accent.g, _accent.b))


func trigger_cutin(payload: Dictionary, bark_line: String = "") -> void:
	var lid := String(payload.get("legend_id", "L06"))
	var tag := String(payload.get("tag", "AETHER"))
	var fin := clampi(int(payload.get("finish_tier", 3)), 2, 4)
	var mult := float(payload.get("multiplier", 3.0))
	var ult_id := String(payload.get("ult_id", "OVERCLOCK"))

	var loc_n := get_node_or_null("/root/Loc") if is_inside_tree() else null
	_accent = ShiftwardTheme.element_color(tag)
	_mult_val = mult
	_legend_name = String(payload.get("name", lid))
	_ult_name = String(loc_n.legend_ult_name(lid, ult_id)) if loc_n != null else ult_id.replace("_", " ")
	_sub_line = String(loc_n.t("cutin_sub")) if loc_n != null else "FAULTLINE OVERCLOCK ULTIMATE"
	_mult_text = String(loc_n.tf("call_overclock_mult", [mult])) if loc_n != null else ("OVERCLOCK ×%.1f" % mult)
	if mult >= 3.5 and not _mult_text.ends_with("!"):
		_mult_text += "!"
	var trimmed_bark := bark_line.strip_edges()
	if trimmed_bark != "":
		_bark_line = trimmed_bark if trimmed_bark.begins_with("“") else ("“%s”" % trimmed_bark)
	else:
		_bark_line = ""

	_flash_allowed = (not reduce_flashing) and (not flash_gate.is_valid() or bool(flash_gate.call()))
	var foil_str := 0.96 if _flash_allowed else 0.42

	var gb := ArtRegistry.get_legend_gbuffer(lid)
	if not gb.is_empty():
		_portrait.visible = true
		_portrait.texture = gb["albedo"] as Texture2D
		_apply_holo_params(_holo_mat, gb, fin, false, null, foil_str)
		var ftex := ArtRegistry.get_legend_frame(lid)
		var pztex := ArtRegistry.get_frame_break_zone()
		_frame_overlay.texture = ftex
		_frame_overlay.visible = (ftex != null)
		if _frame_mat != null:
			_frame_mat.set_shader_parameter("finish_tier", fin)
			_frame_mat.set_shader_parameter("foil_strength", foil_str)
			_frame_mat.set_shader_parameter("aspect_ratio", CardWidget.CARD_ASPECT)
			_frame_mat.set_shader_parameter("perspective_amt", 0.12)
			_frame_mat.set_shader_parameter("rim_color", Vector3(_accent.r, _accent.g, _accent.b))
		_popout_overlay.texture = gb["albedo"] as Texture2D
		_popout_overlay.visible = (ftex != null and pztex != null)
		_apply_holo_params(_popout_mat, gb, fin, true, pztex, foil_str)
	else:
		_portrait.visible = false
		_frame_overlay.visible = false
		_popout_overlay.visible = false

	_last_tick_usec = Time.get_ticks_usec()
	_age = 0.0
	_active = true
	visible = true
	_update_layout_and_shader()
	queue_redraw()


func update_cutin(dt: float) -> void:
	if not _active or not is_finite(dt):
		return
	_step_cutin(maxf(0.0, dt))


func _process(_delta: float) -> void:
	if not _active or manual_clock:
		return
	var now_usec := Time.get_ticks_usec()
	if _last_tick_usec == 0:
		_last_tick_usec = now_usec
	var real_dt := clampf(float(now_usec - _last_tick_usec) / 1_000_000.0, 0.0, MAX_REAL_DT_SEC)
	_last_tick_usec = now_usec
	_step_cutin(real_dt)


func _step_cutin(step_dt: float) -> void:
	_age += step_dt
	if _age >= TOTAL_DURATION:
		reset_cutin()
		return
	_update_layout_and_shader()
	queue_redraw()


func _ease_out_cubic(u: float) -> float:
	var x := clampf(u, 0.0, 1.0)
	return 1.0 - pow(1.0 - x, 3.0)


func _ease_in_out_cubic(u: float) -> float:
	var x := clampf(u, 0.0, 1.0)
	if x < 0.5:
		return 4.0 * x * x * x
	return 1.0 - pow(-2.0 * x + 2.0, 3.0) * 0.5


func _ease_out_back(u: float) -> float:
	const C1: float = 1.70158
	const C3: float = C1 + 1.0
	var x := clampf(u, 0.0, 1.0) - 1.0
	return 1.0 + C3 * x * x * x + C1 * x * x


func _update_layout_and_shader() -> void:
	var vp := get_viewport_rect().size
	var t := clampf(_age / TOTAL_DURATION, 0.0, 1.0)
	var enter_eased := _ease_out_cubic(_age / ENTER_DURATION)
	var exit_eased := _ease_in_out_cubic((TOTAL_DURATION - _age) / EXIT_DURATION)
	modulate.a = minf(enter_eased, exit_eased)

	var band_y := vp.y * 0.24
	var band_h := 138.0
	var slant := 22.0
	if _swirl_ribbon != null:
		# Exact bounding box matching pts[0..3]: top_y from band_y+12 -> band_y-10, bot_y from band_y+150 -> band_y+128
		_swirl_ribbon.position = Vector2(0.0, band_y - 10.0)
		_swirl_ribbon.size = Vector2(vp.x, band_h + slant)
		if _swirl_mat != null:
			_swirl_mat.set_shader_parameter("diagonal_skew", slant / maxf(1.0, band_h + slant))
			var swirl_accent := _accent.lerp(Color("#9D4EDD"), 0.45)
			var escalate := clampf((_mult_val - 2.0) * 0.35, 0.55, 1.15)
			_swirl_mat.set_shader_parameter("swirl_time", _age * 3.2)
			_swirl_mat.set_shader_parameter("swirl_intensity", escalate if (not reduce_flashing and _flash_allowed) else 0.35)
			_swirl_mat.set_shader_parameter("reduce_motion", 1.0 if (reduce_camera_motion or CardWidget.global_pom_quality == 0) else 0.0)
			_swirl_mat.set_shader_parameter("accent_color", Vector3(swirl_accent.r, swirl_accent.g, swirl_accent.b))
	var pw := 132.0
	var ph := 187.0
	var rest_x := vp.x * 0.5 - 270.0
	var slide_x := rest_x if reduce_camera_motion else lerpf(-180.0, rest_x, enter_eased)
	var pos := Vector2(slide_x, band_y + (band_h - ph) * 0.5)
	var pop_s := 1.0
	if not reduce_camera_motion and _age < SETTLE_DURATION:
		pop_s = lerpf(0.86, 1.0, _ease_out_back(_age / SETTLE_DURATION))

	var layer_size := Vector2(pw, ph)
	var layer_pivot := layer_size * 0.5
	var layer_scale := Vector2.ONE * pop_s
	for rect_node in [_portrait, _frame_overlay, _popout_overlay]:
		if rect_node != null:
			rect_node.position = pos
			rect_node.size = layer_size
			rect_node.pivot_offset = layer_pivot
			rect_node.scale = layer_scale

	if _holo_mat != null:
		var show_flash := _flash_allowed and not reduce_flashing
		var s_curve := smoothstep(0.0, 1.0, t)
		var tilt_v := STATIC_REDUCED_TILT if reduce_camera_motion else Vector2(lerpf(-0.98, 0.98, s_curve), sin(s_curve * PI) * -0.38)
		var light_v := Vector2(0.42 + tilt_v.x * 0.60, -0.45 - tilt_v.y * 0.50)
		var wave_v := (s_curve * 1.28) if (show_flash and not reduce_camera_motion) else -1.0
		var foil_str := 0.96 if show_flash else 0.42

		_holo_mat.set_shader_parameter("tilt", tilt_v)
		_holo_mat.set_shader_parameter("light_pos_xy", light_v)
		_holo_mat.set_shader_parameter("wave_pos", wave_v)
		_holo_mat.set_shader_parameter("foil_strength", foil_str)
		if _frame_mat != null:
			_frame_mat.set_shader_parameter("tilt", tilt_v)
			_frame_mat.set_shader_parameter("foil_strength", foil_str)
		if _popout_mat != null:
			_popout_mat.set_shader_parameter("tilt", tilt_v)
			_popout_mat.set_shader_parameter("light_pos_xy", light_v)
			_popout_mat.set_shader_parameter("wave_pos", wave_v)
			_popout_mat.set_shader_parameter("foil_strength", foil_str)


func _draw() -> void:
	if not _active:
		return
	var vp := get_viewport_rect().size
	var t := clampf(_age / TOTAL_DURATION, 0.0, 1.0)
	var enter_eased := _ease_out_cubic(_age / ENTER_DURATION)
	var band_y := vp.y * 0.24
	var band_h := 138.0
	var show_flash := _flash_allowed and not reduce_flashing

	# Deep obsidian-ink ceremonial slash backing (exact 0.0px match with AstralSwirl ribbon edges!)
	var pts := PackedVector2Array([
		Vector2(0.0, band_y + 12.0),
		Vector2(vp.x, band_y - 10.0),
		Vector2(vp.x, band_y + band_h - 10.0),
		Vector2(0.0, band_y + band_h + 12.0),
	])
	draw_colored_polygon(pts, Color(0.025, 0.028, 0.055, 0.38))

	if show_flash:
		# Multi-layer diagonal prism spotlight sweeping behind the portrait layers
		if _portrait.visible and not reduce_camera_motion:
			var pc := _portrait.position + _portrait.size * 0.5
			var sweep_off := lerpf(-42.0, 48.0, smoothstep(0.0, 1.0, t))
			var spot_a := PackedVector2Array([
				Vector2(pc.x - 165.0 + sweep_off * 0.4, band_y + 12.0),
				Vector2(pc.x + 155.0 + sweep_off * 0.4, band_y + 2.0),
				Vector2(pc.x + 250.0 + sweep_off, band_y + band_h - 2.0),
				Vector2(pc.x - 75.0 + sweep_off, band_y + band_h + 8.0),
			])
			draw_colored_polygon(spot_a, Color(_accent.r, _accent.g, _accent.b, 0.14))
			var spot_b := PackedVector2Array([
				Vector2(pc.x - 78.0 + sweep_off * 0.7, band_y + 8.0),
				Vector2(pc.x + 68.0 + sweep_off * 0.7, band_y + 4.0),
				Vector2(pc.x + 138.0 + sweep_off, band_y + band_h - 4.0),
				Vector2(pc.x - 18.0 + sweep_off, band_y + band_h + 4.0),
			])
			draw_colored_polygon(spot_b, Color(ShiftwardTheme.COL_GOLD_BRIGHT.r, ShiftwardTheme.COL_GOLD_BRIGHT.g, ShiftwardTheme.COL_GOLD_BRIGHT.b, 0.15))
			var spot_c := PackedVector2Array([
				Vector2(pc.x - 26.0 + sweep_off, band_y + 6.0),
				Vector2(pc.x + 24.0 + sweep_off, band_y + 4.0),
				Vector2(pc.x + 58.0 + sweep_off * 1.15, band_y + band_h - 4.0),
				Vector2(pc.x + 6.0 + sweep_off * 1.15, band_y + band_h + 2.0),
			])
			draw_colored_polygon(spot_c, Color(0.98, 0.96, 0.90, 0.11))

		# Velocity-varied elemental slash streaks across the obsidian ribbon
		if not reduce_camera_motion:
			for spec in STREAK_SPECS:
				var y_frac := float(spec["y_frac"])
				var spd := float(spec["speed"])
				var s_len := float(spec["length"])
				var s_w := float(spec["width"])
				var s_alpha := float(spec["alpha"])
				var c_kind := int(spec["color_kind"])
				var sx_base := fposmod(t * vp.x * spd + y_frac * vp.x * 1.3, vp.x + s_len * 1.4) - s_len * 0.7
				var sy_l := band_y + 10.0 + y_frac * (band_h - 14.0)
				var sy_r := sy_l - 8.0
				var scol := _accent if c_kind == 0 else (ShiftwardTheme.COL_GOLD_BRIGHT if c_kind == 1 else Color("#F8F4E6"))
				draw_line(Vector2(sx_base, sy_l), Vector2(sx_base + s_len, sy_r), Color(scol.r, scol.g, scol.b, s_alpha), s_w, true)

	# Double brushed antique-gold ceremonial trim rails with subtle elemental edge glint
	if show_flash:
		draw_line(pts[0], pts[1], Color(ShiftwardTheme.COL_BRASS.r, ShiftwardTheme.COL_BRASS.g, ShiftwardTheme.COL_BRASS.b, 0.36), 8.0)
		draw_line(pts[3], pts[2], Color(ShiftwardTheme.COL_BRASS.r, ShiftwardTheme.COL_BRASS.g, ShiftwardTheme.COL_BRASS.b, 0.36), 8.0)
		draw_line(pts[0] + Vector2(0.0, -2.0), pts[1] + Vector2(0.0, -2.0), Color(_accent.r, _accent.g, _accent.b, 0.32), 3.0)
		draw_line(pts[3] + Vector2(0.0, 2.0), pts[2] + Vector2(0.0, 2.0), Color(_accent.r, _accent.g, _accent.b, 0.28), 3.0)
	draw_line(pts[0], pts[1], ShiftwardTheme.COL_BRASS, 3.0)
	draw_line(pts[3], pts[2], ShiftwardTheme.COL_BRASS, 3.0)
	draw_line(pts[0] + Vector2(0.0, 5.0), pts[1] + Vector2(0.0, 5.0), ShiftwardTheme.COL_GOLD_BRIGHT, 1.3)
	draw_line(pts[3] + Vector2(0.0, -5.0), pts[2] + Vector2(0.0, -5.0), ShiftwardTheme.COL_GOLD_BRIGHT, 1.3)
	var glint_alpha := 0.58 if show_flash else 0.32
	draw_line(pts[0] + Vector2(0.0, -1.5), pts[1] + Vector2(0.0, -1.5), Color(_accent.r, _accent.g, _accent.b, glint_alpha), 1.2)
	draw_line(pts[3] + Vector2(0.0, 1.5), pts[2] + Vector2(0.0, 1.5), Color(_accent.r, _accent.g, _accent.b, glint_alpha * 0.85), 1.2)

	# Refined rounded portrait aura & antique-brass corner brackets (zero boxy draw_rect glow blocks!)
	if _portrait.visible:
		var p_size := _portrait.size * _portrait.scale
		var p_center := _portrait.position + _portrait.pivot_offset
		var pr := Rect2(p_center - p_size * 0.5, p_size)
		var halo_sb := StyleBoxFlat.new()
		halo_sb.set_corner_radius_all(12)
		halo_sb.bg_color = Color(0.03, 0.04, 0.07, 0.72)
		halo_sb.border_color = Color(ShiftwardTheme.COL_BRASS.r, ShiftwardTheme.COL_BRASS.g, ShiftwardTheme.COL_BRASS.b, 0.65 if show_flash else 0.38)
		halo_sb.set_border_width_all(2)
		halo_sb.shadow_color = Color(_accent.r, _accent.g, _accent.b, 0.32 if show_flash else 0.14)
		halo_sb.shadow_size = 12 if show_flash else 6
		draw_style_box(halo_sb, pr.grow(2.5))

		var bk := pr.grow(6.0)
		var arm := 20.0
		var brk_col := ShiftwardTheme.COL_GOLD_BRIGHT if show_flash else ShiftwardTheme.COL_BRASS
		var brk_sub := ShiftwardTheme.COL_BRASS.lerp(_accent, 0.35)
		draw_polyline(PackedVector2Array([
			Vector2(bk.position.x, bk.position.y + arm),
			bk.position,
			Vector2(bk.position.x + arm, bk.position.y),
		]), brk_col, 2.8, true)
		var tr := Vector2(bk.end.x, bk.position.y)
		draw_polyline(PackedVector2Array([
			Vector2(tr.x - arm, tr.y),
			tr,
			Vector2(tr.x, tr.y + arm),
		]), brk_sub, 2.8, true)
		var bl := Vector2(bk.position.x, bk.end.y)
		draw_polyline(PackedVector2Array([
			Vector2(bl.x, bl.y - arm),
			bl,
			Vector2(bl.x + arm, bl.y),
		]), brk_sub, 2.8, true)
		draw_polyline(PackedVector2Array([
			Vector2(bk.end.x - arm, bk.end.y),
			bk.end,
			Vector2(bk.end.x, bk.end.y - arm),
		]), brk_col, 2.8, true)

	# Drop-shadowed typography (centered when reduce_camera_motion is enabled)
	var text_rest_x := vp.x * 0.5 - 120.0
	var text_x := text_rest_x if reduce_camera_motion else lerpf(vp.x * 0.5 + 120.0, text_rest_x, enter_eased)
	var shadow_col := Color(0.02, 0.03, 0.06, 0.88)
	var title_txt := _legend_name + "  •  " + _ult_name
	var has_bark := _bark_line != ""
	var sub_y := band_y + (26.0 if has_bark else 34.0)
	var title_y := band_y + (61.0 if has_bark else 76.0)
	var mult_y := band_y + (91.0 if has_bark else 114.0)
	var title_sz := 25 if has_bark else 26
	var mult_boost := 4 if _mult_val >= 4.0 else (2 if _mult_val >= 3.5 else 0)
	var mult_sz := (20 if has_bark else 22) + mult_boost
	draw_string(_font_bold, Vector2(text_x + 1.5, sub_y + 1.5), _sub_line, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, shadow_col)
	draw_string(_font_bold, Vector2(text_x, sub_y), _sub_line, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, _accent)
	draw_string(_font_bold, Vector2(text_x + 2.5, title_y + 2.5), title_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, title_sz, shadow_col)
	draw_string(_font_bold, Vector2(text_x, title_y), title_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, title_sz, Color("#FFFFFF"))
	# Balatro-style escalating multiplier glow halo (clamped cleanly under reduce_flashing!)
	if show_flash and _mult_val >= 3.0:
		var m_glow := Color(0.76, 0.36, 1.0, 0.45) if _mult_val >= 3.5 else Color(1.0, 0.72, 0.22, 0.36)
		draw_string(_font_bold, Vector2(text_x - 1.5, mult_y), _mult_text, HORIZONTAL_ALIGNMENT_LEFT, -1, mult_sz, m_glow)
		draw_string(_font_bold, Vector2(text_x + 1.5, mult_y), _mult_text, HORIZONTAL_ALIGNMENT_LEFT, -1, mult_sz, m_glow)
	draw_string(_font_bold, Vector2(text_x + 2.0, mult_y + 2.0), _mult_text, HORIZONTAL_ALIGNMENT_LEFT, -1, mult_sz, shadow_col)
	var mult_col := Color("#FFF4C2") if _mult_val >= 3.5 else ShiftwardTheme.COL_AMBER_LIGHT
	draw_string(_font_bold, Vector2(text_x, mult_y), _mult_text, HORIZONTAL_ALIGNMENT_LEFT, -1, mult_sz, mult_col)
	if has_bark:
		var max_bark_w := maxf(240.0, vp.x - text_rest_x - 36.0)
		var b_fs := 13
		while b_fs > 10 and _font_reg.get_string_size(_bark_line, HORIZONTAL_ALIGNMENT_LEFT, -1, b_fs).x > max_bark_w:
			b_fs -= 1
		var bark_y := band_y + 114.5
		draw_string(_font_reg, Vector2(text_x + 1.2, bark_y + 1.2), _bark_line, HORIZONTAL_ALIGNMENT_LEFT, max_bark_w, b_fs, shadow_col)
		draw_string(_font_reg, Vector2(text_x, bark_y), _bark_line, HORIZONTAL_ALIGNMENT_LEFT, max_bark_w, b_fs, Color("#F5DF9A"))
