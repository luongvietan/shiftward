extends SceneTree
## Headless Unit & Invariant Test Suite for SHIFTWARD v0.4 — 6 Legends Roster (Godot 4.7.2).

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
	print("=== SHIFTWARD v0.4 6-LEGENDS SIMCORE UNIT & INVARIANT TEST SUITE ===")
	var data: Dictionary = DataRegistryScript.load_bundle_static()
	_assert(data["legends"].size() == 6, "Expected 6 active Legends (L01..L06) in legends.json, got %d" % data["legends"].size())
	for req_id: String in ["L01", "L02", "L03", "L04", "L05", "L06"]:
		_assert(data["legends"].has(req_id), "Missing Legend %s in legends.json" % req_id)
	_assert(data["cards"].size() == 12, "Expected 12 dual-cast cards (6 Legends + 6 Spells/Runes), got %d" % data["cards"].size())
	_assert(data["enemies"].size() == 4, "Expected 4 enemy archetypes (3 std + 1 boss)")
	_assert(data["waves"].size() == 5, "Expected 5 waves")
	_assert(data["relics"].size() == 3, "Expected 3 relics")

	# Test 1: Initial board, BFS validity & speed benchmark (<0.25ms/call)
	var sim := SimEngine.new()
	sim.init_with_data(data, 1001)
	_assert(sim.current_path.size() >= 8, "Initial path length should be >=8 (got %d)" % sim.current_path.size())
	_assert(sim.towers.size() == 2, "Expected 2 pre-placed starter SSR Legends (L02 @ 1,3 & L04 @ 2,4)")

	var t0 := Time.get_ticks_usec()
	var empty_e := PackedInt32Array()
	for _i in range(500):
		BfsPathValidator.validate_and_build_flow(sim.board, empty_e)
	var avg_ms := float(Time.get_ticks_usec() - t0) / 500000.0
	print("  [BENCH] 500x BFS avg latency = %.4f ms/call" % avg_ms)
	_assert(avg_ms < 0.25, "BFS latency must be ultra-fast (<0.25ms headless, got %.4fms)" % avg_ms)

	# Test 2: Anchor Pillar lock on Row 2 & Pivot touching (2,2)
	var l03_uid := _find_card_uid(sim, "L03")
	var l06_uid := _find_card_uid(sim, "L06")
	var anchor_prev := sim.preview_card_shift(l06_uid, SlabShiftEngine.ShiftKind.ROW_SLIDE, 2, 1)
	_assert(not bool(anchor_prev["valid"]) and String(anchor_prev["reason"]) == "ANCHOR_LOCKED", "Row 2 must be ANCHOR_LOCKED")
	var piv_anchor := sim.preview_card_shift(l06_uid, SlabShiftEngine.ShiftKind.PIVOT_2X2, Vector2i(1, 1), 1)
	_assert(not bool(piv_anchor["valid"]) and String(piv_anchor["reason"]) == "ANCHOR_LOCKED", "Pivot (1,1) touches Anchor (2,2) -> ANCHOR_LOCKED")

	# Test 3: Wave 1 Tutorial 1-Deploy (L03 QINGLING) + 1-Slide Overclock x3 (VOLT+CRYO+CORRODE) + 0.45s Cut-In!
	var build_res := sim.play_card_build_or_cast(l03_uid, Board6x6.to_idx(3, 4))
	_assert(bool(build_res["ok"]), "Deploying L03 QINGLING [HIGH] at (3,4) must succeed")
	_assert(sim.passive_links.size() >= 1, "Deploying CORRODE QINGLING @ (3,4) beside CRYO LINGXIA @ (2,4) must form Passive Conduit")

	var shift_card_uid := _find_card_uid(sim, "C05")
	var oc_prev := sim.preview_card_shift(shift_card_uid, SlabShiftEngine.ShiftKind.ROW_SLIDE, 4, -1)
	_assert(bool(oc_prev["valid"]), "Sliding Row 4 LEFT (-1) must be BFS valid!")
	_assert(bool(oc_prev["will_overclock"]), "Sliding Row 4 LEFT (-1) MUST predict VOLT+CRYO+CORRODE L-Triad Overclock x3!")
	_assert(is_equal_approx(float(oc_prev["overclock_mult"]), 3.0), "3-Legend Triad Overclock mult must be 3.0x")

	sim.drain_events()
	var sh_res := sim.play_card_shift(shift_card_uid, SlabShiftEngine.ShiftKind.ROW_SLIDE, 4, -1)
	_assert(bool(sh_res["ok"]) and bool(sh_res["overclock"]), "Executing Row 4 LEFT shift must trigger Overclock x3!")
	var saw_cutin := false
	for ev in sim.drain_events():
		if String(ev["type"]) == "overclock_cutin":
			saw_cutin = true
	_assert(saw_cutin, "Faultline Overclock MUST emit overclock_cutin event for 0.45s Holographic Cut-In!")

	# Test 4: Plan-Phase Undo cleanly restores pre-shift state
	_assert(sim.can_undo(), "Undo should be available in WAVE_PREP")
	_assert(sim.undo_prep_action(), "Undo should succeed")
	_assert(sim.board.row_heat[4] == 0, "Row 4 heat should reset to 0 after Undo")
	_assert(int(sim.telemetry["shift_uses"]) == 0, "shift_uses should revert to 0 after Undo")

	# Test 5: [PATH] Vanguard Blocking + Drag-on-Shift + Non-Permanent Retreat (L01 KAZURA & L05 ROSALYN)
	var sim_v := SimEngine.new()
	sim_v.init_with_data(data, 5055)
	sim_v.deck.energy = 10
	var l01_uid := _find_card_uid(sim_v, "L01")
	var v_cell := Board6x6.to_idx(1, 4) # PATH_SLAB on Row 4!
	var v_res := sim_v.play_card_build_or_cast(l01_uid, v_cell)
	_assert(bool(v_res["ok"]), "Deploying L01 KAZURA [PATH] Vanguard on PATH_SLAB (1,4) must succeed")
	_assert(sim_v.board.is_walkable(v_cell), "PATH Vanguard must NEVER violate BFS Anti-Blocking (walkable stays true)")
	sim_v.start_wave_combat()
	sim_v._spawn_enemy("crawler")
	var cr: Dictionary = sim_v.enemies.back()
	cr["fx"] = 1.5
	cr["fy"] = 4.5
	for _tk in range(6):
		sim_v.step(SimEngine.FIXED_DT)
	var v_tid := sim_v.board.tower_ids[v_cell]
	_assert(int(cr["blocked_by_tid"]) == v_tid, "L01 KAZURA must pin Crawler on PATH_SLAB (1,4)")
	var sh_v := sim_v.play_card_shift(_find_card_uid(sim_v, "C05"), SlabShiftEngine.ShiftKind.ROW_SLIDE, 4, -1)
	_assert(bool(sh_v["ok"]), "Sliding Row 4 LEFT with pinned Vanguard must succeed")
	_assert(int(sim_v.telemetry["vanguard_drags"]) >= 1, "Sliding Vanguard MUST drag pinned enemy along with the slab!")
	var disc_before := sim_v.deck.discard_pile.size()
	sim_v._retreat_vanguard(v_tid)
	_assert(sim_v.deck.discard_pile.size() == disc_before + 1, "Defeated/retreated Vanguard must return to discard_pile cleanly")

	# Test 6: CORRODE Negative Armor formula (-35 -> +52.5% damage)
	var e_corr := { "armor": -35.0, "slow_timer": 0.0, "oil_timer": 0.0, "shock_timer": 0.0, "disorient_timer": 0.0 }
	var dmg_corr := DamagePipeline.calculate_damage(100.0, "CORRODE", 0.0, 0.0, 0.0, 1.0, 0.0, e_corr, false)
	_assert(int(dmg_corr["damage"]) == 152, "Negative -35 Corroded armor should amplify 100 -> 152 DMG, got %d" % int(dmg_corr["damage"]))

	# Test 7: AETHER Wildcard Element Triad + x1.35 Conduit + +2.0s (AETHER+RESONANT) Overclock Duration!
	_assert(OverclockSolver.is_valid_triad_elements("PYRO", "VOLT", "AETHER"), "PYRO + VOLT + AETHER must be valid Wildcard Triad")
	_assert(OverclockSolver.is_valid_triad_elements("AETHER", "AETHER", "AETHER"), "3x AETHER must be valid Wildcard Triad")
	_assert(not OverclockSolver.is_valid_triad_elements("PYRO", "PYRO", "AETHER"), "PYRO + PYRO + AETHER must NOT be valid")
	var sim_ae := SimEngine.new()
	sim_ae.init_with_data(data, 4444)
	sim_ae.deck.energy = 10
	sim_ae.deck.hand.append({ "uid": 950, "id": "L06", "finish_tier": 3, "seal_id": "RESONANT", "serial_tag": "006/012", "bonus_atk": 0, "bonus_def": 0, "awaken_lv": 1, "battle_mark": "" })
	var vesp_dep := sim_ae.play_card_build_or_cast(950, Board6x6.to_idx(3, 4))
	_assert(bool(vesp_dep["ok"]), "Deploying L06 VESPERA (AETHER) @ (3,4) succeeds")
	var adj_tid := sim_ae.board.tower_ids[Board6x6.to_idx(2, 4)]
	var adj_b: Dictionary = sim_ae.tower_conduit_bonuses.get(adj_tid, {})
	_assert(float(adj_b.get("aether_amp", 1.0)) >= 1.34, "Adjacent AETHER Legend must apply x1.35 Conduit amplification!")
	sim_ae.deck.hand.append({ "uid": 951, "id": "L06", "finish_tier": 3, "seal_id": "", "serial_tag": "006/012", "bonus_atk": 0, "bonus_def": 0, "awaken_lv": 1, "battle_mark": "" })
	var ae_sh := sim_ae.play_card_shift(951, SlabShiftEngine.ShiftKind.ROW_SLIDE, 4, -1)
	_assert(bool(ae_sh["ok"]) and bool(ae_sh["overclock"]), "AETHER Wildcard Triad must trigger Overclock!")
	var vesp_tid := sim_ae.board.tower_ids[Board6x6.to_idx(2, 4)]
	_assert(float(sim_ae.towers[vesp_tid]["overclock_timer"]) >= 5.9, "AETHER (+1s) + RESONANT (+1s) Overclock duration must be 6.0s, got %.1f" % float(sim_ae.towers[vesp_tid]["overclock_timer"]))

	# Test 8: Merge -> Holo Awakening Lv1 -> Lv2 -> Lv3 (SSR Prism) on MORRIGAN (L02)!
	var sim_m := SimEngine.new()
	sim_m.init_with_data(data, 2002)
	sim_m.deck.energy = 10
	sim_m.deck.hand.append({ "uid": 910, "id": "L02", "finish_tier": 3, "seal_id": "BLOODFORGE", "serial_tag": "002/006", "bonus_atk": 0, "bonus_def": 0, "awaken_lv": 1, "battle_mark": "" })
	sim_m.deck.hand.append({ "uid": 911, "id": "L02", "finish_tier": 3, "seal_id": "", "serial_tag": "002/006", "bonus_atk": 0, "bonus_def": 0, "awaken_lv": 1, "battle_mark": "" })
	var m1 := sim_m.play_card_build_or_cast(910, Board6x6.to_idx(1, 3))
	var m2 := sim_m.play_card_build_or_cast(911, Board6x6.to_idx(1, 3))
	var t_at: Dictionary = sim_m.towers[sim_m.board.tower_ids[Board6x6.to_idx(1, 3)]]
	_assert(bool(m1["ok"]) and bool(m2["ok"]) and int(t_at["level"]) == 3 and int(t_at["finish_tier"]) >= 3, "Merging twice must Awaken MORRIGAN to Lv3 SSR Prism!")

	# Test 9: Booster Pack Finish/Seal Rolls & Persistent Binder (6/6 Owned) + 24K Gold Heirloom Engraving!
	var tmp_binder_path := "user://test_shiftward_binder_qa.json"
	if FileAccess.file_exists(tmp_binder_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_binder_path))
	var bstore := BinderStore.new(tmp_binder_path)
	_assert(bstore.count_owned() == 6 and bstore.is_owned("L01") and bstore.is_owned("L06"), "Fresh Binder must own all 6 Legends (got %d)" % bstore.count_owned())
	var pack := sim_m.deck.generate_booster_pack(2, [])
	_assert(pack.size() == 3, "Booster Pack must contain 3 rolled cards")
	var engraved := bstore.engrave_heirloom("L01", "BULWARK", 25, 20, 14200.0, "001/006")
	_assert(int(engraved["finish_tier"]) == 4 and String(engraved["battle_mark"]).find("WIN#01") != -1, "Heirloom engraving must create 24K Gold tier=4 with WIN#01 battle mark")
	var bstore_reload := BinderStore.new(tmp_binder_path)
	_assert(bstore_reload.heirlooms.size() == 1 and bstore_reload.get_best_finish("L01") == 4, "BinderStore must persist engraved 24K Heirlooms cleanly to disk!")
	if FileAccess.file_exists(tmp_binder_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_binder_path))

	# Test 10: Anti-blocking BFS + Boss 50% Slam + Deterministic Replay Equivalence
	var b_block := Board6x6.new()
	for y in range(Board6x6.SIZE):
		b_block.kinds[Board6x6.to_idx(1, y)] = Board6x6.SlabKind.FOUNDATION
	var bfs_blk := BfsPathValidator.validate_and_build_flow(b_block, PackedInt32Array())
	_assert(not bool(bfs_blk["valid"]) and String(bfs_blk["reason"]) == "PATH_BLOCKED", "Walling off Spawn must return PATH_BLOCKED")

	var sim_b := SimEngine.new()
	sim_b.init_with_data(data, 3003)
	sim_b.wave_index = 5
	sim_b.start_wave_combat()
	sim_b._spawn_enemy("anchor_brute")
	var boss: Dictionary = sim_b.enemies.back()
	boss["hp"] = float(boss["max_hp"]) * 0.45
	var saw_telegraph := false
	var saw_lock := false
	for _tick in range(90):
		sim_b.step(SimEngine.FIXED_DT)
		for ev in sim_b.drain_events():
			if String(ev["type"]) == "boss_slam_telegraph": saw_telegraph = true
			if String(ev["type"]) == "boss_row_locked": saw_lock = true
	_assert(saw_telegraph and saw_lock, "Wave 5 Anchor Brute must telegraph and lock a row at <=50% HP")

	var s_a := SimEngine.new()
	var s_b := SimEngine.new()
	s_a.init_with_data(data, 7777)
	s_b.init_with_data(data, 7777)
	s_a.play_card_build_or_cast(_find_card_uid(s_a, "L03"), Board6x6.to_idx(3, 4))
	s_b.play_card_build_or_cast(_find_card_uid(s_b, "L03"), Board6x6.to_idx(3, 4))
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
