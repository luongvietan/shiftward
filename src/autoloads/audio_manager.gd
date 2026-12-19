extends Node
## AudioManager Autoload for SHIFTWARD.
## Implements procedural tactile SFX playback with:
## - Dedicated buses: Master, BGM_Duck -> Master, BGM_Bus -> BGM_Duck (with LowPassFilter), SFX_Bus -> Master, SFX_Tactile/SFX_Combat/SFX_Combo -> SFX_Bus
## - Perceptual squared-gain 0..1 volume sliders via set_bus_volume_slider(bus_name, slider01)
## - Smooth non-pumping BGM ducking on BGM_Duck (leaves BGM_Bus untouched!)
## - Voice limiting (max 4 combat voices per 50ms window) + ±1.5 dB SFX_Combat volume jitter
## - +1 semitone escalating Overclock combo chimes
## - Tactical Slow-Mo low-pass filter sweep (20kHz -> 900Hz)
## - Procedural WAV SFX and bar-synced Highland BGM assets

const SFX_PATHS: Dictionary = {
	"slab_slide_heavy": "res://assets/audio/sfx/slab_slide_heavy.wav",
	"slab_lock_clunk": "res://assets/audio/sfx/slab_lock_clunk.wav",
	"slab_pivot_gear": "res://assets/audio/sfx/slab_pivot_gear.wav",
	"slab_invalid_thud": "res://assets/audio/sfx/slab_invalid_thud.wav",
	"overclock_chime": "res://assets/audio/sfx/overclock_chime.wav",
	"overclock_pulse_boom": "res://assets/audio/sfx/overclock_pulse_boom.wav",
	"tower_drop_slam": "res://assets/audio/sfx/tower_drop_slam.wav",
	"tower_merge_fanfare": "res://assets/audio/sfx/tower_merge_fanfare.wav",
	"fire_pyro": "res://assets/audio/sfx/fire_pyro.wav",
	"fire_volt": "res://assets/audio/sfx/fire_volt.wav",
	"fire_cryo": "res://assets/audio/sfx/fire_cryo.wav",
	"fire_kinetic": "res://assets/audio/sfx/fire_kinetic.wav",
	"enemy_shatter": "res://assets/audio/sfx/enemy_shatter.wav",
	"card_draw": "res://assets/audio/sfx/card_draw.wav",
	"card_morph_shift": "res://assets/audio/sfx/card_morph_shift.wav",
	"wave_start_drum": "res://assets/audio/sfx/wave_start_drum.wav",
	"core_hit_gong": "res://assets/audio/sfx/core_hit_gong.wav",
	"victory_chord": "res://assets/audio/sfx/sfx_victory_chord.wav",
	# Iteration 4 — 6 Elemental Combat SFX
	"elem_pyro": "res://assets/audio/sfx/sfx_elem_pyro.wav",
	"elem_volt": "res://assets/audio/sfx/sfx_elem_volt.wav",
	"elem_cryo": "res://assets/audio/sfx/sfx_elem_cryo.wav",
	"elem_kinetic": "res://assets/audio/sfx/sfx_elem_kinetic.wav",
	"elem_corrode": "res://assets/audio/sfx/sfx_elem_corrode.wav",
	"elem_aether": "res://assets/audio/sfx/sfx_elem_aether.wav",
	# Iteration 4 — Tactile & Ceremony SFX
	"card_hover": "res://assets/audio/sfx/sfx_card_hover.wav",
	"booster_rip": "res://assets/audio/sfx/sfx_booster_rip.wav",
	"ssr_reveal": "res://assets/audio/sfx/sfx_ssr_reveal.wav",
	"awaken_fanfare": "res://assets/audio/sfx/sfx_awaken_fanfare.wav",
	"boss_horn": "res://assets/audio/sfx/sfx_boss_horn.wav",
	"phase_blink": "res://assets/audio/sfx/sfx_phase_blink.wav",
}

