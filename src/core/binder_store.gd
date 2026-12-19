class_name BinderStore
extends RefCounted
## Persistent Single-Player Collector Binder & 24K Gold Heirloom Storage (`user://shiftward_binder.json`).
## 100% single-player local ownership (0% P2W, zero microtransactions).

const DEFAULT_PATH: String = "user://shiftward_binder.json"
const AUTOSAVE_PATH: String = "user://shiftward_autosave.json"
const PREFS_PATH: String = "user://shiftward_prefs.json"
const BINDER_VERSION: int = 2
const AUTOSAVE_VERSION: int = 2
const PREFS_VERSION: int = 2
const CORE_STARTER_UNLOCKS: Array[String] = ["L01", "L02", "L03", "L04", "L05", "L06"]
const ACTIVE_LEGEND_IDS: Array[String] = ["L01", "L02", "L03", "L04", "L05", "L06"]

const MILESTONE_IDS: Array[String] = [
	"M01_FIRST_OVERCLOCK",
	"M02_AWAKENED_SSR",
	"M03_VANGUARD_TACTICIAN",
	"M04_BOSS_SLAYER",
	"M05_GILDED_HEIRLOOM",
	"M06_UNTOUCHED_BASTION",
	"M07_HAZARD_CONQUEROR",
	"M08_APEX_ARCHITECT",
	"M09_ENDLESS_VOYAGER",
	"M10_GRAND_COLLECTOR",
]

var save_path: String = DEFAULT_PATH
var autosave_path: String = AUTOSAVE_PATH
var prefs_path: String = PREFS_PATH
var wins: int = 0
var unlocked: Dictionary = {} # legend_id -> { "owned": true, "copies": int, "best_finish": int, "seals": Array[String] }
var heirlooms: Array[Dictionary] = [] # [{ "id", "finish_tier": 4, "seal_id", "serial_tag", "bonus_atk", "bonus_def", "battle_mark", "win_num" }]
var career: Dictionary = {}
var milestones: Array[String] = []
var last_load_error: String = ""
var last_load_source: String = ""
var last_save_error: String = ""
var save_locked_future_version: bool = false
var last_autosave_error: String = ""
var last_autosave_source: String = ""
var last_prefs_error: String = ""
var last_prefs_source: String = ""


func _init(p_path: String = DEFAULT_PATH, p_autosave_path: String = AUTOSAVE_PATH, p_prefs_path: String = PREFS_PATH) -> void:
	save_path = p_path
	autosave_path = p_autosave_path
	prefs_path = p_prefs_path
	_init_defaults()
	load_from_disk()


# ==============================================================================
# CRASH-SAFE ATOMIC JSON IO (.tmp + .bak + RENAME, WEBGL2-SAFE, FUTURE-VERSION GUARD)
# ==============================================================================

static func _parse_json_dict(txt: String) -> Dictionary:
	if txt.strip_edges() == "":
		return {}
	var j := JSON.new()
	if j.parse(txt) != OK:
		return {}
	if typeof(j.data) != TYPE_DICTIONARY:
		return {}
	return j.data as Dictionary


static func _file_has_future_version(path: String, max_version: int) -> bool:
	if max_version <= 0 or path.strip_edges() == "":
		return false
	for fp: String in [path, path + ".bak"]:
		if FileAccess.file_exists(fp):
			var d := _parse_json_dict(FileAccess.get_file_as_string(fp))
			if not d.is_empty() and int(d.get("version", 0)) > max_version:
				return true
	return false


