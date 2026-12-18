extends Node
## Renders museum-grade live GPU contact sheets for SHIFTWARD v0.4:
##  1. media/legends_holo_contact_sheet.png (All 12 Legends L01..L12 via live relight_holo_card.gdshader!)
##  2. media/legends_ply2d_contact_sheet.png (All 12 Legends L01..L12 via live VoxelStackNode + 2.15x X-Ray!)

const DataRegistryScript = preload("res://src/autoloads/data_registry.gd")

var _stage: int = 0
var _frames: int = 0
var _vp_holo: SubViewport
var _vp_ply: SubViewport


func _ready() -> void:
	var data: Dictionary = DataRegistryScript.load_bundle_static()
	var ldefs: Dictionary = data["legends"]
	var cdefs: Dictionary = data["cards"]
	var all_ids: Array[String] = ["L01", "L02", "L03", "L04", "L05", "L06", "L07", "L08", "L09", "L10", "L11", "L12"]

	# 1. HOLO 12-LEGEND CONTACT SHEET (1560 x 880 — 6x2 grid with live POM + GGX tilt!)
	_vp_holo = SubViewport.new()
	_vp_holo.size = Vector2i(1560, 880)
	_vp_holo.transparent_bg = false
	_vp_holo.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_vp_holo)

	var hbg := ColorRect.new()
	hbg.size = Vector2(1560, 880)
	hbg.color = Color("#090D16")
	_vp_holo.add_child(hbg)

	var htitle := Label.new()
	htitle.text = "SHIFTWARD v0.4 — ALL 12 HOLO 3D POM + GGX LEGENDS (RELIC / SAR / COSMOS / SSR PRISM / 24K GOLD)"
	htitle.position = Vector2(34, 18)
	htitle.add_theme_font_override("font", ShiftwardTheme.get_font_bold())
	htitle.add_theme_font_size_override("font_size", 22)
	htitle.add_theme_color_override("font_color", ShiftwardTheme.COL_AMBER_LIGHT)
	_vp_holo.add_child(htitle)

	var showcase_finishes := [1, 1, 2, 2, 2, 3, 2, 1, 3, 2, 3, 4]
	var showcase_seals := ["BLOODFORGE", "VOLTAIC", "COOLING", "SWIFT", "BULWARK", "RESONANT", "VOLTAIC", "BULWARK", "BLOODFORGE", "SWIFT", "RESONANT", "BULWARK"]
	for i in range(12):
		var lid := all_ids[i]
		var col := i % 6
		var row := i / 6
		var cw := CardWidget.new()
		cw.custom_minimum_size = Vector2(226, 336)
		cw.size = Vector2(226, 336)
		cw.position = Vector2(36 + col * 252, 74 + row * 392)
		cw.showcase_mode = true
		cw.custom_light_offset = Vector2(-0.35 if (i % 2 == 0) else 0.35, -0.18)
		var ldef: Dictionary = ldefs[lid]
		var inst := {
			"id": lid,
			"finish_tier": showcase_finishes[i],
			"seal_id": showcase_seals[i],
			"serial_tag": String(ldef["serial"]),
			"bonus_atk": 15 if showcase_finishes[i] >= 3 else 0,
			"bonus_def": 10 if showcase_finishes[i] >= 3 else 0,
			"awaken_lv": 3 if showcase_finishes[i] >= 3 else 1,
			"battle_mark": "WIN#01 · 18.4k DMG" if showcase_finishes[i] == 4 else "",
		}
		_vp_holo.add_child(cw)
		cw.setup(100 + i, cdefs[lid], inst, ldef)

		var lbl := Label.new()
		var fin_names := ["PBR", "SAR ETCH", "COSMOS", "SSR PRISM", "24K GOLD"]
		lbl.text = "%s %s  [%s · %s]" % [lid, String(ldef["name"]), String(ldef["deploy_slot"]), fin_names[showcase_finishes[i]]]
		lbl.position = Vector2(36 + col * 252, 74 + row * 392 + 342)
		lbl.add_theme_font_override("font", ShiftwardTheme.get_font_bold())
		lbl.add_theme_font_size_override("font_size", 12)
		lbl.add_theme_color_override("font_color", ShiftwardTheme.element_color(String(ldef["tag"])))
		_vp_holo.add_child(lbl)

	# 2. PLY2D 12-LEGEND 2.5D SPRITE-STACKED CONTACT SHEET (1440 x 820, 3x nearest upscale!)
	_vp_ply = SubViewport.new()
	_vp_ply.size = Vector2i(480, 274)
	_vp_ply.transparent_bg = false
	_vp_ply.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	_vp_ply.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_vp_ply)

	var pbg := ColorRect.new()
	pbg.size = Vector2(480, 274)
	pbg.color = Color("#1B2D24")
	_vp_ply.add_child(pbg)

	VoxelStackNode.reload_manifest()
	for i in range(12):
		var lid := all_ids[i]
		var col := i % 4
		var row := i / 4
		var cx := 60.0 + float(col) * 120.0
		var cy := 74.0 + float(row) * 86.0
		var mname := "legend_" + lid
		if not VoxelStackNode.has_model(mname):
			continue
		# Front 0°, 3/4 +38°, and 2.15x X-Ray side-by-side!
		var v_front := VoxelStackNode.new()
		_vp_ply.add_child(v_front)
		v_front.setup_model(mname)
		v_front.update_state(Vector2(cx - 34.0, cy), 10 + row * 10, 0.0, 1.0, Vector2.ZERO, 0.0, 0.0, 0.0)

		var v_34 := VoxelStackNode.new()
		_vp_ply.add_child(v_34)
		v_34.setup_model(mname)
		v_34.update_state(Vector2(cx, cy), 11 + row * 10, 0.65, 1.0, Vector2.ZERO, 0.0, 0.0, 0.0)

		var v_xr := VoxelStackNode.new()
		_vp_ply.add_child(v_xr)
		v_xr.setup_model(mname)
		v_xr.update_state(Vector2(cx + 34.0, cy + 4.0), 12 + row * 10, -0.45, 2.05, Vector2.ZERO, 0.0, 0.25, 0.35)


func _process(_delta: float) -> void:
	_frames += 1
	if _frames == 10:
		var out_dir := ProjectSettings.globalize_path("res://media")
		DirAccess.make_dir_recursive_absolute(out_dir)

		var img_h := _vp_holo.get_texture().get_image()
		if img_h != null:
			img_h.save_png(out_dir.path_join("legends_holo_contact_sheet.png"))
			print("[SAVED] media/legends_holo_contact_sheet.png (%dx%d)" % [img_h.get_width(), img_h.get_height()])

		var img_p := _vp_ply.get_texture().get_image()
		if img_p != null:
			# Crisp 3x nearest-neighbor upscale matching live game presentation!
			img_p.resize(img_p.get_width() * 3, img_p.get_height() * 3, Image.INTERPOLATE_NEAREST)
			img_p.save_png(out_dir.path_join("legends_ply2d_contact_sheet.png"))
			print("[SAVED] media/legends_ply2d_contact_sheet.png (%dx%d)" % [img_p.get_width(), img_p.get_height()])

		get_tree().quit(0)
