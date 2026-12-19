extends Control
## Main Game Scene Controller for SHIFTWARD (Pure-2D Voxel Sprite-Stacking Edition).
## Architecture:
## - Pure-2D 426x240 logical pixel canvas SubViewport upscaled 3x nearest-neighbor (zero 3D meshes)
## - Living Highland Wildflower Meadow + 5-Layer Pebbled Mountain Stream + Unified Vector Wind Field
## - Articulated Voxel Slice Stacks with dynamic 3D normals, quadratic wind bend & 2.15x X-Ray Slices (V)
## - Native-resolution HUD CanvasLayer + ScreenTacticalOverlay (Bezier targeting arrow & callout pills)
## - Screen Stack (Live Diorama Title -> Gameplay -> Pause / How-To-Play / Draft / Relic / Victory)

const VignetteShader = preload("res://src/shaders/tactical_vignette.gdshader")

const COL_AMBER := ShiftwardTheme.COL_AMBER
const COL_TEAL := ShiftwardTheme.COL_TEAL
const COL_DANGER := ShiftwardTheme.COL_DANGER
const COL_TEXT := ShiftwardTheme.COL_TEXT
const COL_MUTED := ShiftwardTheme.COL_MUTED
const COL_OC_GOLD := Color("#FFF2C2")

var sim: SimEngine
var binder: BinderStore
var settings: SettingsStore
var _loading_prefs: bool = false
var _world_viewport: SubViewport
var _world_display: TextureRect
var board_diorama: BoardDiorama
var _screen_overlay: _ScreenTacticalOverlay
var juice: JuiceController
var cutin_banner: OverclockCutIn
var overlays: OverlaysUI
var _hud_root: Control
var _vignette_rect: ColorRect
var _vignette_mat: ShaderMaterial

# HUD Controls
var _lbl_hp: Label
var _lbl_gold: Label
var _lbl_wave: Label
var _lbl_hazard_badge: Label
var _lbl_relics: Label
var _lbl_status_pill: Label
var _btn_lang: Button
var _btn_binder_hud: Button
var _btn_xray_slices: Button
var _btn_speed_1: Button
var _btn_speed_2: Button
var _btn_speed_3: Button
var _btn_pause: Button
var _btn_slowmo_mode: Button
var _btn_shake: Button
var _btn_mute: Button
var _btn_skip_tut: Button
var _btn_menu_hud: Button

var _boss_bar_panel: PanelContainer
var _boss_bar_lbl: Label
var _boss_bar_pb: ProgressBar

var _lbl_wave_title: Label
var _lbl_wave_roster: RichTextLabel
var _lbl_next_wave: Label
var _synergy_panel: PanelContainer
var _lbl_synergy_hdr: Label
var _lbl_synergy_body: RichTextLabel
var _relic_icons_row: HBoxContainer
var _btn_field_guide: Button
var _lbl_inspector: RichTextLabel
var _lbl_log: RichTextLabel
var _legend_action_pill: PanelContainer
var _lbl_legend_pill_hdr: Label
var _btn_legend_targeting: Button
var _btn_legend_recall: Button

var _lbl_energy: Label
var _lbl_shifts: Label
var _lbl_piles: Label
var _btn_undo: Button
var _btn_mulligan: Button
var _btn_start_wave: Button
var _wave_pb: ProgressBar
var _hand_layer: Control
var _card_widgets: Array[CardWidget] = []
var _hand_layout_snapped: bool = false

# Gameplay / Input State
var _sim_accum: float = 0.0
var _speed_mult: float = 1.0
var _paused: bool = false
var _was_paused_before_overlay: bool = false
var _bgm_gesture_unlocked: bool = false
var _slowmo_setting: int = 0 # 0 = 0.25x, 1 = 0.0x Pause, 2 = 1.0x Off
var _selected_card_uid: int = -1
var _selected_tower_id: int = -1
var _dragging_card_uid: int = -1
var _decal_cooldown: float = 0.0
var _hover_sfx_cooldown: float = 0.0
var _drag_in_shift_zone: bool = false
var _last_shift_zone_sound: bool = false
var _shift_dir_flip: int = 1
var _active_card_origin_screen: Vector2 = Vector2(640.0, 580.0)
var _active_pointer_screen: Vector2 = Vector2(640.0, 320.0)
var _combat_log_lines: Array[String] = []
var _run_seed: int = 20261218
var _selected_hazard_level: int = 0
var _end_screen_shown: bool = false
var _wave_total_enemies: int = 10
var _title_wind_timer: float = 0.0

# Camera Smoothing & HUD Dirty-Check Caches
var _cam_zoom: float = 1.0
var _cam_pan: Vector2 = Vector2.ZERO
var _last_proc_tick_usec: int = 0
var _hud_wave_sig: String = ""
var _hud_synergy_sig: String = ""
var _hud_relics_sig: String = ""

# Wave 1 60s Interactive Tutorial
var _tut_step: int = 0
var _tut_slowmo_nudge: bool = false
var _tut_enabled: bool = true

# Automated CLI Showcase Mode (`--capture` / `--capture-video`)
var _capture_mode: String = ""
var _capture_frame_idx: int = 0
var _capture_timer: float = 0.0
var _capture_stage: int = 0
var _capture_out_dir: String = ""
var _synthetic_mouse_pos: Vector2 = Vector2(640, 320)


# Native-resolution Crisp Tactical Screen Overlay (Labels, Callout Pills & Curved Bezier Arrow!)
class _ScreenTacticalOverlay extends Node2D:
	var owner_ctrl: Control
	var _font: Font

	func _ready() -> void:
		_font = ShiftwardTheme.get_font_bold()

	func _draw() -> void:
		if owner_ctrl == null or owner_ctrl.sim == null or owner_ctrl.board_diorama == null:
			return
		var dio: BoardDiorama = owner_ctrl.board_diorama
		var sim_ref: SimEngine = owner_ctrl.sim
		var ov: OverlaysUI = owner_ctrl.overlays
		var hide_for_title: bool = ov != null and ov.current_screen == OverlaysUI.ScreenId.TITLE

		# 1. Crisp Native-Res SPAWN & CORE Badges (hidden during Title Screen so diorama stays pure art!)
		if not hide_for_title:
			var loc_o := get_node_or_null("/root/Loc") if is_inside_tree() else null
			var sp_lbl := String(loc_o.t("lbl_spawn")) if loc_o != null else "SPAWN"
			var core_lbl := String(loc_o.tf("lbl_core_fmt", [sim_ref.core_hp, sim_ref.max_core_hp])) if loc_o != null else ("CORE %d/%d" % [sim_ref.core_hp, sim_ref.max_core_hp])
			var sp_p: Vector2 = owner_ctrl.world_to_screen(dio.cell_center_iso(Board6x6.to_idx(Board6x6.SPAWN_CELL.x, Board6x6.SPAWN_CELL.y), false))
			_draw_pill(sp_p + Vector2(0.0, -42.0), sp_lbl, Color("#4B151B"), Color("#FF8A94"), 10)

			var core_p: Vector2 = owner_ctrl.world_to_screen(dio.cell_center_iso(Board6x6.to_idx(Board6x6.GOAL_CELL.x, Board6x6.GOAL_CELL.y), false))
			var hp_ratio := float(sim_ref.core_hp) / maxf(1.0, float(sim_ref.max_core_hp))
			var glow_col := COL_AMBER.lerp(COL_DANGER, 1.0 - hp_ratio)
			var core_lift := -128.0 if dio.xray_slices_enabled else -78.0
			_draw_pill(core_p + Vector2(0.0, core_lift), core_lbl, Color(0.05, 0.07, 0.11, 0.88), COL_OC_GOLD, 11, glow_col)

			# Sleek Overclock x3.0 micro-badges floating above active Overclocked towers
			for tid in sim_ref.towers.keys():
				var t: Dictionary = sim_ref.towers[tid]
				if float(t["overclock_timer"]) > 0.0:
					var tp: Vector2 = owner_ctrl.world_to_screen(dio.cell_center_iso(int(t["cell_idx"]), true))
					var lift_y := -138.0 if dio.xray_slices_enabled else -92.0
					_draw_pill(tp + Vector2(0.0, lift_y), "×%.1f" % float(t["overclock_mult"]), Color(0.14, 0.09, 0.02, 0.88), COL_OC_GOLD, 9, COL_AMBER)

		# 2. Live 2.15x Vertical Slice X-Ray Mode Indicator Pill (bottom-center above dock — zero collision with Boss bar!)
		var cx := get_viewport_rect().size.x * 0.5
		var vp_h := get_viewport_rect().size.y
		if dio.xray_slices_enabled and not hide_for_title:
			var loc_x := get_node_or_null("/root/Loc") if is_inside_tree() else null
			var xtxt := String(loc_x.t("xray_banner")) if loc_x != null else "X-RAY LAYER VIEW (2.15×)  [PRESS V TO EXIT]"
			_draw_pill(Vector2(cx, vp_h - 210.0), xtxt, Color(0.05, 0.11, 0.14, 0.95), Color("#A8F2E8"), 12, ShiftwardTheme.COL_BRASS)

		if hide_for_title:
			return

		var loc_p := get_node_or_null("/root/Loc") if is_inside_tree() else null

		# 3. Boss Row Slam Warning Pill
		for e in sim_ref.enemies:
			if bool(e["alive"]) and bool(e["is_boss"]) and float(e["slam_telegraph"]) > 0.0:
				var slam_txt := String(loc_p.tf("boss_slam_pill", [int(e["slam_target_row"]), float(e["slam_telegraph"])])) if loc_p != null else ("ANCHOR BRUTE SLAMMING ROW %d (%.1fs)!" % [int(e["slam_target_row"]), float(e["slam_telegraph"])])
				_draw_pill(Vector2(cx, 108.0), slam_txt, COL_DANGER, Color.WHITE, 13, COL_OC_GOLD)

		# 4. Shift & Build Preview Callout Pills
		var banner_y := 78.0
		if dio.active_card_is_shift_mode and not dio.shift_preview.is_empty():
			var valid := bool(dio.shift_preview.get("valid", false))
			if valid:
				if bool(dio.shift_preview.get("will_overclock", false)):
					var oc_txt := String(loc_p.tf("call_overclock_ready", [float(dio.shift_preview.get("overclock_mult", 3.0))])) if loc_p != null else ("OVERCLOCK ×%.1f READY!" % float(dio.shift_preview.get("overclock_mult", 3.0)))
					_draw_pill(Vector2(cx, banner_y), oc_txt, Color(0.14, 0.09, 0.03, 0.95), Color("#FFF0BC"), 13, ShiftwardTheme.COL_GOLD_BRIGHT)
				else:
					var extra_e := int(dio.shift_preview.get("extra_energy", 0))
					var msg := (String(loc_p.t("call_shift_ready_heat")) if extra_e > 0 else String(loc_p.t("call_shift_ready_free"))) if loc_p != null else ("SHIFT READY (+1E HEATED)" if extra_e > 0 else "SHIFT READY (0E FREE)")
					_draw_pill(Vector2(cx, banner_y), msg, Color(0.05, 0.11, 0.14, 0.95), Color("#A8F2E8"), 12, ShiftwardTheme.COL_BRASS)
			else:
				var reason := String(dio.shift_preview.get("reason", "BLOCKED"))
				var reason_disp := String(loc_p.reason_text(reason)) if loc_p != null else reason.replace("_", " ")
				var blk_txt := String(loc_p.tf("call_shift_blocked", [reason_disp])) if loc_p != null else ("× SHIFT BLOCKED: " + reason_disp)
				_draw_pill(Vector2(cx, banner_y), blk_txt, COL_DANGER, Color.WHITE, 12, COL_OC_GOLD)
		elif dio.active_card_dragging and dio.hover_cell != -1:
			var cp: Vector2 = owner_ctrl.world_to_screen(dio.cell_center_iso(dio.hover_cell, true))
			if dio.build_preview_ok:
				var cname := String(loc_p.card_name(dio.active_card_def)).to_upper() if loc_p != null else String(dio.active_card_def.get("name", "")).to_upper()
				var lbl := String(loc_p.t("awaken_arrow_lbl")) if (dio.build_preview_merge and loc_p != null) else (String(loc_p.tf("call_cast_prefix", [cname])) if loc_p != null else ("CAST " + cname))
				_draw_pill(cp + Vector2(0.0, -56.0), lbl, Color(0.14, 0.09, 0.03, 0.95), Color("#FFF0BC"), 12, ShiftwardTheme.COL_GOLD_BRIGHT)
			elif dio.build_preview_reason != "":
				var b_reason := String(loc_p.reason_text(dio.build_preview_reason)) if loc_p != null else dio.build_preview_reason.replace("_", " ")
				_draw_pill(cp + Vector2(0.0, -56.0), "× " + b_reason, COL_DANGER, Color.WHITE, 11, COL_OC_GOLD)

		# 5. Curved Slay-the-Spire Style Bezier Targeting Arrow!
		if dio.active_card_dragging:
			var start_p: Vector2 = owner_ctrl._active_card_origin_screen
			var end_p: Vector2 = owner_ctrl._active_pointer_screen
			if dio.hover_rail_row != -1:
				end_p = owner_ctrl.world_to_screen(dio.get_rail_handle_pos(dio.hover_rail_row, dio.hover_rail_dir))
			elif dio.hover_pivot.x != -1:
				end_p = owner_ctrl.world_to_screen(dio.get_pivot_handle_pos(dio.hover_pivot.x, dio.hover_pivot.y))
			elif dio.hover_cell != -1:
				end_p = owner_ctrl.world_to_screen(dio.cell_center_iso(dio.hover_cell, true))

			var arrow_col := COL_TEAL if dio.active_card_is_shift_mode else (COL_AMBER if dio.build_preview_ok or dio.hover_cell == -1 else COL_DANGER)
			var mid_p := (start_p + end_p) * 0.5 + Vector2(0.0, -minf(120.0, start_p.distance_to(end_p) * 0.34))
			var steps := 18
			var prev := start_p
			for i in range(1, steps + 1):
				var t := float(i) / float(steps)
				var u := 1.0 - t
				var pt := u * u * start_p + 2.0 * u * t * mid_p + t * t * end_p
				var w := lerpf(4.0, 7.5, t)
				if i % 2 == 1 or i == steps:
					draw_line(prev, pt, Color(arrow_col.r, arrow_col.g, arrow_col.b, 0.30), w + 5.0, true)
					draw_line(prev, pt, arrow_col, w, true)
				prev = pt
			var tan_dir := (end_p - mid_p).normalized()
			var perp := Vector2(-tan_dir.y, tan_dir.x)
			draw_colored_polygon(PackedVector2Array([
				end_p + tan_dir * 4.0,
				end_p - tan_dir * 16.0 + perp * 11.0,
				end_p - tan_dir * 16.0 - perp * 11.0,
			]), COL_OC_GOLD)
			draw_colored_polygon(PackedVector2Array([
				end_p + tan_dir * 1.0,
				end_p - tan_dir * 13.0 + perp * 8.0,
				end_p - tan_dir * 13.0 - perp * 8.0,
			]), arrow_col)

	func _draw_pill(center: Vector2, text: String, bg: Color, txt_col: Color, fsize: int = 12, border_col: Color = Color(1, 1, 1, 0.35)) -> void:
		if _font == null:
			return
		var sz := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize)
		var r := Rect2(center.x - sz.x * 0.5 - 11.0, center.y - sz.y * 0.5 - 4.5, sz.x + 22.0, sz.y + 9.0)
		var outer_gold := border_col if (border_col.a > 0.5 and border_col != Color.WHITE) else ShiftwardTheme.COL_BRASS
		# Soft obsidian drop shadow
		draw_rect(Rect2(r.position + Vector2(0.0, 2.0), r.size), Color(0.02, 0.03, 0.05, 0.62))
		# Outer dark obsidian bevel backing
		draw_rect(r.grow(1.5), Color("#080A10"))
		# Sculpted interior plaque fill
		draw_rect(r, bg)
		# Outer antique-gold bezel hairline
		draw_rect(r, outer_gold, false, 1.5)
		# Subtle inner burnished-gold double trim hairline
		draw_rect(r.grow(-2.2), Color(ShiftwardTheme.COL_GOLD_BRIGHT.r, ShiftwardTheme.COL_GOLD_BRIGHT.g, ShiftwardTheme.COL_GOLD_BRIGHT.b, 0.28), false, 1.0)
		draw_string(_font, Vector2(center.x - sz.x * 0.5, center.y + sz.y * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, txt_col)


func _ready() -> void:
	theme = ShiftwardTheme.build_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	binder = BinderStore.new()
	settings = SettingsStore.new()
	_detect_cli_capture_mode()
	_build_scene_hierarchy()
	if juice != null:
		juice.shake_strength = SettingsStore.DEFAULT_SHAKE_STRENGTH
	if Loc != null:
		Loc.language_changed.connect(_on_language_changed)
	if DisplayServer.get_name() != "headless" and _capture_mode == "":
		_load_user_prefs()
	_start_fresh_run(_run_seed, _capture_mode != "video")


func _load_user_prefs() -> void:
	if settings == null:
		settings = SettingsStore.new()
	_loading_prefs = true
	var loaded := settings.load_from_disk()
	if not loaded and settings.last_load_error == "NOT_FOUND" and not settings.save_locked_future_version and binder != null:
		var legacy := binder.load_prefs()
		if not legacy.is_empty():
			settings.apply_dict({
				"lang": legacy.get("lang", settings.lang),
				"bgm_volume": legacy.get("bgm_slider", settings.bgm_volume),
				"sfx_volume": legacy.get("sfx_slider", settings.sfx_volume),
				"muted": legacy.get("muted", settings.muted),
				"shake_enabled": legacy.get("shake_enabled", settings.shake_enabled),
				"shake_strength": legacy.get("shake_strength", SettingsStore.DEFAULT_SHAKE_STRENGTH),
				"reduce_flashing": legacy.get("reduce_flashing", settings.reduce_flashing),
				"slowmo_mode": legacy.get("slowmo_setting", settings.slowmo_mode),
			})
			if DisplayServer.get_name() != "headless" and _capture_mode == "":
				settings.save_to_disk()
	if Loc != null:
		Loc.set_language(settings.lang)
	if AudioManager != null:
		AudioManager.set_bus_volume_slider("BGM_Bus", settings.bgm_volume)
		AudioManager.set_bus_volume_slider("SFX_Bus", settings.sfx_volume)
		AudioManager.set_muted(settings.muted)
	if juice != null:
		juice.shake_enabled = settings.shake_enabled
		juice.shake_strength = settings.shake_strength
		juice.reduce_flashing = settings.reduce_flashing
		juice.reduce_camera_motion = settings.reduce_camera_motion
	_slowmo_setting = settings.slowmo_mode
	_loading_prefs = false
	_sync_accessibility_to_children()
	_sync_overlay_setting_labels()


func _save_user_prefs() -> void:
	if _loading_prefs or settings == null or DisplayServer.get_name() == "headless" or _capture_mode != "":
		return
	settings.lang = Loc.lang if Loc != null else settings.lang
	if AudioManager != null:
		settings.bgm_volume = AudioManager.bgm_slider
		settings.sfx_volume = AudioManager.sfx_slider
		settings.muted = AudioManager.muted
	if juice != null:
		settings.shake_enabled = juice.shake_enabled
		settings.shake_strength = juice.shake_strength
		settings.reduce_flashing = juice.reduce_flashing
		settings.reduce_camera_motion = juice.reduce_camera_motion
	settings.slowmo_mode = _slowmo_setting
	settings.save_to_disk()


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
	# 1. Deep Forest-Slate Fallback Background
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color("#122422")
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	# 2. Pure-2D 426x240 Logical Pixel Canvas SubViewport (3x Nearest-Neighbor Upscale!)
	_world_viewport = SubViewport.new()
	_world_viewport.name = "PixelWorldViewport"
	_world_viewport.size = Vector2i(int(BoardDiorama.WORLD_W), int(BoardDiorama.WORLD_H))
	_world_viewport.transparent_bg = false
	_world_viewport.handle_input_locally = false
	_world_viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	_world_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_world_viewport)

	board_diorama = BoardDiorama.new()
	board_diorama.name = "BoardDiorama"
	_world_viewport.add_child(board_diorama)

	# Full-screen Nearest-Neighbor Display of the 426x240 Voxel-Slice Highland Diorama!
	_world_display = TextureRect.new()
	_world_display.name = "PixelWorldDisplay"
	_world_display.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_world_display.texture = _world_viewport.get_texture()
	_world_display.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_world_display.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_world_display.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_world_display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_world_display)

	# 3. Native-Resolution Crisp Tactical Overlay + Floating Popups (CanvasLayer 4)
	var world_fx_layer := CanvasLayer.new()
	world_fx_layer.layer = 4
	add_child(world_fx_layer)

	_screen_overlay = _ScreenTacticalOverlay.new()
	_screen_overlay.name = "ScreenTacticalOverlay"
	_screen_overlay.owner_ctrl = self
	world_fx_layer.add_child(_screen_overlay)

	juice = JuiceController.new()
	juice.name = "JuiceController"
	world_fx_layer.add_child(juice)

	# 4. Tactical Slow-Mo Vignette Shader Layer (CanvasLayer 5)
	var vig_layer := CanvasLayer.new()
	vig_layer.layer = 5
	add_child(vig_layer)
	_vignette_rect = ColorRect.new()
	_vignette_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_vignette_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette_mat = ShaderMaterial.new()
	_vignette_mat.shader = VignetteShader
	_vignette_mat.set_shader_parameter("slowmo_amount", 0.0)
	_vignette_mat.set_shader_parameter("danger_pulse", 0.0)
	_vignette_mat.set_shader_parameter("reduce_flashing", 0.0)
	_vignette_rect.material = _vignette_mat
	vig_layer.add_child(_vignette_rect)

	# 5. Anchor-Responsive HUD Layer (CanvasLayer 10)
	var hud_layer := CanvasLayer.new()
	hud_layer.layer = 10
	add_child(hud_layer)
	_hud_root = Control.new()
	_hud_root.name = "HudRoot"
	_hud_root.theme = theme
	_hud_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_layer.add_child(_hud_root)

	_build_top_bar()
	_build_boss_hp_banner()
	_build_left_sidebar()
	_build_right_sidebar()
	_build_bottom_dock()

	# 5.5. 0.45s Holographic 3D Parallax Overclock Legend Cut-In Banner (CanvasLayer 15)
	var cutin_layer := CanvasLayer.new()
	cutin_layer.layer = 15
	add_child(cutin_layer)
	cutin_banner = OverclockCutIn.new()
	cutin_banner.name = "OverclockCutInBanner"
	cutin_layer.add_child(cutin_banner)

	# Wire tactile diorama settle signal, shared WCAG 2.3.1 flash gate, and video capture clocks
	board_diorama.slab_shift_settled.connect(_on_slab_shift_settled)
	board_diorama.flash_gate = Callable(juice, "try_consume_large_flash")
	cutin_banner.flash_gate = Callable(juice, "try_consume_large_flash")
	if _capture_mode == "video":
		juice.manual_clock = true
		cutin_banner.manual_clock = true

	# 6. Modal Screen Stack Layer (CanvasLayer 20 — strictly above Cut-In, JuiceController & HUD!)
	var overlay_layer := CanvasLayer.new()
	overlay_layer.layer = 20
	add_child(overlay_layer)
	overlays = OverlaysUI.new()
	overlays.name = "OverlaysUI"
	overlays.start_campaign_requested.connect(enter_gameplay_from_title)
	overlays.continue_run_requested.connect(_on_continue_saved_run)
	overlays.continue_endless_requested.connect(_on_continue_endless)
	overlays.hazard_selected.connect(_on_hazard_selected)
	overlays.resume_requested.connect(_close_pause_menu)
	overlays.hud_modal_closed.connect(_close_hud_modal_restore_pause)
	overlays.restart_requested.connect(_on_play_again)
	overlays.return_to_title_requested.connect(_on_return_to_title)
	overlays.draft_chosen.connect(_on_draft_chosen)
	overlays.booster_picked.connect(_on_booster_picked)
	overlays.relic_chosen.connect(_on_relic_chosen)
	overlays.heirloom_engrave_requested.connect(_on_heirloom_engrave)
	overlays.open_binder_requested.connect(_on_open_binder_from_overlay)
	overlays.language_toggle_requested.connect(_on_toggle_language)
	overlays.slowmo_cycle_requested.connect(_cycle_slowmo_mode)
	overlays.shake_toggle_requested.connect(_toggle_shake)
	overlays.mute_toggle_requested.connect(_toggle_mute)
	overlays.xray_toggle_requested.connect(_toggle_xray_slices)
	overlays.bgm_volume_changed.connect(_on_bgm_volume_changed)
	overlays.sfx_volume_changed.connect(_on_sfx_volume_changed)
	overlays.shake_strength_changed.connect(_on_shake_strength_changed)
	overlays.reduce_flash_toggle_requested.connect(_toggle_reduce_flashing)
	overlays.reduce_motion_toggle_requested.connect(_toggle_reduce_camera_motion)
	overlays.booster_revealed.connect(_on_booster_revealed)
	overlay_layer.add_child(overlays)


