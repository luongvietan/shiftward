class_name SimEngine
extends RefCounted
## Pure Deterministic Simulation Core for SHIFTWARD v0.4 — Legends of the Faultline.
## Zero Godot SceneTree/Node dependency — runs identically in Desktop, WebGL2, and Headless CI!
## Supports:
##  - 12 Original Legends (L01..L12) across 6 Elements (PYRO, VOLT, CRYO, KINETIC, CORRODE, AETHER)
##  - Dual-Cast [HIGH] Foundation Legends & [PATH] Vanguard Legends (ZERO BFS path blocking!)
##  - Vanguard Blocking (Block 1..3), Melee Combat, Thorns, Drag-Blocked-Enemies-on-Shift & Retreat-to-Discard
##  - Merge -> Holo Awakening (Lv1 Base -> Lv2 +35% Passive -> Lv3 +85% SSR Ult)
##  - Faultline Overclock (x3.0-6.0) + 0.45s Holographic Legend Cut-In + Signature Overclock Ultimates
##  - Booster Pack Rewards (Rolled Finishes + 6 Tectonic Seals) & Victory 24K Gold Heirloom Engraving

enum Phase { WAVE_PREP = 0, WAVE_COMBAT = 1, DRAFT_REWARD = 2, RELIC_REWARD = 3, VICTORY = 4, DEFEAT = 5 }

const FIXED_DT: float = 1.0 / 30.0
const MAX_CORE_HP: int = 15
const MAX_WAVES: int = 5
const RUN_SAVE_VERSION: int = 2
const OVERCLOCK_BASE_PULSE_DMG: float = 26.0
const KILL_ENERGY_THRESHOLD: int = 7
const TARGET_MODES: Array[String] = ["FIRST", "STRONGEST", "WEAKEST", "CLOSEST"]

var rng: SeededRng
var board: Board6x6
var deck: DeckController
var binder: BinderStore = null

# Registries loaded from JSON
var legend_defs: Dictionary = {}
var tower_defs: Dictionary = {}
var card_defs: Dictionary = {}
var enemy_defs: Dictionary = {}
var relic_defs: Dictionary = {}
var wave_defs: Array = []
var starter_deck_ids: Array = []

var hazard_level: int = 0
var max_core_hp: int = MAX_CORE_HP
var endless_mode: bool = false
var run_score: int = 0
var _r05_used_this_wave: bool = false

# Run State
var phase: int = Phase.WAVE_PREP
var wave_index: int = 1 # 1..5 (6+ in Endless Overdrive Mode)
var core_hp: int = MAX_CORE_HP
var gold: int = 20
var relics: Array[String] = []
var towers: Dictionary = {} # tower_id -> Dictionary (both [HIGH] and [PATH] Legends!)
var enemies: Array[Dictionary] = []
var projectiles: Array[Dictionary] = []
var passive_links: Array = []
var tower_conduit_bonuses: Dictionary = {}
var triad_cooldowns: Dictionary = {}

var dist_field: PackedInt32Array = PackedInt32Array()
var flow_dir: PackedInt32Array = PackedInt32Array()
var current_path: PackedInt32Array = PackedInt32Array()

# Wave spawning & tracking
var _spawn_queue: Array[Dictionary] = []
var wave_elapsed: float = 0.0
var total_run_time: float = 0.0
var kills_total: int = 0
var _kills_since_shift_refill: int = 0

# Booster Pack / Draft / Relic / Heirloom offers
var current_booster_pack: Array[Dictionary] = [] # 3 rich booster cards with finish_tier & seal_id
var current_draft_choices: Array[String] = []    # Compatibility IDs mirrored from current_booster_pack
var current_relic_offers: Array[String] = []     # Seeded 3-relic draft excluding owned Relics
var current_relic_choices: Array[String] = []    # Backwards-compat mirror of current_relic_offers
var run_legend_stats: Dictionary = {}            # legend_id -> { total_dmg, best_finish, seal_id, bonus_atk, bonus_def, max_lv }
var victory_mvp_candidates: Array[Dictionary] = []
var heirloom_engraved: bool = false

# Plan-phase Undo stack
var _undo_stack: Array[Dictionary] = []

# Event log drained by View layer every frame
var sim_events: Array[Dictionary] = []

# Telemetry counters
var telemetry: Dictionary = {}
var career_recorded: Dictionary = {
	"run_counted": false,
	"victory_counted": false,
	"kills": 0,
	"overclocks": 0,
	"shifts": 0,
}

var _next_tower_id: int = 1
var _next_enemy_id: int = 1
var _next_proj_id: int = 1


static func get_hazard_config(lv: int) -> Dictionary:
	match clampi(lv, 0, 3):
		1:
			return {
				"hp_mult": 1.18, "armor_add": 4.0, "start_core_hp": 15,
				"boss_lock_dur": 4.5, "boss_dual_slam": false, "score_mult": 1.25,
			}
		2:
			return {
				"hp_mult": 1.35, "armor_add": 7.0, "start_core_hp": 12,
				"boss_lock_dur": 5.5, "boss_dual_slam": false, "score_mult": 1.60,
			}
		3:
			return {
				"hp_mult": 1.55, "armor_add": 10.0, "start_core_hp": 10,
				"boss_lock_dur": 5.5, "boss_dual_slam": true, "score_mult": 2.10,
			}
		_:
			return {
				"hp_mult": 1.0, "armor_add": 0.0, "start_core_hp": 15,
				"boss_lock_dur": 4.0, "boss_dual_slam": false, "score_mult": 1.0,
			}


func init_with_data(data_bundle: Dictionary, seed_val: int = 20261218, p_binder: BinderStore = null, hazard_lv: int = 0) -> void:
	legend_defs = data_bundle.get("legends", data_bundle["towers"])
	tower_defs = data_bundle["towers"]
	card_defs = data_bundle["cards"]
	enemy_defs = data_bundle["enemies"]
	relic_defs = data_bundle["relics"]
	wave_defs = data_bundle["waves"]
	starter_deck_ids = data_bundle["starter_deck"]
	binder = p_binder
	start_new_run(seed_val, hazard_lv)


func start_new_run(seed_val: int = 20261218, hazard_lv: int = -1) -> void:
	if hazard_lv >= 0:
		hazard_level = clampi(hazard_lv, 0, 3)
	var hcfg := get_hazard_config(hazard_level)
	rng = SeededRng.new(seed_val)
	board = Board6x6.new()
	deck = DeckController.new()
	deck.setup(rng, card_defs, starter_deck_ids, legend_defs)

	phase = Phase.WAVE_PREP
	wave_index = 1
	endless_mode = false
	max_core_hp = int(hcfg["start_core_hp"])
	core_hp = max_core_hp
	gold = 20
	run_score = 0
	_r05_used_this_wave = false
	career_recorded = {
		"run_counted": false,
		"victory_counted": false,
		"kills": 0,
		"overclocks": 0,
		"shifts": 0,
	}
	relics.clear()
	towers.clear()
	enemies.clear()
	projectiles.clear()
	triad_cooldowns.clear()
	_spawn_queue.clear()
	_undo_stack.clear()
	sim_events.clear()
	current_booster_pack.clear()
	current_draft_choices.clear()
	current_relic_offers.clear()
	current_relic_choices.clear()
	run_legend_stats.clear()
	victory_mvp_candidates.clear()
	heirloom_engraved = false

	wave_elapsed = 0.0
	total_run_time = 0.0
	kills_total = 0
	_kills_since_shift_refill = 0
	_next_tower_id = 1
	_next_enemy_id = 1
	_next_proj_id = 1

	telemetry = {
		"seed": seed_val,
		"hazard_level": hazard_level,
		"endless_mode": false,
		"run_score": 0,
		"max_core_hp": max_core_hp,
		"time_to_first_build_sec": -1.0,
		"time_to_first_shift_sec": -1.0,
		"build_uses": 0,
		"shift_uses": 0,
		"spell_uses": 0,
		"overclock_triggers": 0,
		"blocked_shift_attempts": 0,
		"vanguard_blocks": 0,
		"vanguard_drags": 0,
		"vanguard_retreats": 0,
		"wave_reached": 1,
		"victory": false,
		"core_hp_end": max_core_hp,
		"unspent_mana_at_death": 0,
		"run_duration_sec": 0.0,
		"kills_total": 0,
		"merges_done": 0,
	}

	# Pre-placed 2 starter SSR Legends matching 90s Faultline tutorial:
	# L02 MORRIGAN (VOLT, [HIGH]) @ (1,3) & L04 LINGXIA (CRYO, [HIGH]) @ (2,4)
	# Deploying L03 QINGLING (CORRODE) or L06 VESPERA (AETHER) @ (3,4) -> Sliding Row 4 LEFT (-1) -> INSTANT 3-ELEMENT OVERCLOCK x3 + Cut-In!
	_place_tower_internal("L02", Board6x6.to_idx(1, 3), 1)
	_place_tower_internal("L04", Board6x6.to_idx(2, 4), 1)

	_recompute_path_and_conduits()
	deck.start_wave_hand(has_relic("R01"), wave_index)
	_emit("run_started", { "seed": seed_val, "wave": wave_index, "hazard_level": hazard_level })


func has_relic(relic_id: String) -> bool:
	return relics.has(relic_id)


func _emit(event_type: String, payload: Dictionary = {}) -> void:
	var ev := payload.duplicate()
	ev["type"] = event_type
	sim_events.append(ev)


func drain_events() -> Array[Dictionary]:
	var copy := sim_events.duplicate()
	sim_events.clear()
	return copy


func get_tower_effective_stats(tid: int) -> Dictionary:
	if not towers.has(tid):
		return { "damage": 0.0, "attack_rate": 0.0, "range": 0.0 }
	var t: Dictionary = towers[tid]
	var tdef: Dictionary = tower_defs.get(String(t.get("def_id", "")), {})
	if tdef.is_empty():
		return { "damage": 0.0, "attack_rate": 0.0, "range": 0.0 }
	var level := int(t.get("level", 1))
	var c_idx := int(t.get("cell_idx", 0))
	var bonus: Dictionary = tower_conduit_bonuses.get(tid, {})
	var eff_range := float(tdef.get("range", 2.0)) + (0.25 if level >= 2 else 0.0) + (0.20 if level >= 3 else 0.0)
	var as_bonus := float(bonus.get("as_pct", 0.0)) \
		+ (0.28 if (c_idx >= 0 and c_idx < Board6x6.CELL_COUNT and board.runes[c_idx] == Board6x6.SlabRune.HASTE) else 0.0) \
		+ (0.12 if level >= 2 else 0.0)
	var eff_rate := float(tdef.get("attack_rate", 1.0)) * (1.0 + as_bonus)
	var raw_base_dmg := float(tdef.get("damage", 10.0))
	var copy_ratio := float(tdef.get("copy_adjacent_ratio", 0.0))
	if copy_ratio > 0.0:
		raw_base_dmg = maxf(raw_base_dmg, float(bonus.get("max_adj_damage", 0.0)) * copy_ratio)
	var lv_dmg_mult := _level_stat_mult(level)
	var seal_atk_mult := 1.20 if String(t.get("seal_id", "")) == "BLOODFORGE" else 1.0
	var bonus_atk_scale := 1.0 + float(t.get("bonus_atk", 0)) / maxf(100.0, float(tdef.get("atk", 150)))
	var gold_atk_mult := 1.0 + (minf(0.40, floorf(float(gold) / 80.0) * 0.08) if has_relic("R08") else 0.0)
	var eff_dmg := raw_base_dmg * lv_dmg_mult * seal_atk_mult * bonus_atk_scale * gold_atk_mult
	return {
		"damage": eff_dmg,
		"attack_rate": eff_rate,
		"range": eff_range,
	}


func _level_stat_mult(level: int) -> float:
	if level >= 3:
		return 1.85 # Lv3 SSR Prism: +85% ATK/DEF!
	elif level == 2:
		return 1.35 # Lv2 Holo: +35% ATK/DEF!
	return 1.0


func _calc_vanguard_max_hp(tdef: Dictionary, level: int, bonus_def: int, seal_id: String) -> float:
	var base_def := float(tdef.get("def", 200)) + float(bonus_def)
	var seal_mult := 1.25 if seal_id == "BULWARK" else 1.0
	return floorf(base_def * seal_mult * _level_stat_mult(level))


func _place_tower_internal(tower_def_id: String, cell_idx: int, level: int = 1, card_inst: Dictionary = {}, deploy_cost: int = 0) -> int:
	var tdef: Dictionary = tower_defs[tower_def_id]
	var real_id := String(tdef["id"])
	var tid := _next_tower_id
	_next_tower_id += 1

	var rar := String(tdef.get("rarity", "R"))
	var default_fin := 3 if rar == "SSR" else (1 if rar == "SR" else 0)
	var fin := int(card_inst.get("finish_tier", default_fin))
	var seal := String(card_inst.get("seal_id", ""))
	var b_atk := int(card_inst.get("bonus_atk", 0))
	var b_def := int(card_inst.get("bonus_def", 0))
	var mark := String(card_inst.get("battle_mark", ""))
	var slot := String(tdef.get("deploy_slot", "HIGH"))
	var base_block := int(tdef.get("block", 0))
	var block_cap := (base_block + (1 if seal == "BULWARK" else 0) + (1 if level >= 2 and slot == "PATH" else 0) + (1 if has_relic("R04") else 0)) if slot == "PATH" else 0
	var max_hp := _calc_vanguard_max_hp(tdef, level, b_def, seal)

	var saved_card := card_inst.duplicate(true)
	if saved_card.is_empty():
		saved_card = {
			"uid": -tid, "id": real_id, "finish_tier": fin, "seal_id": seal,
			"serial_tag": String(tdef.get("serial", "001/012")),
			"bonus_atk": b_atk, "bonus_def": b_def, "awaken_lv": level, "battle_mark": mark,
		}

	towers[tid] = {
		"id": tid,
		"def_id": real_id,
		"name": String(tdef["name"]),
		"title": String(tdef.get("title", "")),
		"tag": String(tdef["tag"]),
		"rarity": rar,
		"deploy_slot": slot,
		"color": String(tdef["color"]),
		"serial": String(tdef.get("serial", "001/012")),
		"voxel_id": String(tdef.get("voxel_id", "legend_" + real_id)),
		"level": level,
		"finish_tier": fin,
		"seal_id": seal,
		"bonus_atk": b_atk,
		"bonus_def": b_def,
		"battle_mark": mark,
		"card_inst": saved_card,
		"deploy_cost": deploy_cost,
		"cell_idx": cell_idx,
		"targeting_mode": "FIRST",
		"cooldown": 0.0,
		"overclock_timer": 0.0,
		"overclock_mult": 1.0,
		"total_dmg": 0.0,
		"hp": max_hp,
		"max_hp": max_hp,
		"block_cap": block_cap,
		"blocked_enemy_ids": [],
		"hits_taken_nova": 0,
		"hit_flash": 0.0,
		"aim_fx": float(Board6x6.from_idx(cell_idx).x) + 0.5,
		"aim_fy": float(Board6x6.from_idx(cell_idx).y) + 1.2,
	}
	board.tower_ids[cell_idx] = tid
	_touch_run_stat(real_id, fin, seal, b_atk, b_def, level)
	return tid


func _touch_run_stat(legend_id: String, fin: int, seal: String, b_atk: int, b_def: int, lv: int) -> void:
	if not run_legend_stats.has(legend_id):
		run_legend_stats[legend_id] = {
			"id": legend_id, "total_dmg": 0.0, "best_finish": fin,
			"seal_id": seal, "bonus_atk": b_atk, "bonus_def": b_def, "max_lv": lv,
		}
	else:
		var st: Dictionary = run_legend_stats[legend_id]
		st["best_finish"] = maxi(int(st["best_finish"]), fin)
		if seal != "":
			st["seal_id"] = seal
		st["bonus_atk"] = maxi(int(st["bonus_atk"]), b_atk)
		st["bonus_def"] = maxi(int(st["bonus_def"]), b_def)
		st["max_lv"] = maxi(int(st["max_lv"]), lv)


func _record_legend_dmg(t: Dictionary, dmg: float) -> void:
	t["total_dmg"] = float(t["total_dmg"]) + dmg
	var lid := String(t["def_id"])
	if run_legend_stats.has(lid):
		run_legend_stats[lid]["total_dmg"] = float(run_legend_stats[lid]["total_dmg"]) + dmg


func _get_live_enemy_cells() -> PackedInt32Array:
	var arr := PackedInt32Array()
	for e in enemies:
		if bool(e["alive"]):
			var ex := clampi(int(floorf(float(e["fx"]))), 0, Board6x6.SIZE - 1)
			var ey := clampi(int(floorf(float(e["fy"]))), 0, Board6x6.SIZE - 1)
			arr.append(Board6x6.to_idx(ex, ey))
	return arr


func _recompute_path_and_conduits() -> void:
	var bfs := BfsPathValidator.validate_and_build_flow(board, _get_live_enemy_cells())
	if bool(bfs["valid"]):
		dist_field = bfs["dist"]
		flow_dir = bfs["flow_dir"]
		current_path = bfs["path"]
	var cond := OverclockSolver.compute_passive_conduits(board, towers, has_relic("R03"), legend_defs)
	passive_links = cond["links"]
	tower_conduit_bonuses = cond["tower_bonuses"]


