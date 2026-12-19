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
	_assert(data["enemies"].size() == 6, "Expected 6 enemy archetypes (5 std + 1 boss), got %d" % data["enemies"].size())
	_assert(data["waves"].size() == 5, "Expected 5 waves")
	_assert(data["relics"].size() == 8, "Expected 8 relics (R01..R08), got %d" % data["relics"].size())
	_assert(data.has("barks") and (data["barks"] as Dictionary).size() >= 7, "Expected 6 Legend + Boss barks in legend_barks.json, got %d" % (data.get("barks", {}) as Dictionary).size())
	var barks_d: Dictionary = data.get("barks", {})
	for req_id: String in ["L01", "L02", "L03", "L04", "L05", "L06"]:
		_assert(barks_d.has(req_id), "Missing barks entry for %s" % req_id)
		var lb: Dictionary = barks_d.get(req_id, {})
		for ev_k: String in ["deploy", "overclock", "boss_slam"]:
			var ev_d: Dictionary = lb.get(ev_k, {})
			_assert(String(ev_d.get("VI", "")).strip_edges() != "" and String(ev_d.get("EN", "")).strip_edges() != "", "Empty VI/EN bark for %s.%s" % [req_id, ev_k])
	_assert(barks_d.has("boss_anchor_brute"), "Missing boss_anchor_brute entry in legend_barks.json")
	var boss_lb: Dictionary = barks_d.get("boss_anchor_brute", {})
	for ev_bk: String in ["spawn", "phase_lock_50"]:
		var ev_bd: Dictionary = boss_lb.get(ev_bk, {})
		_assert(String(ev_bd.get("VI", "")).strip_edges() != "" and String(ev_bd.get("EN", "")).strip_edges() != "", "Empty VI/EN bark for boss_anchor_brute.%s" % ev_bk)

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
	BinderStore.remove_save_files(tmp_binder_path)
	var bstore := BinderStore.new(tmp_binder_path)
	_assert(bstore.count_owned() == 6 and bstore.is_owned("L01") and bstore.is_owned("L06"), "Fresh Binder must own all 6 Legends (got %d)" % bstore.count_owned())
	var pack := sim_m.deck.generate_booster_pack(2, [])
	_assert(pack.size() == 3, "Booster Pack must contain 3 rolled cards")
	var engraved := bstore.engrave_heirloom("L01", "BULWARK", 25, 20, 14200.0, "001/006")
	_assert(int(engraved["finish_tier"]) == 4 and String(engraved["battle_mark"]).find("WIN#01") != -1, "Heirloom engraving must create 24K Gold tier=4 with WIN#01 battle mark")
	var bstore_reload := BinderStore.new(tmp_binder_path)
	_assert(bstore_reload.heirlooms.size() == 1 and bstore_reload.get_best_finish("L01") == 4, "BinderStore must persist engraved 24K Heirlooms cleanly to disk!")
	BinderStore.remove_save_files(tmp_binder_path)
	for ext: String in ["", ".bak", ".tmp"]:
		_assert(not FileAccess.file_exists(tmp_binder_path + ext), "Temp binder file cleaned up: %s%s" % [tmp_binder_path, ext])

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

	# Test 11: Per-Legend Targeting Priorities (FIRST / STRONGEST / WEAKEST / CLOSEST) + Tie-breaks + Vanguard Block Priority
	var sim_tgt := SimEngine.new()
	sim_tgt.init_with_data(data, 6101)
	var tgt_cell := Board6x6.to_idx(2, 4) # Pre-placed L04 LINGXIA at (2.5, 4.5)
	var tgt_tid := sim_tgt.board.tower_ids[tgt_cell]
	var tgt_tower: Dictionary = sim_tgt.towers[tgt_tid]
	_assert(String(tgt_tower.get("targeting_mode", "")) == "FIRST", "New tower must default to FIRST targeting_mode")
	_assert(sim_tgt.cycle_tower_targeting(9999) == "", "cycle_tower_targeting on invalid tid must return empty string")
	sim_tgt.drain_events()
	_assert(sim_tgt.cycle_tower_targeting(tgt_tid) == "STRONGEST", "Cycle 1: FIRST -> STRONGEST")
	var saw_tgt_ev := false
	for ev in sim_tgt.drain_events():
		if String(ev["type"]) == "tower_targeting_changed" and int(ev["tower_id"]) == tgt_tid and String(ev["mode"]) == "STRONGEST":
			saw_tgt_ev = true
	_assert(saw_tgt_ev, "cycle_tower_targeting must emit tower_targeting_changed event")

	# Undo preserves targeting_mode
	sim_tgt.play_card_build_or_cast(_find_card_uid(sim_tgt, "L03"), Board6x6.to_idx(3, 4))
	_assert(sim_tgt.undo_prep_action(), "Undo after setting targeting mode succeeds")
	tgt_tower = sim_tgt.towers[tgt_tid]
	_assert(String(tgt_tower["targeting_mode"]) == "STRONGEST", "Undo must preserve targeting_mode")

	# Spawn A (closest to Goal dist=4, farthest from tower d=2.236, hp=100),
	# B (closer to tower d=1.0, strongest hp=250, dist=6),
	# C (d=1.414, weakest hp=20, dist=7)
	sim_tgt._spawn_enemy("crawler")
	var ea: Dictionary = sim_tgt.enemies.back()
	ea["fx"] = 4.5
	ea["fy"] = 5.5
	ea["hp"] = 100.0
	sim_tgt._spawn_enemy("golem")
	var eb: Dictionary = sim_tgt.enemies.back()
	eb["fx"] = 2.5
	eb["fy"] = 5.5
	eb["hp"] = 250.0
	sim_tgt._spawn_enemy("sprinter")
	var ec: Dictionary = sim_tgt.enemies.back()
	ec["fx"] = 1.5
	ec["fy"] = 5.5
	ec["hp"] = 20.0

	# Out-of-range enemy with massive HP must be ignored even under STRONGEST
	sim_tgt._spawn_enemy("golem")
	var e_far: Dictionary = sim_tgt.enemies.back()
	e_far["fx"] = 5.5
	e_far["fy"] = 2.5
	e_far["hp"] = 9999.0

	# Currently STRONGEST -> B (ignores out-of-range e_far)
	var pick_strong := sim_tgt._find_best_target_for_legend(tgt_tower, 2.5, 4.5, 2.6)
	_assert(int(pick_strong.get("id", -1)) == int(eb["id"]), "STRONGEST must target Enemy B (highest HP in range, ignoring out-of-range)")
	# Cycle -> WEAKEST -> C
	_assert(sim_tgt.cycle_tower_targeting(tgt_tid) == "WEAKEST", "Cycle 2: STRONGEST -> WEAKEST")
	var pick_weak := sim_tgt._find_best_target_for_legend(tgt_tower, 2.5, 4.5, 2.6)
	_assert(int(pick_weak.get("id", -1)) == int(ec["id"]), "WEAKEST must target Enemy C (lowest HP)")
	# Cycle -> CLOSEST -> B
	_assert(sim_tgt.cycle_tower_targeting(tgt_tid) == "CLOSEST", "Cycle 3: WEAKEST -> CLOSEST")
	var pick_close := sim_tgt._find_best_target_for_legend(tgt_tower, 2.5, 4.5, 2.6)
	_assert(int(pick_close.get("id", -1)) == int(eb["id"]), "CLOSEST must target Enemy B (nearest to tower)")
	# Cycle -> FIRST -> A
	_assert(sim_tgt.cycle_tower_targeting(tgt_tid) == "FIRST", "Cycle 4: CLOSEST -> FIRST")
	var pick_first := sim_tgt._find_best_target_for_legend(tgt_tower, 2.5, 4.5, 2.6)
	_assert(int(pick_first.get("id", -1)) == int(ea["id"]), "FIRST must target Enemy A (smallest dist_field toward goal)")

	# Tie-break on FIRST when two enemies share the same cell/dist_field: closer Euclidean to Goal (5.5, 2.5) wins
	sim_tgt._spawn_enemy("crawler")
	var ea_tie: Dictionary = sim_tgt.enemies.back()
	ea_tie["fx"] = 4.85
	ea_tie["fy"] = 5.15
	ea_tie["hp"] = 100.0
	var pick_first_tie := sim_tgt._find_best_target_for_legend(tgt_tower, 2.5, 4.5, 2.6)
	_assert(int(pick_first_tie.get("id", -1)) == int(ea_tie["id"]), "FIRST tie-break must pick enemy closer to goal center")

	# Vanguard still prioritizes blocked enemy regardless of targeting_mode
	sim_tgt.deck.energy = 10
	var vg_cell := Board6x6.to_idx(1, 4)
	sim_tgt.play_card_build_or_cast(_find_card_uid(sim_tgt, "L01"), vg_cell)
	var vg_tid := sim_tgt.board.tower_ids[vg_cell]
	sim_tgt.towers[vg_tid]["targeting_mode"] = "STRONGEST"
	sim_tgt.towers[vg_tid]["blocked_enemy_ids"] = [int(ec["id"])]
	ec["blocked_by_tid"] = vg_tid
	var pick_vg := sim_tgt._find_best_target_for_legend(sim_tgt.towers[vg_tid], 1.5, 4.5, 3.0)
	_assert(int(pick_vg.get("id", -1)) == int(ec["id"]), "[PATH] Vanguard must prioritize blocked enemy even when set to STRONGEST")

	# Test 12: Tactical Recall / Reposition in Prep and Combat
	var sim_rc := SimEngine.new()
	sim_rc.init_with_data(data, 6202)
	var rc_l03_uid := _find_card_uid(sim_rc, "L03")
	var rc_cell := Board6x6.to_idx(3, 4)
	var inv_rc := sim_rc.recall_legend(9999)
	_assert(not bool(inv_rc["ok"]) and String(inv_rc["reason"]) == "INVALID_TOWER", "Recalling unknown tower must fail with INVALID_TOWER")
	# Pre-placed starter Garrison Legends (L02 @ 1,3 & L04 @ 2,4) must be GARRISON_LOCKED
	var l02_start_tid := sim_rc.board.tower_ids[Board6x6.to_idx(1, 3)]
	var l04_start_tid := sim_rc.board.tower_ids[Board6x6.to_idx(2, 4)]
	var g_lock_1 := sim_rc.recall_legend(l02_start_tid)
	var g_lock_2 := sim_rc.recall_legend(l04_start_tid)
	_assert(not bool(g_lock_1["ok"]) and String(g_lock_1["reason"]) == "GARRISON_LOCKED", "Pre-placed starter L02 must return GARRISON_LOCKED")
	_assert(not bool(g_lock_2["ok"]) and String(g_lock_2["reason"]) == "GARRISON_LOCKED", "Pre-placed starter L04 must return GARRISON_LOCKED")
	_assert(sim_rc.towers.has(l02_start_tid) and sim_rc.towers.has(l04_start_tid) and not sim_rc.can_undo(), "GARRISON_LOCKED recall must not mutate state or push undo")

	sim_rc.play_card_build_or_cast(rc_l03_uid, rc_cell)
	var rc_tid := sim_rc.board.tower_ids[rc_cell]
	var e_before_rc := sim_rc.deck.energy
	var g_before_rc := sim_rc.gold
	sim_rc.drain_events()
	var rc_prep := sim_rc.recall_legend(rc_tid)
	_assert(bool(rc_prep["ok"]) and int(rc_prep["energy_refund"]) == 1 and int(rc_prep["gold_refund"]) == 0, "Prep recall must refund +1 Energy and +0 Gold")
	_assert(bool(rc_prep["returned_to_hand"]) and sim_rc.deck.energy == e_before_rc + 1 and sim_rc.gold == g_before_rc, "Prep recall must apply energy refund, keep gold unchanged, and return card to hand")
	_assert(sim_rc.board.tower_ids[rc_cell] == -1 and not sim_rc.towers.has(rc_tid), "Prep recall must clear board cell and towers dict")
	_assert(sim_rc.deck.find_hand_index(rc_l03_uid) != -1, "Recalled card uid must be back in hand")
	_assert(bool(sim_rc.verify_deck_invariants()["ok"]), "Deck invariants must hold after Prep recall")
	var saw_rc_ev := false
	for ev in sim_rc.drain_events():
		if String(ev["type"]) == "legend_recalled" and int(ev["tower_id"]) == rc_tid:
			saw_rc_ev = true
	_assert(saw_rc_ev, "recall_legend must emit legend_recalled event")

	# 0-Energy SWIFT Legend recall in WAVE_PREP grants 0 Energy & 0 Gold
	var sim_swift := SimEngine.new()
	sim_swift.init_with_data(data, 6212)
	var sw_uid := _find_card_uid(sim_swift, "L03")
	var sw_idx := sim_swift.deck.find_hand_index(sw_uid)
	sim_swift.deck.hand[sw_idx]["seal_id"] = "SWIFT"
	var sw_cell := Board6x6.to_idx(3, 4)
	_assert(bool(sim_swift.play_card_build_or_cast(sw_uid, sw_cell)["ok"]), "Deploying 0-cost SWIFT L03 succeeds")
	var sw_tid := sim_swift.board.tower_ids[sw_cell]
	var sw_e_before := sim_swift.deck.energy
	var sw_g_before := sim_swift.gold
	var sw_rc := sim_swift.recall_legend(sw_tid)
	_assert(bool(sw_rc["ok"]) and int(sw_rc["energy_refund"]) == 0 and int(sw_rc["gold_refund"]) == 0, "Recalling 0-cost SWIFT Legend in Prep must refund 0 Energy and 0 Gold")
	_assert(sim_swift.deck.energy == sw_e_before and sim_swift.gold == sw_g_before, "0-cost SWIFT recall must leave Energy and Gold unchanged")

	# Prep recall when hand is full (MAX_HAND_SIZE) sends card to discard_pile
	var sim_full := SimEngine.new()
	sim_full.init_with_data(data, 6213)
	var fl_uid := _find_card_uid(sim_full, "L03")
	var fl_cell := Board6x6.to_idx(3, 4)
	_assert(bool(sim_full.play_card_build_or_cast(fl_uid, fl_cell)["ok"]), "Setup: deploy L03 before filling hand")
	var fl_tid := sim_full.board.tower_ids[fl_cell]
	sim_full.deck.draw_cards(DeckController.MAX_HAND_SIZE - sim_full.deck.hand.size())
	_assert(sim_full.deck.hand.size() == DeckController.MAX_HAND_SIZE, "Setup: hand filled to MAX_HAND_SIZE")
	var fl_disc_before := sim_full.deck.discard_pile.size()
	var fl_rc := sim_full.recall_legend(fl_tid)
	_assert(bool(fl_rc["ok"]) and not bool(fl_rc["returned_to_hand"]) and sim_full.deck.discard_pile.size() == fl_disc_before + 1, "Prep recall with full hand must send card to discard_pile")
	_assert(bool(sim_full.verify_deck_invariants()["ok"]), "Deck invariants must hold after full-hand Prep recall")

	# Prep recall when energy >= max_energy + 1 grants 0 refund without reducing energy
	var sim_cap := SimEngine.new()
	sim_cap.init_with_data(data, 6214)
	var cp_uid := _find_card_uid(sim_cap, "L03")
	var cp_cell := Board6x6.to_idx(3, 4)
	_assert(bool(sim_cap.play_card_build_or_cast(cp_uid, cp_cell)["ok"]), "Setup: deploy L03 before energy cap recall")
	var cp_tid := sim_cap.board.tower_ids[cp_cell]
	sim_cap.deck.energy = sim_cap.deck.max_energy + 2
	var cp_e_before := sim_cap.deck.energy
	var cp_rc := sim_cap.recall_legend(cp_tid)
	_assert(bool(cp_rc["ok"]) and int(cp_rc["energy_refund"]) == 0 and sim_cap.deck.energy == cp_e_before, "Prep recall above max_energy+1 must refund 0 and not reduce bonus energy")

	# Negative UID leaked into a deck pile must FAIL verify_zone_invariants()
	var leak_dc := DeckController.new()
	leak_dc.setup(SeededRng.new(6215), data["cards"], data["starter_deck"], data["legends"])
	leak_dc.discard_pile.append({ "uid": -1, "id": "L02" })
	_assert(not bool(leak_dc.verify_zone_invariants()["ok"]), "Negative UID leaked into discard_pile must fail verify_zone_invariants()")

	# Combat recall of a blocking [PATH] Vanguard releases blocked enemies and sends card to discard
	var rc_vg_cell := Board6x6.to_idx(1, 4)
	sim_rc.play_card_build_or_cast(_find_card_uid(sim_rc, "L01"), rc_vg_cell)
	var rc_vg_tid := sim_rc.board.tower_ids[rc_vg_cell]
	sim_rc.start_wave_combat()
	sim_rc._spawn_enemy("crawler")
	var rc_cr: Dictionary = sim_rc.enemies.back()
	rc_cr["fx"] = 1.5
	rc_cr["fy"] = 4.5
	for _tk in range(6):
		sim_rc.step(SimEngine.FIXED_DT)
	_assert(int(rc_cr["blocked_by_tid"]) == rc_vg_tid, "Setup: Crawler must be blocked by Vanguard before combat recall")
	var g_combat_before := sim_rc.gold
	var disc_combat_before := sim_rc.deck.discard_pile.size()
	var rc_combat := sim_rc.recall_legend(rc_vg_tid)
	_assert(bool(rc_combat["ok"]) and int(rc_combat["energy_refund"]) == 0 and int(rc_combat["gold_refund"]) == 15, "Combat recall must refund +0 Energy and +15 Gold")
	_assert(not bool(rc_combat["returned_to_hand"]) and sim_rc.gold == g_combat_before + 15, "Combat recall must send card to discard and add +15 Gold")
	_assert(sim_rc.deck.discard_pile.size() == disc_combat_before + 1, "Combat recall must append recalled card to discard_pile")
	_assert(int(rc_cr["blocked_by_tid"]) == -1, "Combat recall must release blocked enemies")
	_assert(bool(sim_rc.verify_deck_invariants()["ok"]), "Deck invariants must hold after Combat recall")

	# Test 13: Prep Mulligan (once per wave Prep only)
	var sim_mul := SimEngine.new()
	sim_mul.init_with_data(data, 6303)
	sim_mul.drain_events()
	var mul1 := sim_mul.mulligan_prep_hand()
	_assert(bool(mul1["ok"]) and int(mul1["drawn"]) == 5 and sim_mul.deck.hand.size() == 5, "First Prep mulligan must succeed and draw 5 cards")
	_assert(bool(sim_mul.verify_deck_invariants()["ok"]), "Deck invariants must hold after Prep mulligan")
	var saw_mul_ev := false
	for ev in sim_mul.drain_events():
		if String(ev["type"]) == "hand_mulliganed" and int(ev["drawn"]) == 5:
			saw_mul_ev = true
	_assert(saw_mul_ev, "mulligan_prep_hand must emit hand_mulliganed event")
	var mul2 := sim_mul.mulligan_prep_hand()
	_assert(not bool(mul2["ok"]) and String(mul2["reason"]) == "ALREADY_USED", "Second mulligan in same wave must return ALREADY_USED")
	sim_mul.start_wave_combat()
	var mul_c := sim_mul.mulligan_prep_hand()
	_assert(not bool(mul_c["ok"]) and String(mul_c["reason"]) == "NOT_PREP", "Mulligan during Combat must return NOT_PREP")

	# EMPTY_HAND guard + serialize/restore round-trip preserving limbo & mulligan_used_this_wave
	var empty_dc := DeckController.new()
	empty_dc.setup(SeededRng.new(6313), data["cards"], data["starter_deck"], data["legends"])
	var mul_empty := empty_dc.mulligan_hand()
	_assert(not bool(mul_empty["ok"]) and String(mul_empty["reason"]) == "EMPTY_HAND", "mulligan_hand with empty hand must return EMPTY_HAND")
	empty_dc.draw_one()
	var lb_card_uid := int(empty_dc.hand[0]["uid"])
	empty_dc.move_hand_to_limbo(lb_card_uid)
	empty_dc.mulligan_used_this_wave = true
	var snap_dc := empty_dc.serialize_state()
	var restored_dc := DeckController.new()
	restored_dc.restore_state(snap_dc)
	_assert(restored_dc.mulligan_used_this_wave and restored_dc.limbo.size() == 1 and int(restored_dc.limbo[0]["uid"]) == lb_card_uid, "serialize/restore must preserve limbo and mulligan_used_this_wave")

	# Test 14: Limbo Resolution Zone prevents C05 self-reshuffle into hand
	var sim_lb := SimEngine.new()
	sim_lb.init_with_data(data, 6404)
	sim_lb.deck.setup(sim_lb.rng, data["cards"], ["C05", "C06"], data["legends"])
	sim_lb.deck.draw_pile.clear()
	sim_lb.deck.hand.clear()
	sim_lb.deck.discard_pile.clear()
	sim_lb.deck.limbo.clear()
	sim_lb.deck.hand.append(sim_lb.deck.master_deck[0].duplicate(true)) # C05
	sim_lb.deck.discard_pile.append(sim_lb.deck.master_deck[1].duplicate(true)) # C06
	sim_lb.deck.energy = 3
	var lb_any_tid: int = sim_lb.towers.keys()[0]
	sim_lb.towers[lb_any_tid]["overclock_timer"] = 5.0 # Activate C05 draw_if_overclock
	sim_lb._push_undo_snapshot()
	_assert(sim_lb.can_undo(), "Setup: undo snapshot exists before playing C05 in WAVE_PREP")
	var c05_play := sim_lb.play_card_build_or_cast(int(sim_lb.deck.master_deck[0]["uid"]), Board6x6.to_idx(0, 2))
	_assert(bool(c05_play["ok"]), "Playing C05 with Overclock active must succeed")
	_assert(not sim_lb.can_undo(), "Playing C05 (conditional draw) in WAVE_PREP must clear _undo_stack")
	_assert(sim_lb.deck.limbo.is_empty(), "Limbo must be empty after spell resolution finishes")
	_assert(sim_lb.deck.hand.size() == 1 and String(sim_lb.deck.hand[0]["id"]) == "C06", "C05 draw effect must draw C06, NOT reshuffle/draw itself!")
	_assert(sim_lb.deck.discard_pile.size() == 1 and String(sim_lb.deck.discard_pile[0]["id"]) == "C05", "Played C05 must land in discard_pile after resolution")
	_assert(bool(sim_lb.verify_deck_invariants()["ok"]), "Deck invariants must hold after Limbo resolution")

	# Test 15: Card-Game Stress (250 random draw/discard/limbo cycles) & Fisher-Yates Uniformity Chi-Square
	var stress_rng := SeededRng.new(9001)
	var stress_dc := DeckController.new()
	stress_dc.setup(stress_rng, data["cards"], data["starter_deck"], data["legends"])
	var all_stress_ok := true
	for _cyc in range(250):
		var roll := stress_rng.randi_range("deck", 0, 2)
		if roll == 0 or stress_dc.hand.is_empty():
			stress_dc.draw_one()
		elif roll == 1:
			var hi := stress_rng.randi_range("deck", 0, stress_dc.hand.size() - 1)
			stress_dc.discard_from_hand(int(stress_dc.hand[hi]["uid"]))
		else:
			var hi := stress_rng.randi_range("deck", 0, stress_dc.hand.size() - 1)
			var u := int(stress_dc.hand[hi]["uid"])
			stress_dc.move_hand_to_limbo(u)
			stress_dc.finish_limbo_card(u, true)
		if not bool(stress_dc.verify_zone_invariants()["ok"]):
			all_stress_ok = false
			break
	_assert(all_stress_ok, "250 random draw/discard/limbo cycles must preserve zone invariants on every step")

	var shuf_rng := SeededRng.new(424242)
	var perm_counts: Dictionary = {}
	for _s in range(12000):
		var a := [0, 1, 2, 3]
		shuf_rng.shuffle("deck", a)
		var k := "%d,%d,%d,%d" % [a[0], a[1], a[2], a[3]]
		perm_counts[k] = int(perm_counts.get(k, 0)) + 1
	var chi_sq := 0.0
	for k in perm_counts.keys():
		var diff := float(perm_counts[k]) - 500.0
		chi_sq += (diff * diff) / 500.0
	print("  [BENCH] 12000x 4-card Fisher-Yates chi-square = %.3f (threshold < 41.6, perms=%d)" % [chi_sq, perm_counts.size()])
	_assert(perm_counts.size() == 24 and chi_sq < 41.6, "Shuffle uniformity chi-square must be < 41.6 (got %.3f, perms=%d)" % [chi_sq, perm_counts.size()])

	# Test 16: Next-Wave Threat Preview
	var sim_pv := SimEngine.new()
	sim_pv.init_with_data(data, 6505)
	var pv1 := sim_pv.get_next_wave_preview()
	_assert(not bool(pv1["final_wave"]) and int(pv1["wave"]) == 2 and int(pv1["counts"].get("sprinter", 0)) == 7 and int(pv1["counts"].get("rift_stalker", 0)) == 3 and not bool(pv1["has_boss"]), "Wave 1 preview must show Wave 2 with 7 sprinters, 3 rift_stalkers, and no boss")
	sim_pv.wave_index = 4
	var pv4 := sim_pv.get_next_wave_preview()
	_assert(not bool(pv4["final_wave"]) and int(pv4["wave"]) == 5 and bool(pv4["has_boss"]), "Wave 4 preview must show Wave 5 boss warning")
	sim_pv.wave_index = 5
	var pv5 := sim_pv.get_next_wave_preview()
	_assert(bool(pv5["final_wave"]) and int(pv5["wave"]) == 5, "Wave 5 preview must report final_wave == true")

	# Test 17: Aegis Weaver +18 Armor Aura applied to nearby allies & cleared on death / isolation
	var sim_aw := SimEngine.new()
	sim_aw.init_with_data(data, 7101)
	sim_aw.wave_index = 3
	sim_aw._spawn_enemy("aegis_weaver")
	var aw: Dictionary = sim_aw.enemies.back()
	aw["fx"] = 2.0
	aw["fy"] = 3.5
	sim_aw._spawn_enemy("crawler")
	var ally_near: Dictionary = sim_aw.enemies.back()
	ally_near["fx"] = 3.2 # distance 1.2 <= 1.85
	ally_near["fy"] = 3.5
	sim_aw._spawn_enemy("crawler")
	var ally_far: Dictionary = sim_aw.enemies.back()
	ally_far["fx"] = 4.6 # distance 2.6 > 1.85
	ally_far["fy"] = 3.5
	sim_aw._refresh_enemy_auras()
	_assert(is_equal_approx(float(aw["aura_armor"]), 0.0), "Aegis Weaver must NOT buff its own aura_armor")
	_assert(is_equal_approx(float(ally_near["aura_armor"]), 18.0), "Nearby ally within 1.85 tiles must get +18 aura_armor")
	_assert(is_equal_approx(float(ally_far["aura_armor"]), 0.0), "Distant ally outside 1.85 tiles must get +0 aura_armor")
	var dmg_no_aura := DamagePipeline.calculate_damage(100.0, "KINETIC", 0.0, 0.0, 0.0, 1.0, 0.0, ally_far)
	var dmg_with_aura := DamagePipeline.calculate_damage(100.0, "KINETIC", 0.0, 0.0, 0.0, 1.0, 0.0, ally_near)
	_assert(int(dmg_with_aura["damage"]) < int(dmg_no_aura["damage"]), "Aegis aura_armor must reduce incoming damage in DamagePipeline (%d < %d)" % [int(dmg_with_aura["damage"]), int(dmg_no_aura["damage"])])
	# Killing weaver removes aura immediately
	sim_aw._apply_direct_damage(aw, 99999.0, "AETHER", 1.0, false, false, false, true)
	_assert(not bool(aw["alive"]) and is_equal_approx(float(ally_near["aura_armor"]), 0.0), "Killing Aegis Weaver must clear ally aura_armor immediately")

	# Test 18: Rift Stalker phase-blink triggers when free, emits event, and is suppressed by Vanguard block or Slow!
	var sim_rs := SimEngine.new()
	sim_rs.init_with_data(data, 7202)
	sim_rs.towers.clear()
	sim_rs.board.tower_ids.fill(-1)
	sim_rs._recompute_path_and_conduits()
	sim_rs.start_wave_combat()
	sim_rs._spawn_enemy("rift_stalker")
	var rs: Dictionary = sim_rs.enemies.back()
	rs["fx"] = 0.5
	rs["fy"] = 3.5
	rs["phase_timer"] = 0.05
	var start_fx := float(rs["fx"])
	var start_fy := float(rs["fy"])
	sim_rs.drain_events()
	for _tk in range(3):
		sim_rs.step(SimEngine.FIXED_DT)
	var saw_dash := false
	for ev in sim_rs.drain_events():
		if String(ev["type"]) == "enemy_phase_dash":
			saw_dash = true
	var dash_dist := sqrt(pow(float(rs["fx"]) - start_fx, 2) + pow(float(rs["fy"]) - start_fy, 2))
	_assert(saw_dash and dash_dist > 0.8, "Unblocked/uncontrolled Rift Stalker must phase-dash along BFS path and emit enemy_phase_dash (dist=%.2f, pos=(%.2f,%.2f)->(%.2f,%.2f))" % [dash_dist, start_fx, start_fy, float(rs["fx"]), float(rs["fy"])])
	# Slowed Rift Stalker must NOT dash
	rs["slow_timer"] = 2.0
	rs["phase_timer"] = 0.01
	sim_rs.drain_events()
	sim_rs.step(SimEngine.FIXED_DT)
	var dash_while_slow := false
	for ev in sim_rs.drain_events():
		if String(ev["type"]) == "enemy_phase_dash":
			dash_while_slow = true
	_assert(not dash_while_slow, "Slowed Rift Stalker must NOT phase-dash")
	# Blocked Rift Stalker must NOT dash
	rs["slow_timer"] = 0.0
	rs["blocked_by_tid"] = 999
	sim_rs.towers[999] = { "id": 999, "def_id": "L01", "name": "KAZURA", "tag": "PYRO", "deploy_slot": "PATH", "color": "#FF5A1F", "level": 1, "cell_idx": Board6x6.to_idx(2, 3), "hp": 300.0, "max_hp": 300.0, "block_cap": 2, "blocked_enemy_ids": [int(rs["id"])], "cooldown": 99.0, "overclock_timer": 0.0, "overclock_mult": 1.0, "total_dmg": 0.0, "targeting_mode": "FIRST" }
	rs["phase_timer"] = 0.01
	sim_rs.drain_events()
	sim_rs.step(SimEngine.FIXED_DT)
	var dash_while_blk := false
	for ev in sim_rs.drain_events():
		if String(ev["type"]) == "enemy_phase_dash":
			dash_while_blk = true
	_assert(not dash_while_blk, "Blocked Rift Stalker must NOT phase-dash")

	# Test 19: Relics R04..R08 effects + 3-relic unique offer sampling + Wave 2 & 4 Vault Cadence
	var sim_rel := SimEngine.new()
	sim_rel.init_with_data(data, 7303)
	sim_rel.wave_index = 2
	sim_rel.phase = SimEngine.Phase.DRAFT_REWARD
	sim_rel.pick_draft_card("SKIP_HEAL")
	_assert(sim_rel.phase == SimEngine.Phase.RELIC_REWARD and sim_rel.current_relic_offers.size() == 3, "Wave 2 clear must open 3-Relic Vault offer")
	var unique_set := {}
	for ro in sim_rel.current_relic_offers:
		unique_set[ro] = true
	_assert(unique_set.size() == 3, "Relic offer must contain 3 distinct relics")
	var first_rel := sim_rel.current_relic_offers[0]
	_assert(sim_rel.pick_relic(first_rel) and sim_rel.has_relic(first_rel), "Picking offered relic must equip it")
	sim_rel.wave_index = 4
	sim_rel.phase = SimEngine.Phase.DRAFT_REWARD
	sim_rel.pick_draft_card("SKIP_HEAL")
	_assert(sim_rel.phase == SimEngine.Phase.RELIC_REWARD and sim_rel.current_relic_offers.size() == 3 and not sim_rel.current_relic_offers.has(first_rel), "Wave 4 clear must offer 3 unowned relics excluding already-owned")
	# Equip R04..R08 on a fresh Wave 1 run (guaranteed L01, L03, C05 hand!) and test each mechanic deterministically
	var sim_r4 := SimEngine.new()
	sim_r4.init_with_data(data, 7313)
	sim_r4.relics = ["R04", "R05", "R06", "R07", "R08"]
	sim_r4.deck.energy = 10
	var r04_cell := Board6x6.to_idx(1, 4)
	sim_r4.play_card_build_or_cast(_find_card_uid(sim_r4, "L01"), r04_cell)
	var r04_tid := sim_r4.board.tower_ids[r04_cell]
	_assert(r04_tid != -1 and int(sim_r4.towers[r04_tid]["block_cap"]) == 3, "R04 must grant +1 Block capacity to [PATH] Vanguards (2 -> 3)")
	sim_r4.towers[r04_tid]["hp"] = 100.0
	sim_r4.play_card_build_or_cast(_find_card_uid(sim_r4, "L03"), Board6x6.to_idx(3, 4))
	# Place enemy on Row 4 for R07 magnet damage + slow (not on cell (2,4) Foundation — put at (1.5, 4.5) PATH!)
	sim_r4._spawn_enemy("golem")
	var r07_e: Dictionary = sim_r4.enemies.back()
	r07_e["fx"] = 1.5
	r07_e["fy"] = 4.5
	var r07_hp_before := float(r07_e["hp"])
	var energy_before_oc := sim_r4.deck.energy
	var hand_before_oc := sim_r4.deck.hand.size()
	sim_r4._r05_used_this_wave = false
	var r_sh := sim_r4.play_card_shift(_find_card_uid(sim_r4, "C05"), SlabShiftEngine.ShiftKind.ROW_SLIDE, 4, -1)
	_assert(bool(r_sh["ok"]) and bool(r_sh["overclock"]), "Setup: Row 4 shift triggers Overclock")
	_assert(float(sim_r4.towers[r04_tid]["hp"]) > 100.0, "R04 must heal Vanguard 25% Max HP when its slab slides")
	_assert(float(r07_e["hp"]) <= r07_hp_before - 20.0 and float(r07_e["slow_timer"]) >= 1.5, "R07 must deal 20 True DMG and apply 1.6s Slow to shifted enemies")
	_assert(sim_r4.deck.energy == energy_before_oc + 1 and sim_r4.deck.hand.size() >= hand_before_oc, "R05 must grant +1 Energy and draw 1 card on first Overclock each wave")
	# R08 kill gold bonus (+15%, min +1) & held-gold ATK scaling
	sim_r4.gold = 160
	var g_before_kill := sim_r4.gold
	sim_r4._spawn_enemy("crawler")
	var r08_e: Dictionary = sim_r4.enemies.back()
	sim_r4._apply_direct_damage(r08_e, 99999.0, "AETHER", 1.0, false, false, false, true)
	_assert(sim_r4.gold == g_before_kill + 6, "R08 must grant +15%% (min +1) bonus gold on crawler kill (5 -> 6, got +%d)" % (sim_r4.gold - g_before_kill))
	var sim_r8a := SimEngine.new(); sim_r8a.init_with_data(data, 7388); sim_r8a.relics = []; sim_r8a.gold = 400
	var sim_r8b := SimEngine.new(); sim_r8b.init_with_data(data, 7388); sim_r8b.relics = ["R08"]; sim_r8b.gold = 400
	for s_x: SimEngine in [sim_r8a, sim_r8b]:
		s_x._spawn_enemy("golem")
		var ge: Dictionary = s_x.enemies.back()
		ge["fx"] = 2.5; ge["fy"] = 5.5; ge["hp"] = 5000.0; ge["max_hp"] = 5000.0
		var tid_g: int = s_x.board.tower_ids[Board6x6.to_idx(2, 4)]
		s_x.towers[tid_g]["cooldown"] = 0.0
		s_x._tick_towers(0.1)
	_assert(float(sim_r8b.enemies[0]["hp"]) < float(sim_r8a.enemies[0]["hp"]), "R08 must boost Legend ATK (+40% at 400G)")
	# R06 deterministic crit check on Lv2+ tower
	var sim_crit := SimEngine.new()
	sim_crit.init_with_data(data, 7404)
	sim_crit.relics = ["R06"]
	var cr_tid: int = sim_crit.board.tower_ids[Board6x6.to_idx(2, 4)]
	sim_crit.towers[cr_tid]["level"] = 2
	sim_crit.towers[cr_tid]["cooldown"] = 0.0
	var saw_crit_spike := false
	var saw_crit_flag := false
	for _att in range(40):
		sim_crit._spawn_enemy("crawler")
		var ce: Dictionary = sim_crit.enemies.back()
		ce["fx"] = 2.5
		ce["fy"] = 5.5
		ce["hp"] = 5000.0
		ce["max_hp"] = 5000.0
		sim_crit.towers[cr_tid]["cooldown"] = 0.0
		sim_crit.drain_events()
		sim_crit._tick_towers(0.1)
		for ev in sim_crit.drain_events():
			if String(ev["type"]) == "enemy_damaged" and int(ev["damage"]) >= 30:
				saw_crit_spike = true
			if String(ev["type"]) == "enemy_damaged" and bool(ev.get("is_crit", false)):
				saw_crit_flag = true
		ce["alive"] = false
	_assert(saw_crit_spike and saw_crit_flag, "R06 must trigger 1.75x Crits AND emit is_crit=true on Lv2+ Legends deterministically")

	# Test 20: Hazard Levels 0..3 scaling + Hazard III Dual Boss Slam (65% & 30%, 5.5s lock)
	var sh0 := SimEngine.new(); sh0.init_with_data(data, 7500, null, 0)
	var sh1 := SimEngine.new(); sh1.init_with_data(data, 7500, null, 1)
	var sh2 := SimEngine.new(); sh2.init_with_data(data, 7500, null, 2)
	var sh3 := SimEngine.new(); sh3.init_with_data(data, 7500, null, 3)
	_assert(sh0.core_hp == 15 and sh1.core_hp == 15 and sh2.core_hp == 12 and sh3.core_hp == 10, "Hazard Core HP must scale 15->15->12->10")
	sh0._spawn_enemy("golem")
	sh3._spawn_enemy("golem")
	_assert(float(sh3.enemies[0]["max_hp"]) > float(sh0.enemies[0]["max_hp"]) * 1.50 and is_equal_approx(float(sh3.enemies[0]["armor"]), float(sh0.enemies[0]["armor"]) + 10.0), "Hazard III must scale HP by 1.55x and add +10 Armor")
	sh3.wave_index = 5
	sh3.start_wave_combat()
	sh3._spawn_enemy("anchor_brute")
	var h3_boss: Dictionary = sh3.enemies.back()
	h3_boss["hp"] = float(h3_boss["max_hp"]) * 0.60
	var slam_locks := 0
	var slam_rows: Array[int] = []
	for _tk in range(75):
		sh3.step(SimEngine.FIXED_DT)
		for ev in sh3.drain_events():
			if String(ev["type"]) == "boss_row_locked" and is_equal_approx(float(ev["duration"]), 5.5):
				slam_locks += 1
				slam_rows.append(int(ev["row"]))
	h3_boss["hp"] = float(h3_boss["max_hp"]) * 0.25
	for _tk in range(75):
		sh3.step(SimEngine.FIXED_DT)
		for ev in sh3.drain_events():
			if String(ev["type"]) == "boss_row_locked" and is_equal_approx(float(ev["duration"]), 5.5):
				slam_locks += 1
				slam_rows.append(int(ev["row"]))
	_assert(slam_locks == 2 and slam_rows.size() == 2 and slam_rows[0] != slam_rows[1], "Hazard III Anchor Brute must execute dual 5.5s slams on TWO DISTINCT rows (got %d, rows=%s)" % [slam_locks, str(slam_rows)])

	# Test 21: Endless Overdrive Mode (Wave 5 Victory -> Wave 6 Prep, Wave 8 Boss, preview & deck invariants!)
	var sim_end := SimEngine.new()
	sim_end.init_with_data(data, 7606, null, 2)
	sim_end.phase = SimEngine.Phase.VICTORY
	sim_end.wave_index = 5
	sim_end.core_hp = 6
	var e_res := sim_end.enter_endless_mode()
	_assert(bool(e_res["ok"]) and sim_end.endless_mode and sim_end.wave_index == 6 and sim_end.phase == SimEngine.Phase.WAVE_PREP and sim_end.core_hp == 9, "enter_endless_mode() must transition Victory -> Wave 6 Prep and restore +3 Core HP")
	var pv_end := sim_end.get_next_wave_preview()
	_assert(not bool(pv_end["final_wave"]) and int(pv_end["wave"]) == 7, "Endless preview must never report final_wave == true")
	var w8_def := sim_end._build_endless_wave_def(8)
	var w8_has_boss := false
	for grp in w8_def["groups"]:
		if String(grp["enemy_id"]) == "anchor_brute":
			w8_has_boss = true
	_assert(w8_has_boss, "Endless Wave 8 must spawn anchor_brute Boss")
	_assert(bool(sim_end.verify_deck_invariants()["ok"]), "Deck invariants must hold after entering Endless mode")

	# Test 22: Mid-run Auto-Save JSON round-trip (serialize -> stringify -> parse -> restore!)
	var sim_src := SimEngine.new()
	sim_src.init_with_data(data, 98765, null, 2)
	sim_src.wave_index = 6
	sim_src.endless_mode = true
	sim_src.core_hp = 9
	sim_src.gold = 145
	sim_src.relics = ["R01", "R04"]
	sim_src.deck.energy = 6
	var rt_l03_uid := _find_card_uid(sim_src, "L03")
	var dep_ok := sim_src.play_card_build_or_cast(rt_l03_uid, Board6x6.to_idx(3, 4))
	_assert(bool(dep_ok["ok"]), "Setup Test 22: Deploy L03 at (3,4)")
	var rt_l03_tid := sim_src.board.tower_ids[Board6x6.to_idx(3, 4)]
	sim_src.cycle_tower_targeting(rt_l03_tid) # FIRST -> STRONGEST
	var rt_l03_cost := int(sim_src.towers[rt_l03_tid]["deploy_cost"])
	sim_src.board.add_row_heat(4)
	sim_src.triad_cooldowns["TEST_TRIAD"] = 3.25
	sim_src._recompute_run_score()
	var ser_raw := sim_src.serialize_run_state()
	_assert(typeof(ser_raw["seed_value"]) == TYPE_STRING, "seed_value must be serialized as string to preserve precision")
	var json_str := JSON.stringify(ser_raw)
	var parsed_state = JSON.parse_string(json_str)
	_assert(typeof(parsed_state) == TYPE_DICTIONARY, "Serialized run state must parse cleanly back from JSON")

	var sim_dst := SimEngine.new()
	var r_ok := sim_dst.restore_run_state(parsed_state as Dictionary, data, null)
	_assert(r_ok, "restore_run_state() must succeed on JSON round-tripped dictionary")
	_assert(int(sim_dst.rng.master_seed) == 98765 and sim_dst.wave_index == 6 and sim_dst.hazard_level == 2 and sim_dst.endless_mode, "Restored run must match seed, wave, hazard, and endless_mode")
	_assert(sim_dst.core_hp == 9 and sim_dst.max_core_hp == 12 and sim_dst.gold == 145 and sim_dst.relics.size() == 2 and sim_dst.has_relic("R04"), "Restored run must match core_hp, max_core_hp, gold, and relics")
	var all_int_keys := true
	for tk in sim_dst.towers.keys():
		if typeof(tk) != TYPE_INT:
			all_int_keys = false
	_assert(all_int_keys and sim_dst.towers.has(rt_l03_tid), "Restored towers Dictionary must have integer keys after JSON round-trip")
	_assert(String(sim_dst.towers[rt_l03_tid]["targeting_mode"]) == "STRONGEST" and int(sim_dst.towers[rt_l03_tid]["deploy_cost"]) == rt_l03_cost, "Restored tower must preserve targeting_mode and deploy_cost")
	_assert(sim_dst.board.row_heat[4] == 1 and is_equal_approx(float(sim_dst.triad_cooldowns.get("TEST_TRIAD", 0.0)), 3.25), "Restored valid WAVE_PREP must preserve board heat and prep triad cooldowns")
	_assert(sim_dst.deck.hand.size() == sim_src.deck.hand.size() and sim_dst.deck.draw_pile.size() == sim_src.deck.draw_pile.size() and bool(sim_dst.verify_deck_invariants()["ok"]), "Restored deck piles and invariants must match identically")
	var rec_after := sim_dst.recall_legend(rt_l03_tid)
	_assert(bool(rec_after["ok"]) and bool(sim_dst.verify_deck_invariants()["ok"]), "Recalling a player Legend after JSON restore must succeed and keep deck invariants")

	# Test 23: BinderStore isolated autosave CRUD, Career Profile & 10 Milestones evaluation!
	var iter4_binder_path := "user://_test_iter4_binder.json"
	var iter4_save_path := "user://_test_iter4_autosave.json"
	for tp: String in [iter4_binder_path, iter4_save_path]:
		BinderStore.remove_save_files(tp)
		for ext: String in ["", ".bak", ".tmp"]:
			_assert(not FileAccess.file_exists(tp + ext), "Temp test file cleaned up: %s%s" % [tp, ext])
	var tb := BinderStore.new(iter4_binder_path, iter4_save_path)
	_assert(not tb.has_active_run(), "Fresh temp BinderStore must have no active autosave")
	_assert(tb.save_active_run(parsed_state as Dictionary) and tb.has_active_run(), "save_active_run() must persist autosave cleanly")
	var sum := tb.get_active_run_summary()
	_assert(int(sum["wave"]) == 6 and int(sum["hazard"]) == 2 and bool(sum["endless"]), "get_active_run_summary() must expose wave, hazard, endless")
	tb.clear_active_run()
	_assert(not tb.has_active_run(), "clear_active_run() must delete autosave")

	var new_ms := tb.evaluate_milestones({
		"overclock_triggers": 2, "max_tower_level": 3, "vanguard_drags": 6,
		"boss_slain": true, "heirloom_engraved": true, "victory": true,
		"core_hp": 10, "max_core_hp": 10, "hazard_level": 3,
		"wave_reached": 9, "endless_mode": true,
	})
	_assert(new_ms.size() == 9 and not tb.has_milestone("M10_GRAND_COLLECTOR") and tb.count_high_tier_legends() == 0, "M10_GRAND_COLLECTOR must stay locked on fresh 6-owned profile until 3+ Legends reach finish_tier >= 3 (got %d/10)" % new_ms.size())
	tb.record_card_acquired({ "id": "L01", "finish_tier": 3, "seal_id": "BULWARK" })
	tb.record_card_acquired({ "id": "L02", "finish_tier": 3, "seal_id": "VOLTAIC" })
	tb.record_card_acquired({ "id": "L03", "finish_tier": 4, "seal_id": "SWIFT" })
	var m10_ms := tb.evaluate_milestones({})
	_assert(tb.count_high_tier_legends() == 3 and m10_ms.has("M10_GRAND_COLLECTOR") and tb.milestones.size() == 10, "M10_GRAND_COLLECTOR must unlock once 3+ distinct Legends reach finish_tier >= 3")
	var dup_ms := tb.evaluate_milestones({ "overclock_triggers": 5, "victory": true })
	_assert(dup_ms.is_empty(), "Re-evaluating already-unlocked Milestones must return empty array")
	tb.record_run_result(sim_dst, true)
	var tb_reloaded := BinderStore.new(iter4_binder_path, iter4_save_path)
	_assert(int(tb_reloaded.career["runs_played"]) == 1 and int(tb_reloaded.career["victories"]) == 1 and int(tb_reloaded.career["highest_hazard"]) == 2 and tb_reloaded.milestones.size() == 10, "Career stats and milestones must persist cleanly across BinderStore reload")
	for tp: String in [iter4_binder_path, iter4_save_path]:
		BinderStore.remove_save_files(tp)
		for ext: String in ["", ".bak", ".tmp"]:
			_assert(not FileAccess.file_exists(tp + ext), "Temp test file cleaned up: %s%s" % [tp, ext])

	# Test 24: AudioManager.set_music_intensity() headless safety
	var am_node: Node = root.get_node_or_null("AudioManager")
	var am_owned := false
	if am_node == null:
		var am_script: GDScript = load("res://src/autoloads/audio_manager.gd")
		if am_script != null:
			am_node = am_script.new()
			am_owned = true
	if am_node != null:
		am_node.set_music_intensity(0.78)
		_assert(is_equal_approx(float(am_node.music_intensity), 0.78), "AudioManager.set_music_intensity(0.78) must update music_intensity in headless mode")
		am_node.set_music_intensity(2.5)
		_assert(is_equal_approx(float(am_node.music_intensity), 1.0), "AudioManager.set_music_intensity() must clamp values > 1.0")
		am_node.set_music_intensity(-0.5)
		_assert(is_equal_approx(float(am_node.music_intensity), 0.0), "AudioManager.set_music_intensity() must clamp values < 0.0")
		am_node.set_music_intensity(NAN)
		_assert(is_equal_approx(float(am_node.music_intensity), 0.0), "AudioManager.set_music_intensity(NAN) must ignore NaN safely")
		am_node.set_music_intensity(1.0)
		am_node._process(0.5)
		_assert(float(am_node._current_intensity) > 0.5, "AudioManager._process() must smoothly ramp _current_intensity toward music_intensity")
		am_node.set_music_intensity(0.0)
		am_node._process(5.0)
		if am_owned:
			am_node.free()
	else:
		_assert(false, "AudioManager script must load cleanly")

	# Test 25: Iteration 5A mid-combat restore sanitization & relic offer dedup
	var sim_mc := SimEngine.new()
	sim_mc.init_with_data(data, 8888, null, 0)
	sim_mc.relics = ["R01"]
	sim_mc.deck.energy = 10
	var mc_vg_cell := Board6x6.to_idx(1, 4)
	sim_mc.play_card_build_or_cast(_find_card_uid(sim_mc, "L01"), mc_vg_cell)
	var mc_vg_tid := sim_mc.board.tower_ids[mc_vg_cell]
	sim_mc.towers[mc_vg_tid]["blocked_enemy_ids"] = [42, 43]
	sim_mc.towers[mc_vg_tid]["hp"] = 50.0
	sim_mc.towers[mc_vg_tid]["overclock_timer"] = 4.5
	sim_mc.towers[mc_vg_tid]["cooldown"] = 2.0
	sim_mc.towers[mc_vg_tid]["hit_flash"] = 0.2
	sim_mc.board.lock_row_temporarily(4, 5.0)
	sim_mc._r05_used_this_wave = true
	sim_mc.triad_cooldowns["DIRTY"] = 3.0
	sim_mc.phase = SimEngine.Phase.WAVE_COMBAT
	var dirty_ser := sim_mc.serialize_run_state()
	dirty_ser["phase"] = SimEngine.Phase.WAVE_COMBAT
	dirty_ser["current_relic_offers"] = ["R01", "R02", "R02", "R03"]
	var sim_clean := SimEngine.new()
	_assert(sim_clean.restore_run_state(dirty_ser, data, null), "restore_run_state() must succeed on coerced mid-combat save")
	var ct: Dictionary = sim_clean.towers[mc_vg_tid]
	_assert(sim_clean.phase == SimEngine.Phase.WAVE_PREP, "Mid-combat save must coerce safely back to WAVE_PREP")
	_assert((ct["blocked_enemy_ids"] as Array).is_empty() and is_equal_approx(float(ct["hp"]), float(ct["max_hp"])), "Restored Vanguard must clear blocked_enemy_ids and recover full hp=max_hp")
	_assert(is_equal_approx(float(ct["overclock_timer"]), 0.0) and is_equal_approx(float(ct["cooldown"]), 0.0) and is_equal_approx(float(ct["hit_flash"]), 0.0), "Restored towers must sanitize overclock, cooldown, and hit_flash")
	_assert(is_equal_approx(sim_clean.board.temp_lock_timers[Board6x6.to_idx(0, 4)], 0.0) and not sim_clean._r05_used_this_wave and sim_clean.triad_cooldowns.is_empty(), "Restored WAVE_PREP must clear boss row locks, R05 flag, and triad cooldowns")
	_assert(sim_clean.current_relic_offers.size() == 2 and not sim_clean.current_relic_offers.has("R01"), "Restored relic offers must deduplicate and filter already-owned relics")

	# Test 26: SettingsStore Pure Core Persistence, v1->v2 Migration & Sanitization
	var test_settings_path := "user://_test_core_settings.json"
	BinderStore.remove_save_files(test_settings_path)
	var st := SettingsStore.new(test_settings_path)
	_assert(is_equal_approx(SettingsStore.DEFAULT_SHAKE_STRENGTH, 0.80), "SettingsStore.DEFAULT_SHAKE_STRENGTH must be 0.80")
	_assert(is_equal_approx(st.shake_strength, 0.80) and st.shake_enabled and not st.reduce_flashing and not st.reduce_camera_motion, "SettingsStore must initialize expected defaults")
	st.shake_strength = 0.55
	st.reduce_flashing = true
	st.reduce_camera_motion = true
	st.bgm_volume = 0.40
	st.sfx_volume = 0.85
	st.muted = true
	st.slowmo_mode = 1
	st.lang = "EN"
	_assert(st.save_to_disk(), "SettingsStore.save_to_disk() first save must succeed to isolated temp file")
	_assert(st.save_to_disk() and FileAccess.file_exists(test_settings_path + ".bak"), "SettingsStore second save must create .bak companion file")
	var st_reload := SettingsStore.new(test_settings_path)
	_assert(st_reload.load_from_disk(), "SettingsStore.load_from_disk() must reload v2 JSON")
	_assert(
		is_equal_approx(st_reload.shake_strength, 0.55)
		and st_reload.reduce_flashing and st_reload.reduce_camera_motion
		and is_equal_approx(st_reload.bgm_volume, 0.40) and is_equal_approx(st_reload.sfx_volume, 0.85)
		and st_reload.muted and st_reload.slowmo_mode == 1 and st_reload.lang == "EN",
		"SettingsStore round-trip must preserve all settings fields"
	)
	st_reload.apply_dict({ "shake_strength": NAN, "bgm_volume": INF, "sfx_volume": -INF, "slowmo_mode": NAN })
	_assert(
		is_equal_approx(st_reload.shake_strength, 0.55)
		and is_equal_approx(st_reload.bgm_volume, 0.40)
		and is_equal_approx(st_reload.sfx_volume, 0.85)
		and st_reload.slowmo_mode == 1,
		"SettingsStore must reject NaN/Inf inputs without overwriting valid values"
	)
	st_reload.apply_dict({ "slowmo_mode": 1e30 })
	_assert(st_reload.slowmo_mode == 2, "SettingsStore must clamp extreme finite float slowmo_mode to 2")
	st_reload.apply_dict({ "slowmo_mode": -1e30 })
	_assert(st_reload.slowmo_mode == 0, "SettingsStore must clamp negative extreme finite float slowmo_mode to 0")
	var v1_migrated := SettingsStore.migrate_settings_dict({ "version": 1, "shake_enabled": false })
	_assert(int(v1_migrated.get("version", 0)) == SettingsStore.SCHEMA_VERSION and is_equal_approx(float(v1_migrated.get("shake_strength", 1.0)), 0.0) and not bool(v1_migrated.get("reduce_camera_motion", true)), "SettingsStore v1->v2 migration must map disabled shake to 0.0 and default reduce_camera_motion=false")
	BinderStore.remove_save_files(test_settings_path)
	var bad_sf := FileAccess.open(test_settings_path, FileAccess.WRITE)
	_assert(bad_sf != null, "Setup must write corrupt settings JSON file")
	if bad_sf != null:
		bad_sf.store_string("{invalid-settings-json")
		bad_sf.close()
	var st_corrupt := SettingsStore.new(test_settings_path)
	_assert(not st_corrupt.load_from_disk() and st_corrupt.last_load_error == "CORRUPT", "SettingsStore.load_from_disk() must return false with last_load_error='CORRUPT' on corrupt JSON (got '%s')" % st_corrupt.last_load_error)
	BinderStore.remove_save_files(test_settings_path)
	for ext: String in ["", ".bak", ".tmp"]:
		_assert(not FileAccess.file_exists(test_settings_path + ext), "Temp settings file cleaned up: %s%s" % [test_settings_path, ext])

	# Test 27: Automated src/core/ Recursive Zero-SceneTree Purity Gate
	var core_files: Array[String] = []
	var scan_ok := _collect_gd_files_recursive("res://src/core", core_files)
	_assert(scan_ok, "Must recursively open res://src/core for purity scan")
	var re_extends := RegEx.new()
	_assert(re_extends.compile("(?m)^\\s*extends\\s+([A-Za-z_]\\w*)") == OK, "re_extends regex compiles")
	var re_extends_any := RegEx.new()
	_assert(re_extends_any.compile("(?m)^\\s*extends\\s+\\S+") == OK, "re_extends_any regex compiles")
	var re_get_tree := RegEx.new()
	_assert(re_get_tree.compile("\\bget_tree\\s*\\(") == OK, "re_get_tree regex compiles")
	var re_main_loop := RegEx.new()
	_assert(re_main_loop.compile("\\bEngine\\.get_main_loop\\s*\\(") == OK, "re_main_loop regex compiles")
	for fpath: String in core_files:
		var src := FileAccess.get_file_as_string(fpath)
		var stripped := _strip_gd_comments_and_strings(src)
		var ext_matches := re_extends.search_all(stripped)
		var ext_any_matches := re_extends_any.search_all(stripped)
		var all_refcounted := ext_matches.size() >= 1 and ext_matches.size() == ext_any_matches.size()
		for m: RegExMatch in ext_matches:
			if m.get_string(1) != "RefCounted":
				all_refcounted = false
		_assert(all_refcounted, "%s must extend RefCounted only (found %d/%d matches)" % [fpath, ext_matches.size(), ext_any_matches.size()])
		_assert(re_get_tree.search(stripped) == null, "%s must not call get_tree()" % fpath)
		_assert(re_main_loop.search(stripped) == null, "%s must not call Engine.get_main_loop()" % fpath)
	_assert(core_files.size() >= 10, "Expected at least 10 pure .gd scripts in src/core/, scanned %d" % core_files.size())

	print("=== RESULTS: %d PASSED | %d FAILED ===" % [passed, failed])
	quit(0 if failed == 0 else 1)


