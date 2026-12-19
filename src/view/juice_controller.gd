class_name JuiceController
extends Node2D
## Handles Game Feel ("Juice") and accessibility caps for SHIFTWARD:
## - Single-owner overlapping-safe Engine.time_scale hit-stop & cut-in dilation (real time)
## - Trauma^2 layered-sine camera shake & roll with exact rest-state snap
## - Real-time decaying camera micro-zoom punch gated by reduce_camera_motion
## - Centralized WCAG 2.3.1 flash cap (<= 3 large flashes per rolling 1.0s real-time window)
## - Zero-drift visual squash/stretch helper (pop_visual_scale) with exit/reset restoration
## - Fanned non-overlapping popups, overclock streak callouts, particles, and shockwave rings

enum FeedbackTier { SMALL, MEDIUM, LARGE }

const MAX_OFFSET_PX: Vector2 = Vector2(10.0, 7.5)
const MAX_ROLL_RAD: float = 0.032
const TRAUMA_DECAY_RATE: float = 1.8
const TRAUMA_SNAP_EPS: float = 0.001
const SHAKE_TIME_SCALE: float = 1.6
const SHAKE_SEED_X: float = 0.37
const SHAKE_SEED_Y: float = 2.19
const SHAKE_SEED_ROLL: float = 4.81

const MAX_HIT_STOP_SEC: float = 0.15
const DEFAULT_HIT_STOP_SLOW: float = 0.05
const DEFAULT_CUTIN_FREEZE_SEC: float = 0.45
const DEFAULT_CUTIN_SLOW: float = 0.08
const MAX_CUTIN_FREEZE_SEC: float = 0.55
const MAX_REAL_DT_SEC: float = 0.1

const MAX_FLASHES_PER_WINDOW: int = 3
const FLASH_WINDOW_USEC: int = 1_000_000
const REDUCED_FLASH_ALPHA_CAP: float = 0.35
const DANGER_DECAY_RATE: float = 1.6

const OVERCLOCK_STREAK_WINDOW_SEC: float = 12.0
const OVERCLOCK_BANNER_Y: float = 120.0
const ZOOM_PUNCH_LARGE: float = 0.032
const ZOOM_OFFSET_MAX: float = 0.048
const ZOOM_DECAY_RATE: float = 11.0
const ZOOM_SNAP_EPS: float = 0.0004

const MAX_POPUPS: int = 70
const MAX_DAMAGE_POPUPS: int = 6
const DAMAGE_COALESCE_WINDOW_SEC: float = 0.22
const POPUP_INT_COALESCE_WINDOW_SEC: float = 0.20
const DAMAGE_COALESCE_RADIUS_PX: float = 28.0
const DAMAGE_COALESCE_LIFE_REFRESH_SEC: float = 0.18
const DAMAGE_COALESCE_MAX_LIFE_SEC: float = 1.10
const DAMAGE_PUNCH_DURATION_SEC: float = 0.14
const DAMAGE_PUNCH_PEAK_SCALE: float = 1.22
const PARTICLE_ALPHA_CAP: float = 0.62
const MAX_PARTICLES: int = 260
const POPUP_BASE_FONT_SIZE: float = 15.0
const POPUP_RING_ASPECT: float = 0.52
const POPUP_MIN_SEP_X: float = 42.0
const POPUP_MIN_SEP_Y: float = 24.0
const PLAYFIELD_MIN_Y: float = 92.0
const PLAYFIELD_DOCK_RESERVE_H: float = 180.0
const CALLOUT_MIN_X: float = 260.0
const CALLOUT_MAX_X: float = 1020.0
const CALLOUT_MIN_Y: float = 116.0
const CALLOUT_MAX_Y: float = 340.0
const CALLOUT_MIN_SPACING_Y: float = 34.0
const CALLOUT_X_WINDOW: float = 460.0

const POPUP_STAGGER_OFFSETS: Array[Vector2] = [
	Vector2(0.0, 0.0),
	Vector2(0.0, -24.0),
	Vector2(40.0, 0.0),
	Vector2(-40.0, 0.0),
	Vector2(40.0, -24.0),
	Vector2(-40.0, -24.0),
	Vector2(0.0, -48.0),
	Vector2(80.0, 0.0),
	Vector2(-80.0, 0.0),
	Vector2(0.0, 24.0),
	Vector2(40.0, 24.0),
	Vector2(-40.0, 24.0),
	Vector2(80.0, -24.0),
	Vector2(-80.0, -24.0),
	Vector2(80.0, 24.0),
	Vector2(-80.0, 24.0),
	Vector2(0.0, -72.0),
	Vector2(40.0, -48.0),
	Vector2(-40.0, -48.0),
	Vector2(120.0, 0.0),
	Vector2(-120.0, 0.0),
	Vector2(0.0, 48.0),
	Vector2(80.0, -48.0),
	Vector2(-80.0, -48.0),
	Vector2(0.0, -96.0),
	Vector2(48.0, -72.0),
	Vector2(-48.0, -72.0),
	Vector2(0.0, 72.0),
	Vector2(64.0, 48.0),
	Vector2(-64.0, 48.0),
]

const REST_SCALE_META: StringName = &"_juice_rest_scale"
const POP_TWEEN_META: StringName = &"_juice_pop_tween"
const POP_EXIT_CB_META: StringName = &"_juice_pop_exit_cb"

const POPUP_LANES: Array[float] = [0.0, -18.0, 18.0, -9.0, 9.0, -28.0, 28.0]
const CALLOUT_Y_OFFSETS: Array[float] = [0.0, 38.0, -38.0, 76.0, -76.0, 114.0, -114.0]

var shake_enabled: bool = true:
	set(value):
		shake_enabled = value
		if not shake_enabled:
			_clear_shake_state()

var shake_strength: float = 1.0:
	set(value):
		if not is_finite(value):
			return
		shake_strength = clampf(value, 0.0, 1.0)
		if shake_strength <= 0.0:
			_clear_shake_state()

var reduce_flashing: bool = false:
	set(value):
		reduce_flashing = value
		if reduce_flashing:
			danger_vignette = minf(danger_vignette, REDUCED_FLASH_ALPHA_CAP)

var reduce_camera_motion: bool = false:
	set(value):
		reduce_camera_motion = value
		if reduce_camera_motion:
			shake_roll = 0.0
			zoom_offset = 0.0

