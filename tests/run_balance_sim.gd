extends SceneTree
## Headless 300-Run Monte Carlo Balance Simulator (3 AI Strategies x 100 Seeds).
## Verifies Day 5 Balance Spec (7_DAY_PROTOTYPE.md):
##   1. PureBuildBot (never shifts) struggles / loses on W4-W5!
##   2. ShiftSpamBot (spams shifts without building enough) gets checked by Heated Axis!
##   3. TacticalOverclockBot (builds + triggers Overclock x3 + merges) wins 65%-90% with tense HP!

const DataRegistryScript = preload("res://src/autoloads/data_registry.gd")

const RUNS_PER_BOT: int = 100


func _init() -> void:
	print("=== SHIFTWARD HEADLESS MONTE CARLO BALANCE SIMULATOR (%d RUNS) ===" % (RUNS_PER_BOT * 3))
	var data: Dictionary = DataRegistryScript.load_bundle_static()
	var t0 := Time.get_ticks_msec()

	var strategies := ["PURE_BUILD", "SHIFT_SPAM", "TACTICAL_OVERCLOCK"]
	for strat in strategies:
		var wins := 0
		var sum_wave := 0.0
		var sum_hp := 0.0
		var sum_hp_wins := 0.0
		var sum_shifts := 0.0
		var sum_builds := 0.0
		var sum_oc := 0.0
		var sum_blocked := 0.0

		for r in range(RUNS_PER_BOT):
			var res := _simulate_one_run(data, 5000 + r * 31, strat)
			if bool(res["victory"]):
				wins += 1
				sum_hp_wins += float(res["core_hp_end"])
			sum_wave += float(res["wave_reached"])
			sum_hp += float(res["core_hp_end"])
			sum_shifts += float(res["shift_uses"])
			sum_builds += float(res["build_uses"])
			sum_oc += float(res["overclock_triggers"])
			sum_blocked += float(res["blocked_shift_attempts"])

		var avg_hp_win := (sum_hp_wins / float(wins)) if wins > 0 else 0.0
		var shift_ratio := (sum_shifts / maxf(1.0, sum_shifts + sum_builds)) * 100.0
		print("  %-20s | WinRate=%5.1f%% | AvgWave=%.2f | AvgWinHP=%4.1f/15 | Builds=%.1f | Shifts=%.1f (%.1f%%) | Overclocks=%.1f" % [
			strat, float(wins) / float(RUNS_PER_BOT) * 100.0,
			sum_wave / float(RUNS_PER_BOT), avg_hp_win,
			sum_builds / float(RUNS_PER_BOT), sum_shifts / float(RUNS_PER_BOT), shift_ratio,
			sum_oc / float(RUNS_PER_BOT)
		])

	print("Total simulation wall time: %.2f s" % (float(Time.get_ticks_msec() - t0) / 1000.0))
	quit(0)


func _simulate_one_run(data: Dictionary, seed_val: int, strat: String) -> Dictionary:
	var sim := SimEngine.new()
	sim.init_with_data(data, seed_val)
	var max_ticks := 30 * 320 # hard cap 320s sim time per run
	var ticks := 0
	var combat_ai_cooldown := 0.0

	while sim.phase != SimEngine.Phase.VICTORY and sim.phase != SimEngine.Phase.DEFEAT and ticks < max_ticks:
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
			SimEngine.Phase.RELIC_REWARD:
				var pick := "R02" if strat == "TACTICAL_OVERCLOCK" else ("R03" if strat == "PURE_BUILD" else "R01")
				sim.pick_relic(pick)

	sim.drain_events()
	return sim.telemetry


func _bot_prep_phase(sim: SimEngine, strat: String) -> void:
	# Priority foundation killbox cells near the south corridor
	var build_cells := [
		Board6x6.to_idx(3, 4), Board6x6.to_idx(4, 4), Board6x6.to_idx(4, 3),
		Board6x6.to_idx(1, 3), Board6x6.to_idx(2, 4), Board6x6.to_idx(4, 2),
		Board6x6.to_idx(3, 1), Board6x6.to_idx(2, 1), Board6x6.to_idx(4, 1),
	]
	if strat == "SHIFT_SPAM":
		# Only build at most 1 tower in prep, save cards for spamming shifts
		_try_build_any_tower(sim, build_cells, 1)
		return

	var max_builds := 3 if strat == "PURE_BUILD" else 2
	_try_build_any_tower(sim, build_cells, max_builds)
	# Also cast free utility spells (C06, C08, C10)
	for c in sim.deck.hand.duplicate():
		var cid := String(c["id"])
		if cid in ["C06", "C08", "C12"]:
			sim.play_card_build_or_cast(int(c["uid"]), Board6x6.to_idx(2, 4))
		elif cid == "C10":
			for ci in build_cells:
				if sim.board.tower_ids[ci] != -1 and sim.board.runes[ci] == Board6x6.SlabRune.NONE:
					sim.play_card_build_or_cast(int(c["uid"]), ci)
					break


