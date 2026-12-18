class_name CardWidget
extends Control
## Tactile Dual-Cast Card Widget for SHIFTWARD.
## Displays:
## - Top Header: Energy Cost orb + Card Name + Element/Category Tag
## - Center Art Box: Crisp procedural geometric icon (Tower / Spell / Rune silhouette)
## - Top Action Zone (Forged Amber): BUILD / CAST effect
## - Bottom Action Zone (Luminous Teal): SHIFT effect (SLIDE ROW / PIVOT 2x2)
## - Morphs glowing frame from Amber -> Teal instantly when dragged over a Rail/Pivot!
## - Supports BOTH Click-and-Drag AND Click-to-Select + Click-Target!

signal card_pressed(card_uid: int)
signal card_drag_started(card_uid: int)
signal card_hovered(card_uid: int, is_hovering: bool)

const CARD_W: float = 128.0
const CARD_H: float = 166.0

const COL_BG := Color("#161B24")
const COL_BG_HOVER := Color("#1D2432")
const COL_AMBER := Color("#FF9E2C")
const COL_TEAL := Color("#2EE6D6")
const COL_SLATE := Color("#394457")
const COL_TEXT := Color("#EDF2F7")
const COL_MUTED := Color("#9BA7B8")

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


func _ready() -> void:
	_font = ThemeDB.fallback_font
	custom_minimum_size = Vector2(CARD_W, CARD_H)
	size = Vector2(CARD_W, CARD_H)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_entered.connect(_on_mouse_enter)
	mouse_exited.connect(_on_mouse_exit)


