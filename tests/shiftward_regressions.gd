extends SceneTree
## Phase 6B Technical Review — Automated Regression Suite (Items 1-7)
## Exit codes:
##   0 = all assertions passed
##   1 = one or more regression assertions failed
##   2 = failed to reproduce precondition / setup error
## Usage:
##   godot --headless --path . --script res://tests/shiftward_regressions.gd
##   godot --headless --path . --script res://tests/shiftward_regressions.gd -- --check-bounds

const DataRegistryScript = preload("res://src/autoloads/data_registry.gd")

var _passed: int = 0
var _failed: int = 0
var _setup_failed: bool = false
var _check_bounds: bool = false


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		printerr("  [FAIL] " + msg)


func _require_setup(cond: bool, msg: String) -> bool:
	if not cond:
		_setup_failed = true
		printerr("  [SETUP_ERROR] " + msg)
		return false
	return true


func _find_hand_uid(sim: SimEngine, card_id: String) -> int:
	for c in sim.deck.hand:
		if String(c["id"]) == card_id:
			return int(c["uid"])
	return -1


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--check-bounds":
			_check_bounds = true

	var data: Dictionary = DataRegistryScript.load_bundle_static()
	if not _require_setup(not data.is_empty() and data.has("cards"), "DataRegistry bundle loaded"):
		quit(2)
		return

	print("=== SHIFTWARD TECHNICAL REVIEW REGRESSION SUITE (check_bounds=%s) ===" % str(_check_bounds))

	_test_1_undo_overclock_and_r05(data)
	_test_2_continue_prep_vs_combat_coerced(data)
	_test_3_save_missing_deck_and_bak_fallback(data)
	_test_4_heirloom_transactional_write(data)
	_test_5_endless_career_watermark_no_double_count(data)
	_test_6_relic_offer_enforcement(data)
	_test_7_shift_validation_and_bounds(data)

	print("=== REGRESSIONS: %d PASSED | %d FAILED | SETUP_ERR=%s ===" % [_passed, _failed, str(_setup_failed)])
	if _setup_failed:
		quit(2)
	else:
		quit(0 if _failed == 0 else 1)


