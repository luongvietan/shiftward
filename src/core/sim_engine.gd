class_name SimEngine
extends RefCounted
## Pure Deterministic Simulation Core for SHIFTWARD Prototype v0.1.
## Zero Godot SceneTree/Node dependency — runs identically in live Godot UI, Windows, WebGL, and Headless CI!

enum Phase { WAVE_PREP = 0, WAVE_COMBAT = 1, DRAFT_REWARD = 2, RELIC_REWARD = 3, VICTORY = 4, DEFEAT = 5 }

const FIXED_DT: float = 1.0 / 30.0
const MAX_CORE_HP: int = 15
const MAX_WAVES: int = 5
const OVERCLOCK_BASE_PULSE_DMG: float = 42.0
const KILL_ENERGY_THRESHOLD: int = 7 # Every 7 enemy kills grants +1 Shift Charge (anti-stall + reward active play!)

var rng: SeededRng
var board: Board6x6
var deck: DeckController

# Registries loaded from JSON
var tower_defs: Dictionary = {}
var card_defs: Dictionary = {}
var enemy_defs: Dictionary = {}
var relic_defs: Dictionary = {}
var wave_defs: Array = []
var starter_deck_ids: Array = []

# Run State
var phase: int = Phase.WAVE_PREP
var wave_index: int = 1 # 1..5
var core_hp: int = MAX_CORE_HP
var gold: int = 20
var relics: Array[String] = [] # active relic IDs ("R01", "R02", "R03")
var towers: Dictionary = {} # tower_id -> Dictionary
var enemies: Array[Dictionary] = [] # active enemies
var projectiles: Array[Dictionary] = [] # visual/sim projectiles
var passive_links: Array = []
var tower_conduit_bonuses: Dictionary = {}
var triad_cooldowns: Dictionary = {} # triad_key -> seconds remaining

var dist_field: PackedInt32Array = PackedInt32Array()
var flow_dir: PackedInt32Array = PackedInt32Array()
var current_path: PackedInt32Array = PackedInt32Array()

# Wave spawning
var _spawn_queue: Array[Dictionary] = []
var wave_elapsed: float = 0.0
var total_run_time: float = 0.0
var kills_total: int = 0
var _kills_since_shift_refill: int = 0

# Draft / Relic offers
var current_draft_choices: Array[String] = []
var current_relic_choices: Array[String] = []

# Plan-phase Undo stack
var _undo_stack: Array[Dictionary] = []

# Event log drained by View layer every frame
var sim_events: Array[Dictionary] = []

# Telemetry counters (7_DAY_PROTOTYPE.md exact metrics)
var telemetry: Dictionary = {}

var _next_tower_id: int = 1
var _next_enemy_id: int = 1
var _next_proj_id: int = 1


func init_with_data(data_bundle: Dictionary, seed_val: int = 20261218) -> void:
	tower_defs = data_bundle["towers"]
	card_defs = data_bundle["cards"]
	enemy_defs = data_bundle["enemies"]
	relic_defs = data_bundle["relics"]
	wave_defs = data_bundle["waves"]
	starter_deck_ids = data_bundle["starter_deck"]
	start_new_run(seed_val)


func start_new_run(seed_val: int = 20261218) -> void:
	rng = SeededRng.new(seed_val)
	board = Board6x6.new()
	deck = DeckController.new()
	deck.setup(rng, card_defs, starter_deck_ids)

	phase = Phase.WAVE_PREP
	wave_index = 1
	core_hp = MAX_CORE_HP
	gold = 20
	relics.clear()
	towers.clear()
	enemies.clear()
	projectiles.clear()
	triad_cooldowns.clear()
	_spawn_queue.clear()
	_undo_stack.clear()
	sim_events.clear()
	current_draft_choices.clear()
	current_relic_choices.clear()

	wave_elapsed = 0.0
	total_run_time = 0.0
	kills_total = 0
	_kills_since_shift_refill = 0
	_next_tower_id = 1
	_next_enemy_id = 1
	_next_proj_id = 1

	telemetry = {
		"seed": seed_val,
		"time_to_first_build_sec": -1.0,
		"time_to_first_shift_sec": -1.0,
		"build_uses": 0,
		"shift_uses": 0,
		"spell_uses": 0,
		"overclock_triggers": 0,
		"blocked_shift_attempts": 0,
		"wave_reached": 1,
		"victory": false,
		"core_hp_end": MAX_CORE_HP,
		"unspent_mana_at_death": 0,
		"run_duration_sec": 0.0,
		"kills_total": 0,
		"merges_done": 0,
	}

	# Pre-placed 2 starter towers matching 12_UI_UX_SPECIFICATION.md 90s tutorial:
	# Arc Pylon (VOLT) @ (1,3) + Frost Spire (CRYO) @ (2,4)
	# Building Ember Ballista (PYRO) @ (3,4) -> Immediate Conduit; Sliding Row 4 LEFT (-1) -> INSTANT L-TRIAD OVERCLOCK x3!
	_place_tower_internal("T04", Board6x6.to_idx(1, 3), 1)
	_place_tower_internal("T07", Board6x6.to_idx(2, 4), 1)

	_recompute_path_and_conduits()
	deck.start_wave_hand(has_relic("R01"), wave_index)
	_emit("run_started", { "seed": seed_val, "wave": wave_index })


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