func _get_world_display_transform() -> Dictionary:
	var vp := get_viewport_rect().size
	if vp.x <= 1.0 or vp.y <= 1.0:
		return { "scale": 3.0, "offset": Vector2.ZERO }
	var s := maxf(vp.x / BoardDiorama.WORLD_W, vp.y / BoardDiorama.WORLD_H)
	var drawn := Vector2(BoardDiorama.WORLD_W * s, BoardDiorama.WORLD_H * s)
	var off := (vp - drawn) * 0.5
	return { "scale": s, "offset": off }


func world_to_screen(wpos: Vector2) -> Vector2:
	var tr := _get_world_display_transform()
	return wpos * float(tr["scale"]) + Vector2(tr["offset"])


func screen_to_world(spos: Vector2) -> Vector2:
	var tr := _get_world_display_transform()
	return (spos - Vector2(tr["offset"])) / maxf(0.001, float(tr["scale"]))


func _make_hud_btn(label: String, min_w: float = 38.0, accent: Color = ShiftwardTheme.COL_SLATE_BORDER) -> Button:
	var b := Button.new()
	b.text = label
	b.custom_minimum_size = Vector2(min_w, 30)
	b.focus_mode = Control.FOCUS_ALL
	var is_tiny := (min_w > 0.0 and min_w <= 34.0)
	var pm_x := 10.0 if is_tiny else 16.0
	var pm_y := 9.0 if is_tiny else 10.0
	var pad_x := 3.0 if is_tiny else 6.0
	var tint := ShiftwardTheme._button_obsidian_tint(Color("#151A24"), accent)
	var st := ShiftwardTheme.make_9slice("btn_obsidian", pm_x, pm_y, pm_x, pm_y, pad_x, 3.0, pad_x, 3.0, tint)
	if st != null:
		var hov := st.duplicate() as StyleBoxTexture
		hov.modulate_color = Color(minf(1.32, tint.r * 1.22), minf(1.28, tint.g * 1.16), minf(1.18, tint.b * 1.04), 1.0)
		var foc := st.duplicate() as StyleBoxTexture
		foc.modulate_color = Color(minf(1.36, tint.r * 1.28), minf(1.32, tint.g * 1.22), minf(1.18, tint.b * 1.06), 1.0)
		var prs := st.duplicate() as StyleBoxTexture
		prs.modulate_color = Color(tint.r * 0.76, tint.g * 0.76, tint.b * 0.80, 1.0)
		var dis := st.duplicate() as StyleBoxTexture
		dis.modulate_color = Color(0.55, 0.57, 0.62, 0.78)
		b.add_theme_stylebox_override("normal", st)
		b.add_theme_stylebox_override("hover", hov)
		b.add_theme_stylebox_override("focus", foc)
		b.add_theme_stylebox_override("pressed", prs)
		b.add_theme_stylebox_override("disabled", dis)
	else:
		var fb := StyleBoxFlat.new()
		fb.bg_color = Color("#161E2C")
		fb.border_color = ShiftwardTheme.COL_BRASS_DIM
		fb.set_border_width_all(1)
		fb.border_width_bottom = 2
		fb.set_corner_radius_all(4)
		fb.content_margin_left = pad_x
		fb.content_margin_right = pad_x
		var hov_fb := fb.duplicate()
		hov_fb.bg_color = Color("#243148")
		hov_fb.border_color = COL_AMBER
		var foc_fb := fb.duplicate()
		foc_fb.border_color = ShiftwardTheme.COL_GOLD_BRIGHT
		foc_fb.set_border_width_all(2)
		var prs_fb := fb.duplicate()
		prs_fb.bg_color = Color("#101622")
		b.add_theme_stylebox_override("normal", fb)
		b.add_theme_stylebox_override("hover", hov_fb)
		b.add_theme_stylebox_override("focus", foc_fb)
		b.add_theme_stylebox_override("pressed", prs_fb)
	b.add_theme_color_override("font_color", Color("#EFE6D5"))
	b.add_theme_color_override("font_hover_color", ShiftwardTheme.COL_AMBER_LIGHT)
	b.add_theme_color_override("font_focus_color", ShiftwardTheme.COL_GOLD_BRIGHT)
	b.add_theme_color_override("font_pressed_color", COL_AMBER)
	b.add_theme_color_override("font_disabled_color", Color("#666E7C"))
	b.add_theme_font_size_override("font_size", 11)
	return b


func _build_top_bar() -> void:
	var bar := PanelContainer.new()
	bar.name = "TopBar"
	bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	bar.offset_bottom = 48.0
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.045, 0.055, 0.085, 0.95)
	st.border_color = ShiftwardTheme.COL_BRASS
	st.border_width_bottom = 2
	st.set_content_margin_all(6)
	bar.add_theme_stylebox_override("panel", st)
	_hud_root.add_child(bar)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 6)
	bar.add_child(hbox)

	var brand := Label.new()
	brand.text = "SHIFTWARD"
	brand.add_theme_color_override("font_color", ShiftwardTheme.COL_GOLD_BRIGHT)
	brand.add_theme_font_override("font", ShiftwardTheme.get_font_bold())
	brand.add_theme_font_size_override("font_size", 14)
	hbox.add_child(brand)

	_lbl_hp = Label.new()
	_lbl_hp.add_theme_color_override("font_color", Color("#FF7A85"))
	_lbl_hp.add_theme_font_size_override("font_size", 13)
	hbox.add_child(_lbl_hp)

	_lbl_gold = Label.new()
	_lbl_gold.add_theme_color_override("font_color", Color("#F4C430"))
	_lbl_gold.add_theme_font_size_override("font_size", 13)
	hbox.add_child(_lbl_gold)

	_lbl_wave = Label.new()
	_lbl_wave.add_theme_color_override("font_color", COL_TEXT)
	_lbl_wave.add_theme_font_size_override("font_size", 13)
	hbox.add_child(_lbl_wave)

	_lbl_hazard_badge = Label.new()
	_lbl_hazard_badge.name = "HazardBadgeLabel"
	_lbl_hazard_badge.add_theme_color_override("font_color", COL_AMBER)
	_lbl_hazard_badge.add_theme_font_size_override("font_size", 12)
	_lbl_hazard_badge.visible = false
	hbox.add_child(_lbl_hazard_badge)

	_lbl_relics = Label.new()
	_lbl_relics.add_theme_color_override("font_color", COL_TEAL)
	_lbl_relics.add_theme_font_size_override("font_size", 11)
	hbox.add_child(_lbl_relics)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.size_flags_stretch_ratio = 0.15
	hbox.add_child(spacer)

	_lbl_status_pill = Label.new()
	_lbl_status_pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lbl_status_pill.size_flags_stretch_ratio = 8.0
	_lbl_status_pill.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_status_pill.clip_text = true
	_lbl_status_pill.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_lbl_status_pill.add_theme_color_override("font_color", ShiftwardTheme.COL_AMBER_LIGHT)
	_lbl_status_pill.add_theme_font_size_override("font_size", 11)
	hbox.add_child(_lbl_status_pill)

	var spacer2 := Control.new()
	spacer2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer2.size_flags_stretch_ratio = 0.15
	hbox.add_child(spacer2)

	_btn_skip_tut = _make_hud_btn(Loc.t("btn_skip_hint"), 54, COL_TEAL)
	_apply_compact_btn_margins(_btn_skip_tut, 5)
	_btn_skip_tut.pressed.connect(func():
		_tut_step = 2
		_tut_slowmo_nudge = false
		_btn_skip_tut.visible = false
		_sync_tutorial_highlights()
	)
	hbox.add_child(_btn_skip_tut)

	_btn_lang = _make_hud_btn("VI" if Loc.lang == "VI" else "EN", 30, ShiftwardTheme.COL_AETHER)
	_btn_lang.pressed.connect(_on_toggle_language)
	_apply_compact_chip(_btn_lang, false)
	hbox.add_child(_btn_lang)

	_btn_binder_hud = _make_hud_btn(Loc.t("btn_binder_short"), 52, ShiftwardTheme.COL_AETHER)
	_btn_binder_hud.pressed.connect(_open_binder_from_hud)
	_apply_compact_btn_margins(_btn_binder_hud, 6)
	hbox.add_child(_btn_binder_hud)

	# Clean X-Ray Layer View toggle (V)
	_btn_xray_slices = _make_hud_btn(Loc.t("top_xray"), 50, COL_TEAL)
	_btn_xray_slices.pressed.connect(_toggle_xray_slices)
	_apply_compact_btn_margins(_btn_xray_slices, 6)
	hbox.add_child(_btn_xray_slices)

	_btn_speed_1 = _make_hud_btn("1x", 26)
	_btn_speed_2 = _make_hud_btn("2x", 26)
	_btn_speed_3 = _make_hud_btn("3x", 26)
	_apply_compact_chip(_btn_speed_1, false)
	_apply_compact_chip(_btn_speed_2, false)
	_apply_compact_chip(_btn_speed_3, false)
	_btn_speed_1.pressed.connect(func(): _set_speed(1.0))
	_btn_speed_2.pressed.connect(func(): _set_speed(2.0))
	_btn_speed_3.pressed.connect(func(): _set_speed(3.0))
	hbox.add_child(_btn_speed_1)
	hbox.add_child(_btn_speed_2)
	hbox.add_child(_btn_speed_3)

	_btn_pause = _make_hud_btn("||", 26)
	_apply_compact_chip(_btn_pause, false)
	_btn_pause.pressed.connect(_toggle_pause)
	hbox.add_child(_btn_pause)
	_refresh_speed_pause_visuals()

	_btn_slowmo_mode = _make_hud_btn(Loc.t("top_slow"), 48, COL_TEAL)
	_btn_slowmo_mode.pressed.connect(_cycle_slowmo_mode)
	_apply_compact_btn_margins(_btn_slowmo_mode, 6)
	hbox.add_child(_btn_slowmo_mode)

	_btn_shake = _make_hud_btn(Loc.t("top_shake_on"), 46, COL_TEAL)
	_btn_shake.pressed.connect(_toggle_shake)
	_apply_compact_btn_margins(_btn_shake, 6)
	hbox.add_child(_btn_shake)

	_btn_mute = _make_hud_btn(Loc.t("top_sfx_on"), 40, COL_TEAL)
	_btn_mute.pressed.connect(_toggle_mute)
	_apply_compact_btn_margins(_btn_mute, 6)
	hbox.add_child(_btn_mute)

	_btn_menu_hud = _make_hud_btn(Loc.t("btn_menu"), 42, COL_AMBER)
	_btn_menu_hud.pressed.connect(_on_menu_button_pressed)
	_apply_compact_btn_margins(_btn_menu_hud, 6)
	hbox.add_child(_btn_menu_hud)


func _build_boss_hp_banner() -> void:
	var holder := CenterContainer.new()
	holder.name = "BossBannerHolder"
	holder.set_anchors_preset(Control.PRESET_TOP_WIDE)
	holder.offset_top = 52.0
	holder.offset_bottom = 96.0
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(holder)

	_boss_bar_panel = PanelContainer.new()
	_boss_bar_panel.custom_minimum_size = Vector2(448, 42)
	_boss_bar_panel.add_theme_stylebox_override("panel", ShiftwardTheme.make_obsidian_pill_panel(Color(1.08, 0.78, 0.80, 0.98), 16.0, 6.0))
	_boss_bar_panel.visible = false
	holder.add_child(_boss_bar_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 3)
	_boss_bar_panel.add_child(vb)

	_boss_bar_lbl = Label.new()
	_boss_bar_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_bar_lbl.add_theme_color_override("font_color", Color("#F5C2C7"))
	_boss_bar_lbl.add_theme_font_size_override("font_size", 11)
	vb.add_child(_boss_bar_lbl)

	_boss_bar_pb = ProgressBar.new()
	_boss_bar_pb.custom_minimum_size = Vector2(416, 12)
	_boss_bar_pb.show_percentage = false
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("#9E1B2B")
	fill.border_color = ShiftwardTheme.COL_GOLD_BRIGHT
	fill.border_width_top = 1
	fill.set_corner_radius_all(2)
	_boss_bar_pb.add_theme_stylebox_override("fill", fill)
	vb.add_child(_boss_bar_pb)


