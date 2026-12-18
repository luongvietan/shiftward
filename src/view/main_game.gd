extends Control
## Main Game Scene Controller for SHIFTWARD Prototype v0.1 (1280x720 Obsidian-Amber Diorama).
## Wires pure deterministic SimEngine -> BoardDiorama + JuiceController + CardWidget Hand + OverlaysUI + AudioManager + TelemetryLogger.
## Supports:
## - Unified Zero-Button Dual-Cast Dragging AND Click-Select + Click-Target
## - Auto Slow-Mo 0.25x while dragging/targeting in combat (toggleable: 0.25x / 0.0x Pause / 1.0x Off)
## - Live BFS Ghost Path + Ghost Slab Offset + OVERCLOCK x3.0 READY! / PATH BLOCKED feedback
## - Wave 1 Non-Blocking 2-Step Interactive Tutorial (with Skip button)
## - Hotkeys: Space (Pause), 1/2/3 (Speed), Z (Undo in Prep), R (Flip Shift Direction), Esc (Cancel)
## - Automated CLI Visual Showcase Mode (`--capture` / `--capture-video`) for real 1280x720 screenshots & GIF/MP4 media!

const VignetteShader = preload("res://src/shaders/tactical_vignette.gdshader")
const CardWidgetScene = preload("res://src/ui/card_widget.gd")

const COL_PANEL_BG := Color("#121721")
const COL_PANEL_BORDER := Color("#283347")
const COL_AMBER := Color("#FF9E2C")
const COL_TEAL := Color("#2EE6D6")
const COL_DANGER := Color("#E63946")
const COL_TEXT := Color("#EDF2F7")
const COL_MUTED := Color("#8D9BB0")

var sim: SimEngine
var board_diorama: BoardDiorama
var juice: JuiceController
var overlays: OverlaysUI
var _vignette_rect: ColorRect
var _vignette_mat: ShaderMaterial

# HUD Controls
var _lbl_hp: Label
var _lbl_gold: Label
var _lbl_wave: Label
var _lbl_relics: Label
var _lbl_status_pill: Label
var _btn_speed_1: Button
var _btn_speed_2: Button
var _btn_speed_3: Button
var _btn_pause: Button
var _btn_slowmo_mode: Button
var _btn_shake: Button
var _btn_mute: Button
var _btn_skip_tut: Button

var _lbl_wave_title: Label
var _lbl_wave_roster: RichTextLabel
var _lbl_inspector: RichTextLabel
var _lbl_log: RichTextLabel

var _lbl_energy: Label
var _lbl_shifts: Label
var _lbl_piles: Label
var _btn_undo: Button
var _btn_start_wave: Button
var _hand_layer: Control
var _card_widgets: Array[CardWidget] = []

# Gameplay / Input State
var _sim_accum: float = 0.0
var _speed_mult: float = 1.0
var _paused: bool = false
var _slowmo_setting: int = 0 # 0 = 0.25x, 1 = 0.0x Pause, 2 = 1.0x Off
var _selected_card_uid: int = -1
var _dragging_card_uid: int = -1
var _drag_in_shift_zone: bool = false
var _last_shift_zone_sound: bool = false
var _shift_dir_flip: int = 1 # toggled via 'R' hotkey
var _combat_log_lines: Array[String] = []
var _run_seed: int = 20261218
var _end_screen_shown: bool = false

# Wave 1 60s Zero-Wall-of-Text Tutorial State
# 0 = Highlight (3,4) to build Ember Ballista
# 1 = Wait for Wave 1 Combat + first enemy reaching center -> Trigger Slow-Mo & highlight Row 4 Left Rail (◀)
# 2 = Completed / Skipped
var _tut_step: int = 0
var _tut_slowmo_nudge: bool = false
var _tut_enabled: bool = true

# Automated Visual Capture State (triggered via CLI `--capture` or `--capture-video`)
var _capture_mode: String = ""
var _capture_frame_idx: int = 0
var _capture_timer: float = 0.0
var _capture_stage: int = 0
var _capture_out_dir: String = ""
var _synthetic_mouse_pos: Vector2 = Vector2(640, 320)


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_detect_cli_capture_mode()
	_build_scene_hierarchy()
	_start_fresh_run(_run_seed)


func _detect_cli_capture_mode() -> void:
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a == "--capture":
			_capture_mode = "shots"
			_tut_enabled = false
		elif a == "--capture-video":
			_capture_mode = "video"
			_tut_enabled = false
		elif a.begins_with("--out="):
			_capture_out_dir = a.substr(6)
	if _capture_mode != "" and _capture_out_dir == "":
		_capture_out_dir = ProjectSettings.globalize_path("res://media")
	if _capture_mode != "":
		DirAccess.make_dir_recursive_absolute(_capture_out_dir)


func _build_scene_hierarchy() -> void:
	# 1. Deep Obsidian Void Background
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color("#0E1117")
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	# 2. World Container (receives Trauma Shake offset cleanly without shaking HUD!)
	var world_root := Node2D.new()
	world_root.name = "WorldRoot"
	add_child(world_root)

	board_diorama = BoardDiorama.new()
	board_diorama.name = "BoardDiorama"
	world_root.add_child(board_diorama)

	juice = JuiceController.new()
	juice.name = "JuiceController"
	world_root.add_child(juice)

	# 3. Tactical Slow-Mo Vignette Overlay (Shader)
	_vignette_rect = ColorRect.new()
	_vignette_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vignette_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette_mat = ShaderMaterial.new()
	_vignette_mat.shader = VignetteShader
	_vignette_mat.set_shader_parameter("slowmo_amount", 0.0)
	_vignette_mat.set_shader_parameter("danger_pulse", 0.0)
	_vignette_rect.material = _vignette_mat
	add_child(_vignette_rect)

	# 4. HUD Chrome (Top Bar, Left Sidebar, Right Sidebar, Bottom Deck Dock)
	_build_top_bar()
	_build_left_sidebar()
	_build_right_sidebar()
	_build_bottom_dock()

	# 5. Modal Overlays inside dedicated CanvasLayer so JuiceController never draws on top!
	var overlay_layer := CanvasLayer.new()
	overlay_layer.layer = 20
	add_child(overlay_layer)
	overlays = OverlaysUI.new()
	overlays.draft_chosen.connect(_on_draft_chosen)
	overlays.relic_chosen.connect(_on_relic_chosen)
	overlays.play_again_requested.connect(_on_play_again)
	overlay_layer.add_child(overlays)


func _make_panel_style(bg: Color = COL_PANEL_BG, border: Color = COL_PANEL_BORDER, radius: int = 6) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(10)
	return s


func _make_hud_btn(label: String, min_w: float = 42.0, accent: Color = COL_PANEL_BORDER) -> Button:
	var b := Button.new()
	b.text = label
	b.custom_minimum_size = Vector2(min_w, 30)
	b.focus_mode = Control.FOCUS_NONE
	var st := StyleBoxFlat.new()
	st.bg_color = Color("#1A2230")
	st.border_color = accent
	st.set_border_width_all(1)
	st.set_corner_radius_all(4)
	var hov := st.duplicate()
	hov.bg_color = Color("#243044")
	var prs := st.duplicate()
	prs.bg_color = Color("#131924")
	b.add_theme_stylebox_override("normal", st)
	b.add_theme_stylebox_override("hover", hov)
	b.add_theme_stylebox_override("pressed", prs)
	b.add_theme_color_override("font_color", COL_TEXT)
	b.add_theme_font_size_override("font_size", 12)
	return b


