extends Node
## AudioManager Autoload for SHIFTWARD Prototype v0.1.
## Implements procedural tactile SFX playback with:
## - 4 dedicated buses (Master, BGM_Bus with LowPassFilter, SFX_Tactile, SFX_Combat, SFX_Combo)
## - Voice limiting (max 4 combat voices per 50ms window)
## - +1 semitone escalating Overclock combo chimes
## - Tactical Slow-Mo low-pass filter sweep (20kHz -> 900Hz)
## - 100% copyright-clean procedural WAV assets (Zero-AI-Disclosure Steam compliant)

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
	"victory_chord": "res://assets/audio/sfx/victory_chord.wav",
}

const BGM_PATH: String = "res://assets/audio/bgm/bgm_act1.wav"
const MAX_POOL_SIZE: int = 24
const COMBAT_VOICE_LIMIT: int = 4
const COMBAT_WINDOW_MS: int = 50

var _streams: Dictionary = {}
var _pool: Array[AudioStreamPlayer] = []
var _bgm_player: AudioStreamPlayer
var _combat_timestamps: Array[int] = []
var _lowpass_effect: AudioEffectLowPassFilter
var _bgm_bus_idx: int = -1
var _slowmo_target_cutoff: float = 20000.0
var _slowmo_current_cutoff: float = 20000.0

var muted: bool = false
var bgm_enabled: bool = true
var master_volume_db: float = -2.0
var combo_step: int = 0
var _combo_reset_timer: float = 0.0


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	_setup_audio_buses()
	_preload_streams()
	_create_players()


func _process(delta: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if _combo_reset_timer > 0.0:
		_combo_reset_timer -= delta
		if _combo_reset_timer <= 0.0:
			combo_step = 0
	if _lowpass_effect != null:
		if absf(_slowmo_current_cutoff - _slowmo_target_cutoff) > 5.0:
			_slowmo_current_cutoff = lerpf(_slowmo_current_cutoff, _slowmo_target_cutoff, minf(1.0, delta * 14.0))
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

	_ensure_bus("BGM_Bus", -9.0)
	_ensure_bus("SFX_Tactile", -1.5)
	_ensure_bus("SFX_Combat", -4.0)
	_ensure_bus("SFX_Combo", 0.0)

	_bgm_bus_idx = AudioServer.get_bus_index("BGM_Bus")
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


func _ensure_bus(bus_name: String, vol_db: float) -> int:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1:
		idx = AudioServer.bus_count
		AudioServer.add_bus(idx)
		AudioServer.set_bus_name(idx, bus_name)
		AudioServer.set_bus_send(idx, "Master")
		AudioServer.set_bus_volume_db(idx, vol_db)
	return idx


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
	add_child(_bgm_player)
	start_bgm()


func start_bgm() -> void:
	if DisplayServer.get_name() == "headless" or _bgm_player == null:
		return
	if not bgm_enabled or muted:
		return
	if ResourceLoader.exists(BGM_PATH):
		var stream := load(BGM_PATH)
		if stream is AudioStreamWAV:
			stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
			stream.loop_begin = 0
			# Safe full-buffer loop if sample rate known
			if stream.data.size() > 0:
				var bytes_per_sample := 2 if stream.format == AudioStreamWAV.FORMAT_16_BITS else 1
				var channels := 2 if stream.stereo else 1
				stream.loop_end = int(stream.data.size() / (bytes_per_sample * channels))
		if stream is AudioStream:
			_bgm_player.stream = stream
			if not _bgm_player.playing:
				_bgm_player.play()


func set_muted(is_muted: bool) -> void:
	muted = is_muted
	if DisplayServer.get_name() == "headless":
		return
	AudioServer.set_bus_mute(0, muted)


func set_tactical_slowmo(active: bool) -> void:
	_slowmo_target_cutoff = 900.0 if active else 20000.0


func play_sfx(sfx_id: String, bus_name: String = "SFX_Tactile", vol_db: float = 0.0, pitch_scale: float = 1.0, pitch_jitter: float = 0.04) -> void:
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
	player.volume_db = vol_db
	var jitter := randf_range(-pitch_jitter, pitch_jitter) if pitch_jitter > 0.0 else 0.0
	player.pitch_scale = clampf(pitch_scale + jitter, 0.5, 2.4)
	player.play()


func play_overclock_chime(tier_bonus: int = 0) -> void:
	var step := mini(combo_step + tier_bonus, 12)
	var pitch := pow(2.0, float(step) / 12.0) # +1 semitone per step!
	combo_step = mini(combo_step + 1, 10)
	_combo_reset_timer = 5.0
	play_sfx("overclock_chime", "SFX_Combo", 1.5, pitch, 0.0)
	play_sfx("overclock_pulse_boom", "SFX_Combo", 0.5, 1.0 + float(tier_bonus) * 0.08, 0.02)


func _acquire_player() -> AudioStreamPlayer:
	for p in _pool:
		if not p.playing:
			return p
	# Recycle oldest voice if pool full
	return _pool[0] if not _pool.is_empty() else null