func _push_undo_snapshot() -> void:
	if phase != Phase.WAVE_PREP:
		return
	var snap := {
		"board": board.clone_board(),
		"deck": deck.serialize_state(),
		"towers": towers.duplicate(true),
		"next_tower_id": _next_tower_id,
		"gold": gold,
		"telemetry": telemetry.duplicate(true),
		"run_legend_stats": run_legend_stats.duplicate(true),
		"triad_cooldowns": triad_cooldowns.duplicate(true),
		"r05_used_this_wave": _r05_used_this_wave,
		"rng_streams": rng.serialize_streams() if rng != null else {},
	}
	_undo_stack.append(snap)
	if _undo_stack.size() > 15:
		_undo_stack.pop_front()


func can_undo() -> bool:
	return phase == Phase.WAVE_PREP and _undo_stack.size() > 0


func undo_prep_action() -> bool:
	if not can_undo():
		return false
	var snap: Dictionary = _undo_stack.pop_back()
	board = snap["board"]
	deck.restore_state(snap["deck"])
	towers = snap["towers"]
	_next_tower_id = int(snap["next_tower_id"])
	gold = int(snap["gold"])
	telemetry = snap["telemetry"]
	run_legend_stats = snap["run_legend_stats"]
	triad_cooldowns = (snap.get("triad_cooldowns", {}) as Dictionary).duplicate(true)
	_r05_used_this_wave = bool(snap.get("r05_used_this_wave", false))
	if rng != null and snap.has("rng_streams") and typeof(snap["rng_streams"]) == TYPE_DICTIONARY:
		rng.restore_streams(snap["rng_streams"] as Dictionary)
	_recompute_path_and_conduits()
	_recompute_run_score()
	_emit("undo_applied", {})
	return true


# ==============================================================================
# PLAYER COMMANDS: DEPLOY / AWAKEN / SPELL / RUNE / SHIFT / BOOSTER / HEIRLOOM
# ==============================================================================

func cycle_tower_targeting(tid: int) -> String:
	if not towers.has(tid):
		return ""
	var cur_mode := String(towers[tid].get("targeting_mode", "FIRST"))
	var idx := TARGET_MODES.find(cur_mode)
	var next_mode: String = TARGET_MODES[(idx + 1) % TARGET_MODES.size()] if idx >= 0 else TARGET_MODES[0]
	towers[tid]["targeting_mode"] = next_mode
	_emit("tower_targeting_changed", {
		"tower_id": tid,
		"mode": next_mode,
		"cell_idx": int(towers[tid]["cell_idx"]),
	})
	return next_mode


func recall_legend(tid: int) -> Dictionary:
	if (phase != Phase.WAVE_PREP and phase != Phase.WAVE_COMBAT) or not towers.has(tid):
		return { "ok": false, "reason": "INVALID_TOWER" }

	var t: Dictionary = towers[tid]
	var saved_card: Dictionary = t.get("card_inst", {}).duplicate(true)
	if saved_card.is_empty() or int(saved_card.get("uid", -1)) < 0:
		return { "ok": false, "reason": "GARRISON_LOCKED" }

	if phase == Phase.WAVE_PREP:
		_push_undo_snapshot()

	var cell_idx := int(t["cell_idx"])
	var def_id := String(t["def_id"])
	var tag := String(t["tag"])

	_release_vanguard_blocks(tid)
	if board.tower_ids[cell_idx] == tid:
		board.tower_ids[cell_idx] = -1
	towers.erase(tid)

	var returned_to_hand := false
	if phase == Phase.WAVE_PREP and deck.hand.size() < DeckController.MAX_HAND_SIZE:
		deck.hand.append(saved_card)
		returned_to_hand = true
	else:
		deck.discard_pile.append(saved_card)
		returned_to_hand = false

	var energy_refund := 0
	var gold_refund := 0
	if phase == Phase.WAVE_PREP:
		var want_e := mini(1, maxi(0, int(t.get("deploy_cost", 1))))
		var next_energy := maxi(deck.energy, mini(deck.energy + want_e, deck.max_energy + 1))
		energy_refund = next_energy - deck.energy
		deck.energy = next_energy
		gold_refund = 0
	else:
		energy_refund = 0
		gold_refund = 15
		gold += gold_refund

	_recompute_path_and_conduits()
	_emit("legend_recalled", {
		"tower_id": tid,
		"def_id": def_id,
		"cell_idx": cell_idx,
		"tag": tag,
		"energy_refund": energy_refund,
		"gold_refund": gold_refund,
		"returned_to_hand": returned_to_hand,
	})
	return {
		"ok": true,
		"tower_id": tid,
		"def_id": def_id,
		"cell_idx": cell_idx,
		"energy_refund": energy_refund,
		"gold_refund": gold_refund,
		"returned_to_hand": returned_to_hand,
	}


func mulligan_prep_hand() -> Dictionary:
	if phase != Phase.WAVE_PREP:
		return { "ok": false, "reason": "NOT_PREP" }
	var res := deck.mulligan_hand()
	if bool(res.get("ok", false)):
		_undo_stack.clear()
		_emit("hand_mulliganed", { "drawn": res["drawn"] })
	return res


func get_board_card_uids() -> Array:
	var uids: Array = []
	for tid in towers.keys():
		var ci: Dictionary = towers[tid].get("card_inst", {})
		if not ci.is_empty():
			var uid := int(ci.get("uid", 0))
			if uid >= 0:
				uids.append(uid)
	return uids


func verify_deck_invariants() -> Dictionary:
	return deck.verify_zone_invariants(get_board_card_uids())


func _get_wave_def(w_num: int) -> Dictionary:
	if w_num >= 1 and w_num <= wave_defs.size():
		return wave_defs[w_num - 1]
	return _build_endless_wave_def(maxi(wave_defs.size() + 1, w_num))


func _build_endless_wave_def(w_num: int) -> Dictionary:
	var extra := maxi(1, w_num - MAX_WAVES)
	var hp_mult := 5.4 * pow(1.26, float(extra))
	var spawn_boss := ((w_num - 8) >= 0 and (w_num - 8) % 3 == 0)
	var groups: Array = [
		{ "enemy_id": "crawler", "count": 8 + extra * 2, "interval": maxf(0.28, 0.48 - float(extra) * 0.02), "delay": 0.3 },
		{ "enemy_id": "sprinter", "count": 8 + extra * 2, "interval": maxf(0.26, 0.42 - float(extra) * 0.02), "delay": 1.6 },
		{ "enemy_id": "golem", "count": 5 + extra, "interval": maxf(0.75, 1.25 - float(extra) * 0.04), "delay": 1.2 },
		{ "enemy_id": "aegis_weaver", "count": 2 + (extra / 2), "interval": maxf(1.8, 3.0 - float(extra) * 0.1), "delay": 2.0 },
		{ "enemy_id": "rift_stalker", "count": 4 + extra, "interval": maxf(0.85, 1.45 - float(extra) * 0.05), "delay": 2.8 },
	]
	if spawn_boss:
		groups.append({ "enemy_id": "anchor_brute", "count": 1 + (extra / 6), "interval": 4.0, "delay": 3.5 })
	return {
		"wave": w_num,
		"title": ("Endless Overdrive %d" % w_num) + (" (BOSS)" if spawn_boss else ""),
		"hp_mult": hp_mult,
		"is_endless": true,
		"intent_summary": "Escalating Armored Shield Walls & Rift Assassins" + (" + ANCHOR BRUTE!" if spawn_boss else "!"),
		"groups": groups,
	}


func get_next_wave_preview() -> Dictionary:
	var next_w := wave_index + 1
	if not endless_mode and (wave_defs.is_empty() or next_w > wave_defs.size()):
		return {
			"final_wave": true,
			"wave": wave_index,
			"title": "",
			"hp_mult": 0.0,
			"intent_summary": "",
			"counts": {},
			"has_boss": false,
		}
	if next_w < 1:
		next_w = 1
	var wdef: Dictionary = _get_wave_def(next_w)
	var counts: Dictionary = {}
	for grp in wdef.get("groups", []):
		var eid := String(grp["enemy_id"])
		counts[eid] = int(counts.get(eid, 0)) + int(grp["count"])
	return {
		"final_wave": false,
		"wave": next_w,
		"title": String(wdef.get("title", "")),
		"hp_mult": float(wdef.get("hp_mult", 1.0)),
		"intent_summary": String(wdef.get("intent_summary", "")),
		"counts": counts,
		"has_boss": counts.has("anchor_brute"),
	}


func enter_endless_mode() -> Dictionary:
	if phase != Phase.VICTORY:
		return { "ok": false, "reason": "NOT_VICTORY" }
	endless_mode = true
	telemetry["endless_mode"] = true
	wave_index += 1
	telemetry["wave_reached"] = maxi(int(telemetry["wave_reached"]), wave_index)
	core_hp = mini(max_core_hp, core_hp + 3)
	enemies.clear()
	projectiles.clear()
	_spawn_queue.clear()
	_undo_stack.clear()
	board.cool_all_axes()
	triad_cooldowns.clear()
	_r05_used_this_wave = false
	for tid in towers.keys():
		var t: Dictionary = towers[tid]
		t["overclock_timer"] = 0.0
		t["overclock_mult"] = 1.0
		t["cooldown"] = 0.0
		t["blocked_enemy_ids"] = []
		if String(t["deploy_slot"]) == "PATH":
			t["hp"] = float(t["max_hp"])
	phase = Phase.WAVE_PREP
	deck.start_wave_hand(has_relic("R01"), wave_index)
	_recompute_path_and_conduits()
	_recompute_run_score()
	_emit("endless_started", { "wave": wave_index, "core_hp": core_hp })
	_emit("wave_prep_ready", { "wave": wave_index })
	return { "ok": true, "wave": wave_index }


func _recompute_run_score() -> int:
	var hcfg := get_hazard_config(hazard_level)
	var base := float(kills_total * 25 + int(telemetry.get("overclock_triggers", 0)) * 150 + maxi(0, wave_index - 1) * 300 + core_hp * 60)
	run_score = int(round(base * float(hcfg["score_mult"])))
	telemetry["run_score"] = run_score
	telemetry["hazard_level"] = hazard_level
	telemetry["endless_mode"] = endless_mode
	telemetry["max_core_hp"] = max_core_hp
	return run_score


func can_build_card_at(card_uid: int, cell_idx: int) -> Dictionary:
	if phase != Phase.WAVE_PREP and phase != Phase.WAVE_COMBAT:
		return { "ok": false, "reason": "WRONG_PHASE" }
	var h_idx := deck.find_hand_index(card_uid)
	if h_idx == -1:
		return { "ok": false, "reason": "CARD_NOT_IN_HAND" }
	var cinst: Dictionary = deck.hand[h_idx]
	var cdef: Dictionary = card_defs[String(cinst["id"])]
	var cost := deck.get_effective_cost(cinst)
	if deck.energy < cost:
		return { "ok": false, "reason": "LOW_ENERGY" }
	if cell_idx < 0 or cell_idx >= Board6x6.CELL_COUNT:
		return { "ok": false, "reason": "OUT_OF_BOUNDS" }

	var cat := String(cdef["category"])
	if cat == "LEGEND" or cat == "TOWER":
		var target_def_id := String(cdef["build_tower_id"])
		var ldef: Dictionary = tower_defs.get(target_def_id, {})
		var slot := String(ldef.get("deploy_slot", cdef.get("deploy_slot", "HIGH")))
		if board.temp_lock_timers[cell_idx] > 0.0:
			return { "ok": false, "reason": "SLAB_LOCKED" }

		if slot == "PATH":
			if board.kinds[cell_idx] != Board6x6.SlabKind.PATH or board.fixed_flags[cell_idx] != 0:
				return { "ok": false, "reason": "NEED_PATH_SLAB" }
		else:
			if board.kinds[cell_idx] != Board6x6.SlabKind.FOUNDATION:
				return { "ok": false, "reason": "NEED_FOUNDATION" }

		var existing_tid := board.tower_ids[cell_idx]
		if existing_tid == -1:
			return { "ok": true, "mode": "BUILD", "merge": false, "deploy_slot": slot }
		var existing: Dictionary = towers[existing_tid]
		if String(existing["def_id"]) == String(ldef["id"]) and int(existing["level"]) < 3:
			return { "ok": true, "mode": "MERGE", "merge": true, "next_level": int(existing["level"]) + 1, "deploy_slot": slot }
		return { "ok": false, "reason": "OCCUPIED" }

	elif cat == "SLAB_RUNE":
		var want_slab := String(cdef.get("target_slab", "PATH"))
		var kind_ok := (want_slab == "PATH" and board.kinds[cell_idx] == Board6x6.SlabKind.PATH) \
			or (want_slab == "FOUNDATION" and board.kinds[cell_idx] == Board6x6.SlabKind.FOUNDATION)
		if not kind_ok:
			return { "ok": false, "reason": "WRONG_SLAB_TYPE" }
		return { "ok": true, "mode": "RUNE", "merge": false }
	else:
		return { "ok": true, "mode": "SPELL", "merge": false }


func play_card_build_or_cast(card_uid: int, cell_idx: int) -> Dictionary:
	var chk := can_build_card_at(card_uid, cell_idx)
	if not bool(chk["ok"]):
		return chk

	var h_idx := deck.find_hand_index(card_uid)
	var cinst: Dictionary = deck.hand[h_idx].duplicate(true)
	var cid := String(cinst["id"])
	var cdef: Dictionary = card_defs[cid]
	var cat := String(cdef["category"])
	var cost := deck.get_effective_cost(cinst)

	var spell_eff: Dictionary = cdef.get("spell_effect", {})
	var is_draw_spell := cat == "SPELL" and (
		String(spell_eff.get("type", "")) == "DRAW_CARDS"
		or int(spell_eff.get("draw_if_overclock", 0)) > 0
	)
	if phase == Phase.WAVE_PREP and not is_draw_spell:
		_push_undo_snapshot()
	elif is_draw_spell:
		_undo_stack.clear()

	deck.energy -= cost
	deck.move_hand_to_limbo(card_uid)
	var placed_new_legend := false

	if cat == "LEGEND" or cat == "TOWER":
		if float(telemetry["time_to_first_build_sec"]) < 0.0:
			telemetry["time_to_first_build_sec"] = total_run_time
		telemetry["build_uses"] = int(telemetry["build_uses"]) + 1
		if bool(chk["merge"]):
			var tid := board.tower_ids[cell_idx]
			var t: Dictionary = towers[tid]
			var new_lv := int(t["level"]) + 1
			t["level"] = new_lv
			# Holo Awakening upgrades finish visually: Lv2 -> >=Cosmos(2), Lv3 -> >=Prism(3), keeping 24K Gold(4)!
			var min_fin := 3 if new_lv >= 3 else 2
			t["finish_tier"] = maxi(maxi(int(t["finish_tier"]), int(cinst.get("finish_tier", 0))), min_fin)
			if String(t["seal_id"]) == "" and String(cinst.get("seal_id", "")) != "":
				t["seal_id"] = String(cinst["seal_id"])
			t["bonus_atk"] = int(t["bonus_atk"]) + int(cinst.get("bonus_atk", 0))
			t["bonus_def"] = int(t["bonus_def"]) + int(cinst.get("bonus_def", 0))
			var tdef: Dictionary = tower_defs[String(t["def_id"])]
			if String(t["deploy_slot"]) == "PATH":
				t["max_hp"] = _calc_vanguard_max_hp(tdef, new_lv, int(t["bonus_def"]), String(t["seal_id"]))
				t["hp"] = float(t["max_hp"])
				t["block_cap"] = int(tdef.get("block", 2)) + (1 if String(t["seal_id"]) == "BULWARK" else 0) + (1 if new_lv >= 2 else 0) + (1 if has_relic("R04") else 0)
			_touch_run_stat(String(t["def_id"]), int(t["finish_tier"]), String(t["seal_id"]), int(t["bonus_atk"]), int(t["bonus_def"]), new_lv)
			telemetry["merges_done"] = int(telemetry["merges_done"]) + 1
			_recompute_path_and_conduits()
			_emit("tower_merged", {
				"tower_id": tid, "cell_idx": cell_idx, "level": new_lv,
				"tag": t["tag"], "def_id": t["def_id"], "finish_tier": t["finish_tier"],
			})
		else:
			placed_new_legend = true
			var tid := _place_tower_internal(String(cdef["build_tower_id"]), cell_idx, 1, cinst, cost)
			_recompute_path_and_conduits()
			_emit("tower_built", {
				"tower_id": tid, "cell_idx": cell_idx, "def_id": towers[tid]["def_id"],
				"tag": towers[tid]["tag"], "deploy_slot": towers[tid]["deploy_slot"],
				"finish_tier": towers[tid]["finish_tier"],
			})
	elif cat == "SLAB_RUNE":
		telemetry["spell_uses"] = int(telemetry["spell_uses"]) + 1
		var rtype := String(cdef.get("rune_type", "OIL"))
		board.runes[cell_idx] = Board6x6.SlabRune.OIL if rtype == "OIL" else Board6x6.SlabRune.HASTE
		_emit("rune_applied", { "cell_idx": cell_idx, "rune": rtype })
	else:
		telemetry["spell_uses"] = int(telemetry["spell_uses"]) + 1
		_execute_spell(cdef, cell_idx)

	deck.finish_limbo_card(card_uid, not placed_new_legend)
	return { "ok": true, "mode": chk["mode"] }