# ------------------------------------------------------------------------------
# 1 (P1): Undo must preserve Overclock preview, triad_cooldowns, R05 & deck RNG
# ------------------------------------------------------------------------------
func _test_1_undo_overclock_and_r05(data: Dictionary) -> void:
	print("-- Test 1: Undo Overclock, triad_cooldowns, R05 & 2-step Undo --")
	var sim := SimEngine.new()
	sim.init_with_data(data, 1001, null, 0)
	sim.relics.append("R05")
	sim.deck.energy = 6

	var l03_uid := _find_hand_uid(sim, "L03")
	var c05_uid := _find_hand_uid(sim, "C05")
	if not _require_setup(l03_uid != -1 and c05_uid != -1, "Seed 1001 hand has L03 and C05"):
		return

	var dep := sim.play_card_build_or_cast(l03_uid, Board6x6.to_idx(3, 4))
	if not _require_setup(bool(dep["ok"]), "Deploy L03 at (3,4)"):
		return

	var prev_before := sim.preview_card_shift(c05_uid, SlabShiftEngine.ShiftKind.ROW_SLIDE, 4, -1)
	if not _require_setup(bool(prev_before["valid"]) and bool(prev_before["will_overclock"]), "Row 4 left shift triggers Overclock"):
		return

	var hand_before_uids: Array[int] = []
	for c in sim.deck.hand:
		hand_before_uids.append(int(c["uid"]))
	var energy_before := sim.deck.energy
	var charges_before := sim.deck.shift_charges

	# Force a reshuffle edge case on R05 draw by moving draw_pile into discard_pile except 0 cards
	while sim.deck.draw_pile.size() > 0:
		sim.deck.discard_pile.append(sim.deck.draw_pile.pop_back())
	# Re-snapshot right before shift (inside play_card_shift)
	var sh1 := sim.play_card_shift(c05_uid, SlabShiftEngine.ShiftKind.ROW_SLIDE, 4, -1)
	if not _require_setup(bool(sh1["ok"]) and bool(sh1["overclock"]), "First Overclock shift succeeds"):
		return
	var r05_drawn_first: int = int(sim.deck.hand.back()["uid"]) if not sim.deck.hand.is_empty() else -1
	_assert(sim._r05_used_this_wave, "T1: R05 flag must activate during Overclock")
	_assert(not sim.triad_cooldowns.is_empty(), "T1: triad_cooldowns must populate during Overclock")

	# Undo shift
	_assert(sim.undo_prep_action(), "T1: First Undo (shift) must succeed")
	_assert(not sim._r05_used_this_wave, "T1: Undo must restore _r05_used_this_wave=false")
	_assert(sim.triad_cooldowns.is_empty(), "T1: Undo must restore triad_cooldowns to pre-shift state")
	_assert(sim.deck.energy == energy_before and sim.deck.shift_charges == charges_before, "T1: Undo must restore energy and shift charges")

	var prev_after := sim.preview_card_shift(c05_uid, SlabShiftEngine.ShiftKind.ROW_SLIDE, 4, -1)
	_assert(
		bool(prev_after["valid"]) == bool(prev_before["valid"])
		and bool(prev_after["will_overclock"]) == bool(prev_before["will_overclock"])
		and is_equal_approx(float(prev_after["overclock_mult"]), float(prev_before["overclock_mult"]))
		and int(prev_after["extra_energy"]) == int(prev_before["extra_energy"])
		and Array(prev_after.get("overclock_triad_keys", [])) == Array(prev_before.get("overclock_triad_keys", [])),
		"T1: Preview before & after Undo must match in triad, mult (%.1f vs %.1f), energy, and validity" % [float(prev_after["overclock_mult"]), float(prev_before["overclock_mult"])]
	)

	var hand_after_uids: Array[int] = []
	for c in sim.deck.hand:
		hand_after_uids.append(int(c["uid"]))
	_assert(hand_after_uids == hand_before_uids, "T1: Hand card UIDs must match identically after Undo")

	# Replay exact same Overclock shift -> R05 must fire again AND reshuffle deterministically to the same card!
	var sh2 := sim.play_card_shift(c05_uid, SlabShiftEngine.ShiftKind.ROW_SLIDE, 4, -1)
	_assert(bool(sh2["ok"]) and bool(sh2["overclock"]) and sim._r05_used_this_wave, "T1: Replaying shift after Undo must re-trigger Overclock & R05")
	var r05_drawn_second: int = int(sim.deck.hand.back()["uid"]) if not sim.deck.hand.is_empty() else -1
	_assert(r05_drawn_second == r05_drawn_first, "T1: Restored RNG must deterministically draw same R05 card after reshuffle (%d vs %d)" % [r05_drawn_second, r05_drawn_first])

	# Consecutive 2-step Undo (undo shift, then undo L03 deploy) + verify pre-existing triad cooldown isn't wiped by later undo!
	_assert(sim.undo_prep_action(), "T1: Undo #1 of 2-step sequence (shift) succeeds")
	_assert(sim.undo_prep_action(), "T1: Undo #2 of 2-step sequence (L03 deploy) succeeds")
	_assert(sim.board.tower_ids[Board6x6.to_idx(3, 4)] == -1 and _find_hand_uid(sim, "L03") == l03_uid, "T1: 2-step Undo must cleanly remove L03 and return it to hand")

	# Verify Undo does NOT wipe cooldowns from an earlier move
	sim.triad_cooldowns["EARLIER_TRIAD"] = 9.5
	var dep2 := sim.play_card_build_or_cast(l03_uid, Board6x6.to_idx(3, 4))
	_assert(bool(dep2["ok"]), "T1: Setup pre-existing triad cooldown check")
	_assert(sim.undo_prep_action(), "T1: Undo deploy with pre-existing triad cooldown succeeds")
	_assert(is_equal_approx(float(sim.triad_cooldowns.get("EARLIER_TRIAD", 0.0)), 9.5), "T1: Undo must preserve pre-existing triad cooldowns from earlier moves")


