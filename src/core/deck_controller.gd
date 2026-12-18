class_name DeckController
extends RefCounted
## Data-driven deck, draw/hand/discard piles, Energy, Shift Charges, and Wave Reward drafting.

const MAX_HAND_SIZE: int = 7
const BASE_HAND_DRAW: int = 5
const BASE_ENERGY_PER_WAVE: int = 3
const BASE_SHIFT_CHARGES: int = 2
const PASSIVE_ENERGY_INTERVAL: float = 11.0 # +1 Energy every 11s during active wave combat!

var rng: SeededRng
var card_defs: Dictionary = {} # card_id -> Dictionary
var master_deck: Array[Dictionary] = [] # [{uid, id}]
var draw_pile: Array[Dictionary] = []
var hand: Array[Dictionary] = []
var discard_pile: Array[Dictionary] = []

var energy: int = BASE_ENERGY_PER_WAVE
var max_energy: int = BASE_ENERGY_PER_WAVE
var shift_charges: int = BASE_SHIFT_CHARGES
var max_shift_charges: int = BASE_SHIFT_CHARGES
var passive_energy_timer: float = 0.0
var shifted_this_wave: bool = false
var _next_uid: int = 1


func setup(p_rng: SeededRng, p_card_defs: Dictionary, starter_ids: Array) -> void:
	rng = p_rng
	card_defs = p_card_defs
	master_deck.clear()
	draw_pile.clear()
	hand.clear()
	discard_pile.clear()
	_next_uid = 1
	for cid in starter_ids:
		add_card_to_master(String(cid))
	reset_piles_for_run()


func add_card_to_master(card_id: String) -> Dictionary:
	var inst := { "uid": _next_uid, "id": card_id }
	_next_uid += 1
	master_deck.append(inst)
	return inst


func reset_piles_for_run() -> void:
	draw_pile.clear()
	hand.clear()
	discard_pile.clear()
	for c in master_deck:
		draw_pile.append(c.duplicate())
	rng.shuffle("deck", draw_pile)


func start_wave_hand(has_tectonic_grease: bool, wave_num: int) -> Array[Dictionary]:
	# Discard remaining hand from prior wave
	while hand.size() > 0:
		discard_pile.append(hand.pop_back())

	max_energy = BASE_ENERGY_PER_WAVE + (1 if wave_num >= 4 else 0)
	energy = max_energy
	max_shift_charges = BASE_SHIFT_CHARGES + (1 if has_tectonic_grease else 0)
	shift_charges = max_shift_charges
	passive_energy_timer = 0.0
	shifted_this_wave = false

	# Wave 1 deterministic opener: guarantee Ember Ballista (C01) & a Shift card in opening hand for 60s tutorial!
	if wave_num == 1:
		var guaranteed: Array[Dictionary] = []
		for want_id in ["C01", "C06", "C02", "C05", "C03"]:
			for i in range(draw_pile.size()):
				if String(draw_pile[i]["id"]) == want_id:
					guaranteed.append(draw_pile[i])
					draw_pile.remove_at(i)
					break
		for c in guaranteed:
			hand.append(c)
		while hand.size() < BASE_HAND_DRAW:
			draw_one()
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


func generate_draft_choices(wave_num: int) -> Array[String]:
	## Guarantee 1 Tower card + 1 Shift/Utility Spell + 1 Wildcard/Rare from all 12 cards!
	var towers: Array[String] = ["C01", "C02", "C03", "C04"]
	var utilities: Array[String] = ["C05", "C06", "C07", "C08", "C09", "C10", "C12"]
	var rares: Array[String] = ["C11", "C07", "C08", "C04", "C10"]

	var choices: Array[String] = []
	choices.append(towers[rng.randi_range("reward", 0, towers.size() - 1)])

	var u_pick := utilities[rng.randi_range("reward", 0, utilities.size() - 1)]
	while choices.has(u_pick):
		u_pick = utilities[rng.randi_range("reward", 0, utilities.size() - 1)]
	choices.append(u_pick)

	var pool := rares if wave_num >= 2 else (towers + utilities)
	var w_pick := pool[rng.randi_range("reward", 0, pool.size() - 1)]
	var guard := 0
	while choices.has(w_pick) and guard < 20:
		w_pick = pool[rng.randi_range("reward", 0, pool.size() - 1)]
		guard += 1
	choices.append(w_pick)
	return choices


func serialize_state() -> Dictionary:
	return {
		"master_deck": master_deck.duplicate(true),
		"draw_pile": draw_pile.duplicate(true),
		"hand": hand.duplicate(true),
		"discard_pile": discard_pile.duplicate(true),
		"energy": energy,
		"max_energy": max_energy,
		"shift_charges": shift_charges,
		"max_shift_charges": max_shift_charges,
		"passive_energy_timer": passive_energy_timer,
		"shifted_this_wave": shifted_this_wave,
		"next_uid": _next_uid,
	}


func restore_state(d: Dictionary) -> void:
	master_deck.clear()
	for x in d["master_deck"]:
		master_deck.append(x.duplicate())
	draw_pile.clear()
	for x in d["draw_pile"]:
		draw_pile.append(x.duplicate())
	hand.clear()
	for x in d["hand"]:
		hand.append(x.duplicate())
	discard_pile.clear()
	for x in d["discard_pile"]:
		discard_pile.append(x.duplicate())
	energy = int(d["energy"])
	max_energy = int(d["max_energy"])
	shift_charges = int(d["shift_charges"])
	max_shift_charges = int(d["max_shift_charges"])
	passive_energy_timer = float(d["passive_energy_timer"])
	shifted_this_wave = bool(d["shifted_this_wave"])
	_next_uid = int(d["next_uid"])
