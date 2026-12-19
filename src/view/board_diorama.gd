class_name BoardDiorama
extends Node2D
## SHIFTWARD — Pure-2D Articulated Voxel Sprite-Stacking Highland Diorama (426x240 Logical Pixel Canvas)
## Inspired by @BeyondTheBoxCN (VX-92 Kestrel):
## - Renders inside a 426x240 SubViewport upscaled nearest-neighbor for crisp pixel edges
## - Living clustered wildflower meadow + 5-layer pebbled mountain stream (strict water mask)
## - Unified vector wind field: rolling spring breeze + dynamic slab-shift/Overclock shockwave wind eyes
##   (Kajiya-Kay golden crests & dark-teal undersides on grass; concentric white-cyan ripples on water)
## - Stepped cloud shadows darken meadow, stream, voxel models, and airborne cherry petals in lockstep
## - Articulated pure-2D voxel slice stacks (bases + rotating turrets, enemies, boss, core, anchor,
##   cherry blossom trees, highland pines, and windsocks with quadratic-spring wind bend)
## - Live 2.15x Vertical Slice X-Ray Expansion (toggle via V key or HUD button, plus 1.65x Overclock surge)
## - Strict physical depth sorting (depth = y * cos(E) + z * sin(E), zero artificial bias)
## - Dynamic firelight using V = m / (1 + 0.68 * m) + world-locked 4x4 Bayer dithering

signal slab_shift_settled(is_pivot: bool)

const MeadowShader = preload("res://src/shaders/highland_meadow.gdshader")

const WORLD_W: float = 640.0
const WORLD_H: float = 360.0
const TILE_W: float = 78.0
const TILE_H: float = 31.0
const SLAB_DEPTH: float = 11.0
const FOUNDATION_LIFT: float = 5.0
const VIADUCT_HEIGHT: float = 23.0

# Selectable Isometric Camera Pitch Presets (hotkey C)
const PITCH_MODES: Array[Dictionary] = [
	{ "tile_h": 31.0, "iso_squash": 0.52, "deg": 26 },
	{ "tile_h": 35.0, "iso_squash": 0.57, "deg": 30 },
	{ "tile_h": 39.0, "iso_squash": 0.63, "deg": 34 },
]

# 4 Carved Corner Sanctuary Fire-Braziers (tucked clear of rail handles & southern tile corner!)
const BRAZIER_COORDS: Array[Vector2] = [
	Vector2(-0.22, -0.22),
	Vector2(6.22, -0.22),
	Vector2(-0.22, 6.22),
	Vector2(6.48, 6.48),
]

# Physical Depth Projection Constants (30-deg elevation: depth = y*cos(E) + z*sin(E))
const COS_E: float = 0.8660254
const SIN_E: float = 0.5000000

# Vespera Gothic Obsidian Sanctuary Palette (Strong sunken [PATH] cobble vs raised [HIGH] obsidian pedestal!)
const COL_PATH_TOP := Color("#0F131E")
const COL_PATH_COBBLE := Color("#1B2335")
const COL_PATH_GROOVE := Color("#070910")
const COL_PATH_SIDE_L := Color("#0B0E17")
const COL_PATH_SIDE_R := Color("#06080E")
const COL_PATH_EDGE := Color("#2D374F")
const COL_FOUND_TOP := Color("#232B3E")
const COL_FOUND_SIDE_L := Color("#171E2E")
const COL_FOUND_SIDE_R := Color("#0E121E")
const COL_FOUND_EDGE := Color("#5A6886")
const COL_ANCHOR_TOP := Color("#313B52")
const COL_MOSS_TRIM := Color("#2A2440")
const COL_BRASS := Color("#C89B3C")
const COL_BRASS_ENGRAVED := Color("#9E7A32")
const COL_BRASS_DARK := Color("#5C4622")
const COL_AMBER := Color("#FF9E2C")
const COL_TEAL := Color("#3CE8D4")
const COL_AETHER_RUNE := Color("#9D4EDD")
const COL_DANGER := Color("#D63448")
const COL_OC_GOLD := Color("#FFF2C2")
const MAX_IMPACT_DECALS: int = 24
const IMPACT_DECAL_TTL: float = 3.2
const MUZZLE_FLASH_DURATION: float = 0.09
const SHIFT_ANIM_DURATION: float = 0.26
const SHIFT_PHASE_ANTICIPATION: float = 0.05
const SHIFT_PHASE_GLIDE_END: float = 0.22
const TOWER_DROP_DURATION: float = 0.24
const TOWER_DROP_FALL_END: float = 0.08
const TOWER_DROP_SQUASH_END: float = 0.13
const TOWER_DROP_REBOUND_END: float = 0.19
const MAX_ELEMENT_VFX: int = 36
const MAX_SHATTER_SHARDS: int = 48
const MAX_ENEMY_DEATH_GHOSTS: int = 16
const SAKURA_PROP_COUNT: int = 4
const HIT_FLASH_COL_NORMAL := Color(0.96, 0.76, 0.42)
const HIT_FLASH_COL_REDUCED := Color(0.82, 0.60, 0.28)
const HIT_FLASH_STD_MAX: float = 0.46
const HIT_FLASH_CRIT_MAX: float = 0.58
const HIT_FLASH_DECAY_SEC: float = 0.07
const REDUCED_FLASH_ALPHA_CAP: float = 0.35
const REDUCED_HIT_FLASH_MAX: float = 0.34
const DEATH_GHOST_MAX_ALPHA: float = 0.58
const PARTICLE_MAX_ALPHA: float = 0.62
const MAX_BURSTS_PER_TILE_WINDOW: int = 2
const TILE_BURST_WINDOW_SEC: float = 0.16

# Ultra-crisp 3x5 bitmap glyphs for 426x240 nearest-neighbor pixel canvas badges
const PIXEL_FONT_3X5: Dictionary = {
	"0": ["111", "101", "101", "101", "111"],
	"1": ["010", "110", "010", "010", "111"],
	"2": ["111", "001", "111", "100", "111"],
	"3": ["111", "001", "111", "001", "111"],
	"4": ["101", "101", "111", "001", "001"],
	"5": ["111", "100", "111", "001", "111"],
	"6": ["111", "100", "111", "101", "111"],
	"+": ["000", "010", "111", "010", "000"],
	"C": ["011", "100", "100", "100", "011"],
	"L": ["100", "100", "100", "100", "111"],
	"O": ["111", "101", "101", "101", "111"],
	"K": ["101", "101", "110", "101", "101"],
	"S": ["011", "100", "010", "001", "110"],
	"T": ["111", "010", "010", "010", "010"],
	"M": ["101", "111", "101", "101", "101"],
	"A": ["010", "101", "111", "101", "101"],
	"X": ["101", "101", "010", "101", "101"],
	"I": ["111", "010", "010", "010", "111"],
	"N": ["111", "101", "101", "101", "101"],
	"E": ["111", "100", "110", "100", "111"],
	"R": ["110", "101", "110", "101", "101"],
	"!": ["010", "010", "010", "000", "010"],
}

const PIVOT_COORDS: Array[Vector2i] = [
	Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0), Vector2i(4, 0),
	Vector2i(0, 3), Vector2i(1, 3), Vector2i(2, 3), Vector2i(3, 3), Vector2i(4, 3),
	Vector2i(0, 4), Vector2i(1, 4), Vector2i(2, 4), Vector2i(3, 4), Vector2i(4, 4),
]

# Curated Gothic Sanctuary Perimeter Props (Dusk Cypresses, Highland Pines, Crimson-Gold War Banners)
# Placed cleanly on outer rocky ledges so Nano Banana painted staircases, balustrades & cathedral lanterns shine!
const MEADOW_PROPS: Array[Dictionary] = [
	{ "id": "sakura_nw1", "model": "prop_sakura_tree", "offset": Vector2(-248.0, -78.0), "yaw": 0.25 },
	{ "id": "sakura_sw1", "model": "prop_sakura_tree", "offset": Vector2(-244.0, 92.0), "yaw": 0.85 },
	{ "id": "sakura_ne1", "model": "prop_sakura_tree", "offset": Vector2(218.0, -116.0), "yaw": 2.15 },
	{ "id": "sakura_title_l", "model": "prop_sakura_tree", "offset": Vector2(-302.0, 26.0), "yaw": 1.15 },
	{ "id": "pine_nw", "model": "prop_pine_tree", "offset": Vector2(-194.0, -118.0), "yaw": 0.40 },
	{ "id": "pine_ne", "model": "prop_pine_tree", "offset": Vector2(268.0, -76.0), "yaw": 2.00 },
	{ "id": "pine_sw", "model": "prop_pine_tree", "offset": Vector2(-196.0, 114.0), "yaw": 1.80 },
	{ "id": "windsock_l", "model": "prop_windsock", "offset": Vector2(-276.0, -34.0), "yaw": 0.15, "is_windsock": true },
	{ "id": "windsock_r", "model": "prop_windsock", "offset": Vector2(276.0, -34.0), "yaw": 0.18, "is_windsock": true },
]

var sim: SimEngine
var _time: float = 0.0
var world_w: float = WORLD_W
var world_h: float = WORLD_H

# 2.15x Vertical Slice X-Ray Expansion Toggle (V key / HUD button)
var xray_slices_enabled: bool = false
var title_showcase_mode: bool = false
var selected_tower_id: int = -1
var reduce_flashing: bool = false
var reduce_camera_motion: bool = false
var flash_gate: Callable = Callable()
var _xray_stretch: float = 1.0

# Interactive Isometric Camera Pitch & 2.5D Parallax State
var camera_pitch_mode: int = 1
var _cur_tile_h: float = 35.0
var _cur_iso_squash: float = 0.57
var _camera_parallax: Vector2 = Vector2.ZERO

# Interaction / Preview state driven by MainGame (all in logical pixel coords, default 640x360!)
var hover_cell: int = -1
var hover_rail_row: int = -1
var hover_rail_dir: int = 0
var hover_pivot: Vector2i = Vector2i(-1, -1)

var active_card_dragging: bool = false
var active_card_def: Dictionary = {}
var active_card_is_shift_mode: bool = false
var shift_preview: Dictionary = {}
var build_preview_ok: bool = false
var build_preview_merge: bool = false
var build_preview_reason: String = ""

# Tutorial highlight targets
var tutorial_highlight_cell: int = -1
var tutorial_highlight_rail_row: int = -1
var tutorial_highlight_rail_dir: int = 0

# Smooth visual animation states
var _shift_anim_timer: float = 0.0
var _shift_anim_duration: float = SHIFT_ANIM_DURATION
var _shift_anim_elapsed: float = 0.0
var _shift_anim_active: bool = false
var _shift_anim_is_pivot: bool = false
var _shift_anim_settle_emitted: bool = false
var _shift_anim_offsets: Dictionary = {}
var _shift_enemy_cells: Dictionary = {}
var _tower_drop_anims: Dictionary = {}
var _tower_recoil_anims: Dictionary = {}
var _tower_muzzle_flashes: Dictionary = {}
var _tower_aim_yaws: Dictionary = {}
var _enemy_yaws: Dictionary = {}
var _enemy_hit_pops: Dictionary = {}
var _enemy_hit_flashes: Dictionary = {} # enemy_id -> { timer, max_dur, intensity, color }
var _enemy_death_ghosts: Array[Dictionary] = []
var _tile_burst_counts: Dictionary = {} # bucket_key -> { count, timer }
var _oc_flash_cells: Dictionary = {}
var _row_blast_flashes: Array[Dictionary] = []
var _last_hover_cell: int = -1
var _hover_cell_alpha: float = 0.0
var _sakura_prop_indices: Array[int] = []

# Boss Row-Lock Slam World-Space Telegraph State
var _boss_telegraph_row: int = -1
var _boss_telegraph_timer: float = 0.0
var _boss_telegraph_max: float = 2.0

# Pooled Elemental Ground Impact Decals (capped at MAX_IMPACT_DECALS)
var _impact_decals: Array[Dictionary] = []
var _card_slam_sigils: Array[Dictionary] = [] # { pos, color, age, life, max_r }
var _phase_blink_trails: Array[Dictionary] = [] # { from_p, to_p, age, life }

# Cached Nano Banana 3 HD-2D Textures (loaded once in _ready for zero per-frame lookup cost!)
var _tex_slab_path: Texture2D = null
var _tex_slab_high: Texture2D = null
var _tex_slab_anchor: Texture2D = null
var _tex_slab_spawn: Texture2D = null
var _tex_slab_core: Texture2D = null
var _tex_brazier: Texture2D = null
var _tex_sentinel: Texture2D = null
var _tex_oc_sigil: Texture2D = null
var _tex_scorch: Texture2D = null
var _tex_elem_vfx: Dictionary = {}
var _last_sim_ref: SimEngine = null
var _last_phase: int = -1
var _current_wave_mood: float = 0.0

# Live Unified Vector Wind Field Shockwave Eyes + Bayer Firelight Sources
var _wind_eyes: Array[Dictionary] = []     # {pos, radius, max_radius, strength, age, life}
var _fire_lights: Array[Dictionary] = []   # {pos, radius, intensity, age, life}

# Physical 3D-space Pixel VFX (Strictly sorted by depth = y*cos(E) + z*sin(E), zero bias!)
var _petals: Array[Dictionary] = []        # Airborne cherry blossom petals (cloud-shadow reactive!)
var _phys_particles: Array[Dictionary] = [] # Dust puffs, basalt debris, grass clippings, pyro sparks!
var _water_rings: Array[Dictionary] = []   # Extra crisp expanding pixel shockwaves
var _element_vfx: Array[Dictionary] = []   # Pooled 6-element attack VFX signatures (capped MAX_ELEMENT_VFX)
var _shatter_shards: Array[Dictionary] = [] # Pooled 2.5D enemy death voxel shards (capped MAX_SHATTER_SHARDS)
var _vfx_seed_seq: int = 1

# Scene Child Layers inside 426x240 SubViewport
var _meadow_node: _MeadowQuadNode
var _meadow_mat: ShaderMaterial
var _voxel_layer: Node2D
var _vfx_bucket_nodes: Dictionary = {} # quantized depth_bucket -> _PhysicalVfxBucket
var _overlay_draw_node: _BoardOverlayDraw

# Persistent Pool of Articulated VoxelStackNodes keyed by string ID
var _voxel_nodes: Dictionary = {}


# Inner UV-mapped Node2D quad for the Highland Meadow & Stream shader (zero Control overhead!)
# Draws with generous overscan so zoomed-out views (Title 0.86x / Gameplay 0.85x) bleed seamlessly edge-to-edge!
class _MeadowQuadNode extends Node2D:
	var world_size: Vector2 = Vector2(WORLD_W, WORLD_H)

	func _draw() -> void:
		var pad := 128.0
		var x0 := -pad
		var y0 := -pad
		var x1 := world_size.x + pad
		var y1 := world_size.y + pad
		var pts := PackedVector2Array([
			Vector2(x0, y0),
			Vector2(x1, y0),
			Vector2(x1, y1),
			Vector2(x0, y1),
		])
		var inv_w := 1.0 / maxf(1.0, world_size.x)
		var inv_h := 1.0 / maxf(1.0, world_size.y)
		var uvs := PackedVector2Array([
			Vector2(x0 * inv_w, y0 * inv_h),
			Vector2(x1 * inv_w, y0 * inv_h),
			Vector2(x1 * inv_w, y1 * inv_h),
			Vector2(x0 * inv_w, y1 * inv_h),
		])
		draw_polygon(pts, PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE]), uvs, VoxelStackNode.get_white_tex())


# Inner lightweight draw proxy for physical-depth-sorted particles & petals (Pitfall #1!)
class _PhysicalVfxBucket extends Node2D:
	var items: Array[Dictionary] = []
	var had_items: bool = false

	func _draw() -> void:
		for it in items:
			var p: Vector2 = it["screen_pos"]
			var col: Color = it["color"]
			var sz: float = float(it["size"])
			var shape: int = int(it["shape"])
			if shape == 0:
				# Crisp pixel rectangle (petal / grass clipping / debris chunk)
				draw_rect(Rect2(floor(p.x), floor(p.y), sz, maxf(1.0, sz - 0.5)), col)
			elif shape == 1:
				# Stepped pixel dust puff (3x3 cross or 2x2 block)
				var px := floorf(p.x)
				var py := floorf(p.y)
				draw_rect(Rect2(px - sz * 0.5, py - sz * 0.5, sz, sz), col)
				if sz >= 3.0:
					draw_rect(Rect2(px - sz * 0.5 + 1.0, py - sz * 0.5 - 1.0, sz - 2.0, sz + 2.0), col)
			else:
				# Crisp 1-2px luminous spark
				draw_rect(Rect2(floor(p.x), floor(p.y), sz, sz), col)


# Inner foreground overlay drawn cleanly ABOVE voxel stacks (projectiles, previews, rail handles!)
class _BoardOverlayDraw extends Node2D:
	var owner_diorama: BoardDiorama

	func _draw() -> void:
		if owner_diorama != null:
			owner_diorama._draw_foreground_overlay(self)


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	z_index = -500

	# 1. Painted Gothic Obsidian Sanctuary Backdrop + Depth/Normal Lighting!
	_meadow_node = _MeadowQuadNode.new()
	_meadow_node.name = "HighlandMeadowBackdrop"
	_meadow_node.world_size = Vector2(world_w, world_h)
	_meadow_node.z_as_relative = false
	_meadow_node.z_index = -1000
	_meadow_node.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_meadow_mat = ShaderMaterial.new()
	_meadow_mat.shader = MeadowShader
	_meadow_mat.set_shader_parameter("world_size", Vector2(world_w, world_h))
	_meadow_mat.set_shader_parameter("tile_w", TILE_W)
	var bg_alb := ArtRegistry.get_hd2d_env("albedo")
	var bg_dep := ArtRegistry.get_hd2d_env("depth")
	var bg_nrm := ArtRegistry.get_hd2d_env("normal")
	if bg_alb != null:
		_meadow_mat.set_shader_parameter("bg_albedo_tex", bg_alb)
		if bg_dep != null:
			_meadow_mat.set_shader_parameter("bg_depth_tex", bg_dep)
		if bg_nrm != null:
			_meadow_mat.set_shader_parameter("bg_normal_tex", bg_nrm)
		_meadow_mat.set_shader_parameter("use_bg_tex", 1.0)
	_meadow_node.material = _meadow_mat
	add_child(_meadow_node)

	# Cache Painted 2.5D slabs, props & VFX textures once
	_tex_slab_path = ArtRegistry.get_hd2d_slab("slab_path_cobble")
	_tex_slab_high = ArtRegistry.get_hd2d_slab("slab_high_pedestal")
	_tex_slab_anchor = ArtRegistry.get_hd2d_slab("slab_anchor_pillar")
	_tex_slab_spawn = ArtRegistry.get_hd2d_slab("slab_spawn_breach")
	_tex_slab_core = ArtRegistry.get_hd2d_slab("slab_core_sanctum")
	_tex_brazier = ArtRegistry.get_hd2d_prop("prop_brazier")
	_tex_sentinel = ArtRegistry.get_hd2d_prop("prop_sentinel_obelisk")
	_tex_oc_sigil = ArtRegistry.get_hd2d_vfx("OVERCLOCK")
	_tex_scorch = ArtRegistry.get_hd2d_vfx("SCORCH")
	for etag in ["PYRO", "VOLT", "CRYO", "CORRODE", "KINETIC", "AETHER"]:
		var vtex := ArtRegistry.get_hd2d_vfx(etag)
		if vtex != null:
			_tex_elem_vfx[etag] = vtex

	# 2. Unified Painted 2.5D Miniature Depth Container
	_voxel_layer = Node2D.new()
	_voxel_layer.name = "VoxelDepthLayer"
	_voxel_layer.z_as_relative = false
	_voxel_layer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(_voxel_layer)

	# 3. Foreground Tactical Overlay (Projectiles, Ghost Paths, Rail Handles, Blueprint Contour Overlay)
	_overlay_draw_node = _BoardOverlayDraw.new()
	_overlay_draw_node.name = "TacticalForegroundOverlay"
	_overlay_draw_node.owner_diorama = self
	_overlay_draw_node.z_as_relative = false
	_overlay_draw_node.z_index = 2200
	_overlay_draw_node.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(_overlay_draw_node)


func set_low_quality(enabled: bool) -> void:
	if _meadow_mat != null:
		_meadow_mat.set_shader_parameter("low_quality", 1.0 if enabled else 0.0)

	# Collect sakura prop indices explicitly for petal respawning
	_sakura_prop_indices.clear()
	for idx in range(MEADOW_PROPS.size()):
		if String(MEADOW_PROPS[idx].get("model", "")) == "prop_sakura_tree":
			_sakura_prop_indices.append(idx)
	assert(_sakura_prop_indices.size() == SAKURA_PROP_COUNT, "Expected %d sakura props in MEADOW_PROPS, got %d" % [SAKURA_PROP_COUNT, _sakura_prop_indices.size()])

	# Seed 10 restrained drifting petals strictly around outer sakura canopies (zero board confetti!)
	for i in range(10):
		var src_i: int = _sakura_prop_indices[i % _sakura_prop_indices.size()] if not _sakura_prop_indices.is_empty() else -1
		var sp := _get_meadow_prop_pos(MEADOW_PROPS[src_i]) if src_i >= 0 else Vector2(68.0, 144.0)
		_petals.append({
			"x": sp.x + randf_range(-24.0, 24.0),
			"y": sp.y + randf_range(-12.0, 18.0),
			"z": randf_range(12.0, 36.0),
			"vz": randf_range(-2.6, -1.0),
			"phase": randf() * TAU,
			"sz": 2.0,
		})
	snap_camera_pitch()


func _exit_tree() -> void:
	for node_v in _voxel_nodes.values():
		var node := node_v as VoxelStackNode
		if node != null:
			node.scale = Vector2.ONE


func set_world_size(sz: Vector2) -> void:
	world_w = maxf(WORLD_W, sz.x)
	world_h = maxf(WORLD_H, sz.y)
	if _meadow_node != null:
		_meadow_node.world_size = Vector2(world_w, world_h)
		_meadow_node.queue_redraw()
	if _meadow_mat != null:
		_meadow_mat.set_shader_parameter("world_size", Vector2(world_w, world_h))


func _get_meadow_prop_pos(prop: Dictionary) -> Vector2:
	var board_center := get_board_origin() + Vector2(0.0, 3.0 * _cur_tile_h)
	return board_center + (prop["offset"] as Vector2)


func get_board_origin() -> Vector2:
	if title_showcase_mode:
		var cx_t := world_w * 0.388
		var cy_t := (world_h - WORLD_H) * 0.5 + 162.0
		return Vector2(cx_t, cy_t - 3.0 * _cur_tile_h)
	# Keep 6x6 board center (3, 3) centered across 640x360, 640x400 & 768x360!
	var cx := world_w * 0.5
	var cy := (world_h - WORLD_H) * 0.5 + 144.5
	return Vector2(cx, cy - 3.0 * _cur_tile_h)


func cycle_camera_pitch() -> int:
	camera_pitch_mode = (camera_pitch_mode + 1) % PITCH_MODES.size()
	return get_camera_pitch_degrees()


func get_camera_pitch_degrees() -> int:
	var mode: Dictionary = PITCH_MODES[clampi(camera_pitch_mode, 0, PITCH_MODES.size() - 1)]
	return int(mode.get("deg", 30))


func snap_camera_pitch() -> void:
	var mode: Dictionary = PITCH_MODES[clampi(camera_pitch_mode, 0, PITCH_MODES.size() - 1)]
	_cur_tile_h = float(mode.get("tile_h", 35.0))
	_cur_iso_squash = float(mode.get("iso_squash", 0.57))


func set_camera_parallax(p: Vector2) -> void:
	_camera_parallax = Vector2(clampf(p.x, -7.0, 7.0), clampf(p.y, -4.5, 4.5))


func grid_to_iso(fx: float, fy: float, elevation: float = 0.0) -> Vector2:
	var orig := get_board_origin()
	var sx := orig.x + (fx - fy) * (TILE_W * 0.5)
	var sy := orig.y + (fx + fy) * (_cur_tile_h * 0.5) - elevation
	return Vector2(sx, sy)


func cell_center_iso(cell_idx: int, lift: bool = true) -> Vector2:
	var c := Board6x6.from_idx(cell_idx)
	var elev := 0.0
	if lift and sim != null:
		var k := sim.board.kinds[cell_idx]
		if k == Board6x6.SlabKind.FOUNDATION or k == Board6x6.SlabKind.ANCHOR_PILLAR:
			elev = FOUNDATION_LIFT
	return grid_to_iso(float(c.x) + 0.5, float(c.y) + 0.5, elev)


func get_enemy_hp_bar_world_pos(enemy: Dictionary) -> Vector2:
	var pos := grid_to_iso(float(enemy["fx"]), float(enemy["fy"]), 1.0) + _get_enemy_shift_offset(enemy)
	var is_boss := bool(enemy["is_boss"])
	var hp_y := floorf(pos.y - ((49.0 if xray_slices_enabled else 40.0) if is_boss else (34.0 if xray_slices_enabled else 25.0)))
	return Vector2(floorf(pos.x), hp_y + 1.5)


func get_enemy_hp_bar_world_rect(enemy: Dictionary) -> Rect2:
	var pos := grid_to_iso(float(enemy["fx"]), float(enemy["fy"]), 1.0) + _get_enemy_shift_offset(enemy)
	var is_boss := bool(enemy["is_boss"])
	var hp_w := 30.0 if is_boss else 17.0
	var hp_y := floorf(pos.y - ((49.0 if xray_slices_enabled else 40.0) if is_boss else (34.0 if xray_slices_enabled else 25.0)))
	# Covers HP bar, dark border, right-side armor/shred pips, and overhead status icons
	var left_x := floorf(pos.x - hp_w * 0.5) - 5.0
	var top_y := hp_y - 14.0
	var total_w := hp_w + 18.0
	var total_h := 22.0
	return Rect2(left_x, top_y, total_w, total_h)


func _allow_large_flash() -> bool:
	if reduce_flashing:
		return false
	if flash_gate.is_valid():
		return bool(flash_gate.call())
	return true


func _ease_out_back(u: float) -> float:
	const C1: float = 1.70158
	const C3: float = C1 + 1.0
	var t := clampf(u, 0.0, 1.0) - 1.0
	return 1.0 + C3 * t * t * t + C1 * t * t


func _sample_shift_offset_factor() -> float:
	if not _shift_anim_active:
		return 0.0
	if _shift_anim_elapsed < SHIFT_PHASE_ANTICIPATION:
		var u := clampf(_shift_anim_elapsed / SHIFT_PHASE_ANTICIPATION, 0.0, 1.0)
		return 1.0 + 0.14 * (u * u * u)
	if _shift_anim_elapsed < SHIFT_PHASE_GLIDE_END:
		var u := clampf((_shift_anim_elapsed - SHIFT_PHASE_ANTICIPATION) / (SHIFT_PHASE_GLIDE_END - SHIFT_PHASE_ANTICIPATION), 0.0, 1.0)
		var eased := 1.0 - pow(1.0 - u, 3.0)
		return lerpf(1.14, -0.04, eased)
	var u := clampf((_shift_anim_elapsed - SHIFT_PHASE_GLIDE_END) / (SHIFT_ANIM_DURATION - SHIFT_PHASE_GLIDE_END), 0.0, 1.0)
	var eased := 1.0 - pow(1.0 - u, 3.0)
	return lerpf(-0.04, 0.0, eased)


func _sample_shift_lift_px() -> float:
	if not _shift_anim_active or reduce_camera_motion:
		return 0.0
	if _shift_anim_elapsed < SHIFT_PHASE_ANTICIPATION:
		var u := clampf(_shift_anim_elapsed / SHIFT_PHASE_ANTICIPATION, 0.0, 1.0)
		return lerpf(0.0, 1.6, u * u)
	if _shift_anim_elapsed < SHIFT_PHASE_GLIDE_END:
		var u := clampf((_shift_anim_elapsed - SHIFT_PHASE_ANTICIPATION) / (SHIFT_PHASE_GLIDE_END - SHIFT_PHASE_ANTICIPATION), 0.0, 1.0)
		return 1.6 * sin(u * PI) + 0.4 * (1.0 - u)
	var u := clampf((_shift_anim_elapsed - SHIFT_PHASE_GLIDE_END) / (SHIFT_ANIM_DURATION - SHIFT_PHASE_GLIDE_END), 0.0, 1.0)
	# Heavy dead-stop seating micro-compression thud (-0.9px -> 0.0px)
	return lerpf(-0.9, 0.0, 1.0 - pow(1.0 - u, 2.5))


func _get_cell_shift_offset(cell_idx: int) -> Vector2:
	if _shift_anim_active and _shift_anim_offsets.has(cell_idx):
		var base_off := Vector2(_shift_anim_offsets[cell_idx]) * _sample_shift_offset_factor()
		var lift_y := -_sample_shift_lift_px()
		return base_off + Vector2(0.0, lift_y)
	return Vector2.ZERO


func _get_enemy_shift_offset(enemy: Dictionary) -> Vector2:
	if not _shift_anim_active:
		return Vector2.ZERO
	var snapped_cell := int(_shift_enemy_cells.get(int(enemy["id"]), -1))
	if snapped_cell == -1:
		return Vector2.ZERO
	return _get_cell_shift_offset(snapped_cell)


