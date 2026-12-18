class_name BoardDiorama
extends Node2D
## 2.5D Isometric Obsidian-Amber Hand-Painted Diorama for SHIFTWARD v0.2.
## Integrates:
## - Nano Banana 3 painted volcanic citadel backdrop (bg_citadel_arena.png)
## - Sculpted 2.5D isometric basalt slabs with brass foundation inlays & molten heat veins
## - All 10 alpha-verified Nano Banana 3 painted Tower, Enemy, Boss, Core, and Anchor sprites
## - Squash-and-stretch drop-slam & fire recoil tweens + 2-frame hit-flash tinting
## - Passive Conduit luminous tethers & blazing Faultline Overclock x3.0-6.0 plasma arcs
## - Curved Slay-the-Spire-style Bezier targeting arrow from dragged/selected card to Slab or Rail
## - Dynamic responsive board centering across 16:9, 16:10 (Steam Deck), and 21:9 ultrawide!

const TILE_W: float = 104.0
const TILE_H: float = 52.0
const SLAB_DEPTH: float = 20.0
const FOUNDATION_LIFT: float = 8.0

# Obsidian-Amber Art Direction Palette
const COL_PATH_TOP := Color("#191F2A")
const COL_PATH_SIDE_L := Color("#11151E")
const COL_PATH_SIDE_R := Color("#0C0F16")
const COL_PATH_EDGE := Color("#2B3547")
const COL_FOUND_TOP := Color("#28303F")
const COL_FOUND_SIDE_L := Color("#1B212E")
const COL_FOUND_SIDE_R := Color("#141923")
const COL_FOUND_EDGE := Color("#4B5973")
const COL_ANCHOR_TOP := Color("#343E52")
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
var hover_rail_dir: int = 0
var hover_pivot: Vector2i = Vector2i(-1, -1)

var active_card_dragging: bool = false
var active_card_def: Dictionary = {}
var active_card_is_shift_mode: bool = false
var active_card_origin: Vector2 = Vector2(640.0, 580.0)
var active_pointer_pos: Vector2 = Vector2(640.0, 320.0)
var shift_preview: Dictionary = {}
var build_preview_ok: bool = false
var build_preview_merge: bool = false
var build_preview_reason: String = ""

# Tutorial highlight targets
var tutorial_highlight_cell: int = -1
var tutorial_highlight_rail_row: int = -1
var tutorial_highlight_rail_dir: int = 0

# Smooth visual animation states (purely cosmetic, zero SimEngine impact)
var _shift_anim_timer: float = 0.0
var _shift_anim_duration: float = 0.24
var _shift_anim_offsets: Dictionary = {}
var _tower_drop_anims: Dictionary = {}
var _tower_recoil_anims: Dictionary = {}
var _oc_flash_cells: Dictionary = {}
var _row_blast_flashes: Array[Dictionary] = []
var _ambient_embers: Array[Dictionary] = []


func _ready() -> void:
	_font = ThemeDB.fallback_font
	for _i in range(34):
		_ambient_embers.append({
			"pos": Vector2(randf_range(160.0, 1120.0), randf_range(60.0, 540.0)),
			"vel": Vector2(randf_range(-9.0, 9.0), randf_range(-20.0, -7.0)),
			"sz": randf_range(1.3, 2.9),
			"phase": randf() * TAU,
		})


func get_board_origin() -> Vector2:
	var vp := get_viewport_rect().size
	if vp.x <= 1.0 or vp.y <= 1.0:
		return Vector2(640.0, 148.0)
	# Center horizontally; vertically center in the playable strip between Top Bar (52px) and Bottom Dock (192px)
	var play_h := vp.y - 52.0 - 192.0
	var oy := 52.0 + play_h * 0.5 - 134.0
	return Vector2(vp.x * 0.5, maxf(118.0, oy))


func grid_to_iso(fx: float, fy: float, elevation: float = 0.0) -> Vector2:
	var orig := get_board_origin()
	var sx := orig.x + (fx - fy) * (TILE_W * 0.5)
	var sy := orig.y + (fx + fy) * (TILE_H * 0.5) - elevation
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
	if dir < 0:
		return grid_to_iso(-0.46, float(row) + 0.5, 4.0)
	return grid_to_iso(6.46, float(row) + 0.5, 4.0)


func get_pivot_handle_pos(px: int, py: int) -> Vector2:
	return grid_to_iso(float(px) + 1.0, float(py) + 1.0, FOUNDATION_LIFT + 2.0)


func screen_to_hit(local_pos: Vector2) -> Dictionary:
	if sim == null:
		return { "type": "NONE" }

	# 1. Rail Handles (rows 0, 1, 3, 4, 5) — 54px generous tactile hit zone
	var best_rail_d := 27.0
	var hit_row := -1
	var hit_dir := 0
	for r: int in [0, 1, 3, 4, 5]:
		for d: int in [-1, 1]:
			var hp := get_rail_handle_pos(r, d)
			var dist := local_pos.distance_to(hp)
			if dist < best_rail_d:
				best_rail_d = dist
				hit_row = r
				hit_dir = d
	if hit_row != -1:
		return { "type": "RAIL", "row": hit_row, "dir": hit_dir }

	# 2. Pivot 2x2 Handles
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

	# 3. 6x6 Isometric Slabs (reverse painter check)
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
		_oc_flash_cells[int(c)] = 1.25


func notify_row_blast(row: int) -> void:
	_row_blast_flashes.append({ "row": row, "timer": 0.48 })


