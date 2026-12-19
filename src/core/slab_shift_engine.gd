class_name SlabShiftEngine
extends RefCounted
## Executes and previews ROW_SLIDE, COL_SLIDE, and PIVOT_2X2 transforms on Board6x6.
## Enforces Anchor/Lock protection, Heated Axis anti-kiting, wrap-around enemy safety,
## Vanguard blocked-enemy dragging, and BFS invariants.

enum ShiftKind { ROW_SLIDE = 0, COL_SLIDE = 1, PIVOT_2X2 = 2 }


static func validate_shift_params(kind: int, target: Variant, dir: int) -> Dictionary:
	if dir != -1 and dir != 1:
		return { "ok": false, "reason": "INVALID_DIR" }
	match kind:
		ShiftKind.ROW_SLIDE:
			if typeof(target) != TYPE_INT:
				return { "ok": false, "reason": "INVALID_TARGET" }
			var row: int = target
			if row < 0 or row >= Board6x6.SIZE:
				return { "ok": false, "reason": "OUT_OF_BOUNDS" }
			return { "ok": true, "reason": "" }
		ShiftKind.COL_SLIDE:
			if typeof(target) != TYPE_INT:
				return { "ok": false, "reason": "INVALID_TARGET" }
			var col: int = target
			if col < 0 or col >= Board6x6.SIZE:
				return { "ok": false, "reason": "OUT_OF_BOUNDS" }
			return { "ok": true, "reason": "" }
		ShiftKind.PIVOT_2X2:
			if typeof(target) != TYPE_VECTOR2I:
				return { "ok": false, "reason": "INVALID_TARGET" }
			var tl: Vector2i = target
			if tl.x < 0 or tl.x >= Board6x6.SIZE - 1 or tl.y < 0 or tl.y >= Board6x6.SIZE - 1:
				return { "ok": false, "reason": "OUT_OF_BOUNDS" }
			return { "ok": true, "reason": "" }
		_:
			return { "ok": false, "reason": "INVALID_SHIFT" }


static func get_heat_state(board: Board6x6, kind: int, target: Variant) -> int:
	if not bool(validate_shift_params(kind, target, 1)["ok"]):
		return 0
	match kind:
		ShiftKind.ROW_SLIDE:
			return board.row_heat[int(target)]
		ShiftKind.COL_SLIDE:
			return board.col_heat[int(target)]
		ShiftKind.PIVOT_2X2:
			return board.get_pivot_heat(target as Vector2i)
	return 0


static func check_and_apply_on_board(
	board: Board6x6,
	kind: int,
	target: Variant,
	dir: int # -1 or +1 (+1 = right/down/CW, -1 = left/up/CCW)
) -> Dictionary:
	var pchk := validate_shift_params(kind, target, dir)
	if not bool(pchk["ok"]):
		return { "ok": false, "reason": String(pchk["reason"]) }
	var affected := PackedInt32Array()
	var cell_remap: Dictionary = {} # old_idx -> new_idx
	var wrapped_old_cells: Dictionary = {} # old_idx -> true

	match kind:
		ShiftKind.ROW_SLIDE:
			var row := int(target)
			if row < 0 or row >= Board6x6.SIZE:
				return { "ok": false, "reason": "OUT_OF_BOUNDS" }
			for x in range(Board6x6.SIZE):
				var idx := Board6x6.to_idx(x, row)
				if not board.can_shift_cell(idx):
					return { "ok": false, "reason": "ANCHOR_LOCKED" }
				affected.append(idx)
				var nx := posmod(x + dir, Board6x6.SIZE)
				var n_idx := Board6x6.to_idx(nx, row)
				cell_remap[idx] = n_idx
				if (dir > 0 and x == Board6x6.SIZE - 1) or (dir < 0 and x == 0):
					wrapped_old_cells[idx] = true

		ShiftKind.COL_SLIDE:
			var col := int(target)
			if col < 0 or col >= Board6x6.SIZE:
				return { "ok": false, "reason": "OUT_OF_BOUNDS" }
			for y in range(Board6x6.SIZE):
				var idx := Board6x6.to_idx(col, y)
				if not board.can_shift_cell(idx):
					return { "ok": false, "reason": "ANCHOR_LOCKED" }
				affected.append(idx)
				var ny := posmod(y + dir, Board6x6.SIZE)
				var n_idx := Board6x6.to_idx(col, ny)
				cell_remap[idx] = n_idx
				if (dir > 0 and y == Board6x6.SIZE - 1) or (dir < 0 and y == 0):
					wrapped_old_cells[idx] = true

		ShiftKind.PIVOT_2X2:
			var tl := target as Vector2i
			if tl.x < 0 or tl.x >= Board6x6.SIZE - 1 or tl.y < 0 or tl.y >= Board6x6.SIZE - 1:
				return { "ok": false, "reason": "OUT_OF_BOUNDS" }
			var ring := [
				Board6x6.to_idx(tl.x, tl.y),
				Board6x6.to_idx(tl.x + 1, tl.y),
				Board6x6.to_idx(tl.x + 1, tl.y + 1),
				Board6x6.to_idx(tl.x, tl.y + 1),
			]
			for idx in ring:
				if not board.can_shift_cell(idx):
					return { "ok": false, "reason": "ANCHOR_LOCKED" }
				affected.append(idx)
			for i in range(4):
				var next_i := posmod(i + dir, 4)
				cell_remap[ring[i]] = ring[next_i]
		_:
			return { "ok": false, "reason": "INVALID_SHIFT" }

	var old_kinds := {}
	var old_runes := {}
	var old_towers := {}
	for idx in affected:
		old_kinds[idx] = board.kinds[idx]
		old_runes[idx] = board.runes[idx]
		old_towers[idx] = board.tower_ids[idx]

	for old_idx in affected:
		var new_idx: int = cell_remap[old_idx]
		board.kinds[new_idx] = int(old_kinds[old_idx])
		board.runes[new_idx] = int(old_runes[old_idx])
		board.tower_ids[new_idx] = int(old_towers[old_idx])

	return {
		"ok": true,
		"reason": "",
		"affected": affected,
		"cell_remap": cell_remap,
		"wrapped_old_cells": wrapped_old_cells,
	}