func _sample_tower_drop(anim: Dictionary) -> Dictionary:
	var elapsed := float(anim.get("elapsed", 0.0))
	var squash_peak := Vector2(1.18, 0.82)
	var rebound_peak := Vector2(0.95, 1.06)
	if elapsed < TOWER_DROP_FALL_END:
		var u := clampf(elapsed / TOWER_DROP_FALL_END, 0.0, 1.0)
		return {
			"drop_y": 22.0 * (1.0 - u * u),
			"scale": Vector2(0.90, 1.14).lerp(Vector2.ONE, u * 0.5),
		}
	if elapsed < TOWER_DROP_SQUASH_END:
		var u := clampf((elapsed - TOWER_DROP_FALL_END) / (TOWER_DROP_SQUASH_END - TOWER_DROP_FALL_END), 0.0, 1.0)
		return {
			"drop_y": 0.0,
			"scale": Vector2.ONE.lerp(squash_peak, sin(u * PI * 0.5)),
		}
	if elapsed < TOWER_DROP_REBOUND_END:
		var u := clampf((elapsed - TOWER_DROP_SQUASH_END) / (TOWER_DROP_REBOUND_END - TOWER_DROP_SQUASH_END), 0.0, 1.0)
		return {
			"drop_y": 0.0,
			"scale": squash_peak.lerp(rebound_peak, 1.0 - pow(1.0 - u, 2.0)),
		}
	var u := clampf((elapsed - TOWER_DROP_REBOUND_END) / maxf(0.01, TOWER_DROP_DURATION - TOWER_DROP_REBOUND_END), 0.0, 1.0)
	return {
		"drop_y": 0.0,
		"scale": rebound_peak.lerp(Vector2.ONE, 1.0 - pow(1.0 - u, 2.0)),
	}


func get_rail_handle_pos(row: int, dir: int) -> Vector2:
	if dir < 0:
		return grid_to_iso(-0.48, float(row) + 0.5, 3.0)
	return grid_to_iso(6.48, float(row) + 0.5, 3.0)


func get_pivot_handle_pos(px: int, py: int) -> Vector2:
	return grid_to_iso(float(px) + 1.0, float(py) + 1.0, FOUNDATION_LIFT + 1.5)


func phys_depth_z_index(ground_y: float, z_height: float) -> int:
	## @BeyondTheBoxCN Anti-Pitfall #1: Strict physical depth formula with ZERO artificial bias!
	## depth = y * cos(E) + z * sin(E)
	var depth := ground_y * COS_E + z_height * SIN_E
	return clampi(int(round(depth * 5.0)), -350, 2000)


func _cpu_value_noise(px: Vector2) -> float:
	var i := Vector2(floor(px.x), floor(px.y))
	var f := px - i
	var u := Vector2(f.x * f.x * (3.0 - 2.0 * f.x), f.y * f.y * (3.0 - 2.0 * f.y))
	var a := _cpu_hash21(i)
	var b := _cpu_hash21(i + Vector2(1.0, 0.0))
	var c := _cpu_hash21(i + Vector2(0.0, 1.0))
	var d := _cpu_hash21(i + Vector2(1.0, 1.0))
	return lerpf(lerpf(a, b, u.x), lerpf(c, d, u.x), u.y)


func _cpu_hash21(p: Vector2) -> float:
	var q := Vector2(fposmod(p.x * 234.34, 1.0), fposmod(p.y * 435.345, 1.0))
	var d := q.x * (q.x + 34.23) + q.y * (q.y + 34.23)
	q += Vector2(d, d)
	return fposmod(q.x * q.y, 1.0)


func sample_cloud_shadow(world_px: Vector2) -> float:
	## Matches highland_meadow.gdshader cloud_shadow_at() so airborne cherry petals & voxel models
	## step into cool purple-pink / alpine blue-shadow in exact lockstep with the ground clouds!
	var cp := world_px * 0.0070 + Vector2(-_time * 0.042, _time * 0.016)
	var n := _cpu_value_noise(cp) * 0.68 + _cpu_value_noise(cp * 2.05 + Vector2(4.7, 1.9)) * 0.32
	return 1.0 if n >= 0.62 else 0.0


func sample_wind_vector(world_px: Vector2) -> Vector2:
	## Matches highland_meadow.gdshader unified vector wind field for quadratic-spring trees, windsocks & petals!
	var breeze_phase := world_px.x * 0.021 + world_px.y * 0.016 - _time * 2.15
	var breeze_wave := 0.5 + 0.5 * sin(breeze_phase + _cpu_value_noise(world_px * 0.024) * 2.0)
	var w := Vector2(1.0, 0.28) * (0.42 + 0.68 * breeze_wave)
	for eye in _wind_eyes:
		var epos: Vector2 = eye["pos"]
		var r := maxf(1.0, float(eye["radius"]))
		var str_v := float(eye["strength"])
		var dvec := world_px - epos
		var iso_d := Vector2(dvec.x, dvec.y * 1.85)
		var dist := iso_d.length()
		if dist < r * 1.6 and dist > 0.01:
			var dir := iso_d / dist
			var swirl := Vector2(-dir.y, dir.x) * 0.42 + dir * 0.88
			var falloff := clampf(1.0 - dist / (r * 1.5), 0.0, 1.0)
			w += swirl * falloff * str_v * 2.4
	return w


func sample_firelight_irradiance(world_px: Vector2) -> float:
	var m := 0.0
	for fl in _fire_lights:
		var fpos: Vector2 = fl["pos"]
		var r := maxf(1.0, float(fl["radius"]))
		var d := (world_px - fpos) * Vector2(1.0, 1.75)
		var falloff := clampf(1.0 - d.length() / r, 0.0, 1.0)
		m += falloff * falloff * float(fl["intensity"])
	return minf(m, 2.2)


func spawn_wind_eye(world_px: Vector2, max_radius: float = 82.0, strength: float = 1.0, life: float = 0.85) -> void:
	if _wind_eyes.size() >= 4:
		_wind_eyes.pop_front()
	_wind_eyes.append({
		"pos": world_px,
		"radius": 10.0,
		"max_radius": max_radius,
		"strength": strength,
		"max_strength": strength,
		"age": 0.0,
		"life": life,
	})


func spawn_fire_light(world_px: Vector2, radius: float = 90.0, intensity: float = 2.4, life: float = 0.70) -> void:
	if _fire_lights.size() >= 4:
		_fire_lights.pop_front()
	var effective_intensity := intensity * (0.48 if reduce_flashing else 1.0)
	_fire_lights.append({
		"pos": world_px,
		"radius": radius,
		"intensity": effective_intensity,
		"max_intensity": effective_intensity,
		"age": 0.0,
		"life": life,
	})


static func get_hit_flash_color(tag: String, reduced: bool = false) -> Color:
	var base := HIT_FLASH_COL_NORMAL
	match tag.to_upper():
		"PYRO": base = Color("#FF9E3D")
		"VOLT": base = Color("#7CE8FF")
		"CRYO": base = Color("#8AD8FF")
		"CORRODE": base = Color("#6FE89A")
		"KINETIC": base = Color("#F5C85B")
		"AETHER": base = Color("#C594FF")
		_: base = HIT_FLASH_COL_NORMAL
	return base.lerp(HIT_FLASH_COL_REDUCED, 0.55) if reduced else base


func spawn_physical_burst(world_px: Vector2, z_start: float, color: Color, count: int = 10, speed_xy: float = 52.0, speed_z: float = 58.0, shape: int = 0, life: float = 0.55) -> void:
	## Spawns true 3D-space pixel particles (x, y, z) sorted strictly at depth = y*cos(E) + z*sin(E)!
	var luma := color.r * 0.299 + color.g * 0.587 + color.b * 0.114
	if luma >= 0.72 or shape == 2:
		var bucket := int(floorf(world_px.x / 30.0)) + int(floorf(world_px.y / 18.0)) * 64
		var entry: Dictionary = _tile_burst_counts.get(bucket, { "count": 0, "timer": TILE_BURST_WINDOW_SEC })
		if int(entry["count"]) >= MAX_BURSTS_PER_TILE_WINDOW:
			return
		entry["count"] = int(entry["count"]) + 1
		entry["timer"] = TILE_BURST_WINDOW_SEC
		_tile_burst_counts[bucket] = entry
	for _i in range(count):
		if _phys_particles.size() > 200:
			_phys_particles.pop_front()
		var a := randf() * TAU
		var s := randf_range(speed_xy * 0.35, speed_xy)
		_phys_particles.append({
			"x": world_px.x + randf_range(-3.0, 3.0),
			"y": world_px.y + randf_range(-2.2, 2.2),
			"z": maxf(0.8, z_start + randf_range(-1.5, 3.8)),
			"vx": cos(a) * s,
			"vy": sin(a) * s * 0.55,
			"vz": randf_range(speed_z * 0.4, speed_z),
			"color": color,
			"size": 3.0 if shape != 1 else randf_range(3.0, 5.2),
			"shape": shape,
			"age": 0.0,
			"life": life * randf_range(0.75, 1.25),
		})


func spawn_pixel_ring(world_px: Vector2, color: Color, max_r: float = 65.0, life: float = 0.45) -> void:
	_water_rings.append({
		"pos": world_px,
		"color": color,
		"max_r": max_r,
		"age": 0.0,
		"life": life,
	})


func screen_to_hit(world_pos: Vector2) -> Dictionary:
	if sim == null:
		return { "type": "NONE" }

	# 1. Rail Handles (rows 0, 1, 3, 4, 5) — generous 15px logical radius (~30px on 1280x720!)
	var best_rail_d := 15.0
	var hit_row := -1
	var hit_dir := 0
	for r: int in [0, 1, 3, 4, 5]:
		for d: int in [-1, 1]:
			var hp := get_rail_handle_pos(r, d)
			var dist := world_pos.distance_to(hp)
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
		var best_p_d := 13.0
		var best_pv := Vector2i(-1, -1)
		for pv in PIVOT_COORDS:
			var pp := get_pivot_handle_pos(pv.x, pv.y)
			var dist := world_pos.distance_to(pp)
			if dist < best_p_d:
				best_p_d = dist
				best_pv = pv
		if best_pv.x != -1:
			return { "type": "PIVOT", "pivot": best_pv }

	# 3. 6x6 Isometric Slabs (reverse painter check)
	var best_cell := -1
	var best_score := 1.08
	for y in range(Board6x6.SIZE - 1, -1, -1):
		for x in range(Board6x6.SIZE - 1, -1, -1):
			var idx := Board6x6.to_idx(x, y)
			var center := cell_center_iso(idx, true)
			var dx := absf(world_pos.x - center.x) / (TILE_W * 0.5)
			var dy := absf(world_pos.y - center.y) / (_cur_tile_h * 0.5)
			var manhattan := dx + dy
			if manhattan <= 1.06 and manhattan < best_score:
				best_score = manhattan
				best_cell = idx
	if best_cell != -1:
		return { "type": "CELL", "cell_idx": best_cell }

	return { "type": "NONE" }


func notify_shift_executed(remap: Dictionary, is_pivot: bool = false) -> void:
	_shift_anim_offsets.clear()
	_shift_enemy_cells.clear()
	var avg_pos := Vector2.ZERO
	var count := 0
	for old_i in remap.keys():
		var new_i := int(remap[old_i])
		var old_c := Board6x6.from_idx(int(old_i))
		var new_c := Board6x6.from_idx(new_i)
		var raw_dx := old_c.x - new_c.x
		var dx := clampi(raw_dx, -1, 1)
		if absi(raw_dx) > 1:
			dx = -1 if raw_dx > 0 else 1
		var raw_dy := old_c.y - new_c.y
		var dy := clampi(raw_dy, -1, 1)
		if absi(raw_dy) > 1:
			dy = -1 if raw_dy > 0 else 1
		var p_old := grid_to_iso(float(new_c.x + dx) + 0.5, float(new_c.y + dy) + 0.5, 0.0)
		var p_new := grid_to_iso(float(new_c.x) + 0.5, float(new_c.y) + 0.5, 0.0)
		_shift_anim_offsets[new_i] = p_old - p_new
		avg_pos += p_new
		count += 1
		# Heavy volcanic obsidian chips & antique-gold dust strictly at ground seam depth (zero green grass!)
		spawn_physical_burst(p_new, 2.2, Color("#5D6982"), 3, 34.0, 26.0, 1, 0.44)
		spawn_physical_burst(p_new, 1.5, Color("#9E7A32"), 2, 38.0, 30.0, 0, 0.42)
	if sim != null and not _shift_anim_offsets.is_empty():
		for enemy in sim.enemies:
			if not bool(enemy["alive"]):
				continue
			var enemy_cell := Board6x6.to_idx(
				clampi(int(floorf(float(enemy["fx"]))), 0, Board6x6.SIZE - 1),
				clampi(int(floorf(float(enemy["fy"]))), 0, Board6x6.SIZE - 1)
			)
			if _shift_anim_offsets.has(enemy_cell):
				_shift_enemy_cells[int(enemy["id"])] = enemy_cell
	if count > 0:
		var ctr := avg_pos / float(count)
		spawn_wind_eye(ctr, 120.0, 1.05, 0.95)
	_shift_anim_elapsed = 0.0
	_shift_anim_active = count > 0
	_shift_anim_is_pivot = is_pivot
	_shift_anim_settle_emitted = false
	_shift_anim_timer = SHIFT_ANIM_DURATION if _shift_anim_active else 0.0


func notify_slab_shift_vfx(moved_cells: Array, is_pivot: bool = false) -> void:
	var spark_budget := 10 if is_pivot else 8
	for cell_v in moved_cells:
		var c_idx := int(cell_v)
		if c_idx < 0 or c_idx >= Board6x6.CELL_COUNT:
			continue
		var cp := cell_center_iso(c_idx, false)
		# Carved stone dust puffs (#8B8F9E -> #4A5060) drifting upward/outward along slab seam
		for di in range(2):
			if _phys_particles.size() > 210:
				_phys_particles.pop_front()
			var ang := randf() * TAU
			var spd := randf_range(16.0, 42.0)
			_phys_particles.append({
				"x": cp.x + randf_range(-16.0, 16.0),
				"y": cp.y + randf_range(-7.0, 7.0),
				"z": randf_range(1.5, 4.5),
				"vx": cos(ang) * spd,
				"vy": sin(ang) * spd * 0.5,
				"vz": randf_range(22.0, 40.0),
				"color": Color("#8B8F9E"),
				"fade_col": Color("#4A5060"),
				"size": randf_range(3.8, 5.8),
				"shape": 1,
				"is_dust": true,
				"age": 0.0,
				"life": randf_range(0.42, 0.58),
			})
		# Warm golden tectonic friction sparks along the moving slab edge
		var sp_cnt := mini(spark_budget, 2 if is_pivot else 1)
		for _si in range(sp_cnt):
			spark_budget -= 1
			if _phys_particles.size() > 210:
				_phys_particles.pop_front()
			var edge_side := -1.0 if randf() < 0.5 else 1.0
			var edge_p := cp + Vector2(edge_side * randf_range(10.0, 22.0), randf_range(-5.0, 6.0))
			var sp_ang := randf() * TAU
			var sp_spd := randf_range(38.0, 72.0)
			_phys_particles.append({
				"x": edge_p.x,
				"y": edge_p.y,
				"z": randf_range(2.2, 5.5),
				"vx": cos(sp_ang) * sp_spd,
				"vy": sin(sp_ang) * sp_spd * 0.5,
				"vz": randf_range(34.0, 64.0),
				"color": Color("#FFE28A") if (not reduce_flashing and randf() < 0.5) else Color("#F4C430"),
				"size": 2.4,
				"shape": 2,
				"age": 0.0,
				"life": randf_range(0.24, 0.38),
			})


func notify_enemy_shatter(fx: float, fy: float, col: Color, is_boss: bool = false) -> void:
	var enemy_cell := Board6x6.to_idx(
		clampi(int(floorf(fx)), 0, Board6x6.SIZE - 1),
		clampi(int(floorf(fy)), 0, Board6x6.SIZE - 1)
	)
	var base_p := grid_to_iso(fx, fy, 1.5) + _get_cell_shift_offset(enemy_cell)
	var count := 14 if is_boss else 6
	for i in range(count):
		while _shatter_shards.size() >= MAX_SHATTER_SHARDS:
			_shatter_shards.pop_front()
		var ang := (float(i) / float(count)) * TAU + randf_range(-0.35, 0.35)
		var spd := randf_range(32.0, 88.0 if is_boss else 66.0)
		var shade := col.lightened(randf_range(0.0, 0.25)) if (i % 3 == 0) else (col.darkened(randf_range(0.08, 0.28)) if (i % 3 == 1) else col)
		_shatter_shards.append({
			"x": base_p.x + randf_range(-4.5, 4.5),
			"y": base_p.y + randf_range(-2.4, 2.4),
			"z": randf_range(4.5, 14.0 if is_boss else 9.0),
			"vx": cos(ang) * spd,
			"vy": sin(ang) * spd * 0.52,
			"vz": randf_range(40.0, 86.0 if is_boss else 64.0),
			"bounced": false,
			"color": shade,
			"size": 3.0,
			"age": 0.0,
			"life": 0.55,
		})


func notify_element_attack_vfx(
	tag: String,
	from_fx: float,
	from_fy: float,
	to_fx: float,
	to_fy: float,
	chain_pts: Array = []
) -> void:
	var norm_tag := tag.to_upper()
	var life := 0.28
	match norm_tag:
		"PYRO": life = 0.28
		"VOLT": life = 0.24
		"CORRODE": life = 0.26
		"CRYO": life = 0.32
		"KINETIC": life = 0.30
		"AETHER": life = 0.34
		_: life = 0.26
	while _element_vfx.size() >= MAX_ELEMENT_VFX:
		_element_vfx.pop_front()
	_vfx_seed_seq = (_vfx_seed_seq + 1) % 100000
	var copied_chains: Array[Vector2] = []
	for cp in chain_pts:
		if cp is Vector2:
			copied_chains.append(cp as Vector2)
	_element_vfx.append({
		"tag": norm_tag,
		"from_fx": from_fx,
		"from_fy": from_fy,
		"to_fx": to_fx,
		"to_fy": to_fy,
		"chain_pts": copied_chains,
		"age": 0.0,
		"life": life,
		"seed": _vfx_seed_seq,
	})


func notify_tower_drop(tower_id: int, deploy_slot: String = "") -> void:
	var slot := deploy_slot.to_upper()
	if slot == "" and sim != null and sim.towers.has(tower_id):
		slot = String(sim.towers[tower_id].get("deploy_slot", "HIGH")).to_upper()
	if slot != "PATH":
		slot = "HIGH"
	_tower_drop_anims[tower_id] = {
		"elapsed": 0.0,
		"slot": slot,
		"impact_emitted": false,
	}


func _spawn_tower_drop_impact(tower_id: int, slot: String) -> void:
	if sim == null or not sim.towers.has(tower_id):
		return
	var is_path := (slot == "PATH")
	var t_dict: Dictionary = sim.towers[tower_id]
	var c_idx := int(t_dict["cell_idx"])
	var p := cell_center_iso(c_idx, not is_path) + _get_cell_shift_offset(c_idx)
	var elem_col := Color(String(t_dict.get("color", "#C89B3C")))
	var is_ssr := String(t_dict.get("rarity", "SR")) == "SSR" or int(t_dict.get("level", 1)) >= 2
	if _card_slam_sigils.size() >= 8:
		_card_slam_sigils.pop_front()
	_card_slam_sigils.append({
		"pos": p,
		"color": elem_col.lerp(COL_OC_GOLD, 0.35),
		"age": 0.0,
		"life": 0.48 if is_ssr else 0.36,
		"max_r": 30.0 if is_ssr else 22.0,
	})
	if is_path:
		spawn_wind_eye(p, 58.0, 0.68, 0.48)
		spawn_pixel_ring(p, COL_TEAL, 34.0, 0.32)
		spawn_physical_burst(p, 2.2, elem_col, 7, 56.0, 22.0, 2, 0.34)
		spawn_physical_burst(p, 1.5, Color("#C89B3C"), 4, 38.0, 16.0, 1, 0.28)
	else:
		spawn_wind_eye(p, 64.0, 0.74, 0.54)
		spawn_pixel_ring(p, COL_BRASS, 38.0, 0.34)
		spawn_physical_burst(p, 3.0, elem_col, 8, 46.0, 44.0, 0, 0.42)
		spawn_physical_burst(p, 1.5, Color("#8D99AE"), 5, 32.0, 20.0, 1, 0.36)


func notify_enemy_hit(enemy_id: int, knock_dir: Vector2 = Vector2.ZERO, is_heavy: bool = false, tag: String = "KINETIC") -> void:
	var dir := knock_dir.normalized() if knock_dir.length_squared() > 0.0001 else Vector2.ZERO
	var mag := 6.0 if is_heavy else 3.0
	_enemy_hit_pops[enemy_id] = {
		"age": 0.0,
		"duration": 0.20 if is_heavy else 0.15,
		"squash": Vector2(1.24, 0.78) if is_heavy else Vector2(1.16, 0.86),
		"kb_offset": dir * mag,
	}
	var peak := REDUCED_HIT_FLASH_MAX if reduce_flashing else (HIT_FLASH_CRIT_MAX if is_heavy else HIT_FLASH_STD_MAX)
	_enemy_hit_flashes[enemy_id] = {
		"timer": HIT_FLASH_DECAY_SEC,
		"max_dur": HIT_FLASH_DECAY_SEC,
		"intensity": minf(peak, HIT_FLASH_CRIT_MAX),
		"color": get_hit_flash_color(tag, reduce_flashing),
	}


func notify_enemy_death(enemy_id: int, fx: float, fy: float, color: Color, is_boss: bool = false) -> void:
	var model_name := ""
	var existing_node := _voxel_nodes.get("enemy_%d" % enemy_id) as VoxelStackNode
	if existing_node != null:
		model_name = existing_node.model_name
	elif sim != null:
		for enemy in sim.enemies:
			if int(enemy["id"]) == enemy_id:
				model_name = "enemy_" + String(enemy["def_id"])
				break
	var enemy_cell := Board6x6.to_idx(
		clampi(int(floorf(fx)), 0, Board6x6.SIZE - 1),
		clampi(int(floorf(fy)), 0, Board6x6.SIZE - 1)
	)
	var pos := grid_to_iso(fx, fy, 1.0) + _get_cell_shift_offset(enemy_cell)
	var yaw := float(_enemy_yaws.get(enemy_id, 0.45))
	_enemy_hit_pops.erase(enemy_id)
	_enemy_hit_flashes.erase(enemy_id)
	_enemy_yaws.erase(enemy_id)

	if is_boss:
		spawn_pixel_ring(pos, color, 74.0, 0.48)
		spawn_physical_burst(pos, 7.5, color, 16, 74.0, 86.0, 0, 0.56)
		if _allow_large_flash():
			spawn_fire_light(pos, 100.0, 2.2, 0.55)
	else:
		spawn_pixel_ring(pos, color, 34.0, 0.30)
		spawn_physical_burst(pos, 4.5, color, 8, 46.0, 52.0, 0, 0.40)

	if model_name != "" and VoxelStackNode.has_model(model_name):
		while _enemy_death_ghosts.size() >= MAX_ENEMY_DEATH_GHOSTS:
			_enemy_death_ghosts.pop_front()
		_enemy_death_ghosts.append({
			"model": model_name,
			"pos": pos,
			"yaw": yaw,
			"z_idx": phys_depth_z_index(pos.y, 2.0),
			"age": 0.0,
			"life": 0.26 if is_boss else 0.18,
			"is_boss": is_boss,
		})


func notify_spell_fx(spell_type: String, payload: Dictionary = {}) -> void:
	var board_center := grid_to_iso(3.0, 3.0, 2.0)
	var target_pos := board_center
	if payload.has("cell_idx"):
		var c_idx := int(payload["cell_idx"])
		if c_idx >= 0 and c_idx < Board6x6.CELL_COUNT:
			target_pos = cell_center_iso(c_idx, true) + _get_cell_shift_offset(c_idx)
	elif payload.has("fx") and payload.has("fy"):
		target_pos = grid_to_iso(float(payload["fx"]), float(payload["fy"]), 2.0)
	match spell_type:
		"spell_overdrive":
			var allow_flash := _allow_large_flash()
			var ring_col_gold := COL_AMBER if (reduce_flashing or not allow_flash) else COL_OC_GOLD
			spawn_wind_eye(target_pos, 105.0, 1.05, 0.80)
			spawn_pixel_ring(target_pos, ring_col_gold, 72.0, 0.50)
			spawn_physical_burst(target_pos, 4.5, COL_AMBER, 10, 52.0, 58.0, 2, 0.46)
			if allow_flash:
				spawn_fire_light(target_pos, 100.0, 2.2, 0.60)
		"spell_detonate":
			spawn_pixel_ring(target_pos, COL_DANGER, 90.0, 0.52)
			spawn_pixel_ring(target_pos, COL_AMBER, 58.0, 0.38)
			spawn_wind_eye(target_pos, 130.0, 1.2, 0.85)
			spawn_physical_burst(target_pos, 5.5, Color("#FF7422"), 16, 74.0, 78.0, 2, 0.54)
			if _allow_large_flash():
				spawn_fire_light(target_pos, 120.0, 2.6, 0.65)
		"spell_surge":
			spawn_pixel_ring(board_center, COL_TEAL, 96.0, 0.56)
			spawn_wind_eye(board_center, 128.0, 1.15, 0.85)
			spawn_physical_burst(board_center, 4.5, COL_TEAL, 10, 56.0, 50.0, 2, 0.44)
		"spell_cool_axes":
			var any_heated := false
			if payload.has("rows"):
				for rv in payload["rows"]:
					any_heated = true
					var row_p := grid_to_iso(3.0, float(int(rv)) + 0.5, 2.0)
					spawn_physical_burst(row_p, 3.0, Color("#7CF6FF"), 8, 70.0, 24.0, 1, 0.46)
					spawn_pixel_ring(row_p, Color("#7CF6FF"), 62.0, 0.44)
			elif sim != null:
				for r in range(Board6x6.SIZE):
					if sim.board.row_heat[r] > 0:
						any_heated = true
						var row_p := grid_to_iso(3.0, float(r) + 0.5, 2.0)
						spawn_physical_burst(row_p, 3.0, Color("#7CF6FF"), 8, 70.0, 24.0, 1, 0.46)
						spawn_pixel_ring(row_p, Color("#7CF6FF"), 62.0, 0.44)
			if not any_heated:
				spawn_physical_burst(board_center, 3.0, Color("#7CF6FF"), 10, 62.0, 28.0, 1, 0.46)
				spawn_pixel_ring(board_center, Color("#7CF6FF"), 74.0, 0.48)
			spawn_wind_eye(board_center, 112.0, 0.90, 0.72)
		"spell_draw":
			spawn_pixel_ring(board_center, Color("#C084FC"), 68.0, 0.44)
			spawn_physical_burst(board_center, 4.5, Color("#E0AAFF"), 6, 40.0, 44.0, 2, 0.36)
		"relic_proc":
			spawn_pixel_ring(target_pos, COL_BRASS, 50.0, 0.40)
			spawn_physical_burst(target_pos, 4.5, COL_BRASS.lightened(0.2), 6, 40.0, 44.0, 2, 0.36)


func notify_tower_recoil(tower_id: int) -> void:
	_tower_recoil_anims[tower_id] = 1.0
	_tower_muzzle_flashes[tower_id] = MUZZLE_FLASH_DURATION
	if sim != null and sim.towers.has(tower_id):
		var tower: Dictionary = sim.towers[tower_id]
		var p := cell_center_iso(int(tower["cell_idx"]), String(tower.get("deploy_slot", tower.get("placement", "HIGH"))) != "PATH")
		if String(tower["tag"]) == "PYRO" or float(tower["overclock_timer"]) > 0.0:
			spawn_fire_light(p, 68.0, 1.65, 0.35)


func notify_boss_slam_telegraph(row: int, duration: float = 2.0) -> void:
	_boss_telegraph_row = clampi(row, 0, Board6x6.SIZE - 1)
	_boss_telegraph_max = maxf(duration, 0.1)
	_boss_telegraph_timer = _boss_telegraph_max


func notify_impact_decal(fx: float, fy: float, tag: String) -> void:
	while _impact_decals.size() >= MAX_IMPACT_DECALS:
		_impact_decals.pop_front()
	_impact_decals.append({
		"fx": fx,
		"fy": fy,
		"tag": tag.to_upper(),
		"age": 0.0,
		"ttl": IMPACT_DECAL_TTL,
	})


func notify_phase_dash(from_fx: float, from_fy: float, to_fx: float, to_fy: float) -> void:
	var p_from := grid_to_iso(from_fx, from_fy, 2.0)
	var p_to := grid_to_iso(to_fx, to_fy, 2.0)
	var col := Color("#D946EF")
	spawn_pixel_ring(p_from, col, 28.0, 0.36)
	spawn_pixel_ring(p_to, Color("#F472B6"), 34.0, 0.42)
	spawn_physical_burst(p_from, 4.5, col, 6, 34.0, 44.0, 2, 0.32)
	spawn_physical_burst(p_to, 4.5, Color("#F9A8D4"), 8, 44.0, 50.0, 2, 0.36)
	_phase_blink_trails.append({ "from_fx": from_fx, "from_fy": from_fy, "to_fx": to_fx, "to_fy": to_fy, "age": 0.0, "life": 0.32 })