func tick_visuals(dt: float) -> void:
	_time += dt
	if _shift_anim_timer > 0.0:
		_shift_anim_timer = maxf(0.0, _shift_anim_timer - dt)

	for tid in _tower_drop_anims.keys().duplicate():
		_tower_drop_anims[tid] = maxf(0.0, float(_tower_drop_anims[tid]) - dt * 4.2)
		if float(_tower_drop_anims[tid]) <= 0.0:
			_tower_drop_anims.erase(tid)

	for tid in _tower_recoil_anims.keys().duplicate():
		_tower_recoil_anims[tid] = maxf(0.0, float(_tower_recoil_anims[tid]) - dt * 5.8)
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

	var vp := get_viewport_rect().size
	for emb in _ambient_embers:
		var p: Vector2 = Vector2(emb["pos"]) + Vector2(emb["vel"]) * dt
		if p.y < 52.0:
			p.y = maxf(460.0, vp.y - 180.0)
			p.x = randf_range(180.0, maxf(900.0, vp.x - 180.0))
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
	_draw_targeting_bezier_arrow()
	_draw_tutorial_indicators()


func _draw_arena_backdrop() -> void:
	var vp := get_viewport_rect().size
	var bg_tex := ArtRegistry.get_tex("bg_arena")
	if bg_tex != null:
		# Aspect-fill cover across any viewport size (16:9, 16:10, 21:9) with calm figure-ground dimming!
		var tex_sz := bg_tex.get_size()
		var scale_f := maxf(vp.x / maxf(1.0, tex_sz.x), vp.y / maxf(1.0, tex_sz.y))
		var draw_sz := tex_sz * scale_f
		var draw_pos := (vp - draw_sz) * 0.5
		draw_texture_rect(bg_tex, Rect2(draw_pos, draw_sz), false, Color(0.76, 0.78, 0.84, 1.0))
		# Soft radial focus darkening at far edges so central diorama glows cleanly
		draw_rect(Rect2(Vector2.ZERO, vp), Color(0.04, 0.05, 0.08, 0.24))
	else:
		var center := Vector2(vp.x * 0.5, vp.y * 0.42)
		draw_circle(center, 370.0, Color(0.11, 0.14, 0.20, 0.25))

	# Subtle warm glow halo beneath the floating 6x6 bastion block
	var board_mid := grid_to_iso(3.0, 3.0, 0.0)
	draw_circle(board_mid, 290.0, Color(0.05, 0.07, 0.11, 0.36))
	draw_circle(board_mid, 210.0, Color(0.95, 0.52, 0.14, 0.055))

	# Drifting volcanic ember motes
	for emb in _ambient_embers:
		var a := 0.28 + 0.22 * sin(_time * 2.8 + float(emb["phase"]))
		var col := Color(1.0, 0.62, 0.22, a) if sin(float(emb["phase"])) > -0.3 else Color(0.18, 0.90, 0.84, a * 0.75)
		draw_circle(Vector2(emb["pos"]), float(emb["sz"]), col)


