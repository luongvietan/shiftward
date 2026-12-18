class_name DeckController
extends RefCounted
## Data-driven deck, draw/hand/discard piles, Energy, Shift Charges, Booster Pack Finishes & Tectonic Seals (v0.4).

const MAX_HAND_SIZE: int = 7
const BASE_HAND_DRAW: int = 5
const BASE_ENERGY_PER_WAVE: int = 3
const BASE_SHIFT_CHARGES: int = 2
const PASSIVE_ENERGY_INTERVAL: float = 11.0

const ALL_SEALS: Array[String] = ["SWIFT", "VOLTAIC", "COOLING", "RESONANT", "BULWARK", "BLOODFORGE"]
const CORE_LEGENDS: Array[String] = ["L01", "L02", "L03", "L04", "L05", "L06"]
const EXPANSION_LEGENDS: Array[String] = ["L02", "L04", "L06"]
const PATH_LEGENDS: Array[String] = ["L01", "L05"]
const SPELL_CARDS: Array[String] = ["C05", "C06", "C07", "C08", "C09", "C10"]

var rng: SeededRng
var card_defs: Dictionary = {}
var legend_defs: Dictionary = {}
var master_deck: Array[Dictionary] = []
var draw_pile: Array[Dictionary] = []
var hand: Array[Dictionary] = []
var discard_pile: Array[Dictionary] = []
var limbo: Array[Dictionary] = []

var energy: int = BASE_ENERGY_PER_WAVE
var max_energy: int = BASE_ENERGY_PER_WAVE
var shift_charges: int = BASE_SHIFT_CHARGES
var max_shift_charges: int = BASE_SHIFT_CHARGES
var passive_energy_timer: float = 0.0
var shifted_this_wave: bool = false
var mulligan_used_this_wave: bool = false
var _next_uid: int = 1


func setup(p_rng: SeededRng, p_card_defs: Dictionary, starter_ids: Array, p_legend_defs: Dictionary = {}) -> void:
	rng = p_rng
	card_defs = p_card_defs
	legend_defs = p_legend_defs
	master_deck.clear()
	draw_pile.clear()
	hand.clear()
	discard_pile.clear()
	limbo.clear()
	_next_uid = 1
	for cid in starter_ids:
		add_card_to_master(String(cid))
	reset_piles_for_run()


func _make_card_instance(
	card_id: String,
	finish_tier: int = 0,
	seal_id: String = "",
	bonus_atk: int = 0,
	bonus_def: int = 0,
	battle_mark: String = "",
	serial_override: String = ""
) -> Dictionary:
	var ldef: Dictionary = legend_defs.get(card_id, {})
	var serial := serial_override if serial_override != "" else String(ldef.get("serial", "RUNE"))
	# Give SR/SSR starters an authentic base finish if not specified
	var fin := finish_tier
	if fin == 0 and not ldef.is_empty():
		var rar := String(ldef.get("rarity", "R"))
		if rar == "SSR":
			fin = 3
		elif rar == "SR":
			fin = 1
	var inst := {
		"uid": _next_uid,
		"id": card_id,
		"finish_tier": fin,
		"seal_id": seal_id,
		"serial_tag": serial,
		"bonus_atk": bonus_atk,
		"bonus_def": bonus_def,
		"awaken_lv": 1,
		"battle_mark": battle_mark,
	}
	_next_uid += 1
	return inst


func add_card_to_master(
	card_id: String,
	finish_tier: int = 0,
	seal_id: String = "",
	bonus_atk: int = 0,
	bonus_def: int = 0,
	battle_mark: String = "",
	serial_override: String = ""
) -> Dictionary:
	var inst := _make_card_instance(card_id, finish_tier, seal_id, bonus_atk, bonus_def, battle_mark, serial_override)
	master_deck.append(inst)
	return inst


func add_instance_to_master(card_inst: Dictionary) -> Dictionary:
	var inst := _make_card_instance(
		String(card_inst.get("id", "L06")),
		int(card_inst.get("finish_tier", 0)),
		String(card_inst.get("seal_id", "")),
		int(card_inst.get("bonus_atk", 0)),
		int(card_inst.get("bonus_def", 0)),
		String(card_inst.get("battle_mark", "")),
		String(card_inst.get("serial_tag", ""))
	)
	master_deck.append(inst)
	return inst