var manual_clock: bool = false
var trauma: float = 0.0
var shake_offset: Vector2 = Vector2.ZERO
var shake_roll: float = 0.0
var zoom_offset: float = 0.0
var hit_stop_remaining: float = 0.0
var slowmo_vignette: float = 0.0
var danger_vignette: float = 0.0

var exclusion_rects: Array[Rect2] = []
var callout_ceiling_y: float = PLAYFIELD_MIN_Y
var _popups: Array[Dictionary] = []
var _particles: Array[Dictionary] = []
var _rings: Array[Dictionary] = []
var _shake_time: float = 0.0
var _last_tick_usec: int = 0
var _last_process_frame: int = -1
var _last_update_frame: int = -1
var _hit_stop_until_usec: int = 0
var _hit_stop_prev_time_scale: float = 1.0
var _flash_timestamps_usec: Array[int] = []
var _overclock_streak: int = 0
var _overclock_streak_timer: float = 0.0
var _popup_lane_idx: int = 0
var _active_pop_targets: Array[WeakRef] = []
var _font: Font


func _enter_tree() -> void:
	_last_tick_usec = Time.get_ticks_usec()
	_last_process_frame = -1
	_last_update_frame = -1


func _ready() -> void:
	_font = ShiftwardTheme.get_font_bold()
	z_index = 90


func _exit_tree() -> void:
	reset_all()


func _process(_delta: float) -> void:
	var now_usec := Time.get_ticks_usec()
	_sync_hit_stop_deadline(now_usec)
	if manual_clock:
		return
	var cur_frame := Engine.get_process_frames()
	_last_process_frame = cur_frame
	if _last_tick_usec == 0:
		_last_tick_usec = now_usec
	var real_dt := clampf(float(now_usec - _last_tick_usec) / 1_000_000.0, 0.0, MAX_REAL_DT_SEC)
	_last_tick_usec = now_usec
	if _last_update_frame == cur_frame:
		return
	_step_realtime(real_dt, now_usec)


func feedback(tier: int, pos: Vector2, color: Color = Color.WHITE, options: Dictionary = {}) -> void:
	var fx_color := _soften_flash_color(color) if reduce_flashing else color
	var skip_stop := bool(options.get("skip_hit_stop", false))
	var no_zoom := bool(options.get("no_zoom", false))
	var has_trauma := options.has("trauma") and typeof(options["trauma"]) in [TYPE_INT, TYPE_FLOAT] and is_finite(float(options["trauma"]))
	var has_particles := options.has("particles") and typeof(options["particles"]) in [TYPE_INT, TYPE_FLOAT] and is_finite(float(options["particles"]))
	var has_hit_stop := options.has("hit_stop") and typeof(options["hit_stop"]) in [TYPE_INT, TYPE_FLOAT] and is_finite(float(options["hit_stop"]))

	match tier:
		FeedbackTier.SMALL:
			add_trauma(float(options["trauma"]) if has_trauma else 0.12)
			var count := maxi(0, int(clampf(float(options["particles"]), 0.0, float(MAX_PARTICLES)))) if has_particles else 3
			spawn_burst(pos, fx_color, count, 28.0, 88.0, 2.0, 3.8, 0.28, 70.0)
		FeedbackTier.MEDIUM:
			add_trauma(float(options["trauma"]) if has_trauma else 0.36)
			if not skip_stop:
				var stop_dur := float(options["hit_stop"]) if has_hit_stop else 0.048
				trigger_hit_stop(stop_dur, DEFAULT_HIT_STOP_SLOW, bool(options.get("skip_if_active", true)))
			var count := maxi(0, int(clampf(float(options["particles"]), 0.0, float(MAX_PARTICLES)))) if has_particles else 10
			spawn_burst(pos, fx_color, count, 48.0, 150.0, 2.5, 5.2, 0.42, 110.0)
		FeedbackTier.LARGE:
			add_trauma(float(options["trauma"]) if has_trauma else 0.78)
			if not skip_stop:
				var stop_dur := float(options["hit_stop"]) if has_hit_stop else 0.11
				trigger_hit_stop(stop_dur, DEFAULT_HIT_STOP_SLOW, bool(options.get("skip_if_active", false)))
			var count := maxi(0, int(clampf(float(options["particles"]), 0.0, float(MAX_PARTICLES)))) if has_particles else 24
			spawn_burst(pos, fx_color, count, 72.0, 225.0, 3.0, 6.8, 0.56, 130.0)
			spawn_shockwave_ring(pos, fx_color, 150.0, 0.54, 6.5)
			if not no_zoom:
				trigger_zoom_punch(ZOOM_PUNCH_LARGE)


func add_trauma(amount: float) -> void:
	if not shake_enabled or shake_strength <= 0.0 or not is_finite(amount) or amount <= 0.0:
		return
	if trauma <= 0.0:
		_last_tick_usec = Time.get_ticks_usec()
	trauma = minf(trauma + amount, 1.0)


func trigger_zoom_punch(amount: float = ZOOM_PUNCH_LARGE) -> void:
	if reduce_camera_motion or not is_finite(amount) or amount <= 0.0:
		return
	zoom_offset = clampf(maxf(zoom_offset, amount), 0.0, ZOOM_OFFSET_MAX)


func trigger_hit_stop(duration_sec: float, slow_scale: float = DEFAULT_HIT_STOP_SLOW, skip_if_active: bool = false) -> void:
	if not is_finite(duration_sec) or duration_sec <= 0.0 or not is_finite(slow_scale):
		return
	if not is_inside_tree():
		return
	var capped_duration := minf(duration_sec, MAX_HIT_STOP_SEC)
	var now_usec := Time.get_ticks_usec()
	if _hit_stop_until_usec > 0 and now_usec >= _hit_stop_until_usec:
		_restore_hit_stop()
	if skip_if_active and _hit_stop_until_usec > 0:
		return
	_apply_time_scale_freeze(capped_duration, slow_scale, now_usec)


func begin_cutin_freeze(duration_sec: float = DEFAULT_CUTIN_FREEZE_SEC, slow_scale: float = DEFAULT_CUTIN_SLOW) -> void:
	if not is_finite(duration_sec) or duration_sec <= 0.0 or not is_finite(slow_scale):
		return
	if not is_inside_tree():
		return
	var capped_duration := minf(duration_sec, MAX_CUTIN_FREEZE_SEC)
	_apply_time_scale_freeze(capped_duration, slow_scale, Time.get_ticks_usec())