func _draw_board_shadow() -> void:
	var p_top := grid_to_iso(0.0, 0.0, -SLAB_DEPTH - 16.0)
	var p_right := grid_to_iso(6.0, 0.0, -SLAB_DEPTH - 16.0)
	var p_bot := grid_to_iso(6.0, 6.0, -SLAB_DEPTH - 16.0)
	var p_left := grid_to_iso(0.0, 6.0, -SLAB_DEPTH - 16.0)
	draw_colored_polygon(PackedVector2Array([p_top, p_right, p_bot, p_left]), Color(0.02, 0.03, 0.05, 0.82))

	# Metallic brass/teal mechanical guide rail tracks along slidable rows
	for r: int in [0, 1, 3, 4, 5]:
		var ra := grid_to_iso(-0.32, float(r) + 0.5, -5.0)
		var rb := grid_to_iso(6.32, float(r) + 0.5, -5.0)
		var is_hl: bool = (hover_rail_row == r) or (tutorial_highlight_rail_row == r)
		var rcol := Color(0.18, 0.90, 0.84, 0.78) if is_hl else Color(0.55, 0.44, 0.22, 0.36)
		draw_line(ra, rb, rcol, 3.6 if is_hl else 2.0, true)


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

	var offset := Vector2.ZERO
	if _shift_anim_timer > 0.0 and _shift_anim_offsets.has(idx):
		var t := clampf(_shift_anim_timer / _shift_anim_duration, 0.0, 1.0)
		offset += Vector2(_shift_anim_offsets[idx]) * (t * t * (3.0 - 2.0 * t))
	if in_shift_preview and bool(shift_preview.get("valid", false)):
		if hover_rail_row == y and hover_rail_dir != 0:
			var dir_vec := (grid_to_iso(1.0, 0.0, 0.0) - grid_to_iso(0.0, 0.0, 0.0)).normalized()
			offset += dir_vec * float(hover_rail_dir) * (8.5 + 2.5 * sin(_time * 8.0))
		elif hover_pivot.x != -1:
			offset += Vector2(0.0, -5.5 - 2.0 * sin(_time * 8.0))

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
		top_col = Color("#31171F")
		edge_col = COL_DANGER
	elif is_goal:
		top_col = Color("#2F2516")
		edge_col = COL_AMBER

	var row_heat := sim.board.row_heat[y]
	var col_heat := sim.board.col_heat[x]
	var heat := maxi(row_heat, col_heat)
	if heat == 1:
		top_col = top_col.lerp(Color("#723816"), 0.38)
		edge_col = edge_col.lerp(COL_AMBER, 0.65)
	elif heat >= 2:
		var pulse := 0.5 + 0.5 * sin(_time * 6.0)
		top_col = top_col.lerp(Color("#941E1E"), 0.48 + 0.16 * pulse)
		edge_col = COL_DANGER

	var is_temp_locked := sim.board.temp_lock_timers[idx] > 0.0
	if is_temp_locked:
		top_col = top_col.lerp(Color("#5E141C"), 0.58)
		edge_col = COL_DANGER

	if in_shift_preview:
		var ok := bool(shift_preview.get("valid", false))
		var hl_col := COL_TEAL if ok else COL_DANGER
		top_col = top_col.lerp(hl_col, 0.28)
		edge_col = hl_col

	if hover_cell == idx and not active_card_is_shift_mode:
		if active_card_dragging:
			var bcol := COL_AMBER if build_preview_ok else COL_DANGER
			top_col = top_col.lerp(bcol, 0.34)
			edge_col = bcol
		else:
			top_col = top_col.lightened(0.11)
			edge_col = edge_col.lightened(0.28)

	if _oc_flash_cells.has(idx):
		var f := clampf(float(_oc_flash_cells[idx]), 0.0, 1.0)
		top_col = top_col.lerp(COL_OC_GOLD, f * 0.58)
		edge_col = COL_OC_GOLD

	# 2.5D Bevel Extrusion Sides with subtle brass seam accents on Foundations
	var d_vec := Vector2(0.0, depth)
	draw_colored_polygon(PackedVector2Array([pt_w, pt_s, pt_s + d_vec, pt_w + d_vec]), side_l)
	draw_colored_polygon(PackedVector2Array([pt_s, pt_e, pt_e + d_vec, pt_s + d_vec]), side_r)
	if is_raised:
		# Subtle horizontal brass trim band halfway down raised foundation slabs
		var mid_d := Vector2(0.0, 6.0)
		draw_line(pt_w + mid_d, pt_s + mid_d, Color(0.78, 0.61, 0.27, 0.28), 1.3)
		draw_line(pt_s + mid_d, pt_e + mid_d, Color(0.58, 0.44, 0.18, 0.22), 1.3)
	draw_line(pt_s, pt_s + d_vec, Color(0.05, 0.07, 0.10, 0.85), 1.2)

	# Top Beveled Diamond Face
	draw_colored_polygon(PackedVector2Array([pt_n, pt_e, pt_s, pt_w]), top_col)
	draw_line(pt_w, pt_n, edge_col.lightened(0.22), 1.5, true)
	draw_line(pt_n, pt_e, edge_col, 1.3, true)
	draw_line(pt_e, pt_s, edge_col.darkened(0.18), 1.1, true)
	draw_line(pt_s, pt_w, edge_col.darkened(0.12), 1.1, true)

	# Carved Brass Socket Inlay on empty Foundation Slabs (instant "BUILD HERE" affordance!)
	if kind == Board6x6.SlabKind.FOUNDATION and sim.board.tower_ids[idx] == -1:
		var inner_pts := PackedVector2Array([
			c + Vector2(0.0, -hh * 0.46),
			c + Vector2(hw * 0.46, 0.0),
			c + Vector2(0.0, hh * 0.46),
			c + Vector2(-hw * 0.46, 0.0),
			c + Vector2(0.0, -hh * 0.46),
		])
		draw_polyline(inner_pts, Color(0.83, 0.64, 0.27, 0.34), 1.4, true)
		draw_circle(c, 2.4, Color(0.83, 0.64, 0.27, 0.38))

	# Molten Ember Veins on Heated / Overheated axes
	if heat >= 1:
		var vein_col := COL_AMBER if heat == 1 else Color(1.0, 0.35, 0.18, 0.94)
		draw_line(c + Vector2(-hw * 0.46, -hh * 0.1), c + Vector2(0.0, hh * 0.16), vein_col, 2.0)
		draw_line(c + Vector2(0.0, hh * 0.16), c + Vector2(hw * 0.42, -hh * 0.18), vein_col, 1.6)

	# Slab Runes
	if rune == Board6x6.SlabRune.OIL:
		var oil_pts := PackedVector2Array()
		for k in range(16):
			var a := float(k) / 16.0 * TAU
			oil_pts.append(c + Vector2(cos(a) * 22.0, sin(a) * 11.0))
		draw_colored_polygon(oil_pts, Color(0.10, 0.07, 0.15, 0.88))
		draw_polyline(oil_pts, Color(0.90, 0.56, 0.22, 0.82), 1.6, true)
	elif rune == Board6x6.SlabRune.HASTE:
		for dy in [-6.0, 2.0]:
			var ch := PackedVector2Array([
				c + Vector2(-12.0, dy + 4.0),
				c + Vector2(0.0, dy - 4.0),
				c + Vector2(12.0, dy + 4.0),
			])
			draw_polyline(ch, Color(1.0, 0.84, 0.28, 0.90), 2.3, true)

	# Spawn Portal drawn directly on floor; Core & Anchor drawn depth-sorted with entities!
	if is_spawn:
		_draw_spawn_portal(c)

	if is_temp_locked:
		draw_line(pt_w.lerp(c, 0.28), pt_e.lerp(c, 0.28), COL_DANGER, 2.8)
		draw_line(pt_n.lerp(c, 0.28), pt_s.lerp(c, 0.28), COL_DANGER, 2.8)