func _execute_spell(cdef: Dictionary, cell_idx: int) -> void:
	var eff: Dictionary = cdef.get("spell_effect", {})
	var etype := String(eff.get("type", ""))
	match etype:
		"ROW_BLAST":
			var row := cell_idx / Board6x6.SIZE
			var dmg := float(eff.get("damage", 30.0))
			var hit_count := 0
			for e in enemies:
				if bool(e["alive"]) and int(floorf(float(e["fy"]))) == row:
					_apply_direct_damage(e, dmg, "PYRO", 0.25, false)
					hit_count += 1
			if _any_tower_overclocked() and int(eff.get("draw_if_overclock", 0)) > 0:
				deck.draw_cards(int(eff["draw_if_overclock"]))
			_emit("spell_row_blast", { "row": row, "hits": hit_count })
		"GAIN_SHIFT":
			deck.shift_charges += int(eff.get("amount", 1))
			deck.energy += int(eff.get("gain_energy", 0))
			_emit("spell_surge", { "shift_charges": deck.shift_charges, "energy": deck.energy })
		"EXTEND_OVERCLOCK":
			var ext := float(eff.get("seconds", 2.5))
			var pulse := float(eff.get("pulse_dmg", 24.0))
			var extended := 0
			for tid in towers.keys():
				var t: Dictionary = towers[tid]
				if float(t["overclock_timer"]) > 0.0:
					t["overclock_timer"] = float(t["overclock_timer"]) + ext
					extended += 1
					_pulse_damage_around_cell(int(t["cell_idx"]), 1.8, pulse, "VOLT")
			if extended == 0:
				_pulse_damage_around_cell(cell_idx, 2.2, pulse, "VOLT")
			_emit("spell_overdrive", { "extended": extended, "cell_idx": cell_idx })
		"DRAW_CARDS":
			var drawn := deck.draw_cards(int(eff.get("count", 2)))
			deck.energy += int(eff.get("gain_energy", 1))
			_emit("spell_draw", { "drawn": drawn.size() })
		"DETONATE_BURN":
			var mult := float(eff.get("mult", 4.0))
			var base := float(eff.get("base", 24.0))
			var hits := 0
			for e in enemies:
				if bool(e["alive"]):
					var stacks := float(e.get("burn_stacks", 0.0))
					var total := base + stacks * mult
					_apply_direct_damage(e, total, "PYRO", 0.35, stacks > 0.0)
					hits += 1
			_emit("spell_detonate", { "hits": hits })
		"COOL_ALL_AXES":
			board.cool_all_axes()
			if deck.shifted_this_wave:
				deck.energy += int(eff.get("bonus_energy_if_shifted", 1))
			_emit("spell_cool_axes", { "bonus_energy": deck.shifted_this_wave })


func _any_tower_overclocked() -> bool:
	for tid in towers.keys():
		if float(towers[tid]["overclock_timer"]) > 0.0:
			return true
	return false


func preview_card_shift(card_uid: int, kind: int, target: Variant, dir: int) -> Dictionary:
	var h_idx := deck.find_hand_index(card_uid)
	if h_idx == -1:
		return { "valid": false, "reason": "CARD_NOT_IN_HAND" }
	var cinst: Dictionary = deck.hand[h_idx]
	var cdef: Dictionary = card_defs[String(cinst["id"])]
	var expected_vec := String(cdef["shift_vector"])
	if expected_vec != "ANY":
		if (expected_vec == "ROW_SLIDE" and kind != SlabShiftEngine.ShiftKind.ROW_SLIDE) \
			or (expected_vec == "PIVOT_2X2" and kind != SlabShiftEngine.ShiftKind.PIVOT_2X2):
			return { "valid": false, "reason": "WRONG_SHIFT_VECTOR" }
	if deck.shift_charges <= 0:
		return { "valid": false, "reason": "NO_SHIFT_CHARGES" }
	var ignore_heat := deck.has_free_heat_shift(cinst)
	var prev := SlabShiftEngine.preview_shift(board, towers, enemies, triad_cooldowns, kind, target, dir, ignore_heat)
	if bool(prev["valid"]) and deck.energy < int(prev["extra_energy"]):
		prev["valid"] = false
		prev["reason"] = "HEATED_NEED_1_ENERGY"
	return prev


func play_card_shift(card_uid: int, kind: int, target: Variant, dir: int) -> Dictionary:
	if phase != Phase.WAVE_PREP and phase != Phase.WAVE_COMBAT:
		return { "ok": false, "reason": "WRONG_PHASE" }
	var prev := preview_card_shift(card_uid, kind, target, dir)
	if not bool(prev["valid"]):
		telemetry["blocked_shift_attempts"] = int(telemetry["blocked_shift_attempts"]) + 1
		_emit("shift_blocked", { "reason": String(prev["reason"]), "kind": kind, "target": target })
		return { "ok": false, "reason": String(prev["reason"]) }

	if phase == Phase.WAVE_PREP:
		_push_undo_snapshot()

	var h_idx := deck.find_hand_index(card_uid)
	var cinst: Dictionary = deck.hand[h_idx].duplicate(true)
	var cdef: Dictionary = card_defs[String(cinst["id"])]
	var ignore_heat := deck.has_free_heat_shift(cinst)

	deck.shift_charges -= 1
	deck.energy -= int(prev["extra_energy"])
	deck.shifted_this_wave = true
	deck.move_hand_to_limbo(card_uid)

	var apply_res := SlabShiftEngine.check_and_apply_on_board(board, kind, target, dir)
	var remap: Dictionary = apply_res["cell_remap"]
	var wrapped: Dictionary = apply_res["wrapped_old_cells"]

	# Update Tower/Legend cell_idx AND track which Vanguards dragged pinned foes!
	var moved_vanguard_cells: Dictionary = {} # tid -> new_idx
	for tid in towers.keys():
		var t: Dictionary = towers[tid]
		var old_c := int(t["cell_idx"])
		if remap.has(old_c):
			var new_c := int(remap[old_c])
			t["cell_idx"] = new_c
			if String(t["deploy_slot"]) == "PATH":
				moved_vanguard_cells[tid] = new_c
				# R04 Vanguard Bastion Crest: heal 25% Max HP whenever their slab slides!
				if has_relic("R04"):
					t["hp"] = minf(float(t["max_hp"]), float(t["hp"]) + float(t["max_hp"]) * 0.25)

	# Update Live Enemy positions cleanly — pinned enemies DRAG WITH their Vanguard onto the new slab!
	var dragged_count := 0
	var shifted_enemies: Array[Dictionary] = []
	for e in enemies:
		if not bool(e["alive"]):
			continue
		var btid := int(e.get("blocked_by_tid", -1))
		if btid != -1 and moved_vanguard_cells.has(btid):
			var dst_idx: int = moved_vanguard_cells[btid]
			var nc := Board6x6.from_idx(dst_idx)
			e["fx"] = float(nc.x) + 0.34
			e["fy"] = float(nc.y) + 0.52
			e["disorient_timer"] = maxf(float(e.get("disorient_timer", 0.0)), 0.70)
			dragged_count += 1
			shifted_enemies.append(e)
			continue

		var ex := clampi(int(floorf(float(e["fx"]))), 0, Board6x6.SIZE - 1)
		var ey := clampi(int(floorf(float(e["fy"]))), 0, Board6x6.SIZE - 1)
		var old_idx := Board6x6.to_idx(ex, ey)
		if remap.has(old_idx):
			var new_idx: int = remap[old_idx]
			var nc := Board6x6.from_idx(new_idx)
			var frac_x := float(e["fx"]) - float(ex)
			var frac_y := float(e["fy"]) - float(ey)
			if wrapped.has(old_idx):
				if not board.is_walkable(new_idx):
					new_idx = BfsPathValidator.find_nearest_walkable_cell(board, new_idx, prev["dist"])
					nc = Board6x6.from_idx(new_idx)
				e["fx"] = float(nc.x) + 0.5
				e["fy"] = float(nc.y) + 0.5
				e["disorient_timer"] = maxf(float(e.get("disorient_timer", 0.0)), 0.85)
			else:
				e["fx"] = float(nc.x) + clampf(frac_x, 0.15, 0.85)
				e["fy"] = float(nc.y) + clampf(frac_y, 0.15, 0.85)
				e["disorient_timer"] = maxf(float(e.get("disorient_timer", 0.0)), 0.45)
			shifted_enemies.append(e)

	if dragged_count > 0:
		telemetry["vanguard_drags"] = int(telemetry["vanguard_drags"]) + dragged_count
		_emit("vanguard_dragged_foes", { "count": dragged_count })

	# R07 Faultline Magnet: shifting any slab that moves/drags enemies deals 20 True DMG + 1.6s Slow!
	if has_relic("R07") and not shifted_enemies.is_empty():
		for se in shifted_enemies:
			if bool(se["alive"]):
				se["slow_timer"] = maxf(float(se.get("slow_timer", 0.0)), 1.6)
				se["slow_pct"] = maxf(float(se.get("slow_pct", 0.0)), 0.30)
				_apply_direct_damage(se, 20.0, "KINETIC", 1.0, false, false, false, true)
		_emit("relic_triggered", { "relic_id": "R07", "hits": shifted_enemies.size() })

	if not ignore_heat:
		match kind:
			SlabShiftEngine.ShiftKind.ROW_SLIDE:
				board.add_row_heat(int(target))
			SlabShiftEngine.ShiftKind.COL_SLIDE:
				board.add_col_heat(int(target))
			SlabShiftEngine.ShiftKind.PIVOT_2X2:
				board.add_pivot_heat(target as Vector2i)

	_apply_shift_card_bonus(cdef, remap)

	# L10 NYXARA passive: whenever ANY slab shifts, Nyxara performs a lightning chain-dash across the shifted cells!
	_trigger_nyxara_shift_dash(remap)
	_refresh_enemy_auras()
	_recompute_path_and_conduits()

	if float(telemetry["time_to_first_shift_sec"]) < 0.0:
		telemetry["time_to_first_shift_sec"] = total_run_time
	telemetry["shift_uses"] = int(telemetry["shift_uses"]) + 1

	_emit("slab_shifted", {
		"kind": kind, "target": target, "dir": dir,
		"cell_remap": remap, "wrapped_old_cells": wrapped,
		"card_id": String(cdef["id"]),
	})

	# Check and trigger Faultline Overclock + 0.45s Holographic Legend Cut-In + Signature Ultimates!
	if bool(prev["will_overclock"]):
		var oc_tids: Array = prev["overclock_tower_ids"]
		var oc_cells: PackedInt32Array = prev["overclock_cells"]
		var oc_mult := float(prev["overclock_mult"])
		var has_aether := bool(prev.get("overclock_has_aether", false))
		var extra_dur := 1.0 if has_aether else 0.0
		for tid in oc_tids:
			if towers.has(tid) and String(towers[tid].get("seal_id", "")) == "RESONANT":
				extra_dur += 1.0
				break
		var oc_duration := OverclockSolver.OVERCLOCK_DURATION + extra_dur

		for tk in prev["overclock_triad_keys"]:
			triad_cooldowns[String(tk)] = OverclockSolver.TRIAD_COOLDOWN
		for tid in oc_tids:
			if towers.has(tid):
				towers[tid]["overclock_timer"] = maxf(float(towers[tid]["overclock_timer"]), oc_duration)
				towers[tid]["overclock_mult"] = maxf(float(towers[tid]["overclock_mult"]), oc_mult)
		telemetry["overclock_triggers"] = int(telemetry["overclock_triggers"]) + 1

		var pulse_dmg := OVERCLOCK_BASE_PULSE_DMG + (24.0 if has_relic("R02") else 0.0)
		if has_relic("R02"):
			gold += 6
		# R05 Prism Catalyst: First Faultline Overclock each wave grants +1 Energy & draws 1 card!
		if has_relic("R05") and not _r05_used_this_wave:
			_r05_used_this_wave = true
			deck.energy += 1
			var drawn_r05 := deck.draw_cards(1)
			_emit("relic_triggered", { "relic_id": "R05", "drew": not drawn_r05.is_empty() })
		var oc_pulse_hit_ids := {}
		for ci in oc_cells:
			var cc := Board6x6.from_idx(int(ci))
			var cx_p := float(cc.x) + 0.5
			var cy_p := float(cc.y) + 0.5
			for e in enemies:
				if not bool(e["alive"]) or oc_pulse_hit_ids.has(int(e["id"])):
					continue
				var d_p := sqrt(pow(float(e["fx"]) - cx_p, 2) + pow(float(e["fy"]) - cy_p, 2))
				if d_p <= 1.65:
					oc_pulse_hit_ids[int(e["id"])] = true
					_apply_direct_damage(e, pulse_dmg, "VOLT", 0.5, true)

		# Execute Signature Overclock Ultimate for each Legend in the Triad!
		for tid in oc_tids:
			if towers.has(tid):
				_execute_legend_overclock_ult(towers[tid], oc_tids)

		# Emit 0.45s Holographic 3D Parallax Cut-In Banner for featured center Legend!
		var center_tid := int(prev.get("overclock_center_tid", -1))
		if center_tid == -1 and not oc_tids.is_empty():
			center_tid = int(oc_tids[0])
		if towers.has(center_tid):
			var ct: Dictionary = towers[center_tid]
			var c_ldef: Dictionary = legend_defs.get(String(ct["def_id"]), {})
			_emit("overclock_cutin", {
				"legend_id": String(ct["def_id"]),
				"name": String(ct["name"]),
				"title": String(ct["title"]),
				"tag": String(ct["tag"]),
				"rarity": String(ct["rarity"]),
				"finish_tier": maxi(2, int(ct["finish_tier"])),
				"ult_id": String(c_ldef.get("overclock_ult", "FAULTLINE_BURST")),
				"multiplier": oc_mult,
			})

		_emit("overclock_triggered", {
			"tower_ids": oc_tids,
			"cells": oc_cells,
			"multiplier": oc_mult,
			"pulse_dmg": pulse_dmg,
			"amber_bonus": has_relic("R02"),
			"duration": oc_duration,
		})

	deck.finish_limbo_card(card_uid, true)
	return { "ok": true, "overclock": bool(prev["will_overclock"]), "overclock_mult": float(prev["overclock_mult"]) }


func _trigger_nyxara_shift_dash(remap: Dictionary) -> void:
	var dest_cells: Dictionary = {}
	for v in remap.values():
		dest_cells[int(v)] = true
	for tid in towers.keys():
		var t: Dictionary = towers[tid]
		if String(t["def_id"]) != "L10":
			continue
		var ldef: Dictionary = legend_defs.get("L10", {})
		var dash_dmg := float(ldef.get("shift_dash_dmg", 28.0)) * _level_stat_mult(int(t["level"]))
		var tc := Board6x6.from_idx(int(t["cell_idx"]))
		var tfx := float(tc.x) + 0.5
		var tfy := float(tc.y) + 0.5
		for e in enemies:
			if not bool(e["alive"]):
				continue
			var ex := clampi(int(floorf(float(e["fx"]))), 0, Board6x6.SIZE - 1)
			var ey := clampi(int(floorf(float(e["fy"]))), 0, Board6x6.SIZE - 1)
			if dest_cells.has(Board6x6.to_idx(ex, ey)):
				_spawn_projectile(tid, "VOLT", tfx, tfy, float(e["fx"]), float(e["fy"]), "#00F0FF", true)
				_apply_direct_damage(e, dash_dmg, "VOLT", 0.30, true)
				e["shock_timer"] = maxf(float(e.get("shock_timer", 0.0)), 1.8)
				_record_legend_dmg(t, dash_dmg)