func _build_top_bar() -> void:
	var bar := PanelContainer.new()
	bar.position = Vector2(0, 0)
	bar.size = Vector2(1280, 48)
	var st := StyleBoxFlat.new()
	st.bg_color = Color("#10141D")
	st.border_color = Color("#2C3648")
	st.border_width_bottom = 2
	st.set_content_margin_all(6)
	bar.add_theme_stylebox_override("panel", st)
	add_child(bar)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 8)
	bar.add_child(hbox)

	var brand := Label.new()
	brand.text = "[SHIFTWARD]"
	brand.add_theme_color_override("font_color", COL_AMBER)
	brand.add_theme_font_size_override("font_size", 16)
	hbox.add_child(brand)

	_lbl_hp = Label.new()
	_lbl_hp.add_theme_color_override("font_color", Color("#FF7A85"))
	_lbl_hp.add_theme_font_size_override("font_size", 14)
	hbox.add_child(_lbl_hp)

	_lbl_gold = Label.new()
	_lbl_gold.add_theme_color_override("font_color", Color("#F4C430"))
	_lbl_gold.add_theme_font_size_override("font_size", 14)
	hbox.add_child(_lbl_gold)

	_lbl_wave = Label.new()
	_lbl_wave.add_theme_color_override("font_color", COL_TEXT)
	_lbl_wave.add_theme_font_size_override("font_size", 14)
	hbox.add_child(_lbl_wave)

	_lbl_relics = Label.new()
	_lbl_relics.add_theme_color_override("font_color", COL_TEAL)
	_lbl_relics.add_theme_font_size_override("font_size", 12)
	hbox.add_child(_lbl_relics)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_child(spacer)

	_lbl_status_pill = Label.new()
	_lbl_status_pill.add_theme_color_override("font_color", Color("#FFF2C2"))
	_lbl_status_pill.add_theme_font_size_override("font_size", 13)
	hbox.add_child(_lbl_status_pill)

	var spacer2 := Control.new()
	spacer2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_child(spacer2)

	_btn_skip_tut = _make_hud_btn("Skip Hint", 66, COL_TEAL)
	_btn_skip_tut.pressed.connect(func():
		_tut_step = 2
		_tut_slowmo_nudge = false
		_btn_skip_tut.visible = false
		_sync_tutorial_highlights()
	)
	hbox.add_child(_btn_skip_tut)

	_btn_speed_1 = _make_hud_btn("1x", 30)
	_btn_speed_2 = _make_hud_btn("2x", 30)
	_btn_speed_3 = _make_hud_btn("3x", 30)
	_btn_speed_1.pressed.connect(func(): _set_speed(1.0))
	_btn_speed_2.pressed.connect(func(): _set_speed(2.0))
	_btn_speed_3.pressed.connect(func(): _set_speed(3.0))
	hbox.add_child(_btn_speed_1)
	hbox.add_child(_btn_speed_2)
	hbox.add_child(_btn_speed_3)

	_btn_pause = _make_hud_btn("||", 30)
	_btn_pause.pressed.connect(func(): _toggle_pause())
	hbox.add_child(_btn_pause)

	_btn_slowmo_mode = _make_hud_btn("Slow:.25x", 72, COL_TEAL)
	_btn_slowmo_mode.pressed.connect(_cycle_slowmo_mode)
	hbox.add_child(_btn_slowmo_mode)

	_btn_shake = _make_hud_btn("Shk:ON", 56)
	_btn_shake.pressed.connect(func():
		juice.shake_enabled = not juice.shake_enabled
		_btn_shake.text = "Shk:ON" if juice.shake_enabled else "Shk:OFF"
	)
	hbox.add_child(_btn_shake)

	_btn_mute = _make_hud_btn("SFX:ON", 56)
	_btn_mute.pressed.connect(func():
		AudioManager.set_muted(not AudioManager.muted)
		_btn_mute.text = "SFX:OFF" if AudioManager.muted else "SFX:ON"
	)
	hbox.add_child(_btn_mute)

	var btn_restart := _make_hud_btn("Rst", 36, COL_AMBER)
	btn_restart.tooltip_text = "Restart Run"
	btn_restart.pressed.connect(_on_play_again)
	hbox.add_child(btn_restart)


func _build_left_sidebar() -> void:
	var vbox := VBoxContainer.new()
	vbox.position = Vector2(10, 56)
	vbox.size = Vector2(228, 462)
	vbox.add_theme_constant_override("separation", 8)
	add_child(vbox)

	# Panel 1: Wave Intel
	var p_wave := PanelContainer.new()
	p_wave.add_theme_stylebox_override("panel", _make_panel_style())
	var wv := VBoxContainer.new()
	wv.add_theme_constant_override("separation", 4)
	p_wave.add_child(wv)

	_lbl_wave_title = Label.new()
	_lbl_wave_title.add_theme_color_override("font_color", COL_AMBER)
	_lbl_wave_title.add_theme_font_size_override("font_size", 13)
	wv.add_child(_lbl_wave_title)

	_lbl_wave_roster = RichTextLabel.new()
	_lbl_wave_roster.bbcode_enabled = true
	_lbl_wave_roster.fit_content = true
	_lbl_wave_roster.scroll_active = false
	_lbl_wave_roster.custom_minimum_size = Vector2(204, 68)
	_lbl_wave_roster.add_theme_font_size_override("normal_font_size", 11)
	wv.add_child(_lbl_wave_roster)
	vbox.add_child(p_wave)

	# Panel 2: Overclock & Conduit Cheat Card (compact, zero clipping!)
	var p_rules := PanelContainer.new()
	p_rules.add_theme_stylebox_override("panel", _make_panel_style(Color("#121A24"), Color("#294952")))
	var rr := RichTextLabel.new()
	rr.bbcode_enabled = true
	rr.fit_content = true
	rr.scroll_active = false
	rr.custom_minimum_size = Vector2(204, 130)
	rr.add_theme_font_size_override("normal_font_size", 10)
	rr.text = (
		"[color=#2EE6D6][b]TECTONIC RULES[/b][/color]\n"
		+ "• [color=#FF9E2C][b]BUILD/MERGE[/b][/color]: Drop card on Slab (same merges Lv1->3).\n"
		+ "• [color=#2EE6D6][b]SHIFT[/b][/color]: Drop ANY card on teal [b]Rail <>[/b] or [b]2x2 Pivot[/b].\n"
		+ "• [color=#2EE6D6][b]CONDUIT[/b][/color]: 2 adj. diff tags = [b]+15% DMG[/b] + bonus.\n"
		+ "• [color=#FF9E2C][b]OVERCLOCK x3[/b][/color]: Shift into [b]3 diff tags[/b] -> [b]x3 DMG + Shred![/b]"
	)
	p_rules.add_child(rr)
	vbox.add_child(p_rules)

	# Panel 3: Controls Quick Card
	var p_ctrl := PanelContainer.new()
	p_ctrl.add_theme_stylebox_override("panel", _make_panel_style(Color("#10141C"), Color("#232B3A")))
	var rc := RichTextLabel.new()
	rc.bbcode_enabled = true
	rc.fit_content = true
	rc.scroll_active = false
	rc.custom_minimum_size = Vector2(204, 48)
	rc.add_theme_font_size_override("normal_font_size", 10)
	rc.text = (
		"[color=#9BA7B8][b]CONTROLS[/b][/color]\n"
		+ "• [b]Drag[/b] or [b]Click Card -> Target[/b]\n"
		+ "• [b]Space[/b]: Pause | [b]1-3[/b]: Spd | [b]Z[/b]: Undo"
	)
	p_ctrl.add_child(rc)
	vbox.add_child(p_ctrl)


