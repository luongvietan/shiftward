class_name VoxelStackNode
extends Node2D
## Dual-Mode HD-2D Pixel Sprite & Articulated Voxel Sprite-Stacking Renderer.
## - Default gameplay mode (z_stretch <= 1.45): Renders Nano Banana 3 high-detail pixel-art
##   sprites + tangent-space normal maps via hd2d_sprite_lit.gdshader for cohesive HD-2D
##   tactical diorama quality (Triangle Strategy x The Last Spell x Vespera).
## - X-Ray Slice mode (z_stretch > 1.45, toggled via V key): Seamlessly switches to the
##   2.15x vertical voxel slice stack inspection shader (voxel_slice_lit.gdshader).
## Preserves 100% of VoxelStackNode public properties, state cache & test_game_feel.gd contracts.

const VoxelSliceShader = preload("res://src/shaders/voxel_slice_lit.gdshader")
const Hd2dSpriteShader = preload("res://src/shaders/hd2d_sprite_lit.gdshader")

static var _manifest: Dictionary = {}
static var _albedo_cache: Dictionary = {}
static var _normal_cache: Dictionary = {}
static var _white_tex: ImageTexture = null

# Per-model display tuning in logical 640x360 pixels: { "scale": float, "y_off": float, "can_flip": bool }
const HD2D_MODEL_TUNING: Dictionary = {
	"legend_L01": { "scale": 0.90, "y_off": 4.5, "can_flip": true },
	"legend_L02": { "scale": 0.90, "y_off": 4.5, "can_flip": true },
	"legend_L03": { "scale": 0.90, "y_off": 4.5, "can_flip": true },
	"legend_L04": { "scale": 0.90, "y_off": 4.5, "can_flip": true },
	"legend_L05": { "scale": 0.90, "y_off": 4.5, "can_flip": true },
	"legend_L06": { "scale": 0.91, "y_off": 4.5, "can_flip": true },
	"enemy_crawler": { "scale": 0.68, "y_off": 4.5, "can_flip": true },
	"enemy_sprinter": { "scale": 0.72, "y_off": 4.5, "can_flip": true },
	"enemy_golem": { "scale": 0.86, "y_off": 5.0, "can_flip": true },
	"enemy_aegis_weaver": { "scale": 0.84, "y_off": 2.0, "can_flip": true },
	"enemy_rift_stalker": { "scale": 0.80, "y_off": 4.5, "can_flip": true },
	"enemy_anchor_brute": { "scale": 1.18, "y_off": 6.5, "can_flip": true },
	"landmark_core": { "scale": 0.84, "y_off": 10.0, "can_flip": false },
	"landmark_anchor": { "scale": 0.84, "y_off": 10.0, "can_flip": false },
	"prop_sakura_tree": { "scale": 0.82, "y_off": 5.0, "can_flip": false },
	"prop_pine_tree": { "scale": 0.82, "y_off": 5.0, "can_flip": false },
	"prop_windsock": { "scale": 0.74, "y_off": 4.0, "can_flip": false },
}


static func get_white_tex() -> ImageTexture:
	if _white_tex == null:
		var img := Image.create(1, 1, false, Image.FORMAT_RGBA8)
		img.fill(Color.WHITE)
		_white_tex = ImageTexture.create_from_image(img)
	return _white_tex


var model_name: String = ""
var slice_sx: int = 22
var slice_sy: int = 22
var slice_sz: int = 14
var quad_w: float = 48.0
var quad_h: float = 80.0
var anchor_local: Vector2 = Vector2(24.0, 64.0)
var base_pixel_scale: float = 1.0:
	set(v):
		if not is_equal_approx(base_pixel_scale, v):
			base_pixel_scale = v
			queue_redraw()
var _mat: ShaderMaterial
var _hd2d_mat: ShaderMaterial = null
var _hd2d_tex: Texture2D = null
var _hd2d_nrm: Texture2D = null
var _hd2d_quad_w: float = 64.0
var _hd2d_quad_h: float = 64.0
var _hd2d_anchor: Vector2 = Vector2(32.0, 60.0)
var _hd2d_can_flip: bool = false
var _using_hd2d: bool = false
var _c_flip_x: float = 0.0
var _c_breathe: float = 0.0

var _has_state_cache: bool = false
var _c_yaw: float = 0.0
var _c_z_stretch: float = 1.0
var _c_wind: Vector2 = Vector2.ZERO
var _c_cloud: float = 0.0
var _c_fire: float = 0.0
var _c_oc: float = 0.0
var _c_freeze: float = 0.0
var _c_flash: float = 0.0
var _c_flash_col: Color = Color(0.96, 0.76, 0.42)
var _c_opacity: float = 1.0
var _c_hero_rim: float = 0.0
var _c_rim_tint: Color = Color(0.95, 0.84, 0.56)