static func save_json_atomic(path: String, data: Dictionary, indent: String = "", max_version: int = 0) -> Error:
	if path.strip_edges() == "":
		return ERR_INVALID_PARAMETER
	# Never overwrite a player save stamped with a newer schema version!
	if _file_has_future_version(path, max_version):
		return ERR_FILE_NO_PERMISSION
	var tmp := path + ".tmp"
	var bak := path + ".bak"
	var payload_str := JSON.stringify(data, indent)
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	if not f.store_string(payload_str):
		f.close()
		return ERR_FILE_CANT_WRITE
	f.close()

	var abs_path := ProjectSettings.globalize_path(path)
	var abs_tmp := ProjectSettings.globalize_path(tmp)
	var abs_bak := ProjectSettings.globalize_path(bak)
	var is_web := OS.has_feature("web")

	if FileAccess.file_exists(path):
		var backed_up := false
		if not is_web:
			if DirAccess.rename_absolute(abs_path, abs_bak) == OK:
				backed_up = true
		if not backed_up:
			var old_txt := FileAccess.get_file_as_string(path)
			var bf := FileAccess.open(bak, FileAccess.WRITE)
			if bf != null:
				bf.store_string(old_txt)
				bf.close()

	if not is_web:
		if DirAccess.rename_absolute(abs_tmp, abs_path) == OK:
			return OK

	# WebGL2 IndexedDB fallback (or cross-volume rename fallback): write primary directly and clean .tmp
	var df := FileAccess.open(path, FileAccess.WRITE)
	if df == null:
		return FileAccess.get_open_error()
	if not df.store_string(payload_str):
		df.close()
		return ERR_FILE_CANT_WRITE
	df.close()
	if FileAccess.file_exists(tmp):
		DirAccess.remove_absolute(abs_tmp)
	return OK


static func load_json_safe(path: String, max_version: int, validator: Callable = Callable()) -> Dictionary:
	var primary_exists := FileAccess.file_exists(path)
	if primary_exists:
		var d := _parse_json_dict(FileAccess.get_file_as_string(path))
		if not d.is_empty():
			var v := int(d.get("version", 1))
			if v > max_version:
				return {
					"ok": false,
					"data": {},
					"source": "primary",
					"error": "FUTURE_VERSION",
					"found_version": v,
				}
			if v >= 1:
				d["version"] = v
				if not validator.is_valid() or bool(validator.call(d)):
					return { "ok": true, "data": d, "source": "primary", "error": "" }

	var bak := path + ".bak"
	var bak_exists := FileAccess.file_exists(bak)
	if bak_exists:
		var db := _parse_json_dict(FileAccess.get_file_as_string(bak))
		if not db.is_empty():
			var vb := int(db.get("version", 1))
			if vb > max_version:
				return {
					"ok": false,
					"data": {},
					"source": "backup",
					"error": "FUTURE_VERSION",
					"found_version": vb,
				}
			if vb >= 1:
				db["version"] = vb
				if not validator.is_valid() or bool(validator.call(db)):
					return { "ok": true, "data": db, "source": "backup", "error": "" }

	return {
		"ok": false,
		"data": {},
		"source": "",
		"error": "CORRUPT" if (primary_exists or bak_exists) else "NOT_FOUND",
	}


static func migrate_binder_dict(raw: Dictionary) -> Dictionary:
	if raw.is_empty():
		return {}
	var v := int(raw.get("version", 1))
	if v < 1 or v > BINDER_VERSION:
		return {}
	var d := raw.duplicate(true)
	while v < BINDER_VERSION:
		if v == 1:
			# v1 -> v2: introduce career profile dictionary & milestones array; lift legacy counters if present
			var legacy_wins := int(d.get("wins", 0))
			if not d.has("career") or typeof(d["career"]) != TYPE_DICTIONARY:
				d["career"] = {
					"runs_played": int(d.get("runs_played", legacy_wins)),
					"victories": legacy_wins,
					"best_score": int(d.get("best_score", 0)),
					"highest_wave": int(d.get("highest_wave", 5 if legacy_wins > 0 else 0)),
					"highest_hazard": int(d.get("highest_hazard", 0 if legacy_wins > 0 else -1)),
					"total_overclocks": int(d.get("total_overclocks", 0)),
					"total_kills": int(d.get("total_kills", 0)),
					"total_shifts": int(d.get("total_shifts", 0)),
				}
			if not d.has("milestones") or typeof(d["milestones"]) != TYPE_ARRAY:
				d["milestones"] = []
			if not d.has("heirlooms") or typeof(d["heirlooms"]) != TYPE_ARRAY:
				d["heirlooms"] = []
			if not d.has("unlocked") or typeof(d["unlocked"]) != TYPE_DICTIONARY:
				d["unlocked"] = {}
		v += 1
		d["version"] = v
	d["version"] = BINDER_VERSION
	return d


