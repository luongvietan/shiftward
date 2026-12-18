class_name JuiceController
extends Node2D
## Handles Game Feel ("Juice") for SHIFTWARD:
## - Tiered feedback bundles (SMALL / MEDIUM / LARGE) via feedback(tier, pos, color)
## - Non-stacking hit-stop freeze frames (single shared deadline)
## - Trauma-based camera shake with continuous shake_strength (0..1) and exact rest-state snap
## - Real-time decaying camera micro-zoom punch (zoom_offset) even during hit-stop
## - WCAG 2.3.1 flash cap (<= 3 large flashes per rolling 1.0s) & reduce_flashing accessibility mode
## - Overclock streak popup tracker with TRANS_BACK overshoot pop-in easing
## - Crisp floating combat text popups, procedural canvas particle bursts, and shockwave rings

enum FeedbackTier { SMALL, MEDIUM, LARGE }

const MAX_FLASHES_PER_WINDOW: int = 3
const FLASH_WINDOW_SEC: float = 1.0
const REDUCED_FLASH_ALPHA_CAP: float = 0.35
const OVERCLOCK_STREAK_WINDOW_SEC: float = 12.0
const ZOOM_PUNCH_LARGE: float = 0.032
const ZOOM_OFFSET_MAX: float = 0.048
const ZOOM_DECAY_RATE: float = 11.0
const ZOOM_SNAP_EPS: float = 0.0004
const TRAUMA_DECAY_RATE: float = 2.15
const TRAUMA_SNAP_EPS: float = 0.001

var shake_enabled: bool = true:
	set(value):
		shake_enabled = value
		if not shake_enabled:
			shake_offset = Vector2.ZERO

var shake_strength: float = 1.0:
	set(value):
		if not is_finite(value):
			return
		shake_strength = clampf(value, 0.0, 1.0)
		if shake_strength <= 0.0:
			shake_offset = Vector2.ZERO

var reduce_flashing: bool = false:
	set(value):
		reduce_flashing = value
		if reduce_flashing:
			danger_vignette = minf(danger_vignette, REDUCED_FLASH_ALPHA_CAP)

var trauma: float = 0.0
var shake_offset: Vector2 = Vector2.ZERO
var zoom_offset: float = 0.0
var hit_stop_remaining: float = 0.0
var slowmo_vignette: float = 0.0
var danger_vignette: float = 0.0

var _popups: Array[Dictionary] = []
var _particles: Array[Dictionary] = []
var _rings: Array[Dictionary] = []
var _shake_time: float = 0.0
var _elapsed_time: float = 0.0
var _flash_timestamps: Array[float] = []
var _overclock_streak: int = 0
var _overclock_streak_timer: float = 0.0
var _popup_lane_idx: int = 0
var _font: Font


func _ready() -> void:
	_font = ShiftwardTheme.get_font_bold()
	z_index = 90


func _exit_tree() -> void:
	reset_all()


func feedback(tier: int, pos: Vector2, color: Color = Color.WHITE) -> void:
	var fx_color := _soften_flash_color(color) if reduce_flashing else color
	match tier:
		FeedbackTier.SMALL:
			add_trauma(0.12)
			spawn_burst(pos, fx_color, 3, 28.0, 88.0, 2.0, 3.8, 0.28, 70.0)
		FeedbackTier.MEDIUM:
			add_trauma(0.34)
			trigger_hit_stop(0.045)
			spawn_burst(pos, fx_color, 10, 48.0, 150.0, 2.5, 5.2, 0.42, 110.0)
		FeedbackTier.LARGE:
			add_trauma(0.78)
			trigger_hit_stop(0.105)
			spawn_burst(pos, fx_color, 24, 72.0, 225.0, 3.0, 6.8, 0.56, 130.0)
			spawn_shockwave_ring(pos, fx_color, 150.0, 0.54, 6.5)
			zoom_offset = clampf(maxf(zoom_offset, ZOOM_PUNCH_LARGE), 0.0, ZOOM_OFFSET_MAX)


func add_trauma(amount: float) -> void:
	if not shake_enabled or not is_finite(amount):
		return
	trauma = clampf(trauma + maxf(0.0, amount), 0.0, 1.0)


func trigger_hit_stop(duration_sec: float) -> void:
	if not is_finite(duration_sec) or duration_sec <= 0.0:
		return
	if hit_stop_remaining > 0.0 and duration_sec <= hit_stop_remaining:
		return
	hit_stop_remaining = maxf(hit_stop_remaining, duration_sec)


