class_name OverclockSolver
extends RefCounted
## Evaluates Passive Conduit adjacency links and Shift-triggered Faultline Overclock Triads (v0.4).
## Supports:
##  - 6 Elements: PYRO, VOLT, CRYO, KINETIC, CORRODE, AETHER
##  - AETHER Wildcard Element in Triads + x1.35 Conduit potency + +1.0s Overclock duration!
##  - L11 AURELION 8-direction (diagonal) Conduit links!
##  - L05 ORRIK [PATH] granting +25% Armor Pierce to adjacent [HIGH] Legends!

const OVERCLOCK_DURATION: float = 4.0
const TRIAD_COOLDOWN: float = 12.0


static func compute_passive_conduits(
	board: Board6x6,
	towers: Dictionary,
	has_resonance_stone: bool = false,
	legend_defs: Dictionary = {}
) -> Dictionary:
	## Returns { "links": Array[{a_cell, b_cell, a_tid, b_tid, a_tag, b_tag, diagonal}], "tower_bonuses": Dictionary[tid -> Dictionary] }
	var links: Array = []
	var bonuses: Dictionary = {}
	var seen_pairs: Dictionary = {}
	var link_dmg_pct := 0.25 if has_resonance_stone else 0.15

	for tid in towers.keys():
		bonuses[tid] = {
			"link_count": 0,
			"dmg_pct": 0.0,
			"as_pct": 0.0,
			"bonus_burn": 0,
			"bonus_chain": 0,
			"bonus_vs_slow_pct": 0.0,
			"bonus_corrode": 0.0,
			"bonus_armor_pierce": 0.0,
			"aether_amp": 1.0,
			"oc_duration_bonus": 0.0,
			"max_adj_damage": 0.0,
		}

	for y in range(Board6x6.SIZE):
		for x in range(Board6x6.SIZE):
			var idx := Board6x6.to_idx(x, y)
			var tid_a := board.tower_ids[idx]
			if tid_a == -1 or not towers.has(tid_a):
				continue
			var ta: Dictionary = towers[tid_a]
			var def_a: Dictionary = legend_defs.get(String(ta["def_id"]), {})
			var diag_a := bool(def_a.get("diagonal_conduit", false))

			var offsets: Array[Vector2i] = [
				Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1),
				Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1),
			]
			for offset: Vector2i in offsets:
				var is_diag := (offset.x != 0 and offset.y != 0)
				var nx: int = x + offset.x
				var ny: int = y + offset.y
				if not Board6x6.in_bounds(nx, ny):
					continue
				var n_idx := Board6x6.to_idx(nx, ny)
				var tid_b := board.tower_ids[n_idx]
				if tid_b == -1 or not towers.has(tid_b) or tid_a == tid_b:
					continue
				var tb: Dictionary = towers[tid_b]
				var def_b: Dictionary = legend_defs.get(String(tb["def_id"]), {})
				var diag_b := bool(def_b.get("diagonal_conduit", false))
				if is_diag and not (diag_a or diag_b):
					continue

				var p_lo := mini(tid_a, tid_b)
				var p_hi := maxi(tid_a, tid_b)
				var pair_key := "%d_%d" % [p_lo, p_hi]
				if seen_pairs.has(pair_key):
					continue
				seen_pairs[pair_key] = true

				# Track highest adjacent Legend base damage (for L11 Aurelion mirror)
				var dmg_a := float(def_a.get("damage", 10.0))
				var dmg_b := float(def_b.get("damage", 10.0))
				bonuses[tid_a]["max_adj_damage"] = maxf(float(bonuses[tid_a]["max_adj_damage"]), dmg_b)
				bonuses[tid_b]["max_adj_damage"] = maxf(float(bonuses[tid_b]["max_adj_damage"]), dmg_a)

				var tag_a := String(ta["tag"])
				var tag_b := String(tb["tag"])
				# AETHER links with ANY element (even another AETHER); otherwise distinct elements link!
				if tag_a != tag_b or tag_a == "AETHER" or tag_b == "AETHER":
					links.append({
						"a_cell": idx, "b_cell": n_idx,
						"a_tid": tid_a, "b_tid": tid_b,
						"a_tag": tag_a, "b_tag": tag_b,
						"diagonal": is_diag,
					})
					_apply_conduit_pair(bonuses[tid_a], ta, tb, def_b, link_dmg_pct)
					_apply_conduit_pair(bonuses[tid_b], tb, ta, def_a, link_dmg_pct)

	# Apply AETHER x1.35 Conduit amplification cleanly after summing all links
	for tid in bonuses.keys():
		var b: Dictionary = bonuses[tid]
		var amp := float(b["aether_amp"])
		if amp > 1.01:
			b["dmg_pct"] = float(b["dmg_pct"]) * amp
			b["as_pct"] = float(b["as_pct"]) * amp
			b["bonus_vs_slow_pct"] = float(b["bonus_vs_slow_pct"]) * amp

	return { "links": links, "tower_bonuses": bonuses }