func _execute_legend_overclock_ult(t: Dictionary, triad_tids: Array) -> void:
	var lid := String(t["def_id"])
	var ldef: Dictionary = legend_defs.get(lid, {})
	var ult := String(ldef.get("overclock_ult", ""))
	var lv_boost := 1.45 if int(t["level"]) >= 3 else (1.15 if int(t["level"]) == 2 else 1.0)
	var tc := Board6x6.from_idx(int(t["cell_idx"]))
	var tfx := float(tc.x) + 0.5
	var tfy := float(tc.y) + 0.5

	match ult:
		"CINDER_DETONATE":
			for e in enemies:
				if not bool(e["alive"]):
					continue
				var d := sqrt(pow(float(e["fx"]) - tfx, 2) + pow(float(e["fy"]) - tfy, 2))
				if d <= 2.3:
					var dmg := (22.0 + float(e.get("burn_stacks", 0.0)) * 4.5) * lv_boost
					_apply_direct_damage(e, dmg, "PYRO", 0.35, true)
					_record_legend_dmg(t, dmg)
		"TRIAD_ARC_FENCE":
			for other_tid in triad_tids:
				if not towers.has(other_tid) or int(other_tid) == int(t["id"]):
					continue
				var oc := Board6x6.from_idx(int(towers[other_tid]["cell_idx"]))
				_spawn_projectile(int(t["id"]), "VOLT", tfx, tfy, float(oc.x) + 0.5, float(oc.y) + 0.5, "#00F0FF", true)
			for e in enemies:
				if bool(e["alive"]) and sqrt(pow(float(e["fx"]) - tfx, 2) + pow(float(e["fy"]) - tfy, 2)) <= 2.25:
					var dmg := 18.0 * lv_boost
					_apply_direct_damage(e, dmg, "VOLT", 0.25, true)
					e["shock_timer"] = maxf(float(e.get("shock_timer", 0.0)), 2.5)
					_record_legend_dmg(t, dmg)
		"ABSOLUTE_FREEZE":
			for e in enemies:
				if bool(e["alive"]) and sqrt(pow(float(e["fx"]) - tfx, 2) + pow(float(e["fy"]) - tfy, 2)) <= 2.15:
					e["freeze_timer"] = maxf(float(e.get("freeze_timer", 0.0)), 1.0 * lv_boost)
					e["slow_timer"] = maxf(float(e.get("slow_timer", 0.0)), 2.8)
					e["slow_pct"] = maxf(float(e.get("slow_pct", 0.0)), 0.35)
		"BRASS_METEORS":
			var target := _find_highest_hp_enemy()
			if not target.is_empty():
				for _m in range(3):
					var dmg := 28.0 * lv_boost
					_spawn_projectile(int(t["id"]), "KINETIC", tfx, tfy, float(target["fx"]), float(target["fy"]), "#F4C430", true)
					_apply_direct_damage(target, dmg, "KINETIC", 0.65, true)
					_record_legend_dmg(t, dmg)
		"SEISMIC_TAUNT":
			t["hp"] = minf(float(t["max_hp"]), float(t["hp"]) + float(t["max_hp"]) * 0.45)
			for e in enemies:
				if bool(e["alive"]) and sqrt(pow(float(e["fx"]) - tfx, 2) + pow(float(e["fy"]) - tfy, 2)) <= 2.4:
					e["stun_timer"] = maxf(float(e.get("stun_timer", 0.0)), 1.2)
					e["fx"] = lerpf(float(e["fx"]), tfx, 0.35)
					e["fy"] = lerpf(float(e["fy"]), tfy, 0.35)
					_apply_direct_damage(e, 20.0 * lv_boost, "KINETIC", 0.40, true)
					_record_legend_dmg(t, 20.0 * lv_boost)
		"ECLIPSE_SINGULARITY":
			# Vespera SSR Ult: Pulls enemies backward 1.2 tiles toward Spawn + True Damage!
			var spawn_fx := float(Board6x6.SPAWN_CELL.x) + 0.5
			var spawn_fy := float(Board6x6.SPAWN_CELL.y) + 0.5
			for e in enemies:
				if bool(e["alive"]) and sqrt(pow(float(e["fx"]) - tfx, 2) + pow(float(e["fy"]) - tfy, 2)) <= 2.35:
					var dmg := 28.0 * lv_boost
					_apply_direct_damage(e, dmg, "AETHER", 1.0, true, false, false, true)
					_record_legend_dmg(t, dmg)
					if bool(e["alive"]) and int(e.get("blocked_by_tid", -1)) == -1:
						var vx := spawn_fx - float(e["fx"])
						var vy := spawn_fy - float(e["fy"])
						var vl := sqrt(vx * vx + vy * vy)
						if vl > 0.05:
							var pull := minf(1.2, vl * 0.6)
							var nx := clampf(float(e["fx"]) + (vx / vl) * pull, 0.2, float(Board6x6.SIZE) - 0.2)
							var ny := clampf(float(e["fy"]) + (vy / vl) * pull, 0.2, float(Board6x6.SIZE) - 0.2)
							var n_idx := Board6x6.to_idx(int(floorf(nx)), int(floorf(ny)))
							if board.is_walkable(n_idx):
								e["fx"] = nx
								e["fy"] = ny
		"ACID_DELUGE":
			for e in enemies:
				if bool(e["alive"]) and sqrt(pow(float(e["fx"]) - tfx, 2) + pow(float(e["fy"]) - tfy, 2)) <= 2.35:
					e["armor"] = maxf(DamagePipeline.MIN_NEGATIVE_ARMOR, float(e["armor"]) - 12.0)
					_apply_direct_damage(e, 16.0 * lv_boost, "CORRODE", 0.0, true)
					_record_legend_dmg(t, 16.0 * lv_boost)
		"BRIAR_VORTEX":
			t["hp"] = float(t["max_hp"])
			for e in enemies:
				if bool(e["alive"]) and sqrt(pow(float(e["fx"]) - tfx, 2) + pow(float(e["fy"]) - tfy, 2)) <= 2.2:
					e["venom_timer"] = maxf(float(e.get("venom_timer", 0.0)), 4.0)
					e["armor"] = maxf(DamagePipeline.MIN_NEGATIVE_ARMOR, float(e["armor"]) - 8.0)
					_apply_direct_damage(e, 24.0 * lv_boost, "CORRODE", 0.0, true)
					_record_legend_dmg(t, 24.0 * lv_boost)
		"MAGMA_ERUPTION":
			for e in enemies:
				if bool(e["alive"]) and sqrt(pow(float(e["fx"]) - tfx, 2) + pow(float(e["fy"]) - tfy, 2)) <= 2.4:
					e["burn_stacks"] = float(e["burn_stacks"]) + 8.0
					_apply_direct_damage(e, 34.0 * lv_boost, "PYRO", 0.40, true)
					_record_legend_dmg(t, 34.0 * lv_boost)
		"TEMPEST_BLITZ":
			for _s in range(5):
				var tgt := _find_best_enemy_in_range(tfx, tfy, 3.2)
				if tgt.is_empty():
					break
				var dmg := 18.0 * lv_boost
				_spawn_projectile(int(t["id"]), "VOLT", tfx, tfy, float(tgt["fx"]), float(tgt["fy"]), "#00F0FF", true)
				_apply_direct_damage(tgt, dmg, "VOLT", 0.35, true)
				_record_legend_dmg(t, dmg)
		"PRISM_REFRACTION":
			for e in enemies:
				if bool(e["alive"]) and sqrt(pow(float(e["fx"]) - tfx, 2) + pow(float(e["fy"]) - tfy, 2)) <= 3.2:
					_apply_direct_damage(e, 32.0 * lv_boost, "AETHER", 1.0, true, false, false, true)
					_record_legend_dmg(t, 32.0 * lv_boost)
		"GLACIER_CATACLYSM":
			t["hp"] = float(t["max_hp"])
			for e in enemies:
				if bool(e["alive"]) and sqrt(pow(float(e["fx"]) - tfx, 2) + pow(float(e["fy"]) - tfy, 2)) <= 2.4:
					e["freeze_timer"] = maxf(float(e.get("freeze_timer", 0.0)), 1.8)
					_apply_direct_damage(e, 34.0 * lv_boost, "CRYO", 0.30, true)
					_record_legend_dmg(t, 34.0 * lv_boost)


func _find_highest_hp_enemy() -> Dictionary:
	var best: Dictionary = {}
	var best_hp := -1.0
	for e in enemies:
		if bool(e["alive"]) and float(e["hp"]) > best_hp:
			best_hp = float(e["hp"])
			best = e
	return best


func _apply_shift_card_bonus(cdef: Dictionary, remap: Dictionary) -> void:
	var sb: Dictionary = cdef.get("shift_bonus", {})
	var btype := String(sb.get("type", ""))
	if btype == "" or btype == "FREE_HEAT":
		return
	if btype == "FREE_HEAT_HEAL_VANGUARD":
		for tid in towers.keys():
			var t: Dictionary = towers[tid]
			if String(t["deploy_slot"]) == "PATH":
				t["hp"] = minf(float(t["max_hp"]), float(t["hp"]) + float(t["max_hp"]) * 0.35)
		return

	var dest_cells: Dictionary = {}
	for v in remap.values():
		dest_cells[int(v)] = true
	for e in enemies:
		if not bool(e["alive"]):
			continue
		var ex := clampi(int(floorf(float(e["fx"]))), 0, Board6x6.SIZE - 1)
		var ey := clampi(int(floorf(float(e["fy"]))), 0, Board6x6.SIZE - 1)
		var e_idx := Board6x6.to_idx(ex, ey)
		var in_zone := dest_cells.has(e_idx)
		if not in_zone and (btype == "PIVOT_SLOW" or btype == "PIVOT_DMG" or btype == "PIVOT_CORRODE"):
			for d_idx in dest_cells.keys():
				var dc := Board6x6.from_idx(int(d_idx))
				if absi(dc.x - ex) <= 1 and absi(dc.y - ey) <= 1:
					in_zone = true
					break
		if not in_zone:
			continue
		match btype:
			"LINE_DMG", "PIVOT_DMG":
				_apply_direct_damage(e, float(sb.get("value", 12.0)), "KINETIC", 0.3, false)
			"LINE_BURN_DMG":
				_apply_direct_damage(e, float(sb.get("value", 12.0)), "PYRO", 0.2, false)
				if bool(e["alive"]):
					e["burn_stacks"] = float(e["burn_stacks"]) + float(sb.get("burn", 3))
			"LINE_SHOCK":
				e["shock_timer"] = maxf(float(e.get("shock_timer", 0.0)), float(sb.get("duration", 2.5)))
			"PIVOT_SLOW":
				e["slow_timer"] = maxf(float(e.get("slow_timer", 0.0)), float(sb.get("duration", 2.5)))
				e["slow_pct"] = maxf(float(e.get("slow_pct", 0.0)), 0.35)
			"LINE_CORRODE", "PIVOT_CORRODE":
				e["armor"] = maxf(DamagePipeline.MIN_NEGATIVE_ARMOR, float(e["armor"]) - float(sb.get("shred", 6.0)))


func start_wave_combat() -> bool:
	if phase != Phase.WAVE_PREP:
		return false
	_undo_stack.clear()
	phase = Phase.WAVE_COMBAT
	wave_elapsed = 0.0
	_build_spawn_queue_for_wave(wave_index)
	_emit("wave_started", { "wave": wave_index })
	return true


func _build_spawn_queue_for_wave(w_num: int) -> void:
	_spawn_queue.clear()
	var wdef: Dictionary = _get_wave_def(w_num)
	for grp in wdef["groups"]:
		var eid := String(grp["enemy_id"])
		var cnt := int(grp["count"])
		var interval := float(grp["interval"])
		var delay := float(grp["delay"])
		for i in range(cnt):
			_spawn_queue.append({ "time": delay + float(i) * interval, "enemy_id": eid })
	_spawn_queue.sort_custom(func(a, b): return float(a["time"]) < float(b["time"]))


func pick_booster_card(pack_index: int) -> bool:
	if phase != Phase.DRAFT_REWARD:
		return false
	if pack_index < 0 or pack_index >= current_booster_pack.size():
		return false
	var chosen: Dictionary = current_booster_pack[pack_index].duplicate(true)
	var added := deck.add_instance_to_master(chosen)
	deck.discard_pile.append(added.duplicate(true))
	if binder != null:
		binder.record_card_acquired(added)
	_emit("draft_picked", { "card_id": String(added["id"]), "finish_tier": added["finish_tier"], "seal_id": added["seal_id"] })
	_finish_draft_step()
	return true


func pick_draft_card(card_id: String) -> bool:
	if phase != Phase.DRAFT_REWARD:
		return false
	if card_id == "SKIP_HEAL":
		core_hp = mini(max_core_hp, core_hp + 2)
		gold += 15
		_emit("draft_skipped", { "hp": core_hp, "gold": gold })
		_finish_draft_step()
		return true
	for i in range(current_booster_pack.size()):
		if String(current_booster_pack[i]["id"]) == card_id:
			return pick_booster_card(i)
	if not current_draft_choices.has(card_id):
		return false
	var added := deck.add_card_to_master(card_id)
	deck.discard_pile.append(added.duplicate(true))
	if binder != null:
		binder.record_card_acquired(added)
	_emit("draft_picked", { "card_id": card_id })
	_finish_draft_step()
	return true


func _build_relic_offers(max_count: int = 3) -> Array[String]:
	var pool: Array = []
	for k in relic_defs.keys():
		var rid := String(k)
		if not relics.has(rid):
			pool.append(rid)
	pool.sort()
	rng.shuffle("draft", pool)
	var out: Array[String] = []
	for i in range(mini(max_count, pool.size())):
		out.append(String(pool[i]))
	return out


func _should_offer_relic_after_wave(w_num: int) -> bool:
	if not endless_mode:
		return w_num == 2 or w_num == 4
	return w_num >= 7 and (w_num - 7) % 3 == 0


func _finish_draft_step() -> void:
	current_booster_pack.clear()
	current_draft_choices.clear()
	if _should_offer_relic_after_wave(wave_index):
		var offers := _build_relic_offers(3)
		if not offers.is_empty():
			phase = Phase.RELIC_REWARD
			current_relic_offers = offers
			current_relic_choices = offers.duplicate()
			_emit("relic_offer_ready", { "choices": current_relic_offers, "wave": wave_index })
			return
	_advance_to_next_wave_prep()


func pick_relic(relic_id: String) -> bool:
	if phase != Phase.RELIC_REWARD:
		return false
	if not current_relic_offers.has(relic_id):
		return false
	if not relic_defs.has(relic_id) or relics.has(relic_id):
		return false
	relics.append(relic_id)
	# Retroactively apply R04 Vanguard Bastion Crest +1 Block capacity to active [PATH] Vanguards!
	if relic_id == "R04":
		for tid in towers.keys():
			var t: Dictionary = towers[tid]
			if String(t["deploy_slot"]) == "PATH":
				t["block_cap"] = int(t["block_cap"]) + 1
	current_relic_offers.clear()
	current_relic_choices.clear()
	_recompute_path_and_conduits()
	_emit("relic_picked", { "relic_id": relic_id })
	_advance_to_next_wave_prep()
	return true


func engrave_victory_heirloom(legend_id: String) -> Dictionary:
	if phase != Phase.VICTORY or heirloom_engraved:
		return {}
	if not legend_defs.has(legend_id):
		return {}
	var ldef: Dictionary = legend_defs[legend_id]
	var st: Dictionary = run_legend_stats.get(legend_id, {
		"total_dmg": 1200.0, "seal_id": "RESONANT", "bonus_atk": 20, "bonus_def": 15,
	})
	var seal := String(st.get("seal_id", ""))
	if seal == "":
		seal = "BULWARK" if String(ldef.get("deploy_slot", "HIGH")) == "PATH" else "RESONANT"
	var b_atk := int(st.get("bonus_atk", 0)) + 25
	var b_def := int(st.get("bonus_def", 0)) + 20
	var dmg := float(st.get("total_dmg", 1000.0))
	var res := {}
	if binder != null:
		res = binder.engrave_heirloom(legend_id, seal, b_atk, b_def, dmg, String(ldef.get("serial", "001/012")))
		if res.is_empty():
			_emit("heirloom_engrave_failed", { "legend_id": legend_id, "error": binder.last_save_error })
			return {}
	else:
		res = {
			"id": legend_id, "finish_tier": 4, "seal_id": seal,
			"bonus_atk": b_atk, "bonus_def": b_def,
			"battle_mark": "WIN#01 · %.1fk DMG" % (dmg / 1000.0),
		}
	heirloom_engraved = true
	_emit("heirloom_engraved", res)
	return res


func _build_victory_mvp_candidates() -> void:
	victory_mvp_candidates.clear()
	var arr: Array[Dictionary] = []
	for lid in run_legend_stats.keys():
		if legend_defs.has(lid):
			arr.append(run_legend_stats[lid].duplicate(true))
	arr.sort_custom(func(a, b): return float(a["total_dmg"]) > float(b["total_dmg"]))
	for i in range(mini(3, arr.size())):
		victory_mvp_candidates.append(arr[i])
	if victory_mvp_candidates.is_empty():
		victory_mvp_candidates.append({ "id": "L06", "total_dmg": 1200.0, "best_finish": 3, "seal_id": "RESONANT", "bonus_atk": 20, "bonus_def": 15 })


func _advance_to_next_wave_prep() -> void:
	wave_index += 1
	_r05_used_this_wave = false
	telemetry["wave_reached"] = maxi(int(telemetry["wave_reached"]), wave_index)
	board.cool_all_axes()
	triad_cooldowns.clear()
	for tid in towers.keys():
		var t: Dictionary = towers[tid]
		t["overclock_timer"] = 0.0
		t["overclock_mult"] = 1.0
		t["cooldown"] = 0.0
		t["blocked_enemy_ids"] = []
		if String(t["deploy_slot"]) == "PATH":
			t["hp"] = float(t["max_hp"]) # Full Vanguard recovery between waves!
	phase = Phase.WAVE_PREP
	deck.start_wave_hand(has_relic("R01"), wave_index)
	_recompute_path_and_conduits()
	_recompute_run_score()
	_emit("wave_prep_ready", { "wave": wave_index })


# ==============================================================================
# DETERMINISTIC FIXED-TICK SIMULATION STEP (30 Hz)
# ==============================================================================

