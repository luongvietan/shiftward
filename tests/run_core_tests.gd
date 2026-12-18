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
	_assert(not bool(pv1["final_wave"]) and int(pv1["wave"]) == 2 and int(pv1["counts"].get("sprinter", 0)) == 8 and not bool(pv1["has_boss"]), "Wave 1 preview must show Wave 2 with 8 sprinters and no boss")
	sim_pv.wave_index = 4
	var pv4 := sim_pv.get_next_wave_preview()
	_assert(not bool(pv4["final_wave"]) and int(pv4["wave"]) == 5 and bool(pv4["has_boss"]), "Wave 4 preview must show Wave 5 boss warning")
	sim_pv.wave_index = 5
	var pv5 := sim_pv.get_next_wave_preview()
	_assert(bool(pv5["final_wave"]) and int(pv5["wave"]) == 5, "Wave 5 preview must report final_wave == true")

	print("=== RESULTS: %d PASSED | %d FAILED ===" % [passed, failed])
	quit(0 if failed == 0 else 1)


func _find_card_uid(sim: SimEngine, card_id: String) -> int:
	for c in sim.deck.hand:
		if String(c["id"]) == card_id:
			return int(c["uid"])
	return -1