func _draw_spawn_portal(c: Vector2) -> void:
	var pulse := 0.85 + 0.15 * sin(_time * 4.8)
	draw_circle(c, 18.0 * pulse, Color(0.85, 0.15, 0.22, 0.28))
	for ring_r in [25.0 * pulse, 15.0 * pulse]:
		var pts := PackedVector2Array()
		for k in range(20):
			var a := float(k) / 20.0 * TAU + _time * 1.5
			pts.append(c + Vector2(cos(a) * ring_r, sin(a) * ring_r * 0.5))
		pts.append(pts[0])
		draw_polyline(pts, COL_DANGER if ring_r > 18.0 else Color(1.0, 0.65, 0.42, 0.92), 2.2, true)
	draw_circle(c, 7.0 * pulse, Color(0.98, 0.30, 0.32, 0.92))
	if _font != null:
		draw_string(_font, c + Vector2(-21.0, -23.0), "SPAWN", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1.0, 0.72, 0.72, 0.95))


func _draw_live_enemy_path() -> void:
	var path := sim.current_path
	if path.size() < 2:
		return
	var pts := PackedVector2Array()
	for ci in path:
		pts.append(cell_center_iso(int(ci), false) + Vector2(0.0, -2.0))

	draw_polyline(pts, Color(0.92, 0.28, 0.32, 0.22), 9.0, true)
	draw_polyline(pts, Color(1.0, 0.56, 0.34, 0.52), 2.2, true)

	for i in range(pts.size() - 1):
		var a := pts[i]
		var b := pts[i + 1]
		var frac := fposmod(_time * 1.35 + float(i) * 0.27, 1.0)
		var pos := a.lerp(b, frac)
		var dir := (b - a).normalized()
		var perp := Vector2(-dir.y, dir.x)
		var tip := pos + dir * 5.8
		var l := pos - dir * 3.5 + perp * 4.2
		var r := pos - dir * 3.5 - perp * 4.2
		draw_colored_polygon(PackedVector2Array([tip, l, r]), Color(1.0, 0.78, 0.44, 0.82))


func _draw_conduit_and_overclock_links() -> void:
	for link in sim.passive_links:
		var pa := cell_center_iso(int(link["a_cell"]), true) + Vector2(0.0, -18.0)
		var pb := cell_center_iso(int(link["b_cell"]), true) + Vector2(0.0, -18.0)
		var tid_a := int(link["a_tid"])
		var tid_b := int(link["b_tid"])
		var both_oc := sim.towers.has(tid_a) and sim.towers.has(tid_b) \
			and float(sim.towers[tid_a]["overclock_timer"]) > 0.0 \
			and float(sim.towers[tid_b]["overclock_timer"]) > 0.0

		if both_oc:
			_draw_jagged_arc(pa, pb, COL_AMBER, COL_OC_GOLD, 11.0, 3.6, 7.0)
		else:
			draw_line(pa, pb, Color(0.18, 0.90, 0.84, 0.30), 6.5, true)
			draw_line(pa, pb, Color(0.55, 0.98, 0.94, 0.86), 2.2, true)
			var mid := pa.lerp(pb, fposmod(_time * 0.95, 1.0))
			draw_circle(mid, 3.4, COL_OC_GOLD)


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
	draw_polyline(pts, Color(outer_col.r, outer_col.g, outer_col.b, 0.45), glow_w, true)
	draw_polyline(pts, core_col, core_w, true)


func _draw_row_blasts() -> void:
	for rb in _row_blast_flashes:
		var r := int(rb["row"])
		var a := clampf(float(rb["timer"]) / 0.48, 0.0, 1.0)
		var p0 := grid_to_iso(0.0, float(r) + 0.5, 8.0)
		var p1 := grid_to_iso(6.0, float(r) + 0.5, 8.0)
		draw_line(p0, p1, Color(1.0, 0.42, 0.12, a * 0.76), 30.0 * a, true)
		draw_line(p0, p1, Color(1.0, 0.94, 0.68, a * 0.95), 11.0 * a, true)


func _draw_entities_depth_sorted() -> void:
	var items: Array[Dictionary] = []

	# Include Landmarks (Anchor Pillar & Bastion Core Citadel) in exact depth sort!
	items.append({ "kind": "ANCHOR", "depth": float(Board6x6.ANCHOR_CELL.x + Board6x6.ANCHOR_CELL.y) + 0.52 })
	items.append({ "kind": "CORE", "depth": float(Board6x6.GOAL_CELL.x + Board6x6.GOAL_CELL.y) + 0.52 })

	for tid in sim.towers.keys():
		var t: Dictionary = sim.towers[tid]
		var c := Board6x6.from_idx(int(t["cell_idx"]))
		items.append({ "kind": "TOWER", "depth": float(c.x + c.y) + 0.55, "data": t })

	for e in sim.enemies:
		if bool(e["alive"]):
			items.append({ "kind": "ENEMY", "depth": float(e["fx"]) + float(e["fy"]) - 0.12, "data": e })

	items.sort_custom(func(a, b): return float(a["depth"]) < float(b["depth"]))
	for it in items:
		match String(it["kind"]):
			"ANCHOR": _draw_anchor_landmark()
			"CORE": _draw_core_landmark()
			"TOWER": _draw_tower(it["data"])
			"ENEMY": _draw_enemy(it["data"])


func _draw_iso_shadow(pos: Vector2, rx: float, ry: float, alpha: float = 0.58) -> void:
	var pts := PackedVector2Array()
	for k in range(16):
		var a := float(k) / 16.0 * TAU
		pts.append(pos + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, Color(0.02, 0.03, 0.05, alpha))


func _draw_sprite_anchored(tex: Texture2D, anchor_pos: Vector2, draw_w: float, draw_h: float, modulate_col: Color = Color.WHITE, flip_h: bool = false) -> void:
	var sx := -draw_w if flip_h else draw_w
	var x := anchor_pos.x + (draw_w * 0.5 if flip_h else -draw_w * 0.5)
	var y := anchor_pos.y - draw_h
	draw_texture_rect(tex, Rect2(Vector2(x, y), Vector2(sx, draw_h)), false, modulate_col)


