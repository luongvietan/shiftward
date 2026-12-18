extends Node
## Renders GPU contact sheets for SHIFTWARD v0.4 (All 6 Legends: L01–L06):
##  1. media/legends_holo_contact_sheet.png (All 6 Legends via live relight_holo_card.gdshader!)
##  2. media/legends_ply2d_contact_sheet.png (All 6 2.5D Voxel Legends Normal + 2.15x X-Ray via VoxelStackNode!)

const DataRegistryScript = preload("res://src/autoloads/data_registry.gd")

var _frames: int = 0
var _vp_holo: SubViewport
var _vp_ply: SubViewport


func _ready() -> void:
	var data: Dictionary = DataRegistryScript.load_bundle_static()
	var ids: Array[String] = ["L01", "L02", "L03", "L04", "L05", "L06"]

	# 1. HOLO 6-LEGEND LIVE SHADER SHOWCASE (1560 x 520)
	_vp_holo = SubViewport.new()
	_vp_holo.size = Vector2i(1640, 520)
	_vp_holo.transparent_bg = false
	_vp_holo.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_vp_holo)

	var hbg := ColorRect.new()
	hbg.size = Vector2(1640, 520)
	hbg.color = Color("#090D16")
	_vp_holo.add_child(hbg)

	var htitle := Label.new()
	htitle.text = "SHIFTWARD v0.4 — 6 HOLOGRAPHIC LEGENDS (LIVE GODOT 4.7 BANANA-RELIGHT-CARD POM+GGX SHADER)"
	htitle.position = Vector2(36, 22)
	htitle.add_theme_font_override("font", ShiftwardTheme.get_font_bold())
	htitle.add_theme_font_size_override("font_size", 21)
	htitle.add_theme_color_override("font_color", ShiftwardTheme.COL_AMBER_LIGHT)
	_vp_holo.add_child(htitle)

	var finishes := [1, 3, 2, 3, 4, 3]
	var fin_labels := ["SAR ETCH", "SSR PRISM", "COSMOS", "SSR PRISM", "24K GOLD", "SSR PRISM"]
	var seals := ["BULWARK", "VOLTAIC", "SWIFT", "COOLING", "BLOODFORGE", "RESONANT"]
	for i in range(ids.size()):
		var lid := ids[i]
		var ldef: Dictionary = data["legends"][lid]
		var cdef: Dictionary = data["cards"][lid]
		var cw := CardWidget.new()
		cw.custom_minimum_size = Vector2(246, 350)
		cw.size = Vector2(246, 350)
		cw.position = Vector2(28 + i * 266, 78)
		cw.showcase_mode = true
		cw.custom_light_offset = Vector2(-0.36 + float(i) * 0.14, -0.18)
		var inst := {
			"id": lid,
			"finish_tier": finishes[i],
			"seal_id": seals[i],
			"serial_tag": String(ldef["serial"]),
			"bonus_atk": 20 if finishes[i] >= 3 else 0,
			"bonus_def": 15 if finishes[i] >= 3 else 0,
			"awaken_lv": 3 if finishes[i] >= 3 else 2,
			"battle_mark": "WIN#01 · 18.4k DMG" if finishes[i] == 4 else "",
		}
		_vp_holo.add_child(cw)
		cw.setup(100 + i, cdef, inst, ldef)

		var lbl := Label.new()
		lbl.text = "%s · %s (%s)" % [String(ldef["name"]), String(ldef["tag"]), fin_labels[i]]
		lbl.position = Vector2(28 + i * 266, 444)
		lbl.add_theme_font_override("font", ShiftwardTheme.get_font_bold())
		lbl.add_theme_font_size_override("font_size", 12)
		lbl.add_theme_color_override("font_color", Color("#FFE28A") if finishes[i] == 4 else ShiftwardTheme.element_color(String(ldef["tag"])))
		_vp_holo.add_child(lbl)

	# 2. 2.5D VOXEL SPRITE-STACKED SHOWCASE FOR ALL 6 LEGENDS (Normal + 2.15x X-Ray)
	_vp_ply = SubViewport.new()
	_vp_ply.size = Vector2i(420, 168)
	_vp_ply.transparent_bg = false
	_vp_ply.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	_vp_ply.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_vp_ply)

	var pbg := ColorRect.new()
	pbg.size = Vector2(420, 168)
	pbg.color = Color("#1B2D24")
	_vp_ply.add_child(pbg)

	VoxelStackNode.reload_manifest()
	for i in range(ids.size()):
		var mname := "legend_" + ids[i]
		var cx := 42.0 + float(i) * 67.0
		var vn1 := VoxelStackNode.new()
		vn1.setup_model(mname)
		_vp_ply.add_child(vn1)
		vn1.update_state(Vector2(cx, 66.0), 10 + i, 0.45, 1.0, Vector2.ZERO, 0.0, 0.0, 0.0, 0.0, 0.0, Vector2(1.05, 1.05))

		var vn2 := VoxelStackNode.new()
		vn2.setup_model(mname)
		_vp_ply.add_child(vn2)
		vn2.update_state(Vector2(cx, 152.0), 20 + i, -0.52, 2.15, Vector2.ZERO, 0.0, 0.35, 0.9, 0.0, 0.0, Vector2(0.95, 0.95))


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