func _build_left_sidebar() -> void:
	var vbox := VBoxContainer.new()
	vbox.name = "LeftSidebar"
	vbox.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	vbox.offset_left = 10.0
	vbox.offset_right = 232.0
	vbox.offset_top = 56.0
	vbox.offset_bottom = -196.0
	vbox.add_theme_constant_override("separation", 6)
	_hud_root.add_child(vbox)

	var p_wave := PanelContainer.new()
	p_wave.add_theme_stylebox_override("panel", ShiftwardTheme.make_obsidian_panel(Color(0.055, 0.068, 0.098, 0.94), ShiftwardTheme.COL_BRASS_DIM, 6, 10, true))
	var wv := VBoxContainer.new()
	wv.add_theme_constant_override("separation", 3)
	p_wave.add_child(wv)

	_lbl_wave_title = Label.new()
	_lbl_wave_title.add_theme_color_override("font_color", ShiftwardTheme.COL_GOLD_BRIGHT)
	_lbl_wave_title.add_theme_font_size_override("font_size", 13)
	wv.add_child(_lbl_wave_title)

	_lbl_wave_roster = RichTextLabel.new()
	_lbl_wave_roster.bbcode_enabled = true
	_lbl_wave_roster.fit_content = true
	_lbl_wave_roster.scroll_active = false
	_lbl_wave_roster.custom_minimum_size = Vector2(190, 52)
	_lbl_wave_roster.add_theme_font_size_override("normal_font_size", 11)
	wv.add_child(_lbl_wave_roster)

	var nw_sep := HSeparator.new()
	nw_sep.modulate = Color(0.78, 0.61, 0.24, 0.42)
	wv.add_child(nw_sep)

	_lbl_next_wave = Label.new()
	_lbl_next_wave.name = "NextWavePreviewLabel"
	_lbl_next_wave.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_next_wave.custom_minimum_size = Vector2(190, 26)
	_lbl_next_wave.add_theme_color_override("font_color", Color("#94E8DF"))
	_lbl_next_wave.add_theme_font_size_override("font_size", 10)
	wv.add_child(_lbl_next_wave)
	vbox.add_child(p_wave)

	# Compact Relics & Triad Synergy Card (unified obsidian-gold frame!)
	_synergy_panel = PanelContainer.new()
	_synergy_panel.name = "SynergyPanel"
	_synergy_panel.add_theme_stylebox_override("panel", ShiftwardTheme.make_obsidian_panel(Color(0.055, 0.068, 0.098, 0.94), ShiftwardTheme.COL_BRASS_DIM, 6, 10, true))
	var syn_vb := VBoxContainer.new()
	syn_vb.add_theme_constant_override("separation", 4)
	_synergy_panel.add_child(syn_vb)

	_lbl_synergy_hdr = Label.new()
	_lbl_synergy_hdr.text = Loc.t("synergy_hdr")
	_lbl_synergy_hdr.add_theme_color_override("font_color", ShiftwardTheme.COL_GOLD_BRIGHT)
	_lbl_synergy_hdr.add_theme_font_size_override("font_size", 11)
	_lbl_synergy_hdr.add_theme_font_override("font", ShiftwardTheme.get_font_bold())
	syn_vb.add_child(_lbl_synergy_hdr)

	_relic_icons_row = HBoxContainer.new()
	_relic_icons_row.name = "RelicIconsRow"
	_relic_icons_row.add_theme_constant_override("separation", 3)
	_relic_icons_row.visible = false
	syn_vb.add_child(_relic_icons_row)

	_lbl_synergy_body = RichTextLabel.new()
	_lbl_synergy_body.bbcode_enabled = true
	_lbl_synergy_body.fit_content = true
	_lbl_synergy_body.scroll_active = false
	_lbl_synergy_body.custom_minimum_size = Vector2(190, 48)
	_lbl_synergy_body.add_theme_font_size_override("normal_font_size", 10)
	syn_vb.add_child(_lbl_synergy_body)
	vbox.add_child(_synergy_panel)

	# Compact Field Guide Button (opens full How-To-Play modal on click or H key)
	_btn_field_guide = _make_hud_btn(Loc.t("btn_guide_short"), 206, ShiftwardTheme.COL_BRASS)
	_btn_field_guide.name = "FieldGuideButton"
	_btn_field_guide.custom_minimum_size = Vector2(0, 32)
	_btn_field_guide.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_field_guide.add_theme_font_size_override("font_size", 11)
	_btn_field_guide.pressed.connect(_open_field_guide_from_hud)
	vbox.add_child(_btn_field_guide)


func _build_right_sidebar() -> void:
	var vbox := VBoxContainer.new()
	vbox.name = "RightSidebar"
	vbox.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	vbox.offset_left = -232.0
	vbox.offset_right = -10.0
	vbox.offset_top = 56.0
	vbox.offset_bottom = -196.0
	vbox.add_theme_constant_override("separation", 8)
	_hud_root.add_child(vbox)

	var p_insp := PanelContainer.new()
	p_insp.add_theme_stylebox_override("panel", ShiftwardTheme.make_obsidian_panel(Color(0.055, 0.068, 0.098, 0.94), ShiftwardTheme.COL_BRASS_DIM, 6, 10, true))
	p_insp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_lbl_inspector = RichTextLabel.new()
	_lbl_inspector.bbcode_enabled = true
	_lbl_inspector.scroll_active = true
	_lbl_inspector.add_theme_font_size_override("normal_font_size", 11)
	p_insp.add_child(_lbl_inspector)
	vbox.add_child(p_insp)

	# Compact Tactical Action Pill for the currently selected placed Legend (right rail above Combat Log)
	_legend_action_pill = PanelContainer.new()
	_legend_action_pill.name = "LegendActionPill"
	_legend_action_pill.visible = false
	_legend_action_pill.add_theme_stylebox_override("panel", ShiftwardTheme.make_obsidian_panel(Color(0.06, 0.075, 0.11, 0.95), ShiftwardTheme.COL_GOLD_BRIGHT, 6, 8, true))
	var pill_vb := VBoxContainer.new()
	pill_vb.add_theme_constant_override("separation", 5)
	_legend_action_pill.add_child(pill_vb)

	_lbl_legend_pill_hdr = Label.new()
	_lbl_legend_pill_hdr.name = "LegendPillHeader"
	_lbl_legend_pill_hdr.clip_text = true
	_lbl_legend_pill_hdr.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_lbl_legend_pill_hdr.add_theme_color_override("font_color", ShiftwardTheme.COL_GOLD_BRIGHT)
	_lbl_legend_pill_hdr.add_theme_font_size_override("font_size", 11)
	_lbl_legend_pill_hdr.add_theme_font_override("font", ShiftwardTheme.get_font_bold())
	pill_vb.add_child(_lbl_legend_pill_hdr)

	_btn_legend_targeting = _make_hud_btn("", 190, ShiftwardTheme.COL_BRASS)
	_btn_legend_targeting.name = "LegendTargetingBtn"
	_btn_legend_targeting.custom_minimum_size = Vector2(190, 28)
	_btn_legend_targeting.add_theme_font_size_override("font_size", 10)
	_btn_legend_targeting.pressed.connect(_on_legend_targeting_pressed)
	pill_vb.add_child(_btn_legend_targeting)

	_btn_legend_recall = _make_hud_btn("", 190, ShiftwardTheme.COL_AMBER)
	_btn_legend_recall.name = "LegendRecallBtn"
	_btn_legend_recall.custom_minimum_size = Vector2(190, 28)
	_btn_legend_recall.add_theme_font_size_override("font_size", 10)
	_btn_legend_recall.pressed.connect(_on_legend_recall_pressed)
	pill_vb.add_child(_btn_legend_recall)
	vbox.add_child(_legend_action_pill)

	var p_log := PanelContainer.new()
	p_log.add_theme_stylebox_override("panel", ShiftwardTheme.make_obsidian_panel(Color(0.055, 0.068, 0.098, 0.94), ShiftwardTheme.COL_BRASS_DIM, 6, 10, false))
	p_log.custom_minimum_size = Vector2(222, 130)
	_lbl_log = RichTextLabel.new()
	_lbl_log.bbcode_enabled = true
	_lbl_log.scroll_active = false
	_lbl_log.add_theme_font_size_override("normal_font_size", 10)
	_lbl_log.add_theme_font_size_override("bold_font_size", 10)
	p_log.add_child(_lbl_log)
	vbox.add_child(p_log)


func _build_bottom_dock() -> void:
	var dock := PanelContainer.new()
	dock.name = "BottomDock"
	dock.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	dock.offset_top = -190.0
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.045, 0.055, 0.085, 0.95)
	st.border_color = ShiftwardTheme.COL_BRASS
	st.border_width_top = 2
	st.set_content_margin_all(10)
	dock.add_theme_stylebox_override("panel", st)
	_hud_root.add_child(dock)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	dock.add_child(row)

	var res_panel := PanelContainer.new()
	res_panel.custom_minimum_size = Vector2(246, 166)
	res_panel.add_theme_stylebox_override("panel", ShiftwardTheme.make_obsidian_panel(Color("#121824"), ShiftwardTheme.COL_BRASS_DIM, 6, 10, true))
	row.add_child(res_panel)

	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 7)
	res_panel.add_child(rv)

	_lbl_energy = Label.new()
	_lbl_energy.add_theme_color_override("font_color", COL_AMBER)
	_lbl_energy.add_theme_font_size_override("font_size", 19)
	rv.add_child(_lbl_energy)

	_lbl_shifts = Label.new()
	_lbl_shifts.add_theme_color_override("font_color", COL_TEAL)
	_lbl_shifts.add_theme_font_size_override("font_size", 17)
	rv.add_child(_lbl_shifts)

	_lbl_piles = Label.new()
	_lbl_piles.add_theme_color_override("font_color", COL_MUTED)
	_lbl_piles.add_theme_font_size_override("font_size", 11)
	rv.add_child(_lbl_piles)

	var prep_btn_row := HBoxContainer.new()
	prep_btn_row.add_theme_constant_override("separation", 6)
	rv.add_child(prep_btn_row)

	_btn_undo = _make_hud_btn(Loc.t("btn_undo"), 0, COL_AMBER)
	_btn_undo.name = "UndoButton"
	_btn_undo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_undo.custom_minimum_size = Vector2(0, 32)
	_btn_undo.add_theme_font_size_override("font_size", 10)
	_apply_compact_btn_margins(_btn_undo, 4)
	_btn_undo.pressed.connect(_on_undo_pressed)
	prep_btn_row.add_child(_btn_undo)

	_btn_mulligan = _make_hud_btn(Loc.t("btn_mulligan"), 0, COL_TEAL)
	_btn_mulligan.name = "MulliganButton"
	_btn_mulligan.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_mulligan.custom_minimum_size = Vector2(0, 32)
	_btn_mulligan.add_theme_font_size_override("font_size", 10)
	_apply_compact_btn_margins(_btn_mulligan, 4)
	_btn_mulligan.pressed.connect(_on_mulligan_pressed)
	prep_btn_row.add_child(_btn_mulligan)

	_hand_layer = Control.new()
	_hand_layer.name = "CardHandLayer"
	_hand_layer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hand_layer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_hand_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hand_layer.resized.connect(func(): _update_hand_layout(0.0, true))
	row.add_child(_hand_layer)

	var act_vb := VBoxContainer.new()
	act_vb.custom_minimum_size = Vector2(214, 166)
	act_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	act_vb.add_theme_constant_override("separation", 10)
	row.add_child(act_vb)

	_btn_start_wave = Button.new()
	_btn_start_wave.name = "StartWaveButton"
	_btn_start_wave.custom_minimum_size = Vector2(210, 114)
	_btn_start_wave.focus_mode = Control.FOCUS_ALL
	var cta := ShiftwardTheme.make_cta_button_styles(COL_AMBER, ShiftwardTheme.COL_AMBER_LIGHT, false)
	for k in cta.keys():
		_btn_start_wave.add_theme_stylebox_override(k, cta[k])
	_btn_start_wave.add_theme_color_override("font_color", ShiftwardTheme.COL_OBSIDIAN_INK)
	_btn_start_wave.add_theme_color_override("font_hover_color", ShiftwardTheme.COL_OBSIDIAN_INK)
	_btn_start_wave.add_theme_color_override("font_focus_color", ShiftwardTheme.COL_OBSIDIAN_INK)
	_btn_start_wave.add_theme_color_override("font_pressed_color", ShiftwardTheme.COL_OBSIDIAN_INK)
	_btn_start_wave.add_theme_color_override("font_disabled_color", Color("#94A3B8"))
	_btn_start_wave.add_theme_font_size_override("font_size", 18)
	_btn_start_wave.pressed.connect(_on_start_wave_pressed)
	act_vb.add_child(_btn_start_wave)

	_wave_pb = ProgressBar.new()
	_wave_pb.custom_minimum_size = Vector2(210, 16)
	_wave_pb.show_percentage = false
	act_vb.add_child(_wave_pb)


func _apply_compact_btn_margins(b: Button, horiz_pad: int) -> void:
	for state_name in ["normal", "hover", "focus", "pressed", "disabled"]:
		if b.has_theme_stylebox_override(state_name):
			var sb: StyleBox = b.get_theme_stylebox(state_name)
			if sb != null:
				sb.content_margin_left = horiz_pad
				sb.content_margin_right = horiz_pad


func _set_hud_modal_locked(locked: bool) -> void:
	if _hud_root == null:
		return
	_hud_root.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED if locked else Control.FOCUS_BEHAVIOR_INHERITED
	_hud_root.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED if locked else Control.MOUSE_BEHAVIOR_INHERITED


func _save_run_autosave() -> void:
	if _capture_mode != "" or sim == null or binder == null:
		return
	if sim.phase == SimEngine.Phase.VICTORY or sim.phase == SimEngine.Phase.DEFEAT:
		return
	binder.save_active_run(sim.serialize_run_state())


func _clear_run_autosave() -> void:
	if _capture_mode != "" or binder == null:
		return
	binder.clear_active_run()


func _refresh_title_save_summary() -> void:
	if overlays == null:
		return
	overlays.current_run_seed = _run_seed
	if _capture_mode != "" or binder == null:
		overlays.active_run_summary = {}
	else:
		overlays.active_run_summary = binder.get_active_run_summary()


func _evaluate_live_milestones(extra_boss_slain: bool = false) -> void:
	if _capture_mode != "" or binder == null or sim == null:
		return
	var max_lv := 1
	for tid in sim.towers.keys():
		max_lv = maxi(max_lv, int(sim.towers[tid].get("level", 1)))
	for lid in sim.run_legend_stats.keys():
		max_lv = maxi(max_lv, int(sim.run_legend_stats[lid].get("max_lv", 1)))
	var newly := binder.evaluate_milestones({
		"overclock_triggers": int(sim.telemetry.get("overclock_triggers", 0)),
		"max_tower_level": max_lv,
		"vanguard_drags": int(sim.telemetry.get("vanguard_drags", 0)),
		"boss_slain": extra_boss_slain,
		"heirloom_engraved": sim.heirloom_engraved,
		"victory": bool(sim.telemetry.get("victory", false)),
		"core_hp": sim.core_hp,
		"max_core_hp": sim.max_core_hp,
		"hazard_level": sim.hazard_level,
		"wave_reached": maxi(sim.wave_index, int(sim.telemetry.get("wave_reached", sim.wave_index))),
		"endless_mode": sim.endless_mode,
	})
	_notify_milestones(newly)


func _notify_milestones(newly_unlocked: Array[String]) -> void:
	if newly_unlocked.is_empty():
		return
	AudioManager.play_sfx("ssr_reveal", "SFX_Combo", 0.5, 1.05)
	var vp_cx := get_viewport_rect().size.x * 0.5
	for mid in newly_unlocked:
		var mname := Loc.t(mid + "_name")
		var msg := Loc.tf("milestone_unlocked_toast", [mname])
		var toast_pos := Vector2(vp_cx, 118.0)
		juice.spawn_big_callout(toast_pos, msg, Color("#FFE28A"), 1.25, 22.0, 2.2, true)
		juice.feedback(JuiceController.FeedbackTier.SMALL, toast_pos, Color("#FFE28A"), { "trauma": 0.06, "particles": 8 })
		_push_log("[color=#FFE28A][b]%s[/b][/color]" % msg)


func enter_gameplay_from_title() -> void:
	_clear_run_autosave()
	overlays.current_run_seed = _run_seed
	overlays.hide_overlay()
	_hud_root.visible = true
	_set_hud_modal_locked(false)
	_paused = false
	board_diorama.title_showcase_mode = false
	board_diorama.xray_slices_enabled = false
	_sync_overlay_setting_labels()
	AudioManager.ensure_bgm_started()
	AudioManager.play_sfx("wave_start_drum", "SFX_Tactile", -1.5, 1.1)


func _on_continue_saved_run() -> void:
	if binder == null:
		enter_gameplay_from_title()
		return
	var saved := binder.load_active_run()
	if saved.is_empty():
		enter_gameplay_from_title()
		return
	var restored := SimEngine.new()
	if not restored.restore_run_state(saved, DataRegistry.get_bundle(), binder):
		_clear_run_autosave()
		enter_gameplay_from_title()
		return
	sim = restored
	_run_seed = int(sim.rng.master_seed) if sim.rng != null else _run_seed
	_selected_hazard_level = sim.hazard_level
	overlays.selected_hazard_level = _selected_hazard_level
	overlays.current_run_seed = _run_seed
	board_diorama.sim = sim
	board_diorama.reset_visuals()
	board_diorama.title_showcase_mode = false
	board_diorama.xray_slices_enabled = false
	juice.reset_all()
	if cutin_banner != null:
		cutin_banner.reset_cutin()
	_selected_card_uid = -1
	_select_tower(-1)
	_dragging_card_uid = -1
	_drag_in_shift_zone = false
	_end_screen_shown = false
	_paused = false
	_sim_accum = 0.0
	_tut_step = 2
	_tut_slowmo_nudge = false
	_btn_skip_tut.visible = false
	_sync_tutorial_highlights()
	_rebuild_hand_widgets()
	_update_hand_layout(0.0, true)
	_sync_overlay_setting_labels()
	_set_speed(_speed_mult)
	_refresh_all_hud()
	_set_default_inspector()
	_hud_root.visible = true
	if sim.phase == SimEngine.Phase.DRAFT_REWARD and not sim.current_booster_pack.is_empty():
		overlays.show_booster_offer(sim.wave_index, sim.current_booster_pack, sim.card_defs, sim.legend_defs)
		_set_hud_modal_locked(true)
	elif sim.phase == SimEngine.Phase.RELIC_REWARD and not sim.current_relic_offers.is_empty():
		overlays.show_relic_offer(sim.current_relic_offers, sim.relic_defs)
		_set_hud_modal_locked(true)
	else:
		overlays.hide_overlay()
		_set_hud_modal_locked(false)
	AudioManager.play_sfx("wave_start_drum", "SFX_Tactile", -1.5, 1.05)
	_push_log(Loc.tf("log_wave_prep_ready", [sim.wave_index]))


func _on_menu_button_pressed() -> void:
	if overlays.current_screen in [
		OverlaysUI.ScreenId.TITLE,
		OverlaysUI.ScreenId.DRAFT,
		OverlaysUI.ScreenId.RELIC,
		OverlaysUI.ScreenId.END,
		OverlaysUI.ScreenId.BINDER,
		OverlaysUI.ScreenId.INSPECTOR,
		OverlaysUI.ScreenId.HOW_TO_PLAY,
	]:
		return
	if overlays.current_screen == OverlaysUI.ScreenId.PAUSE:
		_close_pause_menu()
		return
	open_pause_menu()


func open_pause_menu() -> void:
	if overlays.current_screen in [
		OverlaysUI.ScreenId.TITLE,
		OverlaysUI.ScreenId.DRAFT,
		OverlaysUI.ScreenId.RELIC,
		OverlaysUI.ScreenId.BINDER,
		OverlaysUI.ScreenId.INSPECTOR,
		OverlaysUI.ScreenId.HOW_TO_PLAY,
	]:
		return
	if juice != null:
		juice.cancel_hit_stop()
	_paused = true
	overlays.current_run_seed = _run_seed
	_sync_overlay_setting_labels()
	overlays.show_pause_menu()
	_set_hud_modal_locked(true)


func _on_slab_shift_settled(is_pivot: bool) -> void:
	AudioManager.play_sfx("slab_lock_clunk", "SFX_Tactile", 0.0 if is_pivot else -0.8)
	if juice != null and board_diorama != null:
		var center_pos := world_to_screen(board_diorama.grid_to_iso(3.0, 3.0, 1.0))
		juice.feedback(
			JuiceController.FeedbackTier.SMALL,
			center_pos,
			COL_TEAL,
			{ "trauma": 0.14 if is_pivot else 0.10, "particles": 4 }
		)