func reset_visuals() -> void:
	selected_tower_id = -1
	hover_cell = -1
	hover_rail_row = -1
	hover_rail_dir = 0
	hover_pivot = Vector2i(-1, -1)
	active_card_dragging = false
	active_card_def = {}
	active_card_is_shift_mode = false
	shift_preview = {}
	build_preview_ok = false
	build_preview_merge = false
	build_preview_reason = ""
	_boss_telegraph_row = -1
	_boss_telegraph_timer = 0.0
	_boss_telegraph_max = 2.0
	_impact_decals.clear()
	_card_slam_sigils.clear()
	_phase_blink_trails.clear()
	_tower_muzzle_flashes.clear()
	_tower_drop_anims.clear()
	_tower_recoil_anims.clear()
	_tower_aim_yaws.clear()
	_enemy_yaws.clear()
	_enemy_hit_pops.clear()
	_enemy_hit_flashes.clear()
	_enemy_death_ghosts.clear()
	_tile_burst_counts.clear()
	_oc_flash_cells.clear()
	_row_blast_flashes.clear()
	_wind_eyes.clear()
	_fire_lights.clear()
	_water_rings.clear()
	_phys_particles.clear()
	_element_vfx.clear()
	_shatter_shards.clear()
	_shift_anim_timer = 0.0
	_shift_anim_elapsed = 0.0
	_shift_anim_active = false
	_shift_anim_is_pivot = false
	_shift_anim_settle_emitted = false
	_shift_anim_offsets.clear()
	_shift_enemy_cells.clear()
	_last_hover_cell = -1
	_hover_cell_alpha = 0.0
	_current_wave_mood = 0.0
	_camera_parallax = Vector2.ZERO
	snap_camera_pitch()
	for node_v in _voxel_nodes.values():
		var node := node_v as VoxelStackNode
		if node != null:
			node.visible = false
			node.scale = Vector2.ONE
	if _meadow_mat != null:
		_meadow_mat.set_shader_parameter("wave_mood", 0.0)
		_meadow_mat.set_shader_parameter("camera_parallax", Vector2.ZERO)
	queue_redraw()
	if _overlay_draw_node != null:
		_overlay_draw_node.queue_redraw()


func notify_overclock_cells(cells: PackedInt32Array) -> void:
	if cells.is_empty():
		return
	var allow_flash := _allow_large_flash()
	var sum_p := Vector2.ZERO
	var outer_ring_col := COL_AMBER if (reduce_flashing or not allow_flash) else COL_OC_GOLD
	for c in cells:
		_oc_flash_cells[int(c)] = { "timer": 1.10 if allow_flash else 0.35, "flashed": allow_flash }
		var p := cell_center_iso(int(c), true)
		sum_p += p
		if allow_flash:
			spawn_fire_light(p, 72.0, 1.05, 0.85)
		spawn_physical_burst(p, 6.0, COL_AMBER, 10, 68.0, 76.0, 2, 0.56)
		spawn_pixel_ring(p, COL_AMBER, 65.0, 0.46)
	if cells.size() > 0:
		var avg := sum_p / float(cells.size())
		spawn_wind_eye(avg, 180.0, 1.35, 1.25)
		if allow_flash:
			spawn_fire_light(avg, 128.0, 1.85, 1.05)
		spawn_pixel_ring(avg, outer_ring_col, 98.0, 0.58)


func notify_row_blast(row: int) -> void:
	var allow_flash := _allow_large_flash()
	_row_blast_flashes.append({ "row": row, "timer": 0.48, "flashed": allow_flash })
	var p_mid := grid_to_iso(3.0, float(row) + 0.5, 3.0)
	if allow_flash:
		spawn_fire_light(p_mid, 136.0, 3.4, 0.72)
	spawn_wind_eye(p_mid, 130.0, 1.1, 0.85)
	for x in range(6):
		var cp := grid_to_iso(float(x) + 0.5, float(row) + 0.5, 3.0)
		spawn_physical_burst(cp, 4.0, Color("#FF7422"), 4, 46.0, 62.0, 2, 0.46)
	for dx in [1.0, 3.0, 5.0]:
		notify_impact_decal(dx, float(row) + 0.5, "PYRO")


func tick_visuals(dt: float) -> void:
	_time += dt
	if sim != _last_sim_ref:
		if _last_sim_ref != null:
			reset_visuals()
		_last_sim_ref = sim
		_last_phase = sim.phase if sim != null else -1
	elif sim != null and sim.phase != _last_phase:
		if sim.phase == SimEngine.Phase.WAVE_PREP and _last_phase != -1:
			_boss_telegraph_row = -1
			_boss_telegraph_timer = 0.0
			_impact_decals.clear()
			_tower_muzzle_flashes.clear()
		_last_phase = sim.phase

	var target_xray := 2.15 if xray_slices_enabled else 1.0
	_xray_stretch = lerpf(_xray_stretch, target_xray, 1.0 - exp(-10.0 * dt))

	var pmode: Dictionary = PITCH_MODES[clampi(camera_pitch_mode, 0, PITCH_MODES.size() - 1)]
	var target_th := float(pmode.get("tile_h", 35.0))
	var target_sq := float(pmode.get("iso_squash", 0.57))
	var pitch_k := 1.0 - exp(-11.0 * dt)
	_cur_tile_h = lerpf(_cur_tile_h, target_th, pitch_k)
	_cur_iso_squash = lerpf(_cur_iso_squash, target_sq, pitch_k)
	if absf(_cur_tile_h - target_th) < 0.01:
		_cur_tile_h = target_th
	if absf(_cur_iso_squash - target_sq) < 0.002:
		_cur_iso_squash = target_sq

	var target_mood := _get_target_wave_mood()
	_current_wave_mood = lerpf(_current_wave_mood, target_mood, 1.0 - exp(-2.4 * dt))

	if hover_cell != _last_hover_cell:
		_last_hover_cell = hover_cell
		_hover_cell_alpha = 0.25 if hover_cell != -1 else 0.0
	if hover_cell != -1:
		_hover_cell_alpha = lerpf(_hover_cell_alpha, 1.0, 1.0 - exp(-16.0 * dt))
	else:
		_hover_cell_alpha = lerpf(_hover_cell_alpha, 0.0, 1.0 - exp(-16.0 * dt))

	if _shift_anim_active:
		var prev_elapsed := _shift_anim_elapsed
		_shift_anim_elapsed += dt
		_shift_anim_timer = maxf(0.0, SHIFT_ANIM_DURATION - _shift_anim_elapsed)
		if not _shift_anim_settle_emitted and prev_elapsed < SHIFT_PHASE_GLIDE_END and _shift_anim_elapsed >= SHIFT_PHASE_GLIDE_END:
			_shift_anim_settle_emitted = true
			for dst_idx_v in _shift_anim_offsets.keys():
				var dst_p := cell_center_iso(int(dst_idx_v), false)
				spawn_physical_burst(dst_p, 1.4, Color("#6D7890"), 3, 30.0, 16.0, 1, 0.34)
				spawn_physical_burst(dst_p, 1.0, Color("#C89B3C"), 1, 22.0, 20.0, 2, 0.24)
			slab_shift_settled.emit(_shift_anim_is_pivot)
		if _shift_anim_elapsed >= SHIFT_ANIM_DURATION:
			_shift_anim_active = false
			_shift_anim_elapsed = 0.0
			_shift_anim_timer = 0.0
			_shift_anim_offsets.clear()
			_shift_enemy_cells.clear()

	if _boss_telegraph_timer > 0.0:
		_boss_telegraph_timer = maxf(0.0, _boss_telegraph_timer - dt)
		if _boss_telegraph_timer <= 0.0:
			_boss_telegraph_row = -1

	for tid in _tower_drop_anims.keys().duplicate():
		var anim: Dictionary = _tower_drop_anims[tid]
		var prev_drop := float(anim["elapsed"])
		var next_drop := prev_drop + dt
		anim["elapsed"] = next_drop
		if not bool(anim.get("impact_emitted", false)) and prev_drop < TOWER_DROP_FALL_END and next_drop >= TOWER_DROP_FALL_END:
			anim["impact_emitted"] = true
			_spawn_tower_drop_impact(int(tid), String(anim.get("slot", "HIGH")))
		if next_drop >= TOWER_DROP_DURATION:
			_tower_drop_anims.erase(tid)

	for tid in _tower_recoil_anims.keys().duplicate():
		_tower_recoil_anims[tid] = maxf(0.0, float(_tower_recoil_anims[tid]) - dt * 5.8)
		if float(_tower_recoil_anims[tid]) <= 0.0:
			_tower_recoil_anims.erase(tid)

	for tid in _tower_muzzle_flashes.keys().duplicate():
		_tower_muzzle_flashes[tid] = maxf(0.0, float(_tower_muzzle_flashes[tid]) - dt)
		if float(_tower_muzzle_flashes[tid]) <= 0.0:
			_tower_muzzle_flashes.erase(tid)

	for eid in _enemy_hit_pops.keys().duplicate():
		var pop: Dictionary = _enemy_hit_pops[eid]
		pop["age"] = float(pop["age"]) + dt
		if float(pop["age"]) >= float(pop["duration"]):
			_enemy_hit_pops.erase(eid)

	for eid in _enemy_hit_flashes.keys().duplicate():
		var fl_e: Dictionary = _enemy_hit_flashes[eid]
		fl_e["timer"] = float(fl_e["timer"]) - dt
		if float(fl_e["timer"]) <= 0.0:
			_enemy_hit_flashes.erase(eid)

	for bk in _tile_burst_counts.keys().duplicate():
		var b_entry: Dictionary = _tile_burst_counts[bk]
		b_entry["timer"] = float(b_entry["timer"]) - dt
		if float(b_entry["timer"]) <= 0.0:
			_tile_burst_counts.erase(bk)

	for i in range(_enemy_death_ghosts.size() - 1, -1, -1):
		var ghost: Dictionary = _enemy_death_ghosts[i]
		ghost["age"] = float(ghost["age"]) + dt
		if float(ghost["age"]) >= float(ghost["life"]):
			_enemy_death_ghosts.remove_at(i)

	for i in range(_impact_decals.size() - 1, -1, -1):
		var decal: Dictionary = _impact_decals[i]
		decal["age"] = float(decal["age"]) + dt
		if float(decal["age"]) >= float(decal["ttl"]):
			_impact_decals.remove_at(i)

	for i in range(_card_slam_sigils.size() - 1, -1, -1):
		var cs: Dictionary = _card_slam_sigils[i]
		cs["age"] = float(cs["age"]) + dt
		if float(cs["age"]) >= float(cs["life"]):
			_card_slam_sigils.remove_at(i)

	for i in range(_phase_blink_trails.size() - 1, -1, -1):
		var trail: Dictionary = _phase_blink_trails[i]
		trail["age"] = float(trail["age"]) + dt
		if float(trail["age"]) >= float(trail["life"]):
			_phase_blink_trails.remove_at(i)

	for ci in _oc_flash_cells.keys().duplicate():
		var flash_entry: Dictionary = _oc_flash_cells[ci]
		flash_entry["timer"] = maxf(0.0, float(flash_entry["timer"]) - dt)
		if float(flash_entry["timer"]) <= 0.0:
			_oc_flash_cells.erase(ci)

	for i in range(_row_blast_flashes.size() - 1, -1, -1):
		_row_blast_flashes[i]["timer"] = float(_row_blast_flashes[i]["timer"]) - dt
		if float(_row_blast_flashes[i]["timer"]) <= 0.0:
			_row_blast_flashes.remove_at(i)

	for i in range(_wind_eyes.size() - 1, -1, -1):
		var eye: Dictionary = _wind_eyes[i]
		eye["age"] = float(eye["age"]) + dt
		var t := clampf(float(eye["age"]) / maxf(0.01, float(eye["life"])), 0.0, 1.0)
		eye["radius"] = lerpf(8.0, float(eye["max_radius"]), 1.0 - pow(1.0 - t, 2.2))
		eye["strength"] = float(eye["max_strength"]) * (1.0 - t)
		if t >= 1.0:
			_wind_eyes.remove_at(i)

	for i in range(_fire_lights.size() - 1, -1, -1):
		var fl: Dictionary = _fire_lights[i]
		fl["age"] = float(fl["age"]) + dt
		var t := clampf(float(fl["age"]) / maxf(0.01, float(fl["life"])), 0.0, 1.0)
		fl["intensity"] = float(fl["max_intensity"]) * (1.0 - t * t)
		if t >= 1.0:
			_fire_lights.remove_at(i)

	for i in range(_water_rings.size() - 1, -1, -1):
		var r: Dictionary = _water_rings[i]
		r["age"] = float(r["age"]) + dt
		if float(r["age"]) >= float(r["life"]):
			_water_rings.remove_at(i)

	for i in range(_element_vfx.size() - 1, -1, -1):
		var fx: Dictionary = _element_vfx[i]
		fx["age"] = float(fx["age"]) + dt
		if float(fx["age"]) >= float(fx["life"]):
			_element_vfx.remove_at(i)

	for i in range(_shatter_shards.size() - 1, -1, -1):
		var sh: Dictionary = _shatter_shards[i]
		sh["age"] = float(sh["age"]) + dt
		if float(sh["age"]) >= float(sh["life"]):
			_shatter_shards.remove_at(i)
			continue
		var svx := float(sh["vx"])
		var svy := float(sh["vy"])
		var svz := float(sh["vz"]) - 245.0 * dt
		var sx := float(sh["x"]) + svx * dt
		var sy := float(sh["y"]) + svy * dt
		var sz := float(sh["z"]) + svz * dt
		if sz <= 0.0:
			sz = 0.0
			if not bool(sh["bounced"]):
				sh["bounced"] = true
				svz = absf(svz) * 0.42
				svx *= 0.58
				svy *= 0.58
			else:
				svz = 0.0
				svx *= 0.72
				svy *= 0.72
		sh["x"] = sx
		sh["y"] = sy
		sh["z"] = sz
		sh["vx"] = svx
		sh["vy"] = svy
		sh["vz"] = svz

	for pt in _petals:
		var px := float(pt["x"])
		var py := float(pt["y"])
		var pz := float(pt["z"])
		var w := sample_wind_vector(Vector2(px, py))
		var flutter := sin(_time * 4.2 + float(pt["phase"])) * 11.5
		px += (w.x * 30.0 + flutter) * dt
		py += (w.y * 18.0 + 4.5) * dt
		pz += (float(pt["vz"]) + cos(_time * 3.1 + float(pt["phase"])) * 3.3) * dt
		if px > world_w + 15.0 or py > world_h + 15.0 or pz <= 0.5:
			if not _sakura_prop_indices.is_empty():
				var src_idx: int = _sakura_prop_indices[randi() % _sakura_prop_indices.size()]
				var sp: Vector2 = _get_meadow_prop_pos(MEADOW_PROPS[src_idx])
				px = sp.x + randf_range(-18.0, 18.0)
				py = sp.y + randf_range(-9.0, 9.0)
				pz = randf_range(22.0, 38.0)
		pt["x"] = px
		pt["y"] = py
		pt["z"] = pz

	for i in range(_phys_particles.size() - 1, -1, -1):
		var p: Dictionary = _phys_particles[i]
		p["age"] = float(p["age"]) + dt
		if float(p["age"]) >= float(p["life"]):
			_phys_particles.remove_at(i)
			continue
		var is_dust := bool(p.get("is_dust", false))
		var vx := float(p["vx"]) * (pow(0.28, dt) if is_dust else 1.0)
		var vy := float(p["vy"]) * (pow(0.28, dt) if is_dust else 1.0)
		var vz := float(p["vz"]) + (22.0 * dt if is_dust else -142.0 * dt)
		var x := float(p["x"]) + vx * dt
		var y := float(p["y"]) + vy * dt
		var z := float(p["z"]) + vz * dt
		if z < 0.5 and not is_dust:
			z = 0.5
			vz = absf(vz) * 0.35
			vx *= 0.65
			vy *= 0.65
		p["x"] = x
		p["y"] = y
		p["z"] = z
		p["vx"] = vx
		p["vy"] = vy
		p["vz"] = vz

	_push_meadow_shader_uniforms()
	_sync_articulated_voxel_scene(dt)
	_sync_physical_vfx_buckets()
	queue_redraw()
	if _overlay_draw_node != null:
		_overlay_draw_node.queue_redraw()


func _get_target_wave_mood() -> float:
	if sim == null or title_showcase_mode:
		return 0.0
	for enemy in sim.enemies:
		if bool(enemy["alive"]) and bool(enemy.get("is_boss", false)):
			return 2.0
	if sim.wave_index >= 5:
		return 2.0
	if sim.wave_index >= 3:
		return 1.0
	return 0.0


func _push_meadow_shader_uniforms() -> void:
	if _meadow_mat == null:
		return
	_meadow_mat.set_shader_parameter("world_size", Vector2(world_w, world_h))
	_meadow_mat.set_shader_parameter("sim_time", _time)
	_meadow_mat.set_shader_parameter("wave_mood", _current_wave_mood)
	_meadow_mat.set_shader_parameter("board_origin", get_board_origin())
	_meadow_mat.set_shader_parameter("tile_w", TILE_W)
	_meadow_mat.set_shader_parameter("tile_h", _cur_tile_h)
	_meadow_mat.set_shader_parameter("camera_parallax", Vector2.ZERO if reduce_camera_motion else _camera_parallax)

	# Gather up to 4 live wind eyes (plus gentle ambient swirl near active Overclock towers)
	var eye_slots: Array[Vector4] = [
		Vector4(-999.0, -999.0, 1.0, 0.0),
		Vector4(-999.0, -999.0, 1.0, 0.0),
		Vector4(-999.0, -999.0, 1.0, 0.0),
		Vector4(-999.0, -999.0, 1.0, 0.0),
	]
	var ei := 0
	for eye in _wind_eyes:
		if ei < 4:
			var ep: Vector2 = eye["pos"]
			eye_slots[ei] = Vector4(ep.x, ep.y, float(eye["radius"]), float(eye["strength"]))
			ei += 1

	# Gather up to 4 live firelight sources (explicit explosions + warm persistent glow from Core & Pyro towers!)
	var fire_slots: Array[Vector4] = [
		Vector4(-999.0, -999.0, 1.0, 0.0),
		Vector4(-999.0, -999.0, 1.0, 0.0),
		Vector4(-999.0, -999.0, 1.0, 0.0),
		Vector4(-999.0, -999.0, 1.0, 0.0),
	]
	var fi := 0
	for fl in _fire_lights:
		if fi < 4:
			var fp: Vector2 = fl["pos"]
			fire_slots[fi] = Vector4(fp.x, fp.y, float(fl["radius"]), float(fl["intensity"]))
			fi += 1
	# Subtle warm campfire-gold aura from the Bastion Core Citadel on the nearby highland grass!
	if fi < 4 and sim != null:
		var core_p := cell_center_iso(Board6x6.to_idx(Board6x6.GOAL_CELL.x, Board6x6.GOAL_CELL.y), false)
		var core_flick := 0.85 if reduce_flashing else (0.85 + 0.15 * sin(_time * 3.8))
		fire_slots[fi] = Vector4(core_p.x, core_p.y, 72.0, core_flick)
		fi += 1
	# Warm Pyro / Overclock tower glow onto nearby grass/stream
	if fi < 4 and sim != null:
		for tid in sim.towers.keys():
			if fi >= 4:
				break
			var tower: Dictionary = sim.towers[tid]
			if float(tower["overclock_timer"]) > 0.0 or String(tower["tag"]) == "PYRO":
				var tp := cell_center_iso(int(tower["cell_idx"]), true)
				var inten := 1.15 if float(tower["overclock_timer"]) > 0.0 else 0.68
				fire_slots[fi] = Vector4(tp.x, tp.y, 64.0 if inten > 1.0 else 50.0, inten)
				fi += 1

	for k in range(4):
		_meadow_mat.set_shader_parameter("wind_eye_%d" % k, eye_slots[k])
		_meadow_mat.set_shader_parameter("fire_light_%d" % k, fire_slots[k])
		var bc: Vector2 = BRAZIER_COORDS[k]
		var bp := grid_to_iso(bc.x, bc.y, FOUNDATION_LIFT + 3.0)
		var flick := 0.72 if reduce_flashing else (0.76 + 0.14 * sin(_time * 6.2 + float(k) * 1.9) + 0.08 * sin(_time * 11.4 + float(k) * 3.1))
		_meadow_mat.set_shader_parameter("brazier_light_%d" % k, Vector4(bp.x, bp.y, 118.0, flick * 1.15))


func _get_or_create_voxel(key: String, model_name: String) -> VoxelStackNode:
	var node: VoxelStackNode = _voxel_nodes.get(key) as VoxelStackNode
	if node == null:
		node = VoxelStackNode.new()
		node.name = "Vox_" + key
		_voxel_layer.add_child(node)
		_voxel_nodes[key] = node
	node.setup_model(model_name)
	if node._mat != null:
		node._mat.set_shader_parameter("iso_squash", _cur_iso_squash)
	node.visible = true
	return node


func _sync_articulated_voxel_scene(dt: float) -> void:
	if sim == null:
		return
	var active_keys: Dictionary = {}

	# 1. Floating perimeter pixel trees/windsocks intentionally omitted (sanctuary_bg_albedo owns painted surround!)

	# 2. Anchor Keystone Landmark
	var anc_idx := Board6x6.to_idx(Board6x6.ANCHOR_CELL.x, Board6x6.ANCHOR_CELL.y)
	var anc_pos := cell_center_iso(anc_idx, true) + Vector2(0.0, 3.0)
	var v_anc := _get_or_create_voxel("landmark_anchor", "landmark_anchor")
	v_anc.base_pixel_scale = 1.25
	v_anc.update_state(
		anc_pos,
		phys_depth_z_index(anc_pos.y, 3.0),
		0.45,
		_xray_stretch,
		Vector2.ZERO,
		sample_cloud_shadow(anc_pos),
		sample_firelight_irradiance(anc_pos)
	)
	active_keys["landmark_anchor"] = true

	# 3. Floating Rotating Radiant Bastion Core Citadel Landmark
	var core_idx := Board6x6.to_idx(Board6x6.GOAL_CELL.x, Board6x6.GOAL_CELL.y)
	var core_pos := cell_center_iso(core_idx, false) + Vector2(0.0, 1.5)
	var v_core := _get_or_create_voxel("landmark_core", "landmark_core")
	v_core.base_pixel_scale = 1.25
	var core_bob := sin(_time * 2.8) * 2.2
	var core_oc := 0.35 + 0.15 * sin(_time * 4.0)
	v_core.update_state(
		core_pos + Vector2(0.0, core_bob),
		phys_depth_z_index(core_pos.y, 4.5),
		_time * 0.55,
		_xray_stretch,
		Vector2.ZERO,
		sample_cloud_shadow(core_pos),
		sample_firelight_irradiance(core_pos),
		core_oc
	)
	active_keys["landmark_core"] = true

	var flash_col := HIT_FLASH_COL_REDUCED if reduce_flashing else HIT_FLASH_COL_NORMAL

	# 4. 2.5D Sprite-Stacked Legends (both [HIGH] Foundation & [PATH] Vanguard)
	for tid in sim.towers.keys():
		var tower: Dictionary = sim.towers[tid]
		var c_idx := int(tower["cell_idx"])
		var def_id := String(tower["def_id"])
		var slot := String(tower.get("deploy_slot", "HIGH"))
		var is_path_vanguard := (slot == "PATH")
		var pos := cell_center_iso(c_idx, not is_path_vanguard) + _get_cell_shift_offset(c_idx) + Vector2(0.0, 1.8)
		var is_oc := float(tower["overclock_timer"]) > 0.0
		var recoil := float(_tower_recoil_anims.get(tid, 0.0))
		var t_flash_raw := clampf(float(tower.get("hit_flash", 0.0)) / 0.12, 0.0, 1.0)
		var h_flash := t_flash_raw * (REDUCED_HIT_FLASH_MAX if reduce_flashing else HIT_FLASH_STD_MAX)
		var drop_y := 0.0
		var squash := Vector2.ONE
		if _tower_drop_anims.has(tid):
			var drop_sample := _sample_tower_drop(_tower_drop_anims[tid])
			drop_y = float(drop_sample["drop_y"])
			squash = drop_sample["scale"] as Vector2
		squash.x *= (1.0 + recoil * 0.12)
		squash.y *= (1.0 - recoil * 0.10)

		# Overclock triggers 1.32x vertical slice surge (keeps clustered silhouettes crisp; 2.15x in X-Ray Mode)
		var t_stretch := maxf(_xray_stretch, 1.32 if is_oc else 1.0)
		var cloud := sample_cloud_shadow(pos)
		var fm := sample_firelight_irradiance(pos)
		var oc_val := (0.85 if reduce_flashing else (0.85 + 0.15 * sin(_time * 14.0))) if is_oc else 0.0

		# Aim smoothly toward nearest enemy (ply2d models face +Y at yaw=0 -> subtract PI*0.5)
		var tc := Board6x6.from_idx(c_idx)
		var best_d := 999.0
		var target_yaw := 0.18 + sin(_time * 1.15 + float(tid) * 1.7) * 0.24
		var rest_tower_pos := cell_center_iso(c_idx, not is_path_vanguard) + Vector2(0.0, 1.8)
		for enemy in sim.enemies:
			if not bool(enemy["alive"]):
				continue
			var ex := float(enemy["fx"]) - (float(tc.x) + 0.5)
			var ey := float(enemy["fy"]) - (float(tc.y) + 0.5)
			var d := ex * ex + ey * ey
			if d < best_d and d <= 14.0:
				best_d = d
				var screen_dir := grid_to_iso(float(enemy["fx"]), float(enemy["fy"]), 0.0) - rest_tower_pos
				target_yaw = atan2(screen_dir.y / maxf(0.1, _cur_iso_squash), screen_dir.x) - PI * 0.5
		var cur_yaw := float(_tower_aim_yaws.get(tid, target_yaw))
		cur_yaw = lerp_angle(cur_yaw, target_yaw, 1.0 - exp(-9.0 * dt))
		_tower_aim_yaws[tid] = cur_yaw

		var vox_id := String(tower.get("voxel_id", "legend_" + def_id))
		var use_legend_model := VoxelStackNode.has_model(vox_id)
		var breathe_wave := 0.0
		var idle_tilt := 0.0
		if not reduce_flashing and not reduce_camera_motion and not _tower_drop_anims.has(tid):
			# Feet-locked shader breathing (boots NEVER float/jitter on the obsidian slab, scale settles to exact Vector2.ONE!)
			breathe_wave = sin(_time * 2.4 + float(tid) * 1.9)
			idle_tilt = sin(_time * 1.6 + float(tid) * 2.3) * 0.011
		var hero_rim_tint := Color(String(tower.get("color", "#F4C430"))).lerp(Color("#F2D68F"), 0.45)
		if use_legend_model:
			var k_leg := "legend_%d" % int(tid)
			var vl := _get_or_create_voxel(k_leg, vox_id)
			vl.base_pixel_scale = 1.0
			var lunge_dir := Vector2(cos(cur_yaw + PI * 0.5), sin(cur_yaw + PI * 0.5) * _cur_iso_squash)
			var lunge_off := lunge_dir * (recoil * (4.8 if is_path_vanguard else -2.8))
			var attack_tilt := 0.0 if reduce_camera_motion else clampf(lunge_off.x * 0.020, -0.10, 0.10)
			var leg_screen := pos + Vector2(0.0, -drop_y) + lunge_off
			var z_base := 2.2 if not is_path_vanguard else 1.2
			vl.update_state(leg_screen, phys_depth_z_index(pos.y, z_base), cur_yaw, t_stretch, Vector2.ZERO, cloud, fm, oc_val, 0.0, h_flash, squash, flash_col, 1.0, 1.0, hero_rim_tint, idle_tilt + attack_tilt, breathe_wave)
			active_keys[k_leg] = true
		else:
			# Fallback to legacy articulated elemental voxel tower when ply2d strip is unregistered
			var fb_tid := "T01"
			match String(tower["tag"]):
				"VOLT": fb_tid = "T04"
				"CRYO": fb_tid = "T07"
				"KINETIC": fb_tid = "T10"
				"AETHER": fb_tid = "T07"
				"CORRODE": fb_tid = "T01"
			var k_base := "tower_%d_base" % int(tid)
			var vb := _get_or_create_voxel(k_base, "tower_%s_base" % fb_tid)
			vb.base_pixel_scale = 1.25
			var base_screen := pos + Vector2(0.0, -drop_y)
			vb.update_state(base_screen, phys_depth_z_index(pos.y, 1.5), 0.785, t_stretch, Vector2.ZERO, cloud, fm, oc_val * 0.45, 0.0, h_flash, squash, flash_col, 1.0, 0.8, hero_rim_tint)
			active_keys[k_base] = true
			var k_tur := "tower_%d_turret" % int(tid)
			var vt := _get_or_create_voxel(k_tur, "tower_%s_turret" % fb_tid)
			vt.base_pixel_scale = 1.25
			var base_h := float(vb.slice_sz - 1) * 1.25
			var tur_screen := base_screen + Vector2(0.0, -base_h * t_stretch)
			vt.update_state(tur_screen, phys_depth_z_index(pos.y, base_h + 1.5), cur_yaw + PI * 0.5, t_stretch, Vector2.ZERO, cloud, fm, oc_val, 0.0, h_flash, squash, flash_col, 1.0, 1.0, hero_rim_tint)
			active_keys[k_tur] = true

	# 5. Voxel Enemies & Mini-Boss Anchor Brute (ride shifted slabs cleanly)
	for enemy in sim.enemies:
		if not bool(enemy["alive"]):
			continue
		var eid := int(enemy["id"])
		var def_id := String(enemy["def_id"])
		var fx := float(enemy["fx"])
		var fy := float(enemy["fy"])
		var rest_pos := grid_to_iso(fx, fy, 1.0)
		var pos := rest_pos + _get_enemy_shift_offset(enemy)
		var bob_phase := float(enemy["bob_phase"])
		var bob := absf(sin(bob_phase)) * 2.6
		var en_tilt := 0.0
		var is_boss_en := bool(enemy["is_boss"])
		var en_frozen := float(enemy.get("freeze_timer", 0.0)) > 0.0
		if reduce_camera_motion or en_frozen:
			bob = 3.6 if def_id == "aegis_weaver" else 0.0
		elif def_id == "aegis_weaver":
			# Serene floating levitation hover for Aegis Weaver construct
			bob = 3.4 + sin(_time * 2.6 + float(eid) * 1.7) * 2.2
			en_tilt = sin(_time * 1.8 + float(eid)) * 0.025
		elif def_id == "sprinter":
			bob = absf(sin(bob_phase * 1.15)) * 3.1
			en_tilt = sin(bob_phase * 1.15) * 0.068
		elif def_id == "rift_stalker":
			bob = absf(sin(bob_phase * 1.05)) * 2.5
			en_tilt = sin(bob_phase * 1.05) * 0.052
		elif is_boss_en:
			# Weighty siege stomp cadence for colossal Anchor Brute Boss
			var stomp_s := absf(sin(bob_phase * 0.72))
			bob = stomp_s * 2.0
			en_tilt = sin(bob_phase * 0.72) * 0.032
		else:
			en_tilt = sin(bob_phase) * 0.036

		var flashed := 0.0
		var en_flash_col := flash_col
		if _enemy_hit_flashes.has(eid):
			var fl_info: Dictionary = _enemy_hit_flashes[eid]
			var fl_frac := clampf(float(fl_info["timer"]) / maxf(0.01, float(fl_info["max_dur"])), 0.0, 1.0)
			flashed = clampf(float(fl_info["intensity"]) * fl_frac, 0.0, HIT_FLASH_CRIT_MAX)
			en_flash_col = fl_info["color"] as Color
		elif float(enemy["hit_flash"]) > 0.0:
			var sim_frac := clampf(float(enemy["hit_flash"]) / 0.09, 0.0, 1.0)
			flashed = sim_frac * (REDUCED_HIT_FLASH_MAX if reduce_flashing else HIT_FLASH_STD_MAX)
		var en_stretch_fac := 0.52 if is_boss_en else 0.62
		var enemy_stretch := (1.0 + (_xray_stretch - 1.0) * en_stretch_fac) if _xray_stretch > 1.2 else _xray_stretch
		var chilled := 1.0 if (en_frozen or float(enemy.get("slow_timer", 0.0)) > 0.0) else 0.0
		var enemy_scale := Vector2.ONE
		var kb_off := Vector2.ZERO
		if _enemy_hit_pops.has(eid):
			var pop: Dictionary = _enemy_hit_pops[eid]
			var pop_u := clampf(float(pop["age"]) / maxf(0.01, float(pop["duration"])), 0.0, 1.0)
			var squash_p: Vector2 = pop["squash"]
			enemy_scale = squash_p.lerp(Vector2.ONE, _ease_out_back(pop_u))
			var kb_ease := 1.0 - pow(1.0 - pop_u, 3.0)
			kb_off = (pop["kb_offset"] as Vector2) * (1.0 - kb_ease)

		var target_eyaw := float(_enemy_yaws.get(eid, 0.45))
		var wp_idx := int(enemy.get("wp_idx", 0))
		if wp_idx < sim.current_path.size():
			var next_c := Board6x6.from_idx(int(sim.current_path[wp_idx]))
			var next_p := grid_to_iso(float(next_c.x) + 0.5, float(next_c.y) + 0.5, 1.0)
			var delta_p := next_p - rest_pos
			if delta_p.length() > 0.5:
				target_eyaw = atan2(delta_p.y / maxf(0.1, _cur_iso_squash), delta_p.x)
		var cur_eyaw := lerp_angle(float(_enemy_yaws.get(eid, target_eyaw)), target_eyaw, 1.0 - exp(-10.0 * dt))
		_enemy_yaws[eid] = cur_eyaw

		var k_en := "enemy_%d" % eid
		var m_en := "enemy_" + def_id
		var ve := _get_or_create_voxel(k_en, m_en)
		ve.base_pixel_scale = 1.25 if is_boss_en else 1.15
		var en_rim_boost := 0.72 if def_id == "rift_stalker" else (0.50 if is_boss_en else (0.42 if def_id == "aegis_weaver" else 0.28))
		var en_rim_col := Color("#C996FF") if def_id == "rift_stalker" else (Color("#FFD477") if is_boss_en else (Color("#61E6BA") if def_id == "aegis_weaver" else Color("#9EB4D4")))
		ve.update_state(
			pos + kb_off + Vector2(0.0, 3.0 - bob),
			phys_depth_z_index(pos.y, 3.0 + bob),
			cur_eyaw,
			enemy_stretch,
			Vector2.ZERO,
			sample_cloud_shadow(pos),
			sample_firelight_irradiance(pos),
			0.45 if is_boss_en else 0.0,
			chilled,
			flashed,
			enemy_scale,
			en_flash_col,
			1.0,
			en_rim_boost,
			en_rim_col,
			en_tilt
		)
		active_keys[k_en] = true

	# 5b. Brief squash-and-collapse translucent dissolve ghosts for defeated enemies (alpha <= 0.58)
	for gi in range(_enemy_death_ghosts.size()):
		var ghost: Dictionary = _enemy_death_ghosts[gi]
		var g_t := clampf(float(ghost["age"]) / maxf(0.01, float(ghost["life"])), 0.0, 1.0)
		var g_scale := Vector2.ONE
		var g_stretch := (1.0 + (_xray_stretch - 1.0) * 0.56) if _xray_stretch > 1.2 else _xray_stretch
		var g_flash := 0.0
		var g_opacity := DEATH_GHOST_MAX_ALPHA * (1.0 - g_t)
		if g_t < 0.30:
			var u := g_t / 0.30
			g_scale = Vector2(0.86, 1.24).lerp(Vector2(1.28, 0.65), u)
			g_flash = REDUCED_HIT_FLASH_MAX if reduce_flashing else 0.42
		else:
			var u := (g_t - 0.30) / 0.70
			g_scale = Vector2(1.28, 0.65).lerp(Vector2(0.06, 0.04), u * u)
			g_stretch = lerpf(g_stretch, 0.25, u)
			g_flash = (REDUCED_HIT_FLASH_MAX if reduce_flashing else 0.34) * (1.0 - u)
		var k_g := "death_ghost_%d" % gi
		var vg := _get_or_create_voxel(k_g, String(ghost["model"]))
		vg.base_pixel_scale = 1.25 if bool(ghost["is_boss"]) else 1.15
		var g_pos: Vector2 = ghost["pos"]
		vg.update_state(
			g_pos + Vector2(0.0, 3.0),
			int(ghost["z_idx"]),
			float(ghost["yaw"]),
			g_stretch,
			Vector2.ZERO,
			sample_cloud_shadow(g_pos),
			sample_firelight_irradiance(g_pos),
			0.35 if bool(ghost["is_boss"]) else 0.0,
			0.0,
			g_flash,
			g_scale,
			flash_col,
			g_opacity
		)
		active_keys[k_g] = true

	# Hide unused pooled voxel nodes and reset scale so pool stays clean
	for k in _voxel_nodes.keys():
		if not active_keys.has(k):
			var n: VoxelStackNode = _voxel_nodes[k] as VoxelStackNode
			if n != null:
				n.visible = false
				n.scale = Vector2.ONE


