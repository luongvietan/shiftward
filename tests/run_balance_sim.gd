extends SceneTree
## Headless 300-Run Monte Carlo Balance Simulator for SHIFTWARD v0.4 Legends (3 AI Strategies x 100 Seeds).

const DataRegistryScript = preload("res://src/autoloads/data_registry.gd")

const RUNS_PER_BOT: int = 100
const HAZARD_II_RUNS: int = 50


func _init() -> void:
	print("=== SHIFTWARD v0.4 LEGENDS MONTE CARLO BALANCE SIMULATOR (%d + %d RUNS) ===" % [RUNS_PER_BOT * 3, HAZARD_II_RUNS])
	var data: Dictionary = DataRegistryScript.load_bundle_static()
	var t0 := Time.get_ticks_msec()

	var total_stuck := 0
	var strategies := ["PURE_BUILD", "SHIFT_SPAM", "TACTICAL_OVERCLOCK"]
	print("--- HAZARD 0 (STANDARD) ---")
	for strat in strategies:
		total_stuck += _run_cohort(data, strat, RUNS_PER_BOT, 0, 5000)

	print("--- HAZARD II (HIEM HOA II) ---")
	total_stuck += _run_cohort(data, "TACTICAL_OVERCLOCK", HAZARD_II_RUNS, 2, 19000)

	print("Total simulation wall time: %.2f s | StuckRewardRuns=%d" % [float(Time.get_ticks_msec() - t0) / 1000.0, total_stuck])
	quit(1 if total_stuck > 0 else 0)


func _run_cohort(data: Dictionary, strat: String, count: int, hazard_lv: int, seed_base: int) -> int:
	var wins := 0
	var timeouts := 0
	var stuck_rewards := 0
	var sum_wave := 0.0
	var sum_hp_wins := 0.0
	var sum_shifts := 0.0
	var sum_builds := 0.0
	var sum_oc := 0.0
	var sum_blocks := 0.0
	var max_hp_ref := int(SimEngine.get_hazard_config(hazard_lv)["start_core_hp"])

	for r in range(count):
		var res := _simulate_one_run(data, seed_base + r * 31, strat, hazard_lv)
		if bool(res["victory"]):
			wins += 1
			sum_hp_wins += float(res["core_hp_end"])
		if bool(res.get("_sim_timeout", false)):
			timeouts += 1
		if bool(res.get("_sim_stuck_reward", false)):
			stuck_rewards += 1
		sum_wave += float(res["wave_reached"])
		sum_shifts += float(res["shift_uses"])
		sum_builds += float(res["build_uses"])
		sum_oc += float(res["overclock_triggers"])
		sum_blocks += float(res.get("vanguard_blocks", 0))

	var avg_hp_win := (sum_hp_wins / float(wins)) if wins > 0 else 0.0
	var shift_ratio := (sum_shifts / maxf(1.0, sum_shifts + sum_builds)) * 100.0
	print("  H%d %-18s | WinRate=%5.1f%% | AvgWave=%.2f | AvgWinHP=%4.1f/%d | Deploys=%.1f | Shifts=%.1f (%.1f%%) | OC=%.1f | Blocks=%.1f | Timeouts=%d | Stuck=%d" % [
		hazard_lv, strat, float(wins) / float(count) * 100.0,
		sum_wave / float(count), avg_hp_win, max_hp_ref,
		sum_builds / float(count), sum_shifts / float(count), shift_ratio,
		sum_oc / float(count), sum_blocks / float(count), timeouts, stuck_rewards
	])
	return stuck_rewards