func _build_right_sidebar() -> void:
	var vbox := VBoxContainer.new()
	vbox.position = Vector2(1042, 58)
	vbox.size = Vector2(228, 456)
	vbox.add_theme_constant_override("separation", 10)
	add_child(vbox)

	# Panel 1: Dynamic Inspector + Nested Keyword Glossary
	var p_insp := PanelContainer.new()
	p_insp.add_theme_stylebox_override("panel", _make_panel_style())
	p_insp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_lbl_inspector = RichTextLabel.new()
	_lbl_inspector.bbcode_enabled = true
	_lbl_inspector.scroll_active = true
	_lbl_inspector.custom_minimum_size = Vector2(204, 270)
	_lbl_inspector.add_theme_font_size_override("normal_font_size", 12)
	p_insp.add_child(_lbl_inspector)
	vbox.add_child(p_insp)

	# Panel 2: Tactical Combat Feed
	var p_log := PanelContainer.new()
	p_log.add_theme_stylebox_override("panel", _make_panel_style(Color("#0F141D"), Color("#242E40")))
	p_log.custom_minimum_size = Vector2(228, 134)
	_lbl_log = RichTextLabel.new()
	_lbl_log.bbcode_enabled = true
	_lbl_log.scroll_active = false
	_lbl_log.add_theme_font_size_override("normal_font_size", 11)
	p_log.add_child(_lbl_log)
	vbox.add_child(p_log)


func _build_bottom_dock() -> void:
	var dock_bg := PanelContainer.new()
	dock_bg.position = Vector2(0, 526)
	dock_bg.size = Vector2(1280, 194)
	var st := StyleBoxFlat.new()
	st.bg_color = Color("#0D1119")
	st.border_color = Color("#283449")
	st.border_width_top = 2
	dock_bg.add_theme_stylebox_override("panel", st)
	add_child(dock_bg)

	# Left Resource Cluster (Energy, Shift Charges, Draw/Discard, Undo)
	var res_panel := PanelContainer.new()
	res_panel.position = Vector2(12, 538)
	res_panel.size = Vector2(216, 170)
	res_panel.add_theme_stylebox_override("panel", _make_panel_style(Color("#131924"), Color("#2D394E")))
	add_child(res_panel)

	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 8)
	res_panel.add_child(rv)

	_lbl_energy = Label.new()
	_lbl_energy.add_theme_color_override("font_color", COL_AMBER)
	_lbl_energy.add_theme_font_size_override("font_size", 20)
	rv.add_child(_lbl_energy)

	_lbl_shifts = Label.new()
	_lbl_shifts.add_theme_color_override("font_color", COL_TEAL)
	_lbl_shifts.add_theme_font_size_override("font_size", 18)
	rv.add_child(_lbl_shifts)

	_lbl_piles = Label.new()
	_lbl_piles.add_theme_color_override("font_color", COL_MUTED)
	_lbl_piles.add_theme_font_size_override("font_size", 12)
	rv.add_child(_lbl_piles)

	_btn_undo = _make_hud_btn("< Undo Move (Z)", 192, COL_AMBER)
	_btn_undo.pressed.connect(_on_undo_pressed)
	rv.add_child(_btn_undo)

	# Center Fanned Dual-Cast Card Hand Layer
	_hand_layer = Control.new()
	_hand_layer.position = Vector2(236, 530)
	_hand_layer.size = Vector2(800, 186)
	_hand_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hand_layer)

	# Right Action Button (START WAVE / WAVE PROGRESS)
	_btn_start_wave = Button.new()
	_btn_start_wave.position = Vector2(1050, 560)
	_btn_start_wave.size = Vector2(216, 118)
	_btn_start_wave.focus_mode = Control.FOCUS_NONE
	var sw_n := StyleBoxFlat.new()
	sw_n.bg_color = Color("#FF9E2C")
	sw_n.border_color = Color("#FFF2C2")
	sw_n.set_border_width_all(2)
	sw_n.set_corner_radius_all(8)
	var sw_h := sw_n.duplicate()
	sw_h.bg_color = Color("#FFB24E")
	var sw_d := sw_n.duplicate()
	sw_d.bg_color = Color("#1B2433")
	sw_d.border_color = Color("#34445E")
	_btn_start_wave.add_theme_stylebox_override("normal", sw_n)
	_btn_start_wave.add_theme_stylebox_override("hover", sw_h)
	_btn_start_wave.add_theme_stylebox_override("disabled", sw_d)
	_btn_start_wave.add_theme_color_override("font_color", Color("#0E1117"))
	_btn_start_wave.add_theme_color_override("font_hover_color", Color("#0E1117"))
	_btn_start_wave.add_theme_color_override("font_disabled_color", Color("#9BA7B8"))
	_btn_start_wave.add_theme_font_size_override("font_size", 18)
	_btn_start_wave.pressed.connect(_on_start_wave_pressed)
	add_child(_btn_start_wave)


func _start_fresh_run(seed_val: int) -> void:
	_run_seed = seed_val
	sim = SimEngine.new()
	sim.init_with_data(DataRegistry.get_bundle(), seed_val)
	board_diorama.sim = sim
	overlays.hide_overlay()

	_selected_card_uid = -1
	_dragging_card_uid = -1
	_drag_in_shift_zone = false
	_end_screen_shown = false
	_paused = false
	_sim_accum = 0.0
	_combat_log_lines.clear()
	_tut_step = 0 if _tut_enabled else 2
	_tut_slowmo_nudge = false
	_btn_skip_tut.visible = _tut_enabled

	_push_log("[color=#FF9E2C]Citadel online.[/color] Prep Wave 1 — build or shift!")
	_rebuild_hand_widgets()
	_sync_tutorial_highlights()
	_refresh_all_hud()
	_set_default_inspector()


func _process(delta: float) -> void:
	# 1. Automated CLI Capture Driver if launched with --capture / --capture-video
	if _capture_mode != "":
		_tick_capture_driver(delta)

	# 2. Juice & Camera Shake (runs on unscaled real delta!)
	juice.update_juice(delta)
	var world_root := get_node_or_null("WorldRoot") as Node2D
	if world_root != null:
		world_root.position = juice.shake_offset

	# 3. Compute Active Tactical Slow-Mo Scale
	var is_targeting_in_combat := (sim.phase == SimEngine.Phase.WAVE_COMBAT) and (_selected_card_uid != -1 or _dragging_card_uid != -1 or _tut_slowmo_nudge)
	var slowmo_scale := 1.0
	if is_targeting_in_combat:
		match _slowmo_setting:
			0: slowmo_scale = 0.25
			1: slowmo_scale = 0.0
			2: slowmo_scale = 1.0
	if _tut_slowmo_nudge and _slowmo_setting == 2:
		slowmo_scale = 0.25

	AudioManager.set_tactical_slowmo(is_targeting_in_combat and slowmo_scale < 0.9)

	# Smooth shader vignette transitions
	var target_vig := 1.0 if (is_targeting_in_combat and slowmo_scale < 0.9) else 0.0
	juice.slowmo_vignette = lerpf(juice.slowmo_vignette, target_vig, minf(1.0, delta * 10.0))
	_vignette_mat.set_shader_parameter("slowmo_amount", juice.slowmo_vignette)
	_vignette_mat.set_shader_parameter("danger_pulse", juice.danger_vignette)

	# 4. Fixed-Tick Deterministic Simulation Advance
	var effective_dt := 0.0
	if not _paused and not juice.is_hit_stopped() and sim.phase == SimEngine.Phase.WAVE_COMBAT:
		effective_dt = delta * _speed_mult * slowmo_scale
		_sim_accum += effective_dt
		var guard := 0
		while _sim_accum >= SimEngine.FIXED_DT and guard < 8:
			sim.step(SimEngine.FIXED_DT)
			_sim_accum -= SimEngine.FIXED_DT
			guard += 1
			_consume_sim_events()

	# Check Wave 1 Tutorial Step 1 trigger (when first enemy reaches near center)
	if _tut_step == 1 and sim.phase == SimEngine.Phase.WAVE_COMBAT and not _tut_slowmo_nudge:
		for e in sim.enemies:
			if bool(e["alive"]) and float(e["fx"]) >= 1.35:
				_tut_slowmo_nudge = true
				_sync_tutorial_highlights()
				_push_log("[color=#2EE6D6]TUTORIAL:[/color] Drag ANY card to [b]Row 4 Left Rail[/b] for OVERCLOCK x3.0!")
				break

	# 5. Update Board Diorama visuals & Hand Card layout
	board_diorama.tick_visuals(delta * (0.35 if is_targeting_in_combat and slowmo_scale < 0.9 else 1.0))
	_update_hand_layout(delta)
	_refresh_all_hud()