func _place_tower_internal(tower_def_id: String, cell_idx: int, level: int = 1) -> int:
	var tdef: Dictionary = tower_defs[tower_def_id]
	var tid := _next_tower_id
	_next_tower_id += 1
	towers[tid] = {
		"id": tid,
		"def_id": tower_def_id,
		"name": String(tdef["name"]),
		"tag": String(tdef["tag"]),
		"color": String(tdef["color"]),
		"level": level,
		"cell_idx": cell_idx,
		"cooldown": 0.0,
		"overclock_timer": 0.0,
		"overclock_mult": 1.0,
		"total_dmg": 0.0,
	}
	board.tower_ids[cell_idx] = tid
	return tid


func _get_live_enemy_cells() -> PackedInt32Array:
	var arr := PackedInt32Array()
	for e in enemies:
		if bool(e["alive"]):
			var ex := clampi(int(floor(float(e["fx"]))), 0, Board6x6.SIZE - 1)
			var ey := clampi(int(floor(float(e["fy"]))), 0, Board6x6.SIZE - 1)
			arr.append(Board6x6.to_idx(ex, ey))
	return arr


func _recompute_path_and_conduits() -> void:
	var bfs := BfsPathValidator.validate_and_build_flow(board, _get_live_enemy_cells())
	if bool(bfs["valid"]):
		dist_field = bfs["dist"]
		flow_dir = bfs["flow_dir"]
		current_path = bfs["path"]
	var cond := OverclockSolver.compute_passive_conduits(board, towers, has_relic("R03"))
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
	_recompute_path_and_conduits()
	_emit("undo_applied", {})
	return true


# ==============================================================================
# PLAYER COMMANDS: BUILD / SPELL / RUNE / SHIFT / WAVE / DRAFT / RELIC
# ==============================================================================

func can_build_card_at(card_uid: int, cell_idx: int) -> Dictionary:
	if phase != Phase.WAVE_PREP and phase != Phase.WAVE_COMBAT:
		return { "ok": false, "reason": "WRONG_PHASE" }
	var h_idx := deck.find_hand_index(card_uid)
	if h_idx == -1:
		return { "ok": false, "reason": "CARD_NOT_IN_HAND" }
	var cdef: Dictionary = card_defs[String(deck.hand[h_idx]["id"])]
	var cost := int(cdef["energy_cost"])
	if deck.energy < cost:
		return { "ok": false, "reason": "LOW_ENERGY" }
	if cell_idx < 0 or cell_idx >= Board6x6.CELL_COUNT:
		return { "ok": false, "reason": "OUT_OF_BOUNDS" }

	var cat := String(cdef["category"])
	if cat == "TOWER":
		if board.kinds[cell_idx] != Board6x6.SlabKind.FOUNDATION:
			return { "ok": false, "reason": "NEED_FOUNDATION" }
		if board.temp_lock_timers[cell_idx] > 0.0:
			return { "ok": false, "reason": "SLAB_LOCKED" }
		var existing_tid := board.tower_ids[cell_idx]
		if existing_tid == -1:
			return { "ok": true, "mode": "BUILD", "merge": false }
		var existing: Dictionary = towers[existing_tid]
		if String(existing["def_id"]) == String(cdef["build_tower_id"]) and int(existing["level"]) < 3:
			return { "ok": true, "mode": "MERGE", "merge": true, "next_level": int(existing["level"]) + 1 }
		return { "ok": false, "reason": "OCCUPIED" }
	elif cat == "SLAB_RUNE":
		var want_slab := String(cdef.get("target_slab", "PATH"))
		var kind_ok := (want_slab == "PATH" and board.kinds[cell_idx] == Board6x6.SlabKind.PATH) \
			or (want_slab == "FOUNDATION" and board.kinds[cell_idx] == Board6x6.SlabKind.FOUNDATION)
		if not kind_ok:
			return { "ok": false, "reason": "WRONG_SLAB_TYPE" }
		return { "ok": true, "mode": "RUNE", "merge": false }
	else:
		# SPELL / WARDEN_SIG can be cast on any board cell
		return { "ok": true, "mode": "SPELL", "merge": false }