func _sync_physical_vfx_buckets() -> void:
	## Enforces @BeyondTheBoxCN Pitfall #1: Every airborne cherry petal, dust puff, debris chunk,
	## and grass clipping is rendered at its EXACT physical depth = y * cos(E) + z * sin(E)!
	for bk in _vfx_bucket_nodes.values():
		(bk as _PhysicalVfxBucket).items.clear()

	# 1. Restrained Outer-Sanctuary Amethyst & Ember Motes (strictly outside the 6x6 viaduct diamond!)
	var bc := get_board_origin() + Vector2(0.0, 3.0 * _cur_tile_h)
	for pi in range(_petals.size()):
		var pt: Dictionary = _petals[pi]
		var px := float(pt["x"])
		var py := float(pt["y"])
		var pz := float(pt["z"])
		var screen_p := Vector2(px, py - pz * 0.85)
		var bd := absf(screen_p.x - bc.x) / (TILE_W * 3.15) + absf(screen_p.y - bc.y) / maxf(40.0, _cur_tile_h * 3.25)
		if bd < 1.18:
			continue
		var in_shadow := sample_cloud_shadow(Vector2(px, py)) > 0.5
		var is_ember := (pi % 3 == 0)
		var col := (Color("#C88A3B") if not in_shadow else Color("#7A4E22")) if is_ember else (Color("#8B5EA8") if not in_shadow else Color("#4C3266"))
		col.a = 0.52 if is_ember else 0.44
		var bz := int(round(float(phys_depth_z_index(py, pz)) / 20.0)) * 20
		_push_vfx_bucket(bz, { "screen_pos": screen_p, "color": col, "size": float(pt["sz"]), "shape": 0 })

	# 2. Physical 3D-space Dust Puffs, Debris & Sparks (ZERO positive depth bias!)
	for p in _phys_particles:
		var t := clampf(float(p["age"]) / maxf(0.01, float(p["life"])), 0.0, 1.0)
		var px := float(p["x"])
		var py := float(p["y"])
		var pz := float(p["z"])
		var col: Color = p["color"]
		if p.has("fade_col"):
			col = col.lerp(p["fade_col"] as Color, t)
		col.a = (1.0 - t * t) * PARTICLE_MAX_ALPHA
		var screen_p := Vector2(px, py - pz * 0.85)
		var bz := int(round(float(phys_depth_z_index(py, pz)) / 20.0)) * 20
		_push_vfx_bucket(bz, { "screen_pos": screen_p, "color": col, "size": float(p["size"]) * (1.0 - t * 0.35), "shape": int(p["shape"]) })

	# 3. 2.5D Enemy Death Voxel Shatter Debris Shards (parabolic gravity + single stone bounce!)
	for sh in _shatter_shards:
		var st := clampf(float(sh["age"]) / maxf(0.01, float(sh["life"])), 0.0, 1.0)
		var sx := float(sh["x"])
		var sy := float(sh["y"])
		var sz := float(sh["z"])
		var sh_col: Color = sh["color"]
		sh_col.a = clampf((1.0 - st) * 1.15, 0.0, 0.96)
		if sz > 0.6:
			var shad_bz := int(round(float(phys_depth_z_index(sy, 0.2)) / 20.0)) * 20
			_push_vfx_bucket(shad_bz, { "screen_pos": Vector2(sx + 1.5, sy + 0.8), "color": Color(0.02, 0.03, 0.06, 0.42 * (1.0 - st)), "size": 3.0, "shape": 0 })
		var sh_bz := int(round(float(phys_depth_z_index(sy, sz)) / 20.0)) * 20
		_push_vfx_bucket(sh_bz, { "screen_pos": Vector2(sx, sy - sz * 0.85), "color": sh_col, "size": 3.0, "shape": 0 })

	for bk_v in _vfx_bucket_nodes.values():
		var bk := bk_v as _PhysicalVfxBucket
		var non_empty := not bk.items.is_empty()
		if non_empty or bk.had_items:
			bk.had_items = non_empty
			bk.queue_redraw()


func _push_vfx_bucket(z_bucket: int, item: Dictionary) -> void:
	var bk: _PhysicalVfxBucket = _vfx_bucket_nodes.get(z_bucket) as _PhysicalVfxBucket
	if bk == null:
		bk = _PhysicalVfxBucket.new()
		bk.z_as_relative = false
		bk.z_index = z_bucket
		bk.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_voxel_layer.add_child(bk)
		_vfx_bucket_nodes[z_bucket] = bk
	bk.items.append(item)


func _draw() -> void:
	if sim == null:
		return
	_draw_board_shadow_and_rails()
	_draw_viaduct_cutaway_architecture()
	_draw_slabs_back_to_front()
	_draw_corner_braziers()
	if not title_showcase_mode:
		_draw_live_enemy_path()
	_draw_boss_telegraph_ground()
	_draw_impact_decals()
	_draw_active_range_rings()
	_draw_entity_ground_shadows_and_auras()
	_draw_shift_destination_ghosts()


func _draw_board_shadow_and_rails() -> void:
	# Deep layered chasm drop shadow cast lower-right beneath the suspended citadel viaduct!
	var deep_off := Vector2(9.0, 6.0)
	var s_top := grid_to_iso(0.0, 0.0, -SLAB_DEPTH - VIADUCT_HEIGHT - 6.0) + deep_off
	var s_right := grid_to_iso(6.0, 0.0, -SLAB_DEPTH - VIADUCT_HEIGHT - 6.0) + deep_off
	var s_bot := grid_to_iso(6.0, 6.0, -SLAB_DEPTH - VIADUCT_HEIGHT - 6.0) + deep_off
	var s_left := grid_to_iso(0.0, 6.0, -SLAB_DEPTH - VIADUCT_HEIGHT - 6.0) + deep_off
	draw_colored_polygon(PackedVector2Array([s_top, s_right, s_bot, s_left]), Color(0.02, 0.04, 0.07, 0.42))

	var p_top := grid_to_iso(0.0, 0.0, -SLAB_DEPTH - 8.0)
	var p_right := grid_to_iso(6.0, 0.0, -SLAB_DEPTH - 8.0)
	var p_bot := grid_to_iso(6.0, 6.0, -SLAB_DEPTH - 8.0)
	var p_left := grid_to_iso(0.0, 6.0, -SLAB_DEPTH - 8.0)
	draw_colored_polygon(PackedVector2Array([p_top, p_right, p_bot, p_left]), Color(0.03, 0.06, 0.09, 0.56))

	# Recessed Mechanical Antique-Brass Geared Tectonic Rail Tracks spanning shifting rows
	for r: int in [0, 1, 3, 4, 5]:
		var ra := grid_to_iso(-0.36, float(r) + 0.5, -2.5)
		var rb := grid_to_iso(6.36, float(r) + 0.5, -2.5)
		var is_hl: bool = (hover_rail_row == r) or (tutorial_highlight_rail_row == r)
		var rcol := Color(0.95, 0.80, 0.42, 0.92) if is_hl else Color(0.68, 0.54, 0.28, 0.52)
		var rdir := (rb - ra).normalized()
		var rperp := Vector2(-rdir.y, rdir.x)
		# Dark recessed rail trough + twin parallel tarnished-brass guide rails
		draw_line(ra, rb, Color(0.04, 0.05, 0.08, 0.82), 5.6)
		draw_line(ra + rperp * 1.4, rb + rperp * 1.4, rcol, 1.3 if is_hl else 0.9)
		draw_line(ra - rperp * 1.4, rb - rperp * 1.4, rcol, 1.3 if is_hl else 0.9)
		if is_hl:
			# Subtle machined brass gear teeth along the active sliding track!
			for gi in range(18):
				var gp := ra.lerp(rb, float(gi + 1) / 19.0)
				draw_line(gp - rperp * 2.2, gp + rperp * 2.2, Color(0.96, 0.82, 0.44, 0.72), 1.0)


func _draw_viaduct_cutaway_architecture() -> void:
	# Grounded Painted 2.5D Obsidian Viaduct Masonry Arches & Tarnished-Brass Gear Cornices
	# (Removes loud flat yellow cartoon lancet slits & floating perimeter sentinel obelisks — D05!)
	var m1 := clampf(_current_wave_mood, 0.0, 1.0)
	var m2 := clampf(_current_wave_mood - 1.0, 0.0, 1.0)
	var mist_base := Color(0.08, 0.11, 0.18).lerp(Color(0.16, 0.11, 0.11), m1).lerp(Color(0.12, 0.06, 0.14), m2)

	var fl_wall := Color("#151B28")
	var fl_pier := Color("#1E2638")
	var fl_pier_hi := Color("#394761")
	var fl_arch_void := Color("#070910")
	var fl_arch_rim := Color("#455470")
	var fr_wall := Color("#0F1420")
	var fr_pier := Color("#151C2B")
	var fr_pier_hi := Color("#2B374E")
	var fr_arch_void := Color("#05070C")
	var fr_arch_rim := Color("#2D3A50")

	# 1. Front-Left Face (y == 6.0, moonlit slate masonry arches)
	for x in range(Board6x6.SIZE):
		var tl := grid_to_iso(float(x), 6.0, -SLAB_DEPTH)
		var tr := grid_to_iso(float(x + 1), 6.0, -SLAB_DEPTH)
		var bl := tl + Vector2(0.0, VIADUCT_HEIGHT)
		var br := tr + Vector2(0.0, VIADUCT_HEIGHT)
		draw_colored_polygon(PackedVector2Array([tl, tr, br, bl]), fl_wall)

		# Recessed Gothic stone arch opening (deep shadowed void + carved chamfer rim, zero cartoon yellow slits!)
		var a_l_top := tl.lerp(tr, 0.18) + Vector2(0.0, 11.5)
		var a_r_top := tl.lerp(tr, 0.82) + Vector2(0.0, 11.5)
		var a_peak := tl.lerp(tr, 0.5) + Vector2(0.0, 4.2)
		var a_l_bot := tl.lerp(tr, 0.18) + Vector2(0.0, VIADUCT_HEIGHT)
		var a_r_bot := tl.lerp(tr, 0.82) + Vector2(0.0, VIADUCT_HEIGHT)
		draw_colored_polygon(PackedVector2Array([a_l_bot, a_l_top, a_peak, a_r_top, a_r_bot]), fl_arch_void)
		draw_polyline(PackedVector2Array([a_l_bot, a_l_top, a_peak, a_r_top]), fl_arch_rim, 1.3)
		# Sculpted antique-brass keystone & recessed cornice rail
		draw_colored_polygon(_make_diamond_pts(a_peak + Vector2(0.0, -1.2), 2.2), COL_BRASS)
		draw_line(tl + Vector2(0.0, 1.6), tr + Vector2(0.0, 1.6), COL_BRASS_DARK, 2.2)
		draw_line(tl + Vector2(0.0, 0.4), tr + Vector2(0.0, 0.4), Color(0.78, 0.62, 0.30, 0.48), 1.1)

	# 2. Front-Right Face (x == 6.0, shadowed basalt masonry arches)
	for y in range(Board6x6.SIZE - 1, -1, -1):
		var tl := grid_to_iso(6.0, float(y + 1), -SLAB_DEPTH)
		var tr := grid_to_iso(6.0, float(y), -SLAB_DEPTH)
		var bl := tl + Vector2(0.0, VIADUCT_HEIGHT)
		var br := tr + Vector2(0.0, VIADUCT_HEIGHT)
		draw_colored_polygon(PackedVector2Array([tl, tr, br, bl]), fr_wall)

		var a_l_top := tl.lerp(tr, 0.20) + Vector2(0.0, 11.5)
		var a_r_top := tl.lerp(tr, 0.80) + Vector2(0.0, 11.5)
		var a_peak := tl.lerp(tr, 0.5) + Vector2(0.0, 4.6)
		var a_l_bot := tl.lerp(tr, 0.20) + Vector2(0.0, VIADUCT_HEIGHT)
		var a_r_bot := tl.lerp(tr, 0.80) + Vector2(0.0, VIADUCT_HEIGHT)
		draw_colored_polygon(PackedVector2Array([a_l_bot, a_l_top, a_peak, a_r_top, a_r_bot]), fr_arch_void)
		draw_polyline(PackedVector2Array([a_l_top, a_peak, a_r_top]), fr_arch_rim, 1.2)
		draw_colored_polygon(_make_diamond_pts(a_peak + Vector2(0.0, -1.0), 1.8), COL_BRASS_DARK)
		draw_line(tl + Vector2(0.0, 1.6), tr + Vector2(0.0, 1.6), Color("#382A14"), 2.0)

	# 3. Carved Tapered Stone Buttress Piers grounding the board cleanly into ravine mist
	for i in range(Board6x6.SIZE + 1):
		var pl := grid_to_iso(float(i), 6.0, -SLAB_DEPTH)
		var pw := 5.0 if (i == 0 or i == 6) else 3.2
		draw_colored_polygon(PackedVector2Array([
			pl + Vector2(-pw, 0.0),
			pl + Vector2(pw * 0.6, 0.0),
			pl + Vector2(pw * 0.45, VIADUCT_HEIGHT),
			pl + Vector2(-pw * 0.85, VIADUCT_HEIGHT),
		]), fl_pier)
		draw_line(pl + Vector2(-pw, 0.0), pl + Vector2(-pw * 0.85, VIADUCT_HEIGHT), fl_pier_hi, 1.1)
		if i < Board6x6.SIZE:
			var pr := grid_to_iso(6.0, float(i), -SLAB_DEPTH)
			draw_colored_polygon(PackedVector2Array([
				pr + Vector2(-2.2, 0.0),
				pr + Vector2(3.2, 0.0),
				pr + Vector2(2.6, VIADUCT_HEIGHT),
				pr + Vector2(-1.8, VIADUCT_HEIGHT),
			]), fr_pier)
			draw_line(pr + Vector2(-2.2, 0.0), pr + Vector2(-1.8, VIADUCT_HEIGHT), fr_pier_hi, 1.0)

	# Reinforced Southern Corner Bastion Pier at (6, 6) with brass spine
	var corner_p := grid_to_iso(6.0, 6.0, -SLAB_DEPTH)
	draw_colored_polygon(PackedVector2Array([
		corner_p + Vector2(-5.2, 0.0), corner_p, corner_p + Vector2(0.0, VIADUCT_HEIGHT + 1.5), corner_p + Vector2(-4.2, VIADUCT_HEIGHT + 1.5)
	]), fl_pier.lightened(0.06))
	draw_colored_polygon(PackedVector2Array([
		corner_p, corner_p + Vector2(5.2, 0.0), corner_p + Vector2(4.2, VIADUCT_HEIGHT + 1.5), corner_p + Vector2(0.0, VIADUCT_HEIGHT + 1.5)
	]), fr_pier)
	draw_line(corner_p, corner_p + Vector2(0.0, VIADUCT_HEIGHT + 1.5), COL_BRASS, 1.4)

	# Soft atmospheric ravine mist blending piers seamlessly into the gorge backdrop
	var l0 := grid_to_iso(0.0, 6.0, -SLAB_DEPTH) + Vector2(0.0, VIADUCT_HEIGHT)
	var lc := grid_to_iso(6.0, 6.0, -SLAB_DEPTH) + Vector2(0.0, VIADUCT_HEIGHT)
	var lr := grid_to_iso(6.0, 0.0, -SLAB_DEPTH) + Vector2(0.0, VIADUCT_HEIGHT)
	for band_i in range(2):
		var h_up := float(10 - band_i * 5)
		var mc := Color(mist_base.r, mist_base.g, mist_base.b, 0.24 + float(band_i) * 0.22)
		draw_colored_polygon(PackedVector2Array([l0 + Vector2(0.0, -h_up), lc + Vector2(0.0, -h_up), lc + Vector2(0.0, 2.0), l0 + Vector2(0.0, 2.0)]), mc)
		draw_colored_polygon(PackedVector2Array([lc + Vector2(0.0, -h_up), lr + Vector2(0.0, -h_up), lr + Vector2(0.0, 2.0), lc + Vector2(0.0, 2.0)]), mc)



func _draw_southern_waterfall() -> void:
	# Refined moonlit gothic sluice cascade tucked cleanly into the viaduct aqueduct bay (blends with Nano Banana canyon river!)
	var m1 := clampf(_current_wave_mood, 0.0, 1.0)
	var m2 := clampf(_current_wave_mood - 1.0, 0.0, 1.0)
	var lip := grid_to_iso(3.05, 6.0, -SLAB_DEPTH - 7.0)
	var ww := 11.0
	var wh := 24.0
	var wx := floorf(lip.x) - ww * 0.5
	var wy := floorf(lip.y)

	var col_deep := Color("#0B1628").lerp(Color("#1E1A2C"), m1).lerp(Color("#120E24"), m2)
	var col_mid := Color("#193052").lerp(Color("#3C2E34"), m1).lerp(Color("#2B1C48"), m2)
	var col_bright := Color("#4B729E").lerp(Color("#886852"), m1).lerp(Color("#6A4B92"), m2)
	var col_foam := Color("#88AACB").lerp(Color("#BA9C7C"), m1).lerp(Color("#9A78C2"), m2)

	# Dark wrought-iron sluice lip & recessed obsidian arch mouth
	draw_rect(Rect2(wx - 2.0, wy - 2.0, ww + 4.0, 3.0), COL_BRASS_DARK)
	draw_rect(Rect2(wx, wy - 1.5, ww, 1.2), Color(0.76, 0.60, 0.30, 0.65))
	draw_rect(Rect2(wx + 1.0, wy, ww - 2.0, wh), Color(col_deep.r, col_deep.g, col_deep.b, 0.62))
	draw_rect(Rect2(wx + 2.5, wy, ww - 5.0, wh), Color(col_mid.r, col_mid.g, col_mid.b, 0.54))

	var scroll := 0.0 if reduce_flashing else (_time * 36.0)
	for sx_i in range(4):
		var col_x := wx + 1.8 + float(sx_i) * 2.2
		var seg_off := fposmod(scroll * (0.9 + float(sx_i % 2) * 0.3) + float(sx_i) * 6.5, wh)
		var sy := floorf(wy + seg_off)
		var sh := minf(7.0, (wy + wh) - sy)
		if sh > 0.5:
			var sc := col_bright if (sx_i % 2 == 0) else col_foam
			draw_rect(Rect2(col_x, sy, 1.2, sh), Color(sc.r, sc.g, sc.b, 0.52))

	# Subtle moonlit plunge mist foam settling cleanly into the chasm river
	var pool_y := wy + wh
	var churn := 0.0 if reduce_flashing else sin(_time * 6.5)
	draw_rect(Rect2(floorf(wx - 2.0), floorf(pool_y - 1.5), ww + 4.0 + floorf(churn * 1.5), 2.5), Color(col_foam.r, col_foam.g, col_foam.b, 0.42))
	draw_rect(Rect2(floorf(wx + 1.0), floorf(pool_y + 1.5), ww - 2.0, 2.0), Color(col_bright.r, col_bright.g, col_bright.b, 0.28))