func _consume_sim_events() -> void:
	var events := sim.drain_events()
	var need_hand_rebuild := false
	for ev in events:
		var etype := String(ev["type"])
		match etype:
			"tower_built":
				var c_idx := int(ev["cell_idx"])
				board_diorama.notify_tower_drop(int(ev["tower_id"]))
				var p := board_diorama.cell_center_iso(c_idx, true)
				juice.spawn_burst(p, COL_AMBER, 14, 50.0, 150.0)
				juice.add_trauma(0.22)
				AudioManager.play_sfx("tower_drop_slam", "SFX_Tactile", 0.0)
				_push_log("[color=#FF9E2C]Built %s[/color] @ (%d,%d)" % [String(ev["def_id"]), Board6x6.from_idx(c_idx).x, Board6x6.from_idx(c_idx).y])
				if _tut_step == 0:
					_tut_step = 1
					_sync_tutorial_highlights()
				need_hand_rebuild = true
			"tower_merged":
				var c_idx := int(ev["cell_idx"])
				board_diorama.notify_tower_drop(int(ev["tower_id"]))
				var p := board_diorama.cell_center_iso(c_idx, true)
				juice.spawn_burst(p, Color("#FFF2C2"), 20, 65.0, 190.0)
				juice.spawn_popup(p + Vector2(0, -36), "MERGE Lv%d!" % int(ev["level"]), Color("#FFF2C2"), 1.25)
				juice.trigger_hit_stop(0.025)
				juice.add_trauma(0.32)
				AudioManager.play_sfx("tower_merge_fanfare", "SFX_Tactile", 0.5)
				_push_log("[color=#FFF2C2]Merged Tower -> Lv%d![/color]" % int(ev["level"]))
				need_hand_rebuild = true
			"rune_applied":
				var c_idx := int(ev["cell_idx"])
				var p := board_diorama.cell_center_iso(c_idx, false)
				juice.spawn_burst(p, COL_AMBER, 12, 40.0, 110.0)
				juice.spawn_popup(p + Vector2(0, -20), String(ev["rune"]) + " RUNE!", COL_AMBER, 1.1)
				AudioManager.play_sfx("tower_drop_slam", "SFX_Tactile", -1.5)
				need_hand_rebuild = true
			"spell_row_blast":
				board_diorama.notify_row_blast(int(ev["row"]))
				juice.add_trauma(0.35)
				AudioManager.play_sfx("fire_pyro", "SFX_Tactile", 1.5, 0.78)
				_push_log("[color=#FF5A1F]Magma Sweep[/color] hit %d foes!" % int(ev["hits"]))
				need_hand_rebuild = true
			"spell_surge", "spell_draw", "spell_overclock_extend", "spell_freeze":
				AudioManager.play_sfx("overclock_chime", "SFX_Tactile", -2.0, 1.15)
				_push_log("[color=#2EE6D6]Spell cast:[/color] %s" % etype.replace("spell_", "").to_upper())
				need_hand_rebuild = true
			"slab_shifted":
				var remap: Dictionary = ev["cell_remap"]
				board_diorama.notify_shift_executed(remap)
				var is_pivot := int(ev["kind"]) == SlabShiftEngine.ShiftKind.PIVOT_2X2
				AudioManager.play_sfx("slab_pivot_gear" if is_pivot else "slab_slide_heavy", "SFX_Tactile", 0.5)
				AudioManager.play_sfx("slab_lock_clunk", "SFX_Tactile", -1.0)
				juice.add_trauma(0.28)
				for dest in remap.values():
					var p := board_diorama.cell_center_iso(int(dest), false)
					juice.spawn_burst(p, Color("#7F8EA3"), 4, 25.0, 75.0, 2.0, 3.8, 0.32)
				if _tut_step == 1:
					_tut_step = 2
					_tut_slowmo_nudge = false
					_btn_skip_tut.visible = false
					_sync_tutorial_highlights()
				need_hand_rebuild = true
			"overclock_triggered":
				var oc_cells: PackedInt32Array = ev["cells"]
				var mult := float(ev["multiplier"])
				board_diorama.notify_overclock_cells(oc_cells)
				var center_sum := Vector2.ZERO
				for ci in oc_cells:
					var cp := board_diorama.cell_center_iso(int(ci), true)
					center_sum += cp
					juice.spawn_burst(cp + Vector2(0, -16), COL_AMBER, 16, 70.0, 210.0, 3.0, 5.5, 0.55)
					juice.spawn_shockwave_ring(cp, COL_AMBER, 120.0, 0.48, 5.5)
				if oc_cells.size() > 0:
					var avg := center_sum / float(oc_cells.size())
					juice.spawn_shockwave_ring(avg, Color("#FFF2C2"), 185.0, 0.62, 7.0)
					juice.spawn_popup(avg + Vector2(0, -52), "OVERCLOCK x%.1f!" % mult, Color("#FFF2C2"), 1.55, 46.0, 1.35)
				juice.trigger_hit_stop(0.045)
				juice.add_trauma(0.62)
				AudioManager.play_overclock_chime(maxi(0, oc_cells.size() - 3))
				_push_log("[color=#FFF2C2][b]FAULTLINE OVERCLOCK x%.1f![/b][/color]" % mult)
			"enemy_damaged":
				var dmg := int(round(float(ev["damage"])))
				var is_oc := bool(ev["is_overclock"])
				var pos := board_diorama.grid_to_iso(float(ev["fx"]), float(ev["fy"]), 18.0)
				if is_oc or dmg >= 16:
					juice.spawn_popup(pos, str(dmg) + ("!" if is_oc else ""), Color("#FFF2C2") if is_oc else Color("#FFB366"), 1.2 if is_oc else 0.85, 28.0, 0.62)
			"enemy_killed":
				var pos := board_diorama.grid_to_iso(float(ev["fx"]), float(ev["fy"]), 10.0)
				var is_boss := bool(ev["is_boss"])
				juice.spawn_burst(pos, COL_AMBER if is_boss else COL_DANGER, 30 if is_boss else 12, 60.0, 200.0)
				if is_boss:
					juice.trigger_hit_stop(0.08)
					juice.add_trauma(0.75)
					juice.spawn_shockwave_ring(pos, COL_AMBER, 210.0, 0.70, 8.0)
					juice.spawn_popup(pos + Vector2(0, -40), "ANCHOR BRUTE SHATTERED!", Color("#FFF2C2"), 1.5, 48.0, 1.5)
				if bool(ev.get("gained_shift", false)):
					juice.spawn_popup(Vector2(120, 560), "+1 SHIFT CHARGE!", COL_TEAL, 1.15, 30.0, 1.1)
					AudioManager.play_sfx("card_morph_shift", "SFX_Tactile", 0.0, 1.25)
				AudioManager.play_sfx("enemy_shatter", "SFX_Combat", -2.5)
			"tower_fired":
				var tid := int(ev["tower_id"])
				board_diorama.notify_tower_recoil(tid)
				var tag := String(ev["tag"])
				var sfx := "fire_pyro" if tag == "PYRO" else ("fire_volt" if tag == "VOLT" else ("fire_cryo" if tag == "CRYO" else "fire_kinetic"))
				AudioManager.play_sfx(sfx, "SFX_Combat", -5.5, 1.0 + (0.14 if bool(ev["is_overclock"]) else 0.0))
			"energy_regen":
				need_hand_rebuild = true
			"boss_slam_telegraph":
				var r := int(ev["row"])
				juice.add_trauma(0.35)
				AudioManager.play_sfx("wave_start_drum", "SFX_Tactile", 1.0, 0.72)
				_push_log("[color=#E63946][b][!] ANCHOR BRUTE SLAMMING ROW %d![/b][/color]" % r)
			"boss_row_locked":
				var r := int(ev["row"])
				juice.trigger_hit_stop(0.08)
				juice.add_trauma(0.65)
				AudioManager.play_sfx("slab_lock_clunk", "SFX_Tactile", 2.0, 0.65)
				_push_log("[color=#E63946]ROW %d LOCKED FOR 4s![/color]" % r)
			"core_damaged":
				juice.trigger_danger_flash(0.95)
				juice.add_trauma(0.50)
				AudioManager.play_sfx("core_hit_gong", "SFX_Tactile", 1.0)
				var gp := board_diorama.cell_center_iso(Board6x6.to_idx(5, 2), false)
				juice.spawn_popup(gp + Vector2(0, -36), "-%d CORE HP" % int(ev["damage"]), COL_DANGER, 1.35, 36.0, 1.0)
				_push_log("[color=#E63946]Core Hit! (-%d HP -> %d/15)[/color]" % [int(ev["damage"]), int(ev["core_hp"])])
			"wave_cleared":
				AudioManager.play_sfx("victory_chord", "SFX_Tactile", -1.0, 1.05)
				_cancel_card_selection()
				overlays.show_draft_offer(int(ev["wave"]), sim.current_draft_choices, sim.card_defs)
			"relic_offer_ready":
				overlays.show_relic_offer(sim.current_relic_choices, sim.relic_defs)
			"wave_prep_ready":
				_cancel_card_selection()
				AudioManager.play_sfx("card_draw", "SFX_Tactile", -1.0)
				_push_log("[color=#FF9E2C]Wave %d Prep Ready.[/color]" % int(ev["wave"]))
				need_hand_rebuild = true
			"run_victory":
				if not _end_screen_shown:
					_end_screen_shown = true
					AudioManager.play_sfx("victory_chord", "SFX_Tactile", 1.5)
					TelemetryLogger.record_run_end(sim.telemetry)
					overlays.show_end_screen(true, sim.telemetry)
			"run_defeat":
				if not _end_screen_shown:
					_end_screen_shown = true
					AudioManager.play_sfx("core_hit_gong", "SFX_Tactile", 1.5, 0.72)
					TelemetryLogger.record_run_end(sim.telemetry)
					overlays.show_end_screen(false, sim.telemetry)

	if need_hand_rebuild:
		_rebuild_hand_widgets()


