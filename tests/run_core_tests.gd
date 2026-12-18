extends SceneTree
## Headless Unit & Invariant Test Suite for SHIFTWARD SimCore (Godot 4.7.2).

const DataRegistryScript = preload("res://src/autoloads/data_registry.gd")

var passed: int = 0
var failed: int = 0


func _assert(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		printerr("[FAIL] ", msg)


func _init() -> void:
	print("=== SHIFTWARD SIMCORE UNIT & INVARIANT TEST SUITE ===")
	var data: Dictionary = DataRegistryScript.load_bundle_static()
	_assert(data["towers"].size() == 4, "Expected 4 prototype towers")
	_assert(data["cards"].size() == 12, "Expected 12 prototype dual-cast cards")
	_assert(data["enemies"].size() == 4, "Expected 4 enemy archetypes (3 std + 1 boss)")
	_assert(data["waves"].size() == 5, "Expected 5 prototype waves")
	_assert(data["relics"].size() == 3, "Expected 3 prototype relics")

	# Test 1: Initial board, BFS validity & speed benchmark (<0.1ms/call)
	var sim := SimEngine.new()
	sim.init_with_data(data, 1001)
	_assert(sim.current_path.size() >= 8, "Initial path length should be >=8 (got %d)" % sim.current_path.size())
	_assert(sim.towers.size() == 2, "Expected 2 pre-placed starter towers")

	var t0 := Time.get_ticks_usec()
	var empty_e := PackedInt32Array()
	for _i in range(500):
		BfsPathValidator.validate_and_build_flow(sim.board, empty_e)
	var avg_ms := float(Time.get_ticks_usec() - t0) / 500000.0
	print("  [BENCH] 500x BFS avg latency = %.4f ms/call" % avg_ms)
	_assert(avg_ms < 0.25, "BFS latency must be ultra-fast (<0.25ms headless, got %.4fms)" % avg_ms)

	# Test 2: Anchor Pillar lock on Row 2 & Pivot touching (2,2)
	var c_row_uid := _find_card_uid(sim, "C01")
	var anchor_prev := sim.preview_card_shift(c_row_uid, SlabShiftEngine.ShiftKind.ROW_SLIDE, 2, 1)
	_assert(not bool(anchor_prev["valid"]) and String(anchor_prev["reason"]) == "ANCHOR_LOCKED", "Row 2 must be ANCHOR_LOCKED")
	var c_piv_uid := _find_card_uid(sim, "C03")
	var piv_anchor := sim.preview_card_shift(c_piv_uid, SlabShiftEngine.ShiftKind.PIVOT_2X2, Vector2i(1, 1), 1)
	_assert(not bool(piv_anchor["valid"]) and String(piv_anchor["reason"]) == "ANCHOR_LOCKED", "Pivot (1,1) touches Anchor (2,2) -> ANCHOR_LOCKED")

	# Test 3: Exact Wave 1 Tutorial 1-Build + 1-Slide Overclock x3!
	var build_res := sim.play_card_build_or_cast(c_row_uid, Board6x6.to_idx(3, 4))
	_assert(bool(build_res["ok"]), "Building Ember Ballista (C01) at (3,4) must succeed")
	_assert(sim.passive_links.size() >= 1, "Building PYRO @ (3,4) beside CRYO @ (2,4) must form Passive Conduit")

	var shift_card_uid := _find_card_uid(sim, "C02")
	var oc_prev := sim.preview_card_shift(shift_card_uid, SlabShiftEngine.ShiftKind.ROW_SLIDE, 4, -1)
	_assert(bool(oc_prev["valid"]), "Sliding Row 4 LEFT (-1) must be BFS valid! Reason: %s" % String(oc_prev.get("reason", "")))
	_assert(bool(oc_prev["will_overclock"]), "Sliding Row 4 LEFT (-1) MUST predict L-Triad Overclock x3!")
	_assert(is_equal_approx(float(oc_prev["overclock_mult"]), 3.0), "3-tower Triad Overclock mult must be 3.0x")

	var sh_res := sim.play_card_shift(shift_card_uid, SlabShiftEngine.ShiftKind.ROW_SLIDE, 4, -1)
	_assert(bool(sh_res["ok"]) and bool(sh_res["overclock"]), "Executing Row 4 LEFT shift must trigger Overclock x3!")
	_assert(int(sim.telemetry["overclock_triggers"]) == 1, "Telemetry overclock_triggers should be 1")
	_assert(sim.board.row_heat[4] == 1, "Row 4 should now be Heated I (heat=1)")

	# Test 4: Plan-Phase Undo cleanly restores pre-shift state
	_assert(sim.can_undo(), "Undo should be available in WAVE_PREP")
	_assert(sim.undo_prep_action(), "Undo should succeed")
	_assert(sim.board.row_heat[4] == 0, "Row 4 heat should reset to 0 after Undo")
	_assert(int(sim.telemetry["shift_uses"]) == 0, "shift_uses should revert to 0 after Undo")

	# Test 5: Heated Axis Anti-Infinite-Kiting (1st=0 extra, 2nd=+1 Energy, 3rd=AXIS_OVERHEATED)
	sim.deck.shift_charges = 5
	sim.deck.energy = 5
	# Re-run Row 4 Left (heat 0 -> 1)
	var s1 := sim.play_card_shift(_find_card_uid(sim, "C02"), SlabShiftEngine.ShiftKind.ROW_SLIDE, 4, -1)
	_assert(bool(s1["ok"]), "1st shift on Row 4 succeeds")
	# Add another ROW_SLIDE card to hand & shift Row 4 Right (heat 1 -> 2, costs 1 extra energy!)
	sim.deck.hand.append({ "uid": 901, "id": "C01" })
	var energy_before := sim.deck.energy
	var p2 := sim.preview_card_shift(901, SlabShiftEngine.ShiftKind.ROW_SLIDE, 4, 1)
	_assert(bool(p2["valid"]) and int(p2["extra_energy"]) == 1, "2nd shift on Heated Row 4 must cost +1 extra Energy")
	var s2 := sim.play_card_shift(901, SlabShiftEngine.ShiftKind.ROW_SLIDE, 4, 1)
	_assert(bool(s2["ok"]) and sim.deck.energy == energy_before - 1, "2nd shift deducts 1 Heated Energy")
	_assert(sim.board.row_heat[4] == 2, "Row 4 should now be Overheated (heat=2)")
	# 3rd shift on same row must be BLOCKED!
	sim.deck.hand.append({ "uid": 902, "id": "C01" })
	var p3 := sim.preview_card_shift(902, SlabShiftEngine.ShiftKind.ROW_SLIDE, 4, -1)
	_assert(not bool(p3["valid"]) and String(p3["reason"]) == "AXIS_OVERHEATED", "3rd shift on Row 4 must be AXIS_OVERHEATED")

	# C12 Mason's Lever cools all axes!
	sim.deck.hand.append({ "uid": 903, "id": "C12" })
	var cool_res := sim.play_card_build_or_cast(903, 0)
	_assert(bool(cool_res["ok"]) and sim.board.row_heat[4] == 0, "Mason's Lever (C12) must clear Heated/Overheated axes")

	# Test 6: Anti-blocking Invariant 1 & Invariant 2 (PATH_BLOCKED and ENEMY_TRAPPED)
	var b_block := Board6x6.new()
	# Block column x=1 completely with Foundations so Spawn (0,2) cannot reach Goal (5,2)
	for y in range(Board6x6.SIZE):
		b_block.kinds[Board6x6.to_idx(1, y)] = Board6x6.SlabKind.FOUNDATION
	var bfs_blk := BfsPathValidator.validate_and_build_flow(b_block, PackedInt32Array())
	_assert(not bool(bfs_blk["valid"]) and String(bfs_blk["reason"]) == "PATH_BLOCKED", "Walling off Spawn must return PATH_BLOCKED")

	# Invariant 2: enemy isolated inside pocket
	var b_trap := Board6x6.new()
	b_trap.kinds[Board6x6.to_idx(0, 0)] = Board6x6.SlabKind.PATH
	b_trap.kinds[Board6x6.to_idx(1, 0)] = Board6x6.SlabKind.FOUNDATION
	b_trap.kinds[Board6x6.to_idx(0, 1)] = Board6x6.SlabKind.FOUNDATION
	var trapped_e := PackedInt32Array([Board6x6.to_idx(0, 0)])
	var bfs_trap := BfsPathValidator.validate_and_build_flow(b_trap, trapped_e)
	_assert(not bool(bfs_trap["valid"]) and String(bfs_trap["reason"]) == "ENEMY_TRAPPED", "Pocketed enemy must return ENEMY_TRAPPED")

	# Test 7: 6-Phase Damage Pipeline exact math (both without and with Shock+Overclock synergy)
	var dummy_enemy := { "armor": 20.0, "slow_timer": 2.0, "oil_timer": 2.0, "shock_timer": 0.0, "disorient_timer": 0.0 }
	var dmg_pyro := DamagePipeline.calculate_damage(20.0, "PYRO", 0.0, 0.15, 0.0, 3.0, 0.0, dummy_enemy, false)
	# Phase 3: 20 * (1 + 0.15 + 0.35 oil) = 30; Phase 5: *3 = 90; Phase 6: * (100/150) = 60
	_assert(int(dmg_pyro["damage"]) == 60, "6-Phase Pyro+Oil+Overclock+Armor expected 60, got %d" % int(dmg_pyro["damage"]))
	dummy_enemy["shock_timer"] = 2.0
	var dmg_pyro_shock := DamagePipeline.calculate_damage(20.0, "PYRO", 0.0, 0.15, 0.0, 3.0, 0.0, dummy_enemy, false)
	# Phase 3: 20 * (1 + 0.15 + 0.35 + 0.20 shock) = 34; Phase 5: *3 = 102; Phase 6: * (100/150) = 68
	_assert(int(dmg_pyro_shock["damage"]) == 68, "6-Phase Pyro+Oil+Shock+Overclock+Armor expected 68, got %d" % int(dmg_pyro_shock["damage"]))

	# Test 8: Tower Merge Lv1 -> Lv2 -> Lv3
	var sim_m := SimEngine.new()
	sim_m.init_with_data(data, 2002)
	sim_m.deck.energy = 10
	sim_m.deck.hand.append({ "uid": 910, "id": "C02" })
	sim_m.deck.hand.append({ "uid": 911, "id": "C02" })
	var m1 := sim_m.play_card_build_or_cast(910, Board6x6.to_idx(1, 3)) # Merge onto pre-placed T04!
	var m2 := sim_m.play_card_build_or_cast(911, Board6x6.to_idx(1, 3))
	var t_at: Dictionary = sim_m.towers[sim_m.board.tower_ids[Board6x6.to_idx(1, 3)]]
	_assert(bool(m1["ok"]) and bool(m2["ok"]) and int(t_at["level"]) == 3, "Merging twice must upgrade tower to Lv3")

	# Test 9: Wave 5 Boss Anchor Brute 50%-HP Slam Row Lock
	var sim_b := SimEngine.new()
	sim_b.init_with_data(data, 3003)
	sim_b.wave_index = 5
	sim_b.start_wave_combat()
	sim_b._spawn_enemy("anchor_brute")
	var boss: Dictionary = sim_b.enemies.back()
	boss["hp"] = float(boss["max_hp"]) * 0.45 # Below 50% HP threshold!
	var saw_telegraph := false
	var saw_lock := false
	for _tick in range(90): # 3.0 seconds
		sim_b.step(SimEngine.FIXED_DT)
		for ev in sim_b.drain_events():
			if String(ev["type"]) == "boss_slam_telegraph":
				saw_telegraph = true
			if String(ev["type"]) == "boss_row_locked":
				saw_lock = true
	_assert(saw_telegraph and saw_lock, "Wave 5 Anchor Brute must telegraph (2s) and lock a row at <=50% HP")

	# Test 10: Deterministic Replay Equivalence (2 runs with identical seed & actions)
	var s_a := SimEngine.new()
	var s_b := SimEngine.new()
	s_a.init_with_data(data, 7777)
	s_b.init_with_data(data, 7777)
	s_a.play_card_build_or_cast(_find_card_uid(s_a, "C01"), Board6x6.to_idx(3, 4))
	s_b.play_card_build_or_cast(_find_card_uid(s_b, "C01"), Board6x6.to_idx(3, 4))
	s_a.start_wave_combat()
	s_b.start_wave_combat()
	for _t in range(450):
		s_a.step(SimEngine.FIXED_DT)
		s_b.step(SimEngine.FIXED_DT)
	_assert(s_a.core_hp == s_b.core_hp and s_a.kills_total == s_b.kills_total and s_a.gold == s_b.gold, "Deterministic replay failed!")

	print("=== RESULTS: %d PASSED | %d FAILED ===" % [passed, failed])
	quit(0 if failed == 0 else 1)


func _find_card_uid(sim: SimEngine, card_id: String) -> int:
	for c in sim.deck.hand:
		if String(c["id"]) == card_id:
			return int(c["uid"])
	return -1
