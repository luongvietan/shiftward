class_name CardWidget
extends Control
## Collectible Holo 3D POM + GGX TCG Card Widget for SHIFTWARD v0.4 — Legends of the Faultline.
## Features:
## - True 3D Parallax Occlusion Mapping (POM) + sRGB GGX Physical Relighting (`relight_holo_card.gdshader`)
## - All 5 Finish Tiers: 0=PBR, 1=SAR Etch, 2=Cosmos Holo, 3=SSR Prism 3D, 4=24K Brushed Gold Heirloom
## - Clean Full-Art Collectible TCG layout:
##     Top Band: Energy Cost Gem (green if SWIFT Seal), Legend Name + Rarity Badge (R/SR/SSR), Awakening Lv
##     Center Full-Art Holo Portrait Window (with interactive mouse tilt & Shift morph)
##     Bottom Tactical Band: [HIGH]/[PATH] + ATK/DEF(+BLK) + Seal Pill + Dual-Cast SHIFT vector + Serial 006/012
## - Supports Display/Inspector/Booster modes (interactive 360 tilt, flip to Card Back, scanline reveal!)

signal card_pressed(card_uid: int)
signal card_drag_started(card_uid: int)
signal card_hovered(card_uid: int, is_hovering: bool)

const RelightHoloShader = preload("res://src/shaders/relight_holo_card.gdshader")
const LegacyFoilShader = preload("res://src/shaders/card_tilt3d.gdshader")

const CARD_W: float = 134.0
const CARD_H: float = 186.0

const COL_BG := Color("#0F141E")
const COL_BRASS := Color("#D8A646")
const COL_GOLD_24K := Color("#FFE28A")
const COL_AMBER := Color("#FF9E2C")
const COL_TEAL := Color("#2EE6D6")
const COL_TEXT := Color("#F8FAFC")
const COL_MUTED := Color("#94A3B8")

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
var showcase_mode: bool = false # Large Collector Inspector / Booster / Cut-In mode
var show_card_back: bool = false
var reveal_wave: float = -1.0 # 0..1 scanline awakening sweep
var custom_light_offset: Vector2 = Vector2.ZERO

var _font_reg: Font
var _font_bold: Font
var _time: float = 0.0
var _pointer_down: bool = false
var _press_pos: Vector2 = Vector2.ZERO
var _drag_triggered: bool = false
var _hover_tilt: Vector2 = Vector2.ZERO

var _art_view: TextureRect
var _holo_mat: ShaderMaterial
var _using_holo_gbuffer: bool = false
var _fallback_foil: ColorRect
var _fallback_mat: ShaderMaterial
var _hud_overlay: _CardOverlayDraw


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

	# 1. Full-Art Holo Portrait Viewport (rendered cleanly BEHIND the HUD frame bands!)
	_art_view = TextureRect.new()
	_art_view.name = "HoloPortrait"
	_art_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art_view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_art_view.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(_art_view)

	# 2. Fallback foil sheen for classic Spells/Runes (C05..C10)
	_fallback_foil = ColorRect.new()
	_fallback_foil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fallback_foil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fallback_foil.color = Color(1.0, 1.0, 1.0, 0.0)
	_fallback_mat = ShaderMaterial.new()
	_fallback_mat.shader = LegacyFoilShader
	_fallback_foil.material = _fallback_mat
	add_child(_fallback_foil)

	# 3. Crisp Frame, Cost Gem, Name, Rarity, Stats & Dual-Cast Bands drawn ABOVE art!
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


func _layout_art_rect() -> void:
	if _art_view == null:
		return
	var pad := maxf(3.0, size.x * 0.025)
	if _using_holo_gbuffer:
		# Full-bleed collectible TCG art window inside metallic border!
		_art_view.position = Vector2(pad, pad)
		_art_view.size = Vector2(maxf(10.0, size.x - pad * 2.0), maxf(10.0, size.y - pad * 2.0))
	else:
		# Compact vignette art window for classic Spells/Runes
		var top_y := size.y * 0.165
		var art_h := size.y * 0.34
		_art_view.position = Vector2(pad + 3.0, top_y)
		_art_view.size = Vector2(maxf(10.0, size.x - (pad + 3.0) * 2.0), art_h)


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

	var rar := String(legend_def.get("rarity", def.get("rarity", "R")))
	var def_fin := 3 if rar == "SSR" else (1 if rar == "SR" else 0)
	finish_tier = int(inst.get("finish_tier", def_fin))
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
	if _hud_overlay != null:
		_hud_overlay.queue_redraw()