func step(dt: float = FIXED_DT) -> void:
	total_run_time += dt
	telemetry["run_duration_sec"] = total_run_time
	if phase != Phase.WAVE_COMBAT:
		return

	wave_elapsed += dt
	board.tick_timers(dt)

	var exp_keys: Array[String] = []
	for k in triad_cooldowns.keys():
		triad_cooldowns[k] = float(triad_cooldowns[k]) - dt
		if float(triad_cooldowns[k]) <= 0.0:
			exp_keys.append(k)
	for k in exp_keys:
		triad_cooldowns.erase(k)

	var regen := deck.tick_combat_regen(dt)
	if int(regen["gained_energy"]) > 0:
		_emit("energy_regen", { "energy": deck.energy, "drew": not Dictionary(regen["drew_card"]).is_empty() })

	if _count_alive_enemies() == 0 and _spawn_queue.size() > 0:
		var next_t := float(_spawn_queue[0]["time"])
		if next_t - wave_elapsed > 1.2:
			wave_elapsed = next_t - 0.55

	while _spawn_queue.size() > 0 and float(_spawn_queue[0]["time"]) <= wave_elapsed:
		var item: Dictionary = _spawn_queue.pop_front()
		_spawn_enemy(String(item["enemy_id"]))

	_tick_enemies(dt)
	if phase == Phase.DEFEAT:
		return

	_tick_towers(dt)
	_tick_projectiles(dt)

	if _spawn_queue.is_empty() and _count_alive_enemies() == 0:
		projectiles.clear()
		_recompute_run_score()
		if not endless_mode and wave_index >= MAX_WAVES:
			phase = Phase.VICTORY
			telemetry["victory"] = true
			telemetry["core_hp_end"] = core_hp
			telemetry["kills_total"] = kills_total
			_build_victory_mvp_candidates()
			_emit("run_victory", { "core_hp": core_hp, "kills": kills_total, "mvps": victory_mvp_candidates, "run_score": run_score, "hazard_level": hazard_level })
		else:
			phase = Phase.DRAFT_REWARD
			var h_list: Array = binder.heirlooms if binder != null else []
			current_booster_pack = deck.generate_booster_pack(wave_index, h_list)
			current_draft_choices.clear()
			for card_item in current_booster_pack:
				current_draft_choices.append(String(card_item["id"]))
			_emit("wave_cleared", {
				"wave": wave_index,
				"choices": current_draft_choices,
				"booster_pack": current_booster_pack,
			})


func _spawn_enemy(enemy_id: String) -> void:
	var edef: Dictionary = enemy_defs[enemy_id]
	var wdef: Dictionary = _get_wave_def(wave_index)
	var hcfg := get_hazard_config(hazard_level)
	var hp_mult: float = float(wdef.get("hp_mult", 1.0)) * float(hcfg["hp_mult"])
	var scaled_hp: float = floorf(float(edef["max_hp"]) * hp_mult)
	var scaled_armor: float = float(edef["armor"]) + float(hcfg["armor_add"])
	var phase_cd := float(edef.get("phase_cooldown", 0.0))
	var eid := _next_enemy_id
	_next_enemy_id += 1
	var e := {
		"id": eid,
		"def_id": enemy_id,
		"name": String(edef["name"]),
		"hp": scaled_hp,
		"max_hp": scaled_hp,
		"speed": float(edef["speed"]),
		"armor": scaled_armor,
		"base_armor": scaled_armor,
		"aura_armor": 0.0,
		"shield_aura_radius": float(edef.get("shield_aura_radius", 0.0)),
		"shield_aura_armor": float(edef.get("shield_aura_armor", 0.0)),
		"phase_cooldown": phase_cd,
		"phase_timer": phase_cd,
		"phase_dash_tiles": float(edef.get("phase_dash_tiles", 0.0)),
		"core_damage": int(edef["core_damage"]),
		"gold_reward": int(edef["gold_reward"]),
		"color": String(edef["color"]),
		"radius": float(edef["radius"]),
		"shape": String(edef["shape"]),
		"is_boss": bool(edef.get("is_boss", false)),
		"slam_done": false,
		"slam_1_done": false,
		"slam_2_done": false,
		"slam_telegraph": 0.0,
		"slam_target_row": -1,
		"fx": float(Board6x6.SPAWN_CELL.x) + 0.5,
		"fy": float(Board6x6.SPAWN_CELL.y) + 0.5,
		"alive": true,
		"burn_stacks": 0.0,
		"burn_tick_timer": 0.5,
		"venom_timer": 0.0,
		"venom_tick_timer": 0.5,
		"slow_timer": 0.0,
		"slow_pct": 0.0,
		"freeze_timer": 0.0,
		"stun_timer": 0.0,
		"shock_timer": 0.0,
		"oil_timer": 0.0,
		"disorient_timer": 0.0,
		"hit_flash": 0.0,
		"bob_phase": rng.randf("combat") * TAU,
		"blocked_by_tid": -1,
		"melee_cd": 0.55,
	}
	enemies.append(e)
	_refresh_enemy_auras()
	_emit("enemy_spawned", { "enemy_id": eid, "def_id": enemy_id, "is_boss": e["is_boss"] })


func _refresh_enemy_auras() -> void:
	for e in enemies:
		e["aura_armor"] = 0.0
	for src in enemies:
		if not bool(src["alive"]):
			continue
		var r := float(src.get("shield_aura_radius", 0.0))
		var bonus := float(src.get("shield_aura_armor", 0.0))
		if r <= 0.0 or bonus <= 0.0:
			continue
		var sx := float(src["fx"])
		var sy := float(src["fy"])
		var sid := int(src["id"])
		var r2 := r * r
		for tgt in enemies:
			if not bool(tgt["alive"]) or int(tgt["id"]) == sid:
				continue
			var dx := float(tgt["fx"]) - sx
			var dy := float(tgt["fy"]) - sy
			if dx * dx + dy * dy <= r2:
				tgt["aura_armor"] = maxf(float(tgt["aura_armor"]), bonus)


func _try_rift_stalker_phase_dash(e: Dictionary) -> void:
	var from_fx := float(e["fx"])
	var from_fy := float(e["fy"])
	var remaining := float(e.get("phase_dash_tiles", 1.35))
	var cur_fx := from_fx
	var cur_fy := from_fy
	var goal_fx := float(Board6x6.GOAL_CELL.x) + 0.5
	var goal_fy := float(Board6x6.GOAL_CELL.y) + 0.5
	var guard := 0
	while remaining > 0.05 and guard < 6:
		guard += 1
		var cx := clampi(int(floorf(cur_fx)), 0, Board6x6.SIZE - 1)
		var cy := clampi(int(floorf(cur_fy)), 0, Board6x6.SIZE - 1)
		var c_idx := Board6x6.to_idx(cx, cy)
		var fdir := flow_dir[c_idx] if c_idx < flow_dir.size() else -1
		if fdir < 0 or fdir > 3:
			break
		var dv: Vector2i = BfsPathValidator.DIR_VECS[fdir]
		var nx := cx + dv.x
		var ny := cy + dv.y
		if nx < 0 or nx >= Board6x6.SIZE or ny < 0 or ny >= Board6x6.SIZE:
			break
		var n_idx := Board6x6.to_idx(nx, ny)
		if not board.is_walkable(n_idx):
			break
		var tx := float(nx) + 0.5
		var ty := float(ny) + 0.5
		var dx := tx - cur_fx
		var dy := ty - cur_fy
		var dist_step := sqrt(dx * dx + dy * dy)
		if dist_step <= 0.02:
			break
		if dist_step <= remaining:
			cur_fx = tx
			cur_fy = ty
			remaining -= dist_step
		else:
			var frac := remaining / dist_step
			var cand_x := clampf(cur_fx + dx * frac, 0.05, float(Board6x6.SIZE) - 0.05)
			var cand_y := clampf(cur_fy + dy * frac, 0.05, float(Board6x6.SIZE) - 0.05)
			var cand_idx := Board6x6.to_idx(clampi(int(floorf(cand_x)), 0, 5), clampi(int(floorf(cand_y)), 0, 5))
			if board.is_walkable(cand_idx):
				cur_fx = cand_x
				cur_fy = cand_y
			break
		# Stop just short of crossing right into goal if another tick should score it
		if sqrt(pow(goal_fx - cur_fx, 2) + pow(goal_fy - cur_fy, 2)) <= 0.45:
			break
	if absf(cur_fx - from_fx) > 0.04 or absf(cur_fy - from_fy) > 0.04:
		e["fx"] = cur_fx
		e["fy"] = cur_fy
		_refresh_enemy_auras()
		_emit("enemy_phase_dash", {
			"enemy_id": e["id"],
			"from_fx": from_fx, "from_fy": from_fy,
			"to_fx": cur_fx, "to_fy": cur_fy,
		})


func _release_vanguard_blocks(tid: int) -> void:
	for e in enemies:
		if int(e.get("blocked_by_tid", -1)) == tid:
			e["blocked_by_tid"] = -1


func _remove_enemy_from_vanguard(e: Dictionary) -> void:
	var btid := int(e.get("blocked_by_tid", -1))
	if btid != -1 and towers.has(btid):
		var arr: Array = towers[btid]["blocked_enemy_ids"]
		arr.erase(int(e["id"]))
	e["blocked_by_tid"] = -1


func _retreat_vanguard(tid: int) -> void:
	if not towers.has(tid):
		return
	var t: Dictionary = towers[tid]
	var c_idx := int(t["cell_idx"])
	_release_vanguard_blocks(tid)
	if board.tower_ids[c_idx] == tid:
		board.tower_ids[c_idx] = -1
	var saved_card: Dictionary = t.get("card_inst", {}).duplicate(true)
	if not saved_card.is_empty():
		deck.discard_pile.append(saved_card) # Never lost permanently — returns to discard pile!
	var def_id := String(t["def_id"])
	var tag := String(t["tag"])
	towers.erase(tid)
	telemetry["vanguard_retreats"] = int(telemetry["vanguard_retreats"]) + 1
	_recompute_path_and_conduits()
	_emit("legend_retreated", { "tower_id": tid, "def_id": def_id, "cell_idx": c_idx, "tag": tag })


func _has_legend_on_board(def_id: String) -> bool:
	for tid in towers.keys():
		if String(towers[tid]["def_id"]) == def_id:
			return true
	return false


func _tick_enemies(dt: float) -> void:
	_refresh_enemy_auras()
	var hcfg := get_hazard_config(hazard_level)
	var boss_lock_dur := float(hcfg["boss_lock_dur"])
	var boss_dual_slam := bool(hcfg["boss_dual_slam"])
	var goal_fx := float(Board6x6.GOAL_CELL.x) + 0.5
	var goal_fy := float(Board6x6.GOAL_CELL.y) + 0.5
	var has_pyroclast := _has_legend_on_board("L01") or _has_legend_on_board("L09")

	for e in enemies:
		if not bool(e["alive"]):
			continue
		e["bob_phase"] = float(e["bob_phase"]) + dt * 11.0
		if float(e["hit_flash"]) > 0.0:
			e["hit_flash"] = maxf(0.0, float(e["hit_flash"]) - dt)
		if float(e["slow_timer"]) > 0.0:
			e["slow_timer"] = maxf(0.0, float(e["slow_timer"]) - dt)
			if float(e["slow_timer"]) <= 0.0:
				e["slow_pct"] = 0.0
		if float(e["freeze_timer"]) > 0.0:
			e["freeze_timer"] = maxf(0.0, float(e["freeze_timer"]) - dt)
		if float(e["stun_timer"]) > 0.0:
			e["stun_timer"] = maxf(0.0, float(e["stun_timer"]) - dt)
		if float(e["shock_timer"]) > 0.0:
			e["shock_timer"] = maxf(0.0, float(e["shock_timer"]) - dt)
		if float(e["oil_timer"]) > 0.0:
			e["oil_timer"] = maxf(0.0, float(e["oil_timer"]) - dt)
		if float(e["disorient_timer"]) > 0.0:
			e["disorient_timer"] = maxf(0.0, float(e["disorient_timer"]) - dt)

		var cx := clampi(int(floorf(float(e["fx"]))), 0, Board6x6.SIZE - 1)
		var cy := clampi(int(floorf(float(e["fy"]))), 0, Board6x6.SIZE - 1)
		var c_idx := Board6x6.to_idx(cx, cy)
		if board.runes[c_idx] == Board6x6.SlabRune.OIL:
			e["oil_timer"] = 3.5

		# L09 PYROCLAST Lava Lane: Heated rows scorch enemies!
		if has_pyroclast and board.row_heat[cy] > 0:
			e["burn_stacks"] = float(e["burn_stacks"]) + dt * 2.5

		# Burn DOT
		if float(e["burn_stacks"]) > 0.0:
			e["burn_tick_timer"] = float(e["burn_tick_timer"]) - dt
			if float(e["burn_tick_timer"]) <= 0.0:
				e["burn_tick_timer"] = 0.5
				var burn_dmg := 1.5 * float(e["burn_stacks"])
				if float(e["oil_timer"]) > 0.0:
					burn_dmg *= 1.35
				_apply_direct_damage(e, burn_dmg, "PYRO", 0.5, false, true)
				var decay := maxf(1.0, floorf(float(e["burn_stacks"]) * 0.25))
				e["burn_stacks"] = maxf(0.0, float(e["burn_stacks"]) - decay)
				if not bool(e["alive"]):
					continue

		# L08 SYLVARA % Max HP Venom DOT
		if float(e.get("venom_timer", 0.0)) > 0.0:
			e["venom_timer"] = maxf(0.0, float(e["venom_timer"]) - dt)
			e["venom_tick_timer"] = float(e.get("venom_tick_timer", 0.5)) - dt
			if float(e["venom_tick_timer"]) <= 0.0:
				e["venom_tick_timer"] = 0.5
				var v_dmg := minf(16.0, float(e["max_hp"]) * 0.025)
				_apply_direct_damage(e, v_dmg, "CORRODE", 0.0, false, true)
				if not bool(e["alive"]):
					continue

		# Boss Anchor Brute Row-Lock Slam (50% HP std; 65% & 30% HP on Hazard III!)
		if bool(e["is_boss"]):
			if float(e["slam_telegraph"]) > 0.0:
				e["slam_telegraph"] = float(e["slam_telegraph"]) - dt
				if float(e["slam_telegraph"]) <= 0.0:
					if boss_dual_slam:
						if not bool(e.get("slam_1_done", false)):
							e["slam_1_done"] = true
						else:
							e["slam_2_done"] = true
							e["slam_done"] = true
					else:
						e["slam_1_done"] = true
						e["slam_done"] = true
					var lock_row := int(e["slam_target_row"])
					board.lock_row_temporarily(lock_row, boss_lock_dur)
					_emit("boss_row_locked", { "row": lock_row, "duration": boss_lock_dur, "enemy_id": e["id"] })
			elif boss_dual_slam:
				var hp_frac := float(e["hp"]) / maxf(1.0, float(e["max_hp"]))
				if not bool(e.get("slam_1_done", false)) and hp_frac <= 0.65:
					var pick_row := 4 if cy != 4 else 3
					e["slam_1_row"] = pick_row
					e["slam_target_row"] = pick_row
					e["slam_telegraph"] = 2.0
					_emit("boss_slam_telegraph", { "row": pick_row, "duration": 2.0, "enemy_id": e["id"] })
				elif bool(e.get("slam_1_done", false)) and not bool(e.get("slam_2_done", false)) and hp_frac <= 0.30:
					var prev_row := int(e.get("slam_1_row", -1))
					var pick_row2 := -1
					for cand_r: int in [3, 4, 2, 1]:
						if cand_r == prev_row:
							continue
						var already_locked := false
						for cx_l in range(Board6x6.SIZE):
							if board.temp_lock_timers[Board6x6.to_idx(cx_l, cand_r)] > 0.0:
								already_locked = true
								break
						if not already_locked:
							pick_row2 = cand_r
							break
					if pick_row2 == -1:
						pick_row2 = 3 if prev_row != 3 else 4
					e["slam_target_row"] = pick_row2
					e["slam_telegraph"] = 2.0
					_emit("boss_slam_telegraph", { "row": pick_row2, "duration": 2.0, "enemy_id": e["id"] })
			elif not bool(e["slam_done"]) and float(e["hp"]) <= float(e["max_hp"]) * 0.5:
				var pick_row := 4 if cy != 4 else 3
				e["slam_target_row"] = pick_row
				e["slam_telegraph"] = 2.0
				_emit("boss_slam_telegraph", { "row": pick_row, "duration": 2.0, "enemy_id": e["id"] })

		# Hard Freeze / Stun halts movement & melee
		if float(e["freeze_timer"]) > 0.0 or float(e["stun_timer"]) > 0.0:
			continue

		# Vanguard [PATH] Blocking & Melee Engagement
		var btid := int(e.get("blocked_by_tid", -1))
		if btid != -1 and not towers.has(btid):
			e["blocked_by_tid"] = -1
			btid = -1

		if btid == -1:
			var cell_tid := board.tower_ids[c_idx]
			if cell_tid != -1 and towers.has(cell_tid):
				var v: Dictionary = towers[cell_tid]
				if String(v["deploy_slot"]) == "PATH":
					var b_arr: Array = v["blocked_enemy_ids"]
					if b_arr.size() < int(v["block_cap"]):
						b_arr.append(int(e["id"]))
						e["blocked_by_tid"] = cell_tid
						btid = cell_tid
						telemetry["vanguard_blocks"] = int(telemetry["vanguard_blocks"]) + 1
						_emit("enemy_blocked", { "enemy_id": e["id"], "tower_id": cell_tid, "cell_idx": c_idx })

		if btid != -1 and towers.has(btid):
			var v: Dictionary = towers[btid]
			var vc := Board6x6.from_idx(int(v["cell_idx"]))
			var slot_idx := (v["blocked_enemy_ids"] as Array).find(int(e["id"]))
			var ox := -0.22 if (slot_idx % 2 == 0) else 0.22
			var oy := 0.14 if slot_idx < 2 else -0.14
			e["fx"] = lerpf(float(e["fx"]), float(vc.x) + 0.5 + ox, minf(1.0, dt * 8.0))
			e["fy"] = lerpf(float(e["fy"]), float(vc.y) + 0.5 + oy, minf(1.0, dt * 8.0))

			# Enemy strikes Vanguard every 1.1s
			e["melee_cd"] = float(e.get("melee_cd", 0.6)) - dt
			if float(e["melee_cd"]) <= 0.0:
				e["melee_cd"] = 1.10
				var raw_hit := (20.0 + float(wave_index) * 8.5) * (2.6 if bool(e["is_boss"]) else 1.0)
				var vdef: Dictionary = legend_defs.get(String(v["def_id"]), {})
				var eff_def := (float(vdef.get("def", 200)) + float(v.get("bonus_def", 0))) * _level_stat_mult(int(v["level"]))
				var k_def := 180.0 / (180.0 + eff_def)
				var taken := maxf(3.0, floorf(raw_hit * k_def))
				v["hp"] = float(v["hp"]) - taken
				v["hit_flash"] = 0.12

				# L05 ORRIK Thorns reflection!
				var thorns := float(vdef.get("thorns_dmg", 0.0)) * _level_stat_mult(int(v["level"]))
				if thorns > 0.0 and bool(e["alive"]):
					_apply_direct_damage(e, thorns, "KINETIC", 0.3, false)
					_record_legend_dmg(v, thorns)

				# L12 BOREAS Ice Nova every 5 hits taken!
				var nova_hits := int(vdef.get("nova_hits", 0))
				if nova_hits > 0:
					v["hits_taken_nova"] = int(v.get("hits_taken_nova", 0)) + 1
					if int(v["hits_taken_nova"]) >= nova_hits:
						v["hits_taken_nova"] = 0
						var n_dmg := float(vdef.get("nova_dmg", 38.0)) * _level_stat_mult(int(v["level"]))
						var vfx := float(vc.x) + 0.5
						var vfy := float(vc.y) + 0.5
						for oe in enemies:
							if bool(oe["alive"]) and sqrt(pow(float(oe["fx"]) - vfx, 2) + pow(float(oe["fy"]) - vfy, 2)) <= 1.7:
								_apply_direct_damage(oe, n_dmg, "CRYO", 0.25, true)
								oe["freeze_timer"] = maxf(float(oe.get("freeze_timer", 0.0)), 1.2)
								_record_legend_dmg(v, n_dmg)

				if float(v["hp"]) <= 0.0:
					_retreat_vanguard(btid)
			continue # Blocked enemies do not advance toward Bastion Core!

		# Rift Stalker Phase-Blink forward along BFS shortest path (suppressed by Block, Freeze, Stun, Shock, or Slow!)
		if float(e.get("phase_cooldown", 0.0)) > 0.0:
			var controlled := (float(e["slow_timer"]) > 0.0) or (float(e["shock_timer"]) > 0.0) or (float(e["freeze_timer"]) > 0.0) or (float(e["stun_timer"]) > 0.0)
			if not controlled:
				e["phase_timer"] = float(e.get("phase_timer", float(e["phase_cooldown"]))) - dt
				if float(e["phase_timer"]) <= 0.0:
					e["phase_timer"] = float(e["phase_cooldown"])
					_try_rift_stalker_phase_dash(e)

		# Flow-Field Steering Movement
		var spd := float(e["speed"])
		var slow_mult := 1.0 - minf(0.60, float(e["slow_pct"]) + (0.20 if float(e["oil_timer"]) > 0.0 else 0.0))
		if float(e["disorient_timer"]) > 0.0:
			slow_mult *= 0.45
		var move_dist := spd * slow_mult * dt

		var fdir := flow_dir[c_idx] if c_idx < flow_dir.size() else -1
		var target_x := goal_fx
		var target_y := goal_fy
		if fdir >= 0 and fdir <= 3:
			var dv: Vector2i = BfsPathValidator.DIR_VECS[fdir]
			var nx := cx + dv.x
			var ny := cy + dv.y
			var center_x := float(cx) + 0.5
			var center_y := float(cy) + 0.5
			target_x = float(nx) + 0.5
			target_y = float(ny) + 0.5
			if dv.x != 0:
				target_y = lerpf(float(e["fy"]), center_y, 0.45)
			else:
				target_x = lerpf(float(e["fx"]), center_x, 0.45)

		var dx := target_x - float(e["fx"])
		var dy := target_y - float(e["fy"])
		var len_v := sqrt(dx * dx + dy * dy)
		if len_v > 0.001:
			var step_m := minf(move_dist, len_v)
			e["fx"] = clampf(float(e["fx"]) + (dx / len_v) * step_m, 0.05, float(Board6x6.SIZE) - 0.05)
			e["fy"] = clampf(float(e["fy"]) + (dy / len_v) * step_m, 0.05, float(Board6x6.SIZE) - 0.05)

		var gdx := goal_fx - float(e["fx"])
		var gdy := goal_fy - float(e["fy"])
		if sqrt(gdx * gdx + gdy * gdy) <= 0.34:
			e["alive"] = false
			var dmg_core := int(e["core_damage"])
			core_hp = maxi(0, core_hp - dmg_core)
			_emit("core_damaged", { "damage": dmg_core, "core_hp": core_hp, "enemy_id": e["id"] })
			if core_hp <= 0:
				phase = Phase.DEFEAT
				telemetry["victory"] = false
				telemetry["core_hp_end"] = 0
				telemetry["unspent_mana_at_death"] = deck.energy
				telemetry["kills_total"] = kills_total
				_recompute_run_score()
				_emit("run_defeat", { "wave": wave_index, "kills": kills_total, "run_score": run_score, "hazard_level": hazard_level })
				return


