class_name BoardDiorama
extends Node2D
## 2.5D Isometric Obsidian-Amber Tactile Diorama for SHIFTWARD Prototype v0.1.
## Renders:
## - 6x6 beveled isometric basalt slabs (recessed PATH, raised FOUNDATION, brass-riveted ANCHOR)
## - Molten ember fractures on Heated / Overheated axes + Boss Slam row lock chains
## - Oil & Haste slab rune inscriptions
## - Interactive Rail Handles (◀ ▶ >=44x44px) for slidable rows (0,1,3,4,5) & 2x2 Pivot Dials (⟳)
## - Sculpted geometric multi-layer Towers (PYRO/VOLT/CRYO/KINETIC) with Lv1-3 rings, drop-slam & recoil
## - Distinct Enemy silhouettes + HP/Armor bars + Status icons + Boss Anchor Brute 2s Slam Telegraph
## - Passive Conduit glowing tethers + HDR Faultline Overclock x3.0-6.0 plasma arcs
## - Live BFS Ghost Path scrolling arrows + Ghost Slab Offset + OVERCLOCK x3.0 READY! / BLOCKED banners

signal cell_hovered(cell_idx: int)
signal cell_clicked(cell_idx: int)
signal rail_hovered(row_idx: int, dir: int)
signal rail_clicked(row_idx: int, dir: int)
signal pivot_hovered(px: int, py: int)
signal pivot_clicked(px: int, py: int)

const TILE_W: float = 104.0
const TILE_H: float = 52.0
const SLAB_DEPTH: float = 20.0
const FOUNDATION_LIFT: float = 8.0
const BOARD_ORIGIN: Vector2 = Vector2(640.0, 148.0)

# Obsidian-Amber Art Direction Bible Palette
const COL_BG_GRID := Color("#161B24")
const COL_PATH_TOP := Color("#1A1F29")
const COL_PATH_SIDE_L := Color("#12161E")
const COL_PATH_SIDE_R := Color("#0D1016")
const COL_PATH_EDGE := Color("#2B3445")
const COL_FOUND_TOP := Color("#272E3B")
const COL_FOUND_SIDE_L := Color("#1C222E")
const COL_FOUND_SIDE_R := Color("#151A24")
const COL_FOUND_EDGE := Color("#465268")
const COL_ANCHOR_TOP := Color("#333C4D")
const COL_BRASS := Color("#D4A446")
const COL_AMBER := Color("#FF9E2C")
const COL_TEAL := Color("#2EE6D6")
const COL_DANGER := Color("#E63946")
const COL_OC_GOLD := Color("#FFF2C2")

const PIVOT_COORDS: Array[Vector2i] = [
	Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0), Vector2i(4, 0),
	Vector2i(0, 3), Vector2i(1, 3), Vector2i(2, 3), Vector2i(3, 3), Vector2i(4, 3),
	Vector2i(0, 4), Vector2i(1, 4), Vector2i(2, 4), Vector2i(3, 4), Vector2i(4, 4),
]

var sim: SimEngine
var _time: float = 0.0
var _font: Font

# Interaction / Preview state driven by MainGame
var hover_cell: int = -1
var hover_rail_row: int = -1
var hover_rail_dir: int = 0 # -1 left, +1 right
var hover_pivot: Vector2i = Vector2i(-1, -1)

var active_card_dragging: bool = false
var active_card_def: Dictionary = {}
var active_card_is_shift_mode: bool = false
var shift_preview: Dictionary = {} # result from sim.preview_card_shift(...)
var build_preview_ok: bool = false
var build_preview_merge: bool = false
var build_preview_reason: String = ""

# Tutorial highlight targets
var tutorial_highlight_cell: int = -1
var tutorial_highlight_rail_row: int = -1
var tutorial_highlight_rail_dir: int = 0

# Smooth visual animation states (purely visual, never affects SimEngine)
var _shift_anim_timer: float = 0.0
var _shift_anim_duration: float = 0.24
var _shift_anim_offsets: Dictionary = {} # new_cell_idx -> start_pixel_offset Vector2
var _tower_drop_anims: Dictionary = {} # tower_id -> float (0..1)
var _tower_recoil_anims: Dictionary = {} # tower_id -> float (0..1)
var _oc_flash_cells: Dictionary = {} # cell_idx -> float remaining
var _row_blast_flashes: Array[Dictionary] = [] # {row, timer}
var _ambient_embers: Array[Dictionary] = []


func _ready() -> void:
	_font = ThemeDB.fallback_font
	for i in range(28):
		_ambient_embers.append({
			"pos": Vector2(randf_range(220.0, 1060.0), randf_range(70.0, 510.0)),
			"vel": Vector2(randf_range(-8.0, 8.0), randf_range(-18.0, -7.0)),
			"sz": randf_range(1.2, 2.8),
			"phase": randf() * TAU,
		})


func grid_to_iso(fx: float, fy: float, elevation: float = 0.0) -> Vector2:
	var sx := BOARD_ORIGIN.x + (fx - fy) * (TILE_W * 0.5)
	var sy := BOARD_ORIGIN.y + (fx + fy) * (TILE_H * 0.5) - elevation
	return Vector2(sx, sy)


func cell_center_iso(cell_idx: int, lift: bool = true) -> Vector2:
	var c := Board6x6.from_idx(cell_idx)
	var elev := 0.0
	if lift and sim != null:
		var k := sim.board.kinds[cell_idx]
		if k == Board6x6.SlabKind.FOUNDATION or k == Board6x6.SlabKind.ANCHOR_PILLAR:
			elev = FOUNDATION_LIFT
	var base := grid_to_iso(float(c.x) + 0.5, float(c.y) + 0.5, elev)
	if _shift_anim_timer > 0.0 and _shift_anim_offsets.has(cell_idx):
		var t := clampf(_shift_anim_timer / _shift_anim_duration, 0.0, 1.0)
		var ease_t := t * t * (3.0 - 2.0 * t)
		base += Vector2(_shift_anim_offsets[cell_idx]) * ease_t
	return base


func get_rail_handle_pos(row: int, dir: int) -> Vector2:
	# dir = -1 => left/northwest handle outside col 0; dir = +1 => right/southeast handle outside col 5
	if dir < 0:
		return grid_to_iso(-0.42, float(row) + 0.5, 4.0)
	return grid_to_iso(6.42, float(row) + 0.5, 4.0)


func get_pivot_handle_pos(px: int, py: int) -> Vector2:
	return grid_to_iso(float(px) + 1.0, float(py) + 1.0, FOUNDATION_LIFT + 2.0)