func _draw_corner_braziers() -> void:
	# 4 sculpted obsidian-and-brass corner sanctuary fire-braziers (Nano Banana 3 HD-2D sprite + soft feather glow!)
	for bi in range(BRAZIER_COORDS.size()):
		var bc: Vector2 = BRAZIER_COORDS[bi]
		var bp := grid_to_iso(bc.x, bc.y, FOUNDATION_LIFT + 0.8)
		var bx := floorf(bp.x)
		var by := floorf(bp.y)

		_draw_iso_shadow(Vector2(bx, by + 2.2), 7.5, 3.8, 0.56)
		var flick := 0.0 if reduce_flashing else sin(_time * 8.4 + float(bi) * 2.1)
		# Soft multi-step feather glow (zero hard flat circle sticker!)
		draw_circle(Vector2(bx, by - 11.0), 16.0 + flick * 1.2, Color(1.0, 0.54, 0.14, 0.055 if reduce_flashing else (0.068 + 0.015 * flick)))
		draw_circle(Vector2(bx, by - 12.0), 9.5 + flick * 0.8, Color(1.0, 0.68, 0.22, 0.085 if reduce_flashing else (0.105 + 0.02 * flick)))
		if _tex_brazier != null:
			var bw := 22.0
			var bh := 26.0
			var fy := 0.0 if reduce_flashing else (0.5 * sin(_time * 11.0 + float(bi) * 2.3))
			var tint := Color(1.0 + 0.06 * flick, 0.98 + 0.04 * flick, 0.95, 1.0)
			draw_texture_rect(_tex_brazier, Rect2(bx - bw * 0.5, by - bh + 3.0 + fy * 0.4, bw, bh), false, tint)
		else:
			draw_rect(Rect2(bx - 3.0, by - 7.5, 6.0, 6.0), Color("#1E2636"))
			draw_rect(Rect2(bx - 1.5, by - 12.0, 3.0, 3.0), Color("#FFF2C2"))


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

	var offset := _get_cell_shift_offset(idx)
	if in_shift_preview and bool(shift_preview.get("valid", false)):
		var base_push := 2.2 if reduce_camera_motion else 3.0
		var bob_amp := 0.22 if reduce_camera_motion else 0.9
		var pivot_lift := 1.2 if reduce_camera_motion else 2.0
		var pivot_amp := 0.18 if reduce_camera_motion else 0.7
		if hover_rail_row == y and hover_rail_dir != 0:
			var dir_vec := (grid_to_iso(1.0, 0.0, 0.0) - grid_to_iso(0.0, 0.0, 0.0)).normalized()
			offset += dir_vec * float(hover_rail_dir) * (base_push + bob_amp * sin(_time * 8.0))
		elif hover_pivot.x != -1:
			offset += Vector2(0.0, -pivot_lift - pivot_amp * sin(_time * 8.0))
	elif hover_cell == idx and not active_card_is_shift_mode and not active_card_dragging and not reduce_camera_motion:
		offset.y -= roundf(_hover_cell_alpha)

	var c := grid_to_iso(float(x) + 0.5, float(y) + 0.5, lift) + offset
	# Crisp ~2.4w carved basalt mortar seam between slabs (0.475 vs 0.5)
	var hw := TILE_W * 0.475
	var hh := _cur_tile_h * 0.475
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
		edge_col = COL_BRASS_ENGRAVED
	elif is_spawn:
		top_col = Color("#2C101C")
		edge_col = COL_DANGER
	elif is_goal:
		top_col = Color("#2C2216")
		edge_col = COL_BRASS

	# Stepped Cloud Shadow subtly cools slabs too so world feels 100% cohesive!
	var cloud := sample_cloud_shadow(c)
	if cloud > 0.5:
		top_col = top_col.darkened(0.16)
		side_l = side_l.darkened(0.14)
		side_r = side_r.darkened(0.14)

	var heat := maxi(sim.board.row_heat[y], sim.board.col_heat[x])
	if heat == 1:
		top_col = top_col.lerp(Color("#7C3F18"), 0.42)
		edge_col = edge_col.lerp(COL_AMBER, 0.70)
	elif heat >= 2:
		var pulse := 0.58 if reduce_flashing else (0.52 + 0.16 * (0.5 + 0.5 * sin(_time * 6.0)))
		top_col = top_col.lerp(Color("#A82222"), pulse)
		edge_col = COL_DANGER

	var is_temp_locked := sim.board.temp_lock_timers[idx] > 0.0
	if is_temp_locked:
		top_col = top_col.lerp(Color("#4E1220"), 0.56)
		edge_col = COL_DANGER

	var preview_valid_shift := false
	var preview_blocked_shift := false
	if in_shift_preview:
		if bool(shift_preview.get("valid", false)):
			preview_valid_shift = true
			top_col = top_col.lerp(Color("#1A3B48"), 0.34)
			edge_col = COL_TEAL.lerp(COL_BRASS, 0.25)
		else:
			preview_blocked_shift = true
			top_col = top_col.lerp(Color("#4A1420"), 0.42)
			edge_col = COL_DANGER

	if hover_cell == idx and not active_card_is_shift_mode:
		if active_card_dragging:
			var bcol := Color("#5EF2C4") if build_preview_ok else Color("#EF4444")
			top_col = top_col.lerp(bcol, (0.20 if build_preview_ok else 0.24) * _hover_cell_alpha)
			edge_col = edge_col.lerp(bcol, _hover_cell_alpha)
		else:
			top_col = top_col.lightened(0.14 * _hover_cell_alpha)
			edge_col = edge_col.lightened(0.30 * _hover_cell_alpha)

	if _oc_flash_cells.has(idx):
		var flash_entry: Dictionary = _oc_flash_cells[idx]
		var f := clampf(float(flash_entry["timer"]), 0.0, 1.0)
		var cell_flashed := bool(flash_entry.get("flashed", true))
		if reduce_flashing or not cell_flashed:
			top_col = top_col.lerp(COL_AMBER, f * 0.24)
			edge_col = COL_AMBER
		else:
			top_col = top_col.lerp(COL_AMBER, f * 0.36)
			edge_col = COL_OC_GOLD

	# Nano Banana 3 Textured Isometric Physical Slab (1 single draw call per slab -> razor-sharp carved obsidian & brass!)
	var slab_tex: Texture2D = _tex_slab_high if is_raised else _tex_slab_path
	var slab_top_frac: float = 0.6607 if is_raised else 0.7347
	if kind == Board6x6.SlabKind.ANCHOR_PILLAR and _tex_slab_anchor != null:
		slab_tex = _tex_slab_anchor
		slab_top_frac = 0.6607
	elif is_spawn and _tex_slab_spawn != null:
		slab_tex = _tex_slab_spawn
		slab_top_frac = 0.7451
	elif is_goal and _tex_slab_core != null:
		slab_tex = _tex_slab_core
		slab_top_frac = 0.6604

	if slab_tex != null:
		var slab_mod := Color.WHITE
		if cloud > 0.5:
			slab_mod = slab_mod.darkened(0.16)
		if heat == 1:
			slab_mod = slab_mod.lerp(Color(1.22, 0.78, 0.46), 0.52)
		elif heat >= 2:
			var h_pulse := 0.60 if reduce_flashing else (0.52 + 0.16 * (0.5 + 0.5 * sin(_time * 6.0)))
			slab_mod = slab_mod.lerp(Color(1.30, 0.44, 0.44), h_pulse)
		if is_temp_locked:
			slab_mod = slab_mod.lerp(Color(1.12, 0.42, 0.52), 0.55)
		if preview_valid_shift:
			slab_mod = slab_mod.lerp(Color(0.76, 1.15, 1.22), 0.32)
		elif preview_blocked_shift:
			slab_mod = slab_mod.lerp(Color(1.22, 0.50, 0.58), 0.45)
		elif hover_cell == idx and not active_card_is_shift_mode:
			if active_card_dragging:
				var b_tint := Color(0.84, 1.22, 1.16) if build_preview_ok else Color(1.26, 0.56, 0.56)
				slab_mod = slab_mod.lerp(b_tint, 0.34 * _hover_cell_alpha)
			else:
				slab_mod = slab_mod.lightened(0.14 * _hover_cell_alpha)
		if _oc_flash_cells.has(idx):
			var fe_oc: Dictionary = _oc_flash_cells[idx]
			var foc := clampf(float(fe_oc["timer"]), 0.0, 1.0)
			slab_mod = slab_mod.lerp(Color(1.32, 1.12, 0.68), foc * (0.28 if reduce_flashing else 0.45))

		# Align exact top diamond vertices (pt_n..pt_s, pt_w..pt_e) across ALL 3 camera pitch modes!
		var tex_w := hw * 2.04
		var tex_h := (hh * 2.04) / slab_top_frac
		var slab_rect := Rect2(c.x - tex_w * 0.5, c.y - hh * 1.02, tex_w, tex_h)
		draw_texture_rect(slab_tex, slab_rect, false, slab_mod)

		# Crisp hard-edged cast shadow onto recessed [PATH] trench slabs from adjacent elevated [HIGH] bastions!
		if not is_raised:
			var has_high_left := (x > 0 and (sim.board.kinds[Board6x6.to_idx(x - 1, y)] == Board6x6.SlabKind.FOUNDATION or sim.board.kinds[Board6x6.to_idx(x - 1, y)] == Board6x6.SlabKind.ANCHOR_PILLAR))
			var has_high_up := (y > 0 and (sim.board.kinds[Board6x6.to_idx(x, y - 1)] == Board6x6.SlabKind.FOUNDATION or sim.board.kinds[Board6x6.to_idx(x, y - 1)] == Board6x6.SlabKind.ANCHOR_PILLAR))
			if has_high_left:
				draw_colored_polygon(PackedVector2Array([pt_w, pt_n, pt_n.lerp(pt_e, 0.28), pt_w.lerp(pt_s, 0.28)]), Color(0.02, 0.025, 0.055, 0.52))
			if has_high_up:
				draw_colored_polygon(PackedVector2Array([pt_n, pt_e, pt_e.lerp(pt_s, 0.30), pt_n.lerp(pt_w, 0.30)]), Color(0.02, 0.025, 0.055, 0.46))
	else:
		# Fallback polygonal slab (only if texture missing)
		var d_vec := Vector2(0.0, depth)
		draw_colored_polygon(PackedVector2Array([pt_w, pt_s, pt_s + d_vec, pt_w + d_vec]), side_l)
		draw_colored_polygon(PackedVector2Array([pt_s, pt_e, pt_e + d_vec, pt_s + d_vec]), side_r)
		draw_colored_polygon(PackedVector2Array([pt_n, pt_e, pt_s, pt_w]), top_col)

	# Translucent Triangle Strategy-inspired valid [PATH] Vanguard deployment tile glow when dragging!
	if active_card_dragging and not active_card_is_shift_mode and String(active_card_def.get("deploy_slot", "")) == "PATH":
		if kind == Board6x6.SlabKind.PATH and sim.board.fixed_flags[idx] == 0 and sim.board.tower_ids[idx] == -1:
			var v_fill := PackedVector2Array([
				c + Vector2(0.0, -hh * 0.78),
				c + Vector2(hw * 0.78, 0.0),
				c + Vector2(0.0, hh * 0.78),
				c + Vector2(-hw * 0.78, 0.0),
			])
			draw_colored_polygon(v_fill, Color(0.24, 0.86, 0.82, 0.16))
			var v_pts := PackedVector2Array([
				c + Vector2(0.0, -hh * 0.44),
				c + Vector2(hw * 0.44, 0.0),
				c + Vector2(0.0, hh * 0.44),
				c + Vector2(-hw * 0.44, 0.0),
				c + Vector2(0.0, -hh * 0.44),
			])
			draw_polyline(v_pts, Color(0.24, 0.92, 0.86, 0.68), 1.4)

	# Valid [HIGH] deployment highlight inlay when dragging a High-Ground Legend!
	if kind == Board6x6.SlabKind.FOUNDATION and sim.board.tower_ids[idx] == -1:
		var is_valid_high := active_card_dragging and not active_card_is_shift_mode and String(active_card_def.get("deploy_slot", "")) == "HIGH"
		if is_valid_high:
			var h_fill := PackedVector2Array([
				c + Vector2(0.0, -hh * 0.80),
				c + Vector2(hw * 0.80, 0.0),
				c + Vector2(0.0, hh * 0.80),
				c + Vector2(-hw * 0.80, 0.0),
			])
			draw_colored_polygon(h_fill, Color(0.24, 0.72, 0.95, 0.18))
			var inner_pts := PackedVector2Array([
				c + Vector2(0.0, -hh * 0.44),
				c + Vector2(hw * 0.44, 0.0),
				c + Vector2(0.0, hh * 0.44),
				c + Vector2(-hw * 0.44, 0.0),
				c + Vector2(0.0, -hh * 0.44),
			])
			draw_polyline(inner_pts, Color(0.45, 0.90, 0.96, 0.82), 1.4)

	# Molten Ember Veins on Heated / Overheated axes
	if heat >= 1:
		var vein_col := COL_AMBER if heat == 1 else Color(1.0, 0.35, 0.18, 0.95)
		draw_line(c + Vector2(-hw * 0.44, -hh * 0.1), c + Vector2(0.0, hh * 0.16), vein_col, 1.5)
		draw_line(c + Vector2(0.0, hh * 0.16), c + Vector2(hw * 0.40, -hh * 0.18), vein_col, 1.5)

	# Slab Runes (Oil / Haste)
	if rune == Board6x6.SlabRune.OIL:
		var oil_pts := PackedVector2Array()
		for k in range(12):
			var a := float(k) / 12.0 * TAU
			oil_pts.append(c + Vector2(cos(a) * 14.0, sin(a) * 6.5))
		draw_colored_polygon(oil_pts, Color(0.10, 0.07, 0.16, 0.90))
		draw_polyline(oil_pts, Color(0.92, 0.58, 0.22, 0.85), 1.5)
	elif rune == Board6x6.SlabRune.HASTE:
		# Subtle jade-emerald tailwind diamond rune (distinct color & geometry from antique-brass enemy path arrows!)
		var h_pts := PackedVector2Array([
			c + Vector2(0.0, -5.2),
			c + Vector2(8.5, 0.0),
			c + Vector2(0.0, 5.2),
			c + Vector2(-8.5, 0.0),
			c + Vector2(0.0, -5.2),
		])
		draw_colored_polygon(h_pts.slice(0, 4), Color(0.18, 0.72, 0.62, 0.16))
		draw_polyline(h_pts, Color(0.36, 0.90, 0.78, 0.72), 1.3)
		draw_line(c + Vector2(-3.5, 0.0), c + Vector2(3.5, 0.0), Color(0.68, 0.98, 0.90, 0.80), 1.2)

	# Spawn Portal Arcane Crimson-Violet Breach Seal on floor
	if is_spawn:
		var pulse := 0.88 if reduce_flashing else (0.86 + 0.14 * sin(_time * 4.8))
		var rpts := PackedVector2Array()
		for k in range(17):
			var a := float(k) / 16.0 * TAU + _time * 1.4
			rpts.append(c + Vector2(cos(a) * 16.0 * pulse, sin(a) * 7.4 * pulse))
		draw_colored_polygon(rpts.slice(0, 16), Color(0.58, 0.14, 0.42, 0.22))
		draw_polyline(rpts, Color("#C42B48").lerp(COL_AETHER_RUNE, 0.35), 1.8)
		draw_circle(c, 4.4 * pulse, Color(0.86, 0.26, 0.52, 0.95))
		draw_circle(c, 2.0 * pulse, Color(1.0, 0.80, 0.92, 0.92))

	# Triangle Strategy-style recessed translucent shift-state inlay + directional stone chevron (color + shape cue!)
	if preview_valid_shift:
		var inlay_pts := PackedVector2Array([
			c + Vector2(0.0, -hh * 0.80),
			c + Vector2(hw * 0.80, 0.0),
			c + Vector2(0.0, hh * 0.80),
			c + Vector2(-hw * 0.80, 0.0),
		])
		draw_colored_polygon(inlay_pts, Color(0.22, 0.78, 0.78, 0.16))
		if hover_rail_row == y and hover_rail_dir != 0 and sim.board.tower_ids[idx] == -1:
			var s_dir := (grid_to_iso(1.0, 0.0, 0.0) - grid_to_iso(0.0, 0.0, 0.0)).normalized() * float(hover_rail_dir)
			var s_perp := Vector2(-s_dir.y, s_dir.x)
			draw_polyline(PackedVector2Array([
				c - s_dir * 3.5 + s_perp * 3.8,
				c + s_dir * 3.5,
				c - s_dir * 3.5 - s_perp * 3.8,
			]), Color(0.86, 0.76, 0.48, 0.68), 1.4)
	elif preview_blocked_shift:
		var blk_pts := PackedVector2Array([
			c + Vector2(0.0, -hh * 0.80),
			c + Vector2(hw * 0.80, 0.0),
			c + Vector2(0.0, hh * 0.80),
			c + Vector2(-hw * 0.80, 0.0),
		])
		draw_colored_polygon(blk_pts, Color(0.76, 0.14, 0.24, 0.22))
		draw_line(c + Vector2(-5.0, -2.5), c + Vector2(5.0, 2.5), Color(0.95, 0.48, 0.54, 0.72), 1.4)
		draw_line(c + Vector2(5.0, -2.5), c + Vector2(-5.0, 2.5), Color(0.95, 0.48, 0.54, 0.72), 1.4)

	# Carved Crimson-Iron Clamp Seal on Boss / Temp-Locked Slabs (unmistakable locked silhouette!)
	if is_temp_locked:
		var lc_pts := PackedVector2Array([
			c + Vector2(0.0, -hh * 0.72),
			c + Vector2(hw * 0.72, 0.0),
			c + Vector2(0.0, hh * 0.72),
			c + Vector2(-hw * 0.72, 0.0),
			c + Vector2(0.0, -hh * 0.72),
		])
		draw_polyline(lc_pts, Color(0.86, 0.22, 0.30, 0.82), 1.6)
		draw_line(pt_w.lerp(c, 0.28), pt_e.lerp(c, 0.28), Color(0.10, 0.04, 0.06, 0.85), 3.4)
		draw_line(pt_n.lerp(c, 0.28), pt_s.lerp(c, 0.28), Color(0.10, 0.04, 0.06, 0.85), 3.4)
		draw_line(pt_w.lerp(c, 0.30), pt_e.lerp(c, 0.30), Color("#D63448"), 1.6)
		draw_line(pt_n.lerp(c, 0.30), pt_s.lerp(c, 0.30), Color("#D63448"), 1.6)
		draw_rect(Rect2(floorf(c.x) - 3.0, floorf(c.y) - 2.5, 6.0, 5.0), Color("#2A1219"))
		draw_rect(Rect2(floorf(c.x) - 1.5, floorf(c.y) - 1.2, 3.0, 2.5), COL_BRASS)


func _draw_live_enemy_path() -> void:
	var path := sim.current_path
	if path.size() < 2:
		return
	# Inlaid antique-brass & warm amber directional floor chevrons (Golden Gameplay Screen Plate 7!)
	var pts := PackedVector2Array()
	for ci in path:
		var c_idx := int(ci)
		pts.append(cell_center_iso(c_idx, false) + _get_cell_shift_offset(c_idx) + Vector2(0.0, -0.6))

	# Draw recessed warm floor guide only between non-wrapped adjacent segments (fixes X-loop artifact D22!)
	for i in range(pts.size() - 1):
		var a := pts[i]
		var b := pts[i + 1]
		if a.distance_to(b) > TILE_W * 1.15:
			continue
		draw_line(a, b, Color(0.76, 0.52, 0.20, 0.24), 3.2)
		draw_line(a, b, Color(0.95, 0.76, 0.38, 0.52), 1.2)
		var dir := (b - a).normalized()
		var perp := Vector2(-dir.y, dir.x)
		# Crisp inlaid double-chevron stone arrow gliding smoothly along the floor groove
		var frac := 0.52 if reduce_flashing else fposmod(_time * 0.85 + float(i) * 0.23, 0.78) + 0.11
		var pos := a.lerp(b, frac)
		var col_chev := Color(0.96, 0.80, 0.44, 0.86)
		draw_polyline(PackedVector2Array([
			pos - dir * 2.8 + perp * 3.4,
			pos + dir * 2.8,
			pos - dir * 2.8 - perp * 3.4,
		]), Color(0.06, 0.05, 0.04, 0.72), 2.8)
		draw_polyline(PackedVector2Array([
			pos - dir * 2.8 + perp * 3.4,
			pos + dir * 2.8,
			pos - dir * 2.8 - perp * 3.4,
		]), col_chev, 1.5)


func _draw_entity_ground_shadows_and_auras() -> void:
	# Grounded 45° directional drop shadows matching upper-left moonlit key light!
	# Landmark shadows (Anchor Keystone & Core Sanctum)
	var anc_idx := Board6x6.to_idx(Board6x6.ANCHOR_CELL.x, Board6x6.ANCHOR_CELL.y)
	var anc_p := cell_center_iso(anc_idx, true)
	_draw_directional_drop_shadow(anc_p + Vector2(0.0, 3.0), 14.0, 6.8, 7.0, 3.5, 0.56)
	var core_idx := Board6x6.to_idx(Board6x6.GOAL_CELL.x, Board6x6.GOAL_CELL.y)
	var core_p := cell_center_iso(core_idx, false)
	_draw_directional_drop_shadow(core_p + Vector2(0.0, 2.2), 12.0, 5.8, 7.5, 3.6, 0.48)

	for tid in sim.towers.keys():
		var tower: Dictionary = sim.towers[tid]
		var c_idx := int(tower["cell_idx"])
		var is_path_v := String(tower.get("deploy_slot", "HIGH")) == "PATH"
		var pos := cell_center_iso(c_idx, not is_path_v) + _get_cell_shift_offset(c_idx)
		var level := int(tower["level"])
		var is_oc := float(tower["overclock_timer"]) > 0.0
		_draw_directional_drop_shadow(pos + Vector2(0.0, 2.2), 12.8, 6.2, 7.0, 3.4, 0.58)

		if is_path_v:
			var vcol := Color(String(tower["color"]))
			var vpts := PackedVector2Array()
			for k in range(21):
				var a := float(k) / 20.0 * TAU
				vpts.append(pos + Vector2(cos(a) * 16.5, sin(a) * 8.0))
			draw_polyline(vpts, Color(vcol.r, vcol.g, vcol.b, 0.78), 1.8)

		if is_oc:
			var p := 0.94 if reduce_flashing else (0.90 + 0.08 * sin(_time * 7.5))
			if _tex_oc_sigil != null:
				var sw := 40.0 * p
				var sh := 20.0 * p
				# Restrained floor rune alpha so Legend silhouettes stay razor-clear (fixes D15 whiteout!)
				var oc_tint := Color(0.96, 0.84, 0.54, 0.32 if reduce_flashing else 0.42)
				draw_texture_rect(_tex_oc_sigil, Rect2(pos.x - sw * 0.5, pos.y - sh * 0.5, sw, sh), false, oc_tint)
			else:
				var aura := PackedVector2Array()
				for k in range(21):
					var a := float(k) / 20.0 * TAU
					aura.append(pos + Vector2(cos(a) * 18.5 * p, sin(a) * 9.0 * p))
				draw_colored_polygon(aura, Color(1.0, 0.72, 0.18, 0.14 if reduce_flashing else 0.20))
				draw_polyline(aura, COL_AMBER if reduce_flashing else COL_OC_GOLD, 1.8)

		if level == 2:
			var elem_c := Color(String(tower.get("color", "#2EE6D6")))
			var cos_a := Color("#6BCBFF") if reduce_flashing else Color("#6BCBFF").lerp(Color("#C084FC"), 0.5 + 0.5 * sin(_time * 2.6 + float(tid)))
			var r2_pts := PackedVector2Array()
			for k in range(21):
				var a := float(k) / 20.0 * TAU
				r2_pts.append(pos + Vector2(cos(a) * 16.8, sin(a) * 8.2))
			draw_colored_polygon(r2_pts.slice(0, 20), Color(cos_a.r, cos_a.g, cos_a.b, 0.12 if reduce_flashing else 0.18))
			draw_polyline(r2_pts, Color(cos_a.r, cos_a.g, cos_a.b, 0.72), 1.6)
			var base_ang := float(tid) * 1.3 if reduce_flashing else (_time * 2.4 + float(tid) * 1.3)
			for mi in range(2):
				var ma := base_ang + float(mi) * PI
				var mp := pos + Vector2(cos(ma) * 17.5, sin(ma) * 8.5)
				draw_rect(Rect2(floorf(mp.x) - 1.5, floorf(mp.y) - 1.5, 3.0, 3.0), elem_c)
				draw_rect(Rect2(floorf(mp.x), floorf(mp.y), 1.5, 1.5), Color(1.0, 1.0, 1.0, 0.85))
		elif level >= 3:
			var elem_c3 := Color(String(tower.get("color", "#FF9E2C")))
			var prism_t := 0.5 if reduce_flashing else (0.5 + 0.5 * sin(_time * 3.8 + float(tid)))
			var inner_c := elem_c3.lerp(Color("#C084FC"), prism_t * 0.45)
			var outer_c := Color("#D8A646") if reduce_flashing else Color("#FFE28A").lerp(COL_AMBER, prism_t * 0.55)
			var r3_in := PackedVector2Array()
			var r3_out := PackedVector2Array()
			for k in range(25):
				var a := float(k) / 24.0 * TAU
				r3_in.append(pos + Vector2(cos(a) * 15.6, sin(a) * 7.6))
				r3_out.append(pos + Vector2(cos(a) * 20.5, sin(a) * 10.0))
			draw_colored_polygon(r3_out.slice(0, 24), Color(outer_c.r, outer_c.g, outer_c.b, 0.14 if reduce_flashing else 0.22))
			draw_polyline(r3_in, Color(inner_c.r, inner_c.g, inner_c.b, 0.88), 1.6)
			draw_polyline(r3_out, Color(outer_c.r, outer_c.g, outer_c.b, 0.92), 1.8)
			var base_ang3 := float(tid) * 0.9 if reduce_flashing else (_time * 3.0 + float(tid) * 0.9)
			for mi in range(3):
				var ma := base_ang3 + float(mi) * (TAU / 3.0)
				var mp := pos + Vector2(cos(ma) * 20.8, sin(ma) * 10.2)
				var mc := Color("#FFE28A") if mi == 0 else (elem_c3 if mi == 1 else Color("#A5F3FC"))
				draw_rect(Rect2(floorf(mp.x) - 2.2, floorf(mp.y) - 2.2, 4.5, 4.5), Color(0.05, 0.06, 0.09, 0.65))
				draw_rect(Rect2(floorf(mp.x) - 1.5, floorf(mp.y) - 1.5, 3.0, 3.0), mc)
				draw_rect(Rect2(floorf(mp.x), floorf(mp.y), 1.5, 1.5), Color.WHITE)

	# Localized Marvel-Snap Style Card Slam Rune Impact Sigil (strictly local to deployed slab!)
	if _tex_oc_sigil != null:
		for cs in _card_slam_sigils:
			var t_cs := clampf(float(cs["age"]) / maxf(0.01, float(cs["life"])), 0.0, 1.0)
			var ease_cs := 1.0 - pow(1.0 - t_cs, 3.0)
			var rad_cs := lerpf(12.0, float(cs["max_r"]), ease_cs)
			var col_cs: Color = cs["color"]
			var a_cs := (1.0 - t_cs * t_cs) * (0.35 if reduce_flashing else 0.85)
			var pos_cs: Vector2 = cs["pos"]
			draw_texture_rect(_tex_oc_sigil, Rect2(pos_cs.x - rad_cs, pos_cs.y - rad_cs * 0.50, rad_cs * 2.0, rad_cs), false, Color(col_cs.r, col_cs.g, col_cs.b, a_cs))

	for enemy in sim.enemies:
		if not bool(enemy["alive"]):
			continue
		var shift_off := _get_enemy_shift_offset(enemy)
		var pos := grid_to_iso(float(enemy["fx"]), float(enemy["fy"]), 1.0) + shift_off
		var is_boss := bool(enemy["is_boss"])
		_draw_directional_drop_shadow(pos + Vector2(0.0, 2.2), 15.5 if is_boss else 8.8, 7.6 if is_boss else 4.3, 9.5 if is_boss else 5.8, 4.6 if is_boss else 2.8, 0.60 if is_boss else 0.54)

		var aura_r := float(enemy.get("shield_aura_radius", 0.0))
		if aura_r > 0.0:
			# Restrained translucent sage-brass ward ring (replaces giant harsh 1px neon-teal hexagons D16!)
			var pulse_a := 0.75 if reduce_flashing else (0.65 + 0.25 * sin(_time * 3.4 + float(enemy["id"])))
			var ring_pts := PackedVector2Array()
			for k in range(25):
				var ang := float(k) * (TAU / 24.0)
				ring_pts.append(grid_to_iso(float(enemy["fx"]) + cos(ang) * aura_r, float(enemy["fy"]) + sin(ang) * aura_r, 1.0) + shift_off)
			draw_colored_polygon(ring_pts.slice(0, 24), Color(0.24, 0.74, 0.72, 0.055 * pulse_a))
			draw_polyline(ring_pts, Color(0.42, 0.84, 0.80, 0.28 * pulse_a), 1.2)
			var inner_pts := PackedVector2Array()
			for k in range(17):
				var ang := float(k) * (TAU / 16.0)
				inner_pts.append(pos + Vector2(cos(ang) * 14.0, sin(ang) * 6.8))
			draw_polyline(inner_pts, Color(0.68, 0.92, 0.88, 0.45 * pulse_a), 1.2)
		elif float(enemy.get("aura_armor", 0.0)) > 0.0:
			var s_pts := PackedVector2Array()
			for k in range(13):
				var ang := float(k) * (TAU / 12.0)
				s_pts.append(pos + Vector2(cos(ang) * 11.5, sin(ang) * 5.6))
			draw_polyline(s_pts, Color(0.45, 0.88, 0.82, 0.42), 1.2)


func _draw_iso_shadow(pos: Vector2, rx: float, ry: float, alpha: float) -> void:
	var pts := PackedVector2Array()
	for k in range(12):
		var a := float(k) / 12.0 * TAU
		pts.append(pos + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, Color(0.03, 0.06, 0.08, alpha))


func _draw_directional_drop_shadow(pos: Vector2, rx: float, ry: float, cast_x: float, cast_y: float, alpha: float) -> void:
	# Soft angled 45° cast shadow stretching down-right from upper-left key light (Thronefall grounding!)
	var cast_center := pos + Vector2(cast_x, cast_y)
	var cast_pts := PackedVector2Array()
	for k in range(12):
		var a := float(k) / 12.0 * TAU
		var ca := cos(a)
		var sa := sin(a)
		cast_pts.append(cast_center + Vector2(ca * rx * 0.92 + sa * 1.4, sa * ry * 0.88))
	draw_colored_polygon(cast_pts, Color(0.02, 0.04, 0.08, alpha * 0.56))
	# Grounded contact core directly beneath feet/trunk
	_draw_iso_shadow(pos, rx * 0.82, ry * 0.82, alpha * 0.82)


func _eval_shift_curve_pt(a: Vector2, ctrl: Vector2, b: Vector2, t: float) -> Vector2:
	var u := 1.0 - t
	return u * u * a + 2.0 * u * t * ctrl + t * t * b