func play_card_build_or_cast(card_uid: int, cell_idx: int) -> Dictionary:
	var chk := can_build_card_at(card_uid, cell_idx)
	if not bool(chk["ok"]):
		return chk

	var h_idx := deck.find_hand_index(card_uid)
	var cid := String(deck.hand[h_idx]["id"])
	var cdef: Dictionary = card_defs[cid]
	var cat := String(cdef["category"])

	# Allow undo in prep phase unless spell draws random cards
	var is_draw_spell := cat == "SPELL" and String(cdef.get("spell_effect", {}).get("type", "")) == "DRAW_CARDS"
	if phase == Phase.WAVE_PREP and not is_draw_spell:
		_push_undo_snapshot()
	elif is_draw_spell:
		_undo_stack.clear()

	deck.energy -= int(cdef["energy_cost"])
	deck.discard_from_hand(card_uid)

	if cat == "TOWER":
		if float(telemetry["time_to_first_build_sec"]) < 0.0:
			telemetry["time_to_first_build_sec"] = total_run_time
		telemetry["build_uses"] = int(telemetry["build_uses"]) + 1
		if bool(chk["merge"]):
			var tid := board.tower_ids[cell_idx]
			towers[tid]["level"] = int(towers[tid]["level"]) + 1
			telemetry["merges_done"] = int(telemetry["merges_done"]) + 1
			_recompute_path_and_conduits()
			_emit("tower_merged", { "tower_id": tid, "cell_idx": cell_idx, "level": towers[tid]["level"], "tag": towers[tid]["tag"] })
		else:
			var tid := _place_tower_internal(String(cdef["build_tower_id"]), cell_idx, 1)
			_recompute_path_and_conduits()
			_emit("tower_built", { "tower_id": tid, "cell_idx": cell_idx, "def_id": cdef["build_tower_id"], "tag": towers[tid]["tag"] })
	elif cat == "SLAB_RUNE":
		telemetry["spell_uses"] = int(telemetry["spell_uses"]) + 1
		var rtype := String(cdef.get("rune_type", "OIL"))
		board.runes[cell_idx] = Board6x6.SlabRune.OIL if rtype == "OIL" else Board6x6.SlabRune.HASTE
		_emit("rune_applied", { "cell_idx": cell_idx, "rune": rtype })
	else:
		telemetry["spell_uses"] = int(telemetry["spell_uses"]) + 1
		_execute_spell(cdef, cell_idx)

	return { "ok": true, "mode": chk["mode"] }