# ------------------------------------------------------------------------------
# 2 (P1): Continue from valid WAVE_PREP preserves Overclock/cooldowns/R05 & 30-tick parity;
#         coerced mid-combat save still sanitizes cleanly.
# ------------------------------------------------------------------------------
func _test_2_continue_prep_vs_combat_coerced(data: Dictionary) -> void:
	print("-- Test 2: Continue WAVE_PREP fidelity (30-tick parity) vs coerced combat sanitization --")
	var sim_direct := SimEngine.new()
	sim_direct.init_with_data(data, 1001, null, 0)
	sim_direct.relics.append("R05")
	sim_direct.deck.energy = 6
	var l03_uid := _find_hand_uid(sim_direct, "L03")
	var c05_uid := _find_hand_uid(sim_direct, "C05")
	if not _require_setup(l03_uid != -1 and c05_uid != -1, "T2 setup hand has L03 & C05"):
		return
	sim_direct.play_card_build_or_cast(l03_uid, Board6x6.to_idx(3, 4))
	var sh := sim_direct.play_card_shift(c05_uid, SlabShiftEngine.ShiftKind.ROW_SLIDE, 4, -1)
	if not _require_setup(bool(sh["ok"]) and bool(sh["overclock"]), "T2 setup prep Overclock"):
		return

	var oc_tid := -1
	var oc_timer_src := 0.0
	var oc_mult_src := 1.0
	for tid in sim_direct.towers.keys():
		if float(sim_direct.towers[tid]["overclock_timer"]) > 0.0:
			oc_tid = int(tid)
			oc_timer_src = float(sim_direct.towers[tid]["overclock_timer"])
			oc_mult_src = float(sim_direct.towers[tid]["overclock_mult"])
			break
	if not _require_setup(oc_tid != -1 and oc_timer_src > 0.0 and not sim_direct.triad_cooldowns.is_empty(), "T2 setup active prep Overclock state"):
		return

	# Serialize valid WAVE_PREP -> JSON -> Restore into sim_cont
	var ser_json := JSON.stringify(sim_direct.serialize_run_state())
	var parsed: Dictionary = JSON.parse_string(ser_json)
	var sim_cont := SimEngine.new()
	_assert(sim_cont.restore_run_state(parsed, data, null), "T2: Restore valid WAVE_PREP JSON must succeed")
	_assert(sim_cont.phase == SimEngine.Phase.WAVE_PREP, "T2: Restored phase must remain WAVE_PREP")
	_assert(is_equal_approx(float(sim_cont.towers[oc_tid]["overclock_timer"]), oc_timer_src), "T2: Valid WAVE_PREP Continue must preserve tower overclock_timer (got %.2f vs %.2f)" % [float(sim_cont.towers[oc_tid]["overclock_timer"]), oc_timer_src])
	_assert(is_equal_approx(float(sim_cont.towers[oc_tid]["overclock_mult"]), oc_mult_src), "T2: Valid WAVE_PREP Continue must preserve tower overclock_mult")
	_assert(sim_cont.triad_cooldowns == sim_direct.triad_cooldowns, "T2: Valid WAVE_PREP Continue must preserve triad_cooldowns (got %s vs %s)" % [str(sim_cont.triad_cooldowns), str(sim_direct.triad_cooldowns)])
	_assert(sim_cont._r05_used_this_wave == true, "T2: Valid WAVE_PREP Continue must preserve _r05_used_this_wave=true")

	# Step BOTH branches 30 ticks after Start Wave and compare combat state!
	sim_direct.start_wave_combat()
	sim_cont.start_wave_combat()
	for _i in range(30):
		sim_direct.step(SimEngine.FIXED_DT)
		sim_cont.step(SimEngine.FIXED_DT)
	_assert(
		is_equal_approx(float(sim_direct.towers[oc_tid]["overclock_timer"]), float(sim_cont.towers[oc_tid]["overclock_timer"]))
		and is_equal_approx(float(sim_direct.towers[oc_tid]["total_dmg"]), float(sim_cont.towers[oc_tid]["total_dmg"]))
		and sim_direct.kills_total == sim_cont.kills_total
		and sim_direct.enemies.size() == sim_cont.enemies.size(),
		"T2: First 30 ticks after Start Wave must match identically between direct and Continue branches (dmg %.1f vs %.1f)" % [float(sim_direct.towers[oc_tid]["total_dmg"]), float(sim_cont.towers[oc_tid]["total_dmg"])]
	)

	# Contrast: Mid-combat serialized checkpoint MUST still sanitize cleanly when coerced back to WAVE_PREP!
	var combat_ser := JSON.parse_string(JSON.stringify(sim_direct.serialize_run_state())) as Dictionary
	var sim_from_combat := SimEngine.new()
	_assert(sim_from_combat.restore_run_state(combat_ser, data, null), "T2: Coerced combat checkpoint must still restore safely")
	_assert(sim_from_combat.phase == SimEngine.Phase.WAVE_PREP, "T2: Coerced combat checkpoint coerces to WAVE_PREP")
	_assert(is_equal_approx(float(sim_from_combat.towers[oc_tid]["overclock_timer"]), 0.0) and sim_from_combat.triad_cooldowns.is_empty() and not sim_from_combat._r05_used_this_wave, "T2: Coerced combat checkpoint must sanitize overclock_timer, triad_cooldowns, and R05 flag")