func _draw_anchor_landmark() -> void:
	var idx := Board6x6.to_idx(Board6x6.ANCHOR_CELL.x, Board6x6.ANCHOR_CELL.y)
	var pos := cell_center_iso(idx, true) + Vector2(0.0, 8.0)
	_draw_iso_shadow(pos + Vector2(0, -4), 26.0, 13.0, 0.55)
	var tex := ArtRegistry.get_tex("landmark_anchor")
	if tex != null:
		_draw_sprite_anchored(tex, pos + Vector2(0, 6), 66.0, 66.0)
	else:
		draw_circle(pos + Vector2(0, -14), 14.0, COL_BRASS)


func _draw_core_landmark() -> void:
	var idx := Board6x6.to_idx(Board6x6.GOAL_CELL.x, Board6x6.GOAL_CELL.y)
	var pos := cell_center_iso(idx, false) + Vector2(0.0, 6.0)
	var pulse := 0.85 + 0.15 * sin(_time * 3.8)
	var hp_ratio := float(sim.core_hp) / float(SimEngine.MAX_CORE_HP)
	var glow_col := COL_AMBER.lerp(COL_DANGER, 1.0 - hp_ratio)
	var hover_bob := sin(_time * 2.8) * 3.0

	_draw_iso_shadow(pos + Vector2(0, -2), 28.0, 14.0, 0.62)
	draw_circle(pos + Vector2(0, -34.0 + hover_bob), 28.0 * pulse, Color(glow_col.r, glow_col.g, glow_col.b, 0.22))

	var tex := ArtRegistry.get_tex("landmark_core")
	if tex != null:
		_draw_sprite_anchored(tex, pos + Vector2(0, 6.0 + hover_bob * 0.4), 76.0, 76.0, Color.WHITE.lerp(Color(1.0, 0.55, 0.55), (1.0 - hp_ratio) * 0.45))

	if _font != null:
		var lbl := "CORE %d/%d" % [sim.core_hp, SimEngine.MAX_CORE_HP]
		var sz := _font.get_string_size(lbl, HORIZONTAL_ALIGNMENT_CENTER, -1, 12)
		var pill := Rect2(pos.x - sz.x * 0.5 - 6.0, pos.y - 84.0, sz.x + 12.0, 18.0)
		draw_rect(pill, Color(0.05, 0.07, 0.11, 0.86))
		draw_rect(pill, glow_col, false, 1.2)
		draw_string(_font, Vector2(pos.x - sz.x * 0.5, pos.y - 71.0), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, COL_OC_GOLD)


func _draw_tower(t: Dictionary) -> void:
	var tid := int(t["id"])
	var c_idx := int(t["cell_idx"])
	var pos := cell_center_iso(c_idx, true)
	var def_id := String(t["def_id"])
	var col := Color(String(t["color"]))
	var level := int(t["level"])
	var is_oc := float(t["overclock_timer"]) > 0.0

	# Squash & Stretch drop-slam + recoil!
	var drop := float(_tower_drop_anims.get(tid, 0.0))
	var recoil := float(_tower_recoil_anims.get(tid, 0.0))
	var drop_y := drop * drop * 34.0
	var sx := 1.0 + recoil * 0.14 + (0.18 * sin(drop * PI) if drop > 0.0 else 0.0)
	var sy := 1.0 - recoil * 0.12 - (0.14 * sin(drop * PI) if drop > 0.0 else 0.0)

	# Hover Range Ellipse
	if hover_cell == c_idx:
		var tdef: Dictionary = sim.tower_defs[def_id]
		var rng_t := float(tdef["range"]) + (0.25 if level >= 3 else 0.0)
		var rx := rng_t * TILE_W * 0.65
		var ry := rng_t * TILE_H * 0.65
		var rpts := PackedVector2Array()
		for k in range(37):
			var a := float(k) / 36.0 * TAU
			rpts.append(pos + Vector2(cos(a) * rx, sin(a) * ry))
		draw_polyline(rpts, Color(col.r, col.g, col.b, 0.58), 2.0, true)

	# Overclock Blazing Aura Ring underneath painted tower!
	if is_oc:
		var p := 0.86 + 0.14 * sin(_time * 14.0)
		var aura := PackedVector2Array()
		for k in range(25):
			var a := float(k) / 24.0 * TAU
			aura.append(pos + Vector2(cos(a) * 32.0 * p, sin(a) * 16.0 * p))
		draw_colored_polygon(aura, Color(1.0, 0.72, 0.18, 0.34))
		draw_polyline(aura, COL_OC_GOLD, 2.6, true)
	elif level >= 2:
		# Upgrade brass tier ring underneath Lv2/Lv3 towers
		var u_pts := PackedVector2Array()
		for k in range(25):
			var a := float(k) / 24.0 * TAU
			u_pts.append(pos + Vector2(cos(a) * 26.0, sin(a) * 13.0))
		draw_polyline(u_pts, COL_AMBER if level == 3 else COL_BRASS, 2.0 if level == 3 else 1.5, true)

	_draw_iso_shadow(pos + Vector2(0, 4), 25.0, 12.5, 0.60)

	var tex := ArtRegistry.get_tex("tower_" + def_id)
	var base_sz := 74.0 + float(level - 1) * 5.0
	if tex != null:
		var tint := Color(1.24, 1.18, 1.02, 1.0) if is_oc else Color.WHITE
		_draw_sprite_anchored(tex, pos + Vector2(0.0, 12.0 - drop_y), base_sz * sx, base_sz * sy, tint)
	else:
		draw_circle(pos + Vector2(0, -18 - drop_y), 14.0, col)

	# Crisp Level Gems above tower
	for lv_i in range(level):
		var px := pos.x + (float(lv_i) - float(level - 1) * 0.5) * 9.5
		var gp := Vector2(px, pos.y - 62.0 - drop_y)
		draw_circle(gp, 3.8, Color("#0E1117"))
		draw_circle(gp, 2.8, COL_OC_GOLD if is_oc else COL_AMBER)

	if is_oc and _font != null:
		var m_txt := "x%.1f" % float(t["overclock_mult"])
		var sz := _font.get_string_size(m_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, 12)
		draw_rect(Rect2(pos.x - sz.x * 0.5 - 4, pos.y - 82, sz.x + 8, 16), Color(0.08, 0.06, 0.03, 0.90))
		draw_string(_font, Vector2(pos.x - sz.x * 0.5, pos.y - 70), m_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, COL_OC_GOLD)