func cancel_hit_stop() -> void:
	_restore_hit_stop()


func is_hit_stopped() -> bool:
	if _hit_stop_until_usec > 0 and Time.get_ticks_usec() >= _hit_stop_until_usec:
		_restore_hit_stop()
	return _hit_stop_until_usec > 0


func try_consume_large_flash() -> bool:
	var now_usec := Time.get_ticks_usec()
	_prune_flash_timestamps(now_usec)
	if _flash_timestamps_usec.size() >= MAX_FLASHES_PER_WINDOW:
		return false
	_flash_timestamps_usec.append(now_usec)
	return true


func get_recent_large_flash_count() -> int:
	_prune_flash_timestamps(Time.get_ticks_usec())
	return _flash_timestamps_usec.size()


func trigger_danger_flash(strength: float = 0.85) -> void:
	if not is_finite(strength):
		return
	var clamped := clampf(strength, 0.0, 1.0)
	if clamped <= 0.0:
		return
	if not try_consume_large_flash():
		return
	if reduce_flashing:
		clamped = minf(clamped * 0.45, REDUCED_FLASH_ALPHA_CAP)
	danger_vignette = maxf(danger_vignette, clamped)


func pop_visual_scale(
	target: CanvasItem,
	squash_mult: Vector2 = Vector2(1.22, 0.82),
	duration_sec: float = 0.18,
	ignore_time_scale: bool = true
) -> Tween:
	if target == null or not is_instance_valid(target) or not target.is_inside_tree():
		return null
	if not (target is Node2D or target is Control):
		return null
	if not is_finite(duration_sec) or duration_sec <= 0.0 or not is_finite(squash_mult.x) or not is_finite(squash_mult.y):
		return null

	var existing_tween: Tween = (target.get_meta(POP_TWEEN_META) as Tween) if target.has_meta(POP_TWEEN_META) else null
	if existing_tween != null and existing_tween.is_valid() and target.has_meta(REST_SCALE_META):
		existing_tween.kill()
	else:
		if existing_tween != null and existing_tween.is_valid():
			existing_tween.kill()
		target.set_meta(REST_SCALE_META, _get_item_scale(target))

	var rest_scale: Vector2 = target.get_meta(REST_SCALE_META)
	_set_item_scale(target, rest_scale * squash_mult)

	var need_exit_connect := true
	if target.has_meta(POP_EXIT_CB_META):
		var stored_cb: Variant = target.get_meta(POP_EXIT_CB_META)
		if stored_cb is Callable:
			var cb: Callable = stored_cb
			if cb.is_valid() and cb.get_object() == self and target.tree_exiting.is_connected(cb):
				need_exit_connect = false
			else:
				if cb.is_valid() and target.tree_exiting.is_connected(cb):
					target.tree_exiting.disconnect(cb)
				target.remove_meta(POP_EXIT_CB_META)
		else:
			target.remove_meta(POP_EXIT_CB_META)
	if need_exit_connect:
		var exit_cb := _on_pop_target_exiting.bind(weakref(target))
		target.set_meta(POP_EXIT_CB_META, exit_cb)
		target.tree_exiting.connect(exit_cb, CONNECT_ONE_SHOT)

	var tween := target.create_tween()
	if tween == null:
		_restore_pop_target(target)
		return null
	tween.set_ignore_time_scale(ignore_time_scale)
	tween.tween_property(target, "scale", rest_scale, duration_sec).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	target.set_meta(POP_TWEEN_META, tween)
	_track_pop_target(target)
	tween.finished.connect(_on_pop_tween_finished.bind(weakref(target), tween))
	return tween


func record_overclock_streak(pos: Vector2, mult: float, spawn_callout: bool = true) -> void:
	if not is_finite(mult):
		return
	_overclock_streak += 1
	_overclock_streak_timer = OVERCLOCK_STREAK_WINDOW_SEC
	if not spawn_callout:
		return
	var loc_node := _get_loc()
	var label := ""
	if _overclock_streak >= 2:
		label = String(loc_node.tf("call_overclock_chain", [mult, _overclock_streak])) if loc_node != null else ("OVERCLOCK ×%.1f! · CHAIN #%d!" % [mult, _overclock_streak])
	else:
		label = String(loc_node.tf("call_overclock_mult", [mult])) if loc_node != null else ("OVERCLOCK ×%.1f!" % mult)
	var col := ShiftwardTheme.COL_BRASS if reduce_flashing else ShiftwardTheme.COL_AMBER_LIGHT
	spawn_big_callout(Vector2(pos.x, OVERCLOCK_BANNER_Y), label, col, 1.38, 6.0, 1.35, true)


func spawn_big_callout(
	pos: Vector2,
	text: String,
	color: Color,
	scale_val: float = 1.25,
	rise: float = 34.0,
	life: float = 1.35,
	pop_back: bool = false
) -> void:
	while _popups.size() >= MAX_POPUPS:
		_popups.pop_front()
	var font_sz := maxi(1, int(round(POPUP_BASE_FONT_SIZE * scale_val)))
	var est_h := float(font_sz) * 1.15
	var min_y := maxf(CALLOUT_MIN_Y, callout_ceiling_y + est_h)
	var target_x := clampf(pos.x, CALLOUT_MIN_X, CALLOUT_MAX_X)
	var base_y := clampf(pos.y, min_y, CALLOUT_MAX_Y)
	var chosen_y := base_y
	for offset_y in CALLOUT_Y_OFFSETS:
		var cand_y := clampf(base_y + offset_y, min_y, CALLOUT_MAX_Y)
		var cand_rect := _estimate_popup_rect(Vector2(target_x, cand_y), text, scale_val)
		var collides := false
		for ex_r in exclusion_rects:
			if ex_r.has_area() and cand_rect.intersects(ex_r.grow(4.0)):
				collides = true
				break
		if collides:
			continue
		for popup in _popups:
			if not bool(popup.get("is_big", false)) and float(popup.get("scale", 1.0)) < 1.15:
				continue
			var popup_pos := Vector2(popup["pos"])
			if absf(popup_pos.x - target_x) > CALLOUT_X_WINDOW:
				continue
			var progress := clampf(float(popup["age"]) / maxf(0.01, float(popup["life"])), 0.0, 1.0)
			var cur_y := popup_pos.y - float(popup["rise"]) * (1.0 - pow(1.0 - progress, 2.5))
			if absf(cand_y - popup_pos.y) < CALLOUT_MIN_SPACING_Y or absf(cand_y - cur_y) < CALLOUT_MIN_SPACING_Y:
				collides = true
				break
		if not collides:
			chosen_y = cand_y
			break
	var safe_rise := maxf(0.0, minf(rise, chosen_y - min_y))
	_popups.append({
		"pos": Vector2(target_x, chosen_y),
		"anchor_pos": Vector2(target_x, chosen_y),
		"text": text,
		"color": color,
		"scale": scale_val,
		"rise": safe_rise,
		"age": 0.0,
		"life": life,
		"pop_back": pop_back,
		"is_big": true,
	})