static func preview_shift(
	board: Board6x6,
	towers: Dictionary,
	enemies: Array,
	triad_cooldowns: Dictionary,
	kind: int,
	target: Variant,
	dir: int,
	ignore_heat: bool = false
) -> Dictionary:
	var pchk := validate_shift_params(kind, target, dir)
	if not bool(pchk["ok"]):
		return {
			"valid": false,
			"reason": String(pchk["reason"]),
			"extra_energy": 0,
			"path": PackedInt32Array(),
			"will_overclock": false,
			"overclock_cells": PackedInt32Array(),
			"overclock_mult": 1.0,
			"overclock_center_tid": -1,
			"overclock_has_aether": false,
			"cell_remap": {},
			"affected": PackedInt32Array(),
		}

	var heat := get_heat_state(board, kind, target)
	if not ignore_heat and heat >= 2:
		return {
			"valid": false,
			"reason": "AXIS_OVERHEATED",
			"extra_energy": 0,
			"path": PackedInt32Array(),
			"will_overclock": false,
			"overclock_cells": PackedInt32Array(),
			"overclock_mult": 1.0,
			"overclock_center_tid": -1,
			"overclock_has_aether": false,
			"cell_remap": {},
			"affected": PackedInt32Array(),
		}

	var extra_energy := 0 if (ignore_heat or heat == 0) else 1
	var sim_board := board.clone_board()
	var apply_res := check_and_apply_on_board(sim_board, kind, target, dir)
	if not bool(apply_res["ok"]):
		return {
			"valid": false,
			"reason": String(apply_res["reason"]),
			"extra_energy": extra_energy,
			"path": PackedInt32Array(),
			"will_overclock": false,
			"overclock_cells": PackedInt32Array(),
			"overclock_mult": 1.0,
			"overclock_center_tid": -1,
			"overclock_has_aether": false,
			"cell_remap": {},
			"affected": PackedInt32Array(),
		}

	var remap: Dictionary = apply_res["cell_remap"]
	var wrapped: Dictionary = apply_res["wrapped_old_cells"]

	# Remap live enemy cells to verify Invariant 2 (zero trapped enemies!)
	var enemy_cells := PackedInt32Array()
	for e in enemies:
		if not bool(e["alive"]):
			continue
		var btid := int(e.get("blocked_by_tid", -1))
		if btid != -1 and towers.has(btid):
			# Blocked enemies drag cleanly with their Vanguard's slab!
			var v_old := int(towers[btid]["cell_idx"])
			var v_new := int(remap[v_old]) if remap.has(v_old) else v_old
			enemy_cells.append(v_new)
			continue
		var ex := clampi(int(floorf(float(e["fx"]))), 0, Board6x6.SIZE - 1)
		var ey := clampi(int(floorf(float(e["fy"]))), 0, Board6x6.SIZE - 1)
		var e_idx := Board6x6.to_idx(ex, ey)
		if remap.has(e_idx):
			if wrapped.has(e_idx):
				var dest_idx: int = remap[e_idx]
				if sim_board.is_walkable(dest_idx):
					enemy_cells.append(dest_idx)
				else:
					var found := -1
					for a_idx in apply_res["affected"]:
						if sim_board.is_walkable(a_idx):
							found = a_idx
							break
					enemy_cells.append(found)
			else:
				enemy_cells.append(int(remap[e_idx]))
		else:
			enemy_cells.append(e_idx)

	var bfs := BfsPathValidator.validate_and_build_flow(sim_board, enemy_cells)
	if not bool(bfs["valid"]):
		return {
			"valid": false,
			"reason": String(bfs["reason"]),
			"extra_energy": extra_energy,
			"path": PackedInt32Array(),
			"will_overclock": false,
			"overclock_cells": PackedInt32Array(),
			"overclock_mult": 1.0,
			"overclock_center_tid": -1,
			"overclock_has_aether": false,
			"cell_remap": remap,
			"affected": apply_res["affected"],
		}

	# Simulate tower cell positions for Overclock Triad prediction!
	var sim_towers: Dictionary = {}
	for tid in towers.keys():
		var t: Dictionary = towers[tid].duplicate()
		var c_idx := int(t["cell_idx"])
		if remap.has(c_idx):
			t["cell_idx"] = int(remap[c_idx])
		sim_towers[tid] = t

	var moved_set: Dictionary = {}
	for old_idx in apply_res["affected"]:
		moved_set[int(remap[old_idx])] = true

	var oc := OverclockSolver.evaluate_shift_overclock(sim_board, sim_towers, moved_set, triad_cooldowns)
	return {
		"valid": true,
		"reason": "",
		"extra_energy": extra_energy,
		"path": bfs["path"],
		"dist": bfs["dist"],
		"flow_dir": bfs["flow_dir"],
		"will_overclock": bool(oc["triggered"]),
		"overclock_cells": oc["cluster_cells"],
		"overclock_tower_ids": oc["cluster_tower_ids"],
		"overclock_triad_keys": oc["triad_keys"],
		"overclock_mult": float(oc["multiplier"]),
		"overclock_center_tid": int(oc["center_tower_id"]),
		"overclock_has_aether": bool(oc["has_aether"]),
		"cell_remap": remap,
		"wrapped_old_cells": wrapped,
		"affected": apply_res["affected"],
	}