func _execute_spell(cdef: Dictionary, cell_idx: int) -> void:
	var eff: Dictionary = cdef.get("spell_effect", {})
	var etype := String(eff.get("type", ""))
	match etype:
		"ROW_BLAST":
			var row := cell_idx / Board6x6.SIZE
			var dmg := float(eff.get("damage", 28.0))
			var hit_count := 0
			for e in enemies:
				if bool(e["alive"]) and int(floor(float(e["fy"]))) == row:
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
			var pulse := float(eff.get("pulse_dmg", 22.0))
			var extended := 0
			for tid in towers.keys():
				var t: Dictionary = towers[tid]
				if float(t["overclock_timer"]) > 0.0:
					t["overclock_timer"] = float(t["overclock_timer"]) + ext
					extended += 1
					_pulse_damage_around_cell(int(t["cell_idx"]), 1.8, pulse, "VOLT")
			if extended == 0:
				# Fallback if no Overclock active: zap enemies around clicked cell so card is never dead!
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
	var cdef: Dictionary = card_defs[String(deck.hand[h_idx]["id"])]
	var expected_vec := String(cdef["shift_vector"])
	if (expected_vec == "ROW_SLIDE" and kind != SlabShiftEngine.ShiftKind.ROW_SLIDE) \
		or (expected_vec == "PIVOT_2X2" and kind != SlabShiftEngine.ShiftKind.PIVOT_2X2):
		return { "valid": false, "reason": "WRONG_SHIFT_VECTOR" }
	if deck.shift_charges <= 0:
		return { "valid": false, "reason": "NO_SHIFT_CHARGES" }
	var ignore_heat := String(cdef.get("shift_bonus", {}).get("type", "")) == "FREE_HEAT"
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
	var cdef: Dictionary = card_defs[String(deck.hand[h_idx]["id"])]
	var ignore_heat := String(cdef.get("shift_bonus", {}).get("type", "")) == "FREE_HEAT"

	# Pay Shift Charge + any Heated Extra Energy (burning the card itself costs 0 base Energy!)
	deck.shift_charges -= 1
	deck.energy -= int(prev["extra_energy"])
	deck.shifted_this_wave = true
	deck.discard_from_hand(card_uid)

	# Execute board transform
	var apply_res := SlabShiftEngine.check_and_apply_on_board(board, kind, target, dir)
	var remap: Dictionary = apply_res["cell_remap"]
	var wrapped: Dictionary = apply_res["wrapped_old_cells"]

	# Update Tower cell_idx
	for tid in towers.keys():
		var old_c := int(towers[tid]["cell_idx"])
		if remap.has(old_c):
			towers[tid]["cell_idx"] = int(remap[old_c])

	# Update Live Enemy positions cleanly with zero wall-clipping
	for e in enemies:
		if not bool(e["alive"]):
			continue
		var ex := clampi(int(floor(float(e["fx"]))), 0, Board6x6.SIZE - 1)
		var ey := clampi(int(floor(float(e["fy"]))), 0, Board6x6.SIZE - 1)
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

	# Add axis heat (unless FREE_HEAT card)
	if not ignore_heat:
		match kind:
			SlabShiftEngine.ShiftKind.ROW_SLIDE:
				board.add_row_heat(int(target))
			SlabShiftEngine.ShiftKind.COL_SLIDE:
				board.add_col_heat(int(target))
			SlabShiftEngine.ShiftKind.PIVOT_2X2:
				board.add_pivot_heat(target as Vector2i)

	# Apply Shift Bonus Effect on enemies in shifted cells
	_apply_shift_card_bonus(cdef, remap)

	# Recompute flow field & passive conduits
	_recompute_path_and_conduits()

	# Telemetry
	if float(telemetry["time_to_first_shift_sec"]) < 0.0:
		telemetry["time_to_first_shift_sec"] = total_run_time
	telemetry["shift_uses"] = int(telemetry["shift_uses"]) + 1

	# Emit Slab Shift event BEFORE Overclock event so view plays slide -> snap -> overclock boom!
	_emit("slab_shifted", {
		"kind": kind,
		"target": target,
		"dir": dir,
		"cell_remap": remap,
		"wrapped_old_cells": wrapped,
		"card_id": String(cdef["id"]),
	})

	# Check and trigger Faultline Overclock!
	if bool(prev["will_overclock"]):
		var oc_tids: Array = prev["overclock_tower_ids"]
		var oc_cells: PackedInt32Array = prev["overclock_cells"]
		var oc_mult := float(prev["overclock_mult"])
		for tk in prev["overclock_triad_keys"]:
			triad_cooldowns[String(tk)] = OverclockSolver.TRIAD_COOLDOWN
		for tid in oc_tids:
			if towers.has(tid):
				towers[tid]["overclock_timer"] = OverclockSolver.OVERCLOCK_DURATION
				towers[tid]["overclock_mult"] = maxf(float(towers[tid]["overclock_mult"]), oc_mult)
		telemetry["overclock_triggers"] = int(telemetry["overclock_triggers"]) + 1

		# Faultline Pulse AOE damage around overclocked triad (+R02 Amber Capacitor bonus!)
		var pulse_dmg := OVERCLOCK_BASE_PULSE_DMG + (24.0 if has_relic("R02") else 0.0)
		if has_relic("R02"):
			gold += 6
		for ci in oc_cells:
			_pulse_damage_around_cell(ci, 1.75, pulse_dmg, "VOLT", true)

		_emit("overclock_triggered", {
			"tower_ids": oc_tids,
			"cells": oc_cells,
			"multiplier": oc_mult,
			"pulse_dmg": pulse_dmg,
			"amber_bonus": has_relic("R02"),
		})

	return { "ok": true, "overclock": bool(prev["will_overclock"]), "overclock_mult": float(prev["overclock_mult"]) }