func reset_all() -> void:
	_restore_hit_stop()
	_restore_all_pop_targets()
	_clear_shake_state()
	zoom_offset = 0.0
	slowmo_vignette = 0.0
	danger_vignette = 0.0
	_shake_time = 0.0
	_overclock_streak = 0
	_overclock_streak_timer = 0.0
	_flash_timestamps_usec.clear()
	_popups.clear()
	_particles.clear()
	_rings.clear()
	if is_inside_tree():
		queue_redraw()


func _estimate_popup_rect(baseline_center: Vector2, text: String, scale_val: float) -> Rect2:
	var font_sz := maxi(1, int(round(POPUP_BASE_FONT_SIZE * scale_val)))
	var sz := Vector2(float(text.length() * font_sz) * 0.62, float(font_sz) * 1.15)
	if _font != null:
		sz = _font.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, font_sz)
	var h := maxf(sz.y, float(font_sz) * 1.12)
	return Rect2(baseline_center.x - sz.x * 0.5 - 3.0, baseline_center.y - h + 2.0, sz.x + 6.0, h + 3.0)


func _get_playfield_vp_size() -> Vector2:
	if is_inside_tree():
		var vp := get_viewport_rect().size
		if vp.x > 100.0 and vp.y > 100.0:
			return vp
	return Vector2(1280.0, 720.0)


func _find_non_overlapping_popup_pos(
	desired_pos: Vector2,
	text: String,
	scale_val: float,
	rise: float,
	avoid_rects: Array[Rect2],
	allow_near_dock: bool,
	ignore_index: int = -1
) -> Vector2:
	var vp := _get_playfield_vp_size()
	var est_r := _estimate_popup_rect(desired_pos, text, scale_val)
	var min_x := maxf(20.0, est_r.size.x * 0.5 + 8.0)
	var max_x := maxf(min_x, vp.x - est_r.size.x * 0.5 - 8.0)
	var min_y := PLAYFIELD_MIN_Y + est_r.size.y
	var max_y := (vp.y - 24.0) if allow_near_dock else maxf(min_y + 10.0, vp.y - PLAYFIELD_DOCK_RESERVE_H)
	var clamped_base := Vector2(clampf(desired_pos.x, min_x, max_x), clampf(desired_pos.y, min_y, max_y))

	var best_pos := clamped_base
	var best_penalty := INF
	var candidates: Array[Vector2] = []
	for off in POPUP_STAGGER_OFFSETS:
		candidates.append(Vector2(
			clampf(clamped_base.x + off.x, min_x, max_x),
			clampf(clamped_base.y + off.y, min_y, max_y)
		))
	# Add direct escape candidates outside any tall or clustered exclusion rects (e.g. Cut-In band or Spawn HP bars)
	for ex_r in avoid_rects:
		if not ex_r.has_area():
			continue
		var g_ex := ex_r.grow(4.0)
		if est_r.intersects(g_ex):
			var below_y := clampf(g_ex.end.y + est_r.size.y + 8.0, min_y, max_y)
			var above_y := clampf(g_ex.position.y - 8.0, min_y, max_y)
			var left_x := clampf(g_ex.position.x - est_r.size.x * 0.5 - 8.0, min_x, max_x)
			var right_x := clampf(g_ex.end.x + est_r.size.x * 0.5 + 8.0, min_x, max_x)
			candidates.append(Vector2(clamped_base.x, below_y))
			candidates.append(Vector2(clampf(clamped_base.x + 48.0, min_x, max_x), below_y))
			candidates.append(Vector2(clampf(clamped_base.x - 48.0, min_x, max_x), below_y))
			candidates.append(Vector2(clamped_base.x, above_y))
			candidates.append(Vector2(right_x, clamped_base.y))
			candidates.append(Vector2(left_x, clamped_base.y))
	for cand in candidates:
		var cand_rect := _estimate_popup_rect(cand, text, scale_val)
		var cand_top_rect := _estimate_popup_rect(cand + Vector2(0.0, -rise), text, scale_val)
		var penalty := 0.0
		for ex_r in avoid_rects:
			if not ex_r.has_area():
				continue
			var g_ex := ex_r.grow(3.0)
			var ov_a := cand_rect.intersection(g_ex)
			if ov_a.has_area():
				penalty += ov_a.size.x * ov_a.size.y * 10.0 + 1000.0
			var ov_b := cand_top_rect.intersection(g_ex)
			if ov_b.has_area():
				penalty += ov_b.size.x * ov_b.size.y * 4.0 + 400.0
		for ei in range(_popups.size()):
			if ei == ignore_index:
				continue
			var existing: Dictionary = _popups[ei]
			if bool(existing.get("is_big", false)):
				continue
			var ep: Vector2 = existing["pos"]
			var e_prog := clampf(float(existing["age"]) / maxf(0.01, float(existing["life"])), 0.0, 1.0)
			var e_cur := ep + Vector2(0.0, -float(existing["rise"]) * (1.0 - pow(1.0 - e_prog, 2.5)))
			var e_scale := float(existing["scale"])
			if bool(existing.get("is_dmg", false)) and float(existing.get("punch_age", 9.0)) < DAMAGE_PUNCH_DURATION_SEC:
				e_scale *= DAMAGE_PUNCH_PEAK_SCALE
			var e_rect := _estimate_popup_rect(ep, String(existing["text"]), e_scale)
			var e_cur_rect := _estimate_popup_rect(e_cur, String(existing["text"]), e_scale)
			if cand_rect.intersects(e_rect.grow(3.0)):
				var ov_s := cand_rect.intersection(e_rect.grow(3.0))
				penalty += ov_s.size.x * ov_s.size.y * 2.0 + 250.0
			if cand_rect.intersects(e_cur_rect.grow(3.0)):
				var ov_c := cand_rect.intersection(e_cur_rect.grow(3.0))
				penalty += ov_c.size.x * ov_c.size.y * 2.0 + 250.0
			if cand_top_rect.intersects(e_cur_rect.grow(3.0)):
				var ov_t := cand_top_rect.intersection(e_cur_rect.grow(3.0))
				penalty += ov_t.size.x * ov_t.size.y * 1.5 + 160.0
			if absf(cand.y - ep.y) < POPUP_MIN_SEP_Y and absf(cand.x - ep.x) < POPUP_MIN_SEP_X:
				penalty += 220.0
		if penalty == 0.0:
			return cand
		if penalty < best_penalty:
			best_penalty = penalty
			best_pos = cand
	return best_pos