func _draw_shift_destination_ghosts() -> void:
	if not active_card_is_shift_mode or shift_preview.is_empty():
		return
	if not bool(shift_preview.get("valid", false)):
		return
	var remap: Dictionary = shift_preview.get("cell_remap", {})
	if remap.is_empty():
		return
	var wrapped_map: Dictionary = shift_preview.get("wrapped_old_cells", {})
	var is_pivot := (hover_pivot.x != -1)
	var pivot_ctr := get_pivot_handle_pos(hover_pivot.x, hover_pivot.y) if is_pivot else Vector2.ZERO
	var pulse := 0.78 if (reduce_flashing or reduce_camera_motion) else (0.55 + 0.45 * sin(_time * 9.0))
	var hw := TILE_W * 0.43
	var hh := _cur_tile_h * 0.43

	for old_k in remap.keys():
		var from_idx := int(old_k)
		var to_idx := int(remap[old_k])
		if from_idx < 0 or from_idx >= Board6x6.CELL_COUNT or to_idx < 0 or to_idx >= Board6x6.CELL_COUNT:
			continue
		var tid := int(sim.board.tower_ids[from_idx])
		if tid == -1 or not sim.towers.has(tid):
			continue
		var tower: Dictionary = sim.towers[tid]
		var is_path_v := String(tower.get("deploy_slot", "HIGH")) == "PATH"
		var elev := 0.4 if is_path_v else (FOUNDATION_LIFT + 0.4)
		var fc := Board6x6.from_idx(from_idx)
		var tc := Board6x6.from_idx(to_idx)
		var p_from := grid_to_iso(float(fc.x) + 0.5, float(fc.y) + 0.5, elev)
		var p_to := grid_to_iso(float(tc.x) + 0.5, float(tc.y) + 0.5, elev)
		var elem_col := Color(String(tower.get("color", "#2EE6D6")))
		var is_wrapped := wrapped_map.has(from_idx)

		# Curve control point: graceful upward arc on wrap-around, outward swirl on PIVOT_2X2, slight lift on slide
		var mid := (p_from + p_to) * 0.5
		var ctrl := mid + Vector2(0.0, -28.0 if is_wrapped else -7.5)
		if is_pivot:
			var out_dir := (mid - pivot_ctr)
			if out_dir.length() > 0.1:
				ctrl = mid + out_dir.normalized() * 11.0 + Vector2(0.0, -5.5)

		# Pulsing ghost landing diamond + subtle silhouette marker on exact destination tile
		var d_pts := PackedVector2Array([
			p_to + Vector2(0.0, -hh),
			p_to + Vector2(hw, 0.0),
			p_to + Vector2(0.0, hh),
			p_to + Vector2(-hw, 0.0),
		])
		draw_colored_polygon(d_pts, Color(elem_col.r, elem_col.g, elem_col.b, 0.20 + 0.14 * pulse))
		var d_loop := d_pts.duplicate()
		d_loop.append(d_pts[0])
		draw_polyline(d_loop, elem_col.lerp(COL_OC_GOLD, 0.25 + 0.35 * pulse), 2.0)

		# Crisp pixel silhouette marker inside landing diamond
		var tx := floorf(p_to.x)
		var ty := floorf(p_to.y)
		if is_path_v:
			# Shield silhouette for [PATH] Vanguard
			draw_colored_polygon(PackedVector2Array([
				p_to + Vector2(0.0, -8.0),
				p_to + Vector2(6.5, -4.0),
				p_to + Vector2(4.8, 3.2),
				p_to + Vector2(0.0, 6.2),
				p_to + Vector2(-4.8, 3.2),
				p_to + Vector2(-6.5, -4.0),
			]), Color(elem_col.r, elem_col.g, elem_col.b, 0.62))
		else:
			# Slender spire marker for [HIGH] Legend
			draw_colored_polygon(PackedVector2Array([
				p_to + Vector2(0.0, -8.5),
				p_to + Vector2(4.8, -1.6),
				p_to + Vector2(0.0, 4.8),
				p_to + Vector2(-4.8, -1.6),
			]), Color(elem_col.r, elem_col.g, elem_col.b, 0.62))
		draw_rect(Rect2(tx - 1.5, ty - 2.2, 3.0, 3.0), Color(1.0, 1.0, 1.0, 0.72))

		# Refined flowing trajectory arc from origin to destination (clean obsidian backing + subtle element core)
		const SEGS := 12
		var curve_pts := PackedVector2Array()
		for s in range(SEGS + 1):
			curve_pts.append(_eval_shift_curve_pt(p_from, ctrl, p_to, float(s) / float(SEGS)))
		draw_polyline(curve_pts, Color(0.03, 0.04, 0.08, 0.56), 3.6)
		draw_polyline(curve_pts, Color(elem_col.r, elem_col.g, elem_col.b, 0.84), 1.6)

		# Subtle traveling antique-gold pip + crisp arrowhead near destination
		var dot_t := 0.55 if reduce_flashing else fposmod(_time * 1.6 + float(from_idx) * 0.17, 0.88) + 0.06
		var dot_p := _eval_shift_curve_pt(p_from, ctrl, p_to, dot_t)
		draw_rect(Rect2(floorf(dot_p.x) - 1.5, floorf(dot_p.y) - 1.5, 3.0, 3.0), COL_OC_GOLD)

		var arr_tip := _eval_shift_curve_pt(p_from, ctrl, p_to, 0.84)
		var arr_prev := _eval_shift_curve_pt(p_from, ctrl, p_to, 0.68)
		var arr_dir := (arr_tip - arr_prev).normalized()
		var arr_perp := Vector2(-arr_dir.y, arr_dir.x)
		draw_colored_polygon(PackedVector2Array([
			arr_tip + arr_dir * 3.0,
			arr_tip - arr_dir * 3.6 + arr_perp * 3.4,
			arr_tip - arr_dir * 3.6 - arr_perp * 3.4,
		]), COL_OC_GOLD)

		if is_path_v:
			var drag_count := 0
			for enemy in sim.enemies:
				if bool(enemy["alive"]) and int(enemy.get("blocked_by_tid", -1)) == tid:
					drag_count += 1
			if drag_count > 0:
				var perp_off := arr_perp * 8.0
				var c_a := p_from + perp_off
				var c_m := ctrl + perp_off
				var c_b := p_to + perp_off
				var chev_count := mini(3, 1 + drag_count)
				for ci in range(chev_count):
					var ct := 0.35 + float(ci) * 0.22 if reduce_flashing else fposmod(_time * 1.65 + float(ci) / float(chev_count), 0.92)
					var cp := _eval_shift_curve_pt(c_a, c_m, c_b, ct)
					var cp2 := _eval_shift_curve_pt(c_a, c_m, c_b, minf(1.0, ct + 0.08))
					var cd := (cp2 - cp).normalized()
					var cp_n := Vector2(-cd.y, cd.x)
					draw_polyline(PackedVector2Array([
						cp - cd * 3.5 + cp_n * 4.2,
						cp + cd * 2.8,
						cp - cd * 3.5 - cp_n * 4.2,
					]), COL_AMBER.lerp(COL_OC_GOLD, pulse * 0.45), 2.2)
				# Subtle amber drag ring encircling the Vanguard's landing tile
				var drag_ring := PackedVector2Array()
				for k in range(17):
					var a := float(k) / 16.0 * TAU
					drag_ring.append(p_to + Vector2(cos(a) * 19.5, sin(a) * 9.5))
				draw_polyline(drag_ring, Color(COL_AMBER.r, COL_AMBER.g, COL_AMBER.b, 0.85), 1.8)

	# 3. Unified Vespera Arcane-Violet & Burnished-Gold Overclock Triad Resonance (single clean board-plane layer!)
	if bool(shift_preview.get("will_overclock", false)):
		var oc_cells: PackedInt32Array = shift_preview.get("overclock_cells", PackedInt32Array())
		if oc_cells.size() >= 2:
			var nodes: Array[Vector2] = []
			for ci in oc_cells:
				var cc := Board6x6.from_idx(int(ci))
				nodes.append(grid_to_iso(float(cc.x) + 0.5, float(cc.y) + 0.5, FOUNDATION_LIFT + 1.0))
			for i in range(nodes.size()):
				for j in range(i + 1, nodes.size()):
					var na := nodes[i]
					var nb := nodes[j]
					draw_line(na, nb, Color(0.62, 0.30, 0.88, 0.30 + 0.14 * pulse), 4.2)
					draw_line(na, nb, Color(0.92, 0.76, 0.42, 0.88), 1.5)
					if not reduce_flashing:
						var sp := na.lerp(nb, fposmod(_time * 1.3 + float(i + j) * 0.33, 1.0))
						draw_rect(Rect2(floorf(sp.x) - 1.5, floorf(sp.y) - 1.5, 3.0, 3.0), COL_OC_GOLD)
			for np in nodes:
				var npts := PackedVector2Array([
					np + Vector2(0.0, -7.0),
					np + Vector2(10.5, 0.0),
					np + Vector2(0.0, 7.0),
					np + Vector2(-10.5, 0.0),
				])
				draw_colored_polygon(npts, Color(0.62, 0.30, 0.88, 0.22 + 0.12 * pulse))
				var nloop := npts.duplicate()
				nloop.append(npts[0])
				draw_polyline(nloop, Color("#E8C97A"), 1.5)
				draw_rect(Rect2(floorf(np.x) - 1.5, floorf(np.y) - 1.5, 3.0, 3.0), COL_OC_GOLD)


func _draw_foreground_overlay(canvas: CanvasItem) -> void:
	if sim == null:
		return

	# 1. Ground-Plane Conduit & Overclock Resonance Filaments (kept at feet y=-2.5 so Legend silhouettes NEVER whiteout D15!)
	for link in sim.passive_links:
		var a_cell := int(link["a_cell"])
		var b_cell := int(link["b_cell"])
		var pa := cell_center_iso(a_cell, true) + _get_cell_shift_offset(a_cell) + Vector2(0.0, -2.5)
		var pb := cell_center_iso(b_cell, true) + _get_cell_shift_offset(b_cell) + Vector2(0.0, -2.5)
		var tid_a := int(link["a_tid"])
		var tid_b := int(link["b_tid"])
		var both_oc := sim.towers.has(tid_a) and sim.towers.has(tid_b) \
			and float(sim.towers[tid_a]["overclock_timer"]) > 0.0 \
			and float(sim.towers[tid_b]["overclock_timer"]) > 0.0
		if both_oc:
			canvas.draw_line(pa, pb, Color(0.68, 0.34, 0.92, 0.28), 3.4)
			canvas.draw_line(pa, pb, Color(0.95, 0.80, 0.44, 0.72), 1.3)
			if not reduce_flashing:
				var spark_p := pa.lerp(pb, fposmod(_time * 1.4, 1.0))
				canvas.draw_circle(spark_p, 2.0, COL_OC_GOLD)
		else:
			canvas.draw_line(pa, pb, Color(0.28, 0.74, 0.78, 0.22), 2.4)
			canvas.draw_line(pa, pb, Color(0.74, 0.94, 0.92, 0.56), 1.1)
			var mid := pa.lerp(pb, fposmod(_time * 0.85, 1.0))
			canvas.draw_circle(mid, 1.4, COL_OC_GOLD)

	# 2. Row Magma Sweep Blasts
	for row_blast in _row_blast_flashes:
		var r := int(row_blast["row"])
		var a := clampf(float(row_blast["timer"]) / 0.48, 0.0, 1.0)
		var rb_flashed := bool(row_blast.get("flashed", true))
		var p0 := grid_to_iso(0.0, float(r) + 0.5, 4.5)
		var p1 := grid_to_iso(6.0, float(r) + 0.5, 4.5)
		if reduce_flashing:
			var calm_a := minf(REDUCED_FLASH_ALPHA_CAP, a * REDUCED_FLASH_ALPHA_CAP)
			canvas.draw_line(p0, p1, Color(0.76, 0.31, 0.09, calm_a), 12.5 * a)
			canvas.draw_line(p0, p1, Color(0.90, 0.52, 0.16, calm_a), 4.4 * a)
		elif not rb_flashed:
			var capped_a := a * 0.42
			canvas.draw_line(p0, p1, Color(0.88, 0.38, 0.12, capped_a * 0.85), 12.5 * a)
			canvas.draw_line(p0, p1, Color(0.95, 0.62, 0.22, capped_a), 4.4 * a)
		else:
			canvas.draw_line(p0, p1, Color(1.0, 0.46, 0.14, a * 0.80), 14.0 * a)
			canvas.draw_line(p0, p1, Color(1.0, 0.94, 0.66, a * 0.96), 5.2 * a)

	# 3. Pixel Shockwave Rings & Rift Stalker Phase-Blink Trails
	for trail in _phase_blink_trails:
		var tt := clampf(float(trail["age"]) / maxf(0.01, float(trail["life"])), 0.0, 1.0)
		var pa := grid_to_iso(float(trail["from_fx"]), float(trail["from_fy"]), 8.0)
		var pb := grid_to_iso(float(trail["to_fx"]), float(trail["to_fy"]), 8.0)
		var aa := (1.0 - tt)
		canvas.draw_line(pa, pb, Color(0.85, 0.27, 0.94, aa * 0.52), 5.5 * aa)
		canvas.draw_line(pa, pb, Color(0.99, 0.82, 0.97, aa * 0.92), 2.0)

	var ring_peak_a := REDUCED_FLASH_ALPHA_CAP if reduce_flashing else 0.88
	for ring in _water_rings:
		var t := clampf(float(ring["age"]) / maxf(0.01, float(ring["life"])), 0.0, 1.0)
		var rad := lerpf(6.0, float(ring["max_r"]), 1.0 - pow(1.0 - t, 2.8))
		var col: Color = ring["color"]
		col.a = (1.0 - t) * ring_peak_a
		var center: Vector2 = ring["pos"]
		var rpts := PackedVector2Array()
		for k in range(25):
			var ang := float(k) / 24.0 * TAU
			rpts.append(center + Vector2(cos(ang) * rad, sin(ang) * rad * 0.48))
		canvas.draw_polyline(rpts, col, maxf(1.4, 3.2 * (1.0 - t)))

	# 4. Pixel Projectiles (3-segment tapered trails + Chain Lightning), Muzzle Flashes & 6-Element Signatures!
	_draw_projectiles(canvas)
	_draw_muzzle_flashes(canvas)
	_draw_frozen_ice_cages(canvas)
	_draw_element_attack_vfx(canvas)

	# 5. Awakening Gems, Targeting Mode Badges, Vanguard HP & Block Pips, Enemy Mini HP Bars
	for tid in sim.towers.keys():
		var tower: Dictionary = sim.towers[tid]
		var t_cell := int(tower["cell_idx"])
		var is_path_v := String(tower.get("deploy_slot", tower.get("placement", "HIGH"))) == "PATH"
		var pos := cell_center_iso(t_cell, not is_path_v) + _get_cell_shift_offset(t_cell)
		var level := int(tower["level"])
		var is_oc := float(tower["overclock_timer"]) > 0.0
		var y_gem := pos.y - (53.0 if not xray_slices_enabled else 72.0)
		for lv_i in range(level):
			if level == 1 and not is_oc:
				break # Keep Lv1 Legend faces/silhouettes 100% crisp & uncluttered; show gems on Awaken Lv2/Lv3 or Overclock!
			var gx := floorf(pos.x + (float(lv_i) - float(level - 1) * 0.5) * 6.5)
			canvas.draw_rect(Rect2(gx - 2.5, y_gem - 2.5, 5.0, 5.0), Color("#0E1117"))
			var gcol := Color("#FFE28A") if int(tower.get("finish_tier", 0)) == 4 else (COL_OC_GOLD if is_oc else (Color("#E0AAFF") if level >= 3 else COL_AMBER))
			canvas.draw_rect(Rect2(gx - 1.5, y_gem - 1.5, 3.0, 3.0), gcol)

		if level >= 3:
			var cr_x := floorf(pos.x)
			var cr_y := floorf(y_gem - 8.5)
			canvas.draw_rect(Rect2(cr_x - 4.5, cr_y - 1.5, 10.0, 6.0), Color(0.05, 0.06, 0.09, 0.85))
			canvas.draw_rect(Rect2(cr_x - 3.0, cr_y + 1.5, 7.0, 2.2), Color("#D8A646"))
			canvas.draw_rect(Rect2(cr_x - 3.0, cr_y, 1.5, 1.5), Color("#FFE28A"))
			canvas.draw_rect(Rect2(cr_x, cr_y - 1.5, 1.5, 3.0), Color("#FFF6CC"))
			canvas.draw_rect(Rect2(cr_x + 2.5, cr_y, 1.5, 1.5), Color("#FFE28A"))

		var badge_y := y_gem - (17.0 if level >= 3 else 11.0)
		_draw_targeting_badge(canvas, pos, badge_y, int(tid), tower)
		if is_path_v or int(tower.get("block_cap", 0)) > 0:
			_draw_vanguard_status(canvas, pos, tower)

	for enemy in sim.enemies:
		if not bool(enemy["alive"]):
			continue
		var pos := grid_to_iso(float(enemy["fx"]), float(enemy["fy"]), 1.0) + _get_enemy_shift_offset(enemy)
		var is_boss := bool(enemy["is_boss"])
		var hp_w := 30.0 if is_boss else 17.0
		var hp_h := 3.0
		var hp_y := floorf(pos.y - ((56.0 if not xray_slices_enabled else 62.0) if is_boss else (36.0 if not xray_slices_enabled else 40.0)))
		var hp_ratio := clampf(float(enemy["hp"]) / maxf(1.0, float(enemy["max_hp"])), 0.0, 1.0)
		canvas.draw_rect(Rect2(floor(pos.x - hp_w * 0.5) - 1.5, hp_y - 1.5, hp_w + 3.0, hp_h + 3.0), Color(0.05, 0.06, 0.09, 0.92))
		canvas.draw_rect(Rect2(floor(pos.x - hp_w * 0.5), hp_y, ceil(hp_w * hp_ratio), hp_h), COL_AMBER if is_boss else COL_DANGER)
		var pip_x := floorf(pos.x + hp_w * 0.5) + 3.0
		if float(enemy.get("aura_armor", 0.0)) > 0.0:
			canvas.draw_rect(Rect2(pip_x, hp_y - 0.5, 4.0, 4.0), Color("#2EE6D6"))
			pip_x += 5.5
		if float(enemy.get("armor", 0.0)) < 0.0:
			canvas.draw_rect(Rect2(pip_x, hp_y - 0.5, 4.0, 4.0), Color("#7AE582"))
		_draw_enemy_status_icons(canvas, floorf(pos.x), hp_y - 8.0, enemy)

	# 5b. Boss Row-Lock Slam Edge Warning Pip & Shrinking Countdown Bar
	_draw_boss_telegraph_overlay(canvas)

	# 6. Into-the-Breach Style Predicted Post-Shift Enemy Path (segmented tactile dashes + Core-risk tint!)
	# (Overclock Triad resonance is rendered once on the ground plane in _draw_shift_destination_ghosts to keep units 100% readable!)
	if active_card_is_shift_mode and not shift_preview.is_empty():
		if bool(shift_preview.get("valid", false)):
			var gpath: PackedInt32Array = shift_preview.get("path", PackedInt32Array())
			if gpath.size() >= 2:
				var path_shorter := gpath.size() < sim.current_path.size()
				var p_glow := Color(0.92, 0.32, 0.26, 0.28) if path_shorter else Color(0.24, 0.82, 0.80, 0.22)
				var p_core := Color("#FF8866") if path_shorter else Color("#78ECE0")
				var gpts := PackedVector2Array()
				for ci in gpath:
					var cc := Board6x6.from_idx(int(ci))
					gpts.append(grid_to_iso(float(cc.x) + 0.5, float(cc.y) + 0.5, 2.2))
				# Clean segmented dashed tactical line (replaces loud glowing neon cyan tube!)
				for si in range(gpts.size() - 1):
					var sa := gpts[si]
					var sb := gpts[si + 1]
					for dash_i in range(3):
						var u0 := float(dash_i) / 3.0 + 0.06
						var u1 := u0 + 0.19
						var da := sa.lerp(sb, u0)
						var db := sa.lerp(sb, u1)
						canvas.draw_line(da, db, p_glow, 3.2)
						canvas.draw_line(da, db, p_core, 1.4)
					var dir_s := (sb - sa).normalized()
					var perp_s := Vector2(-dir_s.y, dir_s.x)
					var chev_p := sa.lerp(sb, 0.52)
					canvas.draw_colored_polygon(PackedVector2Array([
						chev_p + dir_s * 3.0,
						chev_p - dir_s * 2.2 + perp_s * 2.4,
						chev_p - dir_s * 2.2 - perp_s * 2.4,
					]), p_core)

	# 6b. Clean Tactical Blueprint & Elevation Contour Overlay (User Decision #3 — X-Ray V key!)
	if xray_slices_enabled and not title_showcase_mode:
		_draw_tactical_blueprint_overlay(canvas)

	# 6c. Isle of Arrows-inspired Glowing Isometric Tile Placement Wireframe!
	_draw_tile_placement_wireframe(canvas)

	# 7. Tactile Rail & Pivot Handles (hidden during pure Title Screen diorama showcase!)
	if title_showcase_mode:
		return
	var sv := String(active_card_def.get("shift_vector", ""))
	var emphasize_rails := active_card_dragging or tutorial_highlight_rail_row != -1
	var dim_inactive_handles := active_card_dragging and active_card_is_shift_mode and bool(shift_preview.get("valid", false))
	for r: int in [0, 1, 3, 4, 5]:
		var heat := sim.board.row_heat[r]
		var row_locked := heat >= 2
		for d: int in [-1, 1]:
			var raw_hp := get_rail_handle_pos(r, d)
			var hp := Vector2(floorf(raw_hp.x), floorf(raw_hp.y))
			var is_hov: bool = (hover_rail_row == r and hover_rail_dir == d)
			var is_tut: bool = (tutorial_highlight_rail_row == r and tutorial_highlight_rail_dir == d)
			var h_alpha := 0.34 if (dim_inactive_handles and not is_hov) else 1.0
			var rad := 9.2 if (is_hov or is_tut) else (7.6 if emphasize_rails else 6.4)
			var inner_rad := maxf(3.0, rad - 2.0)
			var shadow_pts := _make_diamond_pts(hp, rad + 1.8)
			var bevel_pts := _make_diamond_pts(hp, rad)
			var core_pts := _make_diamond_pts(hp, inner_rad)
			var bevel_col := COL_DANGER if row_locked else (COL_TEAL if (is_hov or is_tut) else (Color("#E8C97A") if emphasize_rails else COL_BRASS))
			var core_col := Color("#3D1218") if row_locked else (Color("#14494E") if (is_hov or is_tut) else (Color("#12363C") if emphasize_rails else Color("#111622")))
			var hi_col := Color("#FF9EA8") if row_locked else (COL_OC_GOLD if (is_hov or is_tut) else Color("#FFF2C2"))
			var sh_col := Color("#6E1620") if row_locked else (Color("#0E6E6A") if (is_hov or is_tut) else Color("#5C4622"))

			canvas.draw_colored_polygon(shadow_pts, Color(0.03, 0.04, 0.07, 0.88 * h_alpha))
			canvas.draw_colored_polygon(bevel_pts, Color(bevel_col.r, bevel_col.g, bevel_col.b, bevel_col.a * h_alpha))
			canvas.draw_colored_polygon(core_pts, Color(core_col.r, core_col.g, core_col.b, core_col.a * h_alpha))
			# Crisp upper-left brushed-gold highlight catch + lower-right bronze chamfer shadow
			canvas.draw_line(hp + Vector2(-rad, 0.0), hp + Vector2(0.0, -rad), Color(hi_col.r, hi_col.g, hi_col.b, 0.90 * h_alpha), 1.4)
			canvas.draw_line(hp + Vector2(rad, 0.0), hp + Vector2(0.0, rad), Color(sh_col.r, sh_col.g, sh_col.b, 0.88 * h_alpha), 1.4)

			# Razor-sharp directional pixel chevron or locked X glyph sized strictly inside inner_rad
			if row_locked:
				var x_arm := inner_rad * 0.42
				var x_col := Color(COL_DANGER.r, COL_DANGER.g, COL_DANGER.b, h_alpha)
				canvas.draw_line(hp + Vector2(-x_arm, -x_arm), hp + Vector2(x_arm, x_arm), x_col, 1.6)
				canvas.draw_line(hp + Vector2(-x_arm, x_arm), hp + Vector2(x_arm, -x_arm), x_col, 1.6)
			else:
				var dir_v := (grid_to_iso(1.0, 0.0, 0.0) - grid_to_iso(0.0, 0.0, 0.0)).normalized() * float(d)
				var perp := Vector2(-dir_v.y, dir_v.x)
				var col_arr := COL_OC_GOLD if (is_hov or is_tut) else Color("#F0D484")
				var arr_a := Color(col_arr.r, col_arr.g, col_arr.b, col_arr.a * h_alpha)
				var tip_off := inner_rad * 0.52
				var back_off := inner_rad * 0.34
				var wing_off := inner_rad * 0.45
				var tip := hp + Vector2(roundf(dir_v.x * tip_off), roundf(dir_v.y * tip_off))
				var wing_a := hp - dir_v * back_off + perp * wing_off
				var wing_b := hp - dir_v * back_off - perp * wing_off
				canvas.draw_polyline(PackedVector2Array([wing_a, tip, wing_b]), arr_a, 1.7)

	# Only show 2x2 pivot dots when actively targeting a Shift zone (NEVER flood board with 15 cyan dots during Hero deploy — D11!)
	var show_pivot_overlay := active_card_dragging and (sv == "PIVOT_2X2" or sv == "ANY") and (active_card_is_shift_mode or hover_pivot.x != -1 or not build_preview_ok)
	if show_pivot_overlay:
		for pv in PIVOT_COORDS:
			var raw_pp := get_pivot_handle_pos(pv.x, pv.y)
			var pp := Vector2(floorf(raw_pp.x), floorf(raw_pp.y))
			var is_h := (hover_pivot == pv)
			var pv_alpha := 1.0 if is_h else (0.28 if dim_inactive_handles else 0.56)
			var pr := 7.2 if is_h else 4.2
			var pv_bevel := COL_OC_GOLD if is_h else COL_BRASS
			var pv_core := Color("#16464C") if is_h else Color("#121722")
			var pv_stud := Color("#FFF2C2") if is_h else Color("#C8A054")
			canvas.draw_colored_polygon(_make_octagon_pts(pp, pr + 1.2), Color(0.03, 0.04, 0.07, 0.80 * pv_alpha))
			canvas.draw_colored_polygon(_make_octagon_pts(pp, pr), Color(pv_bevel.r, pv_bevel.g, pv_bevel.b, pv_bevel.a * pv_alpha))
			canvas.draw_colored_polygon(_make_octagon_pts(pp, maxf(2.0, pr - 1.5)), Color(pv_core.r, pv_core.g, pv_core.b, pv_core.a * pv_alpha))
			canvas.draw_circle(pp, 1.5 if is_h else 1.1, Color(pv_stud.r, pv_stud.g, pv_stud.b, pv_alpha))

	# 8. Tutorial Pulse Reticles
	var calm_reticle := reduce_flashing or reduce_camera_motion
	var tp := 0.35 if calm_reticle else (0.5 + 0.5 * sin(_time * 8.0))
	if tutorial_highlight_cell != -1:
		var cp := cell_center_iso(tutorial_highlight_cell, true)
		var ring := PackedVector2Array()
		for k in range(21):
			var a := float(k) / 20.0 * TAU
			ring.append(cp + Vector2(cos(a) * (17.5 + tp * 4.5), sin(a) * (8.5 + tp * 2.2)))
		canvas.draw_polyline(ring, COL_AMBER.lerp(COL_OC_GOLD, tp), 2.2)
	if tutorial_highlight_rail_row != -1 and tutorial_highlight_rail_dir != 0:
		var raw_rp := get_rail_handle_pos(tutorial_highlight_rail_row, tutorial_highlight_rail_dir)
		var rp := Vector2(floorf(raw_rp.x), floorf(raw_rp.y))
		canvas.draw_arc(rp, 12.5 + tp * 5.0, 0.0, TAU, 16, COL_TEAL.lerp(COL_OC_GOLD, tp), 2.2)