func _apply_shift_card_bonus(cdef: Dictionary, remap: Dictionary) -> void:
	var sb: Dictionary = cdef.get("shift_bonus", {})
	var btype := String(sb.get("type", ""))
	if btype == "" or btype == "FREE_HEAT":
		return
	var dest_cells: Dictionary = {}
	for v in remap.values():
		dest_cells[int(v)] = true
	for e in enemies:
		if not bool(e["alive"]):
			continue
		var ex := clampi(int(floor(float(e["fx"]))), 0, Board6x6.SIZE - 1)
		var ey := clampi(int(floor(float(e["fy"]))), 0, Board6x6.SIZE - 1)
		var e_idx := Board6x6.to_idx(ex, ey)
		var in_zone := dest_cells.has(e_idx)
		if not in_zone and (btype == "PIVOT_SLOW" or btype == "PIVOT_DMG"):
			# Include 1-tile halo around 2x2 pivot
			for d_idx in dest_cells.keys():
				var dc := Board6x6.from_idx(int(d_idx))
				if absi(dc.x - ex) <= 1 and absi(dc.y - ey) <= 1:
					in_zone = true
					break
		if not in_zone:
			continue
		match btype:
			"LINE_DMG", "PIVOT_DMG":
				_apply_direct_damage(e, float(sb.get("value", 10.0)), "KINETIC", 0.3, false)
			"LINE_SHOCK":
				e["shock_timer"] = maxf(float(e.get("shock_timer", 0.0)), float(sb.get("duration", 2.5)))
			"PIVOT_SLOW":
				e["slow_timer"] = maxf(float(e.get("slow_timer", 0.0)), float(sb.get("duration", 2.5)))
				e["slow_pct"] = maxf(float(e.get("slow_pct", 0.0)), 0.35)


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
	var wdef: Dictionary = wave_defs[clampi(w_num - 1, 0, wave_defs.size() - 1)]
	for grp in wdef["groups"]:
		var eid := String(grp["enemy_id"])
		var cnt := int(grp["count"])
		var interval := float(grp["interval"])
		var delay := float(grp["delay"])
		for i in range(cnt):
			_spawn_queue.append({
				"time": delay + float(i) * interval,
				"enemy_id": eid,
			})
	_spawn_queue.sort_custom(func(a, b): return float(a["time"]) < float(b["time"]))


func pick_draft_card(card_id: String) -> bool:
	if phase != Phase.DRAFT_REWARD:
		return false
	if card_id == "SKIP_HEAL":
		core_hp = mini(MAX_CORE_HP, core_hp + 2)
		gold += 15
		_emit("draft_skipped", { "hp": core_hp, "gold": gold })
	else:
		if not current_draft_choices.has(card_id):
			return false
		deck.add_card_to_master(card_id)
		# Also add immediately into discard so it enters next shuffle right away!
		deck.discard_pile.append(deck.master_deck.back().duplicate())
		_emit("draft_picked", { "card_id": card_id })

	current_draft_choices.clear()
	# After Wave 3, grant 1-of-3 Relic Reward!
	if wave_index == 3 and relics.is_empty():
		phase = Phase.RELIC_REWARD
		current_relic_choices = ["R01", "R02", "R03"]
		_emit("relic_offer_ready", { "choices": current_relic_choices })
		return true

	_advance_to_next_wave_prep()
	return true


func pick_relic(relic_id: String) -> bool:
	if phase != Phase.RELIC_REWARD:
		return false
	if not relic_defs.has(relic_id):
		return false
	relics.append(relic_id)
	current_relic_choices.clear()
	_recompute_path_and_conduits()
	_emit("relic_picked", { "relic_id": relic_id })
	_advance_to_next_wave_prep()
	return true


func _advance_to_next_wave_prep() -> void:
	wave_index += 1
	telemetry["wave_reached"] = maxi(int(telemetry["wave_reached"]), wave_index)
	board.cool_all_axes()
	triad_cooldowns.clear()
	for tid in towers.keys():
		towers[tid]["overclock_timer"] = 0.0
		towers[tid]["overclock_mult"] = 1.0
		towers[tid]["cooldown"] = 0.0
	phase = Phase.WAVE_PREP
	deck.start_wave_hand(has_relic("R01"), wave_index)
	_recompute_path_and_conduits()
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

	# Decay Triad cooldowns
	var exp_keys: Array[String] = []
	for k in triad_cooldowns.keys():
		triad_cooldowns[k] = float(triad_cooldowns[k]) - dt
		if float(triad_cooldowns[k]) <= 0.0:
			exp_keys.append(k)
	for k in exp_keys:
		triad_cooldowns.erase(k)

	# Passive mid-wave Energy regeneration
	var regen := deck.tick_combat_regen(dt)
	if int(regen["gained_energy"]) > 0:
		_emit("energy_regen", { "energy": deck.energy, "drew": not Dictionary(regen["drew_card"]).is_empty() })

	# Anti-Stall Fast-Forward: if board has 0 live enemies and next spawn is >1.2s away, pull it closer!
	if _count_alive_enemies() == 0 and _spawn_queue.size() > 0:
		var next_t := float(_spawn_queue[0]["time"])
		if next_t - wave_elapsed > 1.2:
			wave_elapsed = next_t - 0.55

	# Spawn due enemies
	while _spawn_queue.size() > 0 and float(_spawn_queue[0]["time"]) <= wave_elapsed:
		var item: Dictionary = _spawn_queue.pop_front()
		_spawn_enemy(String(item["enemy_id"]))

	# Tick enemies (movement + status DOT + boss slam + core reach)
	_tick_enemies(dt)
	if phase == Phase.DEFEAT:
		return

	# Tick towers (overclock timer + firing)
	_tick_towers(dt)

	# Tick visual projectiles
	_tick_projectiles(dt)

	# Check Wave Clear
	if _spawn_queue.is_empty() and _count_alive_enemies() == 0:
		projectiles.clear()
		if wave_index >= MAX_WAVES:
			phase = Phase.VICTORY
			telemetry["victory"] = true
			telemetry["core_hp_end"] = core_hp
			telemetry["kills_total"] = kills_total
			_emit("run_victory", { "core_hp": core_hp, "kills": kills_total })
		else:
			phase = Phase.DRAFT_REWARD
			current_draft_choices = deck.generate_draft_choices(wave_index)
			_emit("wave_cleared", { "wave": wave_index, "choices": current_draft_choices })