static func _ensure_manifest() -> void:
	if not _manifest.is_empty():
		return
	var p := "res://assets/voxels/voxel_manifest.json"
	if FileAccess.file_exists(p):
		var txt := FileAccess.get_file_as_string(p)
		var parsed: Variant = JSON.parse_string(txt)
		if parsed is Dictionary:
			_manifest = parsed


static func get_model_meta(mname: String) -> Dictionary:
	_ensure_manifest()
	return _manifest.get(mname, {})


static func has_model(mname: String) -> bool:
	_ensure_manifest()
	return _manifest.has(mname) or ArtRegistry.HD2D_UNIT_PATHS.has(mname)


static func reload_manifest() -> void:
	_manifest.clear()
	_ensure_manifest()


static func _load_strip(cache: Dictionary, path: String) -> Texture2D:
	if cache.has(path):
		return cache[path] as Texture2D
	if ResourceLoader.exists(path):
		var tex := load(path) as Texture2D
		if tex != null:
			cache[path] = tex
			return tex
	if FileAccess.file_exists(path):
		var img := Image.load_from_file(ProjectSettings.globalize_path(path))
		if img != null and not img.is_empty():
			var itex := ImageTexture.create_from_image(img)
			cache[path] = itex
			return itex
	return null


func setup_model(mname: String) -> void:
	if model_name == mname and (_mat != null or _hd2d_mat != null):
		return
	_ensure_manifest()
	model_name = mname
	var meta: Dictionary = _manifest.get(mname, {})
	slice_sx = int(meta.get("sx", 22))
	slice_sy = int(meta.get("sy", 22))
	slice_sz = int(meta.get("sz", 14))

	var max_xy := float(maxi(slice_sx, slice_sy))
	quad_w = ceil(max_xy * 1.55 + 18.0)
	quad_h = ceil(float(slice_sz) * 2.38 + max_xy * 1.15 + 14.0)
	anchor_local = Vector2(quad_w * 0.5, quad_h - max_xy * 0.52 - 5.0)

	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = VoxelSliceShader

	var alb_path := String(meta.get("albedo", ""))
	var nrm_path := String(meta.get("normal", ""))
	var alb_tex := _load_strip(_albedo_cache, alb_path)
	var nrm_tex := _load_strip(_normal_cache, nrm_path)

	_mat.set_shader_parameter("albedo_strip", alb_tex)
	_mat.set_shader_parameter("normal_strip", nrm_tex)
	_mat.set_shader_parameter("slice_sx", slice_sx)
	_mat.set_shader_parameter("slice_sy", slice_sy)
	_mat.set_shader_parameter("slice_sz", slice_sz)
	_mat.set_shader_parameter("quad_size", Vector2(quad_w, quad_h))
	_mat.set_shader_parameter("base_anchor", anchor_local)
	_mat.set_shader_parameter("iso_squash", 0.56)

	# Bind Painted 2.5D Tabletop Miniature Sprite + Normal Map (auto-normalized cleanly from 64px..256px textures!)
	var hd2d_bundle := ArtRegistry.get_hd2d_unit(mname)
	if not hd2d_bundle.is_empty():
		_hd2d_tex = hd2d_bundle.get("albedo") as Texture2D
		_hd2d_nrm = hd2d_bundle.get("normal") as Texture2D
		var tsz := _hd2d_tex.get_size()
		var tune: Dictionary = HD2D_MODEL_TUNING.get(mname, { "scale": 0.88, "y_off": 4.0, "can_flip": true })
		var max_dim := maxf(1.0, maxf(tsz.x, tsz.y))
		var norm_s := 64.0 / max_dim if max_dim > 96.0 else 1.0
		var sc := float(tune.get("scale", 0.88)) * norm_s
		var y_off := float(tune.get("y_off", 4.0))
		_hd2d_can_flip = bool(tune.get("can_flip", true))
		_hd2d_quad_w = tsz.x * sc
		_hd2d_quad_h = tsz.y * sc
		_hd2d_anchor = Vector2(_hd2d_quad_w * 0.5, _hd2d_quad_h - y_off)
		if _hd2d_mat == null:
			_hd2d_mat = ShaderMaterial.new()
			_hd2d_mat.shader = Hd2dSpriteShader
		_hd2d_mat.set_shader_parameter("albedo_tex", _hd2d_tex)
		if _hd2d_nrm != null:
			_hd2d_mat.set_shader_parameter("normal_tex", _hd2d_nrm)
			_hd2d_mat.set_shader_parameter("has_normal", 1.0)
		else:
			_hd2d_mat.set_shader_parameter("has_normal", 0.0)
		_using_hd2d = true
		material = _hd2d_mat
	else:
		_hd2d_tex = null
		_hd2d_nrm = null
		_using_hd2d = false
		material = _mat

	_has_state_cache = false
	queue_redraw()


