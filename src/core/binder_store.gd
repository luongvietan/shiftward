class_name BinderStore
extends RefCounted
## Persistent Single-Player Collector Binder & 24K Gold Heirloom Storage (`user://shiftward_binder.json`).
## 100% single-player local ownership (0% P2W, zero microtransactions).

const DEFAULT_PATH: String = "user://shiftward_binder.json"
const AUTOSAVE_PATH: String = "user://shiftward_autosave.json"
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
var wins: int = 0
var unlocked: Dictionary = {} # legend_id -> { "owned": true, "copies": int, "best_finish": int, "seals": Array[String] }
var heirlooms: Array[Dictionary] = [] # [{ "id", "finish_tier": 4, "seal_id", "serial_tag", "bonus_atk", "bonus_def", "battle_mark", "win_num" }]
var career: Dictionary = {}
var milestones: Array[String] = []


func _init(p_path: String = DEFAULT_PATH, p_autosave_path: String = AUTOSAVE_PATH) -> void:
	save_path = p_path
	autosave_path = p_autosave_path
	_init_defaults()
	load_from_disk()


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
	if not FileAccess.file_exists(save_path):
		return false
	var txt := FileAccess.get_file_as_string(save_path)
	var parsed = JSON.parse_string(txt)
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	var d: Dictionary = parsed
	wins = int(d.get("wins", 0))
	var u: Variant = d.get("unlocked", {})
	if typeof(u) == TYPE_DICTIONARY:
		for k in (u as Dictionary).keys():
			var ks := String(k)
			if ACTIVE_LEGEND_IDS.has(ks):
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
	var payload := {
		"version": 2,
		"wins": wins,
		"unlocked": unlocked,
		"heirlooms": heirlooms,
		"career": career,
		"milestones": milestones,
	}
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(payload, "\t"))
	f.close()
	return true


# ==============================================================================
# MID-RUN AUTO-SAVE / CONTINUE SAVED RUN
# ==============================================================================

func save_active_run(state: Dictionary, custom_path: String = "") -> bool:
	var path := custom_path if custom_path != "" else autosave_path
	if state.is_empty():
		return false
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(state))
	f.close()
	return true


func load_active_run(custom_path: String = "") -> Dictionary:
	var path := custom_path if custom_path != "" else autosave_path
	if not FileAccess.file_exists(path):
		return {}
	var txt := FileAccess.get_file_as_string(path)
	var parsed = JSON.parse_string(txt)
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	var d: Dictionary = parsed
	if int(d.get("version", 0)) != 1:
		return {}
	return d


func has_active_run(custom_path: String = "") -> bool:
	var path := custom_path if custom_path != "" else autosave_path
	return not load_active_run(path).is_empty()


func clear_active_run(custom_path: String = "") -> void:
	var path := custom_path if custom_path != "" else autosave_path
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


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
	if sim == null:
		return []
	career["runs_played"] = int(career.get("runs_played", 0)) + 1
	if victory:
		career["victories"] = int(career.get("victories", 0)) + 1
		career["highest_hazard"] = maxi(int(career.get("highest_hazard", -1)), sim.hazard_level)
	career["best_score"] = maxi(int(career.get("best_score", 0)), sim.run_score)
	var w_reached := maxi(sim.wave_index, int(sim.telemetry.get("wave_reached", sim.wave_index)))
	career["highest_wave"] = maxi(int(career.get("highest_wave", 0)), w_reached)
	career["total_overclocks"] = int(career.get("total_overclocks", 0)) + int(sim.telemetry.get("overclock_triggers", 0))
	career["total_kills"] = int(career.get("total_kills", 0)) + sim.kills_total
	career["total_shifts"] = int(career.get("total_shifts", 0)) + int(sim.telemetry.get("shift_uses", 0))

	var max_lv := 1
	for tid in sim.towers.keys():
		max_lv = maxi(max_lv, int(sim.towers[tid].get("level", 1)))
	for lid in sim.run_legend_stats.keys():
		max_lv = maxi(max_lv, int(sim.run_legend_stats[lid].get("max_lv", 1)))

	var newly := evaluate_milestones({
		"overclock_triggers": int(sim.telemetry.get("overclock_triggers", 0)),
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
	wins += 1
	var dmg_k := "%.1fk" % (maxf(100.0, total_dmg) / 1000.0)
	var mark := "WIN#%02d · %s DMG" % [wins, dmg_k]
	var heirloom := {
		"id": legend_id,
		"finish_tier": 4, # 24K Brushed Gold Heirloom!
		"seal_id": seal_id,
		"serial_tag": "%s ★24K" % serial_base,
		"bonus_atk": maxi(20, bonus_atk),
		"bonus_def": maxi(15, bonus_def),
		"battle_mark": mark,
		"win_num": wins,
	}
	heirlooms.append(heirloom)
	if heirlooms.size() > 24:
		heirlooms.pop_front()
	if not unlocked.has(legend_id):
		unlocked[legend_id] = { "owned": true, "copies": 1, "best_finish": 4, "seals": [] }
	else:
		unlocked[legend_id]["owned"] = true
		unlocked[legend_id]["best_finish"] = 4
	if seal_id != "" and not (unlocked[legend_id]["seals"] as Array).has(seal_id):
		(unlocked[legend_id]["seals"] as Array).append(seal_id)
	save_to_disk()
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