func _spawn_enemy(enemy_id: String) -> void:
	var edef: Dictionary = enemy_defs[enemy_id]
	var wdef: Dictionary = wave_defs[clampi(wave_index - 1, 0, wave_defs.size() - 1)]
	var hp_mult: float = float(wdef.get("hp_mult", 1.0))
	var scaled_hp: float = floor(float(edef["max_hp"]) * hp_mult)
	var eid := _next_enemy_id
	_next_enemy_id += 1
	var e := {
		"id": eid,
		"def_id": enemy_id,
		"name": String(edef["name"]),
		"hp": scaled_hp,
		"max_hp": scaled_hp,
		"speed": float(edef["speed"]),
		"armor": float(edef["armor"]),
		"core_damage": int(edef["core_damage"]),
		"gold_reward": int(edef["gold_reward"]),
		"color": String(edef["color"]),
		"radius": float(edef["radius"]),
		"shape": String(edef["shape"]),
		"is_boss": bool(edef.get("is_boss", false)),
		"slam_done": false,
		"slam_telegraph": 0.0,
		"slam_target_row": -1,
		"fx": float(Board6x6.SPAWN_CELL.x) + 0.5,
		"fy": float(Board6x6.SPAWN_CELL.y) + 0.5,
		"alive": true,
		"burn_stacks": 0.0,
		"burn_tick_timer": 0.5,
		"slow_timer": 0.0,
		"slow_pct": 0.0,
		"shock_timer": 0.0,
		"oil_timer": 0.0,
		"disorient_timer": 0.0,
		"hit_flash": 0.0,
		"bob_phase": rng.randf("combat") * TAU,
	}
	enemies.append(e)
	_emit("enemy_spawned", { "enemy_id": eid, "def_id": enemy_id, "is_boss": e["is_boss"] })