func _draw() -> void:
	if _using_hd2d and _hd2d_tex != null:
		# HD-2D sprite uses its tuned logical pixel size cleanly independent of legacy voxel base_pixel_scale
		var pts_h := PackedVector2Array([
			Vector2(-_hd2d_anchor.x, -_hd2d_anchor.y),
			Vector2(_hd2d_quad_w - _hd2d_anchor.x, -_hd2d_anchor.y),
			Vector2(_hd2d_quad_w - _hd2d_anchor.x, _hd2d_quad_h - _hd2d_anchor.y),
			Vector2(-_hd2d_anchor.x, _hd2d_quad_h - _hd2d_anchor.y),
		])
		var uvs_h := PackedVector2Array([
			Vector2(0.0, 0.0),
			Vector2(1.0, 0.0),
			Vector2(1.0, 1.0),
			Vector2(0.0, 1.0),
		])
		var cols_h := PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])
		draw_polygon(pts_h, cols_h, uvs_h, get_white_tex())
		return

	var pts := PackedVector2Array([
		Vector2(-anchor_local.x, -anchor_local.y) * base_pixel_scale,
		Vector2(quad_w - anchor_local.x, -anchor_local.y) * base_pixel_scale,
		Vector2(quad_w - anchor_local.x, quad_h - anchor_local.y) * base_pixel_scale,
		Vector2(-anchor_local.x, quad_h - anchor_local.y) * base_pixel_scale,
	])
	var uvs := PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(1.0, 0.0),
		Vector2(1.0, 1.0),
		Vector2(0.0, 1.0),
	])
	var cols := PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])
	draw_polygon(pts, cols, uvs, get_white_tex())


func _exit_tree() -> void:
	scale = Vector2.ONE