func _find_card_uid(sim: SimEngine, card_id: String) -> int:
	for c in sim.deck.hand:
		if String(c["id"]) == card_id:
			return int(c["uid"])
	return -1


func _collect_gd_files_recursive(dir_path: String, out_files: Array[String]) -> bool:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return false
	dir.list_dir_begin()
	var fname := dir.get_next()
	while fname != "":
		if dir.current_is_dir():
			if not fname.begins_with("."):
				if not _collect_gd_files_recursive(dir_path.path_join(fname), out_files):
					dir.list_dir_end()
					return false
		elif fname.ends_with(".gd"):
			out_files.append(dir_path.path_join(fname))
		fname = dir.get_next()
	dir.list_dir_end()
	return true


func _strip_gd_comments_and_strings(src: String) -> String:
	var out := ""
	var n := src.length()
	var i := 0
	var quote := ""
	var triple := false
	while i < n:
		var ch := src.substr(i, 1)
		if quote != "":
			if triple:
				if i + 2 < n and src.substr(i, 3) == quote:
					out += "\"\""
					i += 3
					quote = ""
					triple = false
				else:
					if ch == "\n":
						out += "\n"
					i += 1
			else:
				if ch == "\\" and i + 1 < n:
					var next_ch := src.substr(i + 1, 1)
					if next_ch == "\n":
						out += "\n"
					i += 2
				elif ch == quote:
					out += quote
					i += 1
					quote = ""
				else:
					if ch == "\n":
						out += "\n"
					i += 1
			continue
		if ch == "#":
			while i < n and src.substr(i, 1) != "\n":
				i += 1
			continue
		if (ch == "\"" or ch == "'"):
			if i + 2 < n and src.substr(i, 3) == ch + ch + ch:
				quote = ch + ch + ch
				triple = true
				i += 3
			else:
				quote = ch
				triple = false
				out += ch
				i += 1
			continue
		out += ch
		i += 1
	return out
