class_name SettingsStore
extends RefCounted
## Pure persistent settings store (audio, feel, locale, and accessibility).
## Zero SceneTree/Node dependencies; safe in headless unit tests and WebGL2.

const DEFAULT_PATH: String = "user://shiftward_settings.json"
const SCHEMA_VERSION: int = 1
const DEFAULT_SHAKE_STRENGTH: float = 0.80
const VALID_LANGS: Array[String] = ["VI", "EN"]

var storage_path: String = DEFAULT_PATH

var shake_strength: float = DEFAULT_SHAKE_STRENGTH:
	set(value):
		if is_finite(value):
			shake_strength = clampf(value, 0.0, 1.0)

var shake_enabled: bool = true
var reduce_flashing: bool = false
var reduce_camera_motion: bool = false

var bgm_volume: float = 1.0:
	set(value):
		if is_finite(value):
			bgm_volume = clampf(value, 0.0, 1.0)

var sfx_volume: float = 1.0:
	set(value):
		if is_finite(value):
			sfx_volume = clampf(value, 0.0, 1.0)

var muted: bool = false

var slowmo_mode: int = 0:
	set(value):
		slowmo_mode = clampi(value, 0, 2)

var lang: String = "VI":
	set(value):
		var normalized := value.strip_edges().to_upper()
		if normalized in VALID_LANGS:
			lang = normalized


func _init(path: String = DEFAULT_PATH, auto_load: bool = false) -> void:
	storage_path = path
	reset_defaults()
	if auto_load:
		load_from_disk()


func reset_defaults() -> void:
	shake_strength = DEFAULT_SHAKE_STRENGTH
	shake_enabled = true
	reduce_flashing = false
	reduce_camera_motion = false
	bgm_volume = 1.0
	sfx_volume = 1.0
	muted = false
	slowmo_mode = 0
	lang = "VI"


func to_dict() -> Dictionary:
	return {
		"version": SCHEMA_VERSION,
		"shake_strength": shake_strength,
		"shake_enabled": shake_enabled,
		"reduce_flashing": reduce_flashing,
		"reduce_camera_motion": reduce_camera_motion,
		"bgm_volume": bgm_volume,
		"sfx_volume": sfx_volume,
		"muted": muted,
		"slowmo_mode": slowmo_mode,
		"lang": lang,
	}


func apply_dict(raw: Dictionary) -> void:
	if raw.has("shake_strength"):
		shake_strength = _sanitize_unit_float(raw["shake_strength"], shake_strength)
	if raw.has("shake_enabled") and typeof(raw["shake_enabled"]) == TYPE_BOOL:
		shake_enabled = bool(raw["shake_enabled"])
	if raw.has("reduce_flashing") and typeof(raw["reduce_flashing"]) == TYPE_BOOL:
		reduce_flashing = bool(raw["reduce_flashing"])
	if raw.has("reduce_camera_motion") and typeof(raw["reduce_camera_motion"]) == TYPE_BOOL:
		reduce_camera_motion = bool(raw["reduce_camera_motion"])
	if raw.has("bgm_volume"):
		bgm_volume = _sanitize_unit_float(raw["bgm_volume"], bgm_volume)
	if raw.has("sfx_volume"):
		sfx_volume = _sanitize_unit_float(raw["sfx_volume"], sfx_volume)
	if raw.has("muted") and typeof(raw["muted"]) == TYPE_BOOL:
		muted = bool(raw["muted"])
	if raw.has("slowmo_mode") and typeof(raw["slowmo_mode"]) in [TYPE_INT, TYPE_FLOAT]:
		var mode_val := float(raw["slowmo_mode"])
		if is_finite(mode_val):
			slowmo_mode = clampi(int(mode_val), 0, 2)
	if raw.has("lang") and typeof(raw["lang"]) == TYPE_STRING:
		var candidate := String(raw["lang"]).strip_edges().to_upper()
		if candidate in VALID_LANGS:
			lang = candidate


func load_from_disk() -> bool:
	if storage_path.strip_edges() == "" or not FileAccess.file_exists(storage_path):
		return false
	var file := FileAccess.open(storage_path, FileAccess.READ)
	if file == null:
		return false
	var raw_text := file.get_as_text()
	file.close()
	if raw_text.strip_edges() == "":
		return false
	var parser := JSON.new()
	if parser.parse(raw_text) != OK or typeof(parser.data) != TYPE_DICTIONARY:
		return false
	reset_defaults()
	apply_dict(parser.data as Dictionary)
	return true


func save_to_disk() -> bool:
	if storage_path.strip_edges() == "":
		return false
	var file := FileAccess.open(storage_path, FileAccess.WRITE)
	if file == null:
		return false
	var ok := file.store_string(JSON.stringify(to_dict(), "\t"))
	file.close()
	return ok


func _sanitize_unit_float(raw_value: Variant, fallback: float) -> float:
	if typeof(raw_value) not in [TYPE_FLOAT, TYPE_INT]:
		return fallback
	var parsed := float(raw_value)
	if not is_finite(parsed):
		return fallback
	return clampf(parsed, 0.0, 1.0)