const BGM_PATH: String = "res://assets/audio/bgm/bgm_act1.wav"
const BGM_PREP_PATH: String = "res://assets/audio/bgm/bgm_highland_prep.wav"
const BGM_COMBAT_PATH: String = "res://assets/audio/bgm/bgm_highland_combat.wav"
const MAX_POOL_SIZE: int = 24
const COMBAT_VOICE_LIMIT: int = 4
const COMBAT_WINDOW_MS: int = 50
const DUCK_ATTACK_SEC: float = 0.025
const DUCK_RELEASE_SEC: float = 0.380
const COMBAT_VOL_JITTER_DB: float = 1.5
const BGM_BASE_VOLUME_DB: float = -9.0

var _streams: Dictionary = {}
var _pool: Array[AudioStreamPlayer] = []
var _bgm_player: AudioStreamPlayer
var _bgm_combat_player: AudioStreamPlayer
var _combat_timestamps: Array[int] = []
var _lowpass_effect: AudioEffectLowPassFilter
var _bgm_bus_idx: int = -1
var _bgm_duck_bus_idx: int = -1
var _slowmo_target_cutoff: float = 20000.0
var _slowmo_current_cutoff: float = 20000.0

var muted: bool = false
var bgm_enabled: bool = true
var sfx_slider: float = 1.0
var bgm_slider: float = 1.0
var music_intensity: float = 0.0
var _current_intensity: float = 0.0
var combo_step: int = 0
var _combo_reset_timer: float = 0.0
var _duck_active: bool = false
var _duck_hold_timer: float = 0.0
var _duck_current_db: float = 0.0
var _duck_target_db: float = 0.0
var _duck_release_speed: float = 0.0


func _ready() -> void:
	_setup_audio_buses()
	if DisplayServer.get_name() == "headless":
		return
	_preload_streams()
	_create_players()


func _process(delta: float) -> void:
	if not is_finite(delta):
		return
	var dt := maxf(0.0, delta)
	if _combo_reset_timer > 0.0:
		_combo_reset_timer -= dt
		if _combo_reset_timer <= 0.0:
			combo_step = 0
	_update_bgm_duck(dt)
	if absf(_current_intensity - music_intensity) > 0.002:
		_current_intensity = lerpf(_current_intensity, music_intensity, 1.0 - exp(-2.8 * dt))
	else:
		_current_intensity = music_intensity
	if DisplayServer.get_name() == "headless":
		return
	if _bgm_combat_player != null:
		_bgm_combat_player.volume_db = BGM_BASE_VOLUME_DB + linear_to_db(maxf(0.0005, _current_intensity))
	if _bgm_player != null and _bgm_combat_player != null and _bgm_player.playing and _bgm_combat_player.playing:
		var pos_prep := _bgm_player.get_playback_position()
		var pos_combat := _bgm_combat_player.get_playback_position()
		if absf(pos_combat - pos_prep) > 0.035:
			_bgm_combat_player.seek(pos_prep)
	if _lowpass_effect != null:
		if absf(_slowmo_current_cutoff - _slowmo_target_cutoff) > 5.0:
			_slowmo_current_cutoff = lerpf(_slowmo_current_cutoff, _slowmo_target_cutoff, 1.0 - exp(-14.0 * dt))
			_lowpass_effect.cutoff_hz = _slowmo_current_cutoff