static func default_prefs() -> Dictionary:
	return {
		"version": PREFS_VERSION,
		"lang": "VI",
		"bgm_slider": 1.0,
		"sfx_slider": 1.0,
		"muted": false,
		"shake_enabled": true,
		"shake_strength": 1.0,
		"reduce_flashing": false,
		"slowmo_setting": 0,
	}


static func migrate_prefs_dict(raw: Dictionary) -> Dictionary:
	if raw.is_empty():
		return {}
	var v := int(raw.get("version", 1))
	if v < 1 or v > PREFS_VERSION:
		return {}
	var d := raw.duplicate(true)
	while v < PREFS_VERSION:
		if v == 1:
			# v1 -> v2: convert boolean shake_enabled into continuous shake_strength & add reduce_flashing + audio sliders
			var old_shake := bool(d.get("shake_enabled", true))
			if not d.has("shake_strength"):
				d["shake_strength"] = 1.0 if old_shake else 0.0
			if not d.has("reduce_flashing"):
				d["reduce_flashing"] = false
			if not d.has("bgm_slider"):
				d["bgm_slider"] = 1.0
			if not d.has("sfx_slider"):
				d["sfx_slider"] = 1.0
			if not d.has("muted"):
				d["muted"] = false
			if not d.has("slowmo_setting"):
				d["slowmo_setting"] = 0
			if not d.has("lang"):
				d["lang"] = "VI"
		v += 1
		d["version"] = v
	d["version"] = PREFS_VERSION
	return d


func _default_career() -> Dictionary:
	return {
		"runs_played": 0,
		"victories": 0,
		"best_score": 0,
		"highest_wave": 0,
		"highest_hazard": -1,
		"total_overclocks": 0,
		"total_kills": 0,
		"total_shifts": 0,
	}


func _init_defaults() -> void:
	wins = 0
	unlocked.clear()
	heirlooms.clear()
	career = _default_career()
	milestones.clear()
	for lid in CORE_STARTER_UNLOCKS:
		var def_finish := 2 if lid in ["L02", "L04", "L06"] else 1
		unlocked[lid] = {
			"owned": true,
			"copies": 1,
			"best_finish": def_finish,
			"seals": [],
		}


func load_from_disk() -> bool:
	last_load_error = ""
	last_load_source = ""
	save_locked_future_version = false
	var res := load_json_safe(save_path, BINDER_VERSION)
	if not bool(res["ok"]):
		last_load_error = String(res["error"])
		last_load_source = String(res["source"])
		if last_load_error == "FUTURE_VERSION":
			save_locked_future_version = true
		return false
	last_load_source = String(res["source"])
	var d := migrate_binder_dict(res["data"] as Dictionary)
	if d.is_empty():
		last_load_error = "MIGRATION_FAILED"
		return false
	wins = int(d.get("wins", 0))
	var u: Variant = d.get("unlocked", {})
	if typeof(u) == TYPE_DICTIONARY:
		for k in (u as Dictionary).keys():
			var ks := String(k)
			if ACTIVE_LEGEND_IDS.has(ks) and typeof(u[k]) == TYPE_DICTIONARY:
				unlocked[ks] = (u[k] as Dictionary).duplicate(true)
	# Ensure all 6 active Legends remain inspectable in 360° Holo Binder
	for lid in CORE_STARTER_UNLOCKS:
		if not unlocked.has(lid):
			unlocked[lid] = { "owned": true, "copies": 1, "best_finish": 2 if lid in ["L02", "L04", "L06"] else 1, "seals": [] }
	heirlooms.clear()
	var h_arr: Variant = d.get("heirlooms", [])
	if typeof(h_arr) == TYPE_ARRAY:
		for item in h_arr:
			if typeof(item) == TYPE_DICTIONARY and ACTIVE_LEGEND_IDS.has(String((item as Dictionary).get("id", ""))):
				heirlooms.append((item as Dictionary).duplicate(true))
	career = _default_career()
	var c_raw: Variant = d.get("career", {})
	if typeof(c_raw) == TYPE_DICTIONARY:
		var cd: Dictionary = c_raw
		for ck in career.keys():
			if cd.has(ck):
				career[ck] = int(cd[ck])
	milestones.clear()
	var m_raw: Variant = d.get("milestones", [])
	if typeof(m_raw) == TYPE_ARRAY:
		for mid in m_raw:
			var ms := String(mid)
			if MILESTONE_IDS.has(ms) and not milestones.has(ms):
				milestones.append(ms)
	return true