# ------------------------------------------------------------------------------
# 3 (P1): Save missing `deck` (or empty master_deck) must be rejected;
#         BinderStore.load_active_run() must fall back to valid `.bak`!
# ------------------------------------------------------------------------------
func _test_3_save_missing_deck_and_bak_fallback(data: Dictionary) -> void:
	print("-- Test 3: Save schema validation (missing deck) & .bak fallback --")
	var sim_ok := SimEngine.new()
	sim_ok.init_with_data(data, 2026, null, 0)
	var valid_save := sim_ok.serialize_run_state()

	# Strip `deck` completely while keeping valid version
	var bad_save := valid_save.duplicate(true)
	bad_save.erase("deck")
	var sim_bad := SimEngine.new()
	_assert(not sim_bad.restore_run_state(bad_save, data, null), "T3: restore_run_state() must reject save missing 'deck'")

	# Also reject empty master_deck
	var empty_deck_save := valid_save.duplicate(true)
	(empty_deck_save["deck"] as Dictionary)["master_deck"] = []
	(empty_deck_save["deck"] as Dictionary)["draw_pile"] = []
	(empty_deck_save["deck"] as Dictionary)["hand"] = []
	(empty_deck_save["deck"] as Dictionary)["discard_pile"] = []
	(empty_deck_save["deck"] as Dictionary)["limbo"] = []
	var sim_empty := SimEngine.new()
	_assert(not sim_empty.restore_run_state(empty_deck_save, data, null), "T3: restore_run_state() must reject save with 0 cards in master_deck")

	# Verify verify_zone_invariants() rejects empty 0-card master_deck
	var dc_empty := DeckController.new()
	_assert(not bool(dc_empty.verify_zone_invariants([])["ok"]), "T3: DeckController.verify_zone_invariants() must return ok=false on empty master_deck")

	# Verify BinderStore.load_active_run() falls back to valid .bak when primary is missing 'deck'!
	var p_bind := "user://_reg_t3_binder.json"
	var p_auto := "user://_reg_t3_autosave.json"
	BinderStore.remove_save_files(p_bind)
	BinderStore.remove_save_files(p_auto)
	var bs := BinderStore.new(p_bind, p_auto)
	_assert(bs.save_active_run(valid_save), "T3: Initial valid autosave write succeeds")
	# Save again so .bak holds valid_save
	_assert(bs.save_active_run(valid_save) and FileAccess.file_exists(p_auto + ".bak"), "T3: Second valid autosave creates valid .bak")
	# Corrupt primary with schema-invalid JSON (valid version, missing deck)
	var f := FileAccess.open(p_auto, FileAccess.WRITE)
	if _require_setup(f != null, "T3: Write schema-invalid primary autosave"):
		f.store_string(JSON.stringify(bad_save))
		f.close()
	var loaded := bs.load_active_run()
	_assert(not loaded.is_empty() and bs.last_autosave_source == "backup", "T3: load_active_run() must reject schema-invalid primary and recover valid .bak (source='%s')" % bs.last_autosave_source)
	var sim_rec := SimEngine.new()
	_assert(sim_rec.restore_run_state(loaded, data, bs), "T3: Recovered .bak state must restore cleanly")
	BinderStore.remove_save_files(p_bind)
	BinderStore.remove_save_files(p_auto)