func _sync_accessibility_to_children() -> void:
	if juice == null:
		return
	var rf := juice.reduce_flashing
	var rcm := juice.reduce_camera_motion
	if board_diorama != null:
		board_diorama.reduce_flashing = rf
		board_diorama.reduce_camera_motion = rcm
	if cutin_banner != null:
		cutin_banner.reduce_flashing = rf
		cutin_banner.reduce_camera_motion = rcm
	if _vignette_mat != null:
		_vignette_mat.set_shader_parameter("reduce_flashing", 1.0 if rf else 0.0)
	for w in _card_widgets:
		if w != null:
			w.reduce_flashing = rf
			w.reduce_camera_motion = rcm


func _exit_tree() -> void:
	if _world_display != null:
		_world_display.position = Vector2.ZERO
		_world_display.rotation = 0.0
		_world_display.scale = Vector2.ONE
	if _screen_overlay != null:
		_screen_overlay.position = Vector2.ZERO
		_screen_overlay.rotation = 0.0
		_screen_overlay.scale = Vector2.ONE
	_cam_zoom = 1.0
	_cam_pan = Vector2.ZERO
	if juice != null:
		juice.reset_all()
	if cutin_banner != null:
		cutin_banner.reset_cutin()


func _close_pause_menu() -> void:
	overlays.hide_overlay()
	_set_hud_modal_locked(false)
	_paused = false


func _close_hud_modal_restore_pause() -> void:
	overlays.hide_overlay()
	_set_hud_modal_locked(false)
	_paused = _was_paused_before_overlay


func _on_return_to_title() -> void:
	if sim != null and sim.phase in [SimEngine.Phase.WAVE_PREP, SimEngine.Phase.DRAFT_REWARD, SimEngine.Phase.RELIC_REWARD]:
		_save_run_autosave()
	_start_fresh_run(_run_seed + 137, true)


func _start_fresh_run(seed_val: int, show_title: bool = false) -> void:
	_run_seed = seed_val
	sim = SimEngine.new()
	sim.init_with_data(DataRegistry.get_bundle(), seed_val, binder, _selected_hazard_level)
	board_diorama.sim = sim
	board_diorama.reset_visuals()
	board_diorama.xray_slices_enabled = false
	juice.reset_all()
	if cutin_banner != null:
		cutin_banner.reset_cutin()

	_selected_card_uid = -1
	_select_tower(-1)
	_dragging_card_uid = -1
	_drag_in_shift_zone = false
	_decal_cooldown = 0.0
	_end_screen_shown = false
	_paused = false
	_sim_accum = 0.0
	_combat_log_lines.clear()
	_tut_step = 0 if _tut_enabled else 2
	_tut_slowmo_nudge = false
	_btn_skip_tut.visible = _tut_enabled

	_push_log(Loc.t("log_bastion_ready"))
	_rebuild_hand_widgets()
	_update_hand_layout(0.0, true)
	_sync_tutorial_highlights()
	_sync_overlay_setting_labels()
	_set_speed(_speed_mult)
	_refresh_all_hud()
	_set_default_inspector()

	if show_title:
		_refresh_title_save_summary()
		_sync_overlay_setting_labels()
		_hud_root.visible = false
		board_diorama.title_showcase_mode = true
		overlays.show_title_screen()
		_set_hud_modal_locked(true)
		# Give the live Title Diorama a gentle opening breeze wind eye!
		board_diorama.spawn_wind_eye(Vector2(180.0, 128.0), 96.0, 0.85, 1.6)
	else:
		overlays.current_run_seed = _run_seed
		_hud_root.visible = true
		board_diorama.title_showcase_mode = false
		overlays.hide_overlay()
		_set_hud_modal_locked(false)


func _process(delta: float) -> void:
	if _capture_mode != "":
		_tick_capture_driver(delta)

	var now_usec := Time.get_ticks_usec()
	var cam_dt := delta
	if _capture_mode == "":
		if _last_proc_tick_usec == 0:
			_last_proc_tick_usec = now_usec
		cam_dt = clampf(float(now_usec - _last_proc_tick_usec) / 1_000_000.0, 0.0, 0.1)
	_last_proc_tick_usec = now_usec

	_decal_cooldown = maxf(0.0, _decal_cooldown - delta)
	_hover_sfx_cooldown = maxf(0.0, _hover_sfx_cooldown - cam_dt)

	# Frame-rate-independent camera zoom smoothing + bounds-clamped pan + pixel-snapped shake & roll
	var target_zoom := 1.0
	if not juice.reduce_camera_motion:
		target_zoom = 1.0 + clampf(juice.zoom_offset * (juice.shake_strength if juice.shake_enabled else 0.0), 0.0, JuiceController.ZOOM_OFFSET_MAX)
	_cam_zoom = lerpf(_cam_zoom, target_zoom, 1.0 - exp(-18.0 * cam_dt))
	if absf(_cam_zoom - 1.0) <= 0.0001 and absf(target_zoom - 1.0) <= 0.0001:
		_cam_zoom = 1.0
	var max_pan := _world_display.size * maxf(0.0, (_cam_zoom - 1.0) * 0.5)
	_cam_pan = Vector2(
		clampf(_cam_pan.x, -max_pan.x, max_pan.x),
		clampf(_cam_pan.y, -max_pan.y, max_pan.y)
	)
	var clamped_shake := juice.shake_offset.clamp(Vector2(-14.0, -10.0), Vector2(14.0, 10.0))
	var shake_add := Vector2(roundf(clamped_shake.x), roundf(clamped_shake.y))
	var cam_scale_vec := Vector2.ONE if is_equal_approx(_cam_zoom, 1.0) else Vector2.ONE * _cam_zoom
	var cam_rot := 0.0 if juice.reduce_camera_motion else juice.shake_roll
	var cam_center := _world_display.size * 0.5
	if cam_center.x <= 1.0 or cam_center.y <= 1.0:
		cam_center = get_viewport_rect().size * 0.5
	_world_display.pivot_offset = cam_center
	_world_display.scale = cam_scale_vec
	_world_display.rotation = cam_rot
	_world_display.position = _cam_pan + shake_add
	_screen_overlay.rotation = cam_rot
	_screen_overlay.scale = cam_scale_vec
	if is_equal_approx(cam_rot, 0.0) and cam_scale_vec == Vector2.ONE and _cam_pan == Vector2.ZERO and shake_add == Vector2.ZERO:
		_screen_overlay.position = Vector2.ZERO
	else:
		_screen_overlay.position = cam_center + _cam_pan + shake_add - (cam_center * cam_scale_vec).rotated(cam_rot)
	juice.position = _cam_pan + shake_add

	var modal_active := overlays.visible
	# Keep periodic ambient gust flowing across the Title Screen meadow & stream!
	if overlays.current_screen == OverlaysUI.ScreenId.TITLE:
		_title_wind_timer += delta
		if _title_wind_timer >= 2.8:
			_title_wind_timer = 0.0
			board_diorama.spawn_wind_eye(Vector2(randf_range(130.0, 265.0), randf_range(76.0, 156.0)), 86.0, 0.78, 1.5)

	var is_targeting_in_combat := (not modal_active) and (sim.phase == SimEngine.Phase.WAVE_COMBAT) and (_selected_card_uid != -1 or _dragging_card_uid != -1 or _tut_slowmo_nudge)
	var slowmo_scale := 1.0
	if is_targeting_in_combat:
		match _slowmo_setting:
			0: slowmo_scale = 0.25
			1: slowmo_scale = 0.0
			2: slowmo_scale = 1.0

	AudioManager.set_tactical_slowmo(is_targeting_in_combat and slowmo_scale < 0.9)

	# Adaptive 2-layer Highland BGM intensity: 0.0 Title/Prep/Modals, 0.78 Combat, 1.0 Boss/Overclock
	var target_music := 0.0
	if (not modal_active) and sim != null and sim.phase == SimEngine.Phase.WAVE_COMBAT:
		target_music = 0.78
		var boss_or_oc := false
		for e in sim.enemies:
			if bool(e["alive"]) and bool(e["is_boss"]):
				boss_or_oc = true
				break
		if not boss_or_oc:
			for tid in sim.towers.keys():
				if float(sim.towers[tid]["overclock_timer"]) > 0.0:
					boss_or_oc = true
					break
		if boss_or_oc:
			target_music = 1.0
	AudioManager.set_music_intensity(target_music)

	var target_vig := 1.0 if (is_targeting_in_combat and slowmo_scale < 0.9) else 0.0
	juice.slowmo_vignette = lerpf(juice.slowmo_vignette, target_vig, 1.0 - exp(-10.0 * delta))
	_vignette_mat.set_shader_parameter("slowmo_amount", juice.slowmo_vignette)
	_vignette_mat.set_shader_parameter("danger_pulse", juice.danger_vignette)
	_vignette_mat.set_shader_parameter("reduce_flashing", 1.0 if juice.reduce_flashing else 0.0)

	if not modal_active and not _paused and not juice.is_hit_stopped() and sim.phase == SimEngine.Phase.WAVE_COMBAT:
		var effective_dt := delta * _speed_mult * slowmo_scale
		_sim_accum += effective_dt
		var guard := 0
		while _sim_accum >= SimEngine.FIXED_DT and guard < 8:
			sim.step(SimEngine.FIXED_DT)
			_sim_accum -= SimEngine.FIXED_DT
			guard += 1
			_consume_sim_events()

	if not modal_active and _tut_step == 1 and sim.phase == SimEngine.Phase.WAVE_COMBAT and not _tut_slowmo_nudge:
		for e in sim.enemies:
			if bool(e["alive"]) and float(e["fx"]) >= 1.35:
				_tut_slowmo_nudge = true
				_sync_tutorial_highlights()
				_push_log(Loc.t("log_tut_shift"))
				break

	if _capture_mode != "video":
		var dio_dt := delta
		if is_targeting_in_combat:
			if slowmo_scale <= 0.001:
				dio_dt = 0.0
			elif slowmo_scale < 0.9:
				dio_dt = delta * 0.35
		board_diorama.tick_visuals(dio_dt)
	_screen_overlay.queue_redraw()
	_update_hand_layout(cam_dt)
	_refresh_all_hud()