# ==============================================================================
# UNIFIED DUAL-CAST INPUT (DRAG-AND-DROP + CLICK-SELECT FALLBACK + HOTKEYS)
# ==============================================================================

func _input(event: InputEvent) -> void:
	if overlays.visible:
		return

	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_SPACE:
				_toggle_pause()
			KEY_1:
				_set_speed(1.0)
			KEY_2:
				_set_speed(2.0)
			KEY_3:
				_set_speed(3.0)
			KEY_Z:
				_on_undo_pressed()
			KEY_R:
				_shift_dir_flip = -_shift_dir_flip
				_push_log("Shift quick-flip: %s" % ("RIGHT >" if _shift_dir_flip > 0 else "< LEFT"))
			KEY_ESCAPE:
				_cancel_card_selection()

	elif event is InputEventMouseMotion:
		_handle_board_hover(event.position)

	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			_cancel_card_selection()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if not event.pressed and _dragging_card_uid != -1:
				# Drag released -> Execute Build/Cast or Tectonic Shift!
				_try_execute_active_card_at(event.position, _dragging_card_uid)
				_dragging_card_uid = -1
				_selected_card_uid = -1
				_clear_board_preview()
			elif event.pressed and _selected_card_uid != -1 and event.position.y < 525.0:
				# Click-to-Select + Click-Target!
				if _try_execute_active_card_at(event.position, _selected_card_uid):
					_selected_card_uid = -1
					_clear_board_preview()
				else:
					_selected_card_uid = -1
					_clear_board_preview()
			elif event.pressed and _selected_card_uid == -1 and event.position.y < 525.0:
				# Inspect clicked slab/tower or quick-shift rail if clicked directly
				_handle_board_hover(event.position)


func _handle_board_hover(mouse_pos: Vector2) -> void:
	var active_uid := _dragging_card_uid if _dragging_card_uid != -1 else _selected_card_uid
	var hit := board_diorama.screen_to_hit(mouse_pos)
	var htype := String(hit["type"])

	board_diorama.hover_cell = int(hit["cell_idx"]) if htype == "CELL" else -1
	board_diorama.hover_rail_row = int(hit["row"]) if htype == "RAIL" else -1
	board_diorama.hover_rail_dir = int(hit["dir"]) if htype == "RAIL" else 0
	board_diorama.hover_pivot = Vector2i(hit["pivot"]) if htype == "PIVOT" else Vector2i(-1, -1)

	if active_uid != -1:
		var cdef := _get_hand_card_def(active_uid)
		board_diorama.active_card_dragging = true
		board_diorama.active_card_def = cdef

		if htype == "RAIL":
			board_diorama.active_card_is_shift_mode = true
			board_diorama.shift_preview = sim.preview_card_shift(active_uid, SlabShiftEngine.ShiftKind.ROW_SLIDE, int(hit["row"]), int(hit["dir"]))
			_drag_in_shift_zone = true
		elif htype == "PIVOT":
			board_diorama.active_card_is_shift_mode = true
			var pv: Vector2i = hit["pivot"]
			board_diorama.shift_preview = sim.preview_card_shift(active_uid, SlabShiftEngine.ShiftKind.PIVOT_2X2, pv, _shift_dir_flip)
			_drag_in_shift_zone = true
		elif htype == "CELL":
			board_diorama.active_card_is_shift_mode = false
			board_diorama.shift_preview = {}
			_drag_in_shift_zone = false
			var chk := sim.can_build_card_at(active_uid, int(hit["cell_idx"]))
			board_diorama.build_preview_ok = bool(chk["ok"])
			board_diorama.build_preview_merge = bool(chk.get("merge", false))
			board_diorama.build_preview_reason = String(chk.get("reason", ""))
		else:
			board_diorama.active_card_is_shift_mode = false
			board_diorama.shift_preview = {}
			board_diorama.build_preview_ok = false
			board_diorama.build_preview_reason = ""
			_drag_in_shift_zone = false

		if _drag_in_shift_zone and not _last_shift_zone_sound:
			AudioManager.play_sfx("card_morph_shift", "SFX_Tactile", -2.0)
		_last_shift_zone_sound = _drag_in_shift_zone
	else:
		_clear_board_preview()
		if htype == "CELL":
			_inspect_cell(int(hit["cell_idx"]))


func _try_execute_active_card_at(mouse_pos: Vector2, card_uid: int) -> bool:
	var hit := board_diorama.screen_to_hit(mouse_pos)
	var htype := String(hit["type"])
	if htype == "RAIL":
		var res := sim.play_card_shift(card_uid, SlabShiftEngine.ShiftKind.ROW_SLIDE, int(hit["row"]), int(hit["dir"]))
		if bool(res.get("ok", false)):
			_consume_sim_events()
			return true
		_show_reject_feedback(mouse_pos, String(res.get("reason", "BLOCKED")))
		return false
	elif htype == "PIVOT":
		var pv: Vector2i = hit["pivot"]
		var res := sim.play_card_shift(card_uid, SlabShiftEngine.ShiftKind.PIVOT_2X2, pv, _shift_dir_flip)
		if bool(res.get("ok", false)):
			_consume_sim_events()
			return true
		_show_reject_feedback(mouse_pos, String(res.get("reason", "BLOCKED")))
		return false
	elif htype == "CELL":
		var res := sim.play_card_build_or_cast(card_uid, int(hit["cell_idx"]))
		if bool(res.get("ok", false)):
			_consume_sim_events()
			return true
		_show_reject_feedback(mouse_pos, String(res.get("reason", "INVALID")))
		return false
	return false