static func _apply_conduit_pair(
	dst_bonus: Dictionary,
	dst_tower: Dictionary,
	neighbor_tower: Dictionary,
	neighbor_def: Dictionary,
	link_dmg_pct: float
) -> void:
	dst_bonus["link_count"] = int(dst_bonus["link_count"]) + 1
	dst_bonus["dmg_pct"] = float(dst_bonus["dmg_pct"]) + link_dmg_pct
	var n_tag := String(neighbor_tower["tag"])
	match n_tag:
		"PYRO":
			dst_bonus["bonus_burn"] = int(dst_bonus["bonus_burn"]) + 3
		"VOLT":
			dst_bonus["bonus_chain"] = int(dst_bonus["bonus_chain"]) + 1
		"CRYO":
			dst_bonus["bonus_vs_slow_pct"] = float(dst_bonus["bonus_vs_slow_pct"]) + 0.15
		"KINETIC":
			dst_bonus["as_pct"] = float(dst_bonus["as_pct"]) + 0.20
		"CORRODE":
			dst_bonus["bonus_corrode"] = float(dst_bonus["bonus_corrode"]) + 2.0
		"AETHER":
			dst_bonus["aether_amp"] = maxf(float(dst_bonus["aether_amp"]), 1.35)
			dst_bonus["oc_duration_bonus"] = maxf(float(dst_bonus["oc_duration_bonus"]), 1.0)

	# Orrik (L05) special Conduit: +25% Armor Pierce to adjacent [HIGH] Legends
	var pierce_gift := float(neighbor_def.get("conduit_armor_pierce", 0.0))
	if pierce_gift > 0.0 and String(dst_tower.get("deploy_slot", "HIGH")) == "HIGH":
		dst_bonus["bonus_armor_pierce"] = float(dst_bonus["bonus_armor_pierce"]) + pierce_gift


static func is_valid_triad_elements(tag0: String, tag1: String, tag2: String) -> bool:
	## 3 distinct elements, where AETHER acts as a Wildcard element!
	## Two non-AETHER tags must still be distinct (e.g., PYRO + VOLT + AETHER = valid; PYRO + PYRO + AETHER = invalid!).
	var non_aether: Array[String] = []
	for t: String in [tag0, tag1, tag2]:
		if t != "AETHER":
			if non_aether.has(t):
				return false
			non_aether.append(t)
	return true