func _tick_towers(dt: float) -> void:
	for tid in towers.keys():
		var t: Dictionary = towers[tid]
		var tdef: Dictionary = tower_defs[String(t["def_id"])]
		var c_idx := int(t["cell_idx"])
		var tc := Board6x6.from_idx(c_idx)
		var tfx := float(tc.x) + 0.5
		var tfy := float(tc.y) + 0.5

		if float(t.get("hit_flash", 0.0)) > 0.0:
			t["hit_flash"] = maxf(0.0, float(t["hit_flash"]) - dt)

		# L12 BOREAS passive 35% chill aura
		var chill_r := float(tdef.get("chill_aura_radius", 0.0))
		if chill_r > 0.0:
			for e in enemies:
				if bool(e["alive"]) and sqrt(pow(float(e["fx"]) - tfx, 2) + pow(float(e["fy"]) - tfy, 2)) <= chill_r:
					e["slow_timer"] = maxf(float(e["slow_timer"]), 0.45)
					e["slow_pct"] = maxf(float(e["slow_pct"]), 0.35)

		if float(t["overclock_timer"]) > 0.0:
			t["overclock_timer"] = maxf(0.0, float(t["overclock_timer"]) - dt)
			if float(t["overclock_timer"]) <= 0.0:
				t["overclock_mult"] = 1.0

		t["cooldown"] = float(t["cooldown"]) - dt
		if float(t["cooldown"]) > 0.0:
			continue

		var level := int(t["level"])
		var rng_tiles := float(tdef["range"]) + (0.25 if level >= 2 else 0.0) + (0.20 if level >= 3 else 0.0)
		var target := _find_best_target_for_legend(t, tfx, tfy, rng_tiles)
		if target.is_empty():
			continue

		t["aim_fx"] = float(target["fx"])
		t["aim_fy"] = float(target["fy"])

		var bonus: Dictionary = tower_conduit_bonuses.get(tid, {})
		var lv_dmg_mult := _level_stat_mult(level)
		var seal := String(t.get("seal_id", ""))
		var seal_atk_mult := 1.20 if seal == "BLOODFORGE" else 1.0
		var bonus_atk_scale := 1.0 + float(t.get("bonus_atk", 0)) / maxf(100.0, float(tdef.get("atk", 150)))

		var as_bonus := float(bonus.get("as_pct", 0.0)) \
			+ (0.28 if board.runes[c_idx] == Board6x6.SlabRune.HASTE else 0.0) \
			+ (0.12 if level >= 2 else 0.0)
		var oc_as_mult := 1.0
		var eff_rate := float(tdef["attack_rate"]) * (1.0 + as_bonus) * oc_as_mult
		t["cooldown"] = 1.0 / maxf(0.2, eff_rate)

		# L11 AURELION Mirror: copies highest-ATK adjacent Legend at 70% power!
		var raw_base_dmg := float(tdef["damage"])
		var copy_ratio := float(tdef.get("copy_adjacent_ratio", 0.0))
		if copy_ratio > 0.0:
			raw_base_dmg = maxf(raw_base_dmg, float(bonus.get("max_adj_damage", 0.0)) * copy_ratio)

		var gold_atk_mult := 1.0 + (minf(0.40, floorf(float(gold) / 80.0) * 0.08) if has_relic("R08") else 0.0)
		var base_dmg := raw_base_dmg * lv_dmg_mult * seal_atk_mult * bonus_atk_scale * gold_atk_mult
		var tag := String(t["tag"])
		var oc_mult := float(t["overclock_mult"]) if float(t["overclock_timer"]) > 0.0 else 1.0
		var eff_pierce := clampf(
			float(tdef.get("armor_pierce", 0.0)) + float(bonus.get("bonus_armor_pierce", 0.0)) + (0.45 if oc_mult > 1.01 else 0.0),
			0.0, 1.0
		)
		var calc := DamagePipeline.calculate_damage(
			base_dmg, tag, 0.0,
			float(bonus.get("dmg_pct", 0.0)),
			float(bonus.get("bonus_vs_slow_pct", 0.0)),
			oc_mult,
			eff_pierce,
			target, false
		)
		var final_dmg := float(calc["damage"])
		var is_oc := bool(calc["is_overclock"])
		var is_crit := false
		# R06 Obsidian Anvil: Awakened Lv2/Lv3 Legends gain 25% deterministic Crit Chance for 1.75x DMG!
		if level >= 2 and has_relic("R06") and rng.randf("combat") < 0.25:
			is_crit = true
			final_dmg = maxf(1.0, floorf(final_dmg * 1.75))

		_spawn_projectile(tid, tag, tfx, tfy, float(target["fx"]), float(target["fy"]), String(t["color"]), is_oc)
		_apply_direct_damage(target, final_dmg, tag, eff_pierce, is_oc, false, true, false, is_crit)
		_record_legend_dmg(t, final_dmg)

		# Apply CORRODE Armor Shred (down to -35 negative armor!)
		var shred := float(tdef.get("corrode_shred", 0.0)) + float(bonus.get("bonus_corrode", 0.0))
		if shred > 0.0 and bool(target["alive"]):
			target["armor"] = maxf(DamagePipeline.MIN_NEGATIVE_ARMOR, float(target["armor"]) - shred)

		# Apply L08 SYLVARA Venom
		if float(tdef.get("venom_pct", 0.0)) > 0.0 and bool(target["alive"]):
			target["venom_timer"] = maxf(float(target.get("venom_timer", 0.0)), 3.0)

		# Apply L04 KRONOS-IX Light Knockback
		var kb := float(tdef.get("knockback", 0.0))
		if kb > 0.0 and bool(target["alive"]) and int(target.get("blocked_by_tid", -1)) == -1 and not bool(target["is_boss"]):
			var sx := float(Board6x6.SPAWN_CELL.x) + 0.5 - float(target["fx"])
			var sy := float(Board6x6.SPAWN_CELL.y) + 0.5 - float(target["fy"])
			var sl := sqrt(sx * sx + sy * sy)
			if sl > 0.1:
				var nx := clampf(float(target["fx"]) + (sx / sl) * kb, 0.2, float(Board6x6.SIZE) - 0.2)
				var ny := clampf(float(target["fy"]) + (sy / sl) * kb, 0.2, float(Board6x6.SIZE) - 0.2)
				if board.is_walkable(Board6x6.to_idx(int(floorf(nx)), int(floorf(ny)))):
					target["fx"] = nx
					target["fy"] = ny

		var burn_add := int(tdef.get("burn_stacks", 0)) + int(bonus.get("bonus_burn", 0))
		if burn_add > 0 and bool(target["alive"]):
			target["burn_stacks"] = float(target["burn_stacks"]) + float(burn_add)
		var slow_p := float(tdef.get("slow_pct", 0.0))
		if slow_p > 0.0 and bool(target["alive"]):
			target["slow_timer"] = maxf(float(target["slow_timer"]), 2.5)
			target["slow_pct"] = maxf(float(target["slow_pct"]), slow_p)

		# Splash AOE
		var splash_r := float(tdef.get("splash_radius", 0.0))
		if splash_r > 0.0:
			var tx := float(target["fx"])
			var ty := float(target["fy"])
			for other in enemies:
				if not bool(other["alive"]) or int(other["id"]) == int(target["id"]):
					continue
				var d := sqrt(pow(float(other["fx"]) - tx, 2) + pow(float(other["fy"]) - ty, 2))
				if d <= splash_r:
					var sp_dmg := maxf(1.0, floorf(final_dmg * 0.55))
					_apply_direct_damage(other, sp_dmg, tag, eff_pierce, is_oc, false, true)
					_record_legend_dmg(t, sp_dmg)
					if shred > 0.0 and bool(other["alive"]):
						other["armor"] = maxf(DamagePipeline.MIN_NEGATIVE_ARMOR, float(other["armor"]) - shred * 0.6)
					if burn_add > 0 and bool(other["alive"]):
						other["burn_stacks"] = float(other["burn_stacks"]) + float(maxi(1, burn_add / 2))
					if slow_p > 0.0 and bool(other["alive"]):
						other["slow_timer"] = maxf(float(other["slow_timer"]), 2.2)
						other["slow_pct"] = maxf(float(other["slow_pct"]), slow_p)

		# Chain Lightning (+ VOLTAIC Seal + VOLT Conduit!)
		var bounces := int(tdef.get("chain_bounces", 0)) + int(bonus.get("bonus_chain", 0)) + (1 if seal == "VOLTAIC" else 0)
		if bounces > 0:
			var hit_ids := { int(target["id"]): true }
			var last_x := float(target["fx"])
			var last_y := float(target["fy"])
			for _b in range(bounces):
				var nxt := _find_nearest_unhit_enemy(last_x, last_y, 2.1, hit_ids)
				if nxt.is_empty():
					break
				hit_ids[int(nxt["id"])] = true
				var c_calc := DamagePipeline.calculate_damage(
					base_dmg, "VOLT", 0.0,
					float(bonus.get("dmg_pct", 0.0)),
					float(bonus.get("bonus_vs_slow_pct", 0.0)),
					oc_mult, 0.0, nxt, true
				)
				_spawn_projectile(tid, "VOLT", last_x, last_y, float(nxt["fx"]), float(nxt["fy"]), "#00F0FF", is_oc)
				_apply_direct_damage(nxt, float(c_calc["damage"]), "VOLT", 0.0, is_oc, false, true)
				_record_legend_dmg(t, float(c_calc["damage"]))
				last_x = float(nxt["fx"])
				last_y = float(nxt["fy"])

		_emit("tower_fired", {
			"tower_id": tid, "tag": tag, "cell_idx": c_idx,
			"is_overclock": is_oc, "deploy_slot": t["deploy_slot"],
		})


func _find_best_target_for_legend(t: Dictionary, fx: float, fy: float, max_range: float) -> Dictionary:
	# [PATH] Vanguards prioritize enemies they are actively blocking first!
	var b_arr: Array = t.get("blocked_enemy_ids", [])
	for bid in b_arr:
		for e in enemies:
			if bool(e["alive"]) and int(e["id"]) == int(bid):
				return e
	return _find_best_enemy_in_range(fx, fy, max_range, String(t.get("targeting_mode", "FIRST")))


func _find_best_enemy_in_range(fx: float, fy: float, max_range: float, mode: String = "FIRST") -> Dictionary:
	var best: Dictionary = {}
	var best_dist_to_goal: int = 9999
	var best_goal_euclid := 9999.0
	var best_tower_dist := 9999.0
	var best_hp := -1.0
	var goal_fx := float(Board6x6.GOAL_CELL.x) + 0.5
	var goal_fy := float(Board6x6.GOAL_CELL.y) + 0.5

	for e in enemies:
		if not bool(e["alive"]):
			continue
		var ex_f := float(e["fx"])
		var ey_f := float(e["fy"])
		var d := sqrt(pow(ex_f - fx, 2) + pow(ey_f - fy, 2))
		if d > max_range:
			continue
		var ex := clampi(int(floorf(ex_f)), 0, Board6x6.SIZE - 1)
		var ey := clampi(int(floorf(ey_f)), 0, Board6x6.SIZE - 1)
		var idx := Board6x6.to_idx(ex, ey)
		var dg: int = dist_field[idx] if idx < dist_field.size() else 99
		var goal_euclid := sqrt(pow(ex_f - goal_fx, 2) + pow(ey_f - goal_fy, 2))
		var hp := float(e["hp"])

		var take := best.is_empty()
		if not take:
			match mode:
				"STRONGEST":
					take = hp > best_hp or (absf(hp - best_hp) < 0.001 and dg < best_dist_to_goal)
				"WEAKEST":
					take = hp < best_hp or (absf(hp - best_hp) < 0.001 and dg < best_dist_to_goal)
				"CLOSEST":
					take = d < best_tower_dist or (is_equal_approx(d, best_tower_dist) and dg < best_dist_to_goal)
				_:
					take = dg < best_dist_to_goal or (dg == best_dist_to_goal and goal_euclid < best_goal_euclid)

		if take:
			best = e
			best_dist_to_goal = dg
			best_goal_euclid = goal_euclid
			best_tower_dist = d
			best_hp = hp
	return best