func get_effective_cost(card_inst: Dictionary) -> int:
	var cid := String(card_inst.get("id", ""))
	var cdef: Dictionary = card_defs.get(cid, {})
	var base_cost := int(cdef.get("energy_cost", 1))
	if String(card_inst.get("seal_id", "")) == "SWIFT":
		base_cost = maxi(0, base_cost - 1)
	return base_cost


func has_free_heat_shift(card_inst: Dictionary) -> bool:
	if String(card_inst.get("seal_id", "")) == "COOLING":
		return true
	var cid := String(card_inst.get("id", ""))
	var cdef: Dictionary = card_defs.get(cid, {})
	var sb_type := String(cdef.get("shift_bonus", {}).get("type", ""))
	return sb_type.begins_with("FREE_HEAT")


func reset_piles_for_run() -> void:
	draw_pile.clear()
	hand.clear()
	discard_pile.clear()
	limbo.clear()
	mulligan_used_this_wave = false
	for c in master_deck:
		draw_pile.append(c.duplicate(true))
	rng.shuffle("deck", draw_pile)


func start_wave_hand(has_tectonic_grease: bool, wave_num: int) -> Array[Dictionary]:
	while hand.size() > 0:
		discard_pile.append(hand.pop_back())

	max_energy = BASE_ENERGY_PER_WAVE + (1 if wave_num >= 4 else 0)
	energy = max_energy
	max_shift_charges = BASE_SHIFT_CHARGES + (1 if has_tectonic_grease else 0)
	shift_charges = max_shift_charges
	passive_energy_timer = 0.0
	shifted_this_wave = false
	mulligan_used_this_wave = false

	# Wave 1 deterministic opener: L01 KAZURA [PATH], L03 QINGLING [HIGH], L06 VESPERA [HIGH], Tectonic Surge (C06), Faultline Spark (C05)!
	if wave_num == 1:
		var guaranteed: Array[Dictionary] = []
		for want_id: String in ["L01", "L03", "L06", "C06", "C05"]:
			for i in range(draw_pile.size()):
				if String(draw_pile[i]["id"]) == want_id:
					guaranteed.append(draw_pile[i])
					draw_pile.remove_at(i)
					break
		for c in guaranteed:
			hand.append(c)
		while hand.size() < BASE_HAND_DRAW:
			var extra := draw_one()
			if extra.is_empty():
				break
		return hand.duplicate()

	var drawn: Array[Dictionary] = []
	for _i in range(BASE_HAND_DRAW):
		var c := draw_one()
		if not c.is_empty():
			drawn.append(c)
	return drawn


func draw_one() -> Dictionary:
	if hand.size() >= MAX_HAND_SIZE:
		return {}
	if draw_pile.is_empty():
		if discard_pile.is_empty():
			return {}
		while discard_pile.size() > 0:
			draw_pile.append(discard_pile.pop_back())
		rng.shuffle("deck", draw_pile)
	var card: Dictionary = draw_pile.pop_back()
	hand.append(card)
	return card


func draw_cards(count: int) -> Array[Dictionary]:
	var drawn: Array[Dictionary] = []
	for _i in range(count):
		var c := draw_one()
		if not c.is_empty():
			drawn.append(c)
	return drawn


func find_hand_index(card_uid: int) -> int:
	for i in range(hand.size()):
		if int(hand[i]["uid"]) == card_uid:
			return i
	return -1


func discard_from_hand(card_uid: int) -> Dictionary:
	var idx := find_hand_index(card_uid)
	if idx == -1:
		return {}
	var card: Dictionary = hand[idx]
	hand.remove_at(idx)
	discard_pile.append(card)
	return card


func move_hand_to_limbo(card_uid: int) -> Dictionary:
	var idx := find_hand_index(card_uid)
	if idx == -1:
		return {}
	var card: Dictionary = hand[idx]
	hand.remove_at(idx)
	limbo.append(card)
	return card


func finish_limbo_card(card_uid: int, to_discard: bool = true) -> Dictionary:
	for i in range(limbo.size()):
		if int(limbo[i]["uid"]) == card_uid:
			var card: Dictionary = limbo[i]
			limbo.remove_at(i)
			if to_discard:
				discard_pile.append(card)
			return card
	return {}