func is_hit_stopped() -> bool:
	return hit_stop_remaining > 0.0


func trigger_danger_flash(strength: float = 0.85) -> void:
	if not is_finite(strength):
		return
	var clamped := clampf(strength, 0.0, 1.0)
	if clamped <= 0.0:
		return
	_prune_flash_timestamps()
	if _flash_timestamps.size() >= MAX_FLASHES_PER_WINDOW:
		return
	_flash_timestamps.append(_elapsed_time)
	if reduce_flashing:
		clamped = minf(clamped * 0.5, REDUCED_FLASH_ALPHA_CAP)
	danger_vignette = maxf(danger_vignette, clamped)


func record_overclock_streak(pos: Vector2, mult: float) -> void:
	if not is_finite(mult):
		return
	_overclock_streak += 1
	_overclock_streak_timer = OVERCLOCK_STREAK_WINDOW_SEC
	var loc_n := CardWidget._get_autoload("Loc")
	var label := ""
	if _overclock_streak >= 2:
		label = String(loc_n.tf("call_overclock_chain", [mult, _overclock_streak])) if loc_n != null else ("OVERCLOCK ×%.1f! · CHAIN #%d!" % [mult, _overclock_streak])
	else:
		label = String(loc_n.tf("call_overclock_mult", [mult])) if loc_n != null else ("OVERCLOCK ×%.1f!" % mult)
	var col := ShiftwardTheme.COL_BRASS if reduce_flashing else ShiftwardTheme.COL_AMBER_LIGHT
	spawn_big_callout(pos, label, col, 1.45, 36.0, 1.35, true)


func spawn_big_callout(pos: Vector2, text: String, color: Color, scale_val: float = 1.25, rise: float = 34.0, life: float = 1.35, pop_back: bool = false) -> void:
	## Spawns a prominent center/world callout banner while auto-staggering vertically
	## so simultaneous Boss Warnings, Boss Shattered, and Overclock banners NEVER overlap!
	if _popups.size() > 70:
		_popups.pop_front()
	var target_x := clampf(pos.x, 260.0, 1020.0)
	var base_y := clampf(pos.y, 128.0, 320.0)
	var chosen_y := base_y
	var offsets := [0.0, 38.0, -38.0, 76.0, -76.0, 114.0, -114.0]
	for off in offsets:
		var cand_y := clampf(base_y + float(off), 128.0, 320.0)
		var collides := false
		for p in _popups:
			if not bool(p.get("is_big", false)) and float(p.get("scale", 1.0)) < 1.15:
				continue
			var ppos: Vector2 = Vector2(p["pos"])
			if absf(ppos.x - target_x) > 460.0:
				continue
			var pt := clampf(float(p["age"]) / maxf(0.01, float(p["life"])), 0.0, 1.0)
			var p_cur_y := ppos.y - float(p["rise"]) * (1.0 - pow(1.0 - pt, 2.5))
			if absf(cand_y - ppos.y) < 34.0 or absf(cand_y - p_cur_y) < 34.0:
				collides = true
				break
		if not collides:
			chosen_y = cand_y
			break
	_popups.append({
		"pos": Vector2(target_x, chosen_y),
		"text": text,
		"color": color,
		"scale": scale_val,
		"rise": rise,
		"age": 0.0,
		"life": life,
		"pop_back": pop_back,
		"is_big": true,
	})


func reset_all() -> void:
	hit_stop_remaining = 0.0
	trauma = 0.0
	shake_offset = Vector2.ZERO
	zoom_offset = 0.0
	slowmo_vignette = 0.0
	danger_vignette = 0.0
	_shake_time = 0.0
	_overclock_streak = 0
	_overclock_streak_timer = 0.0
	_flash_timestamps.clear()
	_popups.clear()
	_particles.clear()
	_rings.clear()
	if is_inside_tree():
		queue_redraw()


func _prune_flash_timestamps() -> void:
	var cutoff := _elapsed_time - FLASH_WINDOW_SEC - 0.000001
	var kept: Array[float] = []
	for ts in _flash_timestamps:
		if ts >= cutoff:
			kept.append(ts)
	_flash_timestamps = kept