# ------------------------------------------------------------------------------
# 4 (P1): Heirloom engraving must be transactional against failed/locked Binder writes
# ------------------------------------------------------------------------------
func _test_4_heirloom_transactional_write(data: Dictionary) -> void:
	print("-- Test 4: Transactional Heirloom engraving on locked Binder --")
	var p_bind := "user://_reg_t4_binder.json"
	var p_auto := "user://_reg_t4_autosave.json"
	BinderStore.remove_save_files(p_bind)
	BinderStore.remove_save_files(p_auto)

	var bs := BinderStore.new(p_bind, p_auto)
	bs.save_locked_future_version = true
	var wins_before := bs.wins
	var heirlooms_before := bs.heirlooms.size()

	var sim := SimEngine.new()
	sim.init_with_data(data, 4040, bs, 0)
	sim.phase = SimEngine.Phase.VICTORY
	sim.drain_events()

	var res := sim.engrave_victory_heirloom("L06")
	_assert(res.is_empty(), "T4: engrave_victory_heirloom() must return {} when Binder save is locked/rejected")
	_assert(not sim.heirloom_engraved, "T4: sim.heirloom_engraved must stay false on failed Binder write")
	_assert(bs.wins == wins_before and bs.heirlooms.size() == heirlooms_before, "T4: Failed engrave must NOT mutate Binder wins (%d vs %d) or heirlooms (%d vs %d)" % [bs.wins, wins_before, bs.heirlooms.size(), heirlooms_before])
	var emitted_success := false
	for ev in sim.drain_events():
		if String(ev["type"]) == "heirloom_engraved":
			emitted_success = true
	_assert(not emitted_success, "T4: Failed engrave must NOT emit heirloom_engraved success event")

	# Retry once lock is lifted -> wins increments exactly once!
	bs.save_locked_future_version = false
	var res2 := sim.engrave_victory_heirloom("L06")
	_assert(not res2.is_empty() and sim.heirloom_engraved and bs.wins == wins_before + 1 and bs.heirlooms.size() == heirlooms_before + 1, "T4: Retry after unlock must succeed cleanly and increment wins exactly once (wins=%d)" % bs.wins)

	BinderStore.remove_save_files(p_bind)
	BinderStore.remove_save_files(p_auto)