func _draw_enemy(e: Dictionary) -> void:
	var pos := grid_to_iso(float(e["fx"]), float(e["fy"]), 2.0)
	var bob := absf(sin(float(e["bob_phase"]))) * 4.5
	var is_boss := bool(e["is_boss"])
	var flashed := float(e["hit_flash"]) > 0.0
	var def_id := String(e["def_id"])

	var draw_sz := 84.0 if is_boss else (58.0 if def_id == "golem" else (50.0 if def_id == "crawler" else 48.0))
	_draw_iso_shadow(pos + Vector2(0, 3), draw_sz * 0.34, draw_sz * 0.17, 0.64)

	var tint := Color.WHITE
	if flashed:
		tint = Color(2.2, 2.0, 1.8, 1.0) # Crisp emissive hit flash!
	elif float(e["slow_timer"]) > 0.0:
		tint = Color(0.65, 0.88, 1.25, 1.0) # Frosted chill tint!
	elif float(e["burn_stacks"]) > 0.5:
		tint = Color(1.18, 0.88, 0.78, 1.0)

	var tex := ArtRegistry.get_tex("enemy_" + def_id)
	if tex != null:
		var squash_x := 1.0 + sin(float(e["bob_phase"]) * 2.0) * 0.04
		var squash_y := 1.0 - sin(float(e["bob_phase"]) * 2.0) * 0.04
		_draw_sprite_anchored(tex, pos + Vector2(0.0, 9.0 - bob), draw_sz * squash_x, draw_sz * squash_y, tint)
	else:
		draw_circle(pos + Vector2(0, -14 - bob), float(e["radius"]), Color(String(e["color"])))

	# Status Badges (Burn / Shock / Slow) — color + letter icon for colorblind clarity!
	var hp_w := 54.0 if is_boss else 30.0
	var hp_h := 6.0 if is_boss else 4.5
	var hp_y := pos.y - draw_sz * 0.88 - bob
	var hp_ratio := clampf(float(e["hp"]) / maxf(1.0, float(e["max_hp"])), 0.0, 1.0)
	draw_rect(Rect2(pos.x - hp_w * 0.5 - 1.5, hp_y - 1.5, hp_w + 3.0, hp_h + 3.0), Color(0.04, 0.05, 0.08, 0.92))
	draw_rect(Rect2(pos.x - hp_w * 0.5, hp_y, hp_w * hp_ratio, hp_h), COL_AMBER if is_boss else COL_DANGER)

	# Small crisp status dots beside HP bar
	var sx_dot := pos.x + hp_w * 0.5 + 5.0
	if float(e["burn_stacks"]) > 0.5:
		draw_circle(Vector2(sx_dot, hp_y + 2.0), 3.4, Color("#FF5A1F"))
		sx_dot += 8.0
	if float(e["shock_timer"]) > 0.0:
		draw_circle(Vector2(sx_dot, hp_y + 2.0), 3.4, Color("#00F0FF"))
		sx_dot += 8.0
	if float(e["slow_timer"]) > 0.0:
		draw_circle(Vector2(sx_dot, hp_y + 2.0), 3.4, Color("#6EC1FF"))

	# Boss 2s Row Slam Telegraph!
	if is_boss and float(e["slam_telegraph"]) > 0.0:
		var t_row := int(e["slam_target_row"])
		var pulse := 0.55 + 0.45 * sin(_time * 18.0)
		var ra := grid_to_iso(0.0, float(t_row) + 0.5, 4.0)
		var rb := grid_to_iso(6.0, float(t_row) + 0.5, 4.0)
		draw_line(ra, rb, Color(0.95, 0.20, 0.25, 0.68 * pulse), 28.0, true)
		_draw_callout_pill(Vector2(get_viewport_rect().size.x * 0.5, 86.0), "ANCHOR BRUTE SLAMMING ROW %d (%.1fs)!" % [t_row, float(e["slam_telegraph"])], COL_DANGER, Color.WHITE)


