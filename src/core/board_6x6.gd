class_name Board6x6
extends RefCounted
## 6x6 Tectonic Slab Bastion grid model (zero Godot Node dependencies).

const SIZE: int = 6
const CELL_COUNT: int = 36

enum SlabKind { PATH = 0, FOUNDATION = 1, ANCHOR_PILLAR = 2 }
enum SlabRune { NONE = 0, OIL = 1, HASTE = 2 }

const SPAWN_CELL: Vector2i = Vector2i(0, 2)
const GOAL_CELL: Vector2i = Vector2i(5, 2)
const ANCHOR_CELL: Vector2i = Vector2i(2, 2)

# Flat arrays of size 36 indexed by idx = y * 6 + x
var kinds: PackedInt32Array = PackedInt32Array()
var runes: PackedInt32Array = PackedInt32Array()
var tower_ids: PackedInt32Array = PackedInt32Array()
var fixed_flags: PackedByteArray = PackedByteArray()
var temp_lock_timers: PackedFloat32Array = PackedFloat32Array()

# Heated axis anti-infinite-kiting state:
# heat_count: 0=Cold, 1=Heated I (+1 Energy), >=2=Overheated (Locked!)
var row_heat: PackedInt32Array = PackedInt32Array()
var row_heat_timer: PackedFloat32Array = PackedFloat32Array()
var col_heat: PackedInt32Array = PackedInt32Array()
var col_heat_timer: PackedFloat32Array = PackedFloat32Array()
var pivot_heat: Dictionary = {} # Vector2i -> { "count": int, "timer": float }

const HEAT_DURATION: float = 6.0


func _init() -> void:
	reset_default_layout()


static func to_idx(x: int, y: int) -> int:
	return y * SIZE + x


static func from_idx(idx: int) -> Vector2i:
	return Vector2i(idx % SIZE, idx / SIZE)


static func in_bounds(x: int, y: int) -> bool:
	return x >= 0 and x < SIZE and y >= 0 and y < SIZE


func reset_default_layout() -> void:
	kinds.resize(CELL_COUNT)
	runes.resize(CELL_COUNT)
	tower_ids.resize(CELL_COUNT)
	fixed_flags.resize(CELL_COUNT)
	temp_lock_timers.resize(CELL_COUNT)
	row_heat.resize(SIZE)
	row_heat_timer.resize(SIZE)
	col_heat.resize(SIZE)
	col_heat_timer.resize(SIZE)
	pivot_heat.clear()

	# Carefully engineered 6x6 Bastion layout:
	# Row 2 holds Spawn (0,2), Anchor Pillar (2,2), Goal (5,2) -> permanently fixed axis.
	# Rows 0, 1, 3, 4, 5 slide freely!
	# Pre-placed Arc Pylon (VOLT) @ (1,3) & Frost Spire (CRYO) @ (2,4); empty Foundation @ (3,4).
	# Building Ember Ballista @ (3,4) then sliding Row 4 LEFT (-1) creates an instant L-Triad Overclock!
	# P = PATH, F = FOUNDATION, A = ANCHOR_PILLAR
	var layout := [
		"FFPPPF", # y=0 (3F, 3P)
		"PPPFFP", # y=1 (2F, 4P)
		"SPAPFG", # y=2 (Spawn=(0,2), Anchor=(2,2), F=(4,2), Goal=(5,2))
		"PFPPFP", # y=3 (2F: (1,3)[V], (4,3); 4P)
		"PPFFFP", # y=4 (3F: (2,4)[C], (3,4)[build!], (4,4); 3P)
		"PPPPPP", # y=5 (6P bottom bypass — guarantees Row 4 Left/Right slides remain walkable!)
	]
	# Add 2 Foundations on Row 5 edges? Wait: (0,5) and (5,5) must stay PATH so Row 4 Left still connects (0,4)->(0,5)->...->(5,5)->(5,4)->(5,3)->(5,2)!
	# Wait: putting F at (2,0) gives even more strategic variety — let's verify all 36 cells:
	# Total Foundations = 3 + 2 + 1 + 2 + 3 = 11 -> let's make Row 0 = "FFPFFP" (4F), Row 1 = "PPFFFP" (3F) = 13 Foundations!
	layout = [
		"FFPFFP", # y=0 (4F, 2P)
		"PPFFFP", # y=1 (3F, 3P)
		"SPAPFG", # y=2 (Spawn=(0,2), Anchor=(2,2), F=(4,2), Goal=(5,2) -> 1F, 1A, 4P)
		"PFPPFP", # y=3 (2F: (1,3)[V], (4,3); 4P)
		"PPFFFP", # y=4 (3F: (2,4)[C], (3,4), (4,4); 3P)
		"PPPPPF", # y=5? Wait if (5,5)=F then (4,5)->(4,4) blocked; keep (5,5)=P and put F at (3,5)? No, keep Row 5 = "PPPPPP" or "PPPFPP"? Let's keep Row 5 = "PPPPPP" so south wrap is ultra-reliable!
	]
	layout[5] = "PPPPPP" # 13 Foundations + 22 Paths + 1 Anchor = 36 cells!

	for y in range(SIZE):
		var row_str: String = layout[y]
		for x in range(SIZE):
			var idx := to_idx(x, y)
			var ch := row_str[x]
			runes[idx] = SlabRune.NONE
			tower_ids[idx] = -1
			temp_lock_timers[idx] = 0.0
			fixed_flags[idx] = 0
			match ch:
				"F":
					kinds[idx] = SlabKind.FOUNDATION
				"A":
					kinds[idx] = SlabKind.ANCHOR_PILLAR
					fixed_flags[idx] = 1
				"S", "G":
					kinds[idx] = SlabKind.PATH
					fixed_flags[idx] = 1
				_:
					kinds[idx] = SlabKind.PATH

	for i in range(SIZE):
		row_heat[i] = 0
		row_heat_timer[i] = 0.0
		col_heat[i] = 0
		col_heat_timer[i] = 0.0