func _simulate_one_run(data: Dictionary, seed_val: int, strat: String, hazard_lv: int = 0) -> Dictionary:
	var sim := SimEngine.new()
	sim.init_with_data(data, seed_val, null, hazard_lv)
	var max_ticks := 30 * 360
	var max_steps := max_ticks + 500
	var ticks := 0
	var steps := 0
	var combat_ai_cooldown := 0.0
	var stuck_reward := false

	while sim.phase != SimEngine.Phase.VICTORY and sim.phase != SimEngine.Phase.DEFEAT and ticks < max_ticks and steps < max_steps:
		steps += 1
		var prev_phase := sim.phase
		match sim.phase:
			SimEngine.Phase.WAVE_PREP:
				_bot_prep_phase(sim, strat)
				sim.start_wave_combat()
				combat_ai_cooldown = 1.6
			SimEngine.Phase.WAVE_COMBAT:
				sim.step(SimEngine.FIXED_DT)
				ticks += 1
				combat_ai_cooldown -= SimEngine.FIXED_DT
				if combat_ai_cooldown <= 0.0:
					_bot_combat_step(sim, strat)
					combat_ai_cooldown = 2.4
			SimEngine.Phase.DRAFT_REWARD:
				_bot_pick_draft(sim, strat)
				if sim.phase == prev_phase:
					stuck_reward = true
					break
			SimEngine.Phase.RELIC_REWARD:
				_bot_pick_relic(sim, strat)
				if sim.phase == prev_phase:
					stuck_reward = true
					break

	sim.drain_events()
	var out: Dictionary = sim.telemetry.duplicate(true)
	out["_sim_timeout"] = (sim.phase != SimEngine.Phase.VICTORY and sim.phase != SimEngine.Phase.DEFEAT and not stuck_reward)
	out["_sim_stuck_reward"] = stuck_reward
	return out


func _bot_pick_relic(sim: SimEngine, strat: String) -> void:
	var offers: Array[String] = sim.current_relic_offers
	if offers.is_empty():
		offers = sim.current_relic_choices
	var prefs: Array[String] = ["R05", "R02", "R07", "R06", "R03", "R04", "R01", "R08"]
	if strat == "PURE_BUILD":
		prefs = ["R03", "R06", "R08", "R04", "R02", "R05", "R07", "R01"]
	elif strat == "SHIFT_SPAM":
		prefs = ["R01", "R07", "R04", "R05", "R02", "R03", "R06", "R08"]
	for p in prefs:
		if offers.has(p):
			sim.pick_relic(p)
			return
	if not offers.is_empty():
		sim.pick_relic(offers[0])


func _bot_prep_phase(sim: SimEngine, strat: String) -> void:
	var high_cells := [
		Board6x6.to_idx(3, 4), Board6x6.to_idx(4, 4), Board6x6.to_idx(4, 3),
		Board6x6.to_idx(1, 3), Board6x6.to_idx(2, 4), Board6x6.to_idx(4, 2),
		Board6x6.to_idx(3, 1), Board6x6.to_idx(2, 1), Board6x6.to_idx(4, 1),
	]
	var path_cells := [
		Board6x6.to_idx(0, 3), Board6x6.to_idx(2, 3), Board6x6.to_idx(3, 3),
		Board6x6.to_idx(1, 4), Board6x6.to_idx(2, 5), Board6x6.to_idx(3, 5),
	]
	if strat == "SHIFT_SPAM":
		_try_deploy_legends(sim, high_cells, path_cells, 1)
		return

	var max_builds := 3 if strat == "PURE_BUILD" else 2
	_try_deploy_legends(sim, high_cells, path_cells, max_builds)
	for c in sim.deck.hand.duplicate():
		var cid := String(c["id"])
		if cid in ["C06", "C08"]:
			sim.play_card_build_or_cast(int(c["uid"]), Board6x6.to_idx(2, 4))
		elif cid == "C10":
			for ci in high_cells:
				if sim.board.tower_ids[ci] != -1 and sim.board.runes[ci] == Board6x6.SlabRune.NONE:
					sim.play_card_build_or_cast(int(c["uid"]), ci)
					break


func _bot_combat_step(sim: SimEngine, strat: String) -> void:
	if sim._count_alive_enemies() == 0:
		return
	var high_cells := [
		Board6x6.to_idx(3, 4), Board6x6.to_idx(4, 4), Board6x6.to_idx(4, 3),
		Board6x6.to_idx(1, 3), Board6x6.to_idx(2, 4), Board6x6.to_idx(4, 2),
		Board6x6.to_idx(2, 1), Board6x6.to_idx(3, 1),
	]
	var path_cells := [Board6x6.to_idx(0, 3), Board6x6.to_idx(2, 3), Board6x6.to_idx(3, 3), Board6x6.to_idx(1, 4)]

	if strat == "PURE_BUILD":
		_try_deploy_legends(sim, high_cells, path_cells, 1)
		_try_cast_damage_spell(sim)
		return

	if strat == "SHIFT_SPAM":
		if sim.deck.shift_charges > 0 and sim.deck.hand.size() > 0:
			for c in sim.deck.hand.duplicate():
				if _try_any_shift(sim, int(c["uid"]), false):
					return
		return

	if sim.deck.shift_charges > 0:
		for c in sim.deck.hand.duplicate():
			if _try_any_shift(sim, int(c["uid"]), true):
				return
	_try_cast_damage_spell(sim)
	_try_deploy_legends(sim, high_cells, path_cells, 1)