func nudge_popups_clear_of_rects(rects: Array[Rect2]) -> void:
	if rects.is_empty() or _popups.is_empty():
		return
	var all_avoid: Array[Rect2] = []
	for r in rects:
		if r.has_area():
			all_avoid.append(r)
	for er in exclusion_rects:
		if er.has_area():
			all_avoid.append(er)
	if all_avoid.is_empty():
		return
	var vp := _get_playfield_vp_size()
	var moved := false
	for i in range(_popups.size()):
		var p: Dictionary = _popups[i]
		if bool(p.get("is_big", false)):
			continue
		var allow_dock := bool(p.get("allow_near_dock", false))
		var base_p: Vector2 = p["pos"]
		var prog := clampf(float(p["age"]) / maxf(0.01, float(p["life"])), 0.0, 1.0)
		var rise_y := float(p["rise"]) * (1.0 - pow(1.0 - prog, 2.5))
		var cur_p := base_p + Vector2(0.0, -rise_y)
		var eff_scale := float(p["scale"])
		if bool(p.get("is_dmg", false)) and float(p.get("punch_age", 9.0)) < DAMAGE_PUNCH_DURATION_SEC:
			eff_scale *= DAMAGE_PUNCH_PEAK_SCALE
		var p_text := String(p["text"])
		var est := _estimate_popup_rect(cur_p, p_text, eff_scale)
		var hit_any := false
		var lowest_end_y := cur_p.y
		for ex_r in all_avoid:
			if est.intersects(ex_r.grow(4.0)):
				hit_any = true
				lowest_end_y = maxf(lowest_end_y, ex_r.end.y)
		if not hit_any:
			continue
		var max_y := (vp.y - 24.0) if allow_dock else maxf(PLAYFIELD_MIN_Y + est.size.y + 10.0, vp.y - PLAYFIELD_DOCK_RESERVE_H)
		var target_cur_y := clampf(lowest_end_y + est.size.y + 10.0, PLAYFIELD_MIN_Y + est.size.y, max_y)
		var rem_rise := maxf(0.0, float(p["rise"]) - rise_y)
		var new_cur_p := _find_non_overlapping_popup_pos(
			Vector2(cur_p.x, target_cur_y),
			p_text,
			eff_scale,
			rem_rise,
			all_avoid,
			allow_dock,
			i
		)
		p["pos"] = new_cur_p + Vector2(0.0, rise_y)
		moved = true
	if moved and is_inside_tree():
		queue_redraw()


func _collect_avoid_rects(extra_rect: Rect2 = Rect2()) -> Array[Rect2]:
	var rects: Array[Rect2] = []
	if extra_rect.has_area():
		rects.append(extra_rect)
	for er in exclusion_rects:
		if er.has_area():
			rects.append(er)
	return rects


func spawn_popup(
	pos: Vector2,
	text: String,
	color: Color,
	scale_val: float = 1.0,
	rise: float = 34.0,
	life: float = 0.85,
	pop_back: bool = false,
	allow_near_dock: bool = false
) -> void:
	var is_plain_int := (not pop_back) and text.is_valid_int()
	if is_plain_int:
		var incoming_val := text.to_int()
		for i in range(_popups.size() - 1, -1, -1):
			var existing: Dictionary = _popups[i]
			if not bool(existing.get("is_int_coalesce", false)):
				continue
			var c_age := float(existing.get("coalesce_age", existing["age"]))
			if c_age >= POPUP_INT_COALESCE_WINDOW_SEC:
				continue
			if Vector2(existing.get("anchor_pos", existing["pos"])).distance_to(pos) <= DAMAGE_COALESCE_RADIUS_PX:
				var total := int(existing.get("dmg_total", 0)) + incoming_val
				existing["dmg_total"] = total
				existing["text"] = str(total)
				existing["coalesce_age"] = 0.0
				existing["punch_age"] = 0.0
				existing["life"] = minf(DAMAGE_COALESCE_MAX_LIFE_SEC, float(existing["life"]) + DAMAGE_COALESCE_LIFE_REFRESH_SEC)
				return
	while _popups.size() >= MAX_POPUPS:
		_popups.pop_front()
	var lane_x: float = POPUP_LANES[_popup_lane_idx % POPUP_LANES.size()] * 0.45
	_popup_lane_idx = (_popup_lane_idx + 1) % POPUP_LANES.size()
	var avoid_rects := _collect_avoid_rects()
	var spawn_pos := _find_non_overlapping_popup_pos(pos + Vector2(lane_x, 0.0), text, scale_val, rise, avoid_rects, allow_near_dock)
	var popup_dict := {
		"pos": spawn_pos,
		"anchor_pos": pos,
		"text": text,
		"color": color,
		"scale": scale_val,
		"rise": rise,
		"age": 0.0,
		"life": life,
		"pop_back": pop_back,
		"is_big": false,
		"allow_near_dock": allow_near_dock,
	}
	if is_plain_int:
		popup_dict["is_int_coalesce"] = true
		popup_dict["dmg_total"] = text.to_int()
		popup_dict["coalesce_age"] = 0.0
		popup_dict["punch_age"] = 0.0
	_popups.append(popup_dict)


