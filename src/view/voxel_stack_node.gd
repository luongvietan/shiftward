class_name VoxelStackNode
extends Node2D
## Lightweight Pure-2D Articulated Voxel Sprite-Stacking Renderer (Zero 3D Meshes, Zero Control overhead).
## Renders horizontal 2D slice strips (<name>_albedo.png & <name>_normal.png) using
## voxel_slice_lit.gdshader with live yaw rotation, quadratic-spring wind bending,
## dynamic 3D normal lighting, material-separated specular, and 2.15x vertical slice expansion.

const VoxelSliceShader = preload("res://src/shaders/voxel_slice_lit.gdshader")

static var _manifest: Dictionary = {}
static var _albedo_cache: Dictionary = {}
static var _normal_cache: Dictionary = {}
static var _white_tex: ImageTexture = null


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
	return _manifest.has(mname)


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
	if model_name == mname and _mat != null:
		return
	_ensure_manifest()
	model_name = mname
	var meta: Dictionary = _manifest.get(mname, {})
	slice_sx = int(meta.get("sx", 22))
	slice_sy = int(meta.get("sy", 22))
	slice_sz = int(meta.get("sz", 14))

	var max_xy := float(maxi(slice_sx, slice_sy))
	# Generous padding prevents clipping even at z_stretch = 2.15 + quadratic wind bend.
	quad_w = ceil(max_xy * 1.55 + 18.0)
	quad_h = ceil(float(slice_sz) * 2.38 + max_xy * 1.15 + 14.0)
	anchor_local = Vector2(quad_w * 0.5, quad_h - max_xy * 0.52 - 5.0)

	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = VoxelSliceShader
		material = _mat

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
	_has_state_cache = false
	queue_redraw()


func _draw() -> void:
	# UV spans [0,1]x[0,1] cleanly across the drawn quad using a 1x1 UV-mapped primitive.
	# Scale ONLY the drawn quad vertices by base_pixel_scale so UV, quad_size, base_anchor,
	# and Node2D.scale (squash_scale resting at exact Vector2.ONE) remain completely intact.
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
	rim_tint_color: Color = Color(0.95, 0.84, 0.56)
) -> void:
	position = Vector2(round(screen_anchor.x), round(screen_anchor.y))
	scale = squash_scale
	z_index = phys_depth_z
	var clamped_flash := clampf(hit_flash_val, 0.0, 0.58)
	var clamped_opacity := clampf(opacity_val, 0.0, 1.0)
	var clamped_rim := clampf(hero_rim_boost_val, 0.0, 1.5)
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