static func evaluate_shift_overclock(
	board: Board6x6,
	towers: Dictionary,
	moved_cells_set: Dictionary,
	triad_cooldowns: Dictionary
) -> Dictionary:
	## Finds all newly formed Line Triads and L-Triads containing >=1 moved cell and 3 distinct tags (AETHER = Wildcard).
	var candidate_triads: Array = []

	# 1. Horizontal Line Triads (center = middle cell tri[1])
	for y in range(Board6x6.SIZE):
		for x in range(Board6x6.SIZE - 2):
			candidate_triads.append([
				Board6x6.to_idx(x + 1, y), # index 0 = center!
				Board6x6.to_idx(x, y),
				Board6x6.to_idx(x + 2, y),
			])

	# 2. Vertical Line Triads (center = middle cell)
	for x in range(Board6x6.SIZE):
		for y in range(Board6x6.SIZE - 2):
			candidate_triads.append([
				Board6x6.to_idx(x, y + 1), # index 0 = center!
				Board6x6.to_idx(x, y),
				Board6x6.to_idx(x, y + 2),
			])

	# 3. L-Triads (index 0 = corner center + 1 horizontal + 1 vertical)
	for y in range(Board6x6.SIZE):
		for x in range(Board6x6.SIZE):
			var c_idx := Board6x6.to_idx(x, y)
			for hx: int in [-1, 1]:
				for vy: int in [-1, 1]:
					if Board6x6.in_bounds(x + hx, y) and Board6x6.in_bounds(x, y + vy):
						candidate_triads.append([
							c_idx,
							Board6x6.to_idx(x + hx, y),
							Board6x6.to_idx(x, y + vy),
						])

	var cluster_tower_set: Dictionary = {}
	var cluster_cell_set: Dictionary = {}
	var triggered_keys: Array[String] = []
	var seen_keys: Dictionary = {}
	var center_tid: int = -1
	var best_center_priority: int = -1

	for tri in candidate_triads:
		var c0: int = tri[0]
		var c1: int = tri[1]
		var c2: int = tri[2]
		if not (moved_cells_set.has(c0) or moved_cells_set.has(c1) or moved_cells_set.has(c2)):
			continue
		var t0 := board.tower_ids[c0]
		var t1 := board.tower_ids[c1]
		var t2 := board.tower_ids[c2]
		if t0 == -1 or t1 == -1 or t2 == -1:
			continue
		if not (towers.has(t0) and towers.has(t1) and towers.has(t2)):
			continue
		var tag0 := String(towers[t0]["tag"])
		var tag1 := String(towers[t1]["tag"])
		var tag2 := String(towers[t2]["tag"])
		if not is_valid_triad_elements(tag0, tag1, tag2):
			continue

		var sorted_tids := [t0, t1, t2]
		sorted_tids.sort()
		var key := "%d_%d_%d" % [sorted_tids[0], sorted_tids[1], sorted_tids[2]]
		if seen_keys.has(key):
			continue
		if triad_cooldowns.has(key) and float(triad_cooldowns[key]) > 0.0:
			continue
		seen_keys[key] = true
		triggered_keys.append(key)
		cluster_tower_set[t0] = true
		cluster_tower_set[t1] = true
		cluster_tower_set[t2] = true
		cluster_cell_set[c0] = true
		cluster_cell_set[c1] = true
		cluster_cell_set[c2] = true

		# Pick featured cut-in Legend (prioritize highest rarity/awaken level, preferring center t0)
		for cand_tid: int in [t0, t1, t2]:
			var ct: Dictionary = towers[cand_tid]
			var prio := int(ct.get("level", 1)) * 10 + (6 if cand_tid == t0 else 0) + (8 if String(ct.get("rarity", "R")) == "SSR" else (4 if String(ct.get("rarity", "R")) == "SR" else 0))
			if prio > best_center_priority:
				best_center_priority = prio
				center_tid = cand_tid

	var cluster_tids: Array[int] = []
	var has_aether := false
	for tid in cluster_tower_set.keys():
		var itid := int(tid)
		cluster_tids.append(itid)
		if String(towers[itid]["tag"]) == "AETHER":
			has_aether = true

	var cluster_cells := PackedInt32Array()
	for ci in cluster_cell_set.keys():
		cluster_cells.append(int(ci))

	var triggered := cluster_tids.size() >= 3
	var mult := 1.0
	if triggered:
		mult = minf(6.0, 3.0 + 0.5 * float(cluster_tids.size() - 3))

	return {
		"triggered": triggered,
		"cluster_tower_ids": cluster_tids,
		"cluster_cells": cluster_cells,
		"triad_keys": triggered_keys,
		"multiplier": mult,
		"center_tower_id": center_tid,
		"has_aether": has_aether,
	}