func save_to_disk() -> bool:
	if save_locked_future_version:
		return false
	var payload := {
		"version": BINDER_VERSION,
		"wins": wins,
		"unlocked": unlocked,
		"heirlooms": heirlooms,
		"career": career,
		"milestones": milestones,
	}
	return save_json_atomic(save_path, payload, "\t", BINDER_VERSION) == OK


# ==============================================================================
# MID-RUN AUTO-SAVE / CONTINUE SAVED RUN
# ==============================================================================

func save_active_run(state: Dictionary, custom_path: String = "") -> bool:
	var path := custom_path if custom_path != "" else autosave_path
	if state.is_empty():
		return false
	var out_state := state.duplicate(true)
	var v := int(out_state.get("version", AUTOSAVE_VERSION))
	if v > AUTOSAVE_VERSION:
		return false
	if v < AUTOSAVE_VERSION:
		out_state = SimEngine.migrate_run_state(out_state)
		if out_state.is_empty():
			return false
	out_state["version"] = AUTOSAVE_VERSION
	return save_json_atomic(path, out_state, "", AUTOSAVE_VERSION) == OK


func load_active_run(custom_path: String = "") -> Dictionary:
	var path := custom_path if custom_path != "" else autosave_path
	last_autosave_error = ""
	last_autosave_source = ""
	var run_validator := func(raw_dict: Dictionary) -> bool:
		var mig := SimEngine.migrate_run_state(raw_dict)
		if mig.is_empty():
			return false
		return bool(SimEngine.validate_run_state_schema(mig)["ok"])
	var res := load_json_safe(path, AUTOSAVE_VERSION, run_validator)
	if not bool(res["ok"]):
		last_autosave_error = String(res["error"])
		last_autosave_source = String(res["source"])
		return {}
	last_autosave_source = String(res["source"])
	var migrated := SimEngine.migrate_run_state(res["data"] as Dictionary)
	if migrated.is_empty() or not bool(SimEngine.validate_run_state_schema(migrated)["ok"]):
		last_autosave_error = "SCHEMA_INVALID"
		return {}
	return migrated


func has_active_run(custom_path: String = "") -> bool:
	var path := custom_path if custom_path != "" else autosave_path
	return not load_active_run(path).is_empty()


static func remove_save_files(path: String) -> void:
	if path.strip_edges() == "":
		return
	for ext: String in ["", ".bak", ".tmp"]:
		var fp: String = path + ext
		if FileAccess.file_exists(fp):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(fp))


func clear_active_run(custom_path: String = "") -> bool:
	var path := custom_path if custom_path != "" else autosave_path
	if _file_has_future_version(path, AUTOSAVE_VERSION):
		return false
	remove_save_files(path)
	return true


# ==============================================================================
# USER PREFERENCES PERSISTENCE (AUDIO, ACCESSIBILITY, LOCALE)
# ==============================================================================

func save_prefs(prefs: Dictionary, custom_path: String = "") -> bool:
	var path := custom_path if custom_path != "" else prefs_path
	var base := default_prefs()
	base["lang"] = "EN" if String(prefs.get("lang", base["lang"])).to_upper() == "EN" else "VI"
	base["bgm_slider"] = clampf(float(prefs.get("bgm_slider", base["bgm_slider"])), 0.0, 1.0)
	base["sfx_slider"] = clampf(float(prefs.get("sfx_slider", base["sfx_slider"])), 0.0, 1.0)
	base["muted"] = bool(prefs.get("muted", base["muted"]))
	base["shake_enabled"] = bool(prefs.get("shake_enabled", base["shake_enabled"]))
	base["shake_strength"] = clampf(float(prefs.get("shake_strength", base["shake_strength"])), 0.0, 1.0)
	base["reduce_flashing"] = bool(prefs.get("reduce_flashing", base["reduce_flashing"]))
	base["slowmo_setting"] = clampi(int(prefs.get("slowmo_setting", base["slowmo_setting"])), 0, 2)
	base["version"] = PREFS_VERSION
	return save_json_atomic(path, base, "\t", PREFS_VERSION) == OK