func screen_to_hit(local_pos: Vector2) -> Dictionary:
	## Hit-tests in priority order: Rail Handles (44x44) -> Pivot Dials (when shift-capable card active) -> 6x6 Slabs.
	if sim == null:
		return { "type": "NONE" }

	# 1. Rail Handles (rows 0, 1, 3, 4, 5)
	var best_rail_d := 27.0 # 54px diameter hit zone (>44x44px ergonomic minimum!)
	var hit_row := -1
	var hit_dir := 0
	for r in range(Board6x6.SIZE):
		if r == 2:
			continue
		for d in [-1, 1]:
			var hp := get_rail_handle_pos(r, d)
			var dist := local_pos.distance_to(hp)
			if dist < best_rail_d:
				best_rail_d = dist
				hit_row = r
				hit_dir = d
	if hit_row != -1:
		return { "type": "RAIL", "row": hit_row, "dir": hit_dir }

	# 2. Pivot 2x2 Handles (active when dragging a PIVOT_2X2 card!)
	var sv := String(active_card_def.get("shift_vector", ""))
	var show_pivots := active_card_dragging and (sv == "PIVOT_2X2" or sv == "ANY")
	if show_pivots:
		var best_p_d := 22.0
		var best_pv := Vector2i(-1, -1)
		for pv in PIVOT_COORDS:
			var pp := get_pivot_handle_pos(pv.x, pv.y)
			var dist := local_pos.distance_to(pp)
			if dist < best_p_d:
				best_p_d = dist
				best_pv = pv
		if best_pv.x != -1:
			return { "type": "PIVOT", "pivot": best_pv }

	# 3. 6x6 Isometric Slabs (account for foundation elevation by checking back-to-front reverse)
	var best_cell := -1
	var best_score := 1.05
	for y in range(Board6x6.SIZE - 1, -1, -1):
		for x in range(Board6x6.SIZE - 1, -1, -1):
			var idx := Board6x6.to_idx(x, y)
			var center := cell_center_iso(idx, true)
			var dx := absf(local_pos.x - center.x) / (TILE_W * 0.5)
			var dy := absf(local_pos.y - center.y) / (TILE_H * 0.5)
			var manhattan := dx + dy
			if manhattan <= 1.04 and manhattan < best_score:
				best_score = manhattan
				best_cell = idx
	if best_cell != -1:
		return { "type": "CELL", "cell_idx": best_cell }

	return { "type": "NONE" }


func notify_shift_executed(remap: Dictionary) -> void:
	_shift_anim_offsets.clear()
	for old_i in remap.keys():
		var new_i := int(remap[old_i])
		var old_c := Board6x6.from_idx(int(old_i))
		var new_c := Board6x6.from_idx(new_i)
		# Clamp wrap-around offset so wrapped tiles slide in cleanly from edge
		var dx := clampi(old_c.x - new_c.x, -1, 1)
		var dy := clampi(old_c.y - new_c.y, -1, 1)
		var p_old := grid_to_iso(float(new_c.x + dx) + 0.5, float(new_c.y + dy) + 0.5, 0.0)
		var p_new := grid_to_iso(float(new_c.x) + 0.5, float(new_c.y) + 0.5, 0.0)
		_shift_anim_offsets[new_i] = p_old - p_new
	_shift_anim_timer = _shift_anim_duration


func notify_tower_drop(tower_id: int) -> void:
	_tower_drop_anims[tower_id] = 1.0


func notify_tower_recoil(tower_id: int) -> void:
	_tower_recoil_anims[tower_id] = 1.0


func notify_overclock_cells(cells: PackedInt32Array) -> void:
	for c in cells:
		_oc_flash_cells[int(c)] = 1.15


func notify_row_blast(row: int) -> void:
	_row_blast_flashes.append({ "row": row, "timer": 0.45 })


func tick_visuals(dt: float) -> void:
	_time += dt
	if _shift_anim_timer > 0.0:
		_shift_anim_timer = maxf(0.0, _shift_anim_timer - dt)

	for tid in _tower_drop_anims.keys().duplicate():
		_tower_drop_anims[tid] = maxf(0.0, float(_tower_drop_anims[tid]) - dt * 4.5)
		if float(_tower_drop_anims[tid]) <= 0.0:
			_tower_drop_anims.erase(tid)

	for tid in _tower_recoil_anims.keys().duplicate():
		_tower_recoil_anims[tid] = maxf(0.0, float(_tower_recoil_anims[tid]) - dt * 6.0)
		if float(_tower_recoil_anims[tid]) <= 0.0:
			_tower_recoil_anims.erase(tid)

	for ci in _oc_flash_cells.keys().duplicate():
		_oc_flash_cells[ci] = maxf(0.0, float(_oc_flash_cells[ci]) - dt)
		if float(_oc_flash_cells[ci]) <= 0.0:
			_oc_flash_cells.erase(ci)

	for i in range(_row_blast_flashes.size() - 1, -1, -1):
		_row_blast_flashes[i]["timer"] = float(_row_blast_flashes[i]["timer"]) - dt
		if float(_row_blast_flashes[i]["timer"]) <= 0.0:
			_row_blast_flashes.remove_at(i)

	for emb in _ambient_embers:
		var p: Vector2 = Vector2(emb["pos"]) + Vector2(emb["vel"]) * dt
		if p.y < 60.0:
			p.y = 515.0
			p.x = randf_range(240.0, 1040.0)
		emb["pos"] = p

	queue_redraw()


func _draw() -> void:
	if sim == null:
		return

	_draw_arena_backdrop()
	_draw_board_shadow()
	_draw_slabs_back_to_front()
	_draw_live_enemy_path()
	_draw_conduit_and_overclock_links()
	_draw_row_blasts()
	_draw_entities_depth_sorted()
	_draw_projectiles()
	_draw_shift_and_build_previews()
	_draw_rail_and_pivot_handles()
	_draw_tutorial_indicators()


func _draw_arena_backdrop() -> void:
	# Subtle dark obsidian drafting radial halo behind the 6x6 board
	var center := Vector2(640.0, 295.0)
	draw_circle(center, 370.0, Color(0.11, 0.14, 0.20, 0.25))
	draw_circle(center, 250.0, Color(0.16, 0.14, 0.12, 0.16))

	# Faint architectural isometric framing lines under the diorama
	for k in range(-3, 4):
		var a := grid_to_iso(float(k) * 2.0, -1.0, -34.0)
		var b := grid_to_iso(float(k) * 2.0, 7.0, -34.0)
		draw_line(a, b, Color(0.22, 0.28, 0.36, 0.14), 1.0)
		var c := grid_to_iso(-1.0, float(k) * 2.0, -34.0)
		var d := grid_to_iso(7.0, float(k) * 2.0, -34.0)
		draw_line(c, d, Color(0.22, 0.28, 0.36, 0.14), 1.0)

	# Ambient rising volcanic ember motes
	for emb in _ambient_embers:
		var a := 0.22 + 0.18 * sin(_time * 2.5 + float(emb["phase"]))
		draw_circle(Vector2(emb["pos"]), float(emb["sz"]), Color(1.0, 0.62, 0.22, a))