func update_state(
	screen_anchor: Vector2,
	phys_depth_z: int,
	yaw_rad: float,
	z_stretch_val: float,
	wind_bend_vec: Vector2 = Vector2.ZERO,
	cloud_dim_val: float = 0.0,
	firelight_m_val: float = 0.0,
	overclock_val: float = 0.0,
	freeze_val: float = 0.0,
	hit_flash_val: float = 0.0,
	squash_scale: Vector2 = Vector2.ONE,
	hit_flash_color: Color = Color(0.96, 0.76, 0.42),
	opacity_val: float = 1.0,
	hero_rim_boost_val: float = 0.0,
	rim_tint_color: Color = Color(0.95, 0.84, 0.56),
	tilt_rad: float = 0.0,
	idle_breathe_val: float = 0.0
) -> void:
	position = Vector2(round(screen_anchor.x), round(screen_anchor.y))
	scale = squash_scale
	rotation = tilt_rad
	z_index = phys_depth_z
	var clamped_flash := clampf(hit_flash_val, 0.0, 0.58)
	var clamped_opacity := clampf(opacity_val, 0.0, 1.0)
	var clamped_rim := clampf(hero_rim_boost_val, 0.0, 1.5)

	# Always stay in unified Painted 2.5D miniature renderer (X-Ray V key now draws a clean tactical blueprint overlay — no Lego voxel swap!)
	var want_hd2d := (_hd2d_tex != null and _hd2d_mat != null)
	if want_hd2d != _using_hd2d:
		_using_hd2d = want_hd2d
		material = _hd2d_mat if _using_hd2d else _mat
		_has_state_cache = false
		queue_redraw()

	# Compute facing horizontal flip for HD-2D sprites (Legends face +Y at yaw=0; Enemies face +X at yaw=0)
	var want_flip := 0.0
	if _hd2d_can_flip:
		if model_name.begins_with("legend_"):
			want_flip = 1.0 if cos(yaw_rad + PI * 0.5) < -0.18 else 0.0
		elif model_name.begins_with("enemy_"):
			want_flip = 1.0 if cos(yaw_rad) < -0.18 else 0.0

	if _using_hd2d and _hd2d_mat != null:
		if not _has_state_cache or not is_equal_approx(_c_flip_x, want_flip):
			_c_flip_x = want_flip
			_hd2d_mat.set_shader_parameter("flip_x", want_flip)
		if not _has_state_cache or not is_equal_approx(_c_breathe, idle_breathe_val):
			_c_breathe = idle_breathe_val
			_hd2d_mat.set_shader_parameter("idle_breathe", idle_breathe_val)
		if not _has_state_cache or not _c_wind.is_equal_approx(wind_bend_vec):
			_c_wind = wind_bend_vec
			_hd2d_mat.set_shader_parameter("wind_bend", wind_bend_vec)
		if not _has_state_cache or not is_equal_approx(_c_cloud, cloud_dim_val):
			_c_cloud = cloud_dim_val
			_hd2d_mat.set_shader_parameter("cloud_dim", cloud_dim_val)
		if not _has_state_cache or not is_equal_approx(_c_fire, firelight_m_val):
			_c_fire = firelight_m_val
			_hd2d_mat.set_shader_parameter("firelight_m", firelight_m_val)
		if not _has_state_cache or not is_equal_approx(_c_oc, overclock_val):
			_c_oc = overclock_val
			_hd2d_mat.set_shader_parameter("overclock_glow", overclock_val)
		if not _has_state_cache or not is_equal_approx(_c_freeze, freeze_val):
			_c_freeze = freeze_val
			_hd2d_mat.set_shader_parameter("freeze_tint", freeze_val)
		if not _has_state_cache or not is_equal_approx(_c_flash, clamped_flash):
			_c_flash = clamped_flash
			_hd2d_mat.set_shader_parameter("hit_flash", clamped_flash)
		if not _has_state_cache or not _c_flash_col.is_equal_approx(hit_flash_color):
			_c_flash_col = hit_flash_color
			_hd2d_mat.set_shader_parameter("hit_flash_color", Vector3(hit_flash_color.r, hit_flash_color.g, hit_flash_color.b))
		if not _has_state_cache or not is_equal_approx(_c_opacity, clamped_opacity):
			_c_opacity = clamped_opacity
			_hd2d_mat.set_shader_parameter("opacity", clamped_opacity)
		if not _has_state_cache or not is_equal_approx(_c_hero_rim, clamped_rim):
			_c_hero_rim = clamped_rim
			_hd2d_mat.set_shader_parameter("hero_rim_boost", clamped_rim)
		if not _has_state_cache or not _c_rim_tint.is_equal_approx(rim_tint_color):
			_c_rim_tint = rim_tint_color
			_hd2d_mat.set_shader_parameter("rim_tint", Vector3(rim_tint_color.r, rim_tint_color.g, rim_tint_color.b))
		_c_yaw = yaw_rad
		_c_z_stretch = z_stretch_val
		_has_state_cache = true
		return

	if _mat != null:
		if not _has_state_cache or not is_equal_approx(_c_yaw, yaw_rad):
			_c_yaw = yaw_rad
			_mat.set_shader_parameter("yaw", yaw_rad)
		if not _has_state_cache or not is_equal_approx(_c_z_stretch, z_stretch_val):
			_c_z_stretch = z_stretch_val
			_mat.set_shader_parameter("z_stretch", z_stretch_val)
		if not _has_state_cache or not _c_wind.is_equal_approx(wind_bend_vec):
			_c_wind = wind_bend_vec
			_mat.set_shader_parameter("wind_bend", wind_bend_vec)
		if not _has_state_cache or not is_equal_approx(_c_cloud, cloud_dim_val):
			_c_cloud = cloud_dim_val
			_mat.set_shader_parameter("cloud_dim", cloud_dim_val)
		if not _has_state_cache or not is_equal_approx(_c_fire, firelight_m_val):
			_c_fire = firelight_m_val
			_mat.set_shader_parameter("firelight_m", firelight_m_val)
		if not _has_state_cache or not is_equal_approx(_c_oc, overclock_val):
			_c_oc = overclock_val
			_mat.set_shader_parameter("overclock_glow", overclock_val)
		if not _has_state_cache or not is_equal_approx(_c_freeze, freeze_val):
			_c_freeze = freeze_val
			_mat.set_shader_parameter("freeze_tint", freeze_val)
		if not _has_state_cache or not is_equal_approx(_c_flash, clamped_flash):
			_c_flash = clamped_flash
			_mat.set_shader_parameter("hit_flash", clamped_flash)
		if not _has_state_cache or not _c_flash_col.is_equal_approx(hit_flash_color):
			_c_flash_col = hit_flash_color
			_mat.set_shader_parameter("hit_flash_color", Vector3(hit_flash_color.r, hit_flash_color.g, hit_flash_color.b))
		if not _has_state_cache or not is_equal_approx(_c_opacity, clamped_opacity):
			_c_opacity = clamped_opacity
			_mat.set_shader_parameter("opacity", clamped_opacity)
		if not _has_state_cache or not is_equal_approx(_c_hero_rim, clamped_rim):
			_c_hero_rim = clamped_rim
			_mat.set_shader_parameter("hero_rim_boost", clamped_rim)
		if not _has_state_cache or not _c_rim_tint.is_equal_approx(rim_tint_color):
			_c_rim_tint = rim_tint_color
			_mat.set_shader_parameter("rim_tint", Vector3(rim_tint_color.r, rim_tint_color.g, rim_tint_color.b))
		_has_state_cache = true