func _consume_sim_events() -> void:
	var events := sim.drain_events()
	var need_hand_rebuild := false
	for ev in events:
		var etype := String(ev["type"])
		match etype:
			"tower_built":
				var c_idx := int(ev["cell_idx"])
				var tid := int(ev["tower_id"])
				var deploy_slot := String(ev.get("deploy_slot", "HIGH"))
				var elem_col := ShiftwardTheme.element_color(String(ev.get("tag", "AETHER")))
				var screen_pos := world_to_screen(board_diorama.cell_center_iso(c_idx, deploy_slot != "PATH"))
				board_diorama.notify_tower_drop(tid, deploy_slot)
				juice.feedback(
					JuiceController.FeedbackTier.MEDIUM,
					screen_pos,
					elem_col,
					{ "trauma": 0.28, "hit_stop": 0.04, "skip_if_active": true, "particles": 8 }
				)
				AudioManager.play_sfx("tower_drop_slam", "SFX_Tactile", 0.0)
				var d_id := String(ev["def_id"])
				var d_name := String(sim.tower_defs.get(d_id, {}).get("name", d_id))
				_push_log(Loc.tf("log_deployed", [d_name, Board6x6.from_idx(c_idx).x, Board6x6.from_idx(c_idx).y]))
				if _tut_step == 0:
					_tut_step = 1
					_sync_tutorial_highlights()
				need_hand_rebuild = true
			"tower_merged":
				var c_idx := int(ev["cell_idx"])
				var tid := int(ev["tower_id"])
				var deploy_slot := String(ev.get("deploy_slot", sim.towers.get(tid, {}).get("deploy_slot", "HIGH")))
				board_diorama.notify_tower_drop(tid, deploy_slot)
				var sp := world_to_screen(board_diorama.cell_center_iso(c_idx, deploy_slot != "PATH"))
				juice.spawn_popup(sp + Vector2(0, -48), Loc.tf("call_merge_lv", [int(ev["level"])]), ShiftwardTheme.COL_AMBER_LIGHT, 1.25, 34.0, 0.95, true)
				juice.feedback(
					JuiceController.FeedbackTier.MEDIUM,
					sp,
					ShiftwardTheme.COL_AMBER_LIGHT,
					{ "trauma": 0.42, "hit_stop": 0.055, "skip_if_active": false, "particles": 14 }
				)
				AudioManager.play_sfx("awaken_fanfare", "SFX_Combo", 0.0)
				_push_log(Loc.tf("log_awakened", [int(ev["level"])]))
				_evaluate_live_milestones()
				need_hand_rebuild = true
			"rune_applied":
				var c_idx := int(ev["cell_idx"])
				var wp := board_diorama.cell_center_iso(c_idx, false)
				var screen_pos := world_to_screen(wp)
				board_diorama.spawn_physical_burst(wp, 2.0, COL_AMBER, 8, 28.0, 26.0, 2, 0.45)
				juice.feedback(JuiceController.FeedbackTier.SMALL, screen_pos, COL_AMBER)
				var rune_raw := String(ev["rune"]).to_upper()
				var rune_disp := Loc.t("rune_oil_short") if rune_raw == "OIL" else Loc.t("rune_haste_short")
				juice.spawn_popup(screen_pos + Vector2(0, -24), Loc.tf("call_rune_suffix", [rune_disp]), COL_AMBER, 1.1)
				AudioManager.play_sfx("tower_drop_slam", "SFX_Tactile", -1.5)
				need_hand_rebuild = true
			"spell_row_blast":
				var blast_row := int(ev["row"])
				board_diorama.notify_row_blast(blast_row)
				var row_screen_pos := world_to_screen(board_diorama.grid_to_iso(3.0, float(blast_row) + 0.5, 2.0))
				juice.feedback(
					JuiceController.FeedbackTier.MEDIUM,
					row_screen_pos,
					Color("#FF7422"),
					{ "trauma": 0.40, "hit_stop": 0.05, "skip_if_active": true, "particles": 12 }
				)
				AudioManager.play_sfx("fire_pyro", "SFX_Tactile", 1.5, 0.78)
				_push_log(Loc.tf("log_spell_row_blast", [int(ev["hits"])]))
				need_hand_rebuild = true
			"spell_surge", "spell_draw", "spell_overdrive", "spell_detonate", "spell_cool_axes":
				board_diorama.notify_spell_fx(etype, ev)
				var spell_world := board_diorama.grid_to_iso(3.0, 3.0, 2.0)
				if ev.has("cell_idx"):
					var sc_idx := int(ev["cell_idx"])
					if sc_idx >= 0 and sc_idx < Board6x6.CELL_COUNT:
						spell_world = board_diorama.cell_center_iso(sc_idx, true)
				var spell_pos := world_to_screen(spell_world)
				var spell_col := COL_TEAL
				if etype == "spell_detonate":
					spell_col = Color("#FF7422")
					juice.feedback(JuiceController.FeedbackTier.MEDIUM, spell_pos, spell_col)
				else:
					match etype:
						"spell_overdrive": spell_col = COL_AMBER
						"spell_cool_axes": spell_col = Color("#7CF6FF")
						"spell_draw": spell_col = Color("#C084FC")
						_: spell_col = COL_TEAL
					juice.feedback(JuiceController.FeedbackTier.SMALL, spell_pos, spell_col)
				AudioManager.play_sfx("overclock_chime", "SFX_Tactile", -2.0, 1.15)
				if etype == "spell_overdrive":
					_push_log(Loc.tf("log_spell_overdrive", [int(ev.get("extended", 0))]))
				elif etype == "spell_detonate":
					_push_log(Loc.tf("log_spell_detonate", [int(ev.get("hits", 0))]))
				elif etype == "spell_cool_axes":
					_push_log(Loc.t("log_spell_cool_axes_e" if bool(ev.get("bonus_energy", false)) else "log_spell_cool_axes"))
				else:
					_push_log(Loc.tf("log_spell_cast", [etype.replace("spell_", "").to_upper()]))
				need_hand_rebuild = true
			"slab_shifted":
				var remap: Dictionary = ev["cell_remap"]
				var is_pivot := int(ev["kind"]) == SlabShiftEngine.ShiftKind.PIVOT_2X2
				board_diorama.notify_shift_executed(remap, is_pivot)
				AudioManager.play_sfx("slab_pivot_gear" if is_pivot else "slab_slide_heavy", "SFX_Tactile", 0.5)
				var board_center_screen := world_to_screen(board_diorama.grid_to_iso(3.0, 3.0, 1.5))
				juice.feedback(
					JuiceController.FeedbackTier.MEDIUM,
					board_center_screen,
					COL_TEAL,
					{ "trauma": 0.30, "skip_hit_stop": true, "particles": 8 }
				)
				_push_log(Loc.tf("log_shifted", [Loc.t("vec_pivot") if is_pivot else Loc.t("vec_row")]))
				if _tut_step == 1:
					_tut_step = 2
					_tut_slowmo_nudge = false
					_btn_skip_tut.visible = false
					_sync_tutorial_highlights()
				need_hand_rebuild = true
			"overclock_cutin":
				if cutin_banner != null:
					cutin_banner.trigger_cutin(ev)
				juice.begin_cutin_freeze(OverclockCutIn.TOTAL_DURATION, JuiceController.DEFAULT_CUTIN_SLOW)
			"vanguard_dragged_foes":
				var cnt := int(ev.get("count", 1))
				var drag_center := world_to_screen(board_diorama.grid_to_iso(3.0, 3.0, 1.5))
				juice.feedback(
					JuiceController.FeedbackTier.MEDIUM,
					drag_center,
					COL_TEAL,
					{ "trauma": 0.34, "hit_stop": 0.045, "skip_if_active": true, "particles": 10 }
				)
				juice.spawn_big_callout(Vector2(get_viewport_rect().size.x * 0.5, 220.0), Loc.tf("call_vanguard_drag", [cnt]), COL_TEAL, 1.2, 28.0, 1.0, true)
				_push_log(Loc.tf("log_vanguard_drag", [cnt]))
				_evaluate_live_milestones()
			"legend_retreated":
				var c_idx := int(ev["cell_idx"])
				var sp := world_to_screen(board_diorama.cell_center_iso(c_idx, false))
				if _selected_tower_id == int(ev.get("tower_id", -1)):
					_select_tower(-1)
				juice.spawn_popup(sp + Vector2(0, -34), Loc.t("call_retreated_discard"), Color("#FCA5A5"), 1.05, 30.0, 1.0)
				var r_id := String(ev["def_id"])
				_push_log(Loc.tf("log_retreated", [String(sim.tower_defs.get(r_id, {}).get("name", r_id))]))
				need_hand_rebuild = true
			"legend_recalled":
				if _selected_tower_id == int(ev.get("tower_id", -1)):
					_select_tower(-1)
				need_hand_rebuild = true
			"hand_mulliganed":
				need_hand_rebuild = true
			"tower_targeting_changed":
				if _selected_tower_id == int(ev.get("tower_id", -1)):
					_refresh_legend_action_pill()
			"overclock_triggered":
				var oc_cells: PackedInt32Array = ev["cells"]
				var mult := float(ev["multiplier"])
				board_diorama.notify_overclock_cells(oc_cells)
				var center_sum := Vector2.ZERO
				for ci in oc_cells:
					center_sum += board_diorama.cell_center_iso(int(ci), true)
				var oc_screen_pos := get_viewport_rect().size * 0.5
				if oc_cells.size() > 0:
					oc_screen_pos = world_to_screen(center_sum / float(oc_cells.size()))
				AudioManager.duck_bgm(0.55, -7.5)
				juice.feedback(JuiceController.FeedbackTier.LARGE, oc_screen_pos, Color(1.0, 0.85, 0.30), { "skip_if_active": true })
				juice.record_overclock_streak(oc_screen_pos + Vector2(0, -64), mult)
				AudioManager.play_overclock_chime(maxi(0, oc_cells.size() - 3))
				_push_log(Loc.tf("log_overclock", [mult]))
				_evaluate_live_milestones()
			"enemy_damaged":
				var dmg := int(round(float(ev["damage"])))
				var is_oc := bool(ev["is_overclock"])
				var is_crit := bool(ev.get("is_crit", false))
				var is_dot := bool(ev.get("is_dot", false))
				var efx := float(ev["fx"])
				var efy := float(ev["fy"])
				if not is_dot and (is_oc or _decal_cooldown <= 0.0):
					board_diorama.notify_impact_decal(efx, efy, String(ev.get("tag", "KINETIC")))
					if not is_oc:
						_decal_cooldown = 0.06
				var wp := board_diorama.grid_to_iso(efx, efy, 10.0)
				var hit_screen_pos := world_to_screen(wp)
				var kb_dir := _compute_enemy_knockback_dir(efx, efy)
				board_diorama.notify_enemy_hit(int(ev["enemy_id"]), kb_dir, is_crit or is_oc)
				var sp_badge := world_to_screen(board_diorama.cell_center_iso(Board6x6.to_idx(Board6x6.SPAWN_CELL.x, Board6x6.SPAWN_CELL.y), false)) + Vector2(0.0, -42.0)
				var spawn_avoid := Rect2(sp_badge - Vector2(68.0, 26.0), Vector2(136.0, 52.0))
				var bucket_key := clampi(int(floor(efx * 2.0)), 0, 15) + clampi(int(floor(efy * 2.0)), 0, 15) * 16
				if is_crit:
					AudioManager.play_sfx("overclock_chime", "SFX_Combat", -6.0, 1.55, 0.05)
					juice.feedback(JuiceController.FeedbackTier.SMALL, hit_screen_pos, Color("#FFE28A"), { "trauma": 0.08, "particles": 4 })
					juice.spawn_popup(hit_screen_pos, "%d!" % dmg, Color("#FFE28A"), 1.14, 28.0, 0.62, true)
				elif is_oc:
					juice.spawn_popup(hit_screen_pos, "%d!" % dmg, ShiftwardTheme.COL_AMBER_LIGHT, 1.04, 26.0, 0.56, true)
				elif not is_dot and dmg >= 8:
					if juice.has_method("spawn_damage_popup"):
						juice.spawn_damage_popup(bucket_key, hit_screen_pos, dmg, Color("#FFB366"), false, false, spawn_avoid)
					else:
						juice.spawn_popup(hit_screen_pos, str(dmg), Color("#FFB366"), 0.85, 22.0, 0.48, false)
			"enemy_killed":
				var efx := float(ev["fx"])
				var efy := float(ev["fy"])
				var wp := board_diorama.grid_to_iso(efx, efy, 4.0)
				var sp := world_to_screen(wp)
				var is_boss := bool(ev.get("is_boss", false))
				board_diorama.notify_enemy_death(int(ev["enemy_id"]), efx, efy, COL_AMBER if is_boss else COL_DANGER, is_boss)
				if is_boss:
					board_diorama.spawn_wind_eye(wp, 110.0, 1.35, 1.1)
					juice.feedback(JuiceController.FeedbackTier.LARGE, sp, COL_AMBER)
					AudioManager.duck_bgm(0.75, -8.5)
					juice.spawn_big_callout(Vector2(get_viewport_rect().size.x * 0.5, 175.0), Loc.t("call_boss_shattered"), ShiftwardTheme.COL_AMBER_LIGHT, 1.45, 36.0, 1.5, true)
					_evaluate_live_milestones(true)
				else:
					juice.feedback(JuiceController.FeedbackTier.SMALL, sp, COL_DANGER, { "trauma": 0.10, "particles": 4 })
				if bool(ev.get("gained_shift", false)):
					var shift_popup_pos := Vector2(140.0, 520.0)
					if _lbl_shifts != null and _lbl_shifts.is_visible_in_tree():
						var srect := _lbl_shifts.get_global_rect()
						shift_popup_pos = Vector2(srect.get_center().x, srect.position.y - 12.0)
					juice.spawn_popup(shift_popup_pos, Loc.t("call_shift_charge"), COL_TEAL, 1.12, 30.0, 1.1, true)
					AudioManager.play_sfx("card_morph_shift", "SFX_Tactile", 0.0, 1.25)
				AudioManager.play_sfx("enemy_shatter", "SFX_Combat", -2.5)
			"tower_fired":
				var tid := int(ev["tower_id"])
				board_diorama.notify_tower_recoil(tid)
				var tag := String(ev["tag"])
				AudioManager.play_element_attack_sfx(tag, -4.5, 1.0 + (0.14 if bool(ev["is_overclock"]) else 0.0))
			"energy_regen":
				need_hand_rebuild = true
			"boss_slam_telegraph":
				var r := int(ev["row"])
				var dur := float(ev.get("duration", 2.0))
				board_diorama.notify_boss_slam_telegraph(r, dur)
				AudioManager.duck_bgm(0.65, -8.0)
				var row_screen_pos := world_to_screen(board_diorama.grid_to_iso(3.0, float(r) + 0.5, 2.0))
				juice.feedback(JuiceController.FeedbackTier.MEDIUM, row_screen_pos, Color(0.95, 0.25, 0.25))
				AudioManager.play_sfx("boss_horn", "SFX_Combo", 0.5)
				var warn_msg := Loc.tf("boss_telegraph_warn", [r])
				juice.spawn_big_callout(Vector2(get_viewport_rect().size.x * 0.5, 134.0), warn_msg, COL_DANGER, 1.18, 20.0, 1.65)
				_push_log("[color=#E63946][b][!] %s[/b][/color]" % warn_msg)
			"boss_row_locked":
				var r := int(ev["row"])
				var rp := board_diorama.grid_to_iso(3.0, float(r) + 0.5, 2.0)
				var row_screen_pos := world_to_screen(rp)
				board_diorama.spawn_wind_eye(rp, 95.0, 1.2, 0.95)
				juice.feedback(
					JuiceController.FeedbackTier.LARGE,
					row_screen_pos,
					COL_DANGER,
					{ "trauma": 0.68, "hit_stop": 0.09, "particles": 18 }
				)
				AudioManager.play_sfx("slab_lock_clunk", "SFX_Tactile", 2.0, 0.65)
				_push_log(Loc.tf("log_boss_locked", [r]))
			"core_damaged":
				var gate_pos := world_to_screen(board_diorama.cell_center_iso(Board6x6.to_idx(5, 2), false))
				juice.trigger_danger_flash(0.95)
				juice.feedback(
					JuiceController.FeedbackTier.MEDIUM,
					gate_pos,
					COL_DANGER,
					{ "trauma": 0.50, "hit_stop": 0.06, "particles": 14 }
				)
				AudioManager.play_sfx("core_hit_gong", "SFX_Tactile", 1.0)
				juice.spawn_popup(gate_pos + Vector2(0, -48), Loc.tf("call_core_hp_loss", [int(ev["damage"])]), COL_DANGER, 1.35, 36.0, 1.0, true)
				_push_log(Loc.tf("log_core_hit", [int(ev["damage"]), int(ev["core_hp"]), sim.max_core_hp]))
			"enemy_phase_dash":
				board_diorama.notify_phase_dash(float(ev["from_fx"]), float(ev["from_fy"]), float(ev["to_fx"]), float(ev["to_fy"]))
				AudioManager.play_sfx("phase_blink", "SFX_Combat", -3.0)
			"relic_picked":
				var rid_p := String(ev.get("relic_id", ""))
				var rdef_p: Dictionary = sim.relic_defs.get(rid_p, {})
				var rname_p := Loc.relic_name(rdef_p) if not rdef_p.is_empty() else rid_p
				var rcol_p := Color(String(rdef_p.get("color", "#FFE28A")))
				AudioManager.play_sfx("awaken_fanfare", "SFX_Combo", -0.5, 1.08)
				board_diorama.notify_spell_fx("relic_proc", ev)
				juice.spawn_big_callout(Vector2(get_viewport_rect().size.x * 0.5, 180.0), rname_p, rcol_p, 1.22, 26.0, 1.35, true)
				need_hand_rebuild = true
			"relic_triggered":
				var rid_t := String(ev.get("relic_id", ""))
				var board_center := world_to_screen(board_diorama.grid_to_iso(3.0, 3.0, 1.5))
				board_diorama.notify_spell_fx("relic_proc", ev)
				juice.feedback(JuiceController.FeedbackTier.SMALL, board_center, ShiftwardTheme.COL_AMBER_LIGHT)
				if rid_t == "R05":
					AudioManager.play_sfx("overclock_chime", "SFX_Tactile", -1.0, 1.25)
					_push_log(Loc.t("log_r05_proc" if bool(ev.get("drew", true)) else "log_r05_proc_energy_only"))
					need_hand_rebuild = true
				elif rid_t == "R07":
					_push_log(Loc.tf("log_r07_proc", [int(ev.get("hits", 1))]))
			"wave_cleared":
				juice.cancel_hit_stop()
				AudioManager.play_sfx("victory_chord", "SFX_Combo", -1.0, 1.04)
				_cancel_card_selection()
				_save_run_autosave()
				overlays.show_booster_offer(int(ev["wave"]), sim.current_booster_pack, sim.card_defs, sim.legend_defs)
				_set_hud_modal_locked(true)
			"relic_offer_ready":
				juice.cancel_hit_stop()
				_save_run_autosave()
				overlays.show_relic_offer(sim.current_relic_offers, sim.relic_defs)
				_set_hud_modal_locked(true)
			"wave_prep_ready":
				_cancel_card_selection()
				AudioManager.play_sfx("card_draw", "SFX_Tactile", -1.0)
				_push_log(Loc.tf("log_wave_prep_ready", [int(ev["wave"])]))
				_save_run_autosave()
				need_hand_rebuild = true
			"run_victory":
				if not _end_screen_shown:
					_end_screen_shown = true
					juice.cancel_hit_stop()
					if cutin_banner != null:
						cutin_banner.reset_cutin()
					AudioManager.play_sfx("victory_chord", "SFX_Combo", 0.0)
					_clear_run_autosave()
					TelemetryLogger.record_run_end(sim.telemetry)
					if _capture_mode == "" and binder != null:
						_notify_milestones(binder.record_run_result(sim, true))
					overlays.current_run_seed = _run_seed
					overlays.show_end_screen(true, sim.telemetry, sim.victory_mvp_candidates, sim.heirloom_engraved)
					_set_hud_modal_locked(true)
			"run_defeat":
				if not _end_screen_shown:
					_end_screen_shown = true
					juice.cancel_hit_stop()
					if cutin_banner != null:
						cutin_banner.reset_cutin()
					AudioManager.play_sfx("core_hit_gong", "SFX_Tactile", 1.5, 0.72)
					_clear_run_autosave()
					TelemetryLogger.record_run_end(sim.telemetry)
					if _capture_mode == "" and binder != null:
						_notify_milestones(binder.record_run_result(sim, false))
					overlays.current_run_seed = _run_seed
					overlays.show_end_screen(false, sim.telemetry, [], false)
					_set_hud_modal_locked(true)

	if need_hand_rebuild:
		_rebuild_hand_widgets()


func _compute_enemy_knockback_dir(efx: float, efy: float) -> Vector2:
	var enemy_iso := board_diorama.grid_to_iso(efx, efy, 0.0)
	var best_dist_sq := INF
	var kb_dir := Vector2.ZERO
	if sim != null:
		for tid in sim.towers.keys():
			var tower: Dictionary = sim.towers[tid]
			var tc := Board6x6.from_idx(int(tower["cell_idx"]))
			var d_sq := Vector2(efx - (float(tc.x) + 0.5), efy - (float(tc.y) + 0.5)).length_squared()
			if d_sq < best_dist_sq:
				best_dist_sq = d_sq
				var t_iso := board_diorama.grid_to_iso(float(tc.x) + 0.5, float(tc.y) + 0.5, 0.0)
				kb_dir = enemy_iso - t_iso
	if kb_dir.length_squared() <= 0.0001:
		kb_dir = board_diorama.grid_to_iso(efx - 0.5, efy, 0.0) - enemy_iso
	return kb_dir.normalized() if kb_dir.length_squared() > 0.0001 else Vector2(-1.0, 0.0)


# ==============================================================================
# UNIFIED DUAL-CAST INPUT + SCREEN STACK HOTKEYS + V-KEY 2.15x SLICE X-RAY
# ==============================================================================

func _input(event: InputEvent) -> void:
	if not _bgm_gesture_unlocked and (event is InputEventMouseButton or event is InputEventKey or event is InputEventJoypadButton) and event.is_pressed():
		_bgm_gesture_unlocked = true
		AudioManager.ensure_bgm_started()
	if event.is_action_pressed(&"toggle_xray", false):
		if not overlays.visible or overlays.current_screen == OverlaysUI.ScreenId.TITLE:
			_toggle_xray_slices()
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"toggle_binder", false):
		if overlays.current_screen == OverlaysUI.ScreenId.BINDER or overlays.current_screen == OverlaysUI.ScreenId.INSPECTOR:
			overlays._close_binder_return()
			get_viewport().set_input_as_handled()
		elif not overlays.visible:
			_open_binder_from_hud()
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"toggle_guide", false):
		if overlays.current_screen == OverlaysUI.ScreenId.HOW_TO_PLAY:
			if overlays._return_screen_after_help == OverlaysUI.ScreenId.TITLE:
				overlays.show_title_screen()
			elif overlays._return_screen_after_help == OverlaysUI.ScreenId.PAUSE:
				overlays.show_pause_menu()
			else:
				_close_hud_modal_restore_pause()
			get_viewport().set_input_as_handled()
		elif not overlays.visible:
			_open_field_guide_from_hud()
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"pause_menu", false):
		if overlays.current_screen == OverlaysUI.ScreenId.PAUSE:
			_close_pause_menu()
			get_viewport().set_input_as_handled()
			return
		elif overlays.current_screen == OverlaysUI.ScreenId.BINDER:
			overlays._close_binder_return()
			get_viewport().set_input_as_handled()
			return
		elif overlays.current_screen == OverlaysUI.ScreenId.INSPECTOR:
			overlays.show_binder(binder, sim.legend_defs, sim.card_defs)
			get_viewport().set_input_as_handled()
			return
		elif overlays.current_screen == OverlaysUI.ScreenId.HOW_TO_PLAY:
			if overlays._return_screen_after_help == OverlaysUI.ScreenId.TITLE:
				overlays.show_title_screen()
			elif overlays._return_screen_after_help == OverlaysUI.ScreenId.PAUSE:
				overlays.show_pause_menu()
			else:
				_close_hud_modal_restore_pause()
			get_viewport().set_input_as_handled()
			return
		elif not overlays.visible:
			if _selected_card_uid != -1 or _dragging_card_uid != -1:
				_cancel_card_selection()
			elif _selected_tower_id != -1:
				_select_tower(-1)
			else:
				open_pause_menu()
			get_viewport().set_input_as_handled()
			return

	if overlays.visible:
		return

	if event.is_action_pressed(&"wave_start_or_pause", false):
		if sim.phase == SimEngine.Phase.WAVE_PREP:
			_on_start_wave_pressed()
		elif sim.phase == SimEngine.Phase.WAVE_COMBAT:
			_toggle_pause()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"speed_1x", false):
		_set_speed(1.0)
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"speed_2x", false):
		_set_speed(2.0)
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"speed_3x", false):
		_set_speed(3.0)
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"speed_toggle", false):
		_cycle_speed()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"action_undo", false):
		_on_undo_pressed()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"action_mulligan", false):
		if sim.phase == SimEngine.Phase.WAVE_PREP:
			_on_mulligan_pressed()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"target_mode_cycle", false):
		if _selected_tower_id != -1:
			_on_legend_targeting_pressed()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"cycle_legend", false):
		_cycle_selected_board_legend()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"recall_or_flip", false):
		if _selected_tower_id != -1:
			_on_legend_recall_pressed()
		else:
			_shift_dir_flip = -_shift_dir_flip
			_push_log(Loc.tf("log_quick_flip", [Loc.t("dir_right_lbl") if _shift_dir_flip > 0 else Loc.t("dir_left_lbl")]))
		get_viewport().set_input_as_handled()
		return

	if event is InputEventMouseMotion:
		_handle_board_hover(event.position)

	elif event is InputEventMouseButton:
		var vp_sz := get_viewport_rect().size
		var dock_y := vp_sz.y - 190.0
		var in_board_playfield: bool = (event.position.y >= 48.0 and event.position.y < dock_y and event.position.x >= 232.0 and event.position.x <= vp_sz.x - 232.0)
		if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			_cancel_card_selection()
			_select_tower(-1)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if not event.pressed and _dragging_card_uid != -1:
				_try_execute_active_card_at(event.position, _dragging_card_uid)
				_dragging_card_uid = -1
				_selected_card_uid = -1
				_clear_board_preview()
			elif event.pressed and _selected_card_uid != -1 and in_board_playfield:
				var on_hand_card := false
				for cw in _card_widgets:
					if cw != null and cw.is_visible_in_tree() and cw.get_global_rect().has_point(event.position):
						on_hand_card = true
						break
				if not on_hand_card:
					_try_execute_active_card_at(event.position, _selected_card_uid)
					_selected_card_uid = -1
					_clear_board_preview()
			elif event.pressed and _selected_card_uid == -1 and in_board_playfield:
				_handle_board_hover(event.position)
				var hit := board_diorama.screen_to_hit(screen_to_world(event.position))
				if String(hit["type"]) == "CELL":
					var tid := sim.board.tower_ids[int(hit["cell_idx"])]
					if tid != -1 and sim.towers.has(tid):
						_select_tower(tid)
					else:
						_select_tower(-1)
				else:
					_select_tower(-1)


func _handle_board_hover(mouse_screen_pos: Vector2) -> void:
	var active_uid := _dragging_card_uid if _dragging_card_uid != -1 else _selected_card_uid
	_active_pointer_screen = mouse_screen_pos
	var world_pos := screen_to_world(mouse_screen_pos)
	var hit := board_diorama.screen_to_hit(world_pos)
	var htype := String(hit["type"])

	board_diorama.hover_cell = int(hit["cell_idx"]) if htype == "CELL" else -1
	board_diorama.hover_rail_row = int(hit["row"]) if htype == "RAIL" else -1
	board_diorama.hover_rail_dir = int(hit["dir"]) if htype == "RAIL" else 0
	board_diorama.hover_pivot = Vector2i(hit["pivot"]) if htype == "PIVOT" else Vector2i(-1, -1)

	if active_uid != -1:
		var cdef := _get_hand_card_def(active_uid)
		board_diorama.active_card_dragging = true
		board_diorama.active_card_def = cdef

		for w in _card_widgets:
			if w.card_uid == active_uid:
				_active_card_origin_screen = w.global_position + Vector2(w.size.x * w.scale.x * 0.5, 6.0)
				break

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