func _draw_projectiles() -> void:
	for p in sim.projectiles:
		var t := clampf(float(p["t"]) / maxf(0.01, float(p.get("dur", 0.18))), 0.0, 1.0)
		var pa := grid_to_iso(float(p["x0"]), float(p["y0"]), 36.0)
		var pb := grid_to_iso(float(p["x1"]), float(p["y1"]), 18.0)
		var col := Color(String(p["color"]))
		var is_oc := bool(p["is_overclock"])
		var tag := String(p["tag"])
		if tag == "VOLT":
			_draw_jagged_arc(pa, pb, col, COL_OC_GOLD if is_oc else Color("#E0FFFF"), 8.0 if is_oc else 4.5, 2.8 if is_oc else 1.8, 6.0)
		else:
			var cur := pa.lerp(pb, t)
			var arc_lift := sin(t * PI) * (28.0 if tag == "KINETIC" else 11.0)
			cur.y -= arc_lift
			var prev := pa.lerp(pb, maxf(0.0, t - 0.26))
			prev.y -= sin(maxf(0.0, t - 0.26) * PI) * (28.0 if tag == "KINETIC" else 11.0)
			draw_line(prev, cur, Color(col.r, col.g, col.b, 0.60), 6.0 if is_oc else 3.4, true)
			draw_circle(cur, 6.8 if is_oc else 4.4, COL_OC_GOLD if is_oc else col.lightened(0.25))


func _draw_shift_and_build_previews() -> void:
	var cx := get_viewport_rect().size.x * 0.5
	if active_card_is_shift_mode and not shift_preview.is_empty():
		var valid := bool(shift_preview.get("valid", false))
		if valid:
			var gpath: PackedInt32Array = shift_preview.get("path", PackedInt32Array())
			if gpath.size() >= 2:
				var gpts := PackedVector2Array()
				for ci in gpath:
					gpts.append(grid_to_iso(float(Board6x6.from_idx(int(ci)).x) + 0.5, float(Board6x6.from_idx(int(ci)).y) + 0.5, 4.0))
				draw_polyline(gpts, Color(0.18, 0.90, 0.84, 0.36), 11.0, true)
				draw_polyline(gpts, COL_TEAL, 3.4, true)
				for i in range(gpts.size() - 1):
					var f := fposmod(_time * 2.4 + float(i) * 0.22, 1.0)
					var p := gpts[i].lerp(gpts[i + 1], f)
					var d := (gpts[i + 1] - gpts[i]).normalized()
					var perp := Vector2(-d.y, d.x)
					draw_colored_polygon(PackedVector2Array([p + d * 7.5, p - d * 4.2 + perp * 5.2, p - d * 4.2 - perp * 5.2]), COL_OC_GOLD)

			if bool(shift_preview.get("will_overclock", false)):
				var oc_cells: PackedInt32Array = shift_preview.get("overclock_cells", PackedInt32Array())
				for ci in oc_cells:
					var cp := grid_to_iso(float(Board6x6.from_idx(int(ci)).x) + 0.5, float(Board6x6.from_idx(int(ci)).y) + 0.5, FOUNDATION_LIFT + 6.0)
					var ring := PackedVector2Array()
					for k in range(25):
						var a := float(k) / 24.0 * TAU
						ring.append(cp + Vector2(cos(a) * 36.0, sin(a) * 18.0))
					draw_polyline(ring, COL_OC_GOLD, 3.2, true)
				_draw_callout_pill(Vector2(cx, 82.0), "OVERCLOCK x%.1f READY! (+45%% ARMOR SHRED)" % float(shift_preview.get("overclock_mult", 3.0)), COL_AMBER, Color("#12161E"))
			else:
				var extra_e := int(shift_preview.get("extra_energy", 0))
				var tag_txt := "SHIFT VALID (+%dE HEATED)" % extra_e if extra_e > 0 else "SHIFT VALID — NEW PATH"
				_draw_callout_pill(Vector2(cx, 82.0), tag_txt, COL_TEAL, Color("#0D151B"))
		else:
			var reason := String(shift_preview.get("reason", "BLOCKED"))
			var readable := "X PATH BLOCKED!" if reason == "PATH_BLOCKED" else (
				"X ENEMY TRAPPED!" if reason == "ENEMY_TRAPPED" else (
				"X ROW LOCKED!" if reason == "ROW_LOCKED" else "X " + reason))
			_draw_callout_pill(Vector2(cx, 82.0), readable, COL_DANGER, Color("#FFFFFF"))

	elif active_card_dragging and hover_cell != -1:
		var cp := cell_center_iso(hover_cell, true)
		if build_preview_ok:
			# Translucent holographic ghost preview of the tower being placed!
			if String(active_card_def.get("category", "")) == "TOWER":
				var tid_key := "tower_" + String(active_card_def.get("build_tower_id", ""))
				var gtex := ArtRegistry.get_tex(tid_key)
				if gtex != null:
					_draw_sprite_anchored(gtex, cp + Vector2(0, 12), 74.0, 74.0, Color(1.0, 0.88, 0.65, 0.58))
			if build_preview_merge:
				_draw_callout_pill(cp + Vector2(0.0, -76.0), "++ MERGE UPGRADE!", COL_AMBER, Color("#12161E"))
			else:
				var nm := String(active_card_def.get("name", "BUILD"))
				_draw_callout_pill(cp + Vector2(0.0, -76.0), "+ %s" % nm.to_upper(), COL_AMBER, Color("#12161E"))
		elif build_preview_reason != "":
			_draw_callout_pill(cp + Vector2(0.0, -48.0), "X %s" % build_preview_reason, COL_DANGER, Color("#FFFFFF"))


