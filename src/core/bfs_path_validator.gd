class_name BfsPathValidator
extends RefCounted
## Reverse BFS anti-blocking validator and flow-field solver for 6x6 grid.
## Enforces Invariant 1 (Spawn -> Goal reachable) & Invariant 2 (all live enemies -> Goal reachable).

const UNREACHABLE: int = 255
# Direction indices: 0=Right(+1,0), 1=Left(-1,0), 2=Down(0,+1), 3=Up(0,-1), -1=None/Goal
const DX := [1, -1, 0, 0]
const DY := [0, 0, 1, -1]
const REVERSE_DIR := [1, 0, 3, 2]
const DIR_VECS := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]


static func validate_and_build_flow(
	board: Board6x6,
	live_enemy_cells: PackedInt32Array
) -> Dictionary:
	var dist := PackedInt32Array()
	dist.resize(Board6x6.CELL_COUNT)
	dist.fill(UNREACHABLE)

	var flow_dir := PackedInt32Array()
	flow_dir.resize(Board6x6.CELL_COUNT)
	flow_dir.fill(-1)

	var goal_idx := Board6x6.to_idx(Board6x6.GOAL_CELL.x, Board6x6.GOAL_CELL.y)
	var spawn_idx := Board6x6.to_idx(Board6x6.SPAWN_CELL.x, Board6x6.SPAWN_CELL.y)

	if not board.is_walkable(goal_idx):
		return {
			"valid": false,
			"reason": "GOAL_BLOCKED",
			"dist": dist,
			"flow_dir": flow_dir,
			"path": PackedInt32Array(),
		}

	# Fixed ring-buffer BFS queue of max 36 ints
	var queue := PackedInt32Array()
	queue.resize(Board6x6.CELL_COUNT)
	var head: int = 0
	var tail: int = 0

	dist[goal_idx] = 0
	queue[tail] = goal_idx
	tail += 1

	while head < tail:
		var curr := queue[head]
		head += 1
		var cx := curr % Board6x6.SIZE
		var cy := curr / Board6x6.SIZE
		var next_d := dist[curr] + 1

		for d in range(4):
			var nx := cx + int(DX[d])
			var ny := cy + int(DY[d])
			if nx < 0 or nx >= Board6x6.SIZE or ny < 0 or ny >= Board6x6.SIZE:
				continue
			var n_idx := ny * Board6x6.SIZE + nx
			if dist[n_idx] != UNREACHABLE:
				continue
			if not board.is_walkable(n_idx):
				continue
			dist[n_idx] = next_d
			flow_dir[n_idx] = int(REVERSE_DIR[d])
			queue[tail] = n_idx
			tail += 1

	# Invariant 1: Spawn Gate must reach Bastion Core
	if dist[spawn_idx] == UNREACHABLE:
		return {
			"valid": false,
			"reason": "PATH_BLOCKED",
			"dist": dist,
			"flow_dir": flow_dir,
			"path": PackedInt32Array(),
		}

	# Invariant 2: Every live enemy cell must still reach Bastion Core
	for i in range(live_enemy_cells.size()):
		var e_idx := live_enemy_cells[i]
		if e_idx < 0 or e_idx >= Board6x6.CELL_COUNT or dist[e_idx] == UNREACHABLE:
			return {
				"valid": false,
				"reason": "ENEMY_TRAPPED",
				"dist": dist,
				"flow_dir": flow_dir,
				"path": PackedInt32Array(),
			}

	var path := trace_path(spawn_idx, goal_idx, flow_dir)
	return {
		"valid": true,
		"reason": "",
		"dist": dist,
		"flow_dir": flow_dir,
		"path": path,
	}


static func trace_path(start_idx: int, goal_idx: int, flow_dir: PackedInt32Array) -> PackedInt32Array:
	var out := PackedInt32Array()
	var curr := start_idx
	var safety := 0
	out.append(curr)
	while curr != goal_idx and safety < Board6x6.CELL_COUNT:
		var d := flow_dir[curr]
		if d < 0 or d > 3:
			break
		var cx := curr % Board6x6.SIZE
		var cy := curr / Board6x6.SIZE
		var nx := cx + int(DX[d])
		var ny := cy + int(DY[d])
		if not Board6x6.in_bounds(nx, ny):
			break
		curr = ny * Board6x6.SIZE + nx
		out.append(curr)
		safety += 1
	return out


static func find_nearest_walkable_cell(board: Board6x6, origin_idx: int, dist_field: PackedInt32Array) -> int:
	if origin_idx >= 0 and origin_idx < Board6x6.CELL_COUNT and board.is_walkable(origin_idx) and dist_field[origin_idx] < UNREACHABLE:
		return origin_idx
	var oc := Board6x6.from_idx(clampi(origin_idx, 0, Board6x6.CELL_COUNT - 1))
	var best_idx := Board6x6.to_idx(Board6x6.SPAWN_CELL.x, Board6x6.SPAWN_CELL.y)
	var best_score := 99999
	for idx in range(Board6x6.CELL_COUNT):
		if board.is_walkable(idx) and dist_field[idx] < UNREACHABLE:
			var c := Board6x6.from_idx(idx)
			var manhattan := absi(c.x - oc.x) + absi(c.y - oc.y)
			if manhattan < best_score:
				best_score = manhattan
				best_idx = idx
	return best_idx