func _soften_flash_color(color: Color) -> Color:
	var luma := color.r * 0.299 + color.g * 0.587 + color.b * 0.114
	if luma > 0.65:
		var warm_muted := Color(0.78, 0.58, 0.24, color.a)
		return color.lerp(warm_muted, 0.55)
	return color


func spawn_popup(pos: Vector2, text: String, color: Color, scale_val: float = 1.0, rise: float = 34.0, life: float = 0.85) -> void:
	if _popups.size() > 70:
		_popups.pop_front()
	const LANES: Array[float] = [0.0, -16.0, 16.0, -8.0, 8.0]
	var lane_x: float = LANES[_popup_lane_idx % LANES.size()]
	_popup_lane_idx = (_popup_lane_idx + 1) % LANES.size()
	_popups.append({
		"pos": pos + Vector2(lane_x, randf_range(-5.0, 3.0)),
		"text": text,
		"color": color,
		"scale": scale_val,
		"rise": rise,
		"age": 0.0,
		"life": life,
		"pop_back": false,
		"is_big": scale_val >= 1.2,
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
	if not is_finite(raw_dt):
		return
	var dt := maxf(0.0, raw_dt)
	_elapsed_time += dt
	_prune_flash_timestamps()

	if hit_stop_remaining > 0.0:
		hit_stop_remaining = maxf(0.0, hit_stop_remaining - dt)

	if danger_vignette > 0.0:
		danger_vignette = maxf(0.0, danger_vignette - dt * 1.6)

	if _overclock_streak_timer > 0.0:
		_overclock_streak_timer = maxf(0.0, _overclock_streak_timer - dt)
		if _overclock_streak_timer <= 0.0:
			_overclock_streak = 0

	if zoom_offset != 0.0:
		zoom_offset = lerpf(zoom_offset, 0.0, 1.0 - exp(-ZOOM_DECAY_RATE * dt))
		if absf(zoom_offset) < ZOOM_SNAP_EPS:
			zoom_offset = 0.0

	_shake_time += dt * 42.0
	if trauma > 0.0:
		trauma = maxf(0.0, trauma - dt * TRAUMA_DECAY_RATE)
		if trauma <= TRAUMA_SNAP_EPS:
			trauma = 0.0
			shake_offset = Vector2.ZERO
		else:
			var effective_strength := clampf(shake_strength, 0.0, 1.0) if shake_enabled else 0.0
			if effective_strength <= 0.0:
				shake_offset = Vector2.ZERO
			else:
				var mag := trauma * trauma * 11.0 * effective_strength
				shake_offset = Vector2(
					sin(_shake_time * 1.7 + 0.3) * mag,
					cos(_shake_time * 2.3 + 1.1) * mag * 0.78
				)
	else:
		shake_offset = Vector2.ZERO

	# Update popups
	for i in range(_popups.size() - 1, -1, -1):
		var p: Dictionary = _popups[i]
		p["age"] = float(p["age"]) + dt
		if float(p["age"]) >= float(p["life"]):
			_popups.remove_at(i)

	# Update particles
	for i in range(_particles.size() - 1, -1, -1):
		var pt: Dictionary = _particles[i]
		pt["age"] = float(pt["age"]) + dt
		if float(pt["age"]) >= float(pt["life"]):
			_particles.remove_at(i)
			continue
		var v: Vector2 = pt["vel"]
		v.y += float(pt["gravity"]) * dt
		v *= pow(0.25, dt)
		pt["vel"] = v
		pt["pos"] = Vector2(pt["pos"]) + v * dt

	# Update rings
	for i in range(_rings.size() - 1, -1, -1):
		var r: Dictionary = _rings[i]
		r["age"] = float(r["age"]) + dt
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
		var ring_alpha_peak := REDUCED_FLASH_ALPHA_CAP if reduce_flashing else 0.88
		col.a = (1.0 - t) * ring_alpha_peak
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
		var pop_scale := 1.18 - 0.18 * minf(1.0, t * 4.0)
		if bool(p.get("pop_back", false)):
			var pt_in := clampf(float(p["age"]) / 0.22, 0.0, 1.0)
			var c1 := 1.70158
			var c3 := c1 + 1.0
			var inv := pt_in - 1.0
			pop_scale = maxf(0.4, 1.0 + c3 * inv * inv * inv + c1 * inv * inv)
		var fsize := maxi(1, int(round(15.0 * float(p["scale"]) * pop_scale)))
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