func _try_deploy_legends(sim: SimEngine, high_cells: Array, path_cells: Array, max_count: int) -> int:
	var built := 0
	for c in sim.deck.hand.duplicate():
		if built >= max_count:
			break
		var cdef: Dictionary = sim.card_defs[String(c["id"])]
		var cat := String(cdef["category"])
		if cat != "LEGEND" and cat != "TOWER":
			continue
		if sim.deck.energy < sim.deck.get_effective_cost(c):
			continue
		var slot := String(cdef.get("deploy_slot", "HIGH"))
		var cells := path_cells if slot == "PATH" else high_cells
		for ci in cells:
			var res := sim.play_card_build_or_cast(int(c["uid"]), ci)
			if bool(res["ok"]):
				built += 1
				break
	return built


func _try_cast_damage_spell(sim: SimEngine) -> void:
	for c in sim.deck.hand.duplicate():
		var cid := String(c["id"])
		if cid in ["C05", "C07", "C06", "C08"]:
			var target_cell := Board6x6.to_idx(2, 4)
			for e in sim.enemies:
				if bool(e["alive"]):
					target_cell = Board6x6.to_idx(clampi(int(floorf(float(e["fx"]))), 0, 5), clampi(int(floorf(float(e["fy"]))), 0, 5))
					break
			var r := sim.play_card_build_or_cast(int(c["uid"]), target_cell)
			if bool(r["ok"]):
				return
		elif cid == "C09":
			var r := sim.play_card_build_or_cast(int(c["uid"]), Board6x6.to_idx(1, 5))
			if bool(r["ok"]):
				return


func _try_any_shift(sim: SimEngine, card_uid: int, require_overclock: bool) -> bool:
	var h_idx := sim.deck.find_hand_index(card_uid)
	if h_idx == -1:
		return false
	var cdef: Dictionary = sim.card_defs[String(sim.deck.hand[h_idx]["id"])]
	var vec := String(cdef["shift_vector"])
	if vec == "ROW_SLIDE" or vec == "ANY":
		for row: int in [4, 3, 1, 0]:
			for dir: int in [-1, 1]:
				var prev := sim.preview_card_shift(card_uid, SlabShiftEngine.ShiftKind.ROW_SLIDE, row, dir)
				if bool(prev["valid"]) and (not require_overclock or bool(prev["will_overclock"])):
					var r := sim.play_card_shift(card_uid, SlabShiftEngine.ShiftKind.ROW_SLIDE, row, dir)
					if bool(r["ok"]):
						return true
	if vec == "PIVOT_2X2" or vec == "ANY":
		for tl: Vector2i in [Vector2i(3, 3), Vector2i(2, 3), Vector2i(0, 3), Vector2i(3, 0)]:
			for dir: int in [1, -1]:
				var prev := sim.preview_card_shift(card_uid, SlabShiftEngine.ShiftKind.PIVOT_2X2, tl, dir)
				if bool(prev["valid"]) and (not require_overclock or bool(prev["will_overclock"])):
					var r := sim.play_card_shift(card_uid, SlabShiftEngine.ShiftKind.PIVOT_2X2, tl, dir)
					if bool(r["ok"]):
						return true
	return false


func _bot_pick_draft(sim: SimEngine, strat: String) -> void:
	if sim.core_hp <= 7:
		sim.pick_draft_card("SKIP_HEAL")
		return
	var pref := ["L06", "L02", "L04", "L01", "L05", "L03", "C07", "C06", "C05"] if strat != "SHIFT_SPAM" else ["C06", "C08", "L05", "C05"]
	for p in pref:
		for i in range(sim.current_booster_pack.size()):
			if String(sim.current_booster_pack[i]["id"]) == p:
				sim.pick_booster_card(i)
				return
	if not sim.current_booster_pack.is_empty():
		sim.pick_booster_card(0)
	else:
		sim.pick_draft_card("SKIP_HEAL")