func _setup_audio_buses() -> void:
	# Ensure Master has a soft limiter to prevent clipping during massive Overclock chains
	var has_limiter := false
	for i in range(AudioServer.get_bus_effect_count(0)):
		if AudioServer.get_bus_effect(0, i) is AudioEffectLimiter:
			has_limiter = true
	if not has_limiter:
		var limiter := AudioEffectLimiter.new()
		limiter.ceiling_db = -1.0
		limiter.threshold_db = -3.0
		AudioServer.add_bus_effect(0, limiter)

	# Create BGM_Duck BEFORE BGM_Bus so bus send DAG index order is strictly decreasing (BGM_Bus -> BGM_Duck -> Master)
	# BGM_Bus starts at 0.0 dB to match bgm_slider = 1.0; nominal -9.0 dB mix headroom lives on _bgm_player.volume_db.
	_bgm_duck_bus_idx = _ensure_bus("BGM_Duck", 0.0, "Master")
	_bgm_bus_idx = _ensure_bus("BGM_Bus", 0.0, "BGM_Duck")
	# Create SFX_Bus BEFORE child SFX buses so bus send DAG index order is strictly decreasing (SFX_* -> SFX_Bus -> Master)
	_ensure_bus("SFX_Bus", 0.0, "Master")
	_ensure_bus("SFX_Tactile", -1.5, "SFX_Bus")
	_ensure_bus("SFX_Combat", -4.0, "SFX_Bus")
	_ensure_bus("SFX_Combo", 0.0, "SFX_Bus")

	if _bgm_bus_idx >= 0:
		_lowpass_effect = null
		for i in range(AudioServer.get_bus_effect_count(_bgm_bus_idx)):
			var eff := AudioServer.get_bus_effect(_bgm_bus_idx, i)
			if eff is AudioEffectLowPassFilter:
				_lowpass_effect = eff
				break
		if _lowpass_effect == null:
			_lowpass_effect = AudioEffectLowPassFilter.new()
			_lowpass_effect.cutoff_hz = 20000.0
			_lowpass_effect.resonance = 0.7
			AudioServer.add_bus_effect(_bgm_bus_idx, _lowpass_effect)


func _ensure_bus(bus_name: String, vol_db: float, send_bus: String = "Master") -> int:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1:
		idx = AudioServer.bus_count
		AudioServer.add_bus(idx)
		AudioServer.set_bus_name(idx, bus_name)
		AudioServer.set_bus_send(idx, send_bus)
		AudioServer.set_bus_volume_db(idx, vol_db)
	else:
		AudioServer.set_bus_send(idx, send_bus)
	return idx


func set_bus_volume_slider(bus_name: String, slider01: float) -> void:
	if not is_finite(slider01):
		return
	var g := clampf(slider01, 0.0, 1.0)
	if bus_name == "BGM_Bus":
		bgm_slider = g
	elif bus_name == "SFX_Bus":
		sfx_slider = g
	var bus_idx := AudioServer.get_bus_index(bus_name)
	if bus_idx == -1:
		return
	var should_mute := g <= 0.001 or (bus_idx == 0 and muted)
	AudioServer.set_bus_mute(bus_idx, should_mute)
	if g <= 0.001:
		AudioServer.set_bus_volume_db(bus_idx, -80.0)
	else:
		AudioServer.set_bus_volume_db(bus_idx, linear_to_db(g * g))


func duck_bgm(duration_sec: float = 0.55, depth_db: float = -7.5) -> void:
	if not is_finite(duration_sec) or not is_finite(depth_db):
		return
	if duration_sec <= 0.0:
		return
	var target := clampf(depth_db, -40.0, 0.0)
	if target >= 0.0:
		return
	_duck_active = true
	_duck_hold_timer = maxf(_duck_hold_timer, duration_sec)
	_duck_target_db = minf(_duck_target_db, target)
	_duck_release_speed = 0.0


func _update_bgm_duck(dt: float) -> void:
	if not is_finite(dt) or dt <= 0.0:
		return
	var prev_db := _duck_current_db
	if _duck_active:
		if _duck_current_db > _duck_target_db:
			var attack_speed := maxf(absf(_duck_target_db), 1.0) / DUCK_ATTACK_SEC
			_duck_current_db = move_toward(_duck_current_db, _duck_target_db, attack_speed * dt)
		else:
			_duck_hold_timer = maxf(0.0, _duck_hold_timer - dt)
			if _duck_hold_timer <= 0.0:
				_duck_active = false
				_duck_target_db = 0.0
				_duck_release_speed = maxf(absf(_duck_current_db), 1.0) / DUCK_RELEASE_SEC
	elif _duck_current_db < 0.0:
		var release_speed := _duck_release_speed if _duck_release_speed > 0.0 else (7.5 / DUCK_RELEASE_SEC)
		_duck_current_db = move_toward(_duck_current_db, 0.0, release_speed * dt)
		if _duck_current_db >= -0.001:
			_duck_current_db = 0.0
			_duck_target_db = 0.0
			_duck_release_speed = 0.0

	if _bgm_duck_bus_idx >= 0 and not is_equal_approx(prev_db, _duck_current_db):
		AudioServer.set_bus_volume_db(_bgm_duck_bus_idx, _duck_current_db)