func _draw_board_shadow() -> void:
	# Grounded drop shadow plinth underneath the entire 6x6 tectonic stone slab block
	var p_top := grid_to_iso(0.0, 0.0, -SLAB_DEPTH - 14.0)
	var p_right := grid_to_iso(6.0, 0.0, -SLAB_DEPTH - 14.0)
	var p_bot := grid_to_iso(6.0, 6.0, -SLAB_DEPTH - 14.0)
	var p_left := grid_to_iso(0.0, 6.0, -SLAB_DEPTH - 14.0)
	draw_colored_polygon(PackedVector2Array([p_top, p_right, p_bot, p_left]), Color(0.02, 0.03, 0.05, 0.72))

	# Subtle metallic guide rail tracks along slidable rows
	for r: int in [0, 1, 3, 4, 5]:
		var ra := grid_to_iso(-0.28, float(r) + 0.5, -6.0)
		var rb := grid_to_iso(6.28, float(r) + 0.5, -6.0)
		var is_hl: bool = (hover_rail_row == r) or (tutorial_highlight_rail_row == r)
		var rcol := Color(0.18, 0.90, 0.84, 0.55) if is_hl else Color(0.24, 0.30, 0.40, 0.28)
		draw_line(ra, rb, rcol, 3.0 if is_hl else 1.5, true)


func _draw_slabs_back_to_front() -> void:
	var affected_preview := {}
	if active_card_is_shift_mode and shift_preview.has("affected"):
		for ci in shift_preview["affected"]:
			affected_preview[int(ci)] = true

	for sum_xy in range(Board6x6.SIZE * 2 - 1):
		for x in range(Board6x6.SIZE):
			var y := sum_xy - x
			if y < 0 or y >= Board6x6.SIZE:
				continue
			var idx := Board6x6.to_idx(x, y)
			_draw_single_slab(x, y, idx, affected_preview.has(idx))


func _draw_single_slab(x: int, y: int, idx: int, in_shift_preview: bool) -> void:
	var kind := sim.board.kinds[idx]
	var rune := sim.board.runes[idx]
	var cell_v := Vector2i(x, y)
	var is_spawn := cell_v == Board6x6.SPAWN_CELL
	var is_goal := cell_v == Board6x6.GOAL_CELL
	var is_raised := (kind == Board6x6.SlabKind.FOUNDATION or kind == Board6x6.SlabKind.ANCHOR_PILLAR)
	var lift := FOUNDATION_LIFT if is_raised else 0.0
	var depth := SLAB_DEPTH + (FOUNDATION_LIFT if is_raised else 0.0)

	# Visual shift animation offset + gentle hover preview slide offset!
	var offset := Vector2.ZERO
	if _shift_anim_timer > 0.0 and _shift_anim_offsets.has(idx):
		var t := clampf(_shift_anim_timer / _shift_anim_duration, 0.0, 1.0)
		offset += Vector2(_shift_anim_offsets[idx]) * (t * t * (3.0 - 2.0 * t))
	if in_shift_preview and bool(shift_preview.get("valid", false)):
		# Subtle tactile preview shift nudge in target direction!
		if hover_rail_row == y and hover_rail_dir != 0:
			var dir_vec := (grid_to_iso(1.0, 0.0, 0.0) - grid_to_iso(0.0, 0.0, 0.0)).normalized()
			offset += dir_vec * float(hover_rail_dir) * (8.0 + 2.5 * sin(_time * 8.0))
		elif hover_pivot.x != -1:
			offset += Vector2(0.0, -5.0 - 2.0 * sin(_time * 8.0))

	var c := grid_to_iso(float(x) + 0.5, float(y) + 0.5, lift) + offset
	var hw := TILE_W * 0.48
	var hh := TILE_H * 0.48
	var pt_n := c + Vector2(0.0, -hh)
	var pt_e := c + Vector2(hw, 0.0)
	var pt_s := c + Vector2(0.0, hh)
	var pt_w := c + Vector2(-hw, 0.0)

	var top_col := COL_FOUND_TOP if is_raised else COL_PATH_TOP
	var side_l := COL_FOUND_SIDE_L if is_raised else COL_PATH_SIDE_L
	var side_r := COL_FOUND_SIDE_R if is_raised else COL_PATH_SIDE_R
	var edge_col := COL_FOUND_EDGE if is_raised else COL_PATH_EDGE

	if kind == Board6x6.SlabKind.ANCHOR_PILLAR:
		top_col = COL_ANCHOR_TOP
		edge_col = COL_BRASS
	elif is_spawn:
		top_col = Color("#2D1820")
		edge_col = COL_DANGER
	elif is_goal:
		top_col = Color("#2D2518")
		edge_col = COL_AMBER

	# Row heat tint (Heated / Overheated anti-spam feedback!)
	var row_heat := sim.board.row_heat[y]
	var col_heat := sim.board.col_heat[x]
	var heat := maxi(row_heat, col_heat)
	if heat == 1:
		top_col = top_col.lerp(Color("#693518"), 0.35)
		edge_col = edge_col.lerp(COL_AMBER, 0.6)
	elif heat >= 2:
		var pulse := 0.5 + 0.5 * sin(_time * 6.0)
		top_col = top_col.lerp(Color("#8E1E1E"), 0.45 + 0.15 * pulse)
		edge_col = COL_DANGER

	# Boss temp lock tint
	var is_temp_locked := sim.board.temp_lock_timers[idx] > 0.0
	if is_temp_locked:
		top_col = top_col.lerp(Color("#5A141C"), 0.55)
		edge_col = COL_DANGER

	# Shift preview highlight
	if in_shift_preview:
		var ok := bool(shift_preview.get("valid", false))
		var hl_col := COL_TEAL if ok else COL_DANGER
		top_col = top_col.lerp(hl_col, 0.25)
		edge_col = hl_col

	# Hover build highlight
	if hover_cell == idx and not active_card_is_shift_mode:
		if active_card_dragging:
			var bcol := COL_AMBER if build_preview_ok else COL_DANGER
			top_col = top_col.lerp(bcol, 0.30)
			edge_col = bcol
		else:
			top_col = top_col.lightened(0.10)
			edge_col = edge_col.lightened(0.25)

	# Overclock flash on slab
	if _oc_flash_cells.has(idx):
		var f := clampf(float(_oc_flash_cells[idx]), 0.0, 1.0)
		top_col = top_col.lerp(COL_OC_GOLD, f * 0.52)
		edge_col = COL_OC_GOLD

	# Draw Left & Right Bevel Faces (2.5D thickness!)
	var d_vec := Vector2(0.0, depth)
	draw_colored_polygon(PackedVector2Array([pt_w, pt_s, pt_s + d_vec, pt_w + d_vec]), side_l)
	draw_colored_polygon(PackedVector2Array([pt_s, pt_e, pt_e + d_vec, pt_s + d_vec]), side_r)
	# Vertical corner seam highlight
	draw_line(pt_s, pt_s + d_vec, Color(0.06, 0.08, 0.11, 0.8), 1.2)

	# Draw Top Diamond Face
	draw_colored_polygon(PackedVector2Array([pt_n, pt_e, pt_s, pt_w]), top_col)

	# Subtle top-left bevel catchlight
	draw_line(pt_w, pt_n, edge_col.lightened(0.18), 1.4, true)
	draw_line(pt_n, pt_e, edge_col, 1.2, true)
	draw_line(pt_e, pt_s, edge_col.darkened(0.18), 1.1, true)
	draw_line(pt_s, pt_w, edge_col.darkened(0.12), 1.1, true)

	# Foundation socket ring (signals "BUILD HERE" intuitively with zero text!)
	if kind == Board6x6.SlabKind.FOUNDATION and sim.board.tower_ids[idx] == -1:
		var inner_pts := PackedVector2Array([
			c + Vector2(0.0, -hh * 0.45),
			c + Vector2(hw * 0.45, 0.0),
			c + Vector2(0.0, hh * 0.45),
			c + Vector2(-hw * 0.45, 0.0),
			c + Vector2(0.0, -hh * 0.45),
		])
		draw_polyline(inner_pts, Color(0.45, 0.54, 0.68, 0.36), 1.2, true)

	# Molten crack veins on Heated / Overheated slabs
	if heat >= 1:
		var vein_col := COL_AMBER if heat == 1 else Color(1.0, 0.35, 0.18, 0.92)
		draw_line(c + Vector2(-hw * 0.45, -hh * 0.1), c + Vector2(0.0, hh * 0.15), vein_col, 1.8)
		draw_line(c + Vector2(0.0, hh * 0.15), c + Vector2(hw * 0.42, -hh * 0.18), vein_col, 1.5)

	# Slab Runes (OIL = amber-violet slick, HASTE = glowing gold chevrons)
	if rune == Board6x6.SlabRune.OIL:
		var oil_pts := PackedVector2Array()
		for k in range(16):
			var a := float(k) / 16.0 * TAU
			oil_pts.append(c + Vector2(cos(a) * 20.0, sin(a) * 10.0))
		draw_colored_polygon(oil_pts, Color(0.12, 0.08, 0.16, 0.85))
		draw_polyline(oil_pts, Color(0.85, 0.55, 0.25, 0.75), 1.5, true)
	elif rune == Board6x6.SlabRune.HASTE:
		for dy in [-6.0, 2.0]:
			var ch := PackedVector2Array([
				c + Vector2(-12.0, dy + 4.0),
				c + Vector2(0.0, dy - 4.0),
				c + Vector2(12.0, dy + 4.0),
			])
			draw_polyline(ch, Color(1.0, 0.84, 0.28, 0.85), 2.2, true)

	# Special Slabs: ANCHOR PILLAR, SPAWN PORTAL, CORE CITADEL
	if kind == Board6x6.SlabKind.ANCHOR_PILLAR:
		_draw_anchor_monolith(c)
	elif is_spawn:
		_draw_spawn_portal(c)
	elif is_goal:
		_draw_core_citadel(c)

	# Temp Boss Lock Red X Chain
	if is_temp_locked:
		draw_line(pt_w.lerp(c, 0.3), pt_e.lerp(c, 0.3), COL_DANGER, 2.6)
		draw_line(pt_n.lerp(c, 0.3), pt_s.lerp(c, 0.3), COL_DANGER, 2.6)


