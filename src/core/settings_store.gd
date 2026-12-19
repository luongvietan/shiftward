class_name SettingsStore
extends RefCounted
## Pure persistent settings store (audio, feel, locale, and accessibility).
## Zero SceneTree/Node dependencies; safe in headless unit tests and WebGL2.

const DEFAULT_PATH: String = "user://shiftward_settings.json"
const SCHEMA_VERSION: int = 2
const DEFAULT_SHAKE_STRENGTH: float = 0.80
const VALID_LANGS: Array[String] = ["VI", "EN"]

var storage_path: String = DEFAULT_PATH
var last_load_error: String = ""
var last_load_source: String = ""
var save_locked_future_version: bool = false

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

var graphics_quality: int = 2:
	set(value):
		graphics_quality = clampi(value, 0, 2) # 0=Low, 1=Medium, 2=High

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
	graphics_quality = 2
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
		"graphics_quality": graphics_quality,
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
			slowmo_mode = clampi(int(clampf(mode_val, 0.0, 2.0)), 0, 2)
	if raw.has("graphics_quality") and typeof(raw["graphics_quality"]) in [TYPE_INT, TYPE_FLOAT]:
		var q_val := float(raw["graphics_quality"])
		if is_finite(q_val):
			graphics_quality = clampi(int(clampf(q_val, 0.0, 2.0)), 0, 2)
	if raw.has("lang") and typeof(raw["lang"]) == TYPE_STRING:
		var candidate := String(raw["lang"]).strip_edges().to_upper()
		if candidate in VALID_LANGS:
			lang = candidate


static func migrate_settings_dict(raw: Dictionary) -> Dictionary:
	if raw.is_empty():
		return {}
	var v := int(raw.get("version", 1))
	if v < 1 or v > SCHEMA_VERSION:
		return {}
	var d := raw.duplicate(true)
	while v < SCHEMA_VERSION:
		if v == 1:
			if not d.has("reduce_camera_motion"):
				d["reduce_camera_motion"] = false
			if not d.has("shake_strength"):
				d["shake_strength"] = DEFAULT_SHAKE_STRENGTH if bool(d.get("shake_enabled", true)) else 0.0
		v += 1
		d["version"] = v
	d["version"] = SCHEMA_VERSION
	return d


func load_from_disk() -> bool:
	last_load_error = ""
	last_load_source = ""
	save_locked_future_version = false
	if storage_path.strip_edges() == "":
		last_load_error = "INVALID_PATH"
		return false
	var res := BinderStore.load_json_safe(storage_path, SCHEMA_VERSION)
	if not bool(res["ok"]):
		last_load_error = String(res["error"])
		last_load_source = String(res["source"])
		if last_load_error == "FUTURE_VERSION":
			save_locked_future_version = true
		return false
	last_load_source = String(res["source"])
	var migrated := migrate_settings_dict(res["data"] as Dictionary)
	if migrated.is_empty():
		last_load_error = "MIGRATION_FAILED"
		return false
	reset_defaults()
	apply_dict(migrated)
	return true


func save_to_disk() -> bool:
	if storage_path.strip_edges() == "" or save_locked_future_version:
		return false
	return BinderStore.save_json_atomic(storage_path, to_dict(), "\t", SCHEMA_VERSION) == OK


func _sanitize_unit_float(raw_value: Variant, fallback: float) -> float:
	if typeof(raw_value) not in [TYPE_FLOAT, TYPE_INT]:
		return fallback
	var parsed := float(raw_value)
	if not is_finite(parsed):
		return fallback
	return clampf(parsed, 0.0, 1.0)
