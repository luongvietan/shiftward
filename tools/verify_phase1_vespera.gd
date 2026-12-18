extends SceneTree
## Phase 1 Live Visual Proof Gate for L06 VESPERA:
## Renders 4 live tilted Holo Cards (PBR, ETCH, COSMOS, PRISM, GOLD) using relight_holo_card.gdshader
## alongside L06's live ply2d 2.5D VoxelStackNode (1.0x + 2.15x X-Ray) on the Highland Meadow!

const RelightShader = preload("res://src/shaders/relight_holo_card.gdshader")
const MeadowShader = preload("res://src/shaders/highland_meadow.gdshader")


func _initialize() -> void:
	var root_ctrl := Control.new()
	root_ctrl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(root_ctrl)

	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color("#0A0D14")
	root_ctrl.add_child(bg)

	var alb: Texture2D = load("res://assets/art/legends/gbuffer/L06_albedo.png")
	var dep: Texture2D = load("res://assets/art/legends/gbuffer/L06_depth.png")
	var nrm: Texture2D = load("res://assets/art/legends/gbuffer/L06_normal.png")
	var msk: Texture2D = load("res://assets/art/legends/gbuffer/L06_mask.png")

	var tiers := [
		{ "tier": 0, "name": "0: PBR (Lv1 Base)", "tilt": Vector2(-0.55, 0.30), "foil": 0.0 },
		{ "tier": 1, "name": "1: SAR ETCH (Lv2)", "tilt": Vector2(0.50, -0.35), "foil": 0.85 },
		{ "tier": 2, "name": "2: COSMOS HOLO", "tilt": Vector2(-0.62, -0.25), "foil": 0.92 },
		{ "tier": 3, "name": "3: SSR PRISM 3D", "tilt": Vector2(0.68, 0.35), "foil": 1.00 },
		{ "tier": 4, "name": "4: 24K GOLD HEIRLOOM", "tilt": Vector2(-0.52, 0.42), "foil": 0.95 },
	]

	var x0 := 22.0
	for i in range(tiers.size()):
		var cfg: Dictionary = tiers[i]
		var card_w := 234.0
		var card_h := 351.0
		var px := x0 + float(i) * (card_w + 16.0)
		var py := 38.0

		var border := ColorRect.new()
		border.position = Vector2(px - 3, py - 3)
		border.size = Vector2(card_w + 6, card_h + 6)
		border.color = Color("#F4C430") if i == 4 else (Color("#C084FC") if i == 3 else Color("#475569"))
		root_ctrl.add_child(border)

		var tr := TextureRect.new()
		tr.position = Vector2(px, py)
		tr.size = Vector2(card_w, card_h)
		tr.texture = alb
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_SCALE
		var mat := ShaderMaterial.new()
		mat.shader = RelightShader
		mat.set_shader_parameter("depth_tex", dep)
		mat.set_shader_parameter("normal_tex", nrm)
		mat.set_shader_parameter("mask_tex", msk)
		mat.set_shader_parameter("tilt", cfg["tilt"])
		mat.set_shader_parameter("finish_tier", int(cfg["tier"]))
		mat.set_shader_parameter("foil_strength", float(cfg["foil"]))
		mat.set_shader_parameter("rim_color", Vector3(0.75, 0.36, 1.0))
		mat.set_shader_parameter("depth_amp", 0.068)
		tr.material = mat
		root_ctrl.add_child(tr)

		var lbl := Label.new()
		lbl.position = Vector2(px, py + card_h + 8)
		lbl.size = Vector2(card_w, 24)
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.text = String(cfg["name"])
		lbl.add_theme_color_override("font_color", Color("#F8FAFC"))
		lbl.add_theme_font_size_override("font_size", 13)
		root_ctrl.add_child(lbl)

	# Bottom Row: Live 426x240 Pixel SubViewport showcasing L06 ply2d VoxelStackNode at 4 angles + 2.15x X-Ray on Highland Meadow!
	var svp := SubViewport.new()
	svp.size = Vector2i(426, 92)
	svp.transparent_bg = false
	svp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	svp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root_ctrl.add_child(svp)

	var meadow := ColorRect.new()
	meadow.size = Vector2(426, 92)
	var mmat := ShaderMaterial.new()
	mmat.shader = MeadowShader
	mmat.set_shader_parameter("world_size", Vector2(426.0, 92.0))
	mmat.set_shader_parameter("sim_time", 1.5)
	meadow.material = mmat
	svp.add_child(meadow)

	var poses := [
		{ "x": 58.0, "yaw": 0.0, "zs": 1.0, "oc": 0.0, "lbl": "Front (1x)" },
		{ "x": 135.0, "yaw": 0.65, "zs": 1.0, "oc": 0.0, "lbl": "3/4 View (1x)" },
		{ "x": 213.0, "yaw": 1.57, "zs": 1.0, "oc": 0.0, "lbl": "Side (1x)" },
		{ "x": 291.0, "yaw": 0.65, "zs": 1.65, "oc": 0.9, "lbl": "Overclock 1.65x!" },
		{ "x": 368.0, "yaw": 0.55, "zs": 2.15, "oc": 0.3, "lbl": "X-Ray 2.15x (V)!" },
	]
	for ps in poses:
		var vn := VoxelStackNode.new()
		svp.add_child(vn)
		vn.setup_model("legend_L06")
		vn.update_state(Vector2(float(ps["x"]), 72.0), 100, float(ps["yaw"]), float(ps["zs"]), Vector2.ZERO, 0.0, 0.0, float(ps["oc"]))

	var disp := TextureRect.new()
	disp.position = Vector2(22, 430)
	disp.size = Vector2(1236, 266)
	disp.texture = svp.get_texture()
	disp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	disp.stretch_mode = TextureRect.STRETCH_SCALE
	disp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	root_ctrl.add_child(disp)

	var header := Label.new()
	header.position = Vector2(22, 8)
	header.text = "SHIFTWARD v0.4 PHASE 1 GATE — L06 VESPERA: 5-TIER HOLO G-BUFFER SHADER (TOP) + LIVE PLY2D VOXEL STACK ON HIGHLAND MEADOW (BOTTOM)"
	header.add_theme_color_override("font_color", Color("#FF9E2C"))
	header.add_theme_font_size_override("font_size", 14)
	root_ctrl.add_child(header)

	await process_frame
	await process_frame
	await process_frame
	var img := root.get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path("res://media/phase1_vespera_gate.png"))
	print("[PHASE 1 GATE] Saved res://media/phase1_vespera_gate.png")
	quit(0)