func _bind_art_material() -> void:
	if _art_view == null:
		return
	var gb := ArtRegistry.get_legend_gbuffer(card_id) if card_id.begins_with("L") else {}
	if not gb.is_empty():
		_using_holo_gbuffer = true
		_art_view.texture = gb["albedo"] as Texture2D
		_art_view.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		_art_view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		if _holo_mat == null:
			_holo_mat = ShaderMaterial.new()
			_holo_mat.shader = RelightHoloShader
		_holo_mat.set_shader_parameter("depth_tex", gb["depth"])
		_holo_mat.set_shader_parameter("normal_tex", gb["normal"])
		_holo_mat.set_shader_parameter("mask_tex", gb["mask"])
		_holo_mat.set_shader_parameter("finish_tier", finish_tier)
		_holo_mat.set_shader_parameter("depth_scale", 0.048 if showcase_mode else 0.036)
		_holo_mat.set_shader_parameter("parallax_pop", 1.25 if finish_tier >= 3 else 1.0)
		_holo_mat.set_shader_parameter("accent_color", _accent_color())
		_art_view.material = _holo_mat
		_fallback_foil.visible = false
	else:
		_using_holo_gbuffer = false
		_art_view.material = null
		_art_view.texture = ArtRegistry.get_card_art(card_def)
		_art_view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_art_view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		_fallback_foil.visible = true


