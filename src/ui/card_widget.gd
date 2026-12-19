class_name CardWidget
extends Control
## Collectible Full-Slab Holo 3D POM + GGX TCG Card Widget for SHIFTWARD — Legends of the Faultline.
## Powered by calibrated 4-Plane G-Buffers (512x727):
## - True 3D Parallax Occlusion Mapping (POM) + sRGB GGX Physical Relighting (`relight_holo_card.gdshader`)
## - All 5 Finish Tiers: 0=PBR, 1=SAR Etch, 2=Cosmos Holo, 3=SSR Prism 3D, 4=24K Brushed Gold Heirloom
## - Legend Cards (L01-L06) render the complete sculpted obsidian-and-gold TCG card slab edge-to-edge
##   with rounded corners and dynamic gameplay chips only when modified in-run (SWIFT discount,
##   Tectonic Seal, Awaken Lv2/3, 24K Heirloom trophy ribbon, Shift-mode highlight).
## - Classic Spells / Slab Runes (C05-C10) keep their tactical Dual-Cast layout.

signal card_pressed(card_uid: int)
signal card_drag_started(card_uid: int)
signal card_hovered(card_uid: int, is_hovering: bool)

const RelightHoloShader = preload("res://src/shaders/relight_holo_card.gdshader")
const FrameFoilShader = preload("res://src/shaders/card_frame_foil.gdshader")
const LegacyFoilShader = preload("res://src/shaders/card_tilt3d.gdshader")

# Exact physical TCG card slab ratio matching calibrated 512x727 (0.7045) G-Buffers!
const CARD_W: float = 134.0
const CARD_H: float = 190.0
const CARD_ASPECT: float = 512.0 / 727.0

const COL_BG := Color("#0F141E")
const COL_BRASS := Color("#D8A646")
const COL_GOLD_24K := Color("#FFE28A")
const COL_AMBER := Color("#FF9E2C")
const COL_TEAL := Color("#2EE6D6")
const COL_TEXT := Color("#F8FAFC")
const COL_MUTED := Color("#94A3B8")

static var global_pom_quality: int = 2

var card_uid: int = -1
var card_id: String = ""
var card_def: Dictionary = {}
var legend_def: Dictionary = {}
var card_inst: Dictionary = {}
var finish_tier: int = 0
var seal_id: String = ""
var serial_tag: String = ""
var awaken_lv: int = 1
var battle_mark: String = ""

var playable_build: bool = true
var playable_shift: bool = true
var is_selected: bool = false
var is_hovered: bool = false
var shift_morph: float = 0.0 # 0 = Deploy/Cast, 1 = Shift
var tutorial_pulse: bool = false
var showcase_mode: bool = false # Large Collector Inspector / Booster / Title mode
var show_card_back: bool = false
var booster_pack_mode: bool = false # Renders Nano Banana 3 crimped luxury booster foil pouch while sealed!
var reveal_wave: float = -1.0 # 0..1 scanline awakening sweep
var debug_mode: int = 0 # 0=Final 3D Holo, 1=2D|3D Compare Split, 2=Clay Sculpt Proof
var custom_light_offset: Vector2 = Vector2.ZERO
var reduce_camera_motion: bool = false
var reduce_flashing: bool = false
var reject_jiggle_x: float = 0.0

var _font_reg: Font
var _font_bold: Font
var _time: float = 0.0
var _pointer_down: bool = false
var _press_pos: Vector2 = Vector2.ZERO
var _drag_triggered: bool = false
var _hover_tilt: Vector2 = Vector2.ZERO
var _pop_scale_mult: float = 1.0
var _pop_tween: Tween = null
var _reject_tween: Tween = null

var _art_view: TextureRect
var _frame_view: TextureRect
var _popout_view: TextureRect
var _holo_mat: ShaderMaterial
var _frame_mat: ShaderMaterial
var _popout_mat: ShaderMaterial
var _using_holo_gbuffer: bool = false
var _fallback_foil: ColorRect
var _fallback_mat: ShaderMaterial
var _hud_overlay: _CardOverlayDraw
var _sb_shadow: StyleBoxFlat
var _sb_border: StyleBoxFlat
var _sb_dim: StyleBoxFlat
var _sb_back: StyleBoxFlat
var _sb_top_plaque: StyleBoxFlat
var _sb_micro_plaque: StyleBoxFlat
var _sb_top_plaque_cr: int = -1
var _sb_micro_plaque_cr: int = -1
var _last_hud_sig: String = ""
var _last_shader_static_sig: String = ""


class _CardOverlayDraw extends Control:
	var owner_card: CardWidget

	func _draw() -> void:
		if owner_card != null:
			owner_card._draw_card_frame_and_hud(self)


func _ready() -> void:
	_font_reg = ShiftwardTheme.get_font_regular()
	_font_bold = ShiftwardTheme.get_font_bold()
	if custom_minimum_size == Vector2.ZERO:
		custom_minimum_size = Vector2(CARD_W, CARD_H)
		size = Vector2(CARD_W, CARD_H)
	pivot_offset = Vector2(size.x * 0.5, size.y * 0.85)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_entered.connect(_on_mouse_enter)
	mouse_exited.connect(_on_mouse_exit)

	# 1. Layer 1 (Bottom): Pure Frameless Character Art with 3D POM + GGX + 5-Tier Holo Shader!
	_art_view = TextureRect.new()
	_art_view.name = "HoloPortrait"
	_art_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art_view.stretch_mode = TextureRect.STRETCH_SCALE
	_art_view.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(_art_view)

	# 2. Layer 2 (Middle): Sculpted Nano Banana 3 Frame + 4x Code-Gen Text with Synchronized 3D Tilt & Gold Filigree Sparkle!
	_frame_view = TextureRect.new()
	_frame_view.name = "StaticCardFrame"
	_frame_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_frame_view.stretch_mode = TextureRect.STRETCH_SCALE
	_frame_view.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_frame_mat = ShaderMaterial.new()
	_frame_mat.shader = FrameFoilShader
	_frame_view.material = _frame_mat
	_frame_view.visible = false
	add_child(_frame_view)

	# 3. Layer 3 (Top Pop-Out): 3D Frame-Break Character Limbs/Weapons/Dragons + Live Cast Shadow onto Gold Frame!
	_popout_view = TextureRect.new()
	_popout_view.name = "HoloPopOut"
	_popout_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_popout_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_popout_view.stretch_mode = TextureRect.STRETCH_SCALE
	_popout_view.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_popout_view.visible = false
	add_child(_popout_view)

	# 4. Fallback foil sheen for classic Spells/Runes (C05..C10)
	_fallback_foil = ColorRect.new()
	_fallback_foil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fallback_foil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fallback_foil.color = Color(1.0, 1.0, 1.0, 0.0)
	_fallback_mat = ShaderMaterial.new()
	_fallback_mat.shader = LegacyFoilShader
	_fallback_foil.material = _fallback_mat
	add_child(_fallback_foil)

	# 5. Dynamic State Overlays (Tectonic Seal / Awaken Lv / Shift-Morph / Spell Layout)
	_hud_overlay = _CardOverlayDraw.new()
	_hud_overlay.owner_card = self
	_hud_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hud_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hud_overlay)

	_layout_art_rect()
	resized.connect(_layout_art_rect)
	if not card_def.is_empty():
		_bind_art_material()
		_layout_art_rect()
		queue_redraw()
		if _hud_overlay != null:
			_hud_overlay.queue_redraw()


func _exit_tree() -> void:
	if _reject_tween != null and _reject_tween.is_valid():
		_reject_tween.kill()
	_reject_tween = null
	reject_jiggle_x = 0.0
	if _pop_tween != null and _pop_tween.is_valid():
		_pop_tween.kill()
	_pop_tween = null
	_pop_scale_mult = 1.0


func get_pop_scale_mult() -> float:
	return _pop_scale_mult