func _find_nearest_unhit_enemy(fx: float, fy: float, max_r: float, hit_ids: Dictionary) -> Dictionary:
	var best: Dictionary = {}
	var best_d := max_r
	for e in enemies:
		if not bool(e["alive"]) or hit_ids.has(int(e["id"])):
			continue
		var d := sqrt(pow(float(e["fx"]) - fx, 2) + pow(float(e["fy"]) - fy, 2))
		if d <= best_d:
			best_d = d
			best = e
	return best


func _pulse_damage_around_cell(cell_idx: int, radius: float, dmg: float, tag: String, is_oc: bool = false) -> void:
	var c := Board6x6.from_idx(cell_idx)
	var cx := float(c.x) + 0.5
	var cy := float(c.y) + 0.5
	for e in enemies:
		if not bool(e["alive"]):
			continue
		var d := sqrt(pow(float(e["fx"]) - cx, 2) + pow(float(e["fy"]) - cy, 2))
		if d <= radius:
			_apply_direct_damage(e, dmg, tag, 0.5, is_oc)


func _apply_direct_damage(
	e: Dictionary,
	dmg: float,
	tag: String,
	armor_pierce: float = 0.0,
	is_overclock: bool = false,
	is_dot: bool = false,
	already_mitigated: bool = false,
	is_true_damage: bool = false,
	is_crit: bool = false
) -> void:
	if not bool(e["alive"]):
		return
	var final_d := dmg
	if not already_mitigated:
		var k_arm := 1.0
		if not is_true_damage:
			var base_arm := maxf(DamagePipeline.MIN_NEGATIVE_ARMOR, float(e.get("armor", 0.0)))
			var aura_arm := maxf(0.0, float(e.get("aura_armor", 0.0)))
			var raw_arm := maxf(DamagePipeline.MIN_NEGATIVE_ARMOR, base_arm + aura_arm)
			if raw_arm < 0.0:
				k_arm = 1.0 + (-raw_arm) * 0.015
			else:
				var eff_armor := maxf(0.0, raw_arm * (1.0 - armor_pierce))
				k_arm = 100.0 / (100.0 + eff_armor * 2.5)
		final_d = maxf(1.0, floorf(dmg * k_arm))
	e["hp"] = float(e["hp"]) - final_d
	e["hit_flash"] = 0.09
	_emit("enemy_damaged", {
		"enemy_id": e["id"], "fx": e["fx"], "fy": e["fy"],
		"damage": int(final_d), "tag": tag, "is_overclock": is_overclock, "is_dot": is_dot, "is_crit": is_crit,
	})
	if float(e["hp"]) <= 0.0:
		e["alive"] = false
		_remove_enemy_from_vanguard(e)
		if float(e.get("shield_aura_radius", 0.0)) > 0.0:
			_refresh_enemy_auras()
		var base_g := int(e["gold_reward"])
		var bonus_g := maxi(1, int(floorf(float(base_g) * 0.15))) if has_relic("R08") else 0
		var total_g := base_g + bonus_g
		gold += total_g
		kills_total += 1
		_kills_since_shift_refill += 1
		_recompute_run_score()
		# L08 SYLVARA passive heal on nearby kills!
		for tid in towers.keys():
			var tw: Dictionary = towers[tid]
			if String(tw["def_id"]) == "L08":
				var tc := Board6x6.from_idx(int(tw["cell_idx"]))
				if sqrt(pow(float(tc.x) + 0.5 - float(e["fx"]), 2) + pow(float(tc.y) + 0.5 - float(e["fy"]), 2)) <= 2.2:
					tw["hp"] = minf(float(tw["max_hp"]), float(tw["hp"]) + 20.0)
		var gained_shift := false
		if _kills_since_shift_refill >= KILL_ENERGY_THRESHOLD:
			_kills_since_shift_refill -= KILL_ENERGY_THRESHOLD
			if deck.shift_charges < deck.max_shift_charges + 1:
				deck.shift_charges += 1
				gained_shift = true
		_emit("enemy_killed", {
			"enemy_id": e["id"], "fx": e["fx"], "fy": e["fy"],
			"color": e["color"], "is_boss": e["is_boss"],
			"gold": total_g, "gained_shift": gained_shift,
		})


func _spawn_projectile(tid: int, tag: String, x0: float, y0: float, x1: float, y1: float, color_hex: String, is_oc: bool) -> void:
	var pid := _next_proj_id
	_next_proj_id += 1
	projectiles.append({
		"id": pid, "tower_id": tid, "tag": tag,
		"x0": x0, "y0": y0, "x1": x1, "y1": y1,
		"t": 0.0, "dur": 0.14 if tag == "VOLT" else 0.18,
		"color": color_hex, "is_overclock": is_oc,
	})


func _tick_projectiles(dt: float) -> void:
	for i in range(projectiles.size() - 1, -1, -1):
		var p: Dictionary = projectiles[i]
		p["t"] = float(p["t"]) + dt
		if float(p["t"]) >= float(p["dur"]):
			projectiles.remove_at(i)


func _count_alive_enemies() -> int:
	var c := 0
	for e in enemies:
		if bool(e["alive"]):
			c += 1
	return c


# ==============================================================================
# MID-RUN AUTO-SAVE / RESTORE (JSON ROUND-TRIP SAFE WITH INT-KEY NORMALIZATION)
# ==============================================================================

static func _normalize_card_dict(raw: Dictionary) -> Dictionary:
	var d := raw.duplicate(true)
	if d.has("uid"):
		d["uid"] = int(d["uid"])
	if d.has("finish_tier"):
		d["finish_tier"] = int(d["finish_tier"])
	if d.has("bonus_atk"):
		d["bonus_atk"] = int(d["bonus_atk"])
	if d.has("bonus_def"):
		d["bonus_def"] = int(d["bonus_def"])
	if d.has("awaken_lv"):
		d["awaken_lv"] = int(d["awaken_lv"])
	if d.has("id"):
		d["id"] = String(d["id"])
	if d.has("seal_id"):
		d["seal_id"] = String(d["seal_id"])
	if d.has("serial_tag"):
		d["serial_tag"] = String(d["serial_tag"])
	if d.has("battle_mark"):
		d["battle_mark"] = String(d["battle_mark"])
	if d.has("is_heirloom"):
		d["is_heirloom"] = bool(d["is_heirloom"])
	return d


static func _normalize_card_array(raw_arr: Variant) -> Array:
	var out: Array = []
	if typeof(raw_arr) == TYPE_ARRAY:
		for item in raw_arr:
			if typeof(item) == TYPE_DICTIONARY:
				out.append(_normalize_card_dict(item as Dictionary))
	return out


func serialize_run_state() -> Dictionary:
	var rng_streams := {}
	if rng != null:
		for s_key in rng._streams.keys():
			var s_obj: RandomNumberGenerator = rng._streams[s_key]
			rng_streams[String(s_key)] = {
				"seed": str(s_obj.seed),
				"state": str(s_obj.state),
			}

	var pivot_heat_arr: Array = []
	for pk in board.pivot_heat.keys():
		var pv: Vector2i = pk
		var pst: Dictionary = board.pivot_heat[pk]
		pivot_heat_arr.append({
			"x": pv.x, "y": pv.y,
			"count": int(pst.get("count", 0)),
			"timer": float(pst.get("timer", 0.0)),
		})

	var locked_rows: Array[int] = []
	for r in range(Board6x6.SIZE):
		var any_lock := false
		for x in range(Board6x6.SIZE):
			if board.temp_lock_timers[Board6x6.to_idx(x, r)] > 0.0:
				any_lock = true
				break
		if any_lock:
			locked_rows.append(r)

	var locked_cols: Array[int] = []
	for c in range(Board6x6.SIZE):
		var any_lock_c := false
		for y in range(Board6x6.SIZE):
			if board.temp_lock_timers[Board6x6.to_idx(c, y)] > 0.0:
				any_lock_c = true
				break
		if any_lock_c:
			locked_cols.append(c)

	var towers_ser := {}
	for tid in towers.keys():
		towers_ser[str(int(tid))] = (towers[tid] as Dictionary).duplicate(true)

	var deck_ser := deck.serialize_state()
	var safe_phase := phase
	var checkpoint_origin := "PREP"
	if safe_phase == Phase.WAVE_PREP:
		checkpoint_origin = "PREP"
	elif safe_phase == Phase.DRAFT_REWARD:
		checkpoint_origin = "DRAFT"
	elif safe_phase == Phase.RELIC_REWARD:
		checkpoint_origin = "RELIC"
	else:
		safe_phase = Phase.WAVE_PREP
		checkpoint_origin = "COMBAT_COERCED"

	var b_kinds: Array[int] = []
	var b_runes: Array[int] = []
	var b_tids: Array[int] = []
	var b_fixed: Array[int] = []
	var b_locks: Array[float] = []
	for i in range(Board6x6.CELL_COUNT):
		b_kinds.append(int(board.kinds[i]))
		b_runes.append(int(board.runes[i]))
		b_tids.append(int(board.tower_ids[i]))
		b_fixed.append(int(board.fixed_flags[i]))
		b_locks.append(float(board.temp_lock_timers[i]))

	var b_rh: Array[int] = []
	var b_rht: Array[float] = []
	var b_ch: Array[int] = []
	var b_cht: Array[float] = []
	for i in range(Board6x6.SIZE):
		b_rh.append(int(board.row_heat[i]))
		b_rht.append(float(board.row_heat_timer[i]))
		b_ch.append(int(board.col_heat[i]))
		b_cht.append(float(board.col_heat_timer[i]))

	return {
		"version": RUN_SAVE_VERSION,
		"seed_value": str(int(rng.master_seed)) if rng != null else "20261218",
		"hazard_level": hazard_level,
		"endless_mode": endless_mode,
		"wave_index": wave_index,
		"core_hp": core_hp,
		"max_core_hp": max_core_hp,
		"gold": gold,
		"run_score": run_score,
		"phase": safe_phase,
		"checkpoint_origin": checkpoint_origin,
		"kills_total": kills_total,
		"kills_since_shift_refill": _kills_since_shift_refill,
		"total_run_time": total_run_time,
		"r05_used_this_wave": _r05_used_this_wave,
		"relics": relics.duplicate(),
		"current_relic_offers": current_relic_offers.duplicate(),
		"current_booster_pack": current_booster_pack.duplicate(true),
		"current_draft_choices": current_draft_choices.duplicate(),
		"run_legend_stats": run_legend_stats.duplicate(true),
		"heirloom_engraved": heirloom_engraved,
		"board": {
			"kinds": b_kinds,
			"runes": b_runes,
			"tower_ids": b_tids,
			"fixed_flags": b_fixed,
			"temp_lock_timers": b_locks,
			"row_heat": b_rh,
			"row_heat_timer": b_rht,
			"col_heat": b_ch,
			"col_heat_timer": b_cht,
			"pivot_heat": pivot_heat_arr,
			"slabs": b_kinds.duplicate(),
			"heat": { "row": b_rh.duplicate(), "col": b_ch.duplicate(), "pivot": pivot_heat_arr.duplicate(true) },
			"locked_rows": locked_rows,
			"locked_cols": locked_cols,
		},
		"towers": towers_ser,
		"next_tower_id": _next_tower_id,
		"next_enemy_id": _next_enemy_id,
		"next_proj_id": _next_proj_id,
		"deck": deck_ser,
		"telemetry": telemetry.duplicate(true),
		"career_recorded": career_recorded.duplicate(true),
		"overclock_cooldowns": triad_cooldowns.duplicate(true),
		"rng": {
			"master_seed": str(rng.master_seed) if rng != null else "20261218",
			"streams": rng_streams,
		},
	}


static func migrate_run_state(raw: Dictionary) -> Dictionary:
	if raw.is_empty():
		return {}
	var v := int(raw.get("version", 0))
	if v < 1 or v > RUN_SAVE_VERSION:
		return {}
	var d := raw.duplicate(true)
	while v < RUN_SAVE_VERSION:
		if v == 1:
			# v1 -> v2: ensure hazard/endless/relic/overclock schema fields are explicitly present
			if not d.has("hazard_level"):
				d["hazard_level"] = 0
			if not d.has("endless_mode"):
				d["endless_mode"] = false
			if not d.has("relics"):
				d["relics"] = []
			if not d.has("current_relic_offers"):
				d["current_relic_offers"] = []
			if not d.has("overclock_cooldowns"):
				d["overclock_cooldowns"] = {}
			if not d.has("r05_used_this_wave"):
				d["r05_used_this_wave"] = false
			if not d.has("run_score"):
				d["run_score"] = 0
		v += 1
		d["version"] = v
	d["version"] = RUN_SAVE_VERSION
	return d


static func validate_run_state_schema(raw: Dictionary, data_bundle: Dictionary = {}) -> Dictionary:
	if raw.is_empty():
		return { "ok": false, "reason": "EMPTY_STATE" }
	var v := int(raw.get("version", 0))
	if v < 1 or v > RUN_SAVE_VERSION:
		return { "ok": false, "reason": "INVALID_VERSION" }

	var w_idx := int(raw.get("wave_index", 0))
	var max_hp := int(raw.get("max_core_hp", 0))
	var cur_hp := int(raw.get("core_hp", -1))
	if w_idx < 1 or max_hp < 1 or cur_hp < 0 or cur_hp > max_hp:
		return { "ok": false, "reason": "INVALID_CORE_OR_WAVE" }

	var b_raw: Variant = raw.get("board", null)
	if typeof(b_raw) != TYPE_DICTIONARY:
		return { "ok": false, "reason": "MISSING_BOARD" }
	var bd: Dictionary = b_raw
	var kinds_v: Variant = bd.get("kinds", bd.get("slabs", null))
	var tids_v: Variant = bd.get("tower_ids", null)
	if typeof(kinds_v) != TYPE_ARRAY or (kinds_v as Array).size() != Board6x6.CELL_COUNT:
		return { "ok": false, "reason": "INVALID_BOARD_KINDS" }
	if typeof(tids_v) != TYPE_ARRAY or (tids_v as Array).size() != Board6x6.CELL_COUNT:
		return { "ok": false, "reason": "INVALID_BOARD_TOWER_IDS" }

	var d_raw: Variant = raw.get("deck", null)
	if typeof(d_raw) != TYPE_DICTIONARY or (d_raw as Dictionary).is_empty():
		return { "ok": false, "reason": "MISSING_DECK" }
	var dd: Dictionary = d_raw
	for req_pile: String in ["master_deck", "draw_pile", "hand", "discard_pile", "limbo"]:
		if not dd.has(req_pile) or typeof(dd[req_pile]) != TYPE_ARRAY:
			return { "ok": false, "reason": "MISSING_DECK_PILE_" + req_pile.to_upper() }
	var master_arr: Array = dd["master_deck"]
	if master_arr.is_empty():
		return { "ok": false, "reason": "EMPTY_MASTER_DECK" }

	var has_cards_bundle := data_bundle.has("cards") and typeof(data_bundle["cards"]) == TYPE_DICTIONARY
	var cdefs_chk: Dictionary = data_bundle["cards"] if has_cards_bundle else {}
	var expected_uids: Dictionary = {}
	for mc in master_arr:
		if typeof(mc) != TYPE_DICTIONARY:
			return { "ok": false, "reason": "MALFORMED_MASTER_CARD" }
		var mcd: Dictionary = mc
		var cid := String(mcd.get("id", ""))
		var uid := int(mcd.get("uid", 0))
		if cid == "" or uid <= 0 or expected_uids.has(uid):
			return { "ok": false, "reason": "INVALID_MASTER_CARD_UID" }
		if has_cards_bundle and not cdefs_chk.has(cid):
			return { "ok": false, "reason": "UNKNOWN_CARD_ID" }
		expected_uids[uid] = true

	var t_raw: Variant = raw.get("towers", null)
	if typeof(t_raw) != TYPE_DICTIONARY:
		return { "ok": false, "reason": "MISSING_TOWERS" }
	var has_towers_bundle := data_bundle.has("towers") and typeof(data_bundle["towers"]) == TYPE_DICTIONARY
	var tdefs_chk: Dictionary = data_bundle["towers"] if has_towers_bundle else {}
	var seen_uids: Dictionary = {}
	var total_tracked := 0
	for pile_name: String in ["draw_pile", "hand", "discard_pile", "limbo"]:
		for pc in (dd[pile_name] as Array):
			if typeof(pc) != TYPE_DICTIONARY:
				return { "ok": false, "reason": "MALFORMED_PILE_CARD" }
			var puid := int((pc as Dictionary).get("uid", 0))
			if puid <= 0 or seen_uids.has(puid) or not expected_uids.has(puid):
				return { "ok": false, "reason": "DECK_UID_MISMATCH" }
			seen_uids[puid] = true
			total_tracked += 1

	for tk in (t_raw as Dictionary).keys():
		var tv: Variant = (t_raw as Dictionary)[tk]
		if typeof(tv) != TYPE_DICTIONARY:
			return { "ok": false, "reason": "MALFORMED_TOWER" }
		var td: Dictionary = tv
		var def_id := String(td.get("def_id", ""))
		var c_idx := int(td.get("cell_idx", -1))
		if def_id == "" or c_idx < 0 or c_idx >= Board6x6.CELL_COUNT:
			return { "ok": false, "reason": "INVALID_TOWER_FIELDS" }
		if has_towers_bundle and not tdefs_chk.has(def_id):
			return { "ok": false, "reason": "UNKNOWN_TOWER_DEF" }
		var ci_v: Variant = td.get("card_inst", {})
		if typeof(ci_v) == TYPE_DICTIONARY and not (ci_v as Dictionary).is_empty():
			var cuid := int((ci_v as Dictionary).get("uid", 0))
			if cuid > 0:
				if seen_uids.has(cuid) or not expected_uids.has(cuid):
					return { "ok": false, "reason": "BOARD_CARD_UID_MISMATCH" }
				seen_uids[cuid] = true
				total_tracked += 1

	if total_tracked != expected_uids.size():
		return { "ok": false, "reason": "DECK_UID_COUNT_MISMATCH" }

	return { "ok": true, "reason": "" }


