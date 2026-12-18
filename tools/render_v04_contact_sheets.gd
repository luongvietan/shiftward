extends Node
## Renders GPU contact sheets for SHIFTWARD v0.4 (SSR VESPERA Solo Showcase):
##  1. media/legends_holo_contact_sheet.png (L06 VESPERA across all 5 Finish Tiers via live relight_holo_card.gdshader!)
##  2. media/legends_ply2d_contact_sheet.png (L06 VESPERA Front + 3/4 + 2.15x X-Ray via VoxelStackNode!)

const DataRegistryScript = preload("res://src/autoloads/data_registry.gd")

var _frames: int = 0
var _vp_holo: SubViewport
var _vp_ply: SubViewport


func _ready() -> void:
	var data: Dictionary = DataRegistryScript.load_bundle_static()
	var ldef: Dictionary = data["legends"]["L06"]
	var cdef: Dictionary = data["cards"]["L06"]

	# 1. HOLO 5-FINISH SHOWCASE FOR SSR VESPERA (1560 x 520)
	_vp_holo = SubViewport.new()
	_vp_holo.size = Vector2i(1560, 520)
	_vp_holo.transparent_bg = false
	_vp_holo.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_vp_holo)

	var hbg := ColorRect.new()
	hbg.size = Vector2(1560, 520)
	hbg.color = Color("#090D16")
	_vp_holo.add_child(hbg)

	var htitle := Label.new()
	htitle.text = "SHIFTWARD v0.4 — SSR VESPERA (OBSIDIAN ECLIPSE) • ALL 5 BANANA-RELIGHT-CARD FINISH TIERS"
	htitle.position = Vector2(36, 22)
	htitle.add_theme_font_override("font", ShiftwardTheme.get_font_bold())
	htitle.add_theme_font_size_override("font_size", 22)
	htitle.add_theme_color_override("font_color", ShiftwardTheme.COL_AMBER_LIGHT)
	_vp_holo.add_child(htitle)

	var fin_names := ["0: Lv1 PBR", "1: SAR ETCH", "2: COSMOS", "3: SSR PRISM", "4: 24K GOLD HEIRLOOM"]
	var seals := ["", "COOLING", "SWIFT", "RESONANT", "BLOODFORGE"]
	for i in range(5):
		var cw := CardWidget.new()
		cw.custom_minimum_size = Vector2(264, 375)
		cw.size = Vector2(264, 375)
		cw.position = Vector2(44 + i * 302, 76)
		cw.showcase_mode = true
		cw.custom_light_offset = Vector2(-0.35 + float(i) * 0.18, -0.18)
		var inst := {
			"id": "L06",
			"finish_tier": i,
			"seal_id": seals[i],
			"serial_tag": String(ldef["serial"]),
			"bonus_atk": 20 if i >= 3 else 0,
			"bonus_def": 15 if i >= 3 else 0,
			"awaken_lv": 3 if i >= 3 else (2 if i == 2 else 1),
			"battle_mark": "WIN#01 · 18.4k DMG" if i == 4 else "",
		}
		_vp_holo.add_child(cw)
		cw.setup(100 + i, cdef, inst, ldef)

		var lbl := Label.new()
		lbl.text = fin_names[i]
		lbl.position = Vector2(44 + i * 302, 462)
		lbl.add_theme_font_override("font", ShiftwardTheme.get_font_bold())
		lbl.add_theme_font_size_override("font_size", 14)
		lbl.add_theme_color_override("font_color", Color("#FFE28A") if i == 4 else ShiftwardTheme.COL_AETHER)
		_vp_holo.add_child(lbl)

	# 2. PLY2D 2.5D SPRITE-STACKED SHOWCASE FOR L06 VESPERA (Front, 3/4, Back, 2.15x X-Ray)
	_vp_ply = SubViewport.new()
	_vp_ply.size = Vector2i(320, 120)
	_vp_ply.transparent_bg = false
	_vp_ply.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	_vp_ply.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_vp_ply)

	var pbg := ColorRect.new()
	pbg.size = Vector2(320, 120)
	pbg.color = Color("#1B2D24")
	_vp_ply.add_child(pbg)

	VoxelStackNode.reload_manifest()
	var views := [
		{ "x": 52.0,  "yaw": 0.0,     "xray": false, "oc": false },
		{ "x": 124.0, "yaw": 0.72,    "xray": false, "oc": false },
		{ "x": 196.0, "yaw": PI,      "xray": false, "oc": false },
		{ "x": 268.0, "yaw": -0.65,   "xray": true,  "oc": true  },
	]
	for v in views:
		var vn := VoxelStackNode.new()
		vn.setup_model("legend_L06")
		vn.scale = Vector2(1.15, 1.15)
		vn.position = Vector2(float(v["x"]), 84.0)
		vn.yaw = float(v["yaw"])
		vn.xray_mode = bool(v["xray"])
		vn.overclock_burst = 1.0 if bool(v["oc"]) else 0.0
		_vp_ply.add_child(vn)


func _process(_delta: float) -> void:
	_frames += 1
	if _frames == 8:
		var himg := _vp_holo.get_texture().get_image()
		if himg != null:
			himg.save_png("res://media/legends_holo_contact_sheet.png")
			print("[SAVED] media/legends_holo_contact_sheet.png (%dx%d)" % [himg.get_width(), himg.get_height()])
		var pimg := _vp_ply.get_texture().get_image()
		if pimg != null:
			pimg.resize(pimg.get_width() * 3, pimg.get_height() * 3, Image.INTERPOLATE_NEAREST)
			pimg.save_png("res://media/legends_ply2d_contact_sheet.png")
			print("[SAVED] media/legends_ply2d_contact_sheet.png (%dx%d)" % [pimg.get_width(), pimg.get_height()])
		get_tree().quit(0)