# ------------------------------------------------------------------------------
# 5 (P2): Career stats must not double-count across Campaign Victory -> Endless Defeat
#         or across Continue save/restore!
# ------------------------------------------------------------------------------
func _test_5_endless_career_watermark_no_double_count(data: Dictionary) -> void:
	print("-- Test 5: Career watermark across Endless & Continue --")
	var p_bind := "user://_reg_t5_binder.json"
	var p_auto := "user://_reg_t5_autosave.json"
	BinderStore.remove_save_files(p_bind)
	BinderStore.remove_save_files(p_auto)

	var bs := BinderStore.new(p_bind, p_auto)
	var sim := SimEngine.new()
	sim.init_with_data(data, 5050, bs, 0)
	sim.phase = SimEngine.Phase.VICTORY
	sim.wave_index = 5
	sim.kills_total = 100
	sim.telemetry["shift_uses"] = 8
	sim.telemetry["overclock_triggers"] = 4

	bs.record_run_result(sim, true)
	_assert(int(bs.career["total_kills"]) == 100 and int(bs.career["runs_played"]) == 1 and int(bs.career["victories"]) == 1, "T5: Campaign Victory records 100 kills, 1 run, 1 victory")

	# Duplicate call on same event must be idempotent
	bs.record_run_result(sim, true)
	_assert(int(bs.career["total_kills"]) == 100 and int(bs.career["runs_played"]) == 1 and int(bs.career["victories"]) == 1, "T5: Duplicate record_run_result() must not double-count")

	# Enter Endless -> round-trip through Continue JSON -> +20 kills, +3 shifts, +1 OC -> Defeat
	var end_res := sim.enter_endless_mode()
	if not _require_setup(bool(end_res["ok"]), "T5: enter_endless_mode() succeeds"):
		return
	var saved_json := JSON.stringify(sim.serialize_run_state())
	var sim2 := SimEngine.new()
	if not _require_setup(sim2.restore_run_state(JSON.parse_string(saved_json) as Dictionary, data, bs), "T5: Continue in Endless restores"):
		return
	sim2.kills_total += 20
	sim2.telemetry["shift_uses"] = int(sim2.telemetry["shift_uses"]) + 3
	sim2.telemetry["overclock_triggers"] = int(sim2.telemetry["overclock_triggers"]) + 1
	sim2.phase = SimEngine.Phase.DEFEAT

	bs.record_run_result(sim2, false)
	_assert(int(bs.career["total_kills"]) == 120, "T5: Endless Defeat must add only +20 delta kills (got %d, expected 120)" % int(bs.career["total_kills"]))
	_assert(int(bs.career["total_shifts"]) == 11, "T5: Endless Defeat must add only +3 delta shifts (got %d, expected 11)" % int(bs.career["total_shifts"]))
	_assert(int(bs.career["total_overclocks"]) == 5, "T5: Endless Defeat must add only +1 delta overclock (got %d, expected 5)" % int(bs.career["total_overclocks"]))
	_assert(int(bs.career["runs_played"]) == 1 and int(bs.career["victories"]) == 1, "T5: Continuing same run into Endless must not inflate runs_played (%d)" % int(bs.career["runs_played"]))

	BinderStore.remove_save_files(p_bind)
	BinderStore.remove_save_files(p_auto)


# ------------------------------------------------------------------------------
# 6 (P2): pick_relic() must reject any relic ID outside current_relic_offers
# ------------------------------------------------------------------------------
func _test_6_relic_offer_enforcement(data: Dictionary) -> void:
	print("-- Test 6: Relic pick must enforce current_relic_offers --")
	var sim := SimEngine.new()
	sim.init_with_data(data, 7303, null, 0)
	sim.wave_index = 2
	sim.phase = SimEngine.Phase.RELIC_REWARD
	sim.current_relic_offers = ["R03", "R01", "R04"]
	sim.current_relic_choices = ["R03", "R01", "R04"]
	sim.drain_events()

	var ok_unoffered := sim.pick_relic("R02")
	_assert(not ok_unoffered, "T6: pick_relic('R02') outside current_relic_offers must return false")
	_assert(sim.phase == SimEngine.Phase.RELIC_REWARD and sim.wave_index == 2, "T6: Rejected pick_relic must preserve phase and wave_index")
	_assert(sim.current_relic_offers == ["R03", "R01", "R04"] and sim.relics.is_empty(), "T6: Rejected pick_relic must preserve offers and relics inventory")
	_assert(sim.drain_events().is_empty(), "T6: Rejected pick_relic must emit zero events")

	var ok_offered := sim.pick_relic("R01")
	_assert(ok_offered and sim.has_relic("R01") and sim.phase == SimEngine.Phase.WAVE_PREP and sim.wave_index == 3, "T6: Picking offered relic R01 must succeed and advance to Wave 3")