func _tick_enemies(dt: float) -> void:
	var goal_fx := float(Board6x6.GOAL_CELL.x) + 0.5
	var goal_fy := float(Board6x6.GOAL_CELL.y) + 0.5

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
		if float(e["shock_timer"]) > 0.0:
			e["shock_timer"] = maxf(0.0, float(e["shock_timer"]) - dt)
		if float(e["oil_timer"]) > 0.0:
			e["oil_timer"] = maxf(0.0, float(e["oil_timer"]) - dt)
		if float(e["disorient_timer"]) > 0.0:
			e["disorient_timer"] = maxf(0.0, float(e["disorient_timer"]) - dt)

		# Check Oil Slab underfoot
		var cx := clampi(int(floor(float(e["fx"]))), 0, Board6x6.SIZE - 1)
		var cy := clampi(int(floor(float(e["fy"]))), 0, Board6x6.SIZE - 1)
		var c_idx := Board6x6.to_idx(cx, cy)
		if board.runes[c_idx] == Board6x6.SlabRune.OIL:
			e["oil_timer"] = 3.5

		# Burn DOT (ticks every 0.5s: 1.5 * stacks)
		if float(e["burn_stacks"]) > 0.0:
			e["burn_tick_timer"] = float(e["burn_tick_timer"]) - dt
			if float(e["burn_tick_timer"]) <= 0.0:
				e["burn_tick_timer"] = 0.5
				var burn_dmg := 1.5 * float(e["burn_stacks"])
				if float(e["oil_timer"]) > 0.0:
					burn_dmg *= 1.35
				_apply_direct_damage(e, burn_dmg, "PYRO", 0.5, false, true)
				var decay := maxf(1.0, floor(float(e["burn_stacks"]) * 0.25))
				e["burn_stacks"] = maxf(0.0, float(e["burn_stacks"]) - decay)
				if not bool(e["alive"]):
					continue

		# Boss Anchor Brute 50% HP Row-Lock Slam Telegraph (2.0s telegraph -> 4.0s row lock!)
		if bool(e["is_boss"]) and not bool(e["slam_done"]):
			if float(e["slam_telegraph"]) > 0.0:
				e["slam_telegraph"] = float(e["slam_telegraph"]) - dt
				if float(e["slam_telegraph"]) <= 0.0:
					e["slam_done"] = true
					var lock_row := int(e["slam_target_row"])
					board.lock_row_temporarily(lock_row, 4.0)
					_emit("boss_row_locked", { "row": lock_row, "duration": 4.0, "enemy_id": e["id"] })
			elif float(e["hp"]) <= float(e["max_hp"]) * 0.5:
				var pick_row := 4 if cy != 4 else 3
				e["slam_target_row"] = pick_row
				e["slam_telegraph"] = 2.0
				_emit("boss_slam_telegraph", { "row": pick_row, "enemy_id": e["id"] })

		# Flow-Field Steering Movement
		var spd := float(e["speed"])
		var slow_mult := 1.0 - minf(0.55, float(e["slow_pct"]) + (0.20 if float(e["oil_timer"]) > 0.0 else 0.0))
		if float(e["disorient_timer"]) > 0.0:
			slow_mult *= 0.45
		var move_dist := spd * slow_mult * dt

		# Determine target waypoint (center of next flow cell or current cell center first)
		var fdir := flow_dir[c_idx] if c_idx < flow_dir.size() else -1
		var target_x := goal_fx
		var target_y := goal_fy
		if fdir >= 0 and fdir <= 3:
			var dv: Vector2i = BfsPathValidator.DIR_VECS[fdir]
			var nx := cx + dv.x
			var ny := cy + dv.y
			# Smooth center-steering: align perpendicular axis slightly toward corridor center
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

		# Check Bastion Core arrival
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
				_emit("run_defeat", { "wave": wave_index, "kills": kills_total })
				return


func _tick_towers(dt: float) -> void:
	for tid in towers.keys():
		var t: Dictionary = towers[tid]
		var tdef: Dictionary = tower_defs[String(t["def_id"])]
		var c_idx := int(t["cell_idx"])
		var tc := Board6x6.from_idx(c_idx)
		var tfx := float(tc.x) + 0.5
		var tfy := float(tc.y) + 0.5

		if float(t["overclock_timer"]) > 0.0:
			t["overclock_timer"] = maxf(0.0, float(t["overclock_timer"]) - dt)
			if float(t["overclock_timer"]) <= 0.0:
				t["overclock_mult"] = 1.0

		t["cooldown"] = float(t["cooldown"]) - dt
		if float(t["cooldown"]) > 0.0:
			continue

		var rng_tiles := float(tdef["range"]) + (0.25 if int(t["level"]) >= 3 else 0.0)
		var target := _find_best_enemy_in_range(tfx, tfy, rng_tiles)
		if target.is_empty():
			continue

		var bonus: Dictionary = tower_conduit_bonuses.get(tid, {})
		var level := int(t["level"])
		var lv_dmg_mult := 1.0 + 0.42 * float(level - 1)
		var as_bonus := float(bonus.get("as_pct", 0.0)) + (0.28 if board.runes[c_idx] == Board6x6.SlabRune.HASTE else 0.0)
		var oc_as_mult := 1.42 if float(t["overclock_timer"]) > 0.0 else 1.0
		var eff_rate := float(tdef["attack_rate"]) * (1.0 + as_bonus) * oc_as_mult
		t["cooldown"] = 1.0 / maxf(0.2, eff_rate)

		# Effective Damage Calculation (6-Phase Pipeline)
		var base_dmg := float(tdef["damage"]) * lv_dmg_mult
		var tag := String(t["tag"])
		var oc_mult := float(t["overclock_mult"]) if float(t["overclock_timer"]) > 0.0 else 1.0
		var eff_pierce := clampf(float(tdef.get("armor_pierce", 0.0)) + (0.45 if oc_mult > 1.01 else 0.0), 0.0, 1.0)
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

		# Spawn visual projectile & apply hit (instant for VOLT lightning, fast travel visual)
		_spawn_projectile(tid, tag, tfx, tfy, float(target["fx"]), float(target["fy"]), String(t["color"]), is_oc)
		_apply_direct_damage(target, final_dmg, tag, float(tdef.get("armor_pierce", 0.0)), is_oc, false, true)
		t["total_dmg"] = float(t["total_dmg"]) + final_dmg

		# Statuses from tower + adjacent conduit inheritance
		var burn_add := int(tdef.get("burn_stacks", 0)) + int(bonus.get("bonus_burn", 0))
		if burn_add > 0 and bool(target["alive"]):
			target["burn_stacks"] = float(target["burn_stacks"]) + float(burn_add)
		var slow_p := float(tdef.get("slow_pct", 0.0))
		if slow_p > 0.0 and bool(target["alive"]):
			target["slow_timer"] = maxf(float(target["slow_timer"]), 2.5)
			target["slow_pct"] = maxf(float(target["slow_pct"]), slow_p)

		# Splash AOE (PYRO / CRYO / KINETIC)
		var splash_r := float(tdef.get("splash_radius", 0.0))
		if splash_r > 0.0:
			var tx := float(target["fx"])
			var ty := float(target["fy"])
			for other in enemies:
				if not bool(other["alive"]) or int(other["id"]) == int(target["id"]):
					continue
				var d := sqrt(pow(float(other["fx"]) - tx, 2) + pow(float(other["fy"]) - ty, 2))
				if d <= splash_r:
					var sp_dmg := maxf(1.0, floor(final_dmg * 0.55))
					_apply_direct_damage(other, sp_dmg, tag, float(tdef.get("armor_pierce", 0.0)), is_oc, false, true)
					if burn_add > 0 and bool(other["alive"]):
						other["burn_stacks"] = float(other["burn_stacks"]) + float(maxi(1, burn_add / 2))
					if slow_p > 0.0 and bool(other["alive"]):
						other["slow_timer"] = maxf(float(other["slow_timer"]), 2.2)
						other["slow_pct"] = maxf(float(other["slow_pct"]), slow_p)

		# Chain Lightning bounces (VOLT + VOLT Conduit inheritance!)
		var bounces := int(tdef.get("chain_bounces", 0)) + int(bonus.get("bonus_chain", 0))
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
				t["total_dmg"] = float(t["total_dmg"]) + float(c_calc["damage"])
				last_x = float(nxt["fx"])
				last_y = float(nxt["fy"])

		_emit("tower_fired", { "tower_id": tid, "tag": tag, "cell_idx": c_idx, "is_overclock": is_oc })