func _try_execute_active_card_at(mouse_screen_pos: Vector2, card_uid: int) -> bool:
	var hit := board_diorama.screen_to_hit(screen_to_world(mouse_screen_pos))
	var htype := String(hit["type"])
	if htype == "RAIL":
		var shift_outcome := sim.play_card_shift(card_uid, SlabShiftEngine.ShiftKind.ROW_SLIDE, int(hit["row"]), int(hit["dir"]))
		if bool(shift_outcome.get("ok", false)):
			_consume_sim_events()
			return true
		_show_reject_feedback(mouse_screen_pos, String(shift_outcome.get("reason", "BLOCKED")), card_uid)
		return false
	elif htype == "PIVOT":
		var pv: Vector2i = hit["pivot"]
		var shift_outcome := sim.play_card_shift(card_uid, SlabShiftEngine.ShiftKind.PIVOT_2X2, pv, _shift_dir_flip)
		if bool(shift_outcome.get("ok", false)):
			_consume_sim_events()
			return true
		_show_reject_feedback(mouse_screen_pos, String(shift_outcome.get("reason", "BLOCKED")), card_uid)
		return false
	elif htype == "CELL":
		var cast_outcome := sim.play_card_build_or_cast(card_uid, int(hit["cell_idx"]))
		if bool(cast_outcome.get("ok", false)):
			_consume_sim_events()
			return true
		_show_reject_feedback(mouse_screen_pos, String(cast_outcome.get("reason", "INVALID")), card_uid)
		return false
	return false


func _show_reject_feedback(pos: Vector2, reason: String, card_uid: int = -1) -> void:
	AudioManager.play_sfx("slab_invalid_thud", "SFX_Tactile", 0.5)
	var target_uid := card_uid if card_uid != -1 else (_dragging_card_uid if _dragging_card_uid != -1 else _selected_card_uid)
	for w in _card_widgets:
		if w != null and w.card_uid == target_uid:
			w.play_reject_jiggle()
			break
	juice.spawn_popup(pos, "× " + Loc.reason_text(reason), COL_DANGER, 1.1, 28.0, 0.9)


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
# ARCED COLLECTIBLE CARD FAN MANAGEMENT
# ==============================================================================

func _rebuild_hand_widgets() -> void:
	for w in _card_widgets:
		w.queue_free()
	_card_widgets.clear()

	for c in sim.deck.hand:
		var uid := int(c["uid"])
		var cid := String(c["id"])
		var cdef: Dictionary = sim.card_defs[cid]
		var ldef: Dictionary = sim.legend_defs.get(cid, {})
		var w := CardWidget.new()
		w.reduce_flashing = juice.reduce_flashing if juice != null else false
		w.reduce_camera_motion = juice.reduce_camera_motion if juice != null else false
		w.setup(uid, cdef, c, ldef)
		w.card_pressed.connect(_on_card_pressed)
		w.card_drag_started.connect(_on_card_drag_started)
		w.card_hovered.connect(_on_card_hovered)
		_hand_layer.add_child(w)
		_card_widgets.append(w)
	_hand_layout_snapped = false
	_update_hand_layout(0.0, true)


func _update_hand_layout(delta: float, snap_instant: bool = false) -> void:
	var n := _card_widgets.size()
	if n == 0:
		return
	var instant := snap_instant or not _hand_layout_snapped
	var hand_w := maxf(480.0, _hand_layer.size.x)
	var spacing := minf(138.0, (hand_w - 40.0) / maxf(1.0, float(n)))
	var total_w := float(n - 1) * spacing + CardWidget.CARD_W
	var start_x := (hand_w - total_w) * 0.5
	var mpos := _synthetic_mouse_pos if _capture_mode != "" else get_viewport().get_mouse_position()
	var lerp_t := 1.0 if instant else (1.0 - exp(-15.0 * delta))
	var morph_t := 1.0 if instant else (1.0 - exp(-14.0 * delta))
	var drag_pos_t := 1.0 if instant else (1.0 - exp(-24.0 * delta))
	var drag_sc_t := 1.0 if instant else (1.0 - exp(-16.0 * delta))

	# Locate hovered card index for silky Balatro-style Neighbor Parting!
	var hovered_idx := -1
	for i in range(n):
		var cw := _card_widgets[i]
		if cw.is_hovered and cw.card_uid != _dragging_card_uid:
			hovered_idx = i
			break

	for i in range(n):
		var w := _card_widgets[i]
		var cinst := _get_hand_card_inst(w.card_uid)
		w.playable_build = sim.deck.energy >= sim.deck.get_effective_cost(cinst)
		w.playable_shift = sim.deck.shift_charges > 0
		w.is_selected = (w.card_uid == _selected_card_uid or w.card_uid == _dragging_card_uid)
		w.tutorial_pulse = (_tut_step == 0 and w.card_id == "L06") or (_tut_step == 1 and _tut_slowmo_nudge and i == 0)

		var target_morph := 1.0 if (w.is_selected and _drag_in_shift_zone) else 0.0
		w.shift_morph = target_morph if instant else lerpf(w.shift_morph, target_morph, morph_t)

		var norm_idx := 0.0 if n <= 1 else (float(i) / float(n - 1) * 2.0 - 1.0)
		var fan_rot_deg := norm_idx * 2.8
		var arc_y := absf(norm_idx) * absf(norm_idx) * 7.0

		if w.card_uid == _dragging_card_uid:
			var local_m := mpos - _hand_layer.global_position
			var target_pos := local_m + Vector2(-114.0 + w.reject_jiggle_x, 26.0)
			var drag_sc := 0.68 * w.get_pop_scale_mult()
			w.position = target_pos if instant else w.position.lerp(target_pos, drag_pos_t)
			w.scale = Vector2(drag_sc, drag_sc) if instant else w.scale.lerp(Vector2(drag_sc, drag_sc), drag_sc_t)
			var drag_rot := -2.86 if _drag_in_shift_zone else 0.0
			w.rotation_degrees = drag_rot if instant else lerpf(w.rotation_degrees, drag_rot, morph_t)
			w.modulate.a = 0.92
			w.z_index = 40
		else:
			w.modulate.a = 1.0
			var part_x := 0.0
			if hovered_idx != -1 and i != hovered_idx:
				var dist_h := i - hovered_idx
				if absi(dist_h) == 1:
					part_x = 14.0 * signf(float(dist_h))
				elif absi(dist_h) == 2:
					part_x = 6.0 * signf(float(dist_h))
			var base_x := start_x + float(i) * spacing + part_x + w.reject_jiggle_x
			var lifted := w.is_hovered or w.is_selected
			var target_y := -34.0 if lifted else (-15.0 + arc_y)
			var target_pos := Vector2(base_x, target_y)
			var sc := (1.12 if lifted else 0.98) * w.get_pop_scale_mult()
			var target_rot_deg := 0.0 if lifted else fan_rot_deg
			w.position = target_pos if instant else w.position.lerp(target_pos, lerp_t)
			w.scale = Vector2(sc, sc) if instant else w.scale.lerp(Vector2(sc, sc), lerp_t)
			w.rotation_degrees = target_rot_deg if instant else lerpf(w.rotation_degrees, target_rot_deg, lerp_t)
			w.z_index = 20 if lifted else i

	if _hand_layer.size.x > 0.0:
		_hand_layout_snapped = true


func _on_card_pressed(card_uid: int) -> void:
	for w in _card_widgets:
		if w != null and w.card_uid == card_uid:
			w.trigger_select_pop()
			break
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
		for w in _card_widgets:
			if w != null and w.card_uid == card_uid:
				w.trigger_select_pop()
				break
		if _hover_sfx_cooldown <= 0.0:
			_hover_sfx_cooldown = 0.055
			AudioManager.play_sfx("card_hover", "SFX_Tactile", -8.0, 1.0, 0.05)
		_inspect_card(card_uid)


func _cycle_selected_board_legend() -> void:
	if sim == null or sim.towers.is_empty():
		_select_tower(-1)
		return
	var tids: Array[int] = []
	for k in sim.towers.keys():
		tids.append(int(k))
	tids.sort()
	var idx := tids.find(_selected_tower_id)
	var next_tid: int = tids[(idx + 1) % tids.size()]
	_select_tower(next_tid)


# ==============================================================================
# HUD, INSPECTOR, BOSS BAR & OVERLAY HANDLERS
# ==============================================================================

func _set_label_if_changed(lbl: Label, txt: String) -> void:
	if lbl != null and lbl.text != txt:
		lbl.text = txt


func _set_btn_if_changed(btn: Button, txt: String) -> void:
	if btn != null and btn.text != txt:
		btn.text = txt


func _refresh_all_hud() -> void:
	_set_label_if_changed(_lbl_hp, Loc.tf("hp_fmt", [sim.core_hp, sim.max_core_hp]))
	_set_label_if_changed(_lbl_gold, Loc.tf("gold_fmt", [sim.gold]))
	_set_label_if_changed(_lbl_wave, Loc.tf("wave_endless_fmt", [sim.wave_index]) if sim.endless_mode else Loc.tf("wave_fmt", [sim.wave_index, SimEngine.MAX_WAVES]))
	if _lbl_hazard_badge != null:
		if sim.hazard_level > 0:
			_lbl_hazard_badge.visible = true
			var h_txt := Loc.tf("haz_badge_fmt", [sim.hazard_level])
			if _lbl_hazard_badge.text != h_txt:
				_lbl_hazard_badge.text = h_txt
				var hcols := [COL_TEAL, Color("#FACC15"), COL_AMBER, COL_DANGER]
				_lbl_hazard_badge.add_theme_color_override("font_color", hcols[clampi(sim.hazard_level, 0, 3)])
		else:
			_lbl_hazard_badge.visible = false

	var rel_sig := "%s|%s" % [Loc.lang, ",".join(sim.relics)]
	if rel_sig != _hud_relics_sig:
		_hud_relics_sig = rel_sig
		if sim.relics.is_empty():
			_lbl_relics.text = Loc.t("relics_none")
		else:
			var rnames: Array[String] = []
			for rid in sim.relics:
				rnames.append(Loc.relic_name(sim.relic_defs[rid]))
			_lbl_relics.text = Loc.tf("relics_fmt", [", ".join(rnames)])

	var status_txt := ""
	if _tut_step == 0:
		status_txt = Loc.t("hint_1")
	elif _tut_step == 1 and _tut_slowmo_nudge:
		status_txt = Loc.t("hint_2")
	elif _paused:
		status_txt = Loc.t("status_paused")
	elif sim.phase == SimEngine.Phase.WAVE_PREP:
		status_txt = Loc.t("status_prep")
	else:
		var alive := sim._count_alive_enemies() + sim._spawn_queue.size()
		status_txt = Loc.tf("status_combat_fmt", [alive, int(sim.telemetry["overclock_triggers"])])
	_set_label_if_changed(_lbl_status_pill, status_txt)

	var boss_alive: Dictionary = {}
	for e in sim.enemies:
		if bool(e["alive"]) and bool(e["is_boss"]):
			boss_alive = e
			break
	if not boss_alive.is_empty() and not overlays.visible:
		_boss_bar_panel.visible = true
		var bhp := int(ceil(float(boss_alive["hp"])))
		var bmhp := int(ceil(float(boss_alive["max_hp"])))
		var hcfg_b := SimEngine.get_hazard_config(sim.hazard_level)
		var b_dur := float(hcfg_b["boss_lock_dur"])
		var b_dur_s := ("%ds" % int(b_dur)) if is_equal_approx(b_dur, roundf(b_dur)) else ("%.1fs" % b_dur)
		var b_thr_s := "65% & 30%" if bool(hcfg_b["boss_dual_slam"]) else "50%"
		_set_label_if_changed(_boss_bar_lbl, Loc.tf("boss_bar_fmt", [bhp, bmhp, b_dur_s, b_thr_s]))
		_boss_bar_pb.max_value = float(bmhp)
		_boss_bar_pb.value = float(bhp)
	else:
		_boss_bar_panel.visible = false

	var wave_sig := "%s|%d|%d|%d" % [Loc.lang, sim.wave_index, sim.hazard_level, int(sim.endless_mode)]
	if wave_sig != _hud_wave_sig:
		_hud_wave_sig = wave_sig
		var wdef: Dictionary = sim._get_wave_def(sim.wave_index)
		var is_endless_w := bool(wdef.get("is_endless", false))
		var w_title_str := Loc.tf("endless_wave_title_fmt", [sim.wave_index]) if is_endless_w else Loc.wave_title(wdef)
		var w_sum_str := Loc.t("endless_wave_summary_fmt") if is_endless_w else Loc.wave_summary(wdef)
		_lbl_wave_title.text = Loc.tf("wave_hdr_fmt", [sim.wave_index, w_title_str])
		var counts: Dictionary = {}
		var total_w := 0
		for grp in wdef["groups"]:
			var eid := String(grp["enemy_id"])
			var cnt := int(grp["count"])
			counts[eid] = int(counts.get(eid, 0)) + cnt
			total_w += cnt
		_wave_total_enemies = maxi(1, total_w)

		var hcfg := SimEngine.get_hazard_config(sim.hazard_level)
		var lines: Array[String] = ["[color=#CBD5E1]%s[/color]" % w_sum_str]
		for eid in counts.keys():
			var edef: Dictionary = sim.enemy_defs[eid]
			var hp_val := int(floor(float(edef["max_hp"]) * float(wdef.get("hp_mult", 1.0)) * float(hcfg["hp_mult"])))
			var arm_val := int(float(edef["armor"]) + float(hcfg["armor_add"]))
			lines.append("• [color=%s][b]%dx %s[/b][/color] (%d %s%s)" % [
				String(edef["color"]), int(counts[eid]), Loc.enemy_short_name(eid, String(edef["name"])),
				hp_val, Loc.t("hp_short"), Loc.tf("arm_short_fmt", [arm_val]) if arm_val > 0 else ""
			])
		_lbl_wave_roster.text = "\n".join(lines)
		if _lbl_next_wave != null:
			_lbl_next_wave.text = _format_next_wave_preview()
	_refresh_synergy_panel()

	_set_label_if_changed(_lbl_energy, Loc.tf("energy_fmt", [sim.deck.energy, sim.deck.max_energy]))
	_set_label_if_changed(_lbl_shifts, Loc.tf("shifts_fmt", [sim.deck.shift_charges, sim.deck.max_shift_charges]))
	_set_label_if_changed(_lbl_piles, Loc.tf("piles_fmt", [sim.deck.draw_pile.size(), sim.deck.discard_pile.size(), sim.deck.master_deck.size()]))
	_set_btn_if_changed(_btn_undo, Loc.t("btn_undo"))
	_btn_undo.disabled = (sim.phase != SimEngine.Phase.WAVE_PREP or sim._undo_stack.is_empty())
	if _btn_mulligan != null:
		_set_btn_if_changed(_btn_mulligan, Loc.t("btn_mulligan_used") if sim.deck.mulligan_used_this_wave else Loc.t("btn_mulligan"))
		_btn_mulligan.disabled = (sim.phase != SimEngine.Phase.WAVE_PREP or sim.deck.mulligan_used_this_wave or sim.deck.hand.is_empty())

	if _selected_tower_id != -1 and not sim.towers.has(_selected_tower_id):
		_select_tower(-1)
	elif _selected_tower_id != -1:
		_refresh_legend_action_pill()

	if sim.phase == SimEngine.Phase.WAVE_PREP:
		_btn_start_wave.disabled = false
		_set_btn_if_changed(_btn_start_wave, Loc.tf("start_wave_fmt", [sim.wave_index]))
		_wave_pb.value = 0.0
		_wave_pb.max_value = float(_wave_total_enemies)
	else:
		_btn_start_wave.disabled = true
		var rem := sim._count_alive_enemies() + sim._spawn_queue.size()
		_set_btn_if_changed(_btn_start_wave, Loc.tf("combat_prog_fmt", [maxi(0, _wave_total_enemies - rem), _wave_total_enemies]))
		_wave_pb.max_value = float(_wave_total_enemies)
		_wave_pb.value = float(maxi(0, _wave_total_enemies - rem))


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


func _refresh_synergy_panel() -> void:
	if _lbl_synergy_hdr != null:
		_set_label_if_changed(_lbl_synergy_hdr, Loc.t("synergy_hdr"))
	if _lbl_synergy_body == null or sim == null:
		return
	var elems: Array[String] = []
	var has_wild := false
	for tid in sim.towers.keys():
		var t: Dictionary = sim.towers[tid]
		var tag := String(t.get("tag", ""))
		if tag == "AETHER":
			has_wild = true
		if tag != "" and not elems.has(tag):
			elems.append(tag)
	var syn_sig := "%s|%s|%s" % [Loc.lang, ",".join(elems), ",".join(sim.relics)]
	if syn_sig == _hud_synergy_sig:
		return
	_hud_synergy_sig = syn_sig
	var elem_line := ""
	if elems.is_empty():
		elem_line = "[color=#94A3B8]%s[/color]" % Loc.t("synergy_none_board")
	else:
		var chips: Array[String] = []
		for tag in elems:
			var col_hex := "#" + ShiftwardTheme.element_color(tag).to_html(false)
			var ename := Loc.element_name(tag)
			if tag == "AETHER":
				ename += " " + Loc.t("synergy_wildcard_tag")
			chips.append("[color=%s][b]%s[/b][/color]" % [col_hex, ename])
		elem_line = " · ".join(chips)
	var triad_count := mini(3, elems.size())
	var prog_line := ""
	if elems.size() >= 3 or (elems.size() >= 2 and has_wild):
		prog_line = "[color=#FF9E2C][b]* %s[/b][/color]" % Loc.t("synergy_triad_ready")
	else:
		prog_line = "[color=#94E8DF]%s[/color]" % Loc.tf("synergy_triad_need", [triad_count])
	var rel_lines: Array[String] = []
	if _relic_icons_row != null:
		for ch in _relic_icons_row.get_children():
			ch.queue_free()
		_relic_icons_row.visible = not sim.relics.is_empty()
		for rid in sim.relics:
			var rtex := ArtRegistry.get_relic_icon(rid)
			if rtex != null:
				var rdef_ic: Dictionary = sim.relic_defs.get(rid, {})
				var r_rect := TextureRect.new()
				r_rect.texture = rtex
				r_rect.custom_minimum_size = Vector2(20, 20)
				r_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				r_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				r_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
				r_rect.tooltip_text = "%s — %s" % [Loc.relic_name(rdef_ic), Loc.relic_desc(rdef_ic)]
				_relic_icons_row.add_child(r_rect)
	if sim.relics.is_empty():
		rel_lines.append("[color=#64748B]%s[/color]" % Loc.t("synergy_relics_empty"))
	else:
		for rid in sim.relics:
			var rdef: Dictionary = sim.relic_defs.get(rid, {})
			var rcol := String(rdef.get("color", "#2EE6D6"))
			rel_lines.append("[color=%s]• [b]%s[/b][/color] (%s)" % [rcol, Loc.relic_name(rdef), Loc.relic_short(rdef)])
	_lbl_synergy_body.text = "%s\n%s\n[color=#94A3B8][b]%s:[/b][/color] %s" % [
		elem_line, prog_line, Loc.t("synergy_relics_hdr"), "\n".join(rel_lines)
	]