func spawn_damage_popup(
	bucket_key: int,
	pos: Vector2,
	dmg: int,
	color: Color,
	is_crit: bool = false,
	is_overclock: bool = false,
	avoid_rect: Rect2 = Rect2(),
	pop_back: bool = false
) -> void:
	if dmg <= 0:
		return
	# Coalesce rapid combat hits for the same target/key OR within 28px screen radius within 0.22s!
	for i in range(_popups.size() - 1, -1, -1):
		var existing: Dictionary = _popups[i]
		if not bool(existing.get("is_dmg", false)):
			continue
		var c_age := float(existing.get("coalesce_age", existing["age"]))
		if c_age > DAMAGE_COALESCE_WINDOW_SEC:
			continue
		var same_key := (bucket_key >= 0 and int(existing.get("dmg_key", -1)) == bucket_key)
		var near_anchor := Vector2(existing.get("anchor_pos", existing["pos"])).distance_to(pos) <= DAMAGE_COALESCE_RADIUS_PX
		if same_key or near_anchor:
			var total := int(existing.get("dmg_total", 0)) + dmg
			var merged_crit := bool(existing.get("is_crit", false)) or is_crit
			var merged_oc := bool(existing.get("is_oc", false)) or is_overclock
			existing["dmg_total"] = total
			existing["is_crit"] = merged_crit
			existing["is_oc"] = merged_oc
			existing["pop_back"] = bool(existing.get("pop_back", false)) or pop_back
			existing["text"] = "%d!" % total if (merged_crit or merged_oc) else str(total)
			if merged_crit:
				existing["color"] = Color("#FFE28A")
				existing["scale"] = 1.14
			elif merged_oc:
				existing["color"] = ShiftwardTheme.COL_AMBER_LIGHT
				existing["scale"] = 1.02
			var cur_age := float(existing["age"])
			existing["life"] = minf(DAMAGE_COALESCE_MAX_LIFE_SEC, minf(cur_age + 0.72, float(existing["life"]) + DAMAGE_COALESCE_LIFE_REFRESH_SEC))
			existing["coalesce_age"] = 0.0
			existing["punch_age"] = 0.0
			var c_avoid := _collect_avoid_rects(avoid_rect)
			var c_prog := clampf(cur_age / maxf(0.01, float(existing["life"])), 0.0, 1.0)
			var c_rise := float(existing["rise"]) * (1.0 - pow(1.0 - c_prog, 2.5))
			var c_cur_pos := Vector2(existing["pos"]) + Vector2(0.0, -c_rise)
			var c_rect := _estimate_popup_rect(c_cur_pos, String(existing["text"]), float(existing["scale"]))
			for ex_r in c_avoid:
				if ex_r.has_area() and c_rect.intersects(ex_r.grow(3.0)):
					var new_p := _find_non_overlapping_popup_pos(c_cur_pos, String(existing["text"]), float(existing["scale"]), float(existing["rise"]), c_avoid, false, i)
					existing["pos"] = new_p + Vector2(0.0, c_rise)
					break
			return

	# Cap simultaneous active combat damage popups without disturbing callouts or status toasts
	var dmg_indices: Array[int] = []
	for i in range(_popups.size()):
		if bool(_popups[i].get("is_dmg", false)):
			dmg_indices.append(i)
	while dmg_indices.size() >= MAX_DAMAGE_POPUPS:
		var evict_idx := dmg_indices[0]
		for idx in dmg_indices:
			if not bool(_popups[idx].get("is_crit", false)):
				evict_idx = idx
				break
		_popups.remove_at(evict_idx)
		dmg_indices.clear()
		for i in range(_popups.size()):
			if bool(_popups[i].get("is_dmg", false)):
				dmg_indices.append(i)

	while _popups.size() >= MAX_POPUPS:
		_popups.pop_front()

	var scale_val := 1.14 if is_crit else (1.02 if is_overclock else 0.84)
	var rise_val := 24.0 if (is_crit or is_overclock) else 18.0
	var life_val := 0.62 if is_crit else (0.54 if is_overclock else 0.48)
	var label_txt := "%d!" % dmg if (is_crit or is_overclock) else str(dmg)
	var avoid_rects := _collect_avoid_rects(avoid_rect)
	var spawn_pos := _find_non_overlapping_popup_pos(pos, label_txt, scale_val, rise_val, avoid_rects, false)

	_popups.append({
		"pos": spawn_pos,
		"anchor_pos": pos,
		"text": label_txt,
		"color": color,
		"scale": scale_val,
		"rise": rise_val,
		"age": 0.0,
		"coalesce_age": 0.0,
		"punch_age": 0.0,
		"life": life_val,
		"pop_back": pop_back,
		"is_big": false,
		"is_dmg": true,
		"dmg_key": bucket_key,
		"dmg_total": dmg,
		"is_crit": is_crit,
		"is_oc": is_overclock,
		"allow_near_dock": false,
	})