func _draw_tactical_blueprint_overlay(canvas: CanvasItem) -> void:
	# Clean Architectural Height-Contour & Tactical Blueprint Overlay (X-Ray V Key — User Decision #3!)
	# Preserves unified Painted 2.5D miniatures while exposing elevation tiers, locked slabs, grid coords & ranges.
	if sim == null:
		return
	var hw := TILE_W * 0.465
	var hh := _cur_tile_h * 0.465
	var col_path_line := Color(0.36, 0.78, 0.86, 0.56)
	var col_high_line := Color(0.92, 0.76, 0.40, 0.72)
	var col_lock_line := Color(0.92, 0.34, 0.44, 0.78)
	var col_grid_lbl := Color(0.76, 0.88, 0.92, 0.82)

	# 1. Architectural Shift-Axis Faultline Guide Rails
	for r: int in [0, 1, 3, 4, 5]:
		var ra := grid_to_iso(-0.18, float(r) + 0.5, 0.4)
		var rb := grid_to_iso(6.18, float(r) + 0.5, 0.4)
		var is_hot := sim.board.row_heat[r] >= 2
		canvas.draw_line(ra, rb, col_lock_line if is_hot else Color(0.34, 0.72, 0.84, 0.24), 1.2)

	# 2. Per-Tile Isometric Height Contour Rings & Elevation Indicators across all 36 tiles
	for y in range(Board6x6.SIZE):
		for x in range(Board6x6.SIZE):
			var idx := Board6x6.to_idx(x, y)
			var kind := sim.board.kinds[idx]
			var is_raised := (kind == Board6x6.SlabKind.FOUNDATION or kind == Board6x6.SlabKind.ANCHOR_PILLAR)
			var is_anchor := (kind == Board6x6.SlabKind.ANCHOR_PILLAR)
			var is_locked := is_anchor or sim.board.temp_lock_timers[idx] > 0.0
			var elev := FOUNDATION_LIFT if is_raised else 0.0
			var c := grid_to_iso(float(x) + 0.5, float(y) + 0.5, elev + 0.4) + _get_cell_shift_offset(idx)
			var pt_n := c + Vector2(0.0, -hh)
			var pt_e := c + Vector2(hw, 0.0)
			var pt_s := c + Vector2(0.0, hh)
			var pt_w := c + Vector2(-hw, 0.0)
			var loop := PackedVector2Array([pt_n, pt_e, pt_s, pt_w, pt_n])

			if is_locked:
				canvas.draw_colored_polygon(PackedVector2Array([pt_n, pt_e, pt_s, pt_w]), Color(0.76, 0.16, 0.28, 0.14))
				canvas.draw_polyline(loop, col_lock_line, 1.4)
				if sim.board.tower_ids[idx] == -1 and not is_anchor:
					_draw_pixel_text(canvas, "LOCK", c + Vector2(-7.5, -2.5), Color(0.98, 0.56, 0.62, 0.86))
			elif is_raised:
				# Elevated +1 HIGH GROUND dual topographic terrace contour + subtle height drop ticks
				canvas.draw_colored_polygon(PackedVector2Array([pt_n, pt_e, pt_s, pt_w]), Color(0.86, 0.68, 0.30, 0.09))
				canvas.draw_polyline(loop, col_high_line, 1.3)
				var in_loop := PackedVector2Array([
					c + Vector2(0.0, -hh * 0.72),
					c + Vector2(hw * 0.72, 0.0),
					c + Vector2(0.0, hh * 0.72),
					c + Vector2(-hw * 0.72, 0.0),
					c + Vector2(0.0, -hh * 0.72),
				])
				canvas.draw_polyline(in_loop, Color(0.96, 0.84, 0.52, 0.38), 1.0)
				# Vertical elevation drop guide line on south corner showing physical +1 terrace lift
				var drop_s := pt_s + Vector2(0.0, FOUNDATION_LIFT)
				canvas.draw_line(pt_s, drop_s, Color(0.92, 0.76, 0.40, 0.50), 1.0)
				if sim.board.tower_ids[idx] == -1:
					_draw_pixel_text(canvas, "+1", c + Vector2(-3.5, -2.5), Color(0.96, 0.86, 0.56, 0.82))
			else:
				canvas.draw_colored_polygon(PackedVector2Array([pt_n, pt_e, pt_s, pt_w]), Color(0.14, 0.46, 0.62, 0.08))
				canvas.draw_polyline(loop, col_path_line, 1.1)
				if sim.board.tower_ids[idx] == -1 and Vector2i(x, y) != Board6x6.SPAWN_CELL and Vector2i(x, y) != Board6x6.GOAL_CELL:
					_draw_pixel_text(canvas, "0", c + Vector2(-1.5, -2.5), Color(0.56, 0.86, 0.92, 0.68))

	# 3. Clean Outer Edge Architectural Blueprint Coordinates (C1..C6 & R1..R6)
	for i in range(Board6x6.SIZE):
		var cp_top := grid_to_iso(float(i) + 0.5, -0.22, 1.0)
		_draw_pixel_text(canvas, "C%d" % (i + 1), cp_top + Vector2(-4.0, -3.0), col_grid_lbl)
		var rp_left := grid_to_iso(-0.26, float(i) + 0.5, 1.0)
		_draw_pixel_text(canvas, "R%d" % (i + 1), rp_left + Vector2(-4.0, -3.0), col_grid_lbl)

	# 4. Subtle Firing-Range Blueprint Arcs for all deployed Legends
	for tid in sim.towers.keys():
		var t: Dictionary = sim.towers[tid]
		var c_idx := int(t["cell_idx"])
		var tc := Board6x6.from_idx(c_idx)
		var is_path := String(t.get("deploy_slot", "HIGH")) == "PATH"
		var elev := 0.5 if is_path else FOUNDATION_LIFT + 0.4
		var r_tiles := _get_tower_effective_range(t)
		var ec := Color(String(t.get("color", "#46C8DC")))
		var rpts := PackedVector2Array()
		for k in range(37):
			var a := float(k) / 36.0 * TAU
			rpts.append(grid_to_iso(float(tc.x) + 0.5 + cos(a) * r_tiles, float(tc.y) + 0.5 + sin(a) * r_tiles, elev) + _get_cell_shift_offset(c_idx))
		canvas.draw_polyline(rpts, Color(ec.r, ec.g, ec.b, 0.34), 1.1)


func _draw_tile_placement_wireframe(canvas: CanvasItem) -> void:
	if not active_card_dragging or active_card_is_shift_mode or sim == null:
		return
	if hover_cell < 0 or hover_cell >= Board6x6.CELL_COUNT:
		return
	var tc := Board6x6.from_idx(hover_cell)
	var kind := sim.board.kinds[hover_cell]
	var is_raised := (kind == Board6x6.SlabKind.FOUNDATION or kind == Board6x6.SlabKind.ANCHOR_PILLAR)
	var elev := FOUNDATION_LIFT if is_raised else 0.0
	var c := grid_to_iso(float(tc.x) + 0.5, float(tc.y) + 0.5, elev) + _get_cell_shift_offset(hover_cell)
	var hw := TILE_W * 0.47
	var hh := _cur_tile_h * 0.47
	var pt_n := c + Vector2(0.0, -hh)
	var pt_e := c + Vector2(hw, 0.0)
	var pt_s := c + Vector2(0.0, hh)
	var pt_w := c + Vector2(-hw, 0.0)
	var alpha := clampf(_hover_cell_alpha, 0.25, 1.0)
	var diamond := PackedVector2Array([pt_n, pt_e, pt_s, pt_w])
	var ring := PackedVector2Array([pt_n, pt_e, pt_s, pt_w, pt_n])

	if build_preview_ok:
		var pulse := 0.85 if reduce_flashing else (0.78 + 0.22 * sin(_time * 8.0))
		var col_em := Color("#46C8DC")
		var col_gold := Color("#E8C97A")
		# Soft Triangle Strategy translucent cerulean-aqua inlay over exact slab top surface
		canvas.draw_colored_polygon(diamond, Color(col_em.r, col_em.g, col_em.b, 0.20 * alpha))
		canvas.draw_polyline(ring, Color(col_em.r, col_em.g, col_em.b, 0.34 * alpha * pulse), 3.4)
		canvas.draw_polyline(ring, Color(col_em.r, col_em.g, col_em.b, 0.90 * alpha), 1.6)
		var inner_hw := hw * 0.82
		var inner_hh := hh * 0.82
		var inner_ring := PackedVector2Array([
			c + Vector2(0.0, -inner_hh),
			c + Vector2(inner_hw, 0.0),
			c + Vector2(0.0, inner_hh),
			c + Vector2(-inner_hw, 0.0),
			c + Vector2(0.0, -inner_hh),
		])
		canvas.draw_polyline(inner_ring, Color(col_gold.r, col_gold.g, col_gold.b, 0.65 * alpha), 1.4)
		# 4 crisp raised vertical corner bracket ticks (5.5w height) for unmistakable 3D placement volume
		var tick_h := Vector2(0.0, -5.5)
		var corners: Array[Vector2] = [pt_n, pt_e, pt_s, pt_w]
		for ci in range(4):
			var corner: Vector2 = corners[ci]
			var prev_c: Vector2 = corners[(ci + 3) % 4]
			var next_c: Vector2 = corners[(ci + 1) % 4]
			var top_c := corner + tick_h
			var cap_col := Color(col_gold.r, col_gold.g, col_gold.b, 0.96 * alpha)
			canvas.draw_line(corner, top_c, cap_col, 1.8)
			canvas.draw_line(top_c, top_c.lerp(prev_c + tick_h, 0.24), Color(col_em.r, col_em.g, col_em.b, 0.90 * alpha), 1.5)
			canvas.draw_line(top_c, top_c.lerp(next_c + tick_h, 0.24), Color(col_em.r, col_em.g, col_em.b, 0.90 * alpha), 1.5)
			canvas.draw_rect(Rect2(floorf(top_c.x) - 0.5, floorf(top_c.y) - 0.5, 2.2, 2.2), Color(1.0, 0.98, 0.86, 0.95 * alpha))
	else:
		var col_err := Color("#EF4444")
		var col_err_hi := Color("#FCA5A5")
		canvas.draw_colored_polygon(diamond, Color(col_err.r, col_err.g, col_err.b, 0.16 * alpha))
		canvas.draw_polyline(ring, Color(col_err.r, col_err.g, col_err.b, 0.36 * alpha), 3.8)
		canvas.draw_polyline(ring, Color(col_err.r, col_err.g, col_err.b, 0.96 * alpha), 2.0)
		# Crisp centered diagonal × cross on the slab top surface
		var xr := hw * 0.32
		var yr := hh * 0.32
		canvas.draw_line(c + Vector2(-xr, -yr), c + Vector2(xr, yr), Color(0.05, 0.02, 0.03, 0.72 * alpha), 4.6)
		canvas.draw_line(c + Vector2(xr, -yr), c + Vector2(-xr, yr), Color(0.05, 0.02, 0.03, 0.72 * alpha), 4.6)
		canvas.draw_line(c + Vector2(-xr, -yr), c + Vector2(xr, yr), Color(col_err_hi.r, col_err_hi.g, col_err_hi.b, 0.96 * alpha), 2.2)
		canvas.draw_line(c + Vector2(xr, -yr), c + Vector2(-xr, yr), Color(col_err_hi.r, col_err_hi.g, col_err_hi.b, 0.96 * alpha), 2.2)


func _make_diamond_pts(center: Vector2, rad: float) -> PackedVector2Array:
	return PackedVector2Array([
		center + Vector2(0.0, -rad),
		center + Vector2(rad, 0.0),
		center + Vector2(0.0, rad),
		center + Vector2(-rad, 0.0),
	])


func _make_octagon_pts(center: Vector2, rad: float) -> PackedVector2Array:
	var c := rad * 0.45
	return PackedVector2Array([
		center + Vector2(-c, -rad),
		center + Vector2(c, -rad),
		center + Vector2(rad, -c),
		center + Vector2(rad, c),
		center + Vector2(c, rad),
		center + Vector2(-c, rad),
		center + Vector2(-rad, c),
		center + Vector2(-rad, -c),
	])


func _get_tower_effective_range(t: Dictionary, level_override: int = -1) -> float:
	var lv := level_override if level_override > 0 else int(t.get("level", 1))
	if t.has("range"):
		var stored_r := float(t["range"])
		if level_override > 0 and level_override != int(t.get("level", 1)):
			var cur_lv := int(t.get("level", 1))
			stored_r -= (0.25 if cur_lv >= 2 else 0.0) + (0.20 if cur_lv >= 3 else 0.0)
			stored_r += (0.25 if lv >= 2 else 0.0) + (0.20 if lv >= 3 else 0.0)
		return stored_r
	var def_id := String(t.get("def_id", ""))
	var base_r := 2.0
	if sim != null and sim.tower_defs.has(def_id):
		base_r = float(sim.tower_defs[def_id].get("range", 2.0))
	return base_r + (0.25 if lv >= 2 else 0.0) + (0.20 if lv >= 3 else 0.0)


func _draw_active_range_rings() -> void:
	# 1. Selected Legend full-clarity ring
	if selected_tower_id != -1 and sim.towers.has(selected_tower_id):
		var st: Dictionary = sim.towers[selected_tower_id]
		var s_cell := int(st["cell_idx"])
		var sc := Board6x6.from_idx(s_cell)
		var s_is_path := String(st.get("deploy_slot", st.get("placement", "HIGH"))) == "PATH"
		var s_elev := 0.5 if s_is_path else FOUNDATION_LIFT + 0.2
		_draw_range_ring(float(sc.x) + 0.5, float(sc.y) + 0.5, _get_tower_effective_range(st), s_elev, Color(String(st.get("color", "#2EE6D6"))), 1.0, _get_cell_shift_offset(s_cell))

	# 2. Hovered Legend subtle preview ring (when not dragging a card)
	if not active_card_dragging and hover_cell >= 0 and hover_cell < Board6x6.CELL_COUNT:
		var hov_tid := int(sim.board.tower_ids[hover_cell])
		if hov_tid != -1 and hov_tid != selected_tower_id and sim.towers.has(hov_tid):
			var ht: Dictionary = sim.towers[hov_tid]
			var h_cell := int(ht["cell_idx"])
			var hc := Board6x6.from_idx(h_cell)
			var h_is_path := String(ht.get("deploy_slot", ht.get("placement", "HIGH"))) == "PATH"
			var h_elev := 0.5 if h_is_path else FOUNDATION_LIFT + 0.2
			_draw_range_ring(float(hc.x) + 0.5, float(hc.y) + 0.5, _get_tower_effective_range(ht), h_elev, Color(String(ht.get("color", "#2EE6D6"))), 0.62 * _hover_cell_alpha, _get_cell_shift_offset(h_cell))

	# 3. Drag-deploy / merge preview ring at candidate tile
	if active_card_dragging and not active_card_is_shift_mode and hover_cell >= 0 and hover_cell < Board6x6.CELL_COUNT and build_preview_ok:
		var cat := String(active_card_def.get("category", ""))
		if cat == "LEGEND" or cat == "TOWER":
			var build_id := String(active_card_def.get("build_tower_id", ""))
			if sim.tower_defs.has(build_id):
				var ldef: Dictionary = sim.tower_defs[build_id]
				var slot := String(ldef.get("deploy_slot", active_card_def.get("deploy_slot", "HIGH")))
				var p_elev := 0.5 if slot == "PATH" else FOUNDATION_LIFT + 0.2
				var p_col := Color(String(ldef.get("color", "#2EE6D6")))
				var p_range := float(ldef.get("range", 2.0))
				var ex_tid := int(sim.board.tower_ids[hover_cell])
				if build_preview_merge and ex_tid != -1 and sim.towers.has(ex_tid):
					var ex_t: Dictionary = sim.towers[ex_tid]
					p_range = _get_tower_effective_range(ex_t, mini(3, int(ex_t.get("level", 1)) + 1))
				var pc := Board6x6.from_idx(hover_cell)
				_draw_range_ring(float(pc.x) + 0.5, float(pc.y) + 0.5, p_range, p_elev, p_col, 0.85 * _hover_cell_alpha)

	# 4. Post-Shift Predicted Tower Range Preview (up to 2 shifting Legends so players read new fire coverage!)
	if active_card_is_shift_mode and not shift_preview.is_empty() and bool(shift_preview.get("valid", false)):
		var remap: Dictionary = shift_preview.get("cell_remap", {})
		var shown_rings := 0
		for old_k in remap.keys():
			if shown_rings >= 2:
				break
			var from_idx := int(old_k)
			var to_idx := int(remap[old_k])
			if from_idx < 0 or from_idx >= Board6x6.CELL_COUNT or to_idx < 0 or to_idx >= Board6x6.CELL_COUNT:
				continue
			var tid := int(sim.board.tower_ids[from_idx])
			if tid == -1 or not sim.towers.has(tid):
				continue
			var t_dict: Dictionary = sim.towers[tid]
			var t_is_path := String(t_dict.get("deploy_slot", t_dict.get("placement", "HIGH"))) == "PATH"
			var t_elev := 0.5 if t_is_path else FOUNDATION_LIFT + 0.2
			var tc_dst := Board6x6.from_idx(to_idx)
			var t_col := Color(String(t_dict.get("color", "#3CE8D4"))).lerp(COL_BRASS, 0.25)
			_draw_range_ring(float(tc_dst.x) + 0.5, float(tc_dst.y) + 0.5, _get_tower_effective_range(t_dict), t_elev, t_col, 0.36)
			shown_rings += 1


func _draw_range_ring(fx: float, fy: float, radius_tiles: float, elev: float, elem_col: Color, alpha_scale: float, screen_offset: Vector2 = Vector2.ZERO) -> void:
	const SEGS := 36
	var fill_pts := PackedVector2Array()
	var line_pts := PackedVector2Array()
	for k in range(SEGS + 1):
		var a := float(k) / float(SEGS) * TAU
		var pt := grid_to_iso(fx + cos(a) * radius_tiles, fy + sin(a) * radius_tiles, elev) + screen_offset
		line_pts.append(pt)
		if k < SEGS:
			fill_pts.append(pt)
	draw_colored_polygon(fill_pts, Color(elem_col.r, elem_col.g, elem_col.b, 0.10 * alpha_scale))
	var edge_col := Color(elem_col.r, elem_col.g, elem_col.b, 0.80 * alpha_scale)
	draw_polyline(line_pts, edge_col, 1.5)
	for card_i in range(4):
		var a := float(card_i) * PI * 0.5
		var p_in := grid_to_iso(fx + cos(a) * maxf(0.2, radius_tiles - 0.16), fy + sin(a) * maxf(0.2, radius_tiles - 0.16), elev) + screen_offset
		var p_out := grid_to_iso(fx + cos(a) * (radius_tiles + 0.12), fy + sin(a) * (radius_tiles + 0.12), elev) + screen_offset
		draw_line(p_in, p_out, Color(elem_col.r, elem_col.g, elem_col.b, 0.92 * alpha_scale), 1.5)


func _get_active_boss_telegraph() -> Dictionary:
	if _boss_telegraph_timer > 0.0 and _boss_telegraph_row >= 0:
		return { "row": _boss_telegraph_row, "remaining": _boss_telegraph_timer, "max": maxf(0.1, _boss_telegraph_max) }
	if sim != null:
		for enemy in sim.enemies:
			if bool(enemy["alive"]) and bool(enemy["is_boss"]) and float(enemy.get("slam_telegraph", 0.0)) > 0.0:
				var rem := float(enemy["slam_telegraph"])
				return { "row": clampi(int(enemy["slam_target_row"]), 0, Board6x6.SIZE - 1), "remaining": rem, "max": maxf(2.0, rem) }
	return {}


func _draw_boss_telegraph_ground() -> void:
	var tg := _get_active_boss_telegraph()
	if tg.is_empty():
		return
	var row := int(tg["row"])
	var frac := clampf(float(tg["remaining"]) / float(tg["max"]), 0.0, 1.0)
	var pulse := 0.72 if reduce_flashing else (0.48 + 0.52 * sin(_time * 16.0))
	var fill_alpha := 0.30 if reduce_flashing else (0.20 + 0.24 * pulse)
	var bdr_col := Color(0.95, 0.20, 0.25, 0.90) if reduce_flashing else Color(1.0, 0.26, 0.28, 0.65 + 0.35 * pulse)
	var scroll := 0.0 if reduce_flashing else fposmod(_time * 1.4, 1.0)
	var hw := TILE_W * 0.46
	var hh := _cur_tile_h * 0.46

	for x in range(Board6x6.SIZE):
		var idx := Board6x6.to_idx(x, row)
		var kind := sim.board.kinds[idx]
		var lift := FOUNDATION_LIFT if (kind == Board6x6.SlabKind.FOUNDATION or kind == Board6x6.SlabKind.ANCHOR_PILLAR) else 0.0
		var c := grid_to_iso(float(x) + 0.5, float(row) + 0.5, lift + 0.3)
		var pt_n := c + Vector2(0.0, -hh)
		var pt_e := c + Vector2(hw, 0.0)
		var pt_s := c + Vector2(0.0, hh)
		var pt_w := c + Vector2(-hw, 0.0)
		draw_colored_polygon(PackedVector2Array([pt_n, pt_e, pt_s, pt_w]), Color(0.92, 0.14, 0.20, fill_alpha))

		# Animated inward warning border (steady clean double-border when reduce_flashing is on)
		var inset := 0.88 if reduce_flashing else lerpf(0.56, 0.94, fposmod(frac * 3.0, 1.0))
		var i_pts := PackedVector2Array([
			c + Vector2(0.0, -hh * inset),
			c + Vector2(hw * inset, 0.0),
			c + Vector2(0.0, hh * inset),
			c + Vector2(-hw * inset, 0.0),
			c + Vector2(0.0, -hh * inset),
		])
		draw_polyline(i_pts, bdr_col, 1.0)

		# Diagonal hazard chevron stripes inside slab diamond
		var chev_col := Color(1.0, 0.62, 0.26, 0.56 if reduce_flashing else (0.45 + 0.38 * pulse))
		for ci in range(2):
			var u := fposmod(float(ci) * 0.5 + scroll, 1.0)
			var cx_off := lerpf(-hw * 0.45, hw * 0.45, u)
			draw_polyline(PackedVector2Array([
				c + Vector2(cx_off - 4.8, -4.0),
				c + Vector2(cx_off + 3.2, 0.0),
				c + Vector2(cx_off - 4.8, 4.0),
			]), chev_col, 1.5)


func _draw_boss_telegraph_overlay(canvas: CanvasItem) -> void:
	var tg := _get_active_boss_telegraph()
	if tg.is_empty():
		return
	var row := int(tg["row"])
	var frac := clampf(float(tg["remaining"]) / float(tg["max"]), 0.0, 1.0)
	var pulse := 0.80 if reduce_flashing else (0.55 + 0.45 * sin(_time * 16.0))
	var badge_p := grid_to_iso(-0.55, float(row) + 0.5, 20.0)
	var bx := floorf(badge_p.x)
	var by := floorf(badge_p.y)

	# Sculpted obsidian-and-brass diamond warning crest (replaces flat red square [!] — D18!)
	var rim_col := COL_DANGER if reduce_flashing else COL_DANGER.lerp(COL_OC_GOLD, pulse * 0.65)
	var bc := Vector2(bx, by)
	canvas.draw_colored_polygon(_make_diamond_pts(bc, 10.5), Color(0.04, 0.03, 0.06, 0.92))
	canvas.draw_colored_polygon(_make_diamond_pts(bc, 8.8), rim_col)
	canvas.draw_colored_polygon(_make_diamond_pts(bc, 6.8), Color("#4A0E19"))
	_draw_pixel_text(canvas, "!", Vector2(bx - 1.5, by - 2.5), COL_OC_GOLD if not reduce_flashing else Color("#FFD7C2"))

	# Shrinking horizontal countdown bar beneath the "!" pip
	var bar_w := 28.0
	var bar_r := Rect2(bx - bar_w * 0.5, by + 9.0, bar_w, 4.5)
	canvas.draw_rect(bar_r.grow(1.5), Color(0.04, 0.05, 0.08, 0.92))
	canvas.draw_rect(bar_r, Color("#241217"))
	var fill_w := ceilf(bar_w * frac)
	if fill_w > 0.0:
		canvas.draw_rect(Rect2(bar_r.position, Vector2(fill_w, 4.5)), COL_DANGER.lerp(COL_AMBER, frac * 0.45))


func _draw_impact_decals() -> void:
	for decal in _impact_decals:
		var fx := float(decal["fx"])
		var fy := float(decal["fy"])
		var tag := String(decal["tag"])
		var age := float(decal["age"])
		var ttl := maxf(0.05, float(decal["ttl"]))
		var a := 1.0 - pow(clampf(age / ttl, 0.0, 1.0), 1.6)
		var ix := clampi(int(floor(fx)), 0, Board6x6.SIZE - 1)
		var iy := clampi(int(floor(fy)), 0, Board6x6.SIZE - 1)
		var idx := Board6x6.to_idx(ix, iy)
		var kind := sim.board.kinds[idx]
		var elev := (FOUNDATION_LIFT + 0.5) if (kind == Board6x6.SlabKind.FOUNDATION or kind == Board6x6.SlabKind.ANCHOR_PILLAR) else 0.5
		var c := grid_to_iso(fx, fy, elev)
		var cx := floorf(c.x)
		var cy := floorf(c.y)

		# Persistent Nano Banana 3 Charred Impact Crater / Scorch Decal (smooth fade, capped at 24 decals!)
		if _tex_scorch != null:
			var s_tint := Color(0.86, 0.82, 0.78, 0.62 * a)
			match tag:
				"PYRO": s_tint = Color(1.15, 0.72, 0.45, 0.72 * a)
				"CRYO": s_tint = Color(0.64, 0.94, 1.15, 0.65 * a)
				"CORRODE": s_tint = Color(0.62, 1.08, 0.64, 0.66 * a)
				"VOLT": s_tint = Color(0.58, 0.96, 1.12, 0.62 * a)
				"AETHER": s_tint = Color(0.92, 0.58, 1.18, 0.70 * a)
				_: s_tint = Color(0.96, 0.86, 0.64, 0.62 * a)
			draw_texture_rect(_tex_scorch, Rect2(cx - 14.0, cy - 7.5, 28.0, 15.0), false, s_tint)
			continue

		match tag:
			"PYRO":
				var rpts := PackedVector2Array()
				for k in range(13):
					var ang := float(k) / 12.0 * TAU
					rpts.append(c + Vector2(cos(ang) * 11.2, sin(ang) * 5.2))
				draw_colored_polygon(rpts.slice(0, 12), Color(0.16, 0.06, 0.03, 0.46 * a))
				draw_polyline(rpts, Color(0.98, 0.42, 0.14, 0.85 * a), 1.5)
				draw_rect(Rect2(cx - 1.5, cy - 1.5, 3.0, 3.0), Color(1.0, 0.78, 0.28, (0.60 if reduce_flashing else 0.95) * a))
			"CRYO":
				var ice_col := Color(0.55, 0.90, 1.0, 0.85 * a)
				for k in range(3):
					var ang := float(k) * PI / 3.0
					var v := Vector2(cos(ang) * 10.5, sin(ang) * 5.0)
					draw_line(c - v, c + v, ice_col, 1.5)
				draw_rect(Rect2(cx - 1.0, cy - 1.0, 2.5, 2.5), Color(0.92, 0.99, 1.0, (0.55 if reduce_flashing else 0.95) * a))
			"CORRODE":
				var rpts := PackedVector2Array()
				for k in range(11):
					var ang := float(k) / 10.0 * TAU
					rpts.append(c + Vector2(cos(ang) * 9.8, sin(ang) * 4.5))
				draw_colored_polygon(rpts.slice(0, 10), Color(0.12, 0.34, 0.14, 0.44 * a))
				draw_polyline(rpts, Color(0.48, 0.90, 0.51, 0.82 * a), 1.5)
				draw_rect(Rect2(cx - 4.5, cy - 1.5, 3.0, 2.2), Color(0.62, 0.98, 0.48, 0.90 * a))
				draw_rect(Rect2(cx + 3.0, cy + 1.5, 2.2, 2.2), Color(0.62, 0.98, 0.48, 0.90 * a))
			"VOLT":
				var pts := PackedVector2Array([
					c + Vector2(-9.5, -3.2),
					c + Vector2(-3.2, 2.4),
					c + Vector2(2.4, -2.4),
					c + Vector2(9.5, 3.2),
				])
				draw_polyline(pts, Color(0.18, 0.90, 0.95, 0.72 * a), 2.8)
				draw_polyline(pts, Color(0.75, 0.98, 1.0, (0.50 if reduce_flashing else 0.92) * a), 1.5)
			"AETHER":
				var rpts := PackedVector2Array()
				for k in range(13):
					var ang := float(k) / 12.0 * TAU
					rpts.append(c + Vector2(cos(ang) * 10.8, sin(ang) * 5.0))
				draw_polyline(rpts, Color(0.72, 0.46, 0.98, 0.86 * a), 1.5)
				draw_colored_polygon(PackedVector2Array([
					c + Vector2(0.0, -3.2),
					c + Vector2(5.6, 0.0),
					c + Vector2(0.0, 3.2),
					c + Vector2(-5.6, 0.0),
				]), Color(0.88, 0.68, 1.0, 0.82 * a))
			_:
				# KINETIC / fallback: 2:1 isometric warm brass-ochre dust crater arcs
				var arc_a := PackedVector2Array()
				var arc_b := PackedVector2Array()
				for k in range(7):
					var ang_a := lerpf(0.25, 2.75, float(k) / 6.0)
					var ang_b := lerpf(3.40, 5.85, float(k) / 6.0)
					arc_a.append(c + Vector2(cos(ang_a) * 10.2, sin(ang_a) * 4.8))
					arc_b.append(c + Vector2(cos(ang_b) * 7.6, sin(ang_b) * 3.6))
				draw_polyline(arc_a, Color(0.82, 0.66, 0.36, 0.76 * a), 1.5)
				draw_polyline(arc_b, Color(0.66, 0.52, 0.30, 0.68 * a), 1.5)
				draw_rect(Rect2(cx - 3.2, cy + 1.5, 2.2, 1.5), Color(0.85, 0.72, 0.46, 0.70 * a))
				draw_rect(Rect2(cx + 3.2, cy - 1.5, 2.2, 1.5), Color(0.85, 0.72, 0.46, 0.70 * a))


