class_name BinderStore
extends RefCounted
## Persistent Single-Player Collector Binder & 24K Gold Heirloom Storage (`user://shiftward_binder.json`).
## 100% single-player local ownership (0% P2W, zero microtransactions).

const DEFAULT_PATH: String = "user://shiftward_binder.json"
const CORE_STARTER_UNLOCKS: Array[String] = ["L01", "L02", "L03", "L04", "L05", "L06"]
const ACTIVE_LEGEND_IDS: Array[String] = ["L01", "L02", "L03", "L04", "L05", "L06"]

var save_path: String = DEFAULT_PATH
var wins: int = 0
var unlocked: Dictionary = {} # legend_id -> { "owned": true, "copies": int, "best_finish": int, "seals": Array[String] }
var heirlooms: Array[Dictionary] = [] # [{ "id", "finish_tier": 4, "seal_id", "serial_tag", "bonus_atk", "bonus_def", "battle_mark", "win_num" }]


func _init(p_path: String = DEFAULT_PATH) -> void:
	save_path = p_path
	_init_defaults()
	load_from_disk()


func _init_defaults() -> void:
	wins = 0
	unlocked.clear()
	heirlooms.clear()
	for lid in CORE_STARTER_UNLOCKS:
		var def_finish := 3 if lid in ["L02", "L04", "L06"] else 1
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
			unlocked[lid] = { "owned": true, "copies": 1, "best_finish": 3 if lid in ["L02", "L04", "L06"] else 1, "seals": [] }
	heirlooms.clear()
	var h_arr: Variant = d.get("heirlooms", [])
	if typeof(h_arr) == TYPE_ARRAY:
		for item in h_arr:
			if typeof(item) == TYPE_DICTIONARY and ACTIVE_LEGEND_IDS.has(String((item as Dictionary).get("id", ""))):
				heirlooms.append((item as Dictionary).duplicate(true))
	return true


func save_to_disk() -> bool:
	var payload := {
		"version": 1,
		"wins": wins,
		"unlocked": unlocked,
		"heirlooms": heirlooms,
	}
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(payload, "\t"))
	f.close()
	return true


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