func _draw_anchor_monolith(c: Vector2) -> void:
	# Brass-riveted immoveable tectonic keystone on (2,2)
	var base := PackedVector2Array([
		c + Vector2(0, -14), c + Vector2(18, -4), c + Vector2(0, 6), c + Vector2(-18, -4)
	])
	var cap := PackedVector2Array([
		c + Vector2(0, -28), c + Vector2(13, -20), c + Vector2(0, -13), c + Vector2(-13, -20)
	])
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(-18, -4), c + Vector2(0, 6), c + Vector2(0, -13), c + Vector2(-13, -20)
	]), Color("#232A38"))
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(0, 6), c + Vector2(18, -4), c + Vector2(13, -20), c + Vector2(0, -13)
	]), Color("#1A202C"))
	draw_colored_polygon(cap, Color("#3F4A5F"))
	draw_polyline(PackedVector2Array([cap[0], cap[1], cap[2], cap[3], cap[0]]), COL_BRASS, 1.8, true)
	# 4 antique brass corner rivets
	for rv in [base[0], base[1], base[2], base[3]]:
		draw_circle(rv, 2.6, COL_BRASS)


func _draw_spawn_portal(c: Vector2) -> void:
	var pulse := 0.85 + 0.15 * sin(_time * 4.5)
	for ring_r in [24.0 * pulse, 15.0 * pulse]:
		var pts := PackedVector2Array()
		for k in range(20):
			var a := float(k) / 20.0 * TAU + _time * 1.4
			pts.append(c + Vector2(cos(a) * ring_r, sin(a) * ring_r * 0.5))
		pts.append(pts[0])
		draw_polyline(pts, COL_DANGER if ring_r > 18.0 else Color(1.0, 0.6, 0.4, 0.9), 2.2, true)
	draw_circle(c, 7.0 * pulse, Color(0.95, 0.25, 0.30, 0.85))
	if _font != null:
		draw_string(_font, c + Vector2(-21.0, -22.0), "SPAWN", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1.0, 0.65, 0.65, 0.92))


func _draw_core_citadel(c: Vector2) -> void:
	var pulse := 0.85 + 0.15 * sin(_time * 3.8)
	var hp_ratio := float(sim.core_hp) / float(SimEngine.MAX_CORE_HP)
	var glow_col := COL_AMBER.lerp(COL_DANGER, 1.0 - hp_ratio)
	# Floating golden crystal monolith
	var float_y := -22.0 + sin(_time * 3.2) * 3.0
	var crystal := PackedVector2Array([
		c + Vector2(0.0, float_y - 24.0),
		c + Vector2(14.0, float_y - 4.0),
		c + Vector2(0.0, float_y + 12.0),
		c + Vector2(-14.0, float_y - 4.0),
	])
	draw_circle(c + Vector2(0.0, float_y - 4.0), 22.0 * pulse, Color(glow_col.r, glow_col.g, glow_col.b, 0.22))
	draw_colored_polygon(crystal, glow_col)
	draw_colored_polygon(PackedVector2Array([
		crystal[0], crystal[1], crystal[2], c + Vector2(0.0, float_y - 4.0)
	]), glow_col.lightened(0.32))
	draw_polyline(PackedVector2Array([crystal[0], crystal[1], crystal[2], crystal[3], crystal[0]]), COL_OC_GOLD, 1.8, true)

	if _font != null:
		var lbl := "CORE %d/%d" % [sim.core_hp, SimEngine.MAX_CORE_HP]
		draw_string(_font, c + Vector2(-31.0, float_y - 30.0), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, COL_OC_GOLD)