func _show_reject_feedback(pos: Vector2, reason: String) -> void:
	AudioManager.play_sfx("slab_invalid_thud", "SFX_Tactile", 0.5)
	juice.add_trauma(0.18)
	juice.spawn_popup(pos, "X " + reason.replace("_", " "), COL_DANGER, 1.1, 28.0, 0.9)


func _clear_board_preview() -> void:
	board_diorama.active_card_dragging = false
	board_diorama.active_card_is_shift_mode = false
	board_diorama.shift_preview = {}
	board_diorama.build_preview_ok = false
	board_diorama.build_preview_reason = ""
	_drag_in_shift_zone = false
	_last_shift_zone_sound = false


func _cancel_card_selection() -> void:
	_selected_card_uid = -1
	_dragging_card_uid = -1
	_clear_board_preview()


func _get_hand_card_def(card_uid: int) -> Dictionary:
	for c in sim.deck.hand:
		if int(c["uid"]) == card_uid:
			return sim.card_defs[String(c["id"])]
	return {}


# ==============================================================================
# HAND MANAGEMENT & CARD SIGNALS
# ==============================================================================

func _rebuild_hand_widgets() -> void:
	for w in _card_widgets:
		w.queue_free()
	_card_widgets.clear()

	for c in sim.deck.hand:
		var uid := int(c["uid"])
		var cdef: Dictionary = sim.card_defs[String(c["id"])]
		var w := CardWidget.new()
		w.setup(uid, cdef)
		w.card_pressed.connect(_on_card_pressed)
		w.card_drag_started.connect(_on_card_drag_started)
		w.card_hovered.connect(_on_card_hovered)
		_hand_layer.add_child(w)
		_card_widgets.append(w)


func _update_hand_layout(delta: float) -> void:
	var n := _card_widgets.size()
	if n == 0:
		return
	var spacing := minf(134.0, 760.0 / maxf(1.0, float(n)))
	var total_w := float(n - 1) * spacing + CardWidget.CARD_W
	var start_x := (_hand_layer.size.x - total_w) * 0.5
	var mpos := _synthetic_mouse_pos if _capture_mode != "" else get_viewport().get_mouse_position()

	for i in range(n):
		var w := _card_widgets[i]
		var cdef := w.card_def
		w.playable_build = sim.deck.energy >= int(cdef.get("energy_cost", 1))
		w.playable_shift = sim.deck.shift_charges > 0
		w.is_selected = (w.card_uid == _selected_card_uid or w.card_uid == _dragging_card_uid)
		w.tutorial_pulse = (_tut_step == 0 and w.card_id == "C01") or (_tut_step == 1 and _tut_slowmo_nudge and i == 0)

		var target_morph := 1.0 if (w.is_selected and _drag_in_shift_zone) else 0.0
		w.shift_morph = lerpf(w.shift_morph, target_morph, minf(1.0, delta * 14.0))

		if w.card_uid == _dragging_card_uid:
			# Ghost follow mouse cursor cleanly (offset lower-left so target handle & Overclock pill stay 100% unobstructed!)
			var local_m := mpos - _hand_layer.position
			var target_pos := local_m + Vector2(-96.0, 18.0)
			w.position = w.position.lerp(target_pos, minf(1.0, delta * 24.0))
			w.scale = w.scale.lerp(Vector2(0.68, 0.68), minf(1.0, delta * 16.0))
			w.modulate.a = 0.90
			w.z_index = 40
		else:
			w.modulate.a = 1.0
			var base_x := start_x + float(i) * spacing
			var lift_y := -22.0 if (w.is_hovered or w.is_selected) else 8.0
			var target_pos := Vector2(base_x, lift_y)
			w.position = w.position.lerp(target_pos, minf(1.0, delta * 14.0))
			var sc := 1.06 if (w.is_hovered or w.is_selected) else 1.0
			w.scale = w.scale.lerp(Vector2(sc, sc), minf(1.0, delta * 14.0))
			w.z_index = 20 if (w.is_hovered or w.is_selected) else i


func _on_card_pressed(card_uid: int) -> void:
	if _selected_card_uid == card_uid:
		_selected_card_uid = -1
		_clear_board_preview()
	else:
		_selected_card_uid = card_uid
		AudioManager.play_sfx("card_draw", "SFX_Tactile", -3.0)
		_inspect_card(card_uid)


func _on_card_drag_started(card_uid: int) -> void:
	_dragging_card_uid = card_uid
	_selected_card_uid = card_uid
	_inspect_card(card_uid)


func _on_card_hovered(card_uid: int, is_hov: bool) -> void:
	if is_hov:
		_inspect_card(card_uid)


# ==============================================================================
# HUD, INSPECTOR, TUTORIAL & OVERLAY HANDLERS
# ==============================================================================

func _refresh_all_hud() -> void:
	_lbl_hp.text = "HP %d/%d" % [sim.core_hp, SimEngine.MAX_CORE_HP]
	_lbl_gold.text = "Gold %d" % sim.gold
	_lbl_wave.text = "Wave %d/%d" % [sim.wave_index, SimEngine.MAX_WAVES]

	if sim.relics.is_empty():
		_lbl_relics.text = "Relics: None (W3)"
	else:
		var rnames: Array[String] = []
		for rid in sim.relics:
			rnames.append(String(sim.relic_defs[rid]["name"]))
		_lbl_relics.text = "Relics: " + ", ".join(rnames)

	# Center status pill (concise so top-bar right buttons never clip!)
	if _tut_step == 0:
		_lbl_status_pill.text = "HINT 1/2: Drop EMBER BALLISTA on (3,4) -> Start Wave!"
	elif _tut_step == 1 and _tut_slowmo_nudge:
		_lbl_status_pill.text = "HINT 2/2: Drag card to Row 4 Left Rail (OVERCLOCK x3!)"
	elif _paused:
		_lbl_status_pill.text = "PAUSED (Space to resume)"
	elif sim.phase == SimEngine.Phase.WAVE_PREP:
		_lbl_status_pill.text = "PREP — Build, Merge, or Shift (Z = Undo)"
	else:
		var alive := sim._count_alive_enemies() + sim._spawn_queue.size()
		_lbl_status_pill.text = "COMBAT — %d Hostiles | Overclocks: %d" % [alive, int(sim.telemetry["overclock_triggers"])]

	# Wave Intel panel
	var wdef: Dictionary = sim.wave_defs[clampi(sim.wave_index - 1, 0, sim.wave_defs.size() - 1)]
	_lbl_wave_title.text = "WAVE %d: %s" % [sim.wave_index, String(wdef["title"])]
	var counts: Dictionary = {}
	for grp in wdef["groups"]:
		var eid := String(grp["enemy_id"])
		counts[eid] = int(counts.get(eid, 0)) + int(grp["count"])
	var lines: Array[String] = ["[color=#CBD5E1]%s[/color]" % String(wdef["intent_summary"])]
	for eid in counts.keys():
		var edef: Dictionary = sim.enemy_defs[eid]
		var hp_val := int(floor(float(edef["max_hp"]) * float(wdef.get("hp_mult", 1.0))))
		lines.append("• [color=%s][b]%dx %s[/b][/color] (%d HP%s)" % [
			String(edef["color"]), int(counts[eid]), String(edef["name"]),
			hp_val, (" | %d Arm" % int(edef["armor"])) if float(edef["armor"]) > 0.0 else ""
		])
	_lbl_wave_roster.text = "\n".join(lines)

	# Bottom Resource Cluster
	_lbl_energy.text = "Energy: %d / %d" % [sim.deck.energy, sim.deck.max_energy]
	_lbl_shifts.text = "Shifts: %d / %d" % [sim.deck.shift_charges, sim.deck.max_shift_charges]
	_lbl_piles.text = "Draw: %d  |  Discard: %d  |  Deck: %d" % [sim.deck.draw_pile.size(), sim.deck.discard_pile.size(), sim.deck.master_deck.size()]
	_btn_undo.disabled = (sim.phase != SimEngine.Phase.WAVE_PREP or sim._undo_stack.is_empty())

	# Start Wave Button
	if sim.phase == SimEngine.Phase.WAVE_PREP:
		_btn_start_wave.disabled = false
		_btn_start_wave.text = "START\nWAVE %d" % sim.wave_index
	else:
		_btn_start_wave.disabled = true
		var rem := sim._count_alive_enemies() + sim._spawn_queue.size()
		_btn_start_wave.text = "COMBAT\n%d LEFT" % rem


