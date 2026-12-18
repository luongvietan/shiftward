class_name CardWidget
extends Control
## Upgraded Collectible Dual-Cast Card Widget for SHIFTWARD v0.2.
## Features:
## - Hand-painted Nano Banana 3 artwork (Tower renders & Spell/Rune illustrations)
## - Live card_tilt3d.gdshader holographic foil sheen responding to pointer tilt
## - Beveled Obsidian & Antique Brass collectible card framing
## - Dual-Cast visual split: Amber BUILD/CAST zone + Teal SHIFT zone
## - Arced fan pivot support & smooth hover straighten + scale pop

signal card_pressed(card_uid: int)
signal card_drag_started(card_uid: int)
signal card_hovered(card_uid: int, is_hovering: bool)

const CardFoilShader = preload("res://src/shaders/card_tilt3d.gdshader")

const CARD_W: float = 132.0
const CARD_H: float = 176.0

const COL_BG := Color("#151A24")
const COL_BG_HOVER := Color("#1D2535")
const COL_BRASS := Color("#C89B3C")
const COL_AMBER := Color("#FF9E2C")
const COL_TEAL := Color("#2EE6D6")
const COL_SLATE := Color("#39465D")
const COL_TEXT := Color("#F1F5F9")
const COL_MUTED := Color("#94A3B8")

var card_uid: int = -1
var card_id: String = ""
var card_def: Dictionary = {}
var playable_build: bool = true
var playable_shift: bool = true
var is_selected: bool = false
var is_hovered: bool = false
var shift_morph: float = 0.0 # 0 = Amber Build, 1 = Teal Shift
var tutorial_pulse: bool = false

var _font: Font
var _time: float = 0.0
var _pointer_down: bool = false
var _press_pos: Vector2 = Vector2.ZERO
var _drag_triggered: bool = false
var _hover_tilt: Vector2 = Vector2.ZERO
var _foil_rect: ColorRect
var _foil_mat: ShaderMaterial
var _art_tex: Texture2D
var _art_is_sprite: bool = false


func _ready() -> void:
	_font = ThemeDB.fallback_font
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	custom_minimum_size = Vector2(CARD_W, CARD_H)
	size = Vector2(CARD_W, CARD_H)
	pivot_offset = Vector2(CARD_W * 0.5, CARD_H * 0.85)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_entered.connect(_on_mouse_enter)
	mouse_exited.connect(_on_mouse_exit)

	# Wire live holographic foil shader overlay (card_tilt3d.gdshader)
	_foil_rect = ColorRect.new()
	_foil_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_foil_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_foil_rect.color = Color(1.0, 1.0, 1.0, 0.0)
	_foil_mat = ShaderMaterial.new()
	_foil_mat.shader = CardFoilShader
	_foil_rect.material = _foil_mat
	add_child(_foil_rect)


func setup(uid: int, def: Dictionary) -> void:
	card_uid = uid
	card_id = String(def.get("id", ""))
	card_def = def
	_art_tex = ArtRegistry.get_card_art(def)
	_art_is_sprite = ArtRegistry.is_card_art_sprite(def)
	queue_redraw()


func _process(delta: float) -> void:
	_time += delta
	if is_hovered:
		var lp := get_local_mouse_position()
		_hover_tilt = Vector2(
			clampf((lp.x / maxf(1.0, size.x) - 0.5) * 2.0, -1.0, 1.0),
			clampf((lp.y / maxf(1.0, size.y) - 0.5) * 2.0, -1.0, 1.0)
		)
	else:
		_hover_tilt = _hover_tilt.lerp(Vector2.ZERO, minf(1.0, delta * 10.0))

	if _foil_mat != null:
		var hov_val := 1.0 if (is_hovered or is_selected) else 0.0
		_foil_mat.set_shader_parameter("tilt_x", _hover_tilt.x)
		_foil_mat.set_shader_parameter("tilt_y", _hover_tilt.y)
		_foil_mat.set_shader_parameter("hover_amount", hov_val)
		_foil_mat.set_shader_parameter("shift_mode", shift_morph)
	queue_redraw()