func _eval_proj_pos(pa: Vector2, pb: Vector2, tt: float, arc_h: float) -> Vector2:
	var pos := pa.lerp(pb, tt)
	pos.y -= sin(tt * PI) * arc_h
	return pos


func _draw_projectiles(canvas: CanvasItem) -> void:
	for p in sim.projectiles:
		var t := clampf(float(p["t"]) / maxf(0.01, float(p.get("dur", 0.18))), 0.0, 1.0)
		var pa := grid_to_iso(float(p["x0"]), float(p["y0"]), 20.0)
		var pb := grid_to_iso(float(p["x1"]), float(p["y1"]), 9.5)
		var col := Color(String(p["color"]))
		var is_oc := bool(p["is_overclock"])
		var tag := String(p["tag"])
		if tag == "VOLT":
			var core := Color("#7DE2E0") if reduce_flashing else (COL_OC_GOLD if is_oc else Color("#E0FFFF"))
			_draw_jagged_arc(canvas, pa, pb, col, core, 4.2 if is_oc else 2.8, 1.6, 3.6)
		else:
			var arc_h := 16.0 if tag == "KINETIC" else 6.5
			var trail_col := col.lerp(COL_AMBER, 0.35 if reduce_flashing else 0.25) if is_oc else col
			var w_scale := 1.25 if is_oc else 1.0
			# 3-segment tapered glowing trail (width 3.8 -> 2.3 -> 1.3, fading alpha)
			var seg_defs := [
				[0.36, 0.24, 1.3, 0.26],
				[0.24, 0.12, 2.3, 0.54],
				[0.12, 0.00, 3.8, 0.88],
			]
			for sd in seg_defs:
				var ta := maxf(0.0, t - float(sd[0]))
				var tb := maxf(0.0, t - float(sd[1]))
				if tb > ta:
					var qa := _eval_proj_pos(pa, pb, ta, arc_h)
					var qb := _eval_proj_pos(pa, pb, tb, arc_h)
					canvas.draw_line(qa, qb, Color(trail_col.r, trail_col.g, trail_col.b, float(sd[3])), float(sd[2]) * w_scale)
			var cur := _eval_proj_pos(pa, pb, t, arc_h)
			var sz := 4.5 if is_oc else 3.2
			var head_col := (COL_AMBER if reduce_flashing else COL_OC_GOLD) if is_oc else col.lightened(0.28)
			canvas.draw_rect(Rect2(floor(cur.x - sz * 0.5), floor(cur.y - sz * 0.5), sz, sz), head_col)


func _draw_muzzle_flashes(canvas: CanvasItem) -> void:
	for tid in _tower_muzzle_flashes.keys():
		if not sim.towers.has(tid):
			continue
		var tower: Dictionary = sim.towers[tid]
		var t_cell := int(tower["cell_idx"])
		var rem := float(_tower_muzzle_flashes[tid])
		var f := clampf(rem / MUZZLE_FLASH_DURATION, 0.0, 1.0)
		var is_path_v := String(tower.get("deploy_slot", tower.get("placement", "HIGH"))) == "PATH"
		var base_p := cell_center_iso(t_cell, not is_path_v) + _get_cell_shift_offset(t_cell) + Vector2(0.0, -20.0)
		var yaw := float(_tower_aim_yaws.get(tid, 0.0))
		var barrel_dir := Vector2(cos(yaw + PI * 0.5), sin(yaw + PI * 0.5) * _cur_iso_squash)
		var mp := base_p + barrel_dir * 8.0
		var mx := floorf(mp.x)
		var my := floorf(mp.y)
		var elem_col := Color(String(tower.get("color", "#FF9E2C")))
		if reduce_flashing:
			canvas.draw_rect(Rect2(mx - 2.2, my - 2.2, 4.5, 4.5), Color(elem_col.r, elem_col.g, elem_col.b, 0.55 * f))
		else:
			var span := 3.2 + 4.0 * f
			canvas.draw_line(Vector2(mx - span, my), Vector2(mx + span, my), Color(elem_col.r, elem_col.g, elem_col.b, 0.90 * f), 1.8)
			canvas.draw_line(Vector2(mx, my - span), Vector2(mx, my + span), Color(elem_col.r, elem_col.g, elem_col.b, 0.90 * f), 1.8)
			canvas.draw_rect(Rect2(mx - 1.5, my - 1.5, 3.0, 3.0), Color(1.0, 0.96, 0.84, f))


func _draw_enemy_status_icons(canvas: CanvasItem, center_x: float, top_y: float, enemy: Dictionary) -> void:
	var icons: Array[int] = [] # 0=burn, 1=freeze, 2=slow, 3=shock, 4=corrode, 5=stun
	if float(enemy.get("stun_timer", 0.0)) > 0.0:
		icons.append(5)
	if float(enemy.get("freeze_timer", 0.0)) > 0.0:
		icons.append(1)
	elif float(enemy.get("slow_timer", 0.0)) > 0.0:
		icons.append(2)
	if float(enemy.get("burn_stacks", 0.0)) > 0.0:
		icons.append(0)
	if float(enemy.get("shock_timer", 0.0)) > 0.0:
		icons.append(3)
	var cur_arm := float(enemy.get("armor", 0.0))
	var base_arm := float(enemy.get("base_armor", cur_arm))
	if cur_arm < base_arm - 0.01 or cur_arm < 0.0 or float(enemy.get("venom_timer", 0.0)) > 0.0:
		icons.append(4)
	elif cur_arm >= 15.0:
		icons.append(6) # Heavy Armor tactical shield pip (The Last Spell clarity!)
	var en_def := String(enemy.get("def_id", ""))
	if en_def == "rift_stalker" and float(enemy.get("phase_timer", 9.9)) <= 1.4:
		icons.append(7) # Phase-Blink imminent telegraph pip!
	if bool(enemy.get("is_boss", false)) and not bool(enemy.get("slam_triggered", false)):
		var hp_f := float(enemy.get("hp", 1.0)) / maxf(1.0, float(enemy.get("max_hp", 1.0)))
		if hp_f <= 0.62 and hp_f > 0.48:
			icons.append(8) # Boss approaching 50% Row-Lock Slam threshold!
	if icons.is_empty():
		return
	var count := mini(4, icons.size())
	var total_w := float(count) * 4.0 + float(count - 1) * 1.0
	var sx := floorf(center_x - total_w * 0.5)
	var sy := floorf(top_y)
	for i in range(count):
		var ix := sx + float(i) * 5.0
		var kind := icons[i]
		# Dark 1px backing around each 4x4 status icon
		canvas.draw_rect(Rect2(ix - 1.0, sy - 1.0, 6.0, 6.0), Color(0.04, 0.05, 0.08, 0.90))
		match kind:
			0: # Burn: orange-gold flame pixel icon
				canvas.draw_rect(Rect2(ix + 1.0, sy, 2.0, 1.0), Color("#FF6B1A"))
				canvas.draw_rect(Rect2(ix, sy + 1.0, 4.0, 2.0), Color("#FF6B1A"))
				canvas.draw_rect(Rect2(ix + 1.0, sy + 2.0, 2.0, 2.0), Color("#FFD166"))
				canvas.draw_rect(Rect2(ix + 1.0, sy + 3.0, 2.0, 1.0), Color("#FFF3B0"))
			1: # Freeze: solid bright white-cyan frost diamond
				canvas.draw_rect(Rect2(ix + 1.0, sy, 2.0, 4.0), Color("#7CF6FF"))
				canvas.draw_rect(Rect2(ix, sy + 1.0, 4.0, 2.0), Color("#7CF6FF"))
				canvas.draw_rect(Rect2(ix + 1.0, sy + 1.0, 2.0, 2.0), Color.WHITE)
			2: # Slow: soft sky-blue frost diamond
				canvas.draw_rect(Rect2(ix + 1.0, sy, 2.0, 1.0), Color("#66B8E6"))
				canvas.draw_rect(Rect2(ix, sy + 1.0, 1.0, 2.0), Color("#66B8E6"))
				canvas.draw_rect(Rect2(ix + 3.0, sy + 1.0, 1.0, 2.0), Color("#66B8E6"))
				canvas.draw_rect(Rect2(ix + 1.0, sy + 3.0, 2.0, 1.0), Color("#66B8E6"))
				canvas.draw_rect(Rect2(ix + 1.0, sy + 1.0, 2.0, 2.0), Color("#BCE6FF"))
			3: # Shock: electric cyan-yellow zigzag spark
				canvas.draw_rect(Rect2(ix + 2.0, sy, 2.0, 1.0), Color("#FFEE58"))
				canvas.draw_rect(Rect2(ix + 1.0, sy + 1.0, 2.0, 1.0), Color("#00F0FF"))
				canvas.draw_rect(Rect2(ix + 1.0, sy + 2.0, 2.0, 1.0), Color("#FFEE58"))
				canvas.draw_rect(Rect2(ix, sy + 3.0, 2.0, 1.0), Color("#00F0FF"))
			4: # Corrode: emerald cracked-armor pip
				canvas.draw_rect(Rect2(ix, sy, 4.0, 3.0), Color("#7AE582"))
				canvas.draw_rect(Rect2(ix + 1.0, sy + 3.0, 2.0, 1.0), Color("#46A358"))
				canvas.draw_rect(Rect2(ix + 1.0, sy + 1.0, 1.0, 1.0), Color("#0E1712"))
				canvas.draw_rect(Rect2(ix + 2.0, sy + 2.0, 1.0, 1.0), Color("#0E1712"))
			5: # Stun: gold star pip
				canvas.draw_rect(Rect2(ix + 1.0, sy, 2.0, 4.0), Color("#FFD166"))
				canvas.draw_rect(Rect2(ix, sy + 1.0, 4.0, 2.0), Color("#FFD166"))
				canvas.draw_rect(Rect2(ix + 1.0, sy + 1.0, 2.0, 2.0), Color("#FFF6CC"))
			6: # Heavy Armor (>=15): crisp silver-brass shield badge
				canvas.draw_rect(Rect2(ix, sy, 4.0, 2.0), Color("#CBD5E1"))
				canvas.draw_rect(Rect2(ix + 0.5, sy + 2.0, 3.0, 1.0), Color("#94A3B8"))
				canvas.draw_rect(Rect2(ix + 1.0, sy + 3.0, 2.0, 1.0), Color("#C89B3C"))
			7: # Rift Stalker Phase-Blink imminent warning diamond
				canvas.draw_rect(Rect2(ix + 1.0, sy, 2.0, 4.0), Color("#D946EF"))
				canvas.draw_rect(Rect2(ix, sy + 1.0, 4.0, 2.0), Color("#F472B6"))
				canvas.draw_rect(Rect2(ix + 1.0, sy + 1.0, 2.0, 2.0), Color("#FFF0FA"))
			8: # Boss Row-Lock threshold approaching warning pip
				canvas.draw_rect(Rect2(ix, sy, 4.0, 4.0), Color("#D63448"))
				canvas.draw_rect(Rect2(ix + 1.0, sy + 1.0, 2.0, 2.0), Color("#FFE28A"))


func _draw_vanguard_status(canvas: CanvasItem, pos: Vector2, t: Dictionary) -> void:
	var base_y := floorf(pos.y + 9.0)
	var max_hp := float(t.get("max_hp", 0.0))
	if max_hp > 0.0:
		var vh_w := 24.0
		var vh_r := clampf(float(t.get("hp", 0.0)) / max_hp, 0.0, 1.0)
		var hp_col := Color("#3CE8B5").lerp(COL_AMBER, 1.0 - (vh_r - 0.5) * 2.0) if vh_r > 0.5 else COL_DANGER.lerp(COL_AMBER, vh_r * 2.0)
		canvas.draw_rect(Rect2(floor(pos.x - vh_w * 0.5) - 1.5, base_y - 1.5, vh_w + 3.0, 6.0), Color(0.04, 0.06, 0.09, 0.92))
		canvas.draw_rect(Rect2(floor(pos.x - vh_w * 0.5), base_y, ceil(vh_w * vh_r), 3.0), hp_col)

	var bcap := int(t.get("block_cap", 0))
	if bcap <= 0:
		return
	var bcur := (t.get("blocked_enemy_ids", []) as Array).size()
	var pip_y := base_y + 5.5
	var total_w := float(bcap) * 6.0 - 1.0
	var start_x := floorf(pos.x - total_w * 0.5)
	canvas.draw_rect(Rect2(start_x - 1.5, pip_y - 1.5, total_w + 3.0, 8.0), Color(0.04, 0.06, 0.09, 0.92))
	for bi in range(bcap):
		var bx := start_x + float(bi) * 6.0
		if bi < bcur:
			canvas.draw_rect(Rect2(bx, pip_y, 5.0, 5.0), COL_TEAL)
			canvas.draw_rect(Rect2(bx + 1.5, pip_y + 1.5, 2.0, 2.0), COL_OC_GOLD)
		else:
			# Filled outer + hollow inner avoids GL subpixel outline loss on small rects
			canvas.draw_rect(Rect2(bx, pip_y, 5.0, 5.0), Color("#8AA4C0"))
			canvas.draw_rect(Rect2(bx + 1.5, pip_y + 1.5, 2.0, 2.0), Color("#0B1017"))


func _draw_targeting_badge(canvas: CanvasItem, pos: Vector2, y_top: float, tid: int, t: Dictionary) -> void:
	var mode := String(t.get("targeting_mode", "FIRST")).to_upper()
	if tid != selected_tower_id and mode == "FIRST":
		return
	var lbl := "1ST"
	match mode:
		"STRONGEST": lbl = "MAX"
		"WEAKEST": lbl = "MIN"
		"CLOSEST": lbl = "NEAR"
	var text_w := lbl.length() * 4 - 1
	var px := floorf(pos.x - float(text_w) * 0.5)
	var py := floorf(y_top)
	var pill := Rect2(px - 2.0, py - 1.0, float(text_w) + 4.0, 7.0)
	var elem_col := Color(String(t.get("color", "#2EE6D6")))
	var bdr := COL_AMBER if tid == selected_tower_id else elem_col
	canvas.draw_rect(pill, Color(bdr.r, bdr.g, bdr.b, 0.95))
	canvas.draw_rect(pill.grow(-1.0), Color(0.04, 0.06, 0.10, 0.96))
	_draw_pixel_text(canvas, lbl, Vector2(px, py), COL_OC_GOLD if tid == selected_tower_id else Color("#E6F4F1"))


func _draw_pixel_text(canvas: CanvasItem, text: String, origin: Vector2, col: Color) -> void:
	var ox := floorf(origin.x)
	var oy := floorf(origin.y)
	for i in range(text.length()):
		var ch := text[i]
		if not PIXEL_FONT_3X5.has(ch):
			ox += 4.0
			continue
		var rows: Array = PIXEL_FONT_3X5[ch]
		for ry in range(rows.size()):
			var row_str := String(rows[ry])
			for rx in range(row_str.length()):
				if row_str[rx] == "1":
					canvas.draw_rect(Rect2(ox + float(rx), oy + float(ry), 1.0, 1.0), col)
		ox += 4.0


func _draw_jagged_arc(canvas: CanvasItem, a: Vector2, b: Vector2, outer_col: Color, core_col: Color, glow_w: float, core_w: float, jitter: float) -> void:
	var segs := 6
	var pts := PackedVector2Array()
	var perp := (b - a).normalized().orthogonal()
	for i in range(segs + 1):
		var t := float(i) / float(segs)
		var p := a.lerp(b, t)
		if i > 0 and i < segs:
			p += perp * sin(_time * 28.0 + float(i) * 2.7) * jitter
		pts.append(p)
	canvas.draw_polyline(pts, Color(outer_col.r, outer_col.g, outer_col.b, 0.48), glow_w)
	canvas.draw_polyline(pts, core_col, core_w)


func _draw_frozen_ice_cages(canvas: CanvasItem) -> void:
	# Translucent crystalline angular ice cage around any enemy frozen by CRYO!
	for enemy in sim.enemies:
		if not bool(enemy["alive"]) or float(enemy.get("freeze_timer", 0.0)) <= 0.0:
			continue
		var pos := grid_to_iso(float(enemy["fx"]), float(enemy["fy"]), 1.5) + _get_enemy_shift_offset(enemy)
		var is_boss := bool(enemy["is_boss"])
		var rw := 15.0 if is_boss else 9.5
		var rh := 31.0 if is_boss else 19.0
		var base_l := pos + Vector2(-rw, 0.0)
		var base_f := pos + Vector2(0.0, rw * 0.45)
		var base_r := pos + Vector2(rw, 0.0)
		var base_b := pos + Vector2(0.0, -rw * 0.45)
		var top_l := pos + Vector2(-rw * 0.65, -rh * 0.85)
		var top_r := pos + Vector2(rw * 0.65, -rh * 0.85)
		var apex := pos + Vector2(0.0, -rh)
		var fill_a := 0.20 if reduce_flashing else 0.28
		var edge_a := REDUCED_FLASH_ALPHA_CAP if reduce_flashing else 0.86
		canvas.draw_colored_polygon(PackedVector2Array([base_l, base_f, apex, top_l]), Color(0.43, 0.76, 1.0, fill_a))
		canvas.draw_colored_polygon(PackedVector2Array([base_f, base_r, top_r, apex]), Color(0.28, 0.64, 0.94, fill_a * 1.15))
		var rim_col := Color(0.86, 0.97, 1.0, edge_a)
		canvas.draw_polyline(PackedVector2Array([base_l, base_f, base_r, top_r, apex, top_l, base_l]), rim_col, 1.5)
		canvas.draw_line(base_f, apex, Color(1.0, 1.0, 1.0, edge_a * 0.78), 1.5)
		canvas.draw_line(base_b, top_l, Color(0.55, 0.86, 1.0, edge_a * 0.42), 1.4)
		canvas.draw_line(base_b, top_r, Color(0.55, 0.86, 1.0, edge_a * 0.42), 1.4)


func _draw_element_attack_vfx(canvas: CanvasItem) -> void:
	for fx in _element_vfx:
		var t := clampf(float(fx["age"]) / maxf(0.01, float(fx["life"])), 0.0, 1.0)
		var fade := 1.0 - t * t
		var a_cap := REDUCED_FLASH_ALPHA_CAP if reduce_flashing else 1.0
		var alpha := fade * a_cap
		var tag := String(fx["tag"])
		var seed_i := int(fx["seed"])
		var pa := grid_to_iso(float(fx["from_fx"]), float(fx["from_fy"]), 18.0)
		var pb := grid_to_iso(float(fx["to_fx"]), float(fx["to_fy"]), 9.5)
		var delta_ab := pb - pa
		var atk_dir := delta_ab.normalized() if delta_ab.length() > 0.5 else Vector2(1.0, 0.0)
		var atk_perp := Vector2(-atk_dir.y, atk_dir.x)
		var atk_ang := atan2(atk_dir.y, atk_dir.x)

		# Subtle crisp impact glint paired with directional elemental attack arcs (restored custom PYRO/CRYO/KINETIC/AETHER VFX!)
		if _tex_elem_vfx.has(tag) and t < 0.35:
			var vtex: Texture2D = _tex_elem_vfx[tag] as Texture2D
			var pop_s := lerpf(0.50, 0.92, clampf(t / 0.35, 0.0, 1.0))
			var sz := 22.0 * pop_s
			canvas.draw_texture_rect(vtex, Rect2(pb.x - sz * 0.5, pb.y - sz * 0.5, sz, sz), false, Color(1.0, 1.0, 1.0, alpha * 0.52))

		match tag:
			"PYRO":
				# Sweeping crimson-orange-gold crescent wyrm-slash arc + 4 rising ember pixels
				var slash_r := lerpf(10.0, 26.0, 1.0 - pow(1.0 - t, 2.2))
				var sweep_mid := atk_ang + lerpf(-0.95, 0.65, t)
				var outer_pts := PackedVector2Array()
				var core_pts := PackedVector2Array()
				for si in range(9):
					var u := float(si) / 8.0
					var ang := sweep_mid + lerpf(-1.05, 1.05, u)
					var radial := sin(u * PI)
					outer_pts.append(pb + Vector2(cos(ang) * slash_r, sin(ang) * slash_r * 0.58))
					core_pts.append(pb + Vector2(cos(ang) * (slash_r - 2.0 * radial), sin(ang) * (slash_r - 2.0 * radial) * 0.58))
				canvas.draw_polyline(outer_pts, Color(0.84, 0.16, 0.14, 0.68 * alpha), 6.0 * (1.0 - t * 0.45))
				canvas.draw_polyline(core_pts, Color(1.0, 0.42, 0.12, 0.90 * alpha), 3.6 * (1.0 - t * 0.4))
				canvas.draw_polyline(core_pts, Color(1.0, 0.93, 0.68, 0.92 * alpha), 1.6)
				for ei in range(4):
					var e_off := sin(float(seed_i * 7 + ei * 13)) * 13.5
					var ex := floorf(pb.x + e_off + cos(float(ei) * 1.9 + float(seed_i)) * t * 8.0)
					var ey := floorf(pb.y - 3.0 - t * (16.0 + float(ei) * 4.0))
					var ec := Color("#FFD166") if (ei % 2 == 0) else Color("#FF6B1A")
					ec.a = alpha * 0.95
					canvas.draw_rect(Rect2(ex, ey, 2.4, 2.4), ec)
			"VOLT":
				# Jagged multi-segment branching white-cyan chain-lightning forks
				var hops: Array[Vector2] = [pa, pb]
				var chains: Array = fx["chain_pts"]
				for cp_v in chains:
					var cp := cp_v as Vector2
					hops.append(grid_to_iso(cp.x, cp.y, 9.5))
				for hi in range(hops.size() - 1):
					var ha := hops[hi]
					var hb := hops[hi + 1]
					var hdir := hb - ha
					var hlen := hdir.length()
					if hlen < 1.0:
						continue
					var hperp := Vector2(-hdir.y, hdir.x) / hlen
					var segs := 5
					var bolt_pts := PackedVector2Array()
					for si in range(segs + 1):
						var u := float(si) / float(segs)
						var bp := ha.lerp(hb, u)
						if si > 0 and si < segs:
							var j_val := sin(float(seed_i * 11 + hi * 17 + si * 29)) * minf(7.5, hlen * 0.18)
							bp += hperp * j_val
						bolt_pts.append(bp)
					canvas.draw_polyline(bolt_pts, Color(0.0, 0.85, 1.0, 0.56 * alpha), 4.8)
					canvas.draw_polyline(bolt_pts, Color(0.90, 0.99, 1.0, 0.94 * alpha), 1.8)
					# 1-2 short jagged side branch forks
					for bi: int in [1, 3]:
						if bi < bolt_pts.size() - 1 and ((seed_i + hi + bi) % 2 == 0):
							var root_p := bolt_pts[bi]
							var side := 1.0 if ((seed_i + bi) % 4 < 2) else -1.0
							var mid_f := root_p + hdir.normalized() * 5.5 + hperp * side * 5.5
							var end_f := mid_f + hdir.normalized() * 4.0 + hperp * side * 4.8
							canvas.draw_polyline(PackedVector2Array([root_p, mid_f, end_f]), Color(0.35, 0.95, 1.0, 0.72 * alpha), 1.5)
			"CORRODE":
				# Twin parallel emerald-jade railgun tracers + expanding acid mist ring + 3 splatters
				var offset_vec := atk_perp * 3.8
				for rail_s: float in [-1.0, 1.0]:
					var r_a := pa + offset_vec * rail_s
					var r_b := pb + offset_vec * rail_s
					canvas.draw_line(r_a, r_b, Color(0.22, 0.78, 0.34, 0.55 * alpha), 3.8 * (1.0 - t * 0.5))
					canvas.draw_line(r_a, r_b, Color(0.76, 1.0, 0.64, 0.92 * alpha), 1.6)
				var acid_r := lerpf(5.0, 21.5, 1.0 - pow(1.0 - t, 2.4))
				var ring_pts := PackedVector2Array()
				for k in range(17):
					var ang := float(k) / 16.0 * TAU
					ring_pts.append(pb + Vector2(cos(ang) * acid_r, sin(ang) * acid_r * 0.48))
				canvas.draw_polyline(ring_pts, Color(0.48, 0.90, 0.51, 0.85 * alpha), 2.2)
				for si in range(3):
					var s_ang := float(si) * (TAU / 3.0) + float(seed_i) * 0.7
					var sd := t * 14.0 + 4.8
					var sp_p := pb + Vector2(cos(s_ang) * sd, sin(s_ang) * sd * 0.48 - sin(t * PI) * 6.5)
					canvas.draw_rect(Rect2(floorf(sp_p.x), floorf(sp_p.y), 3.0, 3.0), Color(0.50, 0.96, 0.48, 0.92 * alpha))
			"CRYO":
				# Hexagonal 6-spoked diamond frost crystal nova shatter at impact
				var nova_r := lerpf(6.0, 21.5, 1.0 - pow(1.0 - t, 2.6))
				var base_rot := float(seed_i) * 0.18 + t * 0.4
				for k in range(6):
					var ang := base_rot + float(k) * (TAU / 6.0)
					var dir_k := Vector2(cos(ang), sin(ang) * 0.54)
					var tip := pb + dir_k * nova_r
					var mid_k := pb + dir_k * (nova_r * 0.58)
					var p_k := Vector2(-dir_k.y, dir_k.x) * 3.5
					canvas.draw_line(pb, tip, Color(0.32, 0.80, 1.0, 0.62 * alpha), 3.2 * (1.0 - t * 0.4))
					canvas.draw_line(pb, tip, Color(0.92, 0.99, 1.0, 0.92 * alpha), 1.5)
					canvas.draw_line(mid_k - p_k, mid_k + p_k, Color(0.68, 0.92, 1.0, 0.82 * alpha), 1.5)
			"KINETIC":
				# Shimmering golden mirror-shard fan reflection (3 shards) + twin concentric seismic rings
				for r_i in range(2):
					var rt := clampf(t - float(r_i) * 0.18, 0.0, 1.0)
					if rt > 0.0:
						var s_rad := lerpf(5.5, 25.0 - float(r_i) * 6.0, 1.0 - pow(1.0 - rt, 2.4))
						var spts := PackedVector2Array()
						for k in range(19):
							var ang := float(k) / 18.0 * TAU
							spts.append(pb + Vector2(cos(ang) * s_rad, sin(ang) * s_rad * 0.48))
						canvas.draw_polyline(spts, Color(0.96, 0.77, 0.19, (1.0 - rt) * 0.88 * a_cap), 2.3 - float(r_i) * 0.6)
				for fi: int in [-1, 0, 1]:
					var fan_ang := atk_ang + float(fi) * 0.68
					var f_dir := Vector2(cos(fan_ang), sin(fan_ang) * 0.65)
					var f_perp := Vector2(-f_dir.y, f_dir.x)
					var f_dist := lerpf(3.2, 18.0, 1.0 - pow(1.0 - t, 2.0))
					var fc := pb + f_dir * f_dist
					canvas.draw_colored_polygon(PackedVector2Array([
						fc + f_dir * 6.0,
						fc + f_perp * 2.5,
						fc - f_dir * 3.5,
						fc - f_perp * 2.5,
					]), Color(0.96, 0.80, 0.25, 0.88 * alpha))
					canvas.draw_line(fc - f_dir * 2.4, fc + f_dir * 5.5, Color(1.0, 0.97, 0.78, 0.92 * alpha), 1.5)
			"AETHER":
				# Sweeping obsidian-violet eclipse crescent wave + rotating singularity vortex arcs
				var ec_r := lerpf(9.5, 24.5, 1.0 - pow(1.0 - t, 2.2))
				var ec_mid := atk_ang + lerpf(-0.7, 0.9, t)
				var ec_pts := PackedVector2Array()
				for si in range(9):
					var u := float(si) / 8.0
					var ang := ec_mid + lerpf(-1.1, 1.1, u)
					ec_pts.append(pb + Vector2(cos(ang) * ec_r, sin(ang) * ec_r * 0.56))
				canvas.draw_polyline(ec_pts, Color(0.10, 0.05, 0.18, 0.78 * alpha), 6.2 * (1.0 - t * 0.35))
				canvas.draw_polyline(ec_pts, Color(0.62, 0.30, 0.87, 0.92 * alpha), 3.6 * (1.0 - t * 0.35))
				canvas.draw_polyline(ec_pts, Color(0.95, 0.88, 1.0, 0.90 * alpha), 1.5)
				# Two opposing rotating void singularity vortex arcs pulling inward
				var v_r := lerpf(18.0, 6.5, t)
				for vi in range(2):
					var v_pts := PackedVector2Array()
					var v_base := float(vi) * PI + t * 5.2 + float(seed_i) * 0.4
					for si in range(7):
						var u := float(si) / 6.0
						var va := v_base + u * 1.65
						var rr := v_r * lerpf(1.15, 0.55, u)
						v_pts.append(pb + Vector2(cos(va) * rr, sin(va) * rr * 0.52))
					canvas.draw_polyline(v_pts, Color(0.72, 0.46, 0.98, 0.85 * alpha), 1.8)
			_:
				var g_r := lerpf(4.8, 16.0, t)
				var g_pts := PackedVector2Array()
				for k in range(13):
					var ang := float(k) / 12.0 * TAU
					g_pts.append(pb + Vector2(cos(ang) * g_r, sin(ang) * g_r * 0.48))
				canvas.draw_polyline(g_pts, Color(0.95, 0.82, 0.48, 0.78 * alpha), 1.8)