func _set_default_inspector() -> void:
	var g := OverlaysUI.get_glossary()
	_lbl_inspector.text = Loc.t("insp_default_hdr") + String(g["Overclock"]) + "\n\n" + String(g["PATH"])


func _get_hand_card_inst(card_uid: int) -> Dictionary:
	for c in sim.deck.hand:
		if int(c["uid"]) == card_uid:
			return c
	return {}


func _inspect_card(card_uid: int) -> void:
	var cinst := _get_hand_card_inst(card_uid)
	if cinst.is_empty():
		return
	var cid := String(cinst["id"])
	var cdef: Dictionary = sim.card_defs[cid]
	var ldef: Dictionary = sim.legend_defs.get(cid, {})
	var eff_cost := sim.deck.get_effective_cost(cinst)
	var seal := String(cinst.get("seal_id", ""))
	var fin := int(cinst.get("finish_tier", 0))
	var seal_line := ("\n[color=#3CE8B5]• %s[/color]" % Loc.seal_label(seal)) if seal != "" else ""
	var stat_line := ""
	if not ldef.is_empty():
		var slot_s := Loc.t("slot_path") if String(ldef.get("deploy_slot", "HIGH")) == "PATH" else Loc.t("slot_high")
		var blk_lbl := (" · %s %d" % [Loc.t("summary_blocks"), int(ldef["block"])]) if int(ldef["block"]) > 0 else ""
		stat_line = "[color=#FFE5A3][%s] %s · %d/%d%s[/color]  (%s)%s\n" % [
			slot_s, Loc.element_name(String(ldef["tag"])),
			int(ldef["atk"]) + int(cinst.get("bonus_atk", 0)),
			int(ldef["def"]) + int(cinst.get("bonus_def", 0)),
			blk_lbl,
			Loc.t("finish_%d" % clampi(fin, 0, 4)),
			seal_line,
		]
	var kw := OverlaysUI.extract_keywords_bbcode(String(cdef.get("build_desc", "")) + " " + String(cdef.get("shift_desc", "")) + " " + String(ldef.get("deploy_slot", "")) + " Overclock Conduit")
	var sv := String(cdef.get("shift_vector", "ROW_SLIDE"))
	var sv_lbl := Loc.t("vec_pivot") if sv == "PIVOT_2X2" else (Loc.t("vec_any") if sv == "ANY" else Loc.t("vec_row"))
	_lbl_inspector.text = (
		"[color=#FF9E2C][b]%s[/b][/color]  ([color=#FF9E2C]%s[/color])\n%s"
		+ "[color=#FF9E2C][b]%s:[/b][/color] %s\n\n"
		+ "[color=#2EE6D6][b]%s (%s):[/b][/color] %s\n\n"
		+ "%s"
	) % [
		Loc.card_name(cdef), Loc.tf("insp_energy_unit", [eff_cost]), stat_line,
		Loc.t("mode_deploy"), Loc.card_build_desc(cdef),
		Loc.t("mode_shift"), sv_lbl, Loc.card_shift_desc(cdef),
		kw,
	]


func _inspect_cell(cell_idx: int) -> void:
	var c := Board6x6.from_idx(cell_idx)
	var tid := sim.board.tower_ids[cell_idx]
	if tid != -1 and sim.towers.has(tid):
		var t: Dictionary = sim.towers[tid]
		var tdef: Dictionary = sim.tower_defs[String(t["def_id"])]
		var bonus: Dictionary = sim.tower_conduit_bonuses.get(tid, {})
		var is_oc := float(t["overclock_timer"]) > 0.0
		var oc_txt := "[color=#FFF2C2][b]%s[/b][/color]\n" % Loc.tf("call_overclock_mult", [float(t["overclock_mult"])]) if is_oc else ""
		var l_def_id := String(t["def_id"])
		var ldef_i: Dictionary = sim.legend_defs.get(l_def_id, tdef)
		var lv_i := int(t["level"])
		var lv_mult_i := sim._level_stat_mult(lv_i)
		var seal_atk_i := 1.20 if String(t.get("seal_id", "")) == "BLOODFORGE" else 1.0
		var b_atk_scale_i := 1.0 + float(t.get("bonus_atk", 0)) / maxf(100.0, float(tdef.get("atk", 150)))
		var gold_atk_i := 1.0 + (minf(0.40, floorf(float(sim.gold) / 80.0) * 0.08) if sim.has_relic("R08") else 0.0)
		var eff_dmg_i := float(tdef["damage"]) * lv_mult_i * seal_atk_i * b_atk_scale_i * gold_atk_i
		_lbl_inspector.text = Loc.tf("insp_tower_body", [
			String(t["color"]), String(t["name"]), lv_i, Loc.element_name(String(t["tag"])), oc_txt,
			eff_dmg_i,
			float(tdef["attack_rate"]), float(tdef["range"]),
			int(bonus.get("link_count", 0)), int(round(float(bonus.get("dmg_pct", 0.0)) * 100.0)),
			int(round(float(t["total_dmg"]))),
			Loc.legend_desc(ldef_i), Loc.legend_conduit_desc(ldef_i)
		])
	else:
		var k := sim.board.kinds[cell_idx]
		var kname := Loc.t("insp_cell_spawn") if c == Board6x6.SPAWN_CELL else (
			Loc.t("insp_cell_core") if c == Board6x6.GOAL_CELL else (
			Loc.t("insp_cell_anchor") if k == Board6x6.SlabKind.ANCHOR_PILLAR else (
			Loc.t("insp_cell_foundation") if k == Board6x6.SlabKind.FOUNDATION else Loc.t("insp_cell_path"))))
		var r := sim.board.runes[cell_idx]
		var rname := Loc.t("insp_rune_oil") if r == Board6x6.SlabRune.OIL else (Loc.t("insp_rune_haste") if r == Board6x6.SlabRune.HASTE else Loc.t("insp_rune_none"))
		var heat := sim.board.row_heat[c.y]
		var hname := Loc.t("insp_heat_cool") if heat == 0 else (Loc.t("insp_heat_hot") if heat == 1 else Loc.t("insp_heat_over"))
		_lbl_inspector.text = Loc.tf("insp_cell_body", [kname, c.x, c.y, rname, c.y, hname]) + String(OverlaysUI.get_glossary()["Heated"])


func _push_log(bbcode_line: String) -> void:
	_combat_log_lines.append(bbcode_line)
	if _combat_log_lines.size() > 5:
		_combat_log_lines.pop_front()
	_lbl_log.text = Loc.t("combat_log_hdr") + "\n" + "\n".join(_combat_log_lines)


func _toggle_xray_slices() -> void:
	board_diorama.xray_slices_enabled = not board_diorama.xray_slices_enabled
	_sync_overlay_setting_labels()
	AudioManager.play_sfx("card_morph_shift", "SFX_Tactile", -2.5, 1.35 if board_diorama.xray_slices_enabled else 0.85)
	if not overlays.visible:
		_push_log(Loc.tf("log_xray_toggle", [Loc.t("opt_on") if board_diorama.xray_slices_enabled else Loc.t("opt_off")]))


func _set_speed(mult: float) -> void:
	_speed_mult = mult
	_paused = false
	if _btn_pause != null:
		_btn_pause.text = "||"
	_refresh_speed_pause_visuals()


func _cycle_speed() -> void:
	if _speed_mult < 1.5:
		_set_speed(2.0)
	elif _speed_mult < 2.5:
		_set_speed(3.0)
	else:
		_set_speed(1.0)


func _toggle_pause() -> void:
	_paused = not _paused
	_btn_pause.text = ">" if _paused else "||"
	_refresh_speed_pause_visuals()


func _refresh_speed_pause_visuals() -> void:
	_set_btn_accent(_btn_speed_1, COL_AMBER if (not _paused and _speed_mult < 1.5) else ShiftwardTheme.COL_SLATE_BORDER)
	_set_btn_accent(_btn_speed_2, COL_AMBER if (not _paused and _speed_mult >= 1.5 and _speed_mult < 2.5) else ShiftwardTheme.COL_SLATE_BORDER)
	_set_btn_accent(_btn_speed_3, COL_AMBER if (not _paused and _speed_mult >= 2.5) else ShiftwardTheme.COL_SLATE_BORDER)
	_set_btn_accent(_btn_pause, COL_AMBER if _paused else ShiftwardTheme.COL_SLATE_BORDER)


func _apply_compact_chip(btn: Button, is_active_gold: bool) -> void:
	if btn == null:
		return
	var chip_styles := ShiftwardTheme.make_compact_metal_chip_styles(is_active_gold)
	for sk in chip_styles.keys():
		btn.add_theme_stylebox_override(sk, chip_styles[sk])
	var tc := ShiftwardTheme.COL_OBSIDIAN_INK if is_active_gold else Color("#EFE6D5")
	var th := ShiftwardTheme.COL_OBSIDIAN_INK if is_active_gold else ShiftwardTheme.COL_AMBER_LIGHT
	btn.add_theme_color_override("font_color", tc)
	btn.add_theme_color_override("font_hover_color", th)
	btn.add_theme_color_override("font_focus_color", th)
	btn.add_theme_color_override("font_pressed_color", tc)


func _set_btn_accent(btn: Button, border_col: Color) -> void:
	if btn == null:
		return
	var sb: StyleBox = btn.get_theme_stylebox("normal")
	if sb is StyleBoxFlat:
		_apply_compact_chip(btn, border_col == COL_AMBER)
		return
	if sb is StyleBoxTexture:
		var base_tint := Color(0.96, 0.97, 1.00, 1.0)
		var fcol := Color("#D8CCB2")
		if border_col == COL_AMBER:
			base_tint = Color(1.30, 1.18, 0.90, 1.0)
			fcol = ShiftwardTheme.COL_AMBER_LIGHT
		elif border_col == COL_TEAL:
			base_tint = Color(0.95, 1.14, 1.10, 1.0)
			fcol = Color("#EFE6D5")
		var hov_tint := Color(minf(1.42, base_tint.r * 1.18), minf(1.36, base_tint.g * 1.14), minf(1.24, base_tint.b * 1.05), 1.0)
		var foc_tint := Color(minf(1.46, base_tint.r * 1.22), minf(1.40, base_tint.g * 1.18), minf(1.26, base_tint.b * 1.06), 1.0)
		var st_n := sb as StyleBoxTexture
		st_n.modulate_color = base_tint
		var sb_h: StyleBox = btn.get_theme_stylebox("hover")
		if sb_h is StyleBoxTexture:
			(sb_h as StyleBoxTexture).modulate_color = hov_tint
		var sb_f: StyleBox = btn.get_theme_stylebox("focus")
		if sb_f is StyleBoxTexture:
			(sb_f as StyleBoxTexture).modulate_color = foc_tint
		btn.add_theme_color_override("font_color", fcol)
		btn.add_theme_color_override("font_hover_color", ShiftwardTheme.COL_AMBER_LIGHT if border_col == COL_AMBER else Color("#FFF2C2"))
		btn.add_theme_color_override("font_focus_color", ShiftwardTheme.COL_AMBER_LIGHT if border_col == COL_AMBER else Color("#FFF2C2"))


func _cycle_slowmo_mode() -> void:
	_slowmo_setting = (_slowmo_setting + 1) % 3
	_sync_overlay_setting_labels()
	_save_user_prefs()


func _toggle_shake() -> void:
	juice.shake_enabled = not juice.shake_enabled
	if juice.shake_enabled and juice.shake_strength <= 0.05:
		juice.shake_strength = SettingsStore.DEFAULT_SHAKE_STRENGTH
	_sync_overlay_setting_labels()
	_save_user_prefs()


func _on_shake_strength_changed(val: float) -> void:
	var clamped := clampf(val, 0.0, 1.0)
	juice.shake_strength = clamped
	juice.shake_enabled = clamped > 0.001
	_sync_overlay_setting_labels()
	_save_user_prefs()


func _update_shake_hud_button() -> void:
	if _btn_shake == null:
		return
	if not juice.shake_enabled or juice.shake_strength <= 0.001:
		_btn_shake.text = Loc.t("top_shake_off")
		_set_btn_accent(_btn_shake, ShiftwardTheme.COL_SLATE_BORDER)
	elif juice.shake_strength <= 0.75:
		_btn_shake.text = Loc.t("top_shake_half")
		_set_btn_accent(_btn_shake, COL_AMBER)
	else:
		_btn_shake.text = Loc.t("top_shake_on")
		_set_btn_accent(_btn_shake, COL_TEAL)


func _toggle_reduce_flashing() -> void:
	var next_val := not juice.reduce_flashing
	juice.reduce_flashing = next_val
	_sync_accessibility_to_children()
	_sync_overlay_setting_labels()
	_save_user_prefs()


func _toggle_reduce_camera_motion() -> void:
	juice.reduce_camera_motion = not juice.reduce_camera_motion
	_sync_accessibility_to_children()
	_sync_overlay_setting_labels()
	_save_user_prefs()


func _on_booster_revealed(_pack_index: int, finish_tier: int, global_center: Vector2) -> void:
	var high_tier := finish_tier >= 3
	var reveal_col := CardWidget.COL_GOLD_24K if high_tier else ShiftwardTheme.COL_TEAL
	var allow_flash := (juice != null and not juice.reduce_flashing and juice.try_consume_large_flash())
	if overlays != null:
		overlays.spawn_reveal_fx(global_center, reveal_col, high_tier, allow_flash)
	if juice != null and high_tier and not juice.reduce_camera_motion:
		juice.add_trauma(0.14)


func _on_bgm_volume_changed(val: float) -> void:
	AudioManager.set_bus_volume_slider("BGM_Bus", val)
	_sync_overlay_setting_labels()
	_save_user_prefs()


func _on_sfx_volume_changed(val: float) -> void:
	AudioManager.set_bus_volume_slider("SFX_Bus", val)
	_sync_overlay_setting_labels()
	_save_user_prefs()


func _toggle_mute() -> void:
	AudioManager.set_muted(not AudioManager.muted)
	_sync_overlay_setting_labels()
	_save_user_prefs()


func _sync_overlay_setting_labels() -> void:
	if _btn_xray_slices != null and board_diorama != null:
		var x_on := board_diorama.xray_slices_enabled
		_btn_xray_slices.text = Loc.t("top_xray_on") if x_on else Loc.t("top_xray")
		_set_btn_accent(_btn_xray_slices, COL_AMBER if x_on else ShiftwardTheme.COL_SLATE_BORDER)
	if _btn_slowmo_mode != null:
		match _slowmo_setting:
			0:
				_btn_slowmo_mode.text = Loc.t("top_slow")
				_set_btn_accent(_btn_slowmo_mode, COL_TEAL)
			1:
				_btn_slowmo_mode.text = Loc.t("top_slow_pause")
				_set_btn_accent(_btn_slowmo_mode, COL_AMBER)
			_:
				_btn_slowmo_mode.text = Loc.t("top_slow_off")
				_set_btn_accent(_btn_slowmo_mode, ShiftwardTheme.COL_SLATE_BORDER)
	_update_shake_hud_button()
	if _btn_mute != null:
		_btn_mute.text = Loc.t("top_sfx_off") if AudioManager.muted else Loc.t("top_sfx_on")
		_set_btn_accent(_btn_mute, ShiftwardTheme.COL_SLATE_BORDER if AudioManager.muted else COL_TEAL)
	if overlays == null:
		return
	var slow_val := "0.25x" if _slowmo_setting == 0 else (Loc.t("top_slow_pause") if _slowmo_setting == 1 else Loc.t("opt_off"))
	overlays.setting_slowmo_label = Loc.tf("btn_slowmo_fmt", [slow_val])
	overlays.setting_mute_label = Loc.tf("btn_sfx_fmt", [Loc.t("opt_off") if AudioManager.muted else Loc.t("opt_on")])
	overlays.setting_xray_label = Loc.t("btn_preview_xray_on") if (board_diorama != null and board_diorama.xray_slices_enabled) else Loc.t("btn_preview_xray")
	overlays.setting_bgm_slider = AudioManager.bgm_slider
	overlays.setting_sfx_slider = AudioManager.sfx_slider
	overlays.setting_shake_strength = juice.shake_strength if juice.shake_enabled else 0.0
	overlays.setting_reduce_flash = juice.reduce_flashing
	overlays.setting_reduce_motion = juice.reduce_camera_motion
	overlays.sync_pause_settings_controls()


func select_tower_for_ui(tid: int) -> void:
	_select_tower(tid)


func _select_tower(tid: int) -> void:
	var valid := (tid != -1 and sim != null and sim.towers.has(tid))
	var next_tid := tid if valid else -1
	var changed := (next_tid != _selected_tower_id)
	_selected_tower_id = next_tid
	if board_diorama != null:
		board_diorama.selected_tower_id = next_tid
	if changed and next_tid != -1:
		AudioManager.play_sfx("card_draw", "SFX_Tactile", -5.0, 1.35)
		_inspect_cell(int(sim.towers[next_tid]["cell_idx"]))
	_refresh_legend_action_pill()


func _refresh_legend_action_pill() -> void:
	if _legend_action_pill == null:
		return
	if _selected_tower_id == -1 or sim == null or not sim.towers.has(_selected_tower_id):
		_legend_action_pill.visible = false
		return
	var t: Dictionary = sim.towers[_selected_tower_id]
	var ldef: Dictionary = sim.legend_defs.get(String(t["def_id"]), {})
	var slot_s := Loc.t("slot_path") if String(ldef.get("deploy_slot", "HIGH")) == "PATH" else Loc.t("slot_high")
	_lbl_legend_pill_hdr.text = "%s · Lv.%d [%s]" % [String(t["name"]), int(t["level"]), slot_s]

	var mode := String(t.get("targeting_mode", "FIRST"))
	_btn_legend_targeting.text = Loc.tf("btn_targeting", [Loc.targeting_mode_label(mode)])

	var is_garrison := int(t.get("card_inst", {}).get("uid", -1)) < 0
	if is_garrison:
		_btn_legend_recall.disabled = true
		_btn_legend_recall.text = Loc.t("btn_recall_garrison")
		_btn_legend_recall.tooltip_text = Loc.t("tip_recall_garrison")
	elif sim.phase == SimEngine.Phase.WAVE_PREP:
		_btn_legend_recall.disabled = false
		_btn_legend_recall.tooltip_text = ""
		var refund_e := mini(1, maxi(0, int(t.get("deploy_cost", 1))))
		_btn_legend_recall.text = Loc.tf("btn_recall_prep", [refund_e])
	else:
		_btn_legend_recall.disabled = false
		_btn_legend_recall.tooltip_text = ""
		_btn_legend_recall.text = Loc.t("btn_recall_combat")

	_legend_action_pill.visible = true