func load_prefs(custom_path: String = "") -> Dictionary:
	var path := custom_path if custom_path != "" else prefs_path
	last_prefs_error = ""
	last_prefs_source = ""
	var res := load_json_safe(path, PREFS_VERSION)
	if not bool(res["ok"]):
		last_prefs_error = String(res["error"])
		last_prefs_source = String(res["source"])
		return {}
	last_prefs_source = String(res["source"])
	var d := migrate_prefs_dict(res["data"] as Dictionary)
	if d.is_empty():
		last_prefs_error = "MIGRATION_FAILED"
		return {}
	var out := default_prefs()
	out["lang"] = "EN" if String(d.get("lang", "VI")).to_upper() == "EN" else "VI"
	out["bgm_slider"] = clampf(float(d.get("bgm_slider", 1.0)), 0.0, 1.0)
	out["sfx_slider"] = clampf(float(d.get("sfx_slider", 1.0)), 0.0, 1.0)
	out["muted"] = bool(d.get("muted", false))
	out["shake_enabled"] = bool(d.get("shake_enabled", true))
	out["shake_strength"] = clampf(float(d.get("shake_strength", 1.0)), 0.0, 1.0)
	out["reduce_flashing"] = bool(d.get("reduce_flashing", false))
	out["slowmo_setting"] = clampi(int(d.get("slowmo_setting", 0)), 0, 2)
	out["version"] = PREFS_VERSION
	return out


func get_active_run_summary(custom_path: String = "") -> Dictionary:
	var d := load_active_run(custom_path)
	if d.is_empty():
		return {}
	var sv_raw: Variant = d.get("seed_value", "20261218")
	var seed_i := String(sv_raw).to_int() if typeof(sv_raw) == TYPE_STRING else int(sv_raw)
	return {
		"wave": int(d.get("wave_index", 1)),
		"hazard": int(d.get("hazard_level", 0)),
		"core_hp": int(d.get("core_hp", SimEngine.MAX_CORE_HP)),
		"max_core_hp": int(d.get("max_core_hp", SimEngine.MAX_CORE_HP)),
		"endless": bool(d.get("endless_mode", false)),
		"seed": seed_i,
	}


# ==============================================================================
# CAREER PROFILE & 10 UNLOCKABLE STEAM MILESTONES
# ==============================================================================

func has_milestone(milestone_id: String) -> bool:
	return milestones.has(milestone_id)