# ------------------------------------------------------------------------------
# 7 (P2): Shift must reject dir=0 / invalid dir / out-of-bounds target BEFORE
#         indexing heat arrays (zero SCRIPT ERROR, zero card/charge burn).
# ------------------------------------------------------------------------------
func _test_7_shift_validation_and_bounds(data: Dictionary) -> void:
	print("-- Test 7: Shift dir/kind/target validation & bounds safety --")
	var sim := SimEngine.new()
	sim.init_with_data(data, 1001, null, 0)
	var c05_uid := _find_hand_uid(sim, "C05")
	if not _require_setup(c05_uid != -1, "T7: Seed 1001 hand has C05"):
		return

	var charges_before := sim.deck.shift_charges
	var hand_before := sim.deck.hand.size()
	var prev_dir0 := sim.preview_card_shift(c05_uid, SlabShiftEngine.ShiftKind.ROW_SLIDE, 4, 0)
	_assert(not bool(prev_dir0["valid"]), "T7: preview_card_shift with dir=0 must return valid=false")
	var res_dir0 := sim.play_card_shift(c05_uid, SlabShiftEngine.ShiftKind.ROW_SLIDE, 4, 0)
	_assert(not bool(res_dir0["ok"]), "T7: play_card_shift with dir=0 must return ok=false")
	_assert(sim.deck.shift_charges == charges_before and sim.deck.hand.size() == hand_before and _find_hand_uid(sim, "C05") == c05_uid, "T7: Rejected dir=0 shift must not burn charges or card")

	var res_dir2 := sim.play_card_shift(c05_uid, SlabShiftEngine.ShiftKind.ROW_SLIDE, 4, 2)
	_assert(not bool(res_dir2["ok"]) and sim.deck.shift_charges == charges_before, "T7: dir=2 must be rejected without burning charge")

	if _check_bounds:
		var prev_oob_row := SlabShiftEngine.preview_shift(sim.board, sim.towers, sim.enemies, sim.triad_cooldowns, SlabShiftEngine.ShiftKind.ROW_SLIDE, 6, -1, false)
		_assert(not bool(prev_oob_row["valid"]) and String(prev_oob_row["reason"]) == "OUT_OF_BOUNDS", "T7: Row 6 preview must return OUT_OF_BOUNDS with zero SCRIPT ERROR")
		var prev_neg_row := SlabShiftEngine.preview_shift(sim.board, sim.towers, sim.enemies, sim.triad_cooldowns, SlabShiftEngine.ShiftKind.ROW_SLIDE, -1, 1, false)
		_assert(not bool(prev_neg_row["valid"]) and String(prev_neg_row["reason"]) == "OUT_OF_BOUNDS", "T7: Row -1 preview must return OUT_OF_BOUNDS with zero SCRIPT ERROR")
		var prev_oob_col := SlabShiftEngine.preview_shift(sim.board, sim.towers, sim.enemies, sim.triad_cooldowns, SlabShiftEngine.ShiftKind.COL_SLIDE, 6, 1, false)
		_assert(not bool(prev_oob_col["valid"]) and String(prev_oob_col["reason"]) == "OUT_OF_BOUNDS", "T7: Col 6 preview must return OUT_OF_BOUNDS with zero SCRIPT ERROR")
		var prev_bad_pivot := SlabShiftEngine.preview_shift(sim.board, sim.towers, sim.enemies, sim.triad_cooldowns, SlabShiftEngine.ShiftKind.PIVOT_2X2, Vector2i(5, 5), 1, false)
		_assert(not bool(prev_bad_pivot["valid"]) and String(prev_bad_pivot["reason"]) == "OUT_OF_BOUNDS", "T7: Pivot (5,5) preview must return OUT_OF_BOUNDS with zero SCRIPT ERROR")
		var prev_wrong_type := SlabShiftEngine.preview_shift(sim.board, sim.towers, sim.enemies, sim.triad_cooldowns, SlabShiftEngine.ShiftKind.PIVOT_2X2, "bad", 1, false)
		_assert(not bool(prev_wrong_type["valid"]), "T7: Wrong target type on PIVOT_2X2 must return valid=false with zero SCRIPT ERROR")
		var prev_bad_kind := SlabShiftEngine.preview_shift(sim.board, sim.towers, sim.enemies, sim.triad_cooldowns, 99, 0, 1, false)
		_assert(not bool(prev_bad_kind["valid"]) and String(prev_bad_kind["reason"]) == "INVALID_SHIFT", "T7: Unknown ShiftKind must return INVALID_SHIFT")