func _draw_live_enemy_path() -> void:
	var path := sim.current_path
	if path.size() < 2:
		return
	var pts := PackedVector2Array()
	for ci in path:
		pts.append(cell_center_iso(int(ci), false) + Vector2(0.0, -2.0))

	# Subtle glowing floor route track
	draw_polyline(pts, Color(0.90, 0.30, 0.35, 0.22), 9.0, true)
	draw_polyline(pts, Color(1.0, 0.56, 0.36, 0.48), 2.2, true)

	# Animated marching directional chevron dots along current path
	for i in range(pts.size() - 1):
		var a := pts[i]
		var b := pts[i + 1]
		var frac := fposmod(_time * 1.35 + float(i) * 0.27, 1.0)
		var pos := a.lerp(b, frac)
		var dir := (b - a).normalized()
		var perp := Vector2(-dir.y, dir.x)
		var tip := pos + dir * 5.5
		var l := pos - dir * 3.5 + perp * 4.0
		var r := pos - dir * 3.5 - perp * 4.0
		draw_colored_polygon(PackedVector2Array([tip, l, r]), Color(1.0, 0.72, 0.42, 0.75))


func _draw_conduit_and_overclock_links() -> void:
	# 1. Passive Conduit Links (crisp teal/gold glowing energy tethers between adjacent different-tag towers)
	for link in sim.passive_links:
		var pa := cell_center_iso(int(link["a_cell"]), true) + Vector2(0.0, -14.0)
		var pb := cell_center_iso(int(link["b_cell"]), true) + Vector2(0.0, -14.0)
		var tid_a := int(link["a_tid"])
		var tid_b := int(link["b_tid"])
		var both_oc := sim.towers.has(tid_a) and sim.towers.has(tid_b) \
			and float(sim.towers[tid_a]["overclock_timer"]) > 0.0 \
			and float(sim.towers[tid_b]["overclock_timer"]) > 0.0

		if both_oc:
			# Blazing HDR-bright Overclock x3.0 plasma arc!
			_draw_jagged_arc(pa, pb, COL_AMBER, COL_OC_GOLD, 9.0, 3.2, 6.5)
		else:
			# Subtle shimmering Passive Conduit tether
			draw_line(pa, pb, Color(0.18, 0.90, 0.84, 0.26), 6.0, true)
			draw_line(pa, pb, Color(0.45, 0.96, 0.92, 0.78), 2.0, true)
			var mid := pa.lerp(pb, fposmod(_time * 0.9, 1.0))
			draw_circle(mid, 3.2, COL_OC_GOLD)


func _draw_jagged_arc(a: Vector2, b: Vector2, outer_col: Color, core_col: Color, glow_w: float, core_w: float, jitter: float) -> void:
	var segs := 8
	var pts := PackedVector2Array()
	var perp := (b - a).normalized().orthogonal()
	for i in range(segs + 1):
		var t := float(i) / float(segs)
		var p := a.lerp(b, t)
		if i > 0 and i < segs:
			var wave := sin(_time * 28.0 + float(i) * 2.7) * jitter
			p += perp * wave
		pts.append(p)
	draw_polyline(pts, Color(outer_col.r, outer_col.g, outer_col.b, 0.42), glow_w, true)
	draw_polyline(pts, core_col, core_w, true)


func _draw_row_blasts() -> void:
	for rb in _row_blast_flashes:
		var r := int(rb["row"])
		var a := clampf(float(rb["timer"]) / 0.45, 0.0, 1.0)
		var p0 := grid_to_iso(0.0, float(r) + 0.5, 6.0)
		var p1 := grid_to_iso(6.0, float(r) + 0.5, 6.0)
		draw_line(p0, p1, Color(1.0, 0.42, 0.12, a * 0.72), 28.0 * a, true)
		draw_line(p0, p1, Color(1.0, 0.92, 0.65, a * 0.95), 10.0 * a, true)


func _draw_entities_depth_sorted() -> void:
	# Combine Towers and Enemies into one isometric depth-sorted render list (painter's algorithm by fx+fy)
	var items: Array[Dictionary] = []
	for tid in sim.towers.keys():
		var t: Dictionary = sim.towers[tid]
		var c := Board6x6.from_idx(int(t["cell_idx"]))
		items.append({ "kind": "TOWER", "depth": float(c.x + c.y) + 0.5, "data": t })
	for e in sim.enemies:
		if bool(e["alive"]):
			items.append({ "kind": "ENEMY", "depth": float(e["fx"]) + float(e["fy"]) - 0.15, "data": e })

	items.sort_custom(func(a, b): return float(a["depth"]) < float(b["depth"]))
	for it in items:
		if String(it["kind"]) == "TOWER":
			_draw_tower(it["data"])
		else:
			_draw_enemy(it["data"])