func _sync_tutorial_highlights() -> void:
	if _tut_step == 0:
		board_diorama.tutorial_highlight_cell = Board6x6.to_idx(3, 4)
		board_diorama.tutorial_highlight_rail_row = -1
		board_diorama.tutorial_highlight_rail_dir = 0
	elif _tut_step == 1 and _tut_slowmo_nudge:
		board_diorama.tutorial_highlight_cell = -1
		board_diorama.tutorial_highlight_rail_row = 4
		board_diorama.tutorial_highlight_rail_dir = -1
	else:
		board_diorama.tutorial_highlight_cell = -1
		board_diorama.tutorial_highlight_rail_row = -1
		board_diorama.tutorial_highlight_rail_dir = 0


func _set_default_inspector() -> void:
	_lbl_inspector.text = (
		"[color=#FF9E2C][b]TACTICAL INSPECTOR[/b][/color]\n"
		+ "Hover any [b]Card[/b], [b]Tower[/b], or [b]Slab[/b] for full stats & nested keyword tooltips.\n\n"
		+ OverlaysUI.KEYWORD_GLOSSARY["Overclock"] + "\n\n"
		+ OverlaysUI.KEYWORD_GLOSSARY["Conduit"]
	)


func _inspect_card(card_uid: int) -> void:
	var cdef := _get_hand_card_def(card_uid)
	if cdef.is_empty():
		return
	var kw := OverlaysUI.extract_keywords_bbcode(String(cdef.get("build_desc", "")) + " " + String(cdef.get("shift_desc", "")) + " Overclock Conduit Heated")
	var sv := String(cdef.get("shift_vector", "ROW_SLIDE"))
	var sv_lbl := "PIVOT 2x2" if sv == "PIVOT_2X2" else ("ROW / 2x2" if sv == "ANY" else "SLIDE ROW")
	_lbl_inspector.text = (
		"[color=#FF9E2C][b]%s[/b][/color]  ([color=#FF9E2C]%dE[/color])\n"
		+ "[color=#FF9E2C][b]BUILD / CAST:[/b][/color]\n%s\n\n"
		+ "[color=#2EE6D6][b]SHIFT MODE (%s):[/b][/color]\n%s\n\n"
		+ "[color=#8D9BB0]-- KEYWORDS --[/color]\n%s"
	) % [
		String(cdef["name"]), int(cdef["energy_cost"]),
		String(cdef.get("build_desc", "")),
		sv_lbl, String(cdef.get("shift_desc", "")),
		kw
	]


func _inspect_cell(cell_idx: int) -> void:
	var c := Board6x6.from_idx(cell_idx)
	var tid := sim.board.tower_ids[cell_idx]
	if tid != -1 and sim.towers.has(tid):
		var t: Dictionary = sim.towers[tid]
		var tdef: Dictionary = sim.tower_defs[String(t["def_id"])]
		var bonus: Dictionary = sim.tower_conduit_bonuses.get(tid, {})
		var is_oc := float(t["overclock_timer"]) > 0.0
		var oc_txt := "[color=#FFF2C2][b]OVERCLOCK x%.1f (%.1fs)[/b][/color]\n" % [float(t["overclock_mult"]), float(t["overclock_timer"])] if is_oc else ""
		_lbl_inspector.text = (
			"[color=%s][b]%s (Lv%d)[/b][/color]  [%s]\n%s"
			+ "• Base DMG: [b]%.1f[/b] | Rate: [b]%.2f/s[/b] | Range: [b]%.1f[/b]\n"
			+ "• Active Conduits: [color=#2EE6D6][b]%d[/b][/color] (+%d%% DMG)\n"
			+ "• Lifetime DMG: [b]%d[/b]\n\n"
			+ "[color=#FFD599]%s[/color]\n"
			+ "[color=#7BF5EA]Conduit: %s[/color]"
		) % [
			String(t["color"]), String(t["name"]), int(t["level"]), String(t["tag"]), oc_txt,
			float(tdef["damage"]) * (1.0 + 0.42 * float(int(t["level"]) - 1)),
			float(tdef["attack_rate"]), float(tdef["range"]),
			int(bonus.get("link_count", 0)), int(round(float(bonus.get("dmg_pct", 0.0)) * 100.0)),
			int(round(float(t["total_dmg"]))),
			String(tdef["desc"]), String(tdef["conduit_desc"])
		]
	else:
		var k := sim.board.kinds[cell_idx]
		var kname := "SPAWN RIFT" if c == Board6x6.SPAWN_CELL else (
			"CORE CITADEL" if c == Board6x6.GOAL_CELL else (
			"ANCHOR KEYSTONE" if k == Board6x6.SlabKind.ANCHOR_PILLAR else (
			"FOUNDATION SLAB" if k == Board6x6.SlabKind.FOUNDATION else "PATH SLAB")))
		var r := sim.board.runes[cell_idx]
		var rname := "OIL (+35% PYRO)" if r == Board6x6.SlabRune.OIL else ("HASTE (+28% Spd)" if r == Board6x6.SlabRune.HASTE else "None")
		var heat := sim.board.row_heat[c.y]
		var hname := "COOL (0E)" if heat == 0 else ("HEATED (+1E)" if heat == 1 else "OVERHEATED (+2E)")
		_lbl_inspector.text = (
			"[color=#2EE6D6][b]%s (%d, %d)[/b][/color]\n"
			+ "• Slab Rune: [b]%s[/b]\n"
			+ "• Row %d Thermal State: [b]%s[/b]\n\n"
			+ OverlaysUI.KEYWORD_GLOSSARY["Heated"]
		) % [kname, c.x, c.y, rname, c.y, hname]


func _push_log(bbcode_line: String) -> void:
	_combat_log_lines.append(bbcode_line)
	if _combat_log_lines.size() > 6:
		_combat_log_lines.pop_front()
	_lbl_log.text = "[color=#8D9BB0][b]COMBAT LOG[/b][/color]\n" + "\n".join(_combat_log_lines)


func _set_speed(mult: float) -> void:
	_speed_mult = mult
	_paused = false
	_btn_pause.text = "||"


func _toggle_pause() -> void:
	_paused = not _paused
	_btn_pause.text = ">" if _paused else "||"


func _cycle_slowmo_mode() -> void:
	_slowmo_setting = (_slowmo_setting + 1) % 3
	match _slowmo_setting:
		0: _btn_slowmo_mode.text = "Slow:.25x"
		1: _btn_slowmo_mode.text = "Slow:PAUSE"
		2: _btn_slowmo_mode.text = "Slow:OFF"


func _on_undo_pressed() -> void:
	if sim.undo_prep_action():
		AudioManager.play_sfx("card_draw", "SFX_Tactile", -1.5, 0.85)
		_push_log("[color=#9BA7B8]Undid last Prep move.[/color]")
		_rebuild_hand_widgets()


func _on_start_wave_pressed() -> void:
	if sim.start_wave_combat():
		AudioManager.play_sfx("wave_start_drum", "SFX_Tactile", 0.5)
		_cancel_card_selection()
		_consume_sim_events()
		_push_log("[color=#FF9E2C][b]Wave %d Launched![/b][/color]" % sim.wave_index)