func evaluate_milestones(sim_ctx: Dictionary) -> Array[String]:
	var newly_unlocked: Array[String] = []
	var grant := func(mid: String, cond: bool) -> void:
		if cond and not milestones.has(mid):
			milestones.append(mid)
			newly_unlocked.append(mid)

	var oc_count := int(sim_ctx.get("overclock_triggers", 0))
	var max_lv := int(sim_ctx.get("max_tower_level", 1))
	var drags := int(sim_ctx.get("vanguard_drags", 0))
	var boss_slain := bool(sim_ctx.get("boss_slain", false))
	var has_heirloom := (not heirlooms.is_empty()) or bool(sim_ctx.get("heirloom_engraved", false))
	var victory := bool(sim_ctx.get("victory", false))
	var core_hp_v := int(sim_ctx.get("core_hp", 0))
	var max_core_v := int(sim_ctx.get("max_core_hp", SimEngine.MAX_CORE_HP))
	var haz_lv := int(sim_ctx.get("hazard_level", 0))
	var wave_v := int(sim_ctx.get("wave_reached", int(sim_ctx.get("wave_index", 1))))
	var endless_v := bool(sim_ctx.get("endless_mode", false))

	grant.call("M01_FIRST_OVERCLOCK", oc_count >= 1 or int(career.get("total_overclocks", 0)) >= 1)
	grant.call("M02_AWAKENED_SSR", max_lv >= 3)
	grant.call("M03_VANGUARD_TACTICIAN", drags >= 5)
	grant.call("M04_BOSS_SLAYER", boss_slain or victory)
	grant.call("M05_GILDED_HEIRLOOM", has_heirloom)
	grant.call("M06_UNTOUCHED_BASTION", victory and core_hp_v >= max_core_v and max_core_v > 0)
	grant.call("M07_HAZARD_CONQUEROR", victory and haz_lv >= 2)
	grant.call("M08_APEX_ARCHITECT", victory and haz_lv >= 3)
	grant.call("M09_ENDLESS_VOYAGER", endless_v and wave_v >= 8)
	grant.call("M10_GRAND_COLLECTOR", count_owned() >= CORE_STARTER_UNLOCKS.size() and count_high_tier_legends() >= 3)

	if not newly_unlocked.is_empty():
		save_to_disk()
	return newly_unlocked


func record_run_result(sim: SimEngine, victory: bool) -> Array[String]:
	if sim == null or save_locked_future_version:
		return []
	var wm: Dictionary = sim.career_recorded
	var cur_oc := int(sim.telemetry.get("overclock_triggers", 0))
	var cur_kills := sim.kills_total
	var cur_shifts := int(sim.telemetry.get("shift_uses", 0))
	var add_run := 0 if bool(wm.get("run_counted", false)) else 1
	var add_victory := 1 if (victory and not bool(wm.get("victory_counted", false))) else 0
	var d_oc := maxi(0, cur_oc - int(wm.get("overclocks", 0)))
	var d_kills := maxi(0, cur_kills - int(wm.get("kills", 0)))
	var d_shifts := maxi(0, cur_shifts - int(wm.get("shifts", 0)))

	career["runs_played"] = int(career.get("runs_played", 0)) + add_run
	if add_victory > 0:
		career["victories"] = int(career.get("victories", 0)) + add_victory
	if victory:
		career["highest_hazard"] = maxi(int(career.get("highest_hazard", -1)), sim.hazard_level)
	career["best_score"] = maxi(int(career.get("best_score", 0)), sim.run_score)
	var w_reached := maxi(sim.wave_index, int(sim.telemetry.get("wave_reached", sim.wave_index)))
	career["highest_wave"] = maxi(int(career.get("highest_wave", 0)), w_reached)
	career["total_overclocks"] = int(career.get("total_overclocks", 0)) + d_oc
	career["total_kills"] = int(career.get("total_kills", 0)) + d_kills
	career["total_shifts"] = int(career.get("total_shifts", 0)) + d_shifts

	sim.career_recorded = {
		"run_counted": true,
		"victory_counted": bool(wm.get("victory_counted", false)) or victory,
		"kills": maxi(cur_kills, int(wm.get("kills", 0))),
		"overclocks": maxi(cur_oc, int(wm.get("overclocks", 0))),
		"shifts": maxi(cur_shifts, int(wm.get("shifts", 0))),
	}

	var max_lv := 1
	for tid in sim.towers.keys():
		max_lv = maxi(max_lv, int(sim.towers[tid].get("level", 1)))
	for lid in sim.run_legend_stats.keys():
		max_lv = maxi(max_lv, int(sim.run_legend_stats[lid].get("max_lv", 1)))

	var newly := evaluate_milestones({
		"overclock_triggers": cur_oc,
		"max_tower_level": max_lv,
		"vanguard_drags": int(sim.telemetry.get("vanguard_drags", 0)),
		"boss_slain": victory,
		"heirloom_engraved": sim.heirloom_engraved,
		"victory": victory,
		"core_hp": sim.core_hp,
		"max_core_hp": sim.max_core_hp,
		"hazard_level": sim.hazard_level,
		"wave_reached": w_reached,
		"endless_mode": sim.endless_mode,
	})
	save_to_disk()
	return newly