func mulligan_hand() -> Dictionary:
	if mulligan_used_this_wave:
		return { "ok": false, "reason": "ALREADY_USED" }
	if hand.is_empty():
		return { "ok": false, "reason": "EMPTY_HAND" }
	while hand.size() > 0:
		draw_pile.append(hand.pop_back())
	rng.shuffle("deck", draw_pile)
	mulligan_used_this_wave = true
	var draw_count := mini(BASE_HAND_DRAW, draw_pile.size() + discard_pile.size())
	draw_cards(draw_count)
	return { "ok": true, "drawn": hand.size() }


func verify_zone_invariants(board_card_uids: Array = []) -> Dictionary:
	var expected_uids: Dictionary = {}
	for c in master_deck:
		expected_uids[int(c["uid"])] = true

	var seen: Dictionary = {}
	var duplicates: Array[int] = []
	var missing: Array[int] = []
	var total_tracked := 0

	var zones: Array = [draw_pile, hand, discard_pile, limbo]
	for zone in zones:
		for c in zone:
			var uid := int(c["uid"])
			# Synthetic pre-placed starter Legends use negative uid (-tid) and are not part of master_deck.
			if uid < 0:
				continue
			total_tracked += 1
			if seen.has(uid):
				duplicates.append(uid)
			else:
				seen[uid] = true

	for raw_uid in board_card_uids:
		var uid := int(raw_uid)
		if uid < 0:
			continue
		total_tracked += 1
		if seen.has(uid):
			duplicates.append(uid)
		else:
			seen[uid] = true

	for uid_key in expected_uids.keys():
		var uid := int(uid_key)
		if not seen.has(uid):
			missing.append(uid)

	return {
		"ok": duplicates.is_empty() and missing.is_empty() and total_tracked == master_deck.size(),
		"total_tracked": total_tracked,
		"expected": master_deck.size(),
		"duplicates": duplicates,
		"missing": missing,
	}


func tick_combat_regen(dt: float) -> Dictionary:
	passive_energy_timer += dt
	var gained_energy := 0
	var drew_card := {}
	if passive_energy_timer >= PASSIVE_ENERGY_INTERVAL:
		passive_energy_timer -= PASSIVE_ENERGY_INTERVAL
		if energy < max_energy + 2:
			energy += 1
			gained_energy = 1
		if hand.size() < 5:
			drew_card = draw_one()
	return { "gained_energy": gained_energy, "drew_card": drew_card }


func _roll_finish_tier(card_id: String, wave_num: int) -> int:
	var ldef: Dictionary = legend_defs.get(card_id, {})
	var rar := String(ldef.get("rarity", "R"))
	var roll := rng.randf("reward")
	if rar == "SSR":
		return 3 if roll < 0.72 else 2
	if wave_num == 1:
		if roll < 0.28: return 0
		if roll < 0.65: return 1
		if roll < 0.88: return 2
		return 3
	else:
		if roll < 0.12: return 0
		if roll < 0.42: return 1
		if roll < 0.76: return 2
		return 3


func _roll_seal(card_id: String, wave_num: int) -> String:
	var chance := 0.70 if wave_num == 1 else 0.88
	if rng.randf("reward") > chance:
		return ""
	var ldef: Dictionary = legend_defs.get(card_id, {})
	var slot := String(ldef.get("deploy_slot", "HIGH"))
	if slot == "PATH" and rng.randf("reward") < 0.35:
		return "BULWARK"
	return ALL_SEALS[rng.randi_range("reward", 0, ALL_SEALS.size() - 1)]