func _on_legend_targeting_pressed() -> void:
	if _selected_tower_id == -1 or not sim.towers.has(_selected_tower_id):
		_select_tower(-1)
		return
	var t: Dictionary = sim.towers[_selected_tower_id]
	var t_name := String(t["name"])
	var c_idx := int(t["cell_idx"])
	var lift := String(t.get("deploy_slot", "HIGH")) != "PATH"
	var new_mode := sim.cycle_tower_targeting(_selected_tower_id)
	if new_mode == "":
		return
	AudioManager.play_sfx("card_draw", "SFX_Tactile", -4.0, 1.35)
	var msg := Loc.tf("toast_targeting_changed", [t_name, Loc.targeting_mode_label(new_mode)])
	var sp := world_to_screen(board_diorama.cell_center_iso(c_idx, lift))
	juice.spawn_popup(sp + Vector2(0, -40), msg, COL_TEAL, 0.95, 22.0, 0.9)
	_push_log("[color=#2EE6D6]%s[/color]" % msg)
	_consume_sim_events()


func _on_legend_recall_pressed() -> void:
	if _selected_tower_id == -1 or not sim.towers.has(_selected_tower_id):
		_select_tower(-1)
		return
	var t: Dictionary = sim.towers[_selected_tower_id]
	var t_name := String(t["name"])
	var c_idx := int(t["cell_idx"])
	var lift := String(t.get("deploy_slot", "HIGH")) != "PATH"
	var tag := String(t["tag"])
	var recall_outcome := sim.recall_legend(_selected_tower_id)
	if not bool(recall_outcome.get("ok", false)):
		if String(recall_outcome.get("reason", "")) == "GARRISON_LOCKED":
			AudioManager.play_sfx("slab_invalid_thud", "SFX_Tactile", 0.0)
			var gsp := world_to_screen(board_diorama.cell_center_iso(c_idx, lift))
			juice.spawn_popup(gsp + Vector2(0, -38), Loc.t("tip_recall_garrison"), COL_AMBER, 0.95, 22.0, 1.2)
		return
	_select_tower(-1)
	var sp := world_to_screen(board_diorama.cell_center_iso(c_idx, lift))
	juice.feedback(JuiceController.FeedbackTier.SMALL, sp, ShiftwardTheme.element_color(tag))
	AudioManager.play_sfx("card_draw", "SFX_Tactile", -1.5, 0.92)
	var e_ref := int(recall_outcome.get("energy_refund", 0))
	var g_ref := int(recall_outcome.get("gold_refund", 0))
	var refund_str := Loc.tf("toast_recalled_e", [e_ref]) if g_ref <= 0 else Loc.tf("toast_recalled_g", [g_ref])
	var dest_str := Loc.t("toast_recalled_hand") if bool(recall_outcome.get("returned_to_hand", false)) else Loc.t("toast_recalled_discard")
	var msg := Loc.tf("toast_recalled", [t_name, refund_str, dest_str])
	juice.spawn_popup(sp + Vector2(0, -34), msg, COL_AMBER, 1.05, 26.0, 1.1)
	_push_log("[color=#FF9E2C]%s[/color]" % msg)
	_consume_sim_events()


func _on_mulligan_pressed() -> void:
	if sim == null or sim.phase != SimEngine.Phase.WAVE_PREP:
		return
	var mulligan_outcome := sim.mulligan_prep_hand()
	if not bool(mulligan_outcome.get("ok", false)):
		return
	_cancel_card_selection()
	AudioManager.play_sfx("card_draw", "SFX_Tactile", -1.0, 1.08)
	var drawn := int(mulligan_outcome.get("drawn", 0))
	var msg := Loc.tf("toast_mulligan", [drawn])
	juice.spawn_popup(Vector2(210.0, get_viewport_rect().size.y - 210.0), msg, COL_TEAL, 1.05, 24.0, 1.1)
	_push_log("[color=#2EE6D6]%s[/color]" % msg)
	_consume_sim_events()


func _format_next_wave_preview() -> String:
	var pv := sim.get_next_wave_preview()
	if bool(pv.get("final_wave", false)):
		if _lbl_next_wave != null:
			_lbl_next_wave.add_theme_color_override("font_color", Color("#FCA5A5"))
		return Loc.t("next_wave_final")
	var has_boss := bool(pv.get("has_boss", false))
	if _lbl_next_wave != null:
		_lbl_next_wave.add_theme_color_override("font_color", Color("#FCA5A5") if has_boss else Color("#94E8DF"))
	var counts: Dictionary = pv.get("counts", {})
	var parts: Array[String] = []
	for eid_key in counts.keys():
		var eid := String(eid_key)
		var fallback := String(sim.enemy_defs.get(eid, {}).get("name", eid))
		parts.append("%d× %s" % [int(counts[eid_key]), Loc.enemy_short_name(eid, fallback)])
	var summary := ", ".join(parts)
	if has_boss:
		summary += Loc.t("boss_tag_suffix")
	return "%s · %s" % [Loc.tf("next_wave_hdr", [int(pv.get("wave", 0))]), summary]


func _on_undo_pressed() -> void:
	if sim.undo_prep_action():
		if _selected_tower_id != -1 and not sim.towers.has(_selected_tower_id):
			_select_tower(-1)
		else:
			_refresh_legend_action_pill()
		AudioManager.play_sfx("card_draw", "SFX_Tactile", -1.5, 0.85)
		_push_log(Loc.t("log_undid"))
		_rebuild_hand_widgets()


func _on_start_wave_pressed() -> void:
	if sim.start_wave_combat():
		AudioManager.play_sfx("wave_start_drum", "SFX_Tactile", 0.5)
		_cancel_card_selection()
		_consume_sim_events()
		_push_log(Loc.tf("log_wave_start", [sim.wave_index]))


func _on_draft_chosen(card_id: String) -> void:
	overlays.hide_overlay()
	_set_hud_modal_locked(false)
	sim.pick_draft_card(card_id)
	_consume_sim_events()
	_rebuild_hand_widgets()


func _on_booster_picked(pack_index: int) -> void:
	overlays.hide_overlay()
	_set_hud_modal_locked(false)
	sim.pick_booster_card(pack_index)
	_consume_sim_events()
	_rebuild_hand_widgets()


func _on_heirloom_engrave(legend_id: String) -> void:
	var engrave_outcome := sim.engrave_victory_heirloom(legend_id)
	if not engrave_outcome.is_empty():
		AudioManager.play_sfx("victory_chord", "SFX_Combo", 0.0, 1.12)
		_evaluate_live_milestones(true)
		overlays.show_end_screen(true, sim.telemetry, sim.victory_mvp_candidates, true)


func _open_binder_from_hud() -> void:
	if overlays.visible:
		return
	_was_paused_before_overlay = _paused
	_paused = true
	overlays.show_binder(binder, sim.legend_defs, sim.card_defs, OverlaysUI.ScreenId.NONE)
	_set_hud_modal_locked(true)


func _on_open_binder_from_overlay() -> void:
	overlays.show_binder(binder, sim.legend_defs, sim.card_defs)
	_set_hud_modal_locked(true)


func _open_field_guide_from_hud() -> void:
	if overlays.visible:
		return
	_was_paused_before_overlay = _paused
	_paused = true
	overlays.show_how_to_play(OverlaysUI.ScreenId.NONE)
	_set_hud_modal_locked(true)


func _on_toggle_language() -> void:
	Loc.toggle_language()


func _on_language_changed(_new_lang: String) -> void:
	if _loading_prefs or sim == null:
		return
	if _btn_lang != null:
		_btn_lang.text = "VI" if Loc.lang == "VI" else "EN"
	if _btn_skip_tut != null:
		_btn_skip_tut.text = Loc.t("btn_skip_hint")
	if _btn_binder_hud != null:
		_btn_binder_hud.text = Loc.t("btn_binder_short")
	if _btn_menu_hud != null:
		_btn_menu_hud.text = Loc.t("btn_menu")
	if _btn_field_guide != null:
		_btn_field_guide.text = Loc.t("btn_guide_short")
	if _lbl_log != null:
		_lbl_log.text = Loc.t("combat_log_hdr") + "\n" + "\n".join(_combat_log_lines)
	_set_default_inspector()
	_rebuild_hand_widgets()
	_refresh_legend_action_pill()
	_sync_overlay_setting_labels()
	_refresh_all_hud()
	_save_user_prefs()
	# Rebuild currently visible modal in the new language!
	match overlays.current_screen:
		OverlaysUI.ScreenId.TITLE, OverlaysUI.ScreenId.PAUSE, OverlaysUI.ScreenId.HOW_TO_PLAY, OverlaysUI.ScreenId.BINDER, OverlaysUI.ScreenId.INSPECTOR:
			overlays.refresh_locale()
		OverlaysUI.ScreenId.DRAFT:
			overlays.show_booster_offer(sim.wave_index, sim.current_booster_pack, sim.card_defs, sim.legend_defs)
		OverlaysUI.ScreenId.RELIC:
			overlays.show_relic_offer(sim.current_relic_offers, sim.relic_defs)
		OverlaysUI.ScreenId.END:
			overlays.show_end_screen(bool(sim.telemetry.get("victory", false)), sim.telemetry, sim.victory_mvp_candidates, sim.heirloom_engraved)


func _on_hazard_selected(lv: int) -> void:
	_selected_hazard_level = clampi(lv, 0, 3)
	if sim != null:
		sim.start_new_run(_run_seed, _selected_hazard_level)
		board_diorama.sim = sim
		_rebuild_hand_widgets()
		_refresh_all_hud()


func _on_continue_endless() -> void:
	var endless_outcome := sim.enter_endless_mode()
	if not bool(endless_outcome.get("ok", false)):
		return
	overlays.hide_overlay()
	_hud_root.visible = true
	_set_hud_modal_locked(false)
	_paused = false
	_end_screen_shown = false
	_push_log(Loc.tf("log_endless_start", [int(endless_outcome["wave"])]))
	AudioManager.play_sfx("wave_start_drum", "SFX_Tactile", 1.0, 1.15)
	_save_run_autosave()
	_consume_sim_events()
	_rebuild_hand_widgets()
	_refresh_all_hud()


func _on_relic_chosen(relic_id: String) -> void:
	overlays.hide_overlay()
	_set_hud_modal_locked(false)
	sim.pick_relic(relic_id)
	_consume_sim_events()
	_rebuild_hand_widgets()


func _on_play_again() -> void:
	_clear_run_autosave()
	_start_fresh_run(_run_seed + 137, false)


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
		# 9-State Complete Visual Tour including Live Highland Title, Bayer Overclock Explosion, & 2.15x Slice X-Ray!
		match _capture_stage:
			0:
				if _capture_timer >= 0.45:
					_save_viewport_png("shot_00_title_screen.png")
					enter_gameplay_from_title()
					_capture_stage = 1
					_capture_timer = 0.0
			1:
				if _capture_timer >= 0.40:
					_save_viewport_png("shot_01_prep_board.png")
					# Preview L03 QINGLING [HIGH] on (3,4) to complete VOLT+CRYO+CORRODE Triad!
					var uid_l03 := _find_hand_uid("L03")
					if uid_l03 == -1:
						uid_l03 = _find_hand_uid("L06")
					_dragging_card_uid = uid_l03
					_selected_card_uid = uid_l03
					var cp := world_to_screen(board_diorama.cell_center_iso(Board6x6.to_idx(3, 4), true))
					_synthetic_mouse_pos = cp
					_handle_board_hover(cp)
					_capture_stage = 2
					_capture_timer = 0.0
			2:
				if _capture_timer >= 0.35:
					_save_viewport_png("shot_02_build_preview.png")
					var uid_l03 := _find_hand_uid("L03")
					if uid_l03 == -1:
						uid_l03 = _find_hand_uid("L06")
					sim.play_card_build_or_cast(uid_l03, Board6x6.to_idx(3, 4))
					# Also deploy L01 KAZURA [PATH] Vanguard on (2,3) to showcase Vanguard Blocking!
					var uid_l01 := _find_hand_uid("L01")
					if uid_l01 != -1:
						sim.play_card_build_or_cast(uid_l01, Board6x6.to_idx(2, 3))
					_consume_sim_events()
					_cancel_card_selection()
					sim.start_wave_combat()
					_consume_sim_events()
					juice.manual_clock = true
					for _t in range(156):
						sim.step(SimEngine.FIXED_DT)
						_consume_sim_events()
						juice.update_juice(SimEngine.FIXED_DT)
						board_diorama.tick_visuals(SimEngine.FIXED_DT)
					juice.manual_clock = false
					var uid_s := _find_row_shift_uid()
					_dragging_card_uid = uid_s
					_selected_card_uid = uid_s
					var hp := world_to_screen(board_diorama.get_rail_handle_pos(4, -1))
					_synthetic_mouse_pos = hp
					_handle_board_hover(hp)
					_capture_stage = 3
					_capture_timer = 0.0
			3:
				if _capture_timer >= 0.45:
					_save_viewport_png("shot_03_shift_overclock_preview.png")
					if cutin_banner != null:
						cutin_banner.manual_clock = true
					var uid_s := _find_row_shift_uid()
					sim.play_card_shift(uid_s, SlabShiftEngine.ShiftKind.ROW_SLIDE, 4, -1)
					_cancel_card_selection()
					_consume_sim_events()
					for _t in range(4):
						sim.step(SimEngine.FIXED_DT)
						_consume_sim_events()
					if cutin_banner != null:
						cutin_banner.update_cutin(0.18)
					_capture_stage = 4
					_capture_timer = 0.0
			4:
				if _capture_timer >= 0.0:
					# Captures the live 0.45s Overclock cut-in banner at peak sweep regardless of Engine.time_scale
					_save_viewport_png("shot_04_overclock_cutin.png")
					if cutin_banner != null:
						cutin_banner.manual_clock = false
						cutin_banner.reset_cutin()
					juice.cancel_hit_stop()
					# Ensure live combat continues smoothly with Boss + Golem + Crawlers for X-Ray & Boss shots!
					overlays.hide_overlay()
					_set_hud_modal_locked(false)
					sim.phase = SimEngine.Phase.WAVE_COMBAT
					sim.wave_index = 5 # Scale Anchor Brute authentically to Wave 5 so Boss survives for Eclipse showcase!
					sim._spawn_enemy("anchor_brute")
					sim._spawn_enemy("golem")
					sim._spawn_enemy("aegis_weaver")
					var aw_e: Dictionary = sim.enemies.back()
					aw_e["fx"] = 1.6
					aw_e["fy"] = 3.5
					sim._spawn_enemy("rift_stalker")
					var rs_e: Dictionary = sim.enemies.back()
					rs_e["fx"] = 2.4
					rs_e["fy"] = 4.6
					sim._refresh_enemy_auras()
					sim._spawn_enemy("crawler")
					juice.manual_clock = true
					for _t in range(95):
						sim.step(SimEngine.FIXED_DT)
						_consume_sim_events()
						juice.update_juice(SimEngine.FIXED_DT)
						board_diorama.tick_visuals(SimEngine.FIXED_DT)
					juice.manual_clock = false
					overlays.hide_overlay()
					_set_hud_modal_locked(false)
					board_diorama.xray_slices_enabled = true
					_sync_overlay_setting_labels()
					_capture_stage = 5
					_capture_timer = 0.0
			5:
				if _capture_timer >= 0.48:
					_save_viewport_png("shot_05_slice_xray_215x.png")
					board_diorama.xray_slices_enabled = false
					_sync_overlay_setting_labels()
					_capture_stage = 6
					_capture_timer = 0.0
			6:
				if _capture_timer >= 0.45:
					_save_viewport_png("shot_06_boss_combat.png")
					var demo_pack: Array[Dictionary] = [
						{ "id": "L01", "finish_tier": 1, "seal_id": "BULWARK", "serial_tag": "001/006", "bonus_atk": 16, "bonus_def": 20, "awaken_lv": 1, "battle_mark": "" },
						{ "id": "L04", "finish_tier": 3, "seal_id": "RESONANT", "serial_tag": "004/006", "bonus_atk": 24, "bonus_def": 18, "awaken_lv": 1, "battle_mark": "" },
						{ "id": "L05", "finish_tier": 4, "seal_id": "SWIFT", "serial_tag": "005/006 *24K", "bonus_atk": 28, "bonus_def": 24, "awaken_lv": 1, "battle_mark": "WIN#01 · 16.8k DMG", "is_heirloom": true },
					]
					overlays.show_booster_offer(1, demo_pack, sim.card_defs, sim.legend_defs)
					# Reveal all 3 packs via RevealAllButton so screenshot showcases Holo flip-reveal!
					var rev_btn := overlays.find_child("RevealAllButton", true, false) as Button
					if rev_btn != null:
						rev_btn.pressed.emit()
					_set_hud_modal_locked(true)
					_capture_stage = 7
					_capture_timer = 0.0
			7:
				if _capture_timer >= 0.35:
					_save_viewport_png("shot_07_booster_pack.png")
					overlays.show_binder(binder, sim.legend_defs, sim.card_defs, OverlaysUI.ScreenId.TITLE)
					_capture_stage = 8
					_capture_timer = 0.0
			8:
				if _capture_timer >= 0.35:
					_save_viewport_png("shot_08_binder_grid.png")
					overlays.show_collector_inspector("L02", binder, sim.legend_defs, sim.card_defs)
					_capture_stage = 9
					_capture_timer = 0.0
			9:
				if _capture_timer >= 0.42:
					_save_viewport_png("shot_09_binder_inspector_360.png")
					sim.telemetry["victory"] = true
					sim.telemetry["wave_reached"] = 5
					sim.telemetry["core_hp_end"] = 12
					sim.telemetry["kills_total"] = 78
					sim._build_victory_mvp_candidates()
					overlays.show_end_screen(true, sim.telemetry, sim.victory_mvp_candidates, false)
					_capture_stage = 10
					_capture_timer = 0.0
			10:
				if _capture_timer >= 0.38:
					_save_viewport_png("shot_10_victory_heirloom.png")
					get_tree().quit(0)

	elif _capture_mode == "video":
		var frames_dir := _capture_out_dir.path_join("frames")
		DirAccess.make_dir_recursive_absolute(frames_dir)
		var f := _capture_frame_idx
		if f == 0:
			var uid_l06 := _find_hand_uid("L06")
			if uid_l06 != -1:
				sim.play_card_build_or_cast(uid_l06, Board6x6.to_idx(3, 4))
				_consume_sim_events()
			sim.start_wave_combat()
			_consume_sim_events()
			for _t in range(110):
				sim.step(SimEngine.FIXED_DT)
				_consume_sim_events()
		elif f == 34:
			var uid_s := _find_row_shift_uid()
			_dragging_card_uid = uid_s
			_selected_card_uid = uid_s
			var hp := world_to_screen(board_diorama.get_rail_handle_pos(4, -1))
			_synthetic_mouse_pos = hp
			_handle_board_hover(hp)
		elif f == 76:
			var uid_s := _find_row_shift_uid()
			sim.play_card_shift(uid_s, SlabShiftEngine.ShiftKind.ROW_SLIDE, 4, -1)
			_cancel_card_selection()
			_consume_sim_events()
		elif f == 145:
			sim._spawn_enemy("anchor_brute")
			board_diorama.xray_slices_enabled = true
			_sync_overlay_setting_labels()
		elif f == 210:
			board_diorama.xray_slices_enabled = false
			_sync_overlay_setting_labels()

		var slow := 0.25 if (f >= 34 and f < 82) else 1.0
		sim.step((1.0 / 24.0) * slow)
		_consume_sim_events()
		board_diorama.tick_visuals(1.0 / 24.0)
		juice.update_juice(1.0 / 24.0)
		if cutin_banner != null:
			cutin_banner.update_cutin(1.0 / 24.0)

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
