class_name OverclockSolver
extends RefCounted
## Evaluates Passive Conduit adjacency links and Shift-triggered Faultline Overclock Triads.
## Line Triads (3 horizontal/vertical) & L-Triads (1 center + 2 orthogonal neighbors) of 3 distinct tags!

const OVERCLOCK_DURATION: float = 4.0
const TRIAD_COOLDOWN: float = 6.0


static func compute_passive_conduits(board: Board6x6, towers: Dictionary, has_resonance_stone: bool = false) -> Dictionary:
	## Returns { "links": Array[{a_cell, b_cell, a_tid, b_tid, a_tag, b_tag}], "tower_bonuses": Dictionary[tid -> Dictionary] }
	var links: Array = []
	var bonuses: Dictionary = {}
	var link_dmg_pct := 0.25 if has_resonance_stone else 0.15

	for tid in towers.keys():
		bonuses[tid] = {
			"link_count": 0,
			"dmg_pct": 0.0,
			"as_pct": 0.0,
			"bonus_burn": 0,
			"bonus_chain": 0,
			"bonus_vs_slow_pct": 0.0,
		}

	# Scan orthogonal pairs (right and down only to avoid duplicates)
	for y in range(Board6x6.SIZE):
		for x in range(Board6x6.SIZE):
			var idx := Board6x6.to_idx(x, y)
			var tid_a := board.tower_ids[idx]
			if tid_a == -1 or not towers.has(tid_a):
				continue
			var ta: Dictionary = towers[tid_a]
			for offset: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
				var nx: int = x + offset.x
				var ny: int = y + offset.y
				if not Board6x6.in_bounds(nx, ny):
					continue
				var n_idx := Board6x6.to_idx(nx, ny)
				var tid_b := board.tower_ids[n_idx]
				if tid_b == -1 or not towers.has(tid_b):
					continue
				var tb: Dictionary = towers[tid_b]
				if String(ta["tag"]) != String(tb["tag"]):
					links.append({
						"a_cell": idx, "b_cell": n_idx,
						"a_tid": tid_a, "b_tid": tid_b,
						"a_tag": String(ta["tag"]), "b_tag": String(tb["tag"]),
					})
					_apply_conduit_pair(bonuses[tid_a], tb, link_dmg_pct)
					_apply_conduit_pair(bonuses[tid_b], ta, link_dmg_pct)

	return { "links": links, "tower_bonuses": bonuses }


static func _apply_conduit_pair(dst_bonus: Dictionary, neighbor_tower: Dictionary, link_dmg_pct: float) -> void:
	dst_bonus["link_count"] = int(dst_bonus["link_count"]) + 1
	dst_bonus["dmg_pct"] = float(dst_bonus["dmg_pct"]) + link_dmg_pct
	match String(neighbor_tower["tag"]):
		"PYRO":
			dst_bonus["bonus_burn"] = int(dst_bonus["bonus_burn"]) + 3
		"VOLT":
			dst_bonus["bonus_chain"] = int(dst_bonus["bonus_chain"]) + 1
		"CRYO":
			dst_bonus["bonus_vs_slow_pct"] = float(dst_bonus["bonus_vs_slow_pct"]) + 0.15
		"KINETIC":
			dst_bonus["as_pct"] = float(dst_bonus["as_pct"]) + 0.20


static func evaluate_shift_overclock(
	board: Board6x6,
	towers: Dictionary,
	moved_cells_set: Dictionary,
	triad_cooldowns: Dictionary
) -> Dictionary:
	## Finds all newly formed Line Triads and L-Triads containing >=1 moved cell and 3 distinct tags.
	var candidate_triads: Array = []

	# 1. Horizontal Line Triads
	for y in range(Board6x6.SIZE):
		for x in range(Board6x6.SIZE - 2):
			candidate_triads.append([
				Board6x6.to_idx(x, y),
				Board6x6.to_idx(x + 1, y),
				Board6x6.to_idx(x + 2, y),
			])

	# 2. Vertical Line Triads
	for x in range(Board6x6.SIZE):
		for y in range(Board6x6.SIZE - 2):
			candidate_triads.append([
				Board6x6.to_idx(x, y),
				Board6x6.to_idx(x, y + 1),
				Board6x6.to_idx(x, y + 2),
			])

	# 3. L-Triads (center + 1 horizontal neighbor + 1 vertical neighbor)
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

	for tri in candidate_triads:
		var c0: int = tri[0]
		var c1: int = tri[1]
		var c2: int = tri[2]
		# Must include at least 1 cell moved by this Shift!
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
		# All 3 tags must be pairwise distinct!
		if tag0 == tag1 or tag1 == tag2 or tag0 == tag2:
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

	var cluster_tids: Array[int] = []
	for tid in cluster_tower_set.keys():
		cluster_tids.append(int(tid))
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
	}