func clone_board() -> Board6x6:
	var copy := Board6x6.new()
	copy.kinds = kinds.duplicate()
	copy.runes = runes.duplicate()
	copy.tower_ids = tower_ids.duplicate()
	copy.fixed_flags = fixed_flags.duplicate()
	copy.temp_lock_timers = temp_lock_timers.duplicate()
	copy.row_heat = row_heat.duplicate()
	copy.row_heat_timer = row_heat_timer.duplicate()
	copy.col_heat = col_heat.duplicate()
	copy.col_heat_timer = col_heat_timer.duplicate()
	copy.pivot_heat = pivot_heat.duplicate(true)
	return copy


func is_walkable(idx: int) -> bool:
	return kinds[idx] == SlabKind.PATH


func can_shift_cell(idx: int) -> bool:
	return fixed_flags[idx] == 0 and kinds[idx] != SlabKind.ANCHOR_PILLAR and temp_lock_timers[idx] <= 0.0


func can_build_foundation(idx: int) -> bool:
	return kinds[idx] == SlabKind.FOUNDATION and tower_ids[idx] == -1 and temp_lock_timers[idx] <= 0.0


func tick_timers(dt: float) -> void:
	for i in range(CELL_COUNT):
		if temp_lock_timers[i] > 0.0:
			temp_lock_timers[i] = maxf(0.0, temp_lock_timers[i] - dt)
	for r in range(SIZE):
		if row_heat_timer[r] > 0.0:
			row_heat_timer[r] -= dt
			if row_heat_timer[r] <= 0.0:
				row_heat_timer[r] = 0.0
				row_heat[r] = 0
		if col_heat_timer[r] > 0.0:
			col_heat_timer[r] -= dt
			if col_heat_timer[r] <= 0.0:
				col_heat_timer[r] = 0.0
				col_heat[r] = 0
	var expired_pivots: Array = []
	for p_key in pivot_heat.keys():
		var st: Dictionary = pivot_heat[p_key]
		st["timer"] = float(st["timer"]) - dt
		if float(st["timer"]) <= 0.0:
			expired_pivots.append(p_key)
	for k in expired_pivots:
		pivot_heat.erase(k)


func cool_all_axes() -> void:
	for r in range(SIZE):
		row_heat[r] = 0
		row_heat_timer[r] = 0.0
		col_heat[r] = 0
		col_heat_timer[r] = 0.0
	pivot_heat.clear()


func get_pivot_heat(tl: Vector2i) -> int:
	if pivot_heat.has(tl):
		return int(pivot_heat[tl]["count"])
	return 0


func add_row_heat(row: int) -> void:
	row_heat[row] = mini(2, row_heat[row] + 1)
	row_heat_timer[row] = HEAT_DURATION


func add_col_heat(col: int) -> void:
	col_heat[col] = mini(2, col_heat[col] + 1)
	col_heat_timer[col] = HEAT_DURATION


func add_pivot_heat(tl: Vector2i) -> void:
	var prev := get_pivot_heat(tl)
	pivot_heat[tl] = { "count": mini(2, prev + 1), "timer": HEAT_DURATION }


func lock_row_temporarily(row: int, duration: float) -> void:
	if row < 0 or row >= SIZE:
		return
	for x in range(SIZE):
		var idx := to_idx(x, row)
		temp_lock_timers[idx] = maxf(temp_lock_timers[idx], duration)