func trigger_select_pop() -> void:
	if _pop_tween != null and _pop_tween.is_valid():
		_pop_tween.kill()
	_pop_tween = null
	if reduce_camera_motion or not is_inside_tree():
		_pop_scale_mult = 1.0
		return
	_pop_scale_mult = 1.10
	_pop_tween = create_tween()
	_pop_tween.set_ignore_time_scale(true)
	_pop_tween.tween_property(self, "_pop_scale_mult", 1.0, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func play_reject_jiggle() -> void:
	if _reject_tween != null and _reject_tween.is_valid():
		_reject_tween.kill()
	_reject_tween = null
	reject_jiggle_x = 0.0
	if not is_inside_tree():
		return
	_reject_tween = create_tween()
	_reject_tween.set_ignore_time_scale(true)
	_reject_tween.tween_property(self, "reject_jiggle_x", 8.0, 0.05)
	_reject_tween.tween_property(self, "reject_jiggle_x", -6.0, 0.06)
	_reject_tween.tween_property(self, "reject_jiggle_x", 4.0, 0.06)
	_reject_tween.tween_property(self, "reject_jiggle_x", 0.0, 0.05)


func _calc_card_scale() -> float:
	return clampf(size.x / 220.0, 0.45, 1.4)


func _layout_art_rect() -> void:
	if _art_view == null:
		return
	if _using_holo_gbuffer:
		# Layer 1: Frameless Holo character art; Layer 2: Crisp static frame stamped cleanly on top!
		_art_view.position = Vector2.ZERO
		_art_view.size = size
		_art_view.stretch_mode = TextureRect.STRETCH_SCALE
		var c_scale := _calc_card_scale()
		if _holo_mat != null:
			_holo_mat.set_shader_parameter("card_scale", c_scale)
		if _popout_mat != null:
			_popout_mat.set_shader_parameter("card_scale", c_scale)
		if _frame_view != null:
			_frame_view.position = Vector2.ZERO
			_frame_view.size = size
			_frame_view.stretch_mode = TextureRect.STRETCH_SCALE
		if _popout_view != null:
			_popout_view.position = Vector2.ZERO
			_popout_view.size = size
			_popout_view.stretch_mode = TextureRect.STRETCH_SCALE
	else:
		var pad := maxf(3.0, size.x * 0.025)
		var top_y := size.y * 0.165
		var art_h := size.y * 0.34
		_art_view.position = Vector2(pad + 3.0, top_y)
		_art_view.size = Vector2(maxf(10.0, size.x - (pad + 3.0) * 2.0), art_h)
		_art_view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED


static func _get_autoload(aname: String) -> Node:
	var ml := Engine.get_main_loop()
	if ml is SceneTree:
		return (ml as SceneTree).root.get_node_or_null(aname)
	return null


func setup(uid: int, def: Dictionary, inst: Dictionary = {}, ldef: Dictionary = {}) -> void:
	card_uid = uid
	card_id = String(def.get("id", ""))
	card_def = def
	card_inst = inst
	legend_def = ldef
	var dr := _get_autoload("DataRegistry")
	if legend_def.is_empty() and dr != null and dr.legends.has(card_id):
		legend_def = dr.legends[card_id]

	var is_legend := card_id.begins_with("L")
	var rar := String(legend_def.get("rarity", def.get("rarity", "R")))
	var def_fin := (3 if rar == "SSR" else (2 if rar == "SR" else 1)) if is_legend else 1
	var raw_fin := int(inst.get("finish_tier", def_fin))
	# Spells/Runes default to subtle SAR Etch (1) unless explicitly upgraded above 0
	finish_tier = raw_fin if (is_legend or raw_fin > 0) else 1
	seal_id = String(inst.get("seal_id", ""))
	serial_tag = String(inst.get("serial_tag", legend_def.get("serial", "RUNE")))
	awaken_lv = int(inst.get("awaken_lv", 1))
	battle_mark = String(inst.get("battle_mark", ""))

	_bind_art_material()
	_layout_art_rect()
	queue_redraw()
	if _hud_overlay != null:
		_hud_overlay.queue_redraw()


func set_finish_tier_live(tier: int) -> void:
	finish_tier = clampi(tier, 0, 4)
	if _holo_mat != null:
		_holo_mat.set_shader_parameter("finish_tier", finish_tier)
	if _frame_mat != null:
		_frame_mat.set_shader_parameter("finish_tier", finish_tier)
	if _popout_mat != null:
		_popout_mat.set_shader_parameter("finish_tier", finish_tier)
	if _hud_overlay != null:
		_hud_overlay.queue_redraw()


func set_debug_mode_live(mode: int) -> void:
	debug_mode = clampi(mode, 0, 2)
	if _holo_mat != null:
		_holo_mat.set_shader_parameter("debug_mode", debug_mode)
	if _popout_mat != null:
		_popout_mat.set_shader_parameter("debug_mode", debug_mode)


func _bind_art_material() -> void:
	if _art_view == null:
		return
	var gb := ArtRegistry.get_card_gbuffer(card_id)
	var is_legend := card_id.begins_with("L")
	if not gb.is_empty():
		_using_holo_gbuffer = true
		_art_view.texture = gb["albedo"] as Texture2D
		_art_view.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_art_view.stretch_mode = TextureRect.STRETCH_SCALE
		if _holo_mat == null:
			_holo_mat = ShaderMaterial.new()
			_holo_mat.shader = RelightHoloShader
		var ac := _accent_color()
		var c_scale := _calc_card_scale()
		_holo_mat.set_shader_parameter("depth_tex", gb["depth"])
		_holo_mat.set_shader_parameter("normal_tex", gb["normal"])
		_holo_mat.set_shader_parameter("mask_tex", gb["mask"])
		_holo_mat.set_shader_parameter("finish_tier", finish_tier)
		_holo_mat.set_shader_parameter("depth_amp", 0.064 if showcase_mode else 0.044)
		_holo_mat.set_shader_parameter("normal_scale", 1.30 if showcase_mode else 1.24)
		_holo_mat.set_shader_parameter("metallic", 0.88)
		_holo_mat.set_shader_parameter("rim_color", Vector3(ac.r, ac.g, ac.b))
		_holo_mat.set_shader_parameter("aspect_ratio", CARD_ASPECT)
		_holo_mat.set_shader_parameter("corner_radius", 0.036)
		_holo_mat.set_shader_parameter("perspective_amt", 0.18 if showcase_mode else 0.12)
		_holo_mat.set_shader_parameter("popout_only", 0.0)
		_holo_mat.set_shader_parameter("card_scale", c_scale)
		_holo_mat.set_shader_parameter("pom_quality", global_pom_quality)
		_holo_mat.set_shader_parameter("debug_mode", debug_mode)
		_holo_mat.set_shader_parameter("reveal_amount", 1.0)
		_art_view.material = _holo_mat
		var ftex := ArtRegistry.get_card_frame(card_id)
		var pztex := ArtRegistry.get_frame_break_zone() if is_legend else null
		if _frame_view != null:
			_frame_view.texture = ftex
			_frame_view.visible = (ftex != null) and not show_card_back
			if _frame_mat != null:
				_frame_mat.set_shader_parameter("rim_color", Vector3(ac.r, ac.g, ac.b))
				_frame_mat.set_shader_parameter("finish_tier", finish_tier)
				_frame_mat.set_shader_parameter("aspect_ratio", CARD_ASPECT)
				_frame_mat.set_shader_parameter("perspective_amt", 0.18 if showcase_mode else 0.12)
				var base_foil := (0.42 if showcase_mode else 0.28) if reduce_flashing else (0.88 if showcase_mode else 0.68)
				_frame_mat.set_shader_parameter("foil_strength", base_foil)
		if _popout_view != null:
			if is_legend and ftex != null and pztex != null:
				_popout_view.texture = gb["albedo"] as Texture2D
				_popout_view.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
				if _popout_mat == null:
					_popout_mat = ShaderMaterial.new()
					_popout_mat.shader = RelightHoloShader
				_popout_mat.set_shader_parameter("depth_tex", gb["depth"])
				_popout_mat.set_shader_parameter("normal_tex", gb["normal"])
				_popout_mat.set_shader_parameter("mask_tex", gb["mask"])
				_popout_mat.set_shader_parameter("popout_zone_tex", pztex)
				_popout_mat.set_shader_parameter("finish_tier", finish_tier)
				_popout_mat.set_shader_parameter("depth_amp", 0.064 if showcase_mode else 0.044)
				_popout_mat.set_shader_parameter("normal_scale", 1.30 if showcase_mode else 1.24)
				_popout_mat.set_shader_parameter("metallic", 0.88)
				_popout_mat.set_shader_parameter("rim_color", Vector3(ac.r, ac.g, ac.b))
				_popout_mat.set_shader_parameter("aspect_ratio", CARD_ASPECT)
				_popout_mat.set_shader_parameter("corner_radius", 0.036)
				_popout_mat.set_shader_parameter("perspective_amt", 0.18 if showcase_mode else 0.12)
				_popout_mat.set_shader_parameter("popout_only", 1.0)
				_popout_mat.set_shader_parameter("card_scale", c_scale)
				_popout_mat.set_shader_parameter("pom_quality", global_pom_quality)
				_popout_mat.set_shader_parameter("debug_mode", debug_mode)
				_popout_mat.set_shader_parameter("reveal_amount", 1.0)
				_popout_view.material = _popout_mat
				_popout_view.visible = not show_card_back
			else:
				_popout_view.visible = false
		_fallback_foil.visible = false
	else:
		_using_holo_gbuffer = false
		_art_view.material = null
		if _frame_view != null:
			_frame_view.visible = false
		if _popout_view != null:
			_popout_view.visible = false
		_art_view.texture = ArtRegistry.get_card_art(card_def)
		_art_view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_art_view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		_fallback_foil.visible = true


func apply_pom_quality() -> void:
	if _holo_mat != null:
		_holo_mat.set_shader_parameter("pom_quality", global_pom_quality)
	if _popout_mat != null:
		_popout_mat.set_shader_parameter("pom_quality", global_pom_quality)


func _process(delta: float) -> void:
	_time += delta
	if reduce_flashing:
		reveal_wave = -1.0
	elif reveal_wave >= 0.0:
		reveal_wave += delta * 1.45
		if reveal_wave > 1.38:
			reveal_wave = -1.0

	if is_hovered or showcase_mode:
		var lp := get_local_mouse_position()
		var inside := Rect2(Vector2.ZERO, size).has_point(lp)
		if inside:
			var target_t := Vector2(
				clampf((lp.x / maxf(1.0, size.x) - 0.5) * 2.0, -1.0, 1.0),
				clampf((lp.y / maxf(1.0, size.y) - 0.5) * 2.0, -1.0, 1.0)
			)
			_hover_tilt = _hover_tilt.lerp(target_t, 1.0 - exp(-14.0 * delta))
		elif showcase_mode:
			var auto_t := Vector2.ZERO if reduce_camera_motion else Vector2(sin(_time * 1.35) * 0.68, cos(_time * 0.95) * 0.42)
			_hover_tilt = _hover_tilt.lerp(auto_t, 1.0 - exp(-6.0 * delta))
		else:
			_hover_tilt = _hover_tilt.lerp(Vector2.ZERO, 1.0 - exp(-9.0 * delta))
	else:
		var idle_t := Vector2.ZERO
		if not reduce_camera_motion:
			var idle_amp := 0.34 if finish_tier >= 3 else (0.22 if finish_tier >= 1 else 0.10)
			idle_t = Vector2(
				sin(_time * 1.55 + float(card_uid) * 1.1) * idle_amp,
				cos(_time * 1.15 + float(card_uid)) * idle_amp * 0.65
			)
		_hover_tilt = _hover_tilt.lerp(idle_t, 1.0 - exp(-6.0 * delta))

	if _art_view != null:
		_art_view.visible = not show_card_back
	if _frame_view != null:
		_frame_view.visible = _using_holo_gbuffer and (_frame_view.texture != null) and not show_card_back
	if _popout_view != null:
		_popout_view.visible = _using_holo_gbuffer and card_id.begins_with("L") and (_frame_view != null and _frame_view.visible) and (_popout_mat != null)

	if _using_holo_gbuffer and _holo_mat != null:
		var tx := clampf(_hover_tilt.x + custom_light_offset.x, -1.25, 1.25)
		var ty := clampf(_hover_tilt.y + custom_light_offset.y, -1.25, 1.25)
		var tilt_v := Vector2(tx, ty)
		var light_v := Vector2(0.42 + tx * 0.55, -0.45 - ty * 0.55)
		_holo_mat.set_shader_parameter("tilt", tilt_v)
		_holo_mat.set_shader_parameter("light_pos_xy", light_v)
		if _frame_mat != null:
			_frame_mat.set_shader_parameter("tilt", tilt_v)
		if _popout_mat != null:
			_popout_mat.set_shader_parameter("tilt", tilt_v)
			_popout_mat.set_shader_parameter("light_pos_xy", light_v)

		var p_amt := 0.20 if (showcase_mode or is_hovered or is_selected) else 0.11
		var f_str := (0.42 if (is_hovered or is_selected or showcase_mode) else 0.28) if reduce_flashing else (0.90 if (is_hovered or is_selected or showcase_mode) else 0.65)
		var effective_wave := -1.0 if reduce_flashing else reveal_wave
		var d_amp := 0.064 if showcase_mode else 0.044
		var c_scale := _calc_card_scale()
		# Lossless WebGL2 optimization: when an un-hovered hand card has zero tilt, skip 14-step POM raymarch!
		var active_tilt := showcase_mode or is_hovered or is_selected or _hover_tilt.length() > 0.025 or shift_morph > 0.05
		var eff_pom := global_pom_quality if active_tilt else 0
		var static_sig := "%d|%.2f|%.3f|%.3f|%.3f|%.3f|%d|%d|%d" % [finish_tier, f_str, effective_wave, d_amp, p_amt, c_scale, debug_mode, int(reduce_flashing), eff_pom]
		if static_sig != _last_shader_static_sig:
			_last_shader_static_sig = static_sig
			_holo_mat.set_shader_parameter("finish_tier", finish_tier)
			_holo_mat.set_shader_parameter("foil_strength", f_str)
			_holo_mat.set_shader_parameter("wave_pos", effective_wave)
			_holo_mat.set_shader_parameter("depth_amp", d_amp)
			_holo_mat.set_shader_parameter("perspective_amt", p_amt)
			_holo_mat.set_shader_parameter("card_scale", c_scale)
			_holo_mat.set_shader_parameter("pom_quality", eff_pom)
			_holo_mat.set_shader_parameter("debug_mode", debug_mode)
			if _frame_mat != null:
				_frame_mat.set_shader_parameter("finish_tier", finish_tier)
				_frame_mat.set_shader_parameter("foil_strength", f_str)
				_frame_mat.set_shader_parameter("perspective_amt", p_amt)
			if _popout_mat != null:
				_popout_mat.set_shader_parameter("finish_tier", finish_tier)
				_popout_mat.set_shader_parameter("foil_strength", f_str)
				_popout_mat.set_shader_parameter("wave_pos", effective_wave)
				_popout_mat.set_shader_parameter("depth_amp", d_amp)
				_popout_mat.set_shader_parameter("perspective_amt", p_amt)
				_popout_mat.set_shader_parameter("card_scale", c_scale)
				_popout_mat.set_shader_parameter("pom_quality", eff_pom)
				_popout_mat.set_shader_parameter("debug_mode", debug_mode)
	elif _fallback_mat != null:
		_fallback_mat.set_shader_parameter("tilt_x", _hover_tilt.x)
		_fallback_mat.set_shader_parameter("tilt_y", _hover_tilt.y)
		_fallback_mat.set_shader_parameter("hover_amount", 1.0 if (is_hovered or is_selected) else 0.0)
		_fallback_mat.set_shader_parameter("shift_mode", shift_morph)

	if _hud_overlay != null:
		var loc_sig := _get_autoload("Loc")
		var loc_lang := String(loc_sig.lang) if loc_sig != null else ""
		var hud_sig := "%s|%d|%d|%d|%d|%d|%d|%d|%d|%d|%d|%d|%d|%s|%s|%s|%.2f|%.0f|%d" % [
			card_id, int(show_card_back), int(is_hovered), int(is_selected),
			int(playable_build), int(playable_shift), awaken_lv,
			finish_tier, int(showcase_mode), debug_mode,
			int(card_inst.get("bonus_atk", 0)), int(card_inst.get("bonus_def", 0)),
			int(tutorial_pulse), seal_id, battle_mark, loc_lang, shift_morph, size.x, int(reduce_flashing)
		]
		if (tutorial_pulse and not reduce_flashing) or hud_sig != _last_hud_sig:
			_last_hud_sig = hud_sig
			_hud_overlay.queue_redraw()


func _on_mouse_enter() -> void:
	is_hovered = true
	card_hovered.emit(card_uid, true)


func _on_mouse_exit() -> void:
	is_hovered = false
	card_hovered.emit(card_uid, false)


func _gui_input(event: InputEvent) -> void:
	if showcase_mode:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_pointer_down = true
			_drag_triggered = false
			_press_pos = event.global_position
			card_pressed.emit(card_uid)
			accept_event()
		else:
			_pointer_down = false
	elif event is InputEventMouseMotion and _pointer_down and not _drag_triggered:
		if event.global_position.distance_to(_press_pos) > 7.0:
			_drag_triggered = true
			card_drag_started.emit(card_uid)
			accept_event()


func _draw() -> void:
	var use_rounded_shadow := (_using_holo_gbuffer and not show_card_back) or (show_card_back and ArtRegistry.get_ui_tex("card_back") != null)
	if use_rounded_shadow:
		# Soft rounded physical card drop shadow behind sculpted collector slab (cached StyleBoxFlat)
		if _sb_shadow == null:
			_sb_shadow = StyleBoxFlat.new()
			_sb_shadow.bg_color = Color(0.01, 0.01, 0.03, 0.62)
			_sb_shadow.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
			_sb_shadow.shadow_offset = Vector2(2, 5)
		var cr := int(round(size.x * 0.052))
		_sb_shadow.corner_radius_top_left = cr
		_sb_shadow.corner_radius_top_right = cr
		_sb_shadow.corner_radius_bottom_left = cr
		_sb_shadow.corner_radius_bottom_right = cr
		_sb_shadow.shadow_size = int(round(maxf(4.0, size.x * 0.045)))
		draw_style_box(_sb_shadow, Rect2(Vector2.ZERO, size))
	else:
		draw_rect(Rect2(Vector2(4, 6), size), Color(0.01, 0.02, 0.04, 0.72))
		draw_rect(Rect2(Vector2.ZERO, size), COL_BG)


func _draw_rounded_border(c: CanvasItem, rect: Rect2, col: Color, width: float, radius: float) -> void:
	if _sb_border == null:
		_sb_border = StyleBoxFlat.new()
		_sb_border.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	_sb_border.border_color = col
	var bw := maxi(1, int(round(width)))
	_sb_border.border_width_left = bw
	_sb_border.border_width_right = bw
	_sb_border.border_width_top = bw
	_sb_border.border_width_bottom = bw
	var cr := maxi(2, int(round(radius)))
	_sb_border.corner_radius_top_left = cr
	_sb_border.corner_radius_top_right = cr
	_sb_border.corner_radius_bottom_left = cr
	_sb_border.corner_radius_bottom_right = cr
	c.draw_style_box(_sb_border, rect)


func _draw_star4(c: CanvasItem, ctr: Vector2, r_out: float, r_in: float, col: Color) -> void:
	var pts := PackedVector2Array([
		ctr + Vector2(0.0, -r_out),
		ctr + Vector2(r_in, -r_in),
		ctr + Vector2(r_out, 0.0),
		ctr + Vector2(r_in, r_in),
		ctr + Vector2(0.0, r_out),
		ctr + Vector2(-r_in, r_in),
		ctr + Vector2(-r_out, 0.0),
		ctr + Vector2(-r_in, -r_in),
	])
	c.draw_colored_polygon(pts, col)


static func should_show_micro_plaque(_cid_str: String, _loc_lang_str: String, card_width: float, dbg_mode: int = 0) -> bool:
	if card_width >= 220.0 or dbg_mode == 2:
		return false
	return true


static func get_vi_spell_nameplate_rect(card_size: Vector2) -> Rect2:
	# Measured interior of C05..C10 sculpted header bar: clears hex mana gem (x<=0.298),
	# covers baked EN title (0.325..0.734) & EN SPELL/RUNE tag (0.760..0.893), clears gold bevel (0.896).
	return Rect2(
		Vector2(card_size.x * 0.306, card_size.y * 0.084),
		Vector2(card_size.x * 0.584, card_size.y * 0.064)
	)


func _fit_font_size(font: Font, text: String, max_w: float, base_sz: int, min_sz: int = 6) -> int:
	var fs := maxi(min_sz, base_sz)
	while fs > min_sz and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > max_w:
		fs -= 1
	return fs


func _draw_card_frame_and_hud(c: CanvasItem) -> void:
	if card_def.is_empty():
		return
	var s := size
	var sc := s.x / CARD_W
	var accent := _accent_color()

	if show_card_back:
		_draw_card_back_face(c, s, sc, accent)
		return

	var mode_col := COL_AMBER.lerp(COL_TEAL, shift_morph)

	# ==========================================================================
	# FULL-SLAB COLLECTOR HOLO TCG CARD MODE (Legends L01..L06)
	# Card artwork already contains sculpted gold filigree border, Hex Cost Gem,
	# Title, Rarity Stamp, Element/Slot Pill, Stats, Shift Vector & Serial!
	# Render ONLY crisp state-driven dynamic chips when active in gameplay!
	# ==========================================================================
	if _using_holo_gbuffer:
		var corner_px := s.x * 0.052

		# 1. Interactive state glow rim (Hovered / Selected / Shift-Morph / Tutorial — Vespera antique-gold & violet-aqua discipline!)
		if is_selected or is_hovered or shift_morph > 0.12 or tutorial_pulse:
			var shift_vesp := Color("#9D4EDD").lerp(Color("#46C8DC"), 0.52)
			var rim_col := Color("#E8C97A").lerp(shift_vesp, shift_morph)
			if tutorial_pulse:
				rim_col = COL_AMBER if reduce_flashing else COL_AMBER.lerp(COL_GOLD_24K, 0.5 + 0.5 * sin(_time * 8.0))
			_draw_rounded_border(c, Rect2(Vector2(-1.5, -1.5), s + Vector2(3.0, 3.0)), Color(rim_col.r, rim_col.g, rim_col.b, 0.92), maxf(2.2, 2.4 * sc), corner_px + 1.5)
			_draw_rounded_border(c, Rect2(Vector2(-3.5, -3.5), s + Vector2(7.0, 7.0)), Color(rim_col.r, rim_col.g, rim_col.b, 0.26), maxf(1.4, 1.8 * sc), corner_px + 3.5)

		# 2. SWIFT Seal Cost Discount Gem Override (faceted emerald hex nested inside sculpted gold bezel!)
		if seal_id == "SWIFT":
			var base_cost := int(card_def.get("energy_cost", 1))
			var eff_cost := maxi(0, base_cost - 1)
			var gem_c := Vector2(s.x * 0.190, s.y * 0.136)
			var rx := s.x * 0.054
			var ry := s.y * 0.042
			var hex_pts := PackedVector2Array([
				gem_c + Vector2(0.0, -ry),
				gem_c + Vector2(rx * 0.92, -ry * 0.50),
				gem_c + Vector2(rx * 0.92, ry * 0.50),
				gem_c + Vector2(0.0, ry),
				gem_c + Vector2(-rx * 0.92, ry * 0.50),
				gem_c + Vector2(-rx * 0.92, -ry * 0.50),
			])
			c.draw_colored_polygon(hex_pts, Color("#0E9F6E"))
			var hi_pts := PackedVector2Array([
				gem_c + Vector2(0.0, -ry * 0.88),
				gem_c + Vector2(rx * 0.80, -ry * 0.42),
				gem_c + Vector2(0.0, 0.0),
				gem_c + Vector2(-rx * 0.80, -ry * 0.42),
			])
			c.draw_colored_polygon(hi_pts, Color("#34D399", 0.55))
			var ring_pts := PackedVector2Array(hex_pts)
			ring_pts.append(hex_pts[0])
			c.draw_polyline(ring_pts, Color("#A7F3D0", 0.92), maxf(1.0, 1.15 * sc), true)
			var f_c := maxi(10, int(round(11.5 * sc)))
			var csz := _font_bold.get_string_size(str(eff_cost), HORIZONTAL_ALIGNMENT_CENTER, -1, f_c)
			c.draw_string(_font_bold, gem_c + Vector2(-csz.x * 0.5, csz.y * 0.34), str(eff_cost), HORIZONTAL_ALIGNMENT_LEFT, -1, f_c, Color("#F8FFF8"))

		var loc_c := _get_autoload("Loc")
		var loc_lang := String(loc_c.lang) if loc_c != null else "EN"
		var is_legend_card := card_id.begins_with("L")

		# 3a. VI Spell/Rune Top Nameplate Scrim (replaces tiny baked EN header at hand/grid scale < 220px!)
		var show_vi_spell_top := (not is_legend_card) and loc_lang == "VI" and s.x < 220.0 and debug_mode != 2
		if show_vi_spell_top:
			var np_rect := get_vi_spell_nameplate_rect(s)
			if _sb_top_plaque == null:
				_sb_top_plaque = StyleBoxFlat.new()
				_sb_top_plaque.bg_color = Color(0.05, 0.07, 0.11, 0.96)
				_sb_top_plaque.border_color = Color("#9E7834")
				_sb_top_plaque.set_border_width_all(1)
			var cr_np := int(round(maxf(1.0, 2.0 * sc)))
			if _sb_top_plaque_cr != cr_np:
				_sb_top_plaque_cr = cr_np
				_sb_top_plaque.set_corner_radius_all(cr_np)
			c.draw_style_box(_sb_top_plaque, np_rect)
			var np_title := (String(loc_c.card_name(card_def)) if loc_c != null else String(card_def.get("name", card_id))).to_upper()
			var np_fs := _fit_font_size(_font_bold, np_title, np_rect.size.x - 5.0 * sc, int(round(7.6 * sc)), 5)
			var np_sz := _font_bold.get_string_size(np_title, HORIZONTAL_ALIGNMENT_LEFT, -1, np_fs)
			var np_pos := Vector2(np_rect.position.x + (np_rect.size.x - np_sz.x) * 0.5, np_rect.position.y + np_rect.size.y * 0.5 + np_fs * 0.34)
			c.draw_string(_font_bold, np_pos, np_title, HORIZONTAL_ALIGNMENT_LEFT, -1, np_fs, Color("#F5D98E"))
			# Cover baked EN sub-ribbon (e.g. "PYRO • SPELL") cleanly with localized VI element · type tag (fixes D10!)
			var sub_rect := Rect2(Vector2(s.x * 0.245, s.y * 0.156), Vector2(s.x * 0.320, s.y * 0.044))
			c.draw_style_box(_sb_top_plaque, sub_rect)
			var el_vi := String(loc_c.element_name(String(card_def.get("tag", "")))) if loc_c != null else String(card_def.get("tag", ""))
			var is_rune_s := String(card_def.get("category", "")) == "SLAB_RUNE"
			var sub_lbl := "%s · %s" % [el_vi, "ẤN" if is_rune_s else "PHÉP"]
			var sub_fs := _fit_font_size(_font_bold, sub_lbl, sub_rect.size.x - 4.0 * sc, int(round(6.0 * sc)), 5)
			var sub_sz := _font_bold.get_string_size(sub_lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, sub_fs)
			var sub_pos := Vector2(sub_rect.position.x + (sub_rect.size.x - sub_sz.x) * 0.5, sub_rect.position.y + sub_rect.size.y * 0.5 + sub_fs * 0.32)
			c.draw_string(_font_bold, sub_pos, sub_lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, sub_fs, Color("#E4D4AE"))

		# 3b. Obsidian-Gold Hand-Readability Micro-Plaque (strictly inside lower stat box y=0.726..0.900)
		# - Shown ONLY below 220px width so the 360° Collector Inspector (304px) reveals the pristine sculpted plate!
		# - Shown on ALL Spell/Rune cards (C05..C10) in BOTH VI & EN for instant hand-scale legibility.
		# - Shown on Legend cards (L01..L06) in VI mode so roles/stats read naturally in Vietnamese.
		var show_micro_plaque := should_show_micro_plaque(card_id, loc_lang, s.x, debug_mode)
		if show_micro_plaque:
			var px := s.x * 0.100
			var py := s.y * 0.726
			var pw := s.x * 0.800
			var ph := s.y * 0.174
			var p_rect := Rect2(Vector2(px, py), Vector2(pw, ph))
			var cr_p := int(round(maxf(2.0, 3.0 * sc)))
			if _sb_micro_plaque == null:
				_sb_micro_plaque = StyleBoxFlat.new()
				_sb_micro_plaque.bg_color = Color(0.05, 0.07, 0.11, 0.96)
				_sb_micro_plaque.border_color = Color("#9E7834")
				_sb_micro_plaque.set_border_width_all(1)
			if _sb_micro_plaque_cr != cr_p:
				_sb_micro_plaque_cr = cr_p
				_sb_micro_plaque.set_corner_radius_all(cr_p)
			c.draw_style_box(_sb_micro_plaque, p_rect)
			# Subtle antique-gold internal horizontal divider
			var div_y := py + ph * 0.51
			c.draw_line(Vector2(px + 5.0 * sc, div_y), Vector2(px + pw - 5.0 * sc, div_y), Color(0.62, 0.47, 0.20, 0.38), 1.0)

			var line1 := ""
			var line2 := ""
			if is_legend_card:
				var el_tag := String(legend_def.get("tag", card_def.get("tag", "")))
				var slot_raw := String(legend_def.get("deploy_slot", card_def.get("deploy_slot", "HIGH")))
				var el_disp := String(loc_c.element_name(el_tag)) if loc_c != null else el_tag
				var role_disp := String(loc_c.t("role_vanguard" if slot_raw == "PATH" else "role_high")) if loc_c != null else slot_raw
				line1 = "%s · %s" % [el_disp, role_disp]
				var atk_v := int(legend_def.get("atk", 0))
				var def_v := int(legend_def.get("def", 0))
				var blk_v := int(legend_def.get("block", 0))
				if blk_v > 0:
					line2 = String(loc_c.tf("card_stat_block_fmt", [atk_v, def_v, blk_v])) if loc_c != null else ("ATK %d · DEF %d · BLK %d" % [atk_v, def_v, blk_v])
				else:
					line2 = String(loc_c.tf("card_stat_fmt", [atk_v, def_v])) if loc_c != null else ("ATK %d · DEF %d" % [atk_v, def_v])
			elif show_vi_spell_top:
				var is_rune_c := String(card_def.get("category", "")) == "SLAB_RUNE"
				line1 = String(loc_c.t("insp_card_mode_rune" if is_rune_c else "insp_card_mode_spell")) if loc_c != null else ("ẤN Ô ĐÁ" if is_rune_c else "PHÉP THUẬT")
				line2 = String(loc_c.card_micro_effect(card_def)) if loc_c != null else String(card_def.get("build_desc", ""))
			else:
				line1 = (String(loc_c.card_name(card_def)) if loc_c != null else String(card_def.get("name", card_id))).to_upper()
				line2 = String(loc_c.card_micro_effect(card_def)) if loc_c != null else String(card_def.get("build_desc", ""))

			var avail_w := pw - 8.0 * sc
			var f1 := _fit_font_size(_font_bold, line1, avail_w, int(round(8.2 * sc)), 6)
			var f2 := _fit_font_size(_font_bold, line2, avail_w, int(round(7.4 * sc)), 6)
			var s1 := _font_bold.get_string_size(line1, HORIZONTAL_ALIGNMENT_LEFT, -1, f1)
			var s2 := _font_bold.get_string_size(line2, HORIZONTAL_ALIGNMENT_LEFT, -1, f2)
			var l1_pos := Vector2(px + (pw - s1.x) * 0.5, py + ph * 0.35 + f1 * 0.14)
			var l2_pos := Vector2(px + (pw - s2.x) * 0.5, py + ph * 0.80 + f2 * 0.14)
			c.draw_string(_font_bold, l1_pos, line1, HORIZONTAL_ALIGNMENT_LEFT, -1, f1, Color("#F5D98E"))
			c.draw_string(_font_bold, l2_pos, line2, HORIZONTAL_ALIGNMENT_LEFT, -1, f2, Color("#F2F5FA"))

		# 4. Dynamic In-Run Tectonic Seal Lapel Strip (refined rounded antique-brass badge tucked below rarity header)
		var lapel_y := s.y * 0.188
		var right_edge := s.x - 10.5 * sc
		var seal_h := 11.4 * sc
		if seal_id != "":
			var scol := _seal_color(seal_id)
			var seal_txt := String(loc_c.seal_short(seal_id)) if loc_c != null else seal_id
			var max_seal_w := s.x * 0.36
			var pad_x := 4.2 * sc
			var f_s := _fit_font_size(_font_bold, seal_txt, max_seal_w - pad_x * 2.0, int(round(6.8 * sc)), 5)
			var ssz := _font_bold.get_string_size(seal_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, f_s)
			var chip_w := minf(max_seal_w, ssz.x + pad_x * 2.0)
			var sp := Vector2(right_edge - chip_w, lapel_y)
			var sb_seal := StyleBoxFlat.new()
			sb_seal.bg_color = Color(0.06, 0.07, 0.11, 0.90)
			sb_seal.border_color = COL_BRASS.lerp(scol, 0.42)
			sb_seal.set_border_width_all(1)
			sb_seal.set_corner_radius_all(maxi(2, int(round(3.0 * sc))))
			c.draw_style_box(sb_seal, Rect2(sp, Vector2(chip_w, seal_h)))
			c.draw_string(_font_bold, sp + Vector2((chip_w - ssz.x) * 0.5, seal_h * 0.77), seal_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, f_s, scol.lerp(Color("#F6E7C1"), 0.30))

		# 5. Awaken Level Chip (ONLY when merged to Lv2 or Lv3 SSR; stacks cleanly under Seal lapel!)
		if awaken_lv >= 2:
			var lv_txt := "Lv%d" % awaken_lv
			var lv_col := COL_GOLD_24K if awaken_lv >= 3 else Color("#E0AAFF")
			var f_lv := maxi(6, int(round(7.4 * sc)))
			var lv_sz := _font_bold.get_string_size(lv_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, f_lv)
			var star_r := 3.0 * sc
			var lv_h := 11.8 * sc
			var lv_w := lv_sz.x + star_r * 2.0 + 9.0 * sc
			var lv_y := lapel_y + (seal_h + 2.2 * sc if seal_id != "" else 0.0)
			var lp := Vector2(right_edge - lv_w, lv_y)
			c.draw_rect(Rect2(lp, Vector2(lv_w, lv_h)), Color(0.06, 0.04, 0.12, 0.94))
			c.draw_rect(Rect2(lp, Vector2(lv_w, lv_h)), lv_col, false, 1.0)
			_draw_star4(c, lp + Vector2(3.5 * sc + star_r * 0.7, lv_h * 0.5), star_r, star_r * 0.38, lv_col)
			c.draw_string(_font_bold, lp + Vector2(star_r * 2.0 + 5.0 * sc, lv_h * 0.77), lv_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, f_lv, lv_col)

		# 6. Engraved 24K Heirloom Trophy Ribbon OR Stat Buff Pill (docked along bottom frame sill y=0.900..0.967!)
		var bonus_a := int(card_inst.get("bonus_atk", 0))
		var bonus_d := int(card_inst.get("bonus_def", 0))
		var sill_y := s.y * 0.900
		var sill_h := 12.6 * sc
		var sill_max_w := s.x * 0.84
		if battle_mark != "":
			var raw_bm := battle_mark.trim_prefix("* ")
			var bm_disp := String(loc_c.format_battle_mark(raw_bm)) if loc_c != null else raw_bm
			var star_r := 3.1 * sc
			var f_bm := _fit_font_size(_font_bold, bm_disp, sill_max_w - star_r * 2.0 - 12.0 * sc, int(round(7.2 * sc)), 5)
			var bmsz := _font_bold.get_string_size(bm_disp, HORIZONTAL_ALIGNMENT_LEFT, -1, f_bm)
			var bw_box := minf(sill_max_w, bmsz.x + star_r * 2.0 + 13.0 * sc)
			var bp := Vector2((s.x - bw_box) * 0.5, sill_y)
			c.draw_rect(Rect2(bp, Vector2(bw_box, sill_h)), Color(0.09, 0.07, 0.02, 0.96))
			c.draw_rect(Rect2(bp, Vector2(bw_box, sill_h)), COL_GOLD_24K, false, 1.0)
			_draw_star4(c, bp + Vector2(5.2 * sc + star_r * 0.5, sill_h * 0.5), star_r, star_r * 0.36, COL_GOLD_24K)
			c.draw_string(_font_bold, bp + Vector2(star_r * 2.0 + 8.0 * sc, sill_h * 0.76), bm_disp, HORIZONTAL_ALIGNMENT_LEFT, -1, f_bm, COL_GOLD_24K)
		elif bonus_a > 0 or bonus_d > 0:
			var b_txt := String(loc_c.tf("card_buff_pill_fmt", [bonus_a, bonus_d])) if loc_c != null else ("+%d ATK / +%d DEF" % [bonus_a, bonus_d])
			var f_bu := _fit_font_size(_font_bold, b_txt, sill_max_w - 10.0 * sc, int(round(6.8 * sc)), 5)
			var busz := _font_bold.get_string_size(b_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, f_bu)
			var bw_buf := minf(sill_max_w, busz.x + 10.0 * sc)
			var bp := Vector2((s.x - bw_buf) * 0.5, sill_y)
			c.draw_rect(Rect2(bp, Vector2(bw_buf, sill_h)), Color(0.04, 0.08, 0.12, 0.95))
			c.draw_rect(Rect2(bp, Vector2(bw_buf, sill_h)), Color("#9E7834").lerp(COL_TEAL, 0.55), false, 1.0)
			c.draw_string(_font_bold, bp + Vector2((bw_buf - busz.x) * 0.5, sill_h * 0.76), b_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, f_bu, Color("#A7F3EC"))

		# 7. Dual-Cast Shift Drag Mode Indicator (docked cleanly at lower plaque y=0.77 — NEVER slices character face!)
		if shift_morph > 0.25:
			var loc_n := _get_autoload("Loc")
			var sv := String(card_def.get("shift_vector", "ROW_SLIDE"))
			var sv_lbl := (String(loc_n.t("vec_pivot")) if sv == "PIVOT_2X2" else (String(loc_n.t("vec_any")) if sv == "ANY" else String(loc_n.t("vec_row")))) if loc_n != null else sv
			var sh_txt := "%s: %s" % [String(loc_n.t("mode_shift")) if loc_n != null else "SHIFT", sv_lbl]
			var f_sh := _fit_font_size(_font_bold, sh_txt, s.x - 36.0 * sc, int(round(8.8 * sc)), 7)
			var shsz := _font_bold.get_string_size(sh_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, f_sh)
			var bar_r := Rect2(Vector2(7.0 * sc, s.y * 0.775), Vector2(s.x - 14.0 * sc, 18.5 * sc))
			var sh_col := Color("#9D4EDD").lerp(Color("#46C8DC"), 0.52)
			var sb_sh := StyleBoxFlat.new()
			sb_sh.bg_color = Color(0.05, 0.06, 0.11, 0.94 * shift_morph)
			sb_sh.border_color = Color("#C89B3C").lerp(sh_col, 0.45)
			sb_sh.set_border_width_all(1)
			sb_sh.set_corner_radius_all(maxi(2, int(round(4.0 * sc))))
			c.draw_style_box(sb_sh, bar_r)
			var cy_sh := bar_r.position.y + bar_r.size.y * 0.5
			var ah := 3.2 * sc
			var aw := 4.0 * sc
			var lx := bar_r.position.x + 8.0 * sc
			var rx := bar_r.end.x - 8.0 * sc
			c.draw_colored_polygon(PackedVector2Array([Vector2(lx - aw * 0.5, cy_sh), Vector2(lx + aw * 0.5, cy_sh - ah), Vector2(lx + aw * 0.5, cy_sh + ah)]), Color("#E8C97A"))
			c.draw_colored_polygon(PackedVector2Array([Vector2(rx + aw * 0.5, cy_sh), Vector2(rx - aw * 0.5, cy_sh - ah), Vector2(rx - aw * 0.5, cy_sh + ah)]), Color("#E8C97A"))
			c.draw_string(_font_bold, Vector2((s.x - shsz.x) * 0.5, bar_r.position.y + 12.8 * sc), sh_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, f_sh, Color("#F2EDE0"))

		# 7. Dim overlay ONLY when unplayable in hand (cached StyleBoxFlat)
		if not showcase_mode and not playable_build and not playable_shift:
			if _sb_dim == null:
				_sb_dim = StyleBoxFlat.new()
				_sb_dim.bg_color = Color(0.03, 0.04, 0.07, 0.52)
			var cr := int(round(corner_px))
			_sb_dim.corner_radius_top_left = cr
			_sb_dim.corner_radius_top_right = cr
			_sb_dim.corner_radius_bottom_left = cr
			_sb_dim.corner_radius_bottom_right = cr
			c.draw_style_box(_sb_dim, Rect2(Vector2.ZERO, s))
		return

	# ==========================================================================
	# CLASSIC SPELL / SLAB RUNE DUAL-CAST LAYOUT (C05..C10)
	# ==========================================================================
	var border_col := _frame_border_color(accent, mode_col)
	var bw := maxf(2.5, 2.8 * sc)
	c.draw_rect(Rect2(Vector2.ZERO, s), border_col, false, bw * 2.0)
	c.draw_rect(Rect2(Vector2(bw, bw), s - Vector2(bw * 2.0, bw * 2.0)), Color(border_col.r, border_col.g, border_col.b, 0.45), false, 1.0)

	var hdr_h := 24.0 * sc
	c.draw_rect(Rect2(Vector2(bw, bw), Vector2(s.x - bw * 2.0, hdr_h)), Color(0.04, 0.06, 0.10, 0.84))
	c.draw_line(Vector2(bw, bw + hdr_h), Vector2(s.x - bw, bw + hdr_h), Color(border_col.r, border_col.g, border_col.b, 0.65), 1.0)

	var base_cost := int(card_def.get("energy_cost", 1))
	var eff_cost := maxi(0, base_cost - (1 if seal_id == "SWIFT" else 0))
	var gem_r := 9.8 * sc
	var gem_c := Vector2(bw + 11.5 * sc, bw + hdr_h * 0.5)
	var gem_col := Color("#3CE8B5") if seal_id == "SWIFT" else (COL_AMBER if playable_build else Color("#5A3326"))
	c.draw_circle(gem_c, gem_r, gem_col)
	c.draw_arc(gem_c, gem_r, 0.0, TAU, 18, Color("#FFF2C2"), maxf(1.2, 1.4 * sc), true)
	var f_cost := maxi(10, int(round(12.0 * sc)))
	var csz := _font_bold.get_string_size(str(eff_cost), HORIZONTAL_ALIGNMENT_CENTER, -1, f_cost)
	c.draw_string(_font_bold, gem_c + Vector2(-csz.x * 0.5, csz.y * 0.34), str(eff_cost), HORIZONTAL_ALIGNMENT_LEFT, -1, f_cost, Color("#0A0D13"))

	var loc_n := _get_autoload("Loc")
	var nm := String(loc_n.card_name(card_def)) if loc_n != null else String(card_def.get("name", card_id))
	var max_chars := 14 if not showcase_mode else 24
	if nm.length() > max_chars:
		nm = nm.substr(0, max_chars - 1) + "."
	var f_nm := maxi(9, int(round(10.5 * sc)))
	c.draw_string(_font_bold, Vector2(bw + 24.5 * sc, bw + hdr_h * 0.68), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, f_nm, COL_TEXT)

	var art_bot := s.y * 0.515
	var b_rect := Rect2(Vector2(6.0 * sc, art_bot + 4.0 * sc), Vector2(s.x - 12.0 * sc, 42.0 * sc))
	c.draw_rect(b_rect, Color("#231D15") if shift_morph < 0.5 else Color("#141922"))
	c.draw_rect(Rect2(b_rect.position, Vector2(3.0 * sc, b_rect.size.y)), COL_AMBER if playable_build else Color("#5A4226"))
	var cat_lbl := (String(loc_n.t("insp_card_mode_rune")) if String(card_def.get("category", "")) == "SLAB_RUNE" else String(loc_n.t("insp_card_mode_spell"))) if loc_n != null else ("SLAB RUNE" if String(card_def.get("category", "")) == "SLAB_RUNE" else "SPELL")
	c.draw_string(_font_bold, b_rect.position + Vector2(6.0 * sc, 13.0 * sc), cat_lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(8, int(round(9.0 * sc))), COL_AMBER)
	var bd := String(loc_n.card_build_desc(card_def)) if loc_n != null else String(card_def.get("build_desc", ""))
	if bd.length() > 24:
		bd = bd.substr(0, 23) + "."
	c.draw_string(_font_reg, b_rect.position + Vector2(6.0 * sc, 29.0 * sc), bd, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(8, int(round(8.2 * sc))), COL_TEXT)

	var s_rect := Rect2(Vector2(6.0 * sc, b_rect.end.y + 4.0 * sc), Vector2(s.x - 12.0 * sc, 36.0 * sc))
	c.draw_rect(s_rect, Color("#11282D") if shift_morph > 0.35 else Color("#101D22"))
	c.draw_rect(Rect2(s_rect.position, Vector2(3.0 * sc, s_rect.size.y)), COL_TEAL if playable_shift else Color("#284B4E"))
	var sv := String(card_def.get("shift_vector", "ROW_SLIDE"))
	var sv_lbl := (String(loc_n.t("vec_pivot")) if sv == "PIVOT_2X2" else String(loc_n.t("vec_row"))) if loc_n != null else sv
	c.draw_string(_font_bold, s_rect.position + Vector2(6.0 * sc, 13.0 * sc), ("%s: %s" % [String(loc_n.t("mode_shift")) if loc_n != null else "SHIFT", sv_lbl]), HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(8, int(round(9.0 * sc))), COL_TEAL)
	var sd := String(loc_n.card_shift_desc(card_def)) if loc_n != null else String(card_def.get("shift_desc", ""))
	if sd.length() > 24:
		sd = sd.substr(0, 23) + "."
	c.draw_string(_font_reg, s_rect.position + Vector2(6.0 * sc, 27.0 * sc), sd, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(8, int(round(8.2 * sc))), Color("#B8F5EF"))

	if not showcase_mode and not playable_build and not playable_shift:
		c.draw_rect(Rect2(Vector2(bw, bw), s - Vector2(bw * 2.0, bw * 2.0)), Color(0.04, 0.05, 0.08, 0.52))


func _draw_card_back_face(c: CanvasItem, s: Vector2, sc: float, accent: Color) -> void:
	if booster_pack_mode:
		var foil_tex := ArtRegistry.get_ui_tex("booster_foil")
		if foil_tex != null:
			c.draw_texture_rect(foil_tex, Rect2(Vector2.ZERO, s), false)
			return
	var back_tex := ArtRegistry.get_ui_tex("card_back")
	if back_tex != null:
		c.draw_texture_rect(back_tex, Rect2(Vector2.ZERO, s), false)
		var bcol_tex := COL_GOLD_24K if finish_tier == 4 else Color("#F0D484")
		var shadow_c := Color(0.02, 0.03, 0.05, 0.92)
		var lbl := "SHIFTWARD"
		var fsz := maxi(7, int(round(9.4 * sc)))
		var lsz := _font_bold.get_string_size(lbl, HORIZONTAL_ALIGNMENT_CENTER, -1, fsz)
		var max_plaque_w := s.x * 0.50
		if lsz.x > max_plaque_w and fsz > 6:
			fsz = maxi(6, int(floor(float(fsz) * max_plaque_w / lsz.x)))
			lsz = _font_bold.get_string_size(lbl, HORIZONTAL_ALIGNMENT_CENTER, -1, fsz)
		# Centered inside lower sculpted bronze nameplate (measured interior y=0.781..0.842, center=0.810)
		var lbl_pos := Vector2((s.x - lsz.x) * 0.5, s.y * 0.810 + lsz.y * 0.28)
		c.draw_string(_font_bold, lbl_pos + Vector2(0.0, 1.0), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, shadow_c)
		c.draw_string(_font_bold, lbl_pos, lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, bcol_tex)
		if serial_tag != "":
			var f2 := maxi(6, int(round(7.4 * sc)))
			var s3 := _font_bold.get_string_size(serial_tag, HORIZONTAL_ALIGNMENT_CENTER, -1, f2)
			# Clean dark band between lower nameplate and bottom gold diamond (measured y=0.864..0.902, center=0.884)
			var st_pos := Vector2((s.x - s3.x) * 0.5, s.y * 0.884 + f2 * 0.30)
			c.draw_string(_font_bold, st_pos + Vector2(0.0, 1.0), serial_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, f2, shadow_c)
			c.draw_string(_font_bold, st_pos, serial_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, f2, bcol_tex)
		return

	# Ornate Forged Obsidian & Brass Collector Card Back fallback (when texture is missing)
	var cr := int(round(s.x * 0.052))
	if _sb_back == null:
		_sb_back = StyleBoxFlat.new()
		_sb_back.bg_color = Color("#0C1018")
	var bcol := COL_GOLD_24K if finish_tier == 4 else COL_BRASS
	_sb_back.border_color = bcol
	var bw := maxi(2, int(round(3.5 * sc)))
	_sb_back.border_width_left = bw
	_sb_back.border_width_right = bw
	_sb_back.border_width_top = bw
	_sb_back.border_width_bottom = bw
	_sb_back.corner_radius_top_left = cr
	_sb_back.corner_radius_top_right = cr
	_sb_back.corner_radius_bottom_left = cr
	_sb_back.corner_radius_bottom_right = cr
	c.draw_style_box(_sb_back, Rect2(Vector2.ZERO, s))

	_draw_rounded_border(c, Rect2(Vector2(8.0 * sc, 8.0 * sc), s - Vector2(16.0 * sc, 16.0 * sc)), Color(bcol.r, bcol.g, bcol.b, 0.45), maxf(1.2, 1.5 * sc), maxf(3.0, cr - 4.0))
	var ctr := s * 0.5
	var r_out := s.x * 0.32
	var pts := PackedVector2Array([
		ctr + Vector2(0, -r_out),
		ctr + Vector2(r_out * 0.72, 0),
		ctr + Vector2(0, r_out),
		ctr + Vector2(-r_out * 0.72, 0),
		ctr + Vector2(0, -r_out),
	])
	c.draw_colored_polygon(pts, Color(accent.r, accent.g, accent.b, 0.16))
	c.draw_polyline(pts, bcol, 2.0 * sc)
	c.draw_arc(ctr, r_out * 0.46, 0.0, TAU, 32, accent, 2.0 * sc)
	var lbl := "SHIFTWARD"
	var fsz := maxi(10, int(round(13.0 * sc)))
	var lsz := _font_bold.get_string_size(lbl, HORIZONTAL_ALIGNMENT_CENTER, -1, fsz)
	c.draw_string(_font_bold, ctr + Vector2(-lsz.x * 0.5, lsz.y * 0.32), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, COL_GOLD_24K)
	var loc_back := _get_autoload("Loc")
	var sub := String(loc_back.t("title_subtitle")) if loc_back != null else "LEGENDS OF THE FAULTLINE"
	var f2 := maxi(7, int(round(7.6 * sc)))
	var s2 := _font_reg.get_string_size(sub, HORIZONTAL_ALIGNMENT_CENTER, -1, f2)
	c.draw_string(_font_reg, ctr + Vector2(-s2.x * 0.5, r_out + 18.0 * sc), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, f2, COL_MUTED)
	if serial_tag != "":
		var s3 := _font_bold.get_string_size(serial_tag, HORIZONTAL_ALIGNMENT_CENTER, -1, f2)
		c.draw_string(_font_bold, Vector2(ctr.x - s3.x * 0.5, s.y - 16.0 * sc), serial_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, f2, bcol)


func _frame_border_color(accent: Color, mode_col: Color) -> Color:
	if is_selected or is_hovered or shift_morph > 0.1:
		return mode_col
	if tutorial_pulse:
		return COL_AMBER if reduce_flashing else COL_AMBER.lerp(COL_GOLD_24K, 0.5 + 0.5 * sin(_time * 8.0))
	match finish_tier:
		4: return COL_GOLD_24K
		3: return COL_AMBER.lightened(0.20) if reduce_flashing else Color.from_hsv(fposmod(_time * 0.16 + float(card_uid) * 0.1, 1.0), 0.65, 1.0)
		2: return accent.lightened(0.25)
		1: return COL_BRASS
		_: return COL_BRASS.darkened(0.26)


func _accent_color() -> Color:
	var tag := String(legend_def.get("tag", card_def.get("tag", "")))
	return ShiftwardTheme.element_color(tag)


func _seal_color(sid: String) -> Color:
	match sid:
		"SWIFT": return Color("#3CE8B5")
		"VOLTAIC": return Color("#00F0FF")
		"COOLING": return Color("#6EC1FF")
		"RESONANT": return Color("#C77DFF")
		"BULWARK": return Color("#F4C430")
		"BLOODFORGE": return Color("#FF4D6D")
	return COL_TEAL