func _draw_tower(t: Dictionary) -> void:
	var tid := int(t["id"])
	var c_idx := int(t["cell_idx"])
	var pos := cell_center_iso(c_idx, true)
	var tag := String(t["tag"])
	var col := Color(String(t["color"]))
	var level := int(t["level"])
	var is_oc := float(t["overclock_timer"]) > 0.0

	# Drop-slam & fire recoil animations
	var drop := float(_tower_drop_anims.get(tid, 0.0))
	var recoil := float(_tower_recoil_anims.get(tid, 0.0))
	pos.y -= drop * drop * 28.0
	var sx := 1.0 + recoil * 0.14 + (1.0 - drop) * 0.0
	var sy := 1.0 - recoil * 0.12

	# Range ring when hovered!
	if hover_cell == c_idx:
		var tdef: Dictionary = sim.tower_defs[String(t["def_id"])]
		var rng_t := float(tdef["range"]) + (0.25 if level >= 3 else 0.0)
		var rx := rng_t * TILE_W * 0.65
		var ry := rng_t * TILE_H * 0.65
		var rpts := PackedVector2Array()
		for k in range(37):
			var a := float(k) / 36.0 * TAU
			rpts.append(pos + Vector2(cos(a) * rx, sin(a) * ry))
		draw_polyline(rpts, Color(col.r, col.g, col.b, 0.52), 1.8, true)

	# Overclock blazing aura ring underneath tower!
	if is_oc:
		var p := 0.85 + 0.15 * sin(_time * 14.0)
		var aura := PackedVector2Array()
		for k in range(25):
			var a := float(k) / 24.0 * TAU
			aura.append(pos + Vector2(cos(a) * 28.0 * p, sin(a) * 14.0 * p))
		draw_colored_polygon(aura, Color(1.0, 0.72, 0.20, 0.28))
		draw_polyline(aura, COL_OC_GOLD, 2.4, true)

	# Obsidian pedestal base + Level rings (Lv2 brass ring, Lv3 blazing crown rim)
	var ped := PackedVector2Array([
		pos + Vector2(0, -10), pos + Vector2(20, 0), pos + Vector2(0, 10), pos + Vector2(-20, 0)
	])
	draw_colored_polygon(ped, Color("#151B25"))
	var rim_col := COL_OC_GOLD if is_oc else (COL_BRASS if level >= 2 else col.darkened(0.25))
	draw_polyline(PackedVector2Array([ped[0], ped[1], ped[2], ped[3], ped[0]]), rim_col, 2.0 if level >= 2 else 1.4, true)

	# Distinct Sculpted Geometric Tower Silhouettes!
	var body_col := col.lerp(COL_OC_GOLD, 0.45) if is_oc else col
	match tag:
		"PYRO":
			# Ember Ballista — angular crimson-amber siege bow + glowing lance
			var frame := PackedVector2Array([
				pos + Vector2(-14 * sx, -6 * sy),
				pos + Vector2(0, -32 * sy),
				pos + Vector2(14 * sx, -6 * sy),
				pos + Vector2(0, -14 * sy),
			])
			draw_colored_polygon(frame, body_col)
			draw_polyline(PackedVector2Array([frame[0], frame[1], frame[2], frame[3], frame[0]]), Color("#FFE0B2"), 1.6, true)
			# Bow arms
			draw_line(pos + Vector2(-18 * sx, -18 * sy), pos + Vector2(18 * sx, -18 * sy), Color("#382A26"), 3.2, true)
			draw_circle(pos + Vector2(0, -30 * sy), 4.5 + (1.5 if is_oc else 0.0), Color("#FFF0B8"))
		"VOLT":
			# Arc Pylon — twin obsidian tesla spires + glowing cyan plasma orb
			draw_colored_polygon(PackedVector2Array([
				pos + Vector2(-9 * sx, -3), pos + Vector2(-4 * sx, -34 * sy), pos + Vector2(4 * sx, -34 * sy), pos + Vector2(9 * sx, -3)
			]), Color("#1F2A3A"))
			draw_line(pos + Vector2(-11 * sx, -13), pos + Vector2(11 * sx, -13), body_col, 2.5)
			draw_line(pos + Vector2(-8 * sx, -22), pos + Vector2(8 * sx, -22), body_col, 2.5)
			var orb_p := pos + Vector2(0, -35 * sy + sin(_time * 8.0) * 1.8)
			draw_circle(orb_p, 8.0, Color(body_col.r, body_col.g, body_col.b, 0.35))
			draw_circle(orb_p, 5.2, body_col.lightened(0.35))
		"CRYO":
			# Frost Spire — tall faceted hexagonal crystal + orbiting frost diamonds
			var hex := PackedVector2Array([
				pos + Vector2(0, -38 * sy),
				pos + Vector2(12 * sx, -24 * sy),
				pos + Vector2(10 * sx, -7),
				pos + Vector2(0, -2),
				pos + Vector2(-10 * sx, -7),
				pos + Vector2(-12 * sx, -24 * sy),
			])
			draw_colored_polygon(hex, body_col.darkened(0.15))
			draw_colored_polygon(PackedVector2Array([hex[0], hex[1], hex[2], pos + Vector2(0, -18 * sy)]), body_col.lightened(0.28))
			draw_polyline(PackedVector2Array([hex[0], hex[1], hex[2], hex[3], hex[4], hex[5], hex[0]]), Color("#E3F4FF"), 1.5, true)
			var ox := cos(_time * 3.5) * 15.0
			var oy := sin(_time * 3.5) * 6.0 - 20.0
			draw_circle(pos + Vector2(ox, oy), 2.8, Color("#E3F4FF"))
		_:
			# KINETIC Stone Trebuchet — heavy brass-timber counterweight tower
			draw_colored_polygon(PackedVector2Array([
				pos + Vector2(-13 * sx, -2), pos + Vector2(-9 * sx, -26 * sy), pos + Vector2(9 * sx, -26 * sy), pos + Vector2(13 * sx, -2)
			]), Color("#363129"))
			draw_rect(Rect2(pos + Vector2(-11 * sx, -27 * sy), Vector2(22 * sx, 6)), body_col)
			# Throwing arm + glowing boulder
			var arm_tip := pos + Vector2(11 * sx, -37 * sy + recoil * 8.0)
			draw_line(pos + Vector2(-10 * sx, -18 * sy), arm_tip, body_col.lightened(0.2), 3.2, true)
			draw_circle(arm_tip, 5.5, Color("#FFE89E"))

	# Level pips (1..3 golden stars/dots above tower)
	for lv_i in range(level):
		var px := pos.x + (float(lv_i) - float(level - 1) * 0.5) * 8.5
		draw_circle(Vector2(px, pos.y - 45.0), 3.0, COL_OC_GOLD if is_oc else COL_AMBER)

	# Overclock multiplier badge
	if is_oc and _font != null:
		var m_txt := "x%.1f" % float(t["overclock_mult"])
		draw_string(_font, pos + Vector2(-14.0, -52.0), m_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, COL_OC_GOLD)