func restore_run_state(raw_state: Dictionary, data_bundle: Dictionary, p_binder: BinderStore = null) -> bool:
	var state := migrate_run_state(raw_state)
	if state.is_empty():
		return false
	if not data_bundle.has("towers") or not data_bundle.has("cards") or not data_bundle.has("enemies") or not data_bundle.has("relics") or not data_bundle.has("waves"):
		return false
	var schema_chk := validate_run_state_schema(state, data_bundle)
	if not bool(schema_chk["ok"]):
		return false

	legend_defs = data_bundle.get("legends", data_bundle["towers"])
	tower_defs = data_bundle["towers"]
	card_defs = data_bundle["cards"]
	enemy_defs = data_bundle["enemies"]
	relic_defs = data_bundle["relics"]
	wave_defs = data_bundle["waves"]
	starter_deck_ids = data_bundle.get("starter_deck", [])
	binder = p_binder

	var seed_raw: Variant = state.get("seed_value", "20261218")
	var seed_val := String(seed_raw).to_int() if typeof(seed_raw) == TYPE_STRING else int(seed_raw)
	rng = SeededRng.new(seed_val)
	var rng_raw: Variant = state.get("rng", {})
	if typeof(rng_raw) == TYPE_DICTIONARY:
		var rdict: Dictionary = rng_raw
		if rdict.has("master_seed"):
			rng.master_seed = String(rdict["master_seed"]).to_int()
		var sdict_v: Variant = rdict.get("streams", {})
		if typeof(sdict_v) == TYPE_DICTIONARY:
			var sdict: Dictionary = sdict_v
			for sk in sdict.keys():
				var sname := String(sk)
				var s_meta: Dictionary = sdict[sk]
				var gen := RandomNumberGenerator.new()
				gen.seed = String(s_meta.get("seed", str(seed_val))).to_int()
				gen.state = String(s_meta.get("state", str(gen.state))).to_int()
				rng._streams[sname] = gen

	hazard_level = clampi(int(state.get("hazard_level", 0)), 0, 3)
	endless_mode = bool(state.get("endless_mode", false))
	wave_index = maxi(1, int(state.get("wave_index", 1)))
	var hcfg := get_hazard_config(hazard_level)
	max_core_hp = maxi(1, int(state.get("max_core_hp", int(hcfg["start_core_hp"]))))
	core_hp = clampi(int(state.get("core_hp", max_core_hp)), 0, max_core_hp)
	gold = maxi(0, int(state.get("gold", 20)))
	run_score = int(state.get("run_score", 0))
	kills_total = int(state.get("kills_total", 0))
	_kills_since_shift_refill = int(state.get("kills_since_shift_refill", 0))
	total_run_time = float(state.get("total_run_time", 0.0))
	_r05_used_this_wave = bool(state.get("r05_used_this_wave", false))
	heirloom_engraved = bool(state.get("heirloom_engraved", false))

	var saved_phase := int(state.get("phase", Phase.WAVE_PREP))
	if saved_phase == Phase.WAVE_PREP or saved_phase == Phase.DRAFT_REWARD or saved_phase == Phase.RELIC_REWARD:
		phase = saved_phase
	else:
		phase = Phase.WAVE_PREP

	# Relics & offers
	relics.clear()
	for r_item in state.get("relics", []):
		var rid := String(r_item)
		if relic_defs.has(rid) and not relics.has(rid):
			relics.append(rid)

	current_relic_offers.clear()
	current_relic_choices.clear()
	for ro_item in state.get("current_relic_offers", []):
		var rid_o := String(ro_item)
		if relic_defs.has(rid_o) and not relics.has(rid_o) and not current_relic_offers.has(rid_o):
			current_relic_offers.append(rid_o)
			current_relic_choices.append(rid_o)

	current_booster_pack.clear()
	current_draft_choices.clear()
	var bp_raw: Variant = state.get("current_booster_pack", [])
	if typeof(bp_raw) == TYPE_ARRAY:
		for item in bp_raw:
			if typeof(item) == TYPE_DICTIONARY:
				var norm := _normalize_card_dict(item as Dictionary)
				current_booster_pack.append(norm)
				current_draft_choices.append(String(norm.get("id", "")))

	# Normalize guardrails if saved in reward phase without offers
	if phase == Phase.DRAFT_REWARD and current_booster_pack.is_empty():
		phase = Phase.WAVE_PREP
	if phase == Phase.RELIC_REWARD and current_relic_offers.is_empty():
		phase = Phase.WAVE_PREP

	# Restore Board6x6
	board = Board6x6.new()
	var b_raw: Variant = state.get("board", {})
	if typeof(b_raw) == TYPE_DICTIONARY:
		var bd: Dictionary = b_raw
		var kinds_arr: Array = bd.get("kinds", bd.get("slabs", []))
		var runes_arr: Array = bd.get("runes", [])
		var tids_arr: Array = bd.get("tower_ids", [])
		var fix_arr: Array = bd.get("fixed_flags", [])
		var lock_arr: Array = bd.get("temp_lock_timers", [])
		for i in range(Board6x6.CELL_COUNT):
			if i < kinds_arr.size():
				board.kinds[i] = int(kinds_arr[i])
			if i < runes_arr.size():
				board.runes[i] = int(runes_arr[i])
			if i < tids_arr.size():
				board.tower_ids[i] = int(tids_arr[i])
			if i < fix_arr.size():
				board.fixed_flags[i] = int(fix_arr[i])
			if i < lock_arr.size():
				board.temp_lock_timers[i] = float(lock_arr[i])

		var rh_arr: Array = bd.get("row_heat", [])
		var rht_arr: Array = bd.get("row_heat_timer", [])
		var ch_arr: Array = bd.get("col_heat", [])
		var cht_arr: Array = bd.get("col_heat_timer", [])
		for i in range(Board6x6.SIZE):
			if i < rh_arr.size():
				board.row_heat[i] = int(rh_arr[i])
			if i < rht_arr.size():
				board.row_heat_timer[i] = float(rht_arr[i])
			if i < ch_arr.size():
				board.col_heat[i] = int(ch_arr[i])
			if i < cht_arr.size():
				board.col_heat_timer[i] = float(cht_arr[i])

		board.pivot_heat.clear()
		var ph_arr: Variant = bd.get("pivot_heat", [])
		if typeof(ph_arr) == TYPE_ARRAY:
			for p_entry in ph_arr:
				if typeof(p_entry) == TYPE_DICTIONARY:
					var pd: Dictionary = p_entry
					board.pivot_heat[Vector2i(int(pd.get("x", 0)), int(pd.get("y", 0)))] = {
						"count": int(pd.get("count", 0)),
						"timer": float(pd.get("timer", 0.0)),
					}

	# Restore Towers with integer keys & normalized numeric fields!
	towers.clear()
	var t_raw: Variant = state.get("towers", {})
	var max_seen_tid := 0
	if typeof(t_raw) == TYPE_DICTIONARY:
		var tdict: Dictionary = t_raw
		for k in tdict.keys():
			if typeof(tdict[k]) != TYPE_DICTIONARY:
				continue
			var tid := String(k).to_int()
			var td: Dictionary = (tdict[k] as Dictionary).duplicate(true)
			td["id"] = int(td.get("id", tid))
			td["def_id"] = String(td.get("def_id", ""))
			if not tower_defs.has(String(td["def_id"])):
				continue
			td["level"] = int(td.get("level", 1))
			td["finish_tier"] = int(td.get("finish_tier", 0))
			td["bonus_atk"] = int(td.get("bonus_atk", 0))
			td["bonus_def"] = int(td.get("bonus_def", 0))
			td["deploy_cost"] = int(td.get("deploy_cost", 0))
			td["cell_idx"] = clampi(int(td.get("cell_idx", 0)), 0, Board6x6.CELL_COUNT - 1)
			td["targeting_mode"] = String(td.get("targeting_mode", "FIRST"))
			td["cooldown"] = float(td.get("cooldown", 0.0))
			td["overclock_timer"] = float(td.get("overclock_timer", 0.0))
			td["overclock_mult"] = float(td.get("overclock_mult", 1.0))
			td["total_dmg"] = float(td.get("total_dmg", 0.0))
			td["hp"] = float(td.get("hp", 200.0))
			td["max_hp"] = float(td.get("max_hp", 200.0))
			td["block_cap"] = int(td.get("block_cap", 0))
			td["hits_taken_nova"] = int(td.get("hits_taken_nova", 0))
			td["hit_flash"] = float(td.get("hit_flash", 0.0))
			td["aim_fx"] = float(td.get("aim_fx", 0.0))
			td["aim_fy"] = float(td.get("aim_fy", 0.0))
			var norm_blocked: Array = []
			for bid in td.get("blocked_enemy_ids", []):
				norm_blocked.append(int(bid))
			td["blocked_enemy_ids"] = norm_blocked
			if typeof(td.get("card_inst", {})) == TYPE_DICTIONARY:
				td["card_inst"] = _normalize_card_dict(td["card_inst"] as Dictionary)
			towers[tid] = td
			max_seen_tid = maxi(max_seen_tid, tid)

	_next_tower_id = maxi(int(state.get("next_tower_id", max_seen_tid + 1)), max_seen_tid + 1)
	_next_enemy_id = maxi(1, int(state.get("next_enemy_id", 1)))
	_next_proj_id = maxi(1, int(state.get("next_proj_id", 1)))

	# Ensure board.tower_ids agrees cleanly with restored towers map
	for i in range(Board6x6.CELL_COUNT):
		var b_tid := int(board.tower_ids[i])
		if b_tid != -1 and not towers.has(b_tid):
			board.tower_ids[i] = -1
	for tid in towers.keys():
		var c_idx := int(towers[tid]["cell_idx"])
		board.tower_ids[c_idx] = int(tid)

	# Restore DeckController with normalized integer UIDs & card stats (never substitute starter deck on corrupt save!)
	deck = DeckController.new()
	deck.rng = rng
	deck.card_defs = card_defs
	deck.legend_defs = legend_defs
	var d_raw: Variant = state.get("deck", null)
	if typeof(d_raw) != TYPE_DICTIONARY:
		return false
	var dd: Dictionary = d_raw
	var norm_deck := {
		"master_deck": _normalize_card_array(dd.get("master_deck", [])),
		"draw_pile": _normalize_card_array(dd.get("draw_pile", [])),
		"hand": _normalize_card_array(dd.get("hand", [])),
		"discard_pile": _normalize_card_array(dd.get("discard_pile", [])),
		"limbo": _normalize_card_array(dd.get("limbo", [])),
		"energy": int(dd.get("energy", DeckController.BASE_ENERGY_PER_WAVE)),
		"max_energy": int(dd.get("max_energy", DeckController.BASE_ENERGY_PER_WAVE)),
		"shift_charges": int(dd.get("shift_charges", DeckController.BASE_SHIFT_CHARGES)),
		"max_shift_charges": int(dd.get("max_shift_charges", DeckController.BASE_SHIFT_CHARGES)),
		"passive_energy_timer": float(dd.get("passive_energy_timer", 0.0)),
		"shifted_this_wave": bool(dd.get("shifted_this_wave", false)),
		"mulligan_used_this_wave": bool(dd.get("mulligan_used_this_wave", false)),
		"next_uid": int(dd.get("next_uid", 1)),
	}
	deck.restore_state(norm_deck)
	if not bool(verify_deck_invariants()["ok"]):
		return false

	# Restore cooldowns & telemetry
	triad_cooldowns.clear()
	var oc_raw: Variant = state.get("overclock_cooldowns", state.get("triad_cooldowns", {}))
	if typeof(oc_raw) == TYPE_DICTIONARY:
		for ok in (oc_raw as Dictionary).keys():
			triad_cooldowns[String(ok)] = float(oc_raw[ok])

	# Defensive sanitization when restoring into WAVE_PREP:
	# - Always clear impossible-in-prep combat artifacts (boss row locks, blocked enemy IDs, shot cooldown, hit flash).
	# - ONLY wipe prep Overclock buff, triad cooldowns, R05 flag & heal Vanguards when coerced from mid-combat!
	var origin_str := String(state.get("checkpoint_origin", ""))
	var coerced_from_combat := (origin_str == "COMBAT_COERCED") or (
		saved_phase != Phase.WAVE_PREP and saved_phase != Phase.DRAFT_REWARD and saved_phase != Phase.RELIC_REWARD
	)
	if phase == Phase.WAVE_PREP:
		board.temp_lock_timers.fill(0.0)
		for tid in towers.keys():
			var td_s: Dictionary = towers[tid]
			td_s["blocked_enemy_ids"] = []
			td_s["cooldown"] = 0.0
			td_s["hit_flash"] = 0.0
		if coerced_from_combat:
			_r05_used_this_wave = false
			triad_cooldowns.clear()
			for tid in towers.keys():
				var td_c: Dictionary = towers[tid]
				td_c["overclock_timer"] = 0.0
				td_c["overclock_mult"] = 1.0
				if String(td_c.get("deploy_slot", "HIGH")) == "PATH":
					td_c["hp"] = float(td_c["max_hp"])

	run_legend_stats.clear()
	var rls_raw: Variant = state.get("run_legend_stats", {})
	if typeof(rls_raw) == TYPE_DICTIONARY:
		for lk in (rls_raw as Dictionary).keys():
			var st: Dictionary = (rls_raw[lk] as Dictionary).duplicate(true)
			st["total_dmg"] = float(st.get("total_dmg", 0.0))
			st["best_finish"] = int(st.get("best_finish", 0))
			st["bonus_atk"] = int(st.get("bonus_atk", 0))
			st["bonus_def"] = int(st.get("bonus_def", 0))
			st["max_lv"] = int(st.get("max_lv", 1))
			run_legend_stats[String(lk)] = st

	telemetry = {}
	var tel_raw: Variant = state.get("telemetry", {})
	if typeof(tel_raw) == TYPE_DICTIONARY:
		telemetry = (tel_raw as Dictionary).duplicate(true)

	career_recorded = {
		"run_counted": false,
		"victory_counted": false,
		"kills": 0,
		"overclocks": 0,
		"shifts": 0,
	}
	var cr_raw: Variant = state.get("career_recorded", {})
	if typeof(cr_raw) == TYPE_DICTIONARY:
		var crd: Dictionary = cr_raw
		career_recorded["run_counted"] = bool(crd.get("run_counted", false))
		career_recorded["victory_counted"] = bool(crd.get("victory_counted", false))
		career_recorded["kills"] = maxi(0, int(crd.get("kills", 0)))
		career_recorded["overclocks"] = maxi(0, int(crd.get("overclocks", 0)))
		career_recorded["shifts"] = maxi(0, int(crd.get("shifts", 0)))
		for int_k in ["seed", "hazard_level", "run_score", "max_core_hp", "build_uses", "shift_uses", "spell_uses", "overclock_triggers", "blocked_shift_attempts", "vanguard_blocks", "vanguard_drags", "vanguard_retreats", "wave_reached", "core_hp_end", "unspent_mana_at_death", "kills_total", "merges_done"]:
			if telemetry.has(int_k):
				telemetry[int_k] = int(telemetry[int_k])
		for flt_k in ["time_to_first_build_sec", "time_to_first_shift_sec", "run_duration_sec"]:
			if telemetry.has(flt_k):
				telemetry[flt_k] = float(telemetry[flt_k])

	enemies.clear()
	projectiles.clear()
	_spawn_queue.clear()
	_undo_stack.clear()
	sim_events.clear()
	wave_elapsed = 0.0
	victory_mvp_candidates.clear()
	_recompute_path_and_conduits()
	_emit("run_restored", { "wave": wave_index, "phase": phase, "seed": rng.master_seed })
	return true