func _compute_sfx_volume_db(bus_name: String, base_vol_db: float, vol_jitter_db: float = -1.0) -> float:
	if not is_finite(base_vol_db):
		return 0.0
	var jitter_range := vol_jitter_db if is_finite(vol_jitter_db) else -1.0
	if jitter_range < 0.0:
		jitter_range = COMBAT_VOL_JITTER_DB if bus_name == "SFX_Combat" else 0.0
	if jitter_range > 0.0:
		return base_vol_db + randf_range(-jitter_range, jitter_range)
	return base_vol_db


func _preload_streams() -> void:
	for key in SFX_PATHS.keys():
		var path: String = SFX_PATHS[key]
		if ResourceLoader.exists(path):
			var stream := load(path)
			if stream is AudioStream:
				_streams[key] = stream


func _create_players() -> void:
	for _i in range(MAX_POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.bus = "SFX_Tactile"
		add_child(p)
		_pool.append(p)

	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.bus = "BGM_Bus"
	_bgm_player.volume_db = BGM_BASE_VOLUME_DB
	add_child(_bgm_player)

	_bgm_combat_player = AudioStreamPlayer.new()
	_bgm_combat_player.bus = "BGM_Bus"
	_bgm_combat_player.volume_db = BGM_BASE_VOLUME_DB + linear_to_db(0.0005)
	add_child(_bgm_combat_player)
	start_bgm()


func _prepare_loop_stream(path: String) -> AudioStream:
	if not ResourceLoader.exists(path):
		return null
	var stream := load(path)
	if stream is AudioStreamWAV:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		var total_frames := int(round(stream.get_length() * float(stream.mix_rate)))
		if total_frames > 0:
			stream.loop_end = total_frames
	return stream if stream is AudioStream else null


func ensure_bgm_started() -> void:
	if DisplayServer.get_name() == "headless" or _bgm_player == null:
		return
	if not bgm_enabled or muted:
		return
	if not _bgm_player.playing or (_bgm_combat_player != null and _bgm_combat_player.stream != null and not _bgm_combat_player.playing):
		start_bgm()


func toggle_bgm() -> bool:
	bgm_enabled = not bgm_enabled
	if DisplayServer.get_name() == "headless":
		return bgm_enabled
	if not bgm_enabled:
		if _bgm_player != null:
			_bgm_player.stop()
		if _bgm_combat_player != null:
			_bgm_combat_player.stop()
	else:
		ensure_bgm_started()
	return bgm_enabled


func start_bgm() -> void:
	if DisplayServer.get_name() == "headless" or _bgm_player == null:
		return
	if not bgm_enabled or muted:
		return
	var prep_stream := _prepare_loop_stream(BGM_PREP_PATH)
	var combat_stream := _prepare_loop_stream(BGM_COMBAT_PATH)
	if prep_stream == null:
		prep_stream = _prepare_loop_stream(BGM_PATH)
	if prep_stream != null and _bgm_player.stream != prep_stream:
		_bgm_player.stream = prep_stream
	if combat_stream != null and _bgm_combat_player != null:
		if _bgm_combat_player.stream != combat_stream:
			_bgm_combat_player.stream = combat_stream
		_bgm_combat_player.volume_db = BGM_BASE_VOLUME_DB + linear_to_db(maxf(0.0005, _current_intensity))
	# Start both bar-synced layers on the exact same frame so beat & harmony stay locked!
	if prep_stream != null and not _bgm_player.playing:
		_bgm_player.play(0.0)
		if combat_stream != null and _bgm_combat_player != null:
			_bgm_combat_player.play(0.0)
	elif combat_stream != null and _bgm_combat_player != null and not _bgm_combat_player.playing:
		_bgm_combat_player.play(_bgm_player.get_playback_position() if _bgm_player.playing else 0.0)


func set_music_intensity(target_01: float) -> void:
	if not is_finite(target_01):
		return
	music_intensity = clampf(target_01, 0.0, 1.0)


func play_element_attack_sfx(tag: String, vol_db: float = -4.5, pitch_scale: float = 1.0) -> void:
	var sfx_id := "elem_kinetic"
	match tag.to_upper():
		"PYRO": sfx_id = "elem_pyro"
		"VOLT": sfx_id = "elem_volt"
		"CRYO": sfx_id = "elem_cryo"
		"CORRODE": sfx_id = "elem_corrode"
		"AETHER": sfx_id = "elem_aether"
		_: sfx_id = "elem_kinetic"
	play_sfx(sfx_id, "SFX_Combat", vol_db, pitch_scale, 0.05)


func set_muted(is_muted: bool) -> void:
	muted = is_muted
	if DisplayServer.get_name() == "headless":
		return
	AudioServer.set_bus_mute(0, muted)
	if not muted:
		ensure_bgm_started()


func set_tactical_slowmo(active: bool) -> void:
	_slowmo_target_cutoff = 900.0 if active else 20000.0


func play_sfx(sfx_id: String, bus_name: String = "SFX_Tactile", vol_db: float = 0.0, pitch_scale: float = 1.0, pitch_jitter: float = 0.04, vol_jitter_db: float = -1.0) -> void:
	if DisplayServer.get_name() == "headless" or muted:
		return
	if not _streams.has(sfx_id):
		return

	# Voice-limit dense combat fire/shatter SFX
	if bus_name == "SFX_Combat":
		var now_ms := Time.get_ticks_msec()
		var kept: Array[int] = []
		for t in _combat_timestamps:
			if now_ms - t <= COMBAT_WINDOW_MS:
				kept.append(t)
		_combat_timestamps = kept
		if _combat_timestamps.size() >= COMBAT_VOICE_LIMIT:
			return
		_combat_timestamps.append(now_ms)

	var player: AudioStreamPlayer = _acquire_player()
	if player == null:
		return
	player.stream = _streams[sfx_id]
	player.bus = bus_name if AudioServer.get_bus_index(bus_name) >= 0 else "Master"
	player.volume_db = _compute_sfx_volume_db(bus_name, vol_db, vol_jitter_db)
	var jitter := randf_range(-pitch_jitter, pitch_jitter) if pitch_jitter > 0.0 else 0.0
	player.pitch_scale = clampf(pitch_scale + jitter, 0.5, 2.4)
	player.play()


func play_overclock_chime(tier_bonus: int = 0) -> void:
	var step := mini(combo_step + tier_bonus, 12)
	var pitch := pow(2.0, float(step) / 12.0) # +1 semitone per step (Balatro pitch escalation!)
	combo_step = mini(combo_step + 1, 10)
	_combo_reset_timer = 5.0
	play_sfx("overclock_chime", "SFX_Combo", 1.5, pitch, 0.0)
	play_sfx("overclock_pulse_boom", "SFX_Combo", 0.5, 1.0 + float(tier_bonus) * 0.08, 0.02)
	if step >= 2:
		# Layered crystalline harmonic peak resonance for chained/high-multiplier Overclock!
		play_sfx("ssr_reveal", "SFX_Combo", -5.0, clampf(0.95 + float(step) * 0.045, 0.95, 1.48), 0.0)


func _acquire_player() -> AudioStreamPlayer:
	for p in _pool:
		if not p.playing:
			return p
	# Recycle oldest voice if pool full
	return _pool[0] if not _pool.is_empty() else null