func _on_mouse_enter() -> void:
	is_hovered = true
	card_hovered.emit(card_uid, true)
	queue_redraw()


func _on_mouse_exit() -> void:
	is_hovered = false
	card_hovered.emit(card_uid, false)
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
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
	if card_def.is_empty():
		return
	var r := Rect2(Vector2.ZERO, size)
	var accent := _accent_color()
	var mode_col := COL_AMBER.lerp(COL_TEAL, shift_morph)
	var border_col := mode_col if (is_selected or is_hovered or shift_morph > 0.1) else (
		COL_AMBER.lerp(Color("#FFF2C2"), 0.5 + 0.5 * sin(_time * 8.0)) if tutorial_pulse else COL_BRASS.darkened(0.28)
	)

	# Soft elevated tabletop card shadow
	draw_rect(Rect2(Vector2(4, 6), size), Color(0.01, 0.02, 0.04, 0.72))

	# Outer Metallic Brass / Active Mode Border Frame
	draw_rect(r, border_col)
	var inner := Rect2(Vector2(2.5, 2.5), size - Vector2(5.0, 5.0))
	draw_rect(inner, COL_BG_HOVER if (is_hovered or is_selected) else COL_BG)
	# Fine inner antique-brass hairline inset
	draw_rect(Rect2(Vector2(4.0, 4.0), size - Vector2(8.0, 8.0)), Color(border_col.r, border_col.g, border_col.b, 0.32), false, 1.0)

	# Diagonal foil gleam sweep when hovered/selected
	if is_hovered or is_selected:
		var sheen_x := clampf(0.5 + _hover_tilt.x * 0.38, 0.1, 0.9) * size.x
		draw_line(Vector2(sheen_x - 26.0, 4.0), Vector2(sheen_x + 20.0, size.y - 4.0), Color(mode_col.r, mode_col.g, mode_col.b, 0.14), 22.0)

	# Top Header Bar
	draw_rect(Rect2(Vector2(3, 3), Vector2(size.x - 6, 25)), Color("#0F141D"))

	# Ornate Forged Energy Cost Gem
	var cost := int(card_def.get("energy_cost", 1))
	var orb_c := Vector2(15, 15)
	var orb_col := COL_AMBER if playable_build else Color("#5A3326")
	draw_circle(orb_c, 11.0, orb_col)
	draw_arc(orb_c, 11.0, 0.0, TAU, 16, Color("#FFF2C2"), 1.5, true)
	draw_string(_font, Vector2(11, 19.5), str(cost), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#0E1117"))

	# Card Name
	var nm := String(card_def.get("name", "Card"))
	if nm.length() > 15:
		nm = nm.substr(0, 14) + "."
	draw_string(_font, Vector2(30, 19.5), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, COL_TEXT)

	# Center Hand-Painted Nano Banana 3 Artwork Window!
	var art_rect := Rect2(Vector2(7, 30), Vector2(size.x - 14, 58))
	draw_rect(art_rect, Color("#0C1018"))
	if _art_tex != null:
		if _art_is_sprite:
			# Subtle radial studio glow behind isolated sculpted tower sprite!
			draw_circle(art_rect.get_center() + Vector2(0, 4), 26.0, Color(accent.r, accent.g, accent.b, 0.20))
			var sp_sz := 56.0
			var sp_pos := Vector2(art_rect.get_center().x - sp_sz * 0.5, art_rect.position.y + 1.0)
			draw_texture_rect(_art_tex, Rect2(sp_pos, Vector2(sp_sz, sp_sz)), false)
		else:
			draw_texture_rect(_art_tex, art_rect, false)
	# Crisp beveled gold/accent frame around illustration
	draw_rect(art_rect, Color(accent.r, accent.g, accent.b, 0.65), false, 1.4)

	# Element Tag pill tucked neatly at top-left of art window
	var tag := String(card_def.get("tag", ""))
	if tag != "":
		var tw := float(tag.length()) * 5.6 + 8.0
		draw_rect(Rect2(art_rect.position + Vector2(2, 2), Vector2(tw, 13)), Color(0.05, 0.07, 0.11, 0.85))
		draw_string(_font, art_rect.position + Vector2(5, 11.5), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, accent)

	# TOP HALF: BUILD / CAST (Amber Band)
	var build_rect := Rect2(Vector2(7, 92), Vector2(size.x - 14, 38))
	var build_bg := Color("#231D15") if shift_morph < 0.5 else Color("#141922")
	draw_rect(build_rect, build_bg)
	draw_rect(Rect2(build_rect.position, Vector2(3.5, build_rect.size.y)), COL_AMBER if playable_build else Color("#5A4226"))
	var b_label := "BUILD TOWER" if String(card_def.get("category", "")) == "TOWER" else ("SLAB RUNE" if String(card_def.get("category", "")) == "SLAB_RUNE" else "CAST SPELL")
	draw_string(_font, build_rect.position + Vector2(8, 13), b_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, COL_AMBER)
	draw_string(_font, build_rect.position + Vector2(8, 29), _short_build_line(), HORIZONTAL_ALIGNMENT_LEFT, -1, 9, COL_TEXT if playable_build else COL_MUTED)

	# BOTTOM HALF: TECTONIC SHIFT (Teal Band)
	var shift_rect := Rect2(Vector2(7, 134), Vector2(size.x - 14, 35))
	var shift_bg := Color("#11282D") if shift_morph > 0.35 else Color("#101D22")
	draw_rect(shift_rect, shift_bg)
	draw_rect(Rect2(shift_rect.position, Vector2(3.5, shift_rect.size.y)), COL_TEAL if playable_shift else Color("#284B4E"))
	var sv := String(card_def.get("shift_vector", "ROW_SLIDE"))
	var s_label := "PIVOT 2x2" if sv == "PIVOT_2X2" else ("ROW OR 2x2" if sv == "ANY" else "SLIDE ROW")
	draw_string(_font, shift_rect.position + Vector2(8, 13), "SHIFT: " + s_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, COL_TEAL if playable_shift else COL_MUTED)
	draw_string(_font, shift_rect.position + Vector2(8, 27.5), _short_shift_line(), HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("#B8F5EF") if playable_shift else COL_MUTED)

	if not playable_build and not playable_shift:
		draw_rect(inner, Color(0.05, 0.06, 0.09, 0.52))


func _accent_color() -> Color:
	var tag := String(card_def.get("tag", ""))
	match tag:
		"PYRO": return Color("#FF5A1F")
		"VOLT": return Color("#00F0FF")
		"CRYO": return Color("#6EC1FF")
		"KINETIC": return Color("#F4C430")
	if String(card_def.get("category", "")) == "SLAB_RUNE":
		return Color("#D48C46") if String(card_def.get("rune_type", "")) == "OIL" else Color("#F4C430")
	return COL_TEAL


func _short_build_line() -> String:
	var cid := String(card_def.get("id", ""))
	match cid:
		"C01": return "AOE Flame + Burn"
		"C02": return "Chain x2 (+Slow)"
		"C03": return "AOE Slow 30%"
		"C04": return "Heavy 55% Pierce"
		"C05": return "Row 28 DMG + Draw"
		"C06": return "+1 Shift, +1 Energy"
		"C07": return "+2.5s OC + Pulse"
		"C08": return "Draw 2 Cards"
		"C09": return "Oil (+35% Pyro)"
		"C10": return "Haste (+28% Spd)"
		"C11": return "Row 50% Freeze"
		"C12": return "2x2 +12 DMG Pull"
	var desc := String(card_def.get("build_desc", ""))
	return desc.substr(0, 18)


func _short_shift_line() -> String:
	var sb: Dictionary = card_def.get("shift_bonus", {})
	var bt := String(sb.get("type", ""))
	match bt:
		"LINE_DMG": return "Row +10 DMG"
		"LINE_SHOCK": return "Row Shock (+20%)"
		"PIVOT_SLOW": return "2x2 Slow 2.5s"
		"PIVOT_DMG": return "2x2 +12 DMG"
		"FREE_HEAT": return "Ignores Heat!"
		_: return "Drag to Rail <>"