func _process(delta: float) -> void:
	_time += delta
	if reveal_wave >= 0.0:
		reveal_wave += delta * 1.45
		if reveal_wave > 1.35:
			reveal_wave = -1.0

	if is_hovered or showcase_mode:
		var lp := get_local_mouse_position()
		var inside := Rect2(Vector2.ZERO, size).has_point(lp)
		if inside:
			_hover_tilt = Vector2(
				clampf((lp.x / maxf(1.0, size.x) - 0.5) * 2.0, -1.0, 1.0),
				clampf((lp.y / maxf(1.0, size.y) - 0.5) * 2.0, -1.0, 1.0)
			)
		elif showcase_mode:
			# Gentle figure-8 display showcase tilt when cursor isn't hovering Inspector!
			_hover_tilt = Vector2(sin(_time * 1.35) * 0.58, cos(_time * 0.95) * 0.36)
		else:
			_hover_tilt = _hover_tilt.lerp(Vector2.ZERO, minf(1.0, delta * 9.0))
	else:
		# Subtle idle breathing tilt on SSR / 24K Gold cards in hand!
		var idle_amp := 0.24 if finish_tier >= 3 else (0.14 if finish_tier >= 1 else 0.05)
		var idle_t := Vector2(sin(_time * 1.6 + float(card_uid) * 1.1) * idle_amp, cos(_time * 1.2 + float(card_uid)) * idle_amp * 0.6)
		_hover_tilt = _hover_tilt.lerp(idle_t, minf(1.0, delta * 6.0))

	if _art_view != null:
		_art_view.visible = not show_card_back

	if _using_holo_gbuffer and _holo_mat != null:
		var tx := clampf(_hover_tilt.x + custom_light_offset.x, -1.25, 1.25)
		var ty := clampf(_hover_tilt.y + custom_light_offset.y, -1.25, 1.25)
		_holo_mat.set_shader_parameter("tilt_x", tx)
		_holo_mat.set_shader_parameter("tilt_y", ty)
		_holo_mat.set_shader_parameter("finish_tier", finish_tier)
		_holo_mat.set_shader_parameter("sim_time", _time)
		_holo_mat.set_shader_parameter("hover_amount", 1.0 if (is_hovered or is_selected or showcase_mode) else 0.32)
		_holo_mat.set_shader_parameter("wave_pos", reveal_wave)
		_holo_mat.set_shader_parameter("depth_scale", 0.050 if showcase_mode else 0.036)
	elif _fallback_mat != null:
		_fallback_mat.set_shader_parameter("tilt_x", _hover_tilt.x)
		_fallback_mat.set_shader_parameter("tilt_y", _hover_tilt.y)
		_fallback_mat.set_shader_parameter("hover_amount", 1.0 if (is_hovered or is_selected) else 0.0)
		_fallback_mat.set_shader_parameter("shift_mode", shift_morph)

	if _hud_overlay != null:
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
	# Soft drop shadow + dark obsidian backing behind art
	draw_rect(Rect2(Vector2(4, 6), size), Color(0.01, 0.02, 0.04, 0.72))
	draw_rect(Rect2(Vector2.ZERO, size), COL_BG)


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
	var border_col := _frame_border_color(accent, mode_col)
	var bw := maxf(2.5, 2.8 * sc)

	# Outer Metallic TCG Border (24K Gold / SSR Prism / Brass / Active Mode)
	c.draw_rect(Rect2(Vector2.ZERO, s), border_col, false, bw * 2.0)
	c.draw_rect(Rect2(Vector2(bw, bw), s - Vector2(bw * 2.0, bw * 2.0)), Color(border_col.r, border_col.g, border_col.b, 0.45), false, 1.0)

	# --- TOP HEADER BAND (Semi-translucent obsidian glass letting full-art bleed underneath!) ---
	var hdr_h := 24.0 * sc
	c.draw_rect(Rect2(Vector2(bw, bw), Vector2(s.x - bw * 2.0, hdr_h)), Color(0.04, 0.06, 0.10, 0.80))
	c.draw_line(Vector2(bw, bw + hdr_h), Vector2(s.x - bw, bw + hdr_h), Color(border_col.r, border_col.g, border_col.b, 0.65), 1.0)

	# Forged Cost Gem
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

	# Legend / Card Name
	var loc_n := _get_autoload("Loc")
	var nm := String(loc_n.card_name(card_def)) if loc_n != null else String(card_def.get("name", card_id))
	var max_chars := 14 if not showcase_mode else 24
	if nm.length() > max_chars:
		nm = nm.substr(0, max_chars - 1) + "."
	var f_nm := maxi(9, int(round(10.5 * sc)))
	c.draw_string(_font_bold, Vector2(bw + 24.5 * sc, bw + hdr_h * 0.68), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, f_nm, COL_TEXT)

	# Rarity Pill at Top-Right (R / SR / SSR / 24K)
	var rar := "24K" if finish_tier == 4 else String(legend_def.get("rarity", card_def.get("rarity", "")))
	if rar != "" and rar != "STARTER" and rar != "COMMON" and rar != "UNCOMMON":
		var rcol := COL_GOLD_24K if (rar == "SSR" or rar == "24K") else (Color("#E0AAFF") if rar == "SR" else Color("#93C5FD"))
		var f_r := maxi(8, int(round(8.8 * sc)))
		var rsz := _font_bold.get_string_size(rar, HORIZONTAL_ALIGNMENT_LEFT, -1, f_r)
		var rx := s.x - bw - rsz.x - 8.0 * sc
		c.draw_rect(Rect2(Vector2(rx - 3.0 * sc, bw + 4.0 * sc), Vector2(rsz.x + 6.0 * sc, hdr_h - 8.0 * sc)), Color(0.08, 0.10, 0.16, 0.92))
		c.draw_rect(Rect2(Vector2(rx - 3.0 * sc, bw + 4.0 * sc), Vector2(rsz.x + 6.0 * sc, hdr_h - 8.0 * sc)), rcol, false, 1.0)
		c.draw_string(_font_bold, Vector2(rx, bw + hdr_h * 0.67), rar, HORIZONTAL_ALIGNMENT_LEFT, -1, f_r, rcol)

	# --- LEGEND FULL-ART OVERLAY vs CLASSIC SPELL LAYOUT ---
	if not legend_def.is_empty():
		# Element + Slot pill neatly tucked at top-left below header
		var tag := String(legend_def.get("tag", ""))
		var slot := String(legend_def.get("deploy_slot", "HIGH"))
		var slot_txt := (String(loc_n.t("slot_path")) if slot == "PATH" else String(loc_n.t("slot_high"))) if loc_n != null else slot
		var tag_txt := String(loc_n.element_name(tag)) if loc_n != null else tag
		var badge_txt := "%s · %s" % [tag_txt, slot_txt]
		var f_b := maxi(8, int(round(8.2 * sc)))
		var bsz := _font_bold.get_string_size(badge_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, f_b)
		var pill_p := Vector2(bw + 4.0 * sc, bw + hdr_h + 4.0 * sc)
		c.draw_rect(Rect2(pill_p, Vector2(bsz.x + 8.0 * sc, 13.0 * sc)), Color(0.04, 0.06, 0.10, 0.84))
		c.draw_rect(Rect2(pill_p, Vector2(bsz.x + 8.0 * sc, 13.0 * sc)), accent, false, 1.0)
		c.draw_string(_font_bold, pill_p + Vector2(4.0 * sc, 9.8 * sc), badge_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, f_b, accent)

		# Tectonic Seal Badge at top-right below header (if rolled!)
		if seal_id != "":
			var scol := _seal_color(seal_id)
			var f_s := maxi(7, int(round((7.2 if seal_id.length() >= 8 else 8.0) * sc)))
			var ssz := _font_bold.get_string_size(seal_id, HORIZONTAL_ALIGNMENT_LEFT, -1, f_s)
			var sp := Vector2(s.x - bw - ssz.x - 10.0 * sc, bw + hdr_h + 4.0 * sc)
			c.draw_rect(Rect2(sp, Vector2(ssz.x + 6.0 * sc, 13.0 * sc)), Color(0.05, 0.08, 0.12, 0.90))
			c.draw_rect(Rect2(sp, Vector2(ssz.x + 6.0 * sc, 13.0 * sc)), scol, false, 1.0)
			c.draw_string(_font_bold, sp + Vector2(3.0 * sc, 9.8 * sc), seal_id, HORIZONTAL_ALIGNMENT_LEFT, -1, f_s, scol)

		# BOTTOM COMPACT GLASS STAT + DUAL-CAST FOOTER (leaves ~68% pure unobstructed Holo 3D art!)
		var foot_h := (46.0 if battle_mark == "" else 56.0) * sc
		var fy := s.y - bw - foot_h
		c.draw_rect(Rect2(Vector2(bw, fy), Vector2(s.x - bw * 2.0, foot_h)), Color(0.04, 0.06, 0.10, 0.86))
		c.draw_line(Vector2(bw, fy), Vector2(s.x - bw, fy), Color(border_col.r, border_col.g, border_col.b, 0.72), 1.0)

		# Line 1: ATK / DEF (+BLK for PATH Vanguards!)
		var atk_v := int(legend_def.get("atk", 120)) + int(card_inst.get("bonus_atk", 0))
		var def_v := int(legend_def.get("def", 100)) + int(card_inst.get("bonus_def", 0))
		var blk_v := int(legend_def.get("block", 0)) + (1 if seal_id == "BULWARK" and slot == "PATH" else 0)
		var stat_str := "ATK %d  DEF %d" % [atk_v, def_v]
		if blk_v > 0:
			stat_str += "  BLK %d" % blk_v
		var f_st := maxi(8, int(round(8.6 * sc)))
		c.draw_string(_font_bold, Vector2(bw + 5.0 * sc, fy + 12.5 * sc), stat_str, HORIZONTAL_ALIGNMENT_LEFT, -1, f_st, COL_GOLD_24K if finish_tier == 4 else Color("#FFE5A3"))

		# Line 2: Dual-Cast SHIFT Strip (Teal accent) + Serial Tag
		var shift_y := fy + 17.5 * sc
		var sh_h := 16.5 * sc
		var sh_bg := Color("#102B31") if shift_morph > 0.35 else Color(0.06, 0.12, 0.16, 0.92)
		c.draw_rect(Rect2(Vector2(bw + 3.0 * sc, shift_y), Vector2(s.x - (bw + 3.0 * sc) * 2.0, sh_h)), sh_bg)
		c.draw_rect(Rect2(Vector2(bw + 3.0 * sc, shift_y), Vector2(3.0 * sc, sh_h)), COL_TEAL if playable_shift else Color("#284B4E"))
		var sv := String(card_def.get("shift_vector", "ROW_SLIDE"))
		var sv_lbl := (String(loc_n.t("vec_pivot")) if sv == "PIVOT_2X2" else (String(loc_n.t("vec_any")) if sv == "ANY" else String(loc_n.t("vec_row")))) if loc_n != null else sv
		var sh_prefix := String(loc_n.t("mode_shift")) if loc_n != null else "SHIFT"
		var f_sh := maxi(8, int(round(8.4 * sc)))
		c.draw_string(_font_bold, Vector2(bw + 8.5 * sc, shift_y + 11.8 * sc), "%s: %s" % [sh_prefix, sv_lbl], HORIZONTAL_ALIGNMENT_LEFT, -1, f_sh, COL_TEAL if playable_shift else COL_MUTED)

		# Serial tag on right of shift strip (e.g. 006/012)
		var ser_sz := _font_reg.get_string_size(serial_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(7, int(round(7.6 * sc))))
		c.draw_string(_font_reg, Vector2(s.x - bw - ser_sz.x - 6.0 * sc, shift_y + 11.8 * sc), serial_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(7, int(round(7.6 * sc))), COL_MUTED)

		# Line 3: Subtitle or 24K Heirloom Battle Mark
		var sub_y := shift_y + sh_h + 9.5 * sc
		var f_sub := maxi(7, int(round(7.6 * sc)))
		if battle_mark != "":
			c.draw_string(_font_bold, Vector2(bw + 5.0 * sc, sub_y), battle_mark, HORIZONTAL_ALIGNMENT_LEFT, -1, f_sub, COL_GOLD_24K)
		else:
			var ttl := String(loc_n.legend_title(card_id, String(legend_def.get("title", "")))) if loc_n != null else String(legend_def.get("title", ""))
			if ttl.length() > 22 and not showcase_mode:
				ttl = ttl.substr(0, 21) + "."
			c.draw_string(_font_reg, Vector2(bw + 5.0 * sc, sub_y), ttl, HORIZONTAL_ALIGNMENT_LEFT, -1, f_sub, Color("#CBD5E1"))
	else:
		# Classic Spell / Slab Rune Dual-Cast Card
		var art_bot := s.y * 0.515
		var b_rect := Rect2(Vector2(6.0 * sc, art_bot + 4.0 * sc), Vector2(s.x - 12.0 * sc, 42.0 * sc))
		c.draw_rect(b_rect, Color("#231D15") if shift_morph < 0.5 else Color("#141922"))
		c.draw_rect(Rect2(b_rect.position, Vector2(3.0 * sc, b_rect.size.y)), COL_AMBER if playable_build else Color("#5A4226"))
		var cat_lbl := "SLAB RUNE" if String(card_def.get("category", "")) == "SLAB_RUNE" else "SPELL"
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
		c.draw_string(_font_bold, s_rect.position + Vector2(6.0 * sc, 13.0 * sc), "SHIFT: " + sv_lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(8, int(round(9.0 * sc))), COL_TEAL)
		var sd := String(loc_n.card_shift_desc(card_def)) if loc_n != null else String(card_def.get("shift_desc", ""))
		if sd.length() > 24:
			sd = sd.substr(0, 23) + "."
		c.draw_string(_font_reg, s_rect.position + Vector2(6.0 * sc, 27.0 * sc), sd, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(8, int(round(8.2 * sc))), Color("#B8F5EF"))

	if not showcase_mode and not playable_build and not playable_shift:
		c.draw_rect(Rect2(Vector2(bw, bw), s - Vector2(bw * 2.0, bw * 2.0)), Color(0.04, 0.05, 0.08, 0.52))


func _draw_card_back_face(c: CanvasItem, s: Vector2, sc: float, accent: Color) -> void:
	# Ornate Forged Obsidian & Brass Collector Card Back!
	c.draw_rect(Rect2(Vector2.ZERO, s), Color("#0C1018"))
	var bcol := COL_GOLD_24K if finish_tier == 4 else COL_BRASS
	c.draw_rect(Rect2(Vector2.ZERO, s), bcol, false, 4.0 * sc)
	c.draw_rect(Rect2(Vector2(8.0 * sc, 8.0 * sc), s - Vector2(16.0 * sc, 16.0 * sc)), Color(bcol.r, bcol.g, bcol.b, 0.45), false, 1.5 * sc)
	var ctr := s * 0.5
	# Tectonic 6-pointed diamond crest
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
	var sub := "LEGENDS OF THE FAULTLINE"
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
		return COL_AMBER.lerp(COL_GOLD_24K, 0.5 + 0.5 * sin(_time * 8.0))
	match finish_tier:
		4: return COL_GOLD_24K
		3: return Color.from_hsv(fposmod(_time * 0.16 + float(card_uid) * 0.1, 1.0), 0.65, 1.0)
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