func setup(uid: int, def: Dictionary) -> void:
	card_uid = uid
	card_id = String(def.get("id", ""))
	card_def = def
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
		COL_AMBER.lerp(Color("#FFF2C2"), 0.5 + 0.5 * sin(_time * 8.0)) if tutorial_pulse else COL_SLATE
	)

	# Drop shadow
	draw_rect(Rect2(Vector2(3, 5), size), Color(0.02, 0.03, 0.05, 0.65))

	# Outer border frame (2.5px)
	draw_rect(r, border_col)
	var inner := Rect2(Vector2(2.5, 2.5), size - Vector2(5.0, 5.0))
	draw_rect(inner, COL_BG_HOVER if (is_hovered or is_selected) else COL_BG)

	# Subtle hover diagonal sheen highlight
	if is_hovered or is_selected:
		var sheen_x := clampf(0.5 + _hover_tilt.x * 0.35, 0.1, 0.9) * size.x
		draw_line(Vector2(sheen_x - 24.0, 4.0), Vector2(sheen_x + 18.0, size.y - 4.0), Color(mode_col.r, mode_col.g, mode_col.b, 0.12), 18.0)

	# Top Header Bar
	draw_rect(Rect2(Vector2(3, 3), Vector2(size.x - 6, 26)), Color("#10151D"))
	# Energy Cost Orb
	var cost := int(card_def.get("energy_cost", 1))
	var orb_c := Vector2(16, 16)
	var orb_col := COL_AMBER if playable_build else Color("#5A3326")
	draw_circle(orb_c, 11.0, orb_col)
	draw_arc(orb_c, 11.0, 0.0, TAU, 16, Color("#FFF2C2"), 1.3, true)
	draw_string(_font, Vector2(12, 20), str(cost), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#0E1117"))

	# Card Name
	var nm := String(card_def.get("name", "Card"))
	if nm.length() > 14:
		nm = nm.substr(0, 13) + "."
	draw_string(_font, Vector2(31, 20), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, COL_TEXT)

	# Center Vector Art Emblem Box
	var art_rect := Rect2(Vector2(8, 33), Vector2(size.x - 16, 44))
	draw_rect(art_rect, Color("#11161F"))
	draw_rect(art_rect, Color(accent.r, accent.g, accent.b, 0.32), false, 1.0)
	_draw_card_emblem(art_rect.get_center(), accent)

	# Category / Tag mini badge on art box top-right
	var tag := String(card_def.get("tag", ""))
	if tag != "":
		draw_string(_font, Vector2(art_rect.position.x + 4, art_rect.position.y + 12), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, accent)

	# TOP HALF: BUILD / CAST (Amber Band)
	var build_rect := Rect2(Vector2(7, 81), Vector2(size.x - 14, 38))
	var build_bg := Color("#231D15") if shift_morph < 0.5 else Color("#151A22")
	draw_rect(build_rect, build_bg)
	draw_rect(Rect2(build_rect.position, Vector2(3.0, build_rect.size.y)), COL_AMBER if playable_build else Color("#5A4226"))
	var b_label := "BUILD TOWER" if String(card_def.get("category", "")) == "TOWER" else ("SLAB RUNE" if String(card_def.get("category", "")) == "SLAB_RUNE" else "CAST SPELL")
	draw_string(_font, build_rect.position + Vector2(7, 13), b_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, COL_AMBER)
	var b_sub := _short_build_line()
	draw_string(_font, build_rect.position + Vector2(7, 29), b_sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, COL_TEXT if playable_build else COL_MUTED)

	# BOTTOM HALF: TECTONIC SHIFT (Teal Band)
	var shift_rect := Rect2(Vector2(7, 123), Vector2(size.x - 14, 36))
	var shift_bg := Color("#12262A") if shift_morph > 0.35 else Color("#121D22")
	draw_rect(shift_rect, shift_bg)
	draw_rect(Rect2(shift_rect.position, Vector2(3.0, shift_rect.size.y)), COL_TEAL if playable_shift else Color("#284B4E"))
	var sv := String(card_def.get("shift_vector", "ROW_SLIDE"))
	var s_label := "PIVOT 2x2" if sv == "PIVOT_2X2" else ("ROW OR 2x2" if sv == "ANY" else "SLIDE ROW")
	draw_string(_font, shift_rect.position + Vector2(7, 13), "SHIFT: " + s_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, COL_TEAL if playable_shift else COL_MUTED)
	var s_sub := _short_shift_line()
	draw_string(_font, shift_rect.position + Vector2(7, 28), s_sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("#B8F5EF") if playable_shift else COL_MUTED)

	# Dim overlay if neither side playable
	if not playable_build and not playable_shift:
		draw_rect(inner, Color(0.05, 0.06, 0.09, 0.50))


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
		"LINE_DMG": return "Row +8 DMG"
		"LINE_SHOCK": return "Row Shock (+20%)"
		"PIVOT_SLOW": return "2x2 Slow 2.5s"
		"PIVOT_DMG": return "2x2 +12 DMG"
		"FREE_HEAT": return "Ignores Heat!"
		_: return "Drag to Rail <>"


func _draw_card_emblem(c: Vector2, accent: Color) -> void:
	var cat := String(card_def.get("category", ""))
	var tag := String(card_def.get("tag", ""))
	if cat == "TOWER":
		match tag:
			"PYRO":
				var tri := PackedVector2Array([c + Vector2(0, -15), c + Vector2(14, 12), c + Vector2(-14, 12)])
				draw_colored_polygon(tri, accent)
				draw_line(c + Vector2(-17, -2), c + Vector2(17, -2), Color("#FFE0B2"), 2.4)
			"VOLT":
				draw_polyline(PackedVector2Array([
					c + Vector2(-8, -14), c + Vector2(6, -2), c + Vector2(-5, 2), c + Vector2(10, 14)
				]), accent, 3.6, true)
				draw_circle(c, 5.0, Color("#E0FFFF"))
			"CRYO":
				var hex := PackedVector2Array()
				for k in range(6):
					var a := float(k) / 6.0 * TAU - PI * 0.5
					hex.append(c + Vector2(cos(a) * 14.0, sin(a) * 14.0))
				draw_colored_polygon(hex, accent)
				draw_circle(c, 4.0, Color("#FFFFFF"))
			_:
				draw_rect(Rect2(c + Vector2(-12, -10), Vector2(24, 20)), accent)
				draw_line(c + Vector2(-14, 8), c + Vector2(15, -14), Color("#FFF2C2"), 3.0)
	elif cat == "SLAB_RUNE":
		draw_colored_polygon(PackedVector2Array([
			c + Vector2(0, -13), c + Vector2(20, 0), c + Vector2(0, 13), c + Vector2(-20, 0)
		]), Color("#232B3A"))
		draw_circle(c, 6.0, accent)
	else:
		# Spell / Shift emblem
		draw_arc(c, 13.0, 0.0, TAU, 20, accent, 2.5, true)
		draw_colored_polygon(PackedVector2Array([
			c + Vector2(0, -10), c + Vector2(10, 0), c + Vector2(0, 10), c + Vector2(-10, 0)
		]), accent.lightened(0.2))