func _draw_enemy(e: Dictionary) -> void:
	var pos := grid_to_iso(float(e["fx"]), float(e["fy"]), 2.0)
	var bob := absf(sin(float(e["bob_phase"]))) * 4.5
	var body_pos := pos + Vector2(0.0, -10.0 - bob)
	var r := float(e["radius"])
	var col := Color(String(e["color"]))
	var is_boss := bool(e["is_boss"])
	var flashed := float(e["hit_flash"]) > 0.0

	if flashed:
		col = Color(1.0, 0.96, 0.90)
	elif float(e["slow_timer"]) > 0.0:
		col = col.lerp(Color("#6EC1FF"), 0.45)

	# Grounded contact shadow
	draw_colored_polygon(PackedVector2Array([
		pos + Vector2(0, -r * 0.38), pos + Vector2(r * 0.85, 0), pos + Vector2(0, r * 0.38), pos + Vector2(-r * 0.85, 0)
	]), Color(0.02, 0.03, 0.05, 0.65))

	# Distinct Enemy Silhouettes
	match String(e["shape"]):
		"DIAMOND":
			# Cinder Sprinter
			var d := PackedVector2Array([
				body_pos + Vector2(0, -r * 1.15), body_pos + Vector2(r * 1.1, 0),
				body_pos + Vector2(0, r * 0.9), body_pos + Vector2(-r * 1.1, 0)
			])
			draw_colored_polygon(d, col)
			draw_polyline(PackedVector2Array([d[0], d[1], d[2], d[3], d[0]]), Color("#FFE0B2"), 1.6, true)
		"HEX":
			# Ironclad Golem (heavy metallic rim!)
			var h := PackedVector2Array()
			for k in range(6):
				var a := float(k) / 6.0 * TAU - PI * 0.5
				h.append(body_pos + Vector2(cos(a) * r, sin(a) * r * 0.95))
			draw_colored_polygon(h, col)
			var h_loop := h.duplicate()
			h_loop.append(h[0])
			draw_polyline(h_loop, Color("#DCE5F2"), 2.6, true)
		"OCTAGON":
			# BOSS: ANCHOR BRUTE
			var o := PackedVector2Array()
			for k in range(8):
				var a := float(k) / 8.0 * TAU + PI / 8.0
				o.append(body_pos + Vector2(cos(a) * r, sin(a) * r))
			draw_colored_polygon(o, col)
			var o_loop := o.duplicate()
			o_loop.append(o[0])
			draw_polyline(o_loop, COL_AMBER, 3.2, true)
			# Boss crown spikes
			draw_colored_polygon(PackedVector2Array([
				body_pos + Vector2(-12, -r * 0.85), body_pos + Vector2(-6, -r * 1.45), body_pos + Vector2(0, -r * 0.95),
				body_pos + Vector2(6, -r * 1.45), body_pos + Vector2(12, -r * 0.85)
			]), COL_AMBER)
		_:
			# Basalt Crawler
			draw_circle(body_pos, r * 0.92, col)
			draw_arc(body_pos, r * 0.92, 0.0, TAU, 20, Color("#FF9EA8"), 1.6, true)

	# Status halos (Burn / Shock)
	if float(e["burn_stacks"]) > 0.5:
		draw_circle(body_pos + Vector2(r * 0.65, -r * 0.55), 3.6, Color("#FF6A1A"))
	if float(e["shock_timer"]) > 0.0:
		draw_circle(body_pos + Vector2(-r * 0.65, -r * 0.55), 3.6, Color("#00F0FF"))

	# Crisp HP Bar above enemy
	var hp_w := 44.0 if is_boss else 26.0
	var hp_h := 6.0 if is_boss else 4.0
	var hp_y := body_pos.y - r - (16.0 if is_boss else 9.0)
	var hp_ratio := clampf(float(e["hp"]) / maxf(1.0, float(e["max_hp"])), 0.0, 1.0)
	draw_rect(Rect2(body_pos.x - hp_w * 0.5 - 1.0, hp_y - 1.0, hp_w + 2.0, hp_h + 2.0), Color(0.04, 0.05, 0.08, 0.9))
	draw_rect(Rect2(body_pos.x - hp_w * 0.5, hp_y, hp_w * hp_ratio, hp_h), COL_AMBER if is_boss else COL_DANGER)

	# Boss 2s Row Slam Telegraph!
	if is_boss and float(e["slam_telegraph"]) > 0.0:
		var t_row := int(e["slam_target_row"])
		var pulse := 0.55 + 0.45 * sin(_time * 18.0)
		var ra := grid_to_iso(0.0, float(t_row) + 0.5, 4.0)
		var rb := grid_to_iso(6.0, float(t_row) + 0.5, 4.0)
		draw_line(ra, rb, Color(0.95, 0.20, 0.25, 0.65 * pulse), 26.0, true)
		if _font != null:
			draw_string(_font, body_pos + Vector2(-58.0, hp_y - 10.0), "ANCHOR SLAM %.1fs!" % float(e["slam_telegraph"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1.0, 0.35, 0.35))


func _draw_projectiles() -> void:
	for p in sim.projectiles:
		var t := clampf(float(p["t"]) / maxf(0.01, float(p.get("dur", 0.18))), 0.0, 1.0)
		var pa := grid_to_iso(float(p["x0"]), float(p["y0"]), 28.0)
		var pb := grid_to_iso(float(p["x1"]), float(p["y1"]), 12.0)
		var col := Color(String(p["color"]))
		var is_oc := bool(p["is_overclock"])
		var tag := String(p["tag"])
		if tag == "VOLT":
			_draw_jagged_arc(pa, pb, col, COL_OC_GOLD if is_oc else Color("#E0FFFF"), 7.0 if is_oc else 4.0, 2.5 if is_oc else 1.6, 5.5)
		else:
			var cur := pa.lerp(pb, t)
			var arc_lift := sin(t * PI) * (24.0 if tag == "KINETIC" else 9.0)
			cur.y -= arc_lift
			var prev := pa.lerp(pb, maxf(0.0, t - 0.25))
			prev.y -= sin(maxf(0.0, t - 0.25) * PI) * (24.0 if tag == "KINETIC" else 9.0)
			draw_line(prev, cur, Color(col.r, col.g, col.b, 0.55), 5.0 if is_oc else 3.0, true)
			draw_circle(cur, 6.2 if is_oc else 4.2, COL_OC_GOLD if is_oc else col.lightened(0.25))


func _draw_shift_and_build_previews() -> void:
	# 1. Live BFS Ghost Path + Overclock Prediction Banner when hovering Shift target!
	if active_card_is_shift_mode and not shift_preview.is_empty():
		var valid := bool(shift_preview.get("valid", false))
		if valid:
			var gpath: PackedInt32Array = shift_preview.get("path", PackedInt32Array())
			if gpath.size() >= 2:
				var gpts := PackedVector2Array()
				for ci in gpath:
					gpts.append(grid_to_iso(float(Board6x6.from_idx(int(ci)).x) + 0.5, float(Board6x6.from_idx(int(ci)).y) + 0.5, 4.0))
				draw_polyline(gpts, Color(0.18, 0.90, 0.84, 0.35), 11.0, true)
				draw_polyline(gpts, COL_TEAL, 3.2, true)
				# Animated scrolling teal arrows along ghost path
				for i in range(gpts.size() - 1):
					var f := fposmod(_time * 2.4 + float(i) * 0.22, 1.0)
					var p := gpts[i].lerp(gpts[i + 1], f)
					var d := (gpts[i + 1] - gpts[i]).normalized()
					var perp := Vector2(-d.y, d.x)
					draw_colored_polygon(PackedVector2Array([p + d * 7.0, p - d * 4.0 + perp * 5.0, p - d * 4.0 - perp * 5.0]), COL_OC_GOLD)

			# Overclock READY highlight rings + callout banner!
			if bool(shift_preview.get("will_overclock", false)):
				var oc_cells: PackedInt32Array = shift_preview.get("overclock_cells", PackedInt32Array())
				var center_sum := Vector2.ZERO
				for ci in oc_cells:
					var cp := grid_to_iso(float(Board6x6.from_idx(int(ci)).x) + 0.5, float(Board6x6.from_idx(int(ci)).y) + 0.5, FOUNDATION_LIFT + 6.0)
					center_sum += cp
					var ring := PackedVector2Array()
					for k in range(21):
						var a := float(k) / 20.0 * TAU
						ring.append(cp + Vector2(cos(a) * 34.0, sin(a) * 17.0))
					draw_polyline(ring, COL_OC_GOLD, 3.0, true)
				if oc_cells.size() > 0:
					_draw_callout_pill(Vector2(640.0, 88.0), "OVERCLOCK x%.1f READY! (+45%% ARMOR SHRED)" % float(shift_preview.get("overclock_mult", 3.0)), COL_AMBER, Color("#12161E"))
			else:
				var extra_e := int(shift_preview.get("extra_energy", 0))
				var tag_txt := "SHIFT VALID (+%dE HEATED)" % extra_e if extra_e > 0 else "SHIFT VALID — NEW PATH"
				_draw_callout_pill(Vector2(640.0, 96.0), tag_txt, COL_TEAL, Color("#0D151B"))
		else:
			var reason := String(shift_preview.get("reason", "BLOCKED"))
			var readable := "X PATH BLOCKED!" if reason == "PATH_BLOCKED" else (
				"X ENEMY TRAPPED!" if reason == "ENEMY_TRAPPED" else (
				"X ROW LOCKED!" if reason == "ROW_LOCKED" else "X " + reason))
			_draw_callout_pill(Vector2(640.0, 96.0), readable, COL_DANGER, Color("#FFFFFF"))

	# 2. Build / Merge Hover Preview Pill
	elif active_card_dragging and hover_cell != -1:
		var cp := cell_center_iso(hover_cell, true) + Vector2(0.0, -44.0)
		if build_preview_ok:
			if build_preview_merge:
				_draw_callout_pill(cp, "++ MERGE UPGRADE!", COL_AMBER, Color("#12161E"))
			else:
				var nm := String(active_card_def.get("name", "BUILD"))
				_draw_callout_pill(cp, "+ %s" % nm.to_upper(), COL_AMBER, Color("#12161E"))
		elif build_preview_reason != "":
			_draw_callout_pill(cp, "X %s" % build_preview_reason, COL_DANGER, Color("#FFFFFF"))


func _draw_callout_pill(center: Vector2, text: String, bg_col: Color, txt_col: Color) -> void:
	if _font == null:
		return
	var fsize := 14
	var sz := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize)
	var rect := Rect2(center.x - sz.x * 0.5 - 14.0, center.y - 14.0, sz.x + 28.0, 28.0)
	draw_rect(Rect2(rect.position - Vector2(2, 2), rect.size + Vector2(4, 4)), Color(0.05, 0.07, 0.10, 0.92))
	draw_rect(rect, bg_col)
	draw_string(_font, Vector2(center.x - sz.x * 0.5, center.y + 5.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, txt_col)


func _draw_rail_and_pivot_handles() -> void:
	var sv := String(active_card_def.get("shift_vector", ""))
	var shift_card_active := active_card_dragging and sv != ""
	var is_pivot_card := active_card_dragging and (sv == "PIVOT_2X2" or sv == "ANY")
	var is_row_card := active_card_dragging and (sv == "ROW_SLIDE" or sv == "ANY")

	# 1. Left & Right Rail Handles (rows 0, 1, 3, 4, 5)
	for r: int in [0, 1, 3, 4, 5]:
		var row_heat := sim.board.row_heat[r]
		var locked := false
		for x in range(Board6x6.SIZE):
			if sim.board.temp_lock_timers[Board6x6.to_idx(x, r)] > 0.0:
				locked = true
				break

		for d: int in [-1, 1]:
			var hp := get_rail_handle_pos(r, d)
			var is_hov: bool = (hover_rail_row == r and hover_rail_dir == d)
			var is_tut: bool = (tutorial_highlight_rail_row == r and tutorial_highlight_rail_dir == d)
			var pulse := 1.0 + (0.14 * sin(_time * 8.0) if (is_hov or is_tut or is_row_card) else 0.0)
			var rad := (19.0 if (is_hov or is_tut) else (16.5 if is_row_card else 13.5)) * pulse

			var fill := Color("#16232B")
			var border := Color("#2D4A54")
			if locked:
				fill = Color("#3A151B")
				border = COL_DANGER
			elif is_hov:
				fill = COL_TEAL if (shift_preview.is_empty() or bool(shift_preview.get("valid", true))) else COL_DANGER
				border = COL_OC_GOLD
			elif is_tut:
				fill = Color("#1A484B")
				border = COL_TEAL
			elif is_row_card:
				fill = Color("#18373E")
				border = COL_TEAL
			elif row_heat >= 2:
				border = COL_DANGER
			elif row_heat == 1:
				border = COL_AMBER

			# Hexagonal tactile grip handle button
			var poly := PackedVector2Array()
			for k in range(6):
				var a := float(k) / 6.0 * TAU
				poly.append(hp + Vector2(cos(a) * rad, sin(a) * rad))
			draw_colored_polygon(poly, fill)
			var loop := poly.duplicate()
			loop.append(poly[0])
			draw_polyline(loop, border, 2.2 if (is_hov or is_tut or shift_card_active) else 1.4, true)

			# Crisp elongated directional arrow (stem + arrowhead) aligned with isometric row axis!
			var row_axis := (grid_to_iso(1.0, 0.0, 0.0) - grid_to_iso(0.0, 0.0, 0.0)).normalized() * float(d)
			var perp := Vector2(-row_axis.y, row_axis.x)
			var arrow_col := Color("#0E1117") if is_hov else (COL_DANGER if locked else COL_TEAL)
			draw_line(hp - row_axis * 8.0, hp + row_axis * 3.0, arrow_col, 2.8, true)
			draw_colored_polygon(PackedVector2Array([
				hp + row_axis * 9.5,
				hp + row_axis * 0.5 + perp * 5.2,
				hp + row_axis * 0.5 - perp * 5.2,
			]), arrow_col)

			# Small heat flame dot if row is heated
			if row_heat > 0:
				draw_circle(hp + Vector2(0.0, -rad - 3.0), 3.6, COL_AMBER if row_heat == 1 else COL_DANGER)

	# 2. Pivot 2x2 Dial Handles (shown brightly when dragging a PIVOT_2X2 card)
	if is_pivot_card:
		for pv in PIVOT_COORDS:
			var pp := get_pivot_handle_pos(pv.x, pv.y)
			var is_hov := (hover_pivot == pv)
			var rad := 16.0 if is_hov else 12.0
			draw_circle(pp, rad, COL_TEAL if is_hov else Color(0.10, 0.30, 0.34, 0.90))
			draw_arc(pp, rad, 0.0, TAU, 20, COL_OC_GOLD if is_hov else COL_TEAL, 2.2, true)
			if _font != null:
				draw_string(_font, pp + Vector2(-8.0, 4.5), "2x2", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#0E1117") if is_hov else COL_OC_GOLD)


func _draw_tutorial_indicators() -> void:
	var pulse := 0.5 + 0.5 * sin(_time * 7.5)
	if tutorial_highlight_cell != -1:
		var cp := cell_center_iso(tutorial_highlight_cell, true)
		var ring := PackedVector2Array([
			cp + Vector2(0, -TILE_H * 0.52), cp + Vector2(TILE_W * 0.52, 0),
			cp + Vector2(0, TILE_H * 0.52), cp + Vector2(-TILE_W * 0.52, 0),
			cp + Vector2(0, -TILE_H * 0.52),
		])
		draw_polyline(ring, COL_AMBER.lerp(COL_OC_GOLD, pulse), 3.4, true)
		_draw_callout_pill(cp + Vector2(0.0, -48.0 - pulse * 5.0), "DROP EMBER BALLISTA HERE", COL_AMBER, Color("#0E1117"))

	if tutorial_highlight_rail_row != -1 and tutorial_highlight_rail_dir != 0:
		var hp := get_rail_handle_pos(tutorial_highlight_rail_row, tutorial_highlight_rail_dir)
		draw_arc(hp, 24.0 + pulse * 6.0, 0.0, TAU, 24, COL_TEAL, 3.0, true)
		_draw_callout_pill(hp + Vector2(-10.0, -38.0 - pulse * 4.0), "SLIDE LEFT FOR OVERCLOCK x3!", COL_TEAL, Color("#0E1117"))