func _bot_combat_step(sim: SimEngine, strat: String) -> void:
	if sim._count_alive_enemies() == 0:
		return
	if strat == "PURE_BUILD":
		# Never shifts! Only builds towers or casts damage spells
		var build_cells := [
			Board6x6.to_idx(3, 4), Board6x6.to_idx(4, 4), Board6x6.to_idx(4, 3),
			Board6x6.to_idx(1, 3), Board6x6.to_idx(2, 4), Board6x6.to_idx(4, 2),
			Board6x6.to_idx(2, 1), Board6x6.to_idx(3, 1),
		]
		_try_build_any_tower(sim, build_cells, 1)
		_try_cast_damage_spell(sim)
		return

	if strat == "SHIFT_SPAM":
		# Blindly try shifting whenever possible
		if sim.deck.shift_charges > 0 and sim.deck.hand.size() > 0:
			for c in sim.deck.hand.duplicate():
				if _try_any_shift(sim, int(c["uid"]), false):
					return
		return

	# TACTICAL_OVERCLOCK: Look first for a Shift that triggers Overclock x3!
	if sim.deck.shift_charges > 0:
		for c in sim.deck.hand.duplicate():
			if _try_any_shift(sim, int(c["uid"]), true):
				return
	# Cast combat spells / build extra towers with regen energy
	_try_cast_damage_spell(sim)
	var build_cells := [
		Board6x6.to_idx(3, 4), Board6x6.to_idx(4, 4), Board6x6.to_idx(4, 3),
		Board6x6.to_idx(1, 3), Board6x6.to_idx(2, 4), Board6x6.to_idx(4, 2),
		Board6x6.to_idx(2, 1), Board6x6.to_idx(3, 1),
	]
	_try_build_any_tower(sim, build_cells, 1)


func _try_build_any_tower(sim: SimEngine, cells: Array, max_count: int) -> int:
	var built := 0
	for c in sim.deck.hand.duplicate():
		if built >= max_count:
			break
		var cdef: Dictionary = sim.card_defs[String(c["id"])]
		if String(cdef["category"]) != "TOWER":
			continue
		if sim.deck.energy < int(cdef["energy_cost"]):
			continue
		# Prefer empty killbox cell or merge onto existing tower
		for ci in cells:
			var res := sim.play_card_build_or_cast(int(c["uid"]), ci)
			if bool(res["ok"]):
				built += 1
				break
	return built


func _try_cast_damage_spell(sim: SimEngine) -> void:
	for c in sim.deck.hand.duplicate():
		var cid := String(c["id"])
		if cid in ["C05", "C07", "C11", "C06", "C08", "C12"]:
			var target_cell := Board6x6.to_idx(2, 4)
			for e in sim.enemies:
				if bool(e["alive"]):
					target_cell = Board6x6.to_idx(clampi(int(floor(float(e["fx"]))), 0, 5), clampi(int(floor(float(e["fy"]))), 0, 5))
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
	if vec == "ROW_SLIDE":
		for row in [4, 3, 1, 0]:
			for dir in [-1, 1]:
				var prev := sim.preview_card_shift(card_uid, SlabShiftEngine.ShiftKind.ROW_SLIDE, row, dir)
				if bool(prev["valid"]) and (not require_overclock or bool(prev["will_overclock"])):
					var r := sim.play_card_shift(card_uid, SlabShiftEngine.ShiftKind.ROW_SLIDE, row, dir)
					if bool(r["ok"]):
						return true
	else:
		for tl in [Vector2i(3, 3), Vector2i(2, 3), Vector2i(0, 3), Vector2i(3, 0)]:
			for dir in [1, -1]:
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
	var pref := ["C04", "C01", "C07", "C11", "C02", "C03"] if strat != "SHIFT_SPAM" else ["C06", "C12", "C08", "C05"]
	for p in pref:
		if sim.current_draft_choices.has(p):
			sim.pick_draft_card(p)
			return
	sim.pick_draft_card(sim.current_draft_choices[0])