func record_card_acquired(card_inst: Dictionary) -> void:
	var lid := String(card_inst.get("id", ""))
	if not lid.begins_with("L"):
		return
	var fin := int(card_inst.get("finish_tier", 0))
	var seal := String(card_inst.get("seal_id", ""))
	if not unlocked.has(lid):
		unlocked[lid] = { "owned": true, "copies": 0, "best_finish": 0, "seals": [] }
	var entry: Dictionary = unlocked[lid]
	entry["owned"] = true
	entry["copies"] = int(entry.get("copies", 0)) + 1
	entry["best_finish"] = maxi(int(entry.get("best_finish", 0)), fin)
	var seal_list: Array = entry.get("seals", [])
	if seal != "" and not seal_list.has(seal):
		seal_list.append(seal)
	entry["seals"] = seal_list
	save_to_disk()


func engrave_heirloom(
	legend_id: String,
	seal_id: String,
	bonus_atk: int,
	bonus_def: int,
	total_dmg: float,
	serial_base: String
) -> Dictionary:
	if save_locked_future_version:
		last_save_error = "FUTURE_VERSION"
		return {}
	var next_wins := wins + 1
	var dmg_k := "%.1fk" % (maxf(100.0, total_dmg) / 1000.0)
	var mark := "WIN#%02d · %s DMG" % [next_wins, dmg_k]
	var heirloom := {
		"id": legend_id,
		"finish_tier": 4, # 24K Brushed Gold Heirloom!
		"seal_id": seal_id,
		"serial_tag": "%s *24K" % serial_base,
		"bonus_atk": maxi(20, bonus_atk),
		"bonus_def": maxi(15, bonus_def),
		"battle_mark": mark,
		"win_num": next_wins,
	}
	var next_heirlooms: Array[Dictionary] = []
	for h in heirlooms:
		next_heirlooms.append(h.duplicate(true))
	next_heirlooms.append(heirloom)
	if next_heirlooms.size() > 24:
		next_heirlooms.pop_front()

	var next_unlocked: Dictionary = unlocked.duplicate(true)
	if not next_unlocked.has(legend_id):
		next_unlocked[legend_id] = { "owned": true, "copies": 1, "best_finish": 4, "seals": [] }
	else:
		next_unlocked[legend_id]["owned"] = true
		next_unlocked[legend_id]["best_finish"] = 4
	if seal_id != "" and not (next_unlocked[legend_id]["seals"] as Array).has(seal_id):
		(next_unlocked[legend_id]["seals"] as Array).append(seal_id)

	var payload := {
		"version": BINDER_VERSION,
		"wins": next_wins,
		"unlocked": next_unlocked,
		"heirlooms": next_heirlooms,
		"career": career,
		"milestones": milestones,
	}
	if save_json_atomic(save_path, payload, "\t", BINDER_VERSION) != OK:
		last_save_error = "WRITE_FAILED"
		return {}

	# Commit in-memory collection only after atomic disk write succeeds!
	wins = next_wins
	heirlooms = next_heirlooms
	unlocked = next_unlocked
	last_save_error = ""
	return heirloom


func is_owned(legend_id: String) -> bool:
	return unlocked.has(legend_id) and bool(unlocked[legend_id].get("owned", false))


func get_best_finish(legend_id: String) -> int:
	if not unlocked.has(legend_id):
		return 0
	return int(unlocked[legend_id].get("best_finish", 0))


func get_heirloom_for(legend_id: String) -> Dictionary:
	for i in range(heirlooms.size() - 1, -1, -1):
		if String(heirlooms[i].get("id", "")) == legend_id:
			return heirlooms[i]
	return {}


func count_owned() -> int:
	var c := 0
	for k in unlocked.keys():
		if bool(unlocked[k].get("owned", false)):
			c += 1
	return c


func count_high_tier_legends() -> int:
	var c := 0
	for lid in ACTIVE_LEGEND_IDS:
		var has_h := not get_heirloom_for(lid).is_empty()
		var fin := get_best_finish(lid)
		if fin >= 3 or has_h:
			c += 1
	return c
