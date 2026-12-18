class_name JuiceController
extends Node2D
## Handles Game Feel ("Juice") for SHIFTWARD:
## - Hit-Stop freeze frames (45ms Overclock / 80ms Boss Slam / 25ms Merge)
## - Trauma-based camera / viewport shake (with accessibility toggle)
## - Crisp floating combat text popups (damage, OVERCLOCK x3.0!, MERGE Lv2!, BLOCKED!)
## - Lightweight procedural canvas particle bursts (obsidian dust, ember sparks, ice shards, overclock rings)

var shake_enabled: bool = true
var trauma: float = 0.0
var shake_offset: Vector2 = Vector2.ZERO
var hit_stop_remaining: float = 0.0
var slowmo_vignette: float = 0.0
var danger_vignette: float = 0.0

var _popups: Array[Dictionary] = []
var _particles: Array[Dictionary] = []
var _rings: Array[Dictionary] = []
var _shake_time: float = 0.0
var _font: Font


func _ready() -> void:
	_font = ShiftwardTheme.get_font_bold()
	z_index = 90


func add_trauma(amount: float) -> void:
	if not shake_enabled:
		return
	trauma = clampf(trauma + amount, 0.0, 1.0)


func trigger_hit_stop(duration_sec: float) -> void:
	hit_stop_remaining = maxf(hit_stop_remaining, duration_sec)


func is_hit_stopped() -> bool:
	return hit_stop_remaining > 0.0


func trigger_danger_flash(strength: float = 0.85) -> void:
	danger_vignette = maxf(danger_vignette, strength)


func spawn_popup(pos: Vector2, text: String, color: Color, scale_val: float = 1.0, rise: float = 34.0, life: float = 0.85) -> void:
	if _popups.size() > 70:
		_popups.pop_front()
	_popups.append({
		"pos": pos + Vector2(randf_range(-10.0, 10.0), randf_range(-6.0, 4.0)),
		"text": text,
		"color": color,
		"scale": scale_val,
		"rise": rise,
		"age": 0.0,
		"life": life,
	})


func spawn_burst(pos: Vector2, color: Color, count: int = 12, speed_min: float = 45.0, speed_max: float = 165.0, size_min: float = 2.5, size_max: float = 5.5, life: float = 0.45, gravity: float = 120.0) -> void:
	for _i in range(count):
		if _particles.size() > 260:
			_particles.pop_front()
		var ang := randf() * TAU
		var spd := randf_range(speed_min, speed_max)
		_particles.append({
			"pos": pos,
			"vel": Vector2(cos(ang) * spd, sin(ang) * spd - 24.0),
			"color": color,
			"size": randf_range(size_min, size_max),
			"age": 0.0,
			"life": life * randf_range(0.75, 1.2),
			"gravity": gravity,
			"diamond": randf() > 0.4,
		})


func spawn_shockwave_ring(pos: Vector2, color: Color, max_radius: float = 135.0, life: float = 0.52, width: float = 6.0) -> void:
	_rings.append({
		"pos": pos,
		"color": color,
		"max_radius": max_radius,
		"age": 0.0,
		"life": life,
		"width": width,
	})


func update_juice(raw_dt: float) -> void:
	if hit_stop_remaining > 0.0:
		hit_stop_remaining = maxf(0.0, hit_stop_remaining - raw_dt)

	if danger_vignette > 0.0:
		danger_vignette = maxf(0.0, danger_vignette - raw_dt * 1.6)

	_shake_time += raw_dt * 42.0
	if trauma > 0.0:
		trauma = maxf(0.0, trauma - raw_dt * 2.15)
		var mag := trauma * trauma * 11.0
		shake_offset = Vector2(
			sin(_shake_time * 1.7 + 0.3) * mag,
			cos(_shake_time * 2.3 + 1.1) * mag * 0.78
		)
	else:
		shake_offset = Vector2.ZERO

	# Update popups
	for i in range(_popups.size() - 1, -1, -1):
		var p: Dictionary = _popups[i]
		p["age"] = float(p["age"]) + raw_dt
		if float(p["age"]) >= float(p["life"]):
			_popups.remove_at(i)

	# Update particles
	for i in range(_particles.size() - 1, -1, -1):
		var pt: Dictionary = _particles[i]
		pt["age"] = float(pt["age"]) + raw_dt
		if float(pt["age"]) >= float(pt["life"]):
			_particles.remove_at(i)
			continue
		var v: Vector2 = pt["vel"]
		v.y += float(pt["gravity"]) * raw_dt
		v *= pow(0.25, raw_dt)
		pt["vel"] = v
		pt["pos"] = Vector2(pt["pos"]) + v * raw_dt

	# Update rings
	for i in range(_rings.size() - 1, -1, -1):
		var r: Dictionary = _rings[i]
		r["age"] = float(r["age"]) + raw_dt
		if float(r["age"]) >= float(r["life"]):
			_rings.remove_at(i)

	queue_redraw()


func _draw() -> void:
	# 1. Shockwave rings
	for r in _rings:
		var t := clampf(float(r["age"]) / maxf(0.01, float(r["life"])), 0.0, 1.0)
		var eased := 1.0 - pow(1.0 - t, 3.0)
		var rad := lerpf(12.0, float(r["max_radius"]), eased)
		var col: Color = r["color"]
		col.a = (1.0 - t) * 0.88
		var w := maxf(1.2, float(r["width"]) * (1.0 - t * 0.7))
		# Isometric squashed ring (2:1 aspect!)
		var pts := PackedVector2Array()
		var segs := 36
		var center: Vector2 = r["pos"]
		for s in range(segs + 1):
			var a := float(s) / float(segs) * TAU
			pts.append(center + Vector2(cos(a) * rad, sin(a) * rad * 0.52))
		draw_polyline(pts, col, w, true)

	# 2. Particles
	for pt in _particles:
		var t := clampf(float(pt["age"]) / maxf(0.01, float(pt["life"])), 0.0, 1.0)
		var col: Color = pt["color"]
		col.a = 1.0 - t * t
		var sz := float(pt["size"]) * (1.0 - t * 0.5)
		var pos: Vector2 = pt["pos"]
		if bool(pt["diamond"]):
			var poly := PackedVector2Array([
				pos + Vector2(0, -sz),
				pos + Vector2(sz, 0),
				pos + Vector2(0, sz),
				pos + Vector2(-sz, 0),
			])
			draw_colored_polygon(poly, col)
		else:
			draw_circle(pos, sz * 0.85, col)

	# 3. Floating popups
	if _font == null:
		return
	for p in _popups:
		var t := clampf(float(p["age"]) / maxf(0.01, float(p["life"])), 0.0, 1.0)
		var ease_out := 1.0 - pow(1.0 - t, 2.5)
		var pos: Vector2 = Vector2(p["pos"]) + Vector2(0.0, -float(p["rise"]) * ease_out)
		var fsize := int(round(15.0 * float(p["scale"]) * (1.18 - 0.18 * minf(1.0, t * 4.0))))
		var text: String = String(p["text"])
		var col: Color = p["color"]
		var alpha := 1.0 if t < 0.65 else clampf((1.0 - t) / 0.35, 0.0, 1.0)
		col.a = alpha
		var shadow := Color(0.04, 0.05, 0.08, alpha * 0.92)
		var sz := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize)
		var draw_pos := Vector2(pos.x - sz.x * 0.5, pos.y)
		draw_string(_font, draw_pos + Vector2(1.5, 1.5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, shadow)
		draw_string(_font, draw_pos + Vector2(-1.0, -1.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, shadow)
		draw_string(_font, draw_pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, col)