func spawn_burst(
	pos: Vector2,
	color: Color,
	count: int = 12,
	speed_min: float = 45.0,
	speed_max: float = 165.0,
	size_min: float = 2.5,
	size_max: float = 5.5,
	life: float = 0.45,
	gravity: float = 120.0
) -> void:
	for _i in range(count):
		while _particles.size() >= MAX_PARTICLES:
			_particles.pop_front()
		var angle := randf() * TAU
		var speed := randf_range(speed_min, speed_max)
		_particles.append({
			"pos": pos,
			"vel": Vector2(cos(angle) * speed, sin(angle) * speed - 24.0),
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
	var cur_frame := Engine.get_process_frames()
	if not manual_clock and _last_process_frame >= 0 and _last_process_frame >= cur_frame - 1:
		return
	var now_usec := Time.get_ticks_usec()
	if is_inside_tree() and not manual_clock:
		_last_update_frame = cur_frame
		_last_tick_usec = now_usec
	_step_realtime(maxf(0.0, raw_dt), now_usec)


func _step_realtime(dt: float, now_usec: int) -> void:
	_sync_hit_stop_deadline(now_usec)
	_prune_flash_timestamps(now_usec)

	if danger_vignette > 0.0:
		danger_vignette = maxf(0.0, danger_vignette - dt * DANGER_DECAY_RATE)

	if _overclock_streak_timer > 0.0:
		_overclock_streak_timer = maxf(0.0, _overclock_streak_timer - dt)
		if _overclock_streak_timer <= 0.0:
			_overclock_streak = 0

	if zoom_offset != 0.0:
		if reduce_camera_motion:
			zoom_offset = 0.0
		else:
			zoom_offset = lerpf(zoom_offset, 0.0, 1.0 - exp(-ZOOM_DECAY_RATE * dt))
			if absf(zoom_offset) < ZOOM_SNAP_EPS:
				zoom_offset = 0.0

	_shake_time += dt * SHAKE_TIME_SCALE
	if trauma > 0.0:
		trauma = maxf(0.0, trauma - dt * TRAUMA_DECAY_RATE)
		if trauma <= TRAUMA_SNAP_EPS:
			_clear_shake_state()
		else:
			var effective_strength := clampf(shake_strength, 0.0, 1.0) if shake_enabled else 0.0
			if effective_strength <= 0.0:
				_clear_shake_state()
			else:
				var shake := trauma * trauma * effective_strength
				shake_offset = Vector2(
					MAX_OFFSET_PX.x * _sample_shake_axis(SHAKE_SEED_X, _shake_time) * shake,
					MAX_OFFSET_PX.y * _sample_shake_axis(SHAKE_SEED_Y, _shake_time) * shake
				)
				shake_roll = 0.0 if reduce_camera_motion else (MAX_ROLL_RAD * _sample_shake_axis(SHAKE_SEED_ROLL, _shake_time) * shake)
	else:
		shake_offset = Vector2.ZERO
		shake_roll = 0.0

	for i in range(_popups.size() - 1, -1, -1):
		var popup: Dictionary = _popups[i]
		popup["age"] = float(popup["age"]) + dt
		if popup.has("coalesce_age"):
			popup["coalesce_age"] = float(popup["coalesce_age"]) + dt
		if popup.has("punch_age"):
			popup["punch_age"] = float(popup["punch_age"]) + dt
		if float(popup["age"]) >= float(popup["life"]):
			_popups.remove_at(i)

	for i in range(_particles.size() - 1, -1, -1):
		var particle: Dictionary = _particles[i]
		particle["age"] = float(particle["age"]) + dt
		if float(particle["age"]) >= float(particle["life"]):
			_particles.remove_at(i)
			continue
		var velocity: Vector2 = particle["vel"]
		velocity.y += float(particle["gravity"]) * dt
		velocity *= pow(0.25, dt)
		particle["vel"] = velocity
		particle["pos"] = Vector2(particle["pos"]) + velocity * dt

	for i in range(_rings.size() - 1, -1, -1):
		var ring: Dictionary = _rings[i]
		ring["age"] = float(ring["age"]) + dt
		if float(ring["age"]) >= float(ring["life"]):
			_rings.remove_at(i)

	if is_inside_tree():
		queue_redraw()


func _draw() -> void:
	for ring in _rings:
		var progress := clampf(float(ring["age"]) / maxf(0.01, float(ring["life"])), 0.0, 1.0)
		var eased := 1.0 - pow(1.0 - progress, 3.0)
		var radius := lerpf(12.0, float(ring["max_radius"]), eased)
		var col: Color = ring["color"]
		var ring_alpha_peak := REDUCED_FLASH_ALPHA_CAP if reduce_flashing else 0.88
		col.a = (1.0 - progress) * ring_alpha_peak
		var stroke_width := maxf(1.2, float(ring["width"]) * (1.0 - progress * 0.7))
		var points := PackedVector2Array()
		var segments := 36
		var center: Vector2 = ring["pos"]
		for seg_idx in range(segments + 1):
			var angle := float(seg_idx) / float(segments) * TAU
			points.append(center + Vector2(cos(angle) * radius, sin(angle) * radius * POPUP_RING_ASPECT))
		draw_polyline(points, col, stroke_width, true)

	for particle in _particles:
		var progress := clampf(float(particle["age"]) / maxf(0.01, float(particle["life"])), 0.0, 1.0)
		var col: Color = particle["color"]
		var alpha_cap := REDUCED_FLASH_ALPHA_CAP if reduce_flashing else PARTICLE_ALPHA_CAP
		col.a = (1.0 - progress * progress) * alpha_cap
		var half_size := float(particle["size"]) * (1.0 - progress * 0.5)
		var pos: Vector2 = particle["pos"]
		if bool(particle["diamond"]):
			var poly := PackedVector2Array([
				pos + Vector2(0.0, -half_size),
				pos + Vector2(half_size, 0.0),
				pos + Vector2(0.0, half_size),
				pos + Vector2(-half_size, 0.0),
			])
			draw_colored_polygon(poly, col)
		else:
			draw_circle(pos, half_size * 0.85, col)

	if _font == null:
		return
	for popup in _popups:
		var progress := clampf(float(popup["age"]) / maxf(0.01, float(popup["life"])), 0.0, 1.0)
		var ease_out := 1.0 - pow(1.0 - progress, 2.5)
		var pos: Vector2 = Vector2(popup["pos"]) + Vector2(0.0, -float(popup["rise"]) * ease_out)
		var pop_scale := 1.18 - 0.18 * minf(1.0, progress * 4.0)
		if bool(popup.get("is_dmg", false)) or bool(popup.get("is_int_coalesce", false)):
			var p_age := float(popup.get("punch_age", 0.0))
			var punch_u := clampf(p_age / DAMAGE_PUNCH_DURATION_SEC, 0.0, 1.0)
			pop_scale = lerpf(DAMAGE_PUNCH_PEAK_SCALE, 1.0, punch_u)
		elif bool(popup.get("pop_back", false)):
			var pop_progress := clampf(float(popup["age"]) / 0.22, 0.0, 1.0)
			var c1 := 1.70158
			var c3 := c1 + 1.0
			var inv := pop_progress - 1.0
			pop_scale = maxf(0.4, 1.0 + c3 * inv * inv * inv + c1 * inv * inv)
		var font_size := maxi(1, int(round(POPUP_BASE_FONT_SIZE * float(popup["scale"]) * pop_scale)))
		if bool(popup.get("is_big", false)):
			pos.y = maxf(pos.y, callout_ceiling_y + float(font_size) * 1.05)
		elif not bool(popup.get("allow_near_dock", false)):
			pos.y = maxf(pos.y, PLAYFIELD_MIN_Y + float(font_size) * 1.05)
		var text := String(popup["text"])
		var col: Color = popup["color"]
		var alpha := 1.0 if progress < 0.65 else clampf((1.0 - progress) / 0.35, 0.0, 1.0)
		col.a = alpha
		var shadow := Color(0.04, 0.05, 0.08, alpha * 0.92)
		var text_size := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, font_size)
		var draw_pos := Vector2(pos.x - text_size.x * 0.5, pos.y)
		draw_string(_font, draw_pos + Vector2(1.5, 1.5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, shadow)
		draw_string(_font, draw_pos + Vector2(-1.0, -1.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, shadow)
		draw_string(_font, draw_pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, col)


func _apply_time_scale_freeze(duration_sec: float, slow_scale: float, now_usec: int) -> void:
	if _hit_stop_until_usec > 0 and now_usec >= _hit_stop_until_usec:
		_restore_hit_stop()
	if _hit_stop_until_usec == 0:
		_hit_stop_prev_time_scale = Engine.time_scale
	var target_until := now_usec + ceili(duration_sec * 1_000_000.0)
	_hit_stop_until_usec = maxi(_hit_stop_until_usec, target_until)
	Engine.time_scale = minf(Engine.time_scale, clampf(slow_scale, 0.0, 1.0))
	hit_stop_remaining = maxf(0.0, float(_hit_stop_until_usec - now_usec) / 1_000_000.0)


func _sync_hit_stop_deadline(now_usec: int) -> void:
	if _hit_stop_until_usec <= 0:
		return
	if now_usec >= _hit_stop_until_usec:
		_restore_hit_stop()
	else:
		hit_stop_remaining = float(_hit_stop_until_usec - now_usec) / 1_000_000.0


func _restore_hit_stop() -> void:
	if _hit_stop_until_usec > 0:
		Engine.time_scale = _hit_stop_prev_time_scale
		_hit_stop_until_usec = 0
		hit_stop_remaining = 0.0


func _clear_shake_state() -> void:
	trauma = 0.0
	shake_offset = Vector2.ZERO
	shake_roll = 0.0


func _sample_shake_axis(seed_phase: float, time_val: float) -> float:
	return 0.6 * sin(time_val * 11.0 + seed_phase) + 0.4 * sin(time_val * 23.0 + seed_phase * 2.0)


func _prune_flash_timestamps(now_usec: int) -> void:
	var cutoff := now_usec - FLASH_WINDOW_USEC
	var kept: Array[int] = []
	for stamp_usec in _flash_timestamps_usec:
		if stamp_usec >= cutoff:
			kept.append(stamp_usec)
	_flash_timestamps_usec = kept


func _soften_flash_color(color: Color) -> Color:
	var luma := color.r * 0.299 + color.g * 0.587 + color.b * 0.114
	if luma > 0.65:
		var warm_muted := Color(0.78, 0.58, 0.24, color.a)
		return color.lerp(warm_muted, 0.55)
	return color


func _get_loc() -> Node:
	return get_node_or_null("/root/Loc") if is_inside_tree() else null


func _get_item_scale(target: CanvasItem) -> Vector2:
	if target is Node2D:
		return (target as Node2D).scale
	return (target as Control).scale


func _set_item_scale(target: CanvasItem, value: Vector2) -> void:
	if target is Node2D:
		(target as Node2D).scale = value
	else:
		(target as Control).scale = value


func _track_pop_target(target: CanvasItem) -> void:
	for i in range(_active_pop_targets.size() - 1, -1, -1):
		var obj: Object = _active_pop_targets[i].get_ref()
		if obj == null or not is_instance_valid(obj):
			_active_pop_targets.remove_at(i)
		elif obj == target:
			return
	_active_pop_targets.append(weakref(target))


func _untrack_pop_target(target: CanvasItem) -> void:
	for i in range(_active_pop_targets.size() - 1, -1, -1):
		var obj: Object = _active_pop_targets[i].get_ref()
		if obj == null or not is_instance_valid(obj) or obj == target:
			_active_pop_targets.remove_at(i)


func _disconnect_pop_exit_cb(target: CanvasItem) -> void:
	if not target.has_meta(POP_EXIT_CB_META):
		return
	var stored_cb: Variant = target.get_meta(POP_EXIT_CB_META)
	if stored_cb is Callable:
		var cb: Callable = stored_cb
		if cb.is_valid() and target.tree_exiting.is_connected(cb):
			target.tree_exiting.disconnect(cb)
	target.remove_meta(POP_EXIT_CB_META)


func _restore_pop_target(target: CanvasItem) -> void:
	if target == null or not is_instance_valid(target):
		return
	if target.has_meta(POP_TWEEN_META):
		var tween := target.get_meta(POP_TWEEN_META) as Tween
		if tween != null and tween.is_valid():
			tween.kill()
		target.remove_meta(POP_TWEEN_META)
	if target.has_meta(REST_SCALE_META):
		_set_item_scale(target, target.get_meta(REST_SCALE_META))
		target.remove_meta(REST_SCALE_META)
	_disconnect_pop_exit_cb(target)
	_untrack_pop_target(target)


func _restore_all_pop_targets() -> void:
	var targets := _active_pop_targets.duplicate()
	_active_pop_targets.clear()
	for target_ref in targets:
		var obj: Object = target_ref.get_ref()
		if obj is CanvasItem and is_instance_valid(obj):
			_restore_pop_target(obj as CanvasItem)


func _on_pop_tween_finished(target_ref: WeakRef, finished_tween: Tween) -> void:
	var obj: Object = target_ref.get_ref()
	if obj == null or not is_instance_valid(obj) or not (obj is CanvasItem):
		return
	var target := obj as CanvasItem
	if not target.has_meta(POP_TWEEN_META) or target.get_meta(POP_TWEEN_META) != finished_tween:
		return
	target.remove_meta(POP_TWEEN_META)
	if target.has_meta(REST_SCALE_META):
		_set_item_scale(target, target.get_meta(REST_SCALE_META))
		target.remove_meta(REST_SCALE_META)
	_disconnect_pop_exit_cb(target)
	_untrack_pop_target(target)


func _on_pop_target_exiting(target_ref: WeakRef) -> void:
	var obj: Object = target_ref.get_ref()
	if obj == null or not is_instance_valid(obj) or not (obj is CanvasItem):
		return
	var target := obj as CanvasItem
	if target.has_meta(POP_EXIT_CB_META):
		target.remove_meta(POP_EXIT_CB_META)
	_restore_pop_target(target)