func _find_best_enemy_in_range(fx: float, fy: float, max_range: float) -> Dictionary:
	## Targets enemy closest to Bastion Core (smallest BFS distance) within range!
	var best: Dictionary = {}
	var best_dist_to_goal := 9999.0
	for e in enemies:
		if not bool(e["alive"]):
			continue
		var d := sqrt(pow(float(e["fx"]) - fx, 2) + pow(float(e["fy"]) - fy, 2))
		if d <= max_range:
			var ex := clampi(int(floor(float(e["fx"]))), 0, Board6x6.SIZE - 1)
			var ey := clampi(int(floor(float(e["fy"]))), 0, Board6x6.SIZE - 1)
			var idx := Board6x6.to_idx(ex, ey)
			var dg := float(dist_field[idx]) if idx < dist_field.size() else 99.0
			if dg < best_dist_to_goal:
				best_dist_to_goal = dg
				best = e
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
	already_mitigated: bool = false
) -> void:
	if not bool(e["alive"]):
		return
	var final_d := dmg
	if not already_mitigated:
		var eff_armor := maxf(0.0, float(e.get("armor", 0.0)) * (1.0 - armor_pierce))
		var k_arm := 100.0 / (100.0 + eff_armor * 2.5)
		final_d = maxf(1.0, floor(dmg * k_arm))
	e["hp"] = float(e["hp"]) - final_d
	e["hit_flash"] = 0.09
	_emit("enemy_damaged", {
		"enemy_id": e["id"], "fx": e["fx"], "fy": e["fy"],
		"damage": int(final_d), "tag": tag, "is_overclock": is_overclock, "is_dot": is_dot,
	})
	if float(e["hp"]) <= 0.0:
		e["alive"] = false
		gold += int(e["gold_reward"])
		kills_total += 1
		_kills_since_shift_refill += 1
		var gained_shift := false
		if _kills_since_shift_refill >= KILL_ENERGY_THRESHOLD:
			_kills_since_shift_refill -= KILL_ENERGY_THRESHOLD
			if deck.shift_charges < deck.max_shift_charges + 1:
				deck.shift_charges += 1
				gained_shift = true
		_emit("enemy_killed", {
			"enemy_id": e["id"], "fx": e["fx"], "fy": e["fy"],
			"color": e["color"], "is_boss": e["is_boss"],
			"gold": e["gold_reward"], "gained_shift": gained_shift,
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