func generate_booster_pack(wave_num: int, binder_heirlooms: Array = []) -> Array[Dictionary]:
	## Generates 3 distinct Holo Booster Pack cards with rolled Finish + Tectonic Seal (+ Heirloom chance!).
	var pack: Array[Dictionary] = []
	var picked_ids: Array[String] = []

	# Slot 0: Heirloom from Binder (35% chance if player has engraved one) OR Showcase Core/SSR Legend!
	if not binder_heirlooms.is_empty() and rng.randf("reward") < 0.40:
		var h: Dictionary = binder_heirlooms[rng.randi_range("reward", 0, binder_heirlooms.size() - 1)]
		var hid := String(h.get("id", "L06"))
		if card_defs.has(hid):
			var h_card := {
				"id": hid,
				"finish_tier": 4,
				"seal_id": String(h.get("seal_id", "RESONANT")),
				"serial_tag": String(h.get("serial_tag", "24K")),
				"bonus_atk": int(h.get("bonus_atk", 25)),
				"bonus_def": int(h.get("bonus_def", 20)),
				"awaken_lv": 1,
				"battle_mark": String(h.get("battle_mark", "HEIRLOOM 24K")),
				"is_heirloom": true,
			}
			pack.append(h_card)
			picked_ids.append(hid)

	if pack.is_empty():
		var slot0_pool: Array[String] = []
		slot0_pool.append_array(CORE_LEGENDS)
		var p0 := _pick_unused(slot0_pool, picked_ids)
		picked_ids.append(p0)
		pack.append(_build_booster_entry(p0, wave_num))

	# Slot 1: SSR VESPERA variant with rolled Seal OR Spell/Rune
	var slot1_pool: Array[String] = []
	slot1_pool.append_array(PATH_LEGENDS)
	slot1_pool.append_array(EXPANSION_LEGENDS)
	slot1_pool.append_array(SPELL_CARDS)
	var p1 := _pick_unused(slot1_pool, picked_ids)
	picked_ids.append(p1)
	pack.append(_build_booster_entry(p1, wave_num))

	# Slot 2: Distinct Spell/Rune (or Expansion Legend when added)
	var slot2_pool: Array[String] = []
	slot2_pool.append_array(EXPANSION_LEGENDS)
	slot2_pool.append_array(SPELL_CARDS)
	var p2 := _pick_unused(slot2_pool, picked_ids)
	picked_ids.append(p2)
	pack.append(_build_booster_entry(p2, wave_num))

	return pack


func _pick_unused(pool: Array[String], used: Array[String]) -> String:
	var valid_pool: Array[String] = []
	for cid in pool:
		if card_defs.has(cid) and not used.has(cid):
			valid_pool.append(cid)
	if valid_pool.is_empty():
		return "L06"
	return valid_pool[rng.randi_range("reward", 0, valid_pool.size() - 1)]


func _build_booster_entry(card_id: String, wave_num: int) -> Dictionary:
	var ldef: Dictionary = legend_defs.get(card_id, {})
	var fin := _roll_finish_tier(card_id, wave_num)
	var seal := _roll_seal(card_id, wave_num)
	var b_atk := fin * 8 if not ldef.is_empty() else 0
	var b_def := fin * 6 if not ldef.is_empty() else 0
	return {
		"id": card_id,
		"finish_tier": fin,
		"seal_id": seal,
		"serial_tag": String(ldef.get("serial", "RUNE")),
		"bonus_atk": b_atk,
		"bonus_def": b_def,
		"awaken_lv": 1,
		"battle_mark": "",
		"is_heirloom": false,
	}


func generate_draft_choices(wave_num: int) -> Array[String]:
	## Legacy helper returning card IDs from a generated booster pack.
	var pack := generate_booster_pack(wave_num)
	var ids: Array[String] = []
	for item in pack:
		ids.append(String(item["id"]))
	return ids


func serialize_state() -> Dictionary:
	return {
		"master_deck": master_deck.duplicate(true),
		"draw_pile": draw_pile.duplicate(true),
		"hand": hand.duplicate(true),
		"discard_pile": discard_pile.duplicate(true),
		"limbo": limbo.duplicate(true),
		"energy": energy,
		"max_energy": max_energy,
		"shift_charges": shift_charges,
		"max_shift_charges": max_shift_charges,
		"passive_energy_timer": passive_energy_timer,
		"shifted_this_wave": shifted_this_wave,
		"mulligan_used_this_wave": mulligan_used_this_wave,
		"next_uid": _next_uid,
	}


func restore_state(d: Dictionary) -> void:
	master_deck.clear()
	for x in d["master_deck"]:
		master_deck.append(x.duplicate(true))
	draw_pile.clear()
	for x in d["draw_pile"]:
		draw_pile.append(x.duplicate(true))
	hand.clear()
	for x in d["hand"]:
		hand.append(x.duplicate(true))
	discard_pile.clear()
	for x in d["discard_pile"]:
		discard_pile.append(x.duplicate(true))
	limbo.clear()
	for x in d.get("limbo", []):
		limbo.append(x.duplicate(true))
	energy = int(d["energy"])
	max_energy = int(d["max_energy"])
	shift_charges = int(d["shift_charges"])
	max_shift_charges = int(d["max_shift_charges"])
	passive_energy_timer = float(d["passive_energy_timer"])
	shifted_this_wave = bool(d["shifted_this_wave"])
	mulligan_used_this_wave = bool(d.get("mulligan_used_this_wave", false))
	_next_uid = int(d["next_uid"])