func _on_draft_chosen(card_id: String) -> void:
	overlays.hide_overlay()
	sim.pick_draft_card(card_id)
	_consume_sim_events()
	_rebuild_hand_widgets()


func _on_relic_chosen(relic_id: String) -> void:
	overlays.hide_overlay()
	sim.pick_relic(relic_id)
	_consume_sim_events()
	_rebuild_hand_widgets()


func _on_play_again() -> void:
	_start_fresh_run(_run_seed + 137)


# ==============================================================================
# AUTOMATED VISUAL SHOWCASE & MEDIA CAPTURE DRIVER (`--capture` / `--capture-video`)
# ==============================================================================

func _save_viewport_png(filename: String) -> void:
	var img := get_viewport().get_texture().get_image()
	if img != null:
		img.save_png(_capture_out_dir.path_join(filename))


func _tick_capture_driver(delta: float) -> void:
	_capture_timer += delta
	if _capture_mode == "shots":
		# Deterministic 6-state screenshot tour verifying EVERY UI state & Overclock hook!
		match _capture_stage:
			0:
				if _capture_timer >= 0.45:
					_save_viewport_png("shot_01_prep_board.png")
					# Hover Ember Ballista build on (3,4)
					var uid_c01 := _find_hand_uid("C01")
					_dragging_card_uid = uid_c01
					_selected_card_uid = uid_c01
					var cp := board_diorama.cell_center_iso(Board6x6.to_idx(3, 4), true)
					_synthetic_mouse_pos = cp
					_handle_board_hover(cp)
					_capture_stage = 1
					_capture_timer = 0.0
			1:
				if _capture_timer >= 0.35:
					_save_viewport_png("shot_02_build_preview.png")
					# Build Ember Ballista on (3,4) & start Wave 1!
					var uid_c01 := _find_hand_uid("C01")
					sim.play_card_build_or_cast(uid_c01, Board6x6.to_idx(3, 4))
					_consume_sim_events()
					_cancel_card_selection()
					sim.start_wave_combat()
					_consume_sim_events()
					# Fast-forward 5.2s of real combat so enemies enter center killzone
					for _t in range(156):
						sim.step(SimEngine.FIXED_DT)
						_consume_sim_events()
					# Now hover Row 4 Left Handle with a ROW_SLIDE card -> Ghost Path + OVERCLOCK x3.0 READY!
					var uid_s := _find_row_shift_uid()
					_dragging_card_uid = uid_s
					_selected_card_uid = uid_s
					var hp := board_diorama.get_rail_handle_pos(4, -1)
					_synthetic_mouse_pos = hp
					_handle_board_hover(hp)
					_capture_stage = 2
					_capture_timer = 0.0
			2:
				if _capture_timer >= 0.45:
					_save_viewport_png("shot_03_shift_overclock_preview.png")
					# RELEASE SHIFT -> BOOM OVERCLOCK x3.0!!
					var uid_s := _find_row_shift_uid()
					sim.play_card_shift(uid_s, SlabShiftEngine.ShiftKind.ROW_SLIDE, 4, -1)
					_cancel_card_selection()
					_consume_sim_events()
					# Step 4 ticks so Overclock plasma beams & projectiles blaze!
					for _t in range(6):
						sim.step(SimEngine.FIXED_DT)
						_consume_sim_events()
					_capture_stage = 3
					_capture_timer = 0.0
			3:
				if _capture_timer >= 0.14:
					_save_viewport_png("shot_04_overclock_explosion.png")
					# Advance Wave 1 to completion -> Draft 1-of-3 Overlay!
					var guard := 0
					while sim.phase == SimEngine.Phase.WAVE_COMBAT and guard < 1800:
						sim.step(SimEngine.FIXED_DT)
						_consume_sim_events()
						guard += 1
					_capture_stage = 4
					_capture_timer = 0.0
			4:
				if _capture_timer >= 0.35:
					_save_viewport_png("shot_05_draft_overlay.png")
					# Trigger Relic Overlay preview cleanly
					overlays.show_relic_offer(["R01", "R02", "R03"], sim.relic_defs)
					_capture_stage = 5
					_capture_timer = 0.0
			5:
				if _capture_timer >= 0.35:
					_save_viewport_png("shot_06_relic_overlay.png")
					# Trigger Victory Scorecard preview cleanly
					sim.telemetry["victory"] = true
					sim.telemetry["wave_reached"] = 5
					sim.telemetry["core_hp_end"] = 11
					sim.telemetry["kills_total"] = 74
					overlays.show_end_screen(true, sim.telemetry)
					_capture_stage = 6
					_capture_timer = 0.0
			6:
				if _capture_timer >= 0.35:
					_save_viewport_png("shot_07_victory_scorecard.png")
					get_tree().quit(0)

	elif _capture_mode == "video":
		# Captures 240 crisp 24fps frames (10.0s real clutch sequence: Build -> Wave -> Slow-Mo Shift Preview -> BOOM Overclock x3.0 Melting Enemies!)
		var frames_dir := _capture_out_dir.path_join("frames")
		DirAccess.make_dir_recursive_absolute(frames_dir)
		var f := _capture_frame_idx
		if f == 0:
			# Start in Wave 1 combat with Ember Ballista already built @ (3,4) & enemies streaming in!
			var uid_c01 := _find_hand_uid("C01")
			sim.play_card_build_or_cast(uid_c01, Board6x6.to_idx(3, 4))
			_consume_sim_events()
			sim.start_wave_combat()
			_consume_sim_events()
			for _t in range(110):
				sim.step(SimEngine.FIXED_DT)
				_consume_sim_events()
		elif f == 36:
			# Begin Slow-Mo drag preview on Row 4 Left Handle -> Ghost Path + OVERCLOCK x3.0 READY!
			var uid_s := _find_row_shift_uid()
			_dragging_card_uid = uid_s
			_selected_card_uid = uid_s
			var hp := board_diorama.get_rail_handle_pos(4, -1)
			_synthetic_mouse_pos = hp
			_handle_board_hover(hp)
		elif f == 86:
			# Execute Shift -> BOOM OVERCLOCK x3.0!
			var uid_s := _find_row_shift_uid()
			sim.play_card_shift(uid_s, SlabShiftEngine.ShiftKind.ROW_SLIDE, 4, -1)
			_cancel_card_selection()
			_consume_sim_events()
		elif f == 160:
			# Build a 2nd tower (Arc Pylon) onto (4,4) for extra firework synergy!
			var uid_c02 := _find_hand_uid("C02")
			if uid_c02 != -1:
				sim.play_card_build_or_cast(uid_c02, Board6x6.to_idx(4, 4))
				_consume_sim_events()

		# Deterministically step 1 frame (~1/24s) of combat so video pacing is rock-solid 24fps!
		var slow := 0.25 if (f >= 36 and f < 86) else 1.0
		var sub_dt := (1.0 / 24.0) * slow
		sim.step(sub_dt)
		_consume_sim_events()
		board_diorama.tick_visuals(1.0 / 24.0)
		juice.update_juice(1.0 / 24.0)

		var img := get_viewport().get_texture().get_image()
		if img != null:
			img.save_png(frames_dir.path_join("frame_%04d.png" % f))
		_capture_frame_idx += 1
		if _capture_frame_idx >= 240:
			get_tree().quit(0)


func _find_hand_uid(card_id: String) -> int:
	for c in sim.deck.hand:
		if String(c["id"]) == card_id:
			return int(c["uid"])
	return -1


func _find_row_shift_uid() -> int:
	for c in sim.deck.hand:
		var cdef: Dictionary = sim.card_defs[String(c["id"])]
		var sv := String(cdef.get("shift_vector", ""))
		if sv == "ROW_SLIDE" or sv == "ANY":
			return int(c["uid"])
	return int(sim.deck.hand[0]["uid"]) if not sim.deck.hand.is_empty() else -1