func _draw_targeting_bezier_arrow() -> void:
	## Slay-the-Spire style curved targeting arrow connecting selected/dragged card -> target Slab or Rail!
	if not active_card_dragging:
		return
	var p0 := active_card_origin
	var p2 := active_pointer_pos
	if hover_rail_row != -1 and hover_rail_dir != 0:
		p2 = get_rail_handle_pos(hover_rail_row, hover_rail_dir)
	elif hover_pivot.x != -1:
		p2 = get_pivot_handle_pos(hover_pivot.x, hover_pivot.y)
	elif hover_cell != -1:
		p2 = cell_center_iso(hover_cell, true) + Vector2(0, -10)

	if p0.distance_to(p2) < 30.0:
		return

	var col := COL_TEAL if active_card_is_shift_mode else COL_AMBER
	if active_card_is_shift_mode and not shift_preview.is_empty() and not bool(shift_preview.get("valid", true)):
		col = COL_DANGER
	elif not active_card_is_shift_mode and hover_cell != -1 and not build_preview_ok:
		col = COL_DANGER

	var ctrl := Vector2(lerpf(p0.x, p2.x, 0.38), minf(p0.y, p2.y) - 95.0)
	var segs := 18
	var pts := PackedVector2Array()
	for i in range(segs + 1):
		var t := float(i) / float(segs)
		var q := (1.0 - t) * (1.0 - t) * p0 + 2.0 * (1.0 - t) * t * ctrl + t * t * p2
		pts.append(q)

	# Glowing dashed bead segments along the Bezier curve
	draw_polyline(pts, Color(col.r, col.g, col.b, 0.25), 9.0, true)
	for i in range(0, segs - 1, 2):
		draw_line(pts[i], pts[i + 1], col, 3.4, true)
	# Crisp arrowhead at target end
	var dir := (pts[segs] - pts[segs - 2]).normalized()
	var perp := Vector2(-dir.y, dir.x)
	draw_colored_polygon(PackedVector2Array([
		p2,
		p2 - dir * 16.0 + perp * 8.5,
		p2 - dir * 16.0 - perp * 8.5,
	]), COL_OC_GOLD if col == COL_AMBER else col)


func _draw_callout_pill(center: Vector2, text: String, bg_col: Color, txt_col: Color) -> void:
	if _font == null:
		return
	var fsize := 14
	var sz := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize)
	var rect := Rect2(center.x - sz.x * 0.5 - 14.0, center.y - 14.0, sz.x + 28.0, 28.0)
	draw_rect(Rect2(rect.position - Vector2(2, 2), rect.size + Vector2(4, 4)), Color(0.04, 0.06, 0.09, 0.94))
	draw_rect(rect, bg_col)
	draw_rect(rect, Color(1.0, 0.96, 0.85, 0.45), false, 1.2)
	draw_string(_font, Vector2(center.x - sz.x * 0.5, center.y + 5.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, txt_col)


func _draw_rail_and_pivot_handles() -> void:
	var sv := String(active_card_def.get("shift_vector", ""))
	var shift_card_active := active_card_dragging and sv != ""
	var is_pivot_card := active_card_dragging and (sv == "PIVOT_2X2" or sv == "ANY")
	var is_row_card := active_card_dragging and (sv == "ROW_SLIDE" or sv == "ANY")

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
			var rad := (19.5 if (is_hov or is_tut) else (16.5 if is_row_card else 14.0)) * pulse

			var fill := Color("#132028")
			var border := Color("#335562")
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
				fill = Color("#183942")
				border = COL_TEAL
			elif row_heat >= 2:
				border = COL_DANGER
			elif row_heat == 1:
				border = COL_AMBER

			var poly := PackedVector2Array()
			for k in range(6):
				var a := float(k) / 6.0 * TAU
				poly.append(hp + Vector2(cos(a) * rad, sin(a) * rad))
			draw_colored_polygon(poly, fill)
			var loop := poly.duplicate()
			loop.append(poly[0])
			draw_polyline(loop, border, 2.4 if (is_hov or is_tut or shift_card_active) else 1.5, true)

			var row_axis := (grid_to_iso(1.0, 0.0, 0.0) - grid_to_iso(0.0, 0.0, 0.0)).normalized() * float(d)
			var perp := Vector2(-row_axis.y, row_axis.x)
			var arrow_col := Color("#0E1117") if is_hov else (COL_DANGER if locked else COL_TEAL)
			draw_line(hp - row_axis * 8.0, hp + row_axis * 3.0, arrow_col, 2.8, true)
			draw_colored_polygon(PackedVector2Array([
				hp + row_axis * 9.5,
				hp + row_axis * 0.5 + perp * 5.2,
				hp + row_axis * 0.5 - perp * 5.2,
			]), arrow_col)

			if row_heat > 0:
				draw_circle(hp + Vector2(0.0, -rad - 3.5), 3.8, COL_AMBER if row_heat == 1 else COL_DANGER)

	if is_pivot_card:
		for pv in PIVOT_COORDS:
			var pp := get_pivot_handle_pos(pv.x, pv.y)
			var is_hov := (hover_pivot == pv)
			var rad := 16.5 if is_hov else 12.5
			draw_circle(pp, rad, COL_TEAL if is_hov else Color(0.09, 0.28, 0.34, 0.92))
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
		draw_polyline(ring, COL_AMBER.lerp(COL_OC_GOLD, pulse), 3.5, true)
		_draw_callout_pill(cp + Vector2(0.0, -54.0 - pulse * 5.0), "DROP EMBER BALLISTA HERE", COL_AMBER, Color("#0E1117"))

	if tutorial_highlight_rail_row != -1 and tutorial_highlight_rail_dir != 0:
		var hp := get_rail_handle_pos(tutorial_highlight_rail_row, tutorial_highlight_rail_dir)
		draw_arc(hp, 24.0 + pulse * 6.0, 0.0, TAU, 24, COL_TEAL, 3.0, true)
		_draw_callout_pill(hp + Vector2(-10.0, -40.0 - pulse * 4.0), "SLIDE LEFT FOR OVERCLOCK x3!", COL_TEAL, Color("#0E1117"))
