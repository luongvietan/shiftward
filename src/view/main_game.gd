extends Control
## Main Game Scene Controller for SHIFTWARD (Pure-2D Voxel Sprite-Stacking Edition).
## Architecture:
## - Pure-2D logical pixel canvas SubViewport (4x exact integer nearest-neighbor upscale in gameplay; wide 426x240 Title showcase)
## - Living Highland Wildflower Meadow + 5-Layer Pebbled Mountain Stream + Unified Vector Wind Field
## - Articulated Voxel Slice Stacks with dynamic 3D normals, quadratic wind bend & 2.15x X-Ray Slices (V)
## - Native-resolution HUD CanvasLayer + ScreenTacticalOverlay (Bezier targeting arrow & callout pills)
## - Screen Stack (Live Diorama Title -> Gameplay -> Pause / How-To-Play / Draft / Relic / Victory)

const VignetteShader = preload("res://src/shaders/tactical_vignette.gdshader")
const Hd2dPostShader = preload("res://src/shaders/hd2d_diorama_post.gdshader")
const PREWARM_SHADER_PATHS: Array[String] = [
	"res://src/shaders/relight_holo_card.gdshader",
	"res://src/shaders/card_frame_foil.gdshader",
	"res://src/shaders/tactical_vignette.gdshader",
	"res://src/shaders/highland_meadow.gdshader",
	"res://src/shaders/voxel_slice_lit.gdshader",
	"res://src/shaders/hd2d_diorama_post.gdshader",
	"res://src/shaders/hd2d_sprite_lit.gdshader",
	"res://src/shaders/astral_swirl.gdshader",
]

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
var _world_post_mat: ShaderMaterial
var _world_logical_size: Vector2 = Vector2(BoardDiorama.WORLD_W, BoardDiorama.WORLD_H)
var _world_render_scale: float = 2.0
var board_diorama: BoardDiorama
var _screen_overlay: _ScreenTacticalOverlay
var juice: JuiceController
var cutin_banner: OverclockCutIn
var overlays: OverlaysUI
var _hud_root: Control
var _telemetry_toast_layer: CanvasLayer
var _toast_root: Control
var _milestone_toast_panel: PanelContainer
var _milestone_toast_pip: ColorRect
var _milestone_toast_lbl: Label
var _vignette_rect: ColorRect
var _vignette_mat: ShaderMaterial
var _shader_prewarm_root: Control = null
var _shader_prewarm_frames_left: int = 0
var _shader_prewarm_done: bool = false

# Telemetry Toast Queue & Cut-In Defer State (CanvasLayer 12)
const CUTIN_TOAST_DEFER_SEC: float = 0.15
const MILESTONE_TOAST_DURATION: float = 2.6
const SYSTEM_TOAST_DURATION: float = 1.9
const MAX_TOAST_QUEUE: int = 8
var _toast_queue: Array[Dictionary] = []
var _active_toast: Dictionary = {}
var _toast_age: float = 0.0
var _cutin_cooldown_timer: float = 0.0
var _last_oc_badge_rects: Array[Rect2] = []

# HUD Controls
var _top_bar: PanelContainer
var _bottom_dock: PanelContainer
var _lbl_hp: Label
var _lbl_gold: Label
var _lbl_wave: Label
var _lbl_hazard_badge: Label
var _lbl_status_pill: Label
var _btn_lang: Button
var _btn_binder_hud: Button
var _btn_xray_slices: Button
var _btn_speed_1: Button
var _btn_speed_2: Button
var _btn_speed_3: Button
var _btn_pause: Button
var _btn_skip_tut: Button
var _btn_menu_hud: Button

var _boss_bar_panel: PanelContainer
var _boss_bar_lbl: Label
var _boss_bar_pb: ProgressBar

var _left_hud_cluster: VBoxContainer
var _wave_chip_panel: PanelContainer
var _wave_chip_btn: Button
var _wave_chip_title_lbl: Label
var _wave_chip_sub_lbl: Label
var _wave_chip_chevron: _ChevronIcon
var _wave_roster_popover: PanelContainer
var _wave_roster_pinned: bool = false
var _wave_chip_hovered: bool = false
var _lbl_wave_title: Label
var _lbl_wave_roster: RichTextLabel
var _lbl_next_wave: Label
var _synergy_panel: PanelContainer
var _lbl_triad_prefix: Label
var _triad_pips_row: HBoxContainer
var _triad_ready_badge: PanelContainer
var _triad_ready_star: _TriadStarIcon
var _lbl_triad_status: Label
var _relic_icons_row: GridContainer
var _lbl_relic_empty: Label
var _btn_field_guide: Button

var _inspector_popover: PanelContainer
var _lbl_inspector: RichTextLabel
var _inspector_kind: String = ""
var _bark_toast_panel: PanelContainer
var _bark_accent_bar: ColorRect
var _bark_name_lbl: Label
var _bark_quote_lbl: Label
var _bark_style_legend: StyleBox
var _bark_style_boss: StyleBox
var _bark_seen_deploys: Dictionary = {}
var _bark_cooldown_timer: float = 0.0
var _bark_active: Dictionary = {}
var _bark_age: float = 0.0
var _shot6_bark_armed: bool = false
const BARK_DURATION: float = 2.8
const BARK_DEPLOY_COOLDOWN: float = 4.0
const BARK_TOAST_WIDTH: float = 284.0
const BARK_TOAST_MIN_H: float = 66.0
const BARK_TOAST_PAD_H: float = 12.0
const BARK_TOAST_PAD_V: float = 10.0
var _combat_log_drawer: VBoxContainer
var _cam_control_pill: PanelContainer
var _btn_cam_zoom_out: Button
var _btn_cam_zoom_reset: Button
var _btn_cam_zoom_in: Button
var _btn_cam_pitch: Button
var _btn_gfx_quality: Button
var _graphics_quality: int = 2 # 0=Low, 1=Medium, 2=High
var _log_expanded_panel: PanelContainer
var _log_expanded_hdr_lbl: Label
var _log_ticker_panel: PanelContainer
var _log_ticker_btn: Button
var _log_ticker_lbl: Label
var _log_ticker_chevron: _ChevronIcon
var _log_bbcode_re: RegEx = null
var _log_expanded: bool = false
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
var _hand_card_tray: _HandCardTray
var _hand_layer: Control
var _card_widgets: Array[CardWidget] = []
var _hand_layout_snapped: bool = false
# Centralized Balatro-Inspired Spring Hand & Drag Inertia Constants
const HAND_SPRING_STIFFNESS: float = 340.0
const HAND_SPRING_DAMPING: float = 24.5
const HAND_FAN_ANGLE_MAX_DEG: float = 3.2
const HAND_FAN_ARC_PX: float = 6.5
const DRAG_TILT_VEL_GAIN: float = 0.011
const DRAG_TILT_MAX_DEG: float = 13.5
var _hand_pos_vel: Dictionary = {} # card_uid -> Vector2
var _hand_rot_vel: Dictionary = {} # card_uid -> float
var _hand_sc_vel: Dictionary = {}  # card_uid -> float
var _known_hand_uids: Dictionary = {} # card_uid -> true
var _drag_prev_mouse: Vector2 = Vector2.ZERO
var _drag_vel_smooth: Vector2 = Vector2.ZERO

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
var _combat_log_lines: Array[Dictionary] = []
var _run_seed: int = 20261218
var _selected_hazard_level: int = 0
var _end_screen_shown: bool = false
var _wave_total_enemies: int = 10
var _title_wind_timer: float = 0.0

# Camera Smoothing & HUD Dirty-Check Caches
const PREFS_SAVE_DEBOUNCE_USEC: int = 250_000
const GAMEPLAY_BASE_ZOOM: float = 1.0
const CAM_ZOOM_MIN: float = 0.85
const CAM_ZOOM_MAX: float = 1.35
var _prefs_save_pending: bool = false
var _prefs_save_due_usec: int = 0
var _cam_zoom: float = 1.0
var _camera_zoom: float = 1.0
var _camera_zoom_target: float = 1.0
var _parallax_cur: Vector2 = Vector2.ZERO
var _parallax_target: Vector2 = Vector2.ZERO
var _cam_pan: Vector2 = Vector2.ZERO
var _view_origin: Vector2 = Vector2.ZERO
var _last_framing_sig: String = ""
var _last_proc_tick_usec: int = 0
var _hud_wave_sig: String = ""
var _hud_synergy_sig: String = ""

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


class _TriadStarIcon extends Control:
	var star_color: Color = Color("#FFE28A")
	var glow_color: Color = Color("#FF9E2C")

	func _init() -> void:
		custom_minimum_size = Vector2(11, 11)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		focus_mode = Control.FOCUS_NONE

	func _draw() -> void:
		var c := size * 0.5
		var outer_r := 5.1
		var inner_r := 2.2
		var glow_pts := PackedVector2Array()
		var pts := PackedVector2Array()
		for i in range(10):
			var ang := -PI * 0.5 + float(i) * PI * 0.2
			var r := (outer_r + 1.0) if (i % 2 == 0) else (inner_r + 0.6)
			glow_pts.append(c + Vector2(cos(ang) * r, sin(ang) * r))
			var r2 := outer_r if (i % 2 == 0) else inner_r
			pts.append(c + Vector2(cos(ang) * r2, sin(ang) * r2))
		draw_colored_polygon(glow_pts, Color(glow_color.r, glow_color.g, glow_color.b, 0.36))
		draw_colored_polygon(pts, star_color)
		draw_rect(Rect2(c.x - 1.0, c.y - 1.0, 2.0, 2.0), Color("#FFF8DC"))


class _HandCardTray extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		focus_mode = Control.FOCUS_NONE

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w <= 24.0 or h <= 24.0:
			return
		# Sleek Triangle-Strategy-inspired low recessed obsidian card rail (lets upper card silhouettes float into the diorama!)
		var ch := 12.0
		var pad_x := 8.0
		var top_y := maxf(26.0, h * 0.24)
		var bot_y := h + 4.0
		var poly := PackedVector2Array([
			Vector2(pad_x + ch, top_y),
			Vector2(w - pad_x - ch, top_y),
			Vector2(w - pad_x, top_y + ch),
			Vector2(w - pad_x, bot_y),
			Vector2(pad_x, bot_y),
			Vector2(pad_x, top_y + ch),
		])
		draw_colored_polygon(poly, Color(0.032, 0.042, 0.072, 0.56))
		# Soft inner top shadow recess
		draw_colored_polygon(PackedVector2Array([
			Vector2(pad_x + ch, top_y),
			Vector2(w - pad_x - ch, top_y),
			Vector2(w - pad_x - ch - 4.0, top_y + 9.0),
			Vector2(pad_x + ch + 4.0, top_y + 9.0),
		]), Color(0.012, 0.016, 0.032, 0.48))
		# Hairline antique-brass Gothic rail lip + champagne specular center glint
		var rim_pts := PackedVector2Array([
			Vector2(pad_x, bot_y),
			Vector2(pad_x, top_y + ch),
			Vector2(pad_x + ch, top_y),
			Vector2(w - pad_x - ch, top_y),
			Vector2(w - pad_x, top_y + ch),
			Vector2(w - pad_x, bot_y),
		])
		draw_polyline(rim_pts, Color(0.62, 0.48, 0.22, 0.72), 1.2)
		draw_line(Vector2(pad_x + 36.0, top_y + 1.5), Vector2(w - pad_x - 36.0, top_y + 1.5), Color(0.91, 0.79, 0.48, 0.34), 1.0)
		# Tiny Gothic diamond center medallion on the card rail
		var mid_x := w * 0.5
		draw_colored_polygon(PackedVector2Array([
			Vector2(mid_x, top_y - 3.0),
			Vector2(mid_x + 4.0, top_y + 0.5),
			Vector2(mid_x, top_y + 4.0),
			Vector2(mid_x - 4.0, top_y + 0.5),
		]), Color(0.78, 0.61, 0.24, 0.85))


class _DockFadeBackdrop extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		focus_mode = Control.FOCUS_NONE

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w <= 8.0 or h <= 8.0:
			return
		# Multi-band bottom-up obsidian gradient replacing the opaque SaaS black wall!
		var stops := [
			{ "y0": 0.00, "y1": 0.28, "a": 0.08 },
			{ "y0": 0.28, "y1": 0.54, "a": 0.30 },
			{ "y0": 0.54, "y1": 0.78, "a": 0.56 },
			{ "y0": 0.78, "y1": 1.00, "a": 0.78 },
		]
		for st in stops:
			var y0 := h * float(st["y0"])
			var y1 := h * float(st["y1"])
			draw_rect(Rect2(0.0, y0, w, y1 - y0 + 0.5), Color(0.025, 0.032, 0.058, float(st["a"])))
		# Subtle recessed antique-bronze corner hairline framing left & right flanks only
		var flank_w := minf(226.0, w * 0.19)
		var y_line := h * 0.30
		draw_line(Vector2(10.0, y_line), Vector2(flank_w, y_line), Color(0.62, 0.48, 0.22, 0.34), 1.0)
		draw_line(Vector2(w - flank_w, y_line), Vector2(w - 10.0, y_line), Color(0.62, 0.48, 0.22, 0.34), 1.0)


class _ChevronIcon extends Control:
	# 0 = right, 1 = down, 2 = up
	var direction: int = 0:
		set(v):
			if direction != v:
				direction = v
				queue_redraw()
	var color: Color = ShiftwardTheme.COL_GOLD_BRIGHT

	func _init() -> void:
		custom_minimum_size = Vector2(10, 10)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		focus_mode = Control.FOCUS_NONE

	func _draw() -> void:
		var c := size * 0.5
		var pts := PackedVector2Array()
		if direction == 1:
			pts = PackedVector2Array([c + Vector2(-4.0, -2.5), c + Vector2(4.0, -2.5), c + Vector2(0.0, 3.0)])
		elif direction == 2:
			pts = PackedVector2Array([c + Vector2(-4.0, 2.5), c + Vector2(4.0, 2.5), c + Vector2(0.0, -3.0)])
		else:
			pts = PackedVector2Array([c + Vector2(-2.5, -4.0), c + Vector2(3.0, 0.0), c + Vector2(-2.5, 4.0)])
		draw_colored_polygon(pts, color)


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

		# 1. Crisp Native-Res SPAWN & CORE Badges (tucked cleanly outside unit head-space — zero Morrigan/Boss occlusion!)
		if not hide_for_title:
			var loc_o := get_node_or_null("/root/Loc") if is_inside_tree() else null
			var sp_lbl := String(loc_o.t("lbl_spawn")) if loc_o != null else "SPAWN"
			var core_lbl := String(loc_o.tf("lbl_core_fmt", [sim_ref.core_hp, sim_ref.max_core_hp])) if loc_o != null else ("CORE %d/%d" % [sim_ref.core_hp, sim_ref.max_core_hp])
			var sp_center: Vector2 = owner_ctrl.get_spawn_plaque_center()
			_draw_pill(sp_center, sp_lbl, Color(0.11, 0.04, 0.07, 0.88), Color("#F2A8B4"), 9, Color("#A83248"))

			var core_center: Vector2 = owner_ctrl.get_core_plaque_center()
			var hp_ratio := float(sim_ref.core_hp) / maxf(1.0, float(sim_ref.max_core_hp))
			var glow_col := COL_AMBER.lerp(COL_DANGER, 1.0 - hp_ratio)
			_draw_pill(core_center, core_lbl, Color(0.05, 0.07, 0.11, 0.88), COL_OC_GOLD, 10, glow_col)

			# Clustered, exclusion-clamped Overclock micro-badges (clear BossBar +12px & SPAWN -6px)
			var oc_badges: Array[Dictionary] = owner_ctrl.compute_overclock_badge_layout(sim_ref, dio, _font)
			owner_ctrl._last_oc_badge_rects.clear()
			for binfo in oc_badges:
				owner_ctrl._last_oc_badge_rects.append(binfo["rect"] as Rect2)
				_draw_pill(binfo["center"] as Vector2, String(binfo["text"]), Color(0.14, 0.09, 0.02, 0.90), COL_OC_GOLD, 9, COL_AMBER)
		else:
			owner_ctrl._last_oc_badge_rects.clear()

		# 2. Clean Tactical Blueprint & Elevation Contour Mode Banner (V key — replaces legacy Lego voxel X-Ray!)
		var cx := get_viewport_rect().size.x * 0.5
		var vp_h := get_viewport_rect().size.y
		if dio.xray_slices_enabled and not hide_for_title:
			var loc_x := get_node_or_null("/root/Loc") if is_inside_tree() else null
			var is_vi_x := (loc_x != null and String(loc_x.lang) == "VI")
			var xtxt := "BẢN ĐỒ CHIẾN THUẬT & ĐỘ CAO (X-RAY)  [NHẤN V ĐỂ TẮT]" if is_vi_x else "TACTICAL BLUEPRINT & ELEVATION VIEW  [PRESS V TO EXIT]"
			_draw_pill(Vector2(cx, vp_h - 190.0), xtxt, Color(0.05, 0.09, 0.14, 0.94), Color("#B8EDE4"), 11, ShiftwardTheme.COL_BRASS)

		if hide_for_title:
			return

		# 2b. Animated Pulsing Antique-Gold Tutorial Pointer Chevron above glowing target slab!
		if owner_ctrl._tut_step == 0 and dio.tutorial_highlight_cell != -1:
			var t_cp: Vector2 = owner_ctrl.world_to_screen(dio.cell_center_iso(dio.tutorial_highlight_cell, true))
			var calm_chev := dio.reduce_flashing or dio.reduce_camera_motion
			var bob := 0.0 if calm_chev else sin(float(Time.get_ticks_msec()) * 0.0052) * 5.0
			var tip := t_cp + Vector2(0.0, -28.0 + bob)
			# Dark obsidian backing chevron for crisp contrast against meadow/stone
			draw_colored_polygon(PackedVector2Array([
				tip + Vector2(0.0, 2.5),
				tip + Vector2(-13.5, -11.5),
				tip + Vector2(-7.0, -11.5),
				tip + Vector2(0.0, -4.5),
				tip + Vector2(7.0, -11.5),
				tip + Vector2(13.5, -11.5),
			]), Color(0.03, 0.04, 0.07, 0.90))
			# Satin antique-gold outer chevron
			draw_colored_polygon(PackedVector2Array([
				tip,
				tip + Vector2(-11.0, -10.5),
				tip + Vector2(-6.5, -10.5),
				tip + Vector2(0.0, -4.0),
				tip + Vector2(6.5, -10.5),
				tip + Vector2(11.0, -10.5),
			]), ShiftwardTheme.COL_BRASS)
			# Bright 24K center crest highlight
			draw_colored_polygon(PackedVector2Array([
				tip + Vector2(0.0, -1.8),
				tip + Vector2(-8.0, -9.8),
				tip + Vector2(-5.4, -9.8),
				tip + Vector2(0.0, -4.4),
				tip + Vector2(5.4, -9.8),
				tip + Vector2(8.0, -9.8),
			]), Color("#FFE28A"))
			# Subtle floating gold crown diamond above chevron
			var dc := tip + Vector2(0.0, -16.0)
			draw_colored_polygon(PackedVector2Array([
				dc + Vector2(0.0, -4.2),
				dc + Vector2(3.6, 0.0),
				dc + Vector2(0.0, 4.2),
				dc + Vector2(-3.6, 0.0),
			]), Color("#FFE28A", 0.92))

		var loc_p := get_node_or_null("/root/Loc") if is_inside_tree() else null
		var banner_pos: Dictionary = owner_ctrl.get_top_banner_positions()
		var slam_y: float = float(banner_pos["slam_y"])
		var banner_y: float = float(banner_pos["banner_y"])

		# 3. Boss Row Slam Warning Pill (strictly below Channel A Boss bar & Channel B Toast)
		for e in sim_ref.enemies:
			if bool(e["alive"]) and bool(e["is_boss"]) and float(e["slam_telegraph"]) > 0.0:
				var slam_txt := String(loc_p.tf("boss_slam_pill", [int(e["slam_target_row"]), float(e["slam_telegraph"])])) if loc_p != null else ("ANCHOR BRUTE SLAMMING ROW %d (%.1fs)!" % [int(e["slam_target_row"]), float(e["slam_telegraph"])])
				_draw_pill(Vector2(cx, slam_y), slam_txt, COL_DANGER, Color.WHITE, 13, COL_OC_GOLD)
				break

		# 4. Shift & Build Preview Callout Pills (staggered below Slam warning pill + Into-the-Breach path delta!)
		if dio.active_card_is_shift_mode and not dio.shift_preview.is_empty():
			var valid := bool(dio.shift_preview.get("valid", false))
			if valid:
				var gpath_p: PackedInt32Array = dio.shift_preview.get("path", PackedInt32Array())
				var path_delta := gpath_p.size() - sim_ref.current_path.size()
				var delta_tag := ""
				if gpath_p.size() >= 2 and path_delta != 0:
					var is_vi := (loc_p != null and String(loc_p.lang) == "VI")
					if path_delta > 0:
						delta_tag = (" | +%d ô" % path_delta) if is_vi else (" | +%d steps" % path_delta)
					else:
						delta_tag = (" | %d ô GẦN LÕI!" % path_delta) if is_vi else (" | %d CORE RISK!" % path_delta)
				if bool(dio.shift_preview.get("will_overclock", false)):
					var oc_txt := String(loc_p.tf("call_overclock_ready", [float(dio.shift_preview.get("overclock_mult", 3.0))])) if loc_p != null else ("OVERCLOCK ×%.1f READY!" % float(dio.shift_preview.get("overclock_mult", 3.0)))
					_draw_pill(Vector2(cx, banner_y), oc_txt + delta_tag, Color(0.14, 0.09, 0.03, 0.95), Color("#FFF0BC"), 13, ShiftwardTheme.COL_GOLD_BRIGHT)
				else:
					var extra_e := int(dio.shift_preview.get("extra_energy", 0))
					var msg := (String(loc_p.t("call_shift_ready_heat")) if extra_e > 0 else String(loc_p.t("call_shift_ready_free"))) if loc_p != null else ("SHIFT READY (+1E HEATED)" if extra_e > 0 else "SHIFT READY (0E FREE)")
					var risk_bg := Color(0.24, 0.08, 0.09, 0.95) if path_delta < 0 else Color(0.05, 0.10, 0.14, 0.95)
					var risk_txt := Color("#FFB4A8") if path_delta < 0 else Color("#A8F2E8")
					var risk_bdr := COL_DANGER if path_delta < 0 else ShiftwardTheme.COL_BRASS
					_draw_pill(Vector2(cx, banner_y), msg + delta_tag, risk_bg, risk_txt, 12, risk_bdr)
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
				_draw_pill(cp + Vector2(0.0, -76.0), lbl, Color(0.14, 0.09, 0.03, 0.95), Color("#FFF0BC"), 12, ShiftwardTheme.COL_GOLD_BRIGHT)
			elif dio.build_preview_reason != "":
				var b_reason := String(loc_p.reason_text(dio.build_preview_reason)) if loc_p != null else dio.build_preview_reason.replace("_", " ")
				_draw_pill(cp + Vector2(0.0, -76.0), "× " + b_reason, COL_DANGER, Color.WHITE, 11, COL_OC_GOLD)

		# 5. Refined Vespera Gothic-Gold / Muted-Aqua Tapered Targeting Arc (replaces harsh thick neon hose!)
		if dio.active_card_dragging:
			var start_p: Vector2 = owner_ctrl._active_card_origin_screen
			var end_p: Vector2 = owner_ctrl._active_pointer_screen
			var locked_target := false
			if dio.hover_rail_row != -1:
				end_p = owner_ctrl.world_to_screen(dio.get_rail_handle_pos(dio.hover_rail_row, dio.hover_rail_dir))
				locked_target = true
			elif dio.hover_pivot.x != -1:
				end_p = owner_ctrl.world_to_screen(dio.get_pivot_handle_pos(dio.hover_pivot.x, dio.hover_pivot.y))
				locked_target = true
			elif dio.hover_cell != -1:
				end_p = owner_ctrl.world_to_screen(dio.cell_center_iso(dio.hover_cell, true))
				locked_target = dio.build_preview_ok

			var shift_valid := bool(dio.shift_preview.get("valid", false))
			var shift_oc := shift_valid and bool(dio.shift_preview.get("will_overclock", false))
			var arrow_col := (Color("#C77DFF").lerp(COL_OC_GOLD, 0.45) if shift_oc else (Color("#5EDAD2") if shift_valid else COL_DANGER)) if dio.active_card_is_shift_mode else (ShiftwardTheme.COL_GOLD_BRIGHT if dio.build_preview_ok or dio.hover_cell == -1 else COL_DANGER)
			var mid_p := (start_p + end_p) * 0.5 + Vector2(0.0, -minf(96.0, start_p.distance_to(end_p) * 0.28))
			var steps := 18
			var prev := start_p
			for i in range(1, steps + 1):
				var t := float(i) / float(steps)
				var u := 1.0 - t
				var pt := u * u * start_p + 2.0 * u * t * mid_p + t * t * end_p
				var w := lerpf(1.6, 3.4, t)
				if i % 2 == 1 or i == steps:
					draw_line(prev, pt, Color(0.03, 0.04, 0.08, 0.65), w + 2.8, true)
					draw_line(prev, pt, Color(arrow_col.r, arrow_col.g, arrow_col.b, 0.86), w, true)
				prev = pt
			# Crisp sculpted gothic arrowhead & subtle diamond snap reticle on locked targets
			var tan_dir := (end_p - mid_p).normalized()
			var perp := Vector2(-tan_dir.y, tan_dir.x)
			if locked_target:
				var r_snap := 11.0
				draw_polyline(PackedVector2Array([
					end_p + Vector2(0.0, -r_snap),
					end_p + Vector2(r_snap, 0.0),
					end_p + Vector2(0.0, r_snap),
					end_p + Vector2(-r_snap, 0.0),
					end_p + Vector2(0.0, -r_snap),
				]), Color(arrow_col.r, arrow_col.g, arrow_col.b, 0.62), 1.6, true)
			draw_colored_polygon(PackedVector2Array([
				end_p + tan_dir * 4.0,
				end_p - tan_dir * 13.0 + perp * 7.5,
				end_p - tan_dir * 9.5,
				end_p - tan_dir * 13.0 - perp * 7.5,
			]), Color(0.03, 0.04, 0.08, 0.85))
			draw_colored_polygon(PackedVector2Array([
				end_p + tan_dir * 2.5,
				end_p - tan_dir * 11.0 + perp * 5.8,
				end_p - tan_dir * 8.0,
				end_p - tan_dir * 11.0 - perp * 5.8,
			]), arrow_col.lerp(COL_OC_GOLD, 0.35))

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
	_start_shader_prewarm()
	if juice != null:
		juice.shake_strength = SettingsStore.DEFAULT_SHAKE_STRENGTH
	if Loc != null:
		Loc.language_changed.connect(_on_language_changed)
	if DisplayServer.get_name() != "headless" and _capture_mode == "":
		_load_user_prefs()
	_start_fresh_run(_run_seed, _capture_mode != "video")


func _start_shader_prewarm() -> void:
	if _shader_prewarm_root != null and is_instance_valid(_shader_prewarm_root):
		_shader_prewarm_root.queue_free()
	_shader_prewarm_root = null
	_hand_pos_vel.clear()
	_hand_rot_vel.clear()
	_hand_sc_vel.clear()
	_known_hand_uids.clear()
	_drag_vel_smooth = Vector2.ZERO
	_shader_prewarm_done = false

	var container := Control.new()
	container.name = "ShaderPrewarmContainer"
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	container.position = Vector2.ZERO
	container.size = Vector2(float(PREWARM_SHADER_PATHS.size()) * 2.0, 2.0)

	var dummy_img := Image.create(2, 2, false, Image.FORMAT_RGBA8)
	dummy_img.fill(Color(0.5, 0.5, 1.0, 1.0))
	var dummy_tex := ImageTexture.create_from_image(dummy_img)

	for i in range(PREWARM_SHADER_PATHS.size()):
		var sh_path := PREWARM_SHADER_PATHS[i]
		var sh := load(sh_path) as Shader
		if sh == null:
			continue
		var mat := ShaderMaterial.new()
		mat.shader = sh
		if sh_path.ends_with("relight_holo_card.gdshader"):
			mat.set_shader_parameter("depth_tex", dummy_tex)
			mat.set_shader_parameter("normal_tex", dummy_tex)
			mat.set_shader_parameter("mask_tex", dummy_tex)
			mat.set_shader_parameter("popout_zone_tex", dummy_tex)
		elif sh_path.ends_with("voxel_slice_lit.gdshader"):
			mat.set_shader_parameter("albedo_strip", dummy_tex)
			mat.set_shader_parameter("normal_strip", dummy_tex)
		var quad := ColorRect.new()
		quad.name = "WarmQuad_%d" % i
		quad.position = Vector2(float(i) * 2.0, 0.0)
		quad.size = Vector2(2.0, 2.0)
		quad.color = Color(1.0, 1.0, 1.0, 0.01)
		quad.modulate = Color(1.0, 1.0, 1.0, 0.01)
		quad.mouse_filter = Control.MOUSE_FILTER_IGNORE
		quad.material = mat
		container.add_child(quad)

	add_child(container)
	_shader_prewarm_root = container
	_shader_prewarm_frames_left = 2


func _tick_shader_prewarm() -> void:
	if _shader_prewarm_root == null:
		return
	if not is_instance_valid(_shader_prewarm_root):
		_shader_prewarm_root = null
		_shader_prewarm_done = true
		return
	if _shader_prewarm_frames_left > 0:
		_shader_prewarm_frames_left -= 1
		return
	_shader_prewarm_root.queue_free()
	_shader_prewarm_root = null
	_shader_prewarm_done = true


func is_shader_prewarm_done() -> bool:
	return _shader_prewarm_done and _shader_prewarm_root == null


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
	_graphics_quality = settings.graphics_quality
	CardWidget.global_pom_quality = _graphics_quality
	_loading_prefs = false
	_sync_static_hud_locale_labels()
	_sync_accessibility_to_children()
	_sync_overlay_setting_labels()


func _schedule_user_prefs_save() -> void:
	if _loading_prefs or settings == null or DisplayServer.get_name() == "headless" or _capture_mode != "":
		return
	_prefs_save_pending = true
	_prefs_save_due_usec = Time.get_ticks_usec() + PREFS_SAVE_DEBOUNCE_USEC


func _flush_pending_user_prefs() -> void:
	if not _prefs_save_pending:
		return
	_prefs_save_pending = false
	_save_user_prefs()


func _save_user_prefs() -> void:
	if _loading_prefs or settings == null or DisplayServer.get_name() == "headless" or _capture_mode != "":
		return
	_prefs_save_pending = false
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
	settings.graphics_quality = _graphics_quality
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
	# 1. Deep Obsidian Sanctuary Fallback Background
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color("#080B13")
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	# 2. Native-Resolution Painted 2.5D Tabletop Diorama SubViewport (1280x720 HIGH / 960x540 MED / 640x360 LOW!)
	_world_viewport = SubViewport.new()
	_world_viewport.name = "PixelWorldViewport"
	_world_viewport.size = Vector2i(int(BoardDiorama.WORLD_W * 2.0), int(BoardDiorama.WORLD_H * 2.0))
	_world_viewport.transparent_bg = false
	_world_viewport.handle_input_locally = false
	_world_viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_world_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_world_viewport)

	board_diorama = BoardDiorama.new()
	board_diorama.name = "BoardDiorama"
	_world_viewport.add_child(board_diorama)

	# Full-screen Painted 2.5D Post-Processed Display (disabled completely on LOW preset for real WebGL2 speedup!)
	_world_display = TextureRect.new()
	_world_display.name = "PixelWorldDisplay"
	_world_display.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_world_display.texture = _world_viewport.get_texture()
	_world_display.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_world_display.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_world_display.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_world_display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_world_post_mat = ShaderMaterial.new()
	_world_post_mat.shader = Hd2dPostShader
	_world_post_mat.set_shader_parameter("tex_size", Vector2(BoardDiorama.WORLD_W * 2.0, BoardDiorama.WORLD_H * 2.0))
	_world_post_mat.set_shader_parameter("board_center_uv", Vector2(0.50, 0.43))
	_world_post_mat.set_shader_parameter("board_radii_uv", Vector2(0.39, 0.31))
	_world_post_mat.set_shader_parameter("dof_strength", 0.42)
	_world_post_mat.set_shader_parameter("bloom_strength", 0.34)
	_world_post_mat.set_shader_parameter("vignette_strength", 0.22)
	_world_display.material = _world_post_mat if _graphics_quality >= 1 else null
	add_child(_world_display)

	# 3. Native-Resolution Board-Anchored Tactical Overlay (CanvasLayer 4, below HudRoot Layer 10)
	var world_fx_layer := CanvasLayer.new()
	world_fx_layer.name = "WorldFxLayer"
	world_fx_layer.layer = 4
	add_child(world_fx_layer)

	_screen_overlay = _ScreenTacticalOverlay.new()
	_screen_overlay.name = "ScreenTacticalOverlay"
	_screen_overlay.owner_ctrl = self
	world_fx_layer.add_child(_screen_overlay)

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
	hud_layer.name = "HudLayer"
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
	_build_left_hud_cluster()
	_build_right_contextual_ui()
	_build_bottom_dock()
	if get_viewport() != null and not get_viewport().size_changed.is_connected(_on_viewport_size_changed):
		get_viewport().size_changed.connect(_on_viewport_size_changed)

	# 5.25. Dedicated Floating Telemetry & Sculpted Toast Layer (CanvasLayer 12 — above HudRoot 10, below Cut-In 15!)
	_telemetry_toast_layer = CanvasLayer.new()
	_telemetry_toast_layer.name = "TelemetryToastLayer"
	_telemetry_toast_layer.layer = 12
	add_child(_telemetry_toast_layer)

	juice = JuiceController.new()
	juice.name = "JuiceController"
	_telemetry_toast_layer.add_child(juice)

	_build_milestone_toast_pill()

	# 5.5. 0.45s Holographic 3D Parallax Overclock Legend Cut-In Banner (CanvasLayer 15)
	var cutin_layer := CanvasLayer.new()
	cutin_layer.name = "CutInLayer"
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


func _on_viewport_size_changed() -> void:
	_update_world_camera_framing(true)


func _target_world_render_scale() -> float:
	if _graphics_quality >= 2:
		return 2.0
	if _graphics_quality == 1:
		return 1.5
	return 1.0


func _update_world_camera_framing(force: bool = false) -> void:
	if _world_viewport == null:
		return
	var is_title := (board_diorama != null and board_diorama.title_showcase_mode)
	var vp := get_viewport_rect().size
	var fit_s := maxf(0.5, minf(vp.x / BoardDiorama.WORLD_W, vp.y / BoardDiorama.WORLD_H)) if (vp.x > 1.0 and vp.y > 1.0) else 2.0
	var vw := maxi(int(BoardDiorama.WORLD_W), int(round(vp.x / fit_s)))
	var vh := maxi(int(BoardDiorama.WORLD_H), int(round(vp.y / fit_s)))
	var r_scale := _target_world_render_scale()
	var sig := "%d|%d|%d|%.2f" % [int(is_title), vw, vh, r_scale]
	if not force and sig == _last_framing_sig:
		return
	_last_framing_sig = sig
	_view_origin = Vector2.ZERO
	_world_logical_size = Vector2(float(vw), float(vh))
	_world_render_scale = r_scale
	_world_viewport.size = Vector2i(maxi(64, int(round(float(vw) * r_scale))), maxi(64, int(round(float(vh) * r_scale))))
	_world_viewport.canvas_transform = Transform2D.IDENTITY.scaled(Vector2(r_scale, r_scale))
	if board_diorama != null:
		board_diorama.set_world_size(_world_logical_size)
		board_diorama.set_low_quality(_graphics_quality == 0)


func _get_player_total_zoom() -> float:
	var is_title := (board_diorama != null and board_diorama.title_showcase_mode)
	return (0.86 if is_title else GAMEPLAY_BASE_ZOOM) * _camera_zoom


func _get_world_display_transform() -> Dictionary:
	var vp := get_viewport_rect().size
	var vw := _world_logical_size.x if _world_logical_size.x > 0.0 else BoardDiorama.WORLD_W
	var vh := _world_logical_size.y if _world_logical_size.y > 0.0 else BoardDiorama.WORLD_H
	if vp.x <= 1.0 or vp.y <= 1.0:
		return { "scale": 2.0, "offset": Vector2.ZERO, "origin": _view_origin }
	var base_s := minf(vp.x / vw, vp.y / vh)
	var drawn := Vector2(vw * base_s, vh * base_s)
	var base_off := (vp - drawn) * 0.5
	var view_center := Vector2(vw, vh) * 0.5
	var pz := _get_player_total_zoom()
	return {
		"scale": base_s * pz,
		"offset": base_off + view_center * (1.0 - pz) * base_s,
		"origin": _view_origin,
	}


func world_to_screen(wpos: Vector2) -> Vector2:
	var tr := _get_world_display_transform()
	return (wpos - Vector2(tr["origin"])) * float(tr["scale"]) + Vector2(tr["offset"])


func screen_to_world(spos: Vector2) -> Vector2:
	var tr := _get_world_display_transform()
	return (spos - Vector2(tr["offset"])) / maxf(0.001, float(tr["scale"])) + Vector2(tr["origin"])


func _make_hud_btn(label: String, min_w: float = 38.0, accent: Color = ShiftwardTheme.COL_SLATE_BORDER) -> Button:
	var b := Button.new()
	b.text = label
	b.custom_minimum_size = Vector2(min_w, 28)
	b.focus_mode = Control.FOCUS_ALL
	var is_tiny := (min_w > 0.0 and min_w <= 34.0)
	var styles := ShiftwardTheme.make_hud_button_styles(accent, is_tiny)
	for sk in styles.keys():
		b.add_theme_stylebox_override(sk, styles[sk])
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
	bar.offset_bottom = 38.0
	bar.add_theme_stylebox_override("panel", ShiftwardTheme.make_architectural_bar_style(true, 10.0, 3.0, 4.0))
	ShiftwardTheme.attach_double_brass_trim(bar, true)
	_hud_root.add_child(bar)
	_top_bar = bar

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 8)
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

	var center_box := HBoxContainer.new()
	center_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_box.alignment = BoxContainer.ALIGNMENT_CENTER
	center_box.add_theme_constant_override("separation", 8)
	hbox.add_child(center_box)

	_lbl_status_pill = Label.new()
	_lbl_status_pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lbl_status_pill.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_status_pill.clip_text = true
	_lbl_status_pill.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_lbl_status_pill.add_theme_color_override("font_color", ShiftwardTheme.COL_AMBER_LIGHT)
	_lbl_status_pill.add_theme_font_size_override("font_size", 11)
	center_box.add_child(_lbl_status_pill)

	_btn_skip_tut = _make_hud_btn(Loc.t("btn_skip_hint"), 54, COL_TEAL)
	_btn_skip_tut.custom_minimum_size = Vector2(54, 24)
	_btn_skip_tut.add_theme_font_size_override("font_size", 10)
	_apply_compact_btn_margins(_btn_skip_tut, 6)
	_btn_skip_tut.pressed.connect(func():
		_tut_enabled = false
		_tut_step = 2
		_tut_slowmo_nudge = false
		_btn_skip_tut.visible = false
		_sync_tutorial_highlights()
	)
	center_box.add_child(_btn_skip_tut)

	_btn_lang = _make_hud_btn("VI" if Loc.lang == "VI" else "EN", 30, ShiftwardTheme.COL_AETHER)
	_btn_lang.pressed.connect(_on_toggle_language)
	_apply_compact_chip(_btn_lang, false)
	hbox.add_child(_btn_lang)

	_btn_binder_hud = _make_hud_btn(Loc.t("btn_binder_short"), 52, ShiftwardTheme.COL_AETHER)
	_btn_binder_hud.pressed.connect(_open_binder_from_hud)
	_apply_compact_btn_margins(_btn_binder_hud, 7)
	hbox.add_child(_btn_binder_hud)

	# Clean X-Ray Layer View toggle (V)
	_btn_xray_slices = _make_hud_btn(Loc.t("top_xray"), 50, COL_TEAL)
	_btn_xray_slices.pressed.connect(_toggle_xray_slices)
	_apply_compact_btn_margins(_btn_xray_slices, 7)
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

	_btn_menu_hud = _make_hud_btn(Loc.t("btn_menu"), 46, COL_AMBER)
	_btn_menu_hud.pressed.connect(_on_menu_button_pressed)
	_apply_compact_btn_margins(_btn_menu_hud, 8)
	hbox.add_child(_btn_menu_hud)


func _build_boss_hp_banner() -> void:
	var holder := CenterContainer.new()
	holder.name = "BossBannerHolder"
	holder.set_anchors_preset(Control.PRESET_TOP_WIDE)
	holder.offset_top = 46.0
	holder.offset_bottom = 80.0
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(holder)

	_boss_bar_panel = PanelContainer.new()
	_boss_bar_panel.custom_minimum_size = Vector2(420, 34)
	_boss_bar_panel.add_theme_stylebox_override("panel", ShiftwardTheme.make_obsidian_pill_panel(Color(1.08, 0.78, 0.80, 0.98), 14.0, 4.0))
	_boss_bar_panel.visible = false
	holder.add_child(_boss_bar_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	_boss_bar_panel.add_child(vb)

	_boss_bar_lbl = Label.new()
	_boss_bar_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_bar_lbl.add_theme_color_override("font_color", Color("#F5C2C7"))
	_boss_bar_lbl.add_theme_font_size_override("font_size", 10)
	vb.add_child(_boss_bar_lbl)

	_boss_bar_pb = ProgressBar.new()
	_boss_bar_pb.custom_minimum_size = Vector2(392, 9)
	_boss_bar_pb.show_percentage = false
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("#9E1B2B")
	fill.border_color = ShiftwardTheme.COL_GOLD_BRIGHT
	fill.border_width_top = 1
	fill.set_corner_radius_all(2)
	_boss_bar_pb.add_theme_stylebox_override("fill", fill)
	vb.add_child(_boss_bar_pb)


func _build_left_hud_cluster() -> void:
	_left_hud_cluster = VBoxContainer.new()
	_left_hud_cluster.name = "LeftHudCluster"
	_left_hud_cluster.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_left_hud_cluster.offset_left = 10.0
	_left_hud_cluster.offset_top = 46.0
	_left_hud_cluster.offset_right = 202.0
	_left_hud_cluster.add_theme_constant_override("separation", 5)
	_left_hud_cluster.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(_left_hud_cluster)

	# 1. Compact Wave Chip (click pins or hovers open WaveRosterPopover)
	_wave_chip_panel = PanelContainer.new()
	_wave_chip_panel.name = "WaveChipPanel"
	_wave_chip_panel.custom_minimum_size = Vector2(192, 36)
	_wave_chip_panel.add_theme_stylebox_override("panel", ShiftwardTheme.make_obsidian_pill_panel(Color(0.96, 0.97, 1.0, 0.94), 12.0, 6.0))
	_left_hud_cluster.add_child(_wave_chip_panel)

	var wc_hb := HBoxContainer.new()
	wc_hb.add_theme_constant_override("separation", 6)
	wc_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	wc_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wave_chip_panel.add_child(wc_hb)

	_wave_chip_title_lbl = Label.new()
	_wave_chip_title_lbl.add_theme_color_override("font_color", ShiftwardTheme.COL_GOLD_BRIGHT)
	_wave_chip_title_lbl.add_theme_font_override("font", ShiftwardTheme.get_font_bold())
	_wave_chip_title_lbl.add_theme_font_size_override("font_size", 11)
	_wave_chip_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_wave_chip_title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wc_hb.add_child(_wave_chip_title_lbl)

	_wave_chip_sub_lbl = Label.new()
	_wave_chip_sub_lbl.add_theme_color_override("font_color", Color("#94E8DF"))
	_wave_chip_sub_lbl.add_theme_font_size_override("font_size", 10)
	_wave_chip_sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wc_hb.add_child(_wave_chip_sub_lbl)

	_wave_chip_chevron = _ChevronIcon.new()
	_wave_chip_chevron.direction = 0
	wc_hb.add_child(_wave_chip_chevron)

	_wave_chip_btn = Button.new()
	_wave_chip_btn.name = "WaveChipButton"
	_wave_chip_btn.flat = true
	_wave_chip_btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_wave_chip_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_wave_chip_btn.tooltip_text = Loc.t("wave_roster_close_tip")
	_wave_chip_btn.focus_mode = Control.FOCUS_ALL
	_wave_chip_btn.pressed.connect(_on_wave_chip_toggled)
	_wave_chip_btn.mouse_entered.connect(func():
		_wave_chip_hovered = true
		_sync_wave_roster_visibility()
	)
	_wave_chip_btn.mouse_exited.connect(func():
		_wave_chip_hovered = false
		_sync_wave_roster_visibility()
	)
	_wave_chip_panel.add_child(_wave_chip_btn)

	# 2. Compact Triad & Relic Strip + integrated ? (H) Guide button
	_synergy_panel = PanelContainer.new()
	_synergy_panel.name = "SynergyPanel"
	_synergy_panel.custom_minimum_size = Vector2(192, 50)
	_synergy_panel.add_theme_stylebox_override("panel", ShiftwardTheme.make_obsidian_pill_panel(Color(0.96, 0.97, 1.0, 0.94), 9.0, 7.0))
	_left_hud_cluster.add_child(_synergy_panel)

	var syn_vb := VBoxContainer.new()
	syn_vb.add_theme_constant_override("separation", 3)
	_synergy_panel.add_child(syn_vb)

	var syn_top := HBoxContainer.new()
	syn_top.add_theme_constant_override("separation", 3)
	syn_top.alignment = BoxContainer.ALIGNMENT_CENTER
	syn_vb.add_child(syn_top)

	_lbl_triad_prefix = Label.new()
	_lbl_triad_prefix.name = "TriadPrefixLabel"
	_lbl_triad_prefix.text = Loc.t("triad_chip_lbl")
	_lbl_triad_prefix.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lbl_triad_prefix.add_theme_color_override("font_color", Color("#D8CCB2"))
	_lbl_triad_prefix.add_theme_font_size_override("font_size", 9)
	_lbl_triad_prefix.add_theme_font_override("font", ShiftwardTheme.get_font_bold())
	_lbl_triad_prefix.mouse_filter = Control.MOUSE_FILTER_IGNORE
	syn_top.add_child(_lbl_triad_prefix)

	_triad_pips_row = HBoxContainer.new()
	_triad_pips_row.name = "TriadPipsRow"
	_triad_pips_row.add_theme_constant_override("separation", 2)
	syn_top.add_child(_triad_pips_row)

	_triad_ready_badge = PanelContainer.new()
	_triad_ready_badge.name = "TriadReadyBadge"
	_triad_ready_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_triad_ready_badge.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	syn_top.add_child(_triad_ready_badge)

	var tr_hb := HBoxContainer.new()
	tr_hb.add_theme_constant_override("separation", 2)
	tr_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	tr_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_triad_ready_badge.add_child(tr_hb)

	_triad_ready_star = _TriadStarIcon.new()
	_triad_ready_star.name = "TriadReadyStar"
	_triad_ready_star.visible = false
	tr_hb.add_child(_triad_ready_star)

	_lbl_triad_status = Label.new()
	_lbl_triad_status.name = "TriadStatusLabel"
	_lbl_triad_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lbl_triad_status.custom_minimum_size = Vector2(0, 14)
	_lbl_triad_status.add_theme_color_override("font_color", Color("#94E8DF"))
	_lbl_triad_status.add_theme_font_size_override("font_size", 10)
	_lbl_triad_status.add_theme_font_override("font", ShiftwardTheme.get_font_bold())
	tr_hb.add_child(_lbl_triad_status)

	var syn_spacer := Control.new()
	syn_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	syn_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	syn_top.add_child(syn_spacer)

	_btn_field_guide = _make_hud_btn(Loc.t("btn_guide_short"), 42, ShiftwardTheme.COL_BRASS)
	_btn_field_guide.name = "FieldGuideButton"
	_btn_field_guide.custom_minimum_size = Vector2(42, 22)
	_btn_field_guide.add_theme_font_size_override("font_size", 10)
	_apply_compact_btn_margins(_btn_field_guide, 4)
	_btn_field_guide.pressed.connect(_open_field_guide_from_hud)
	syn_top.add_child(_btn_field_guide)

	_lbl_relic_empty = Label.new()
	_lbl_relic_empty.name = "RelicEmptyLabel"
	_lbl_relic_empty.add_theme_color_override("font_color", Color("#94A3B8"))
	_lbl_relic_empty.add_theme_font_size_override("font_size", 10)
	_lbl_relic_empty.mouse_filter = Control.MOUSE_FILTER_IGNORE
	syn_vb.add_child(_lbl_relic_empty)

	_relic_icons_row = GridContainer.new()
	_relic_icons_row.name = "RelicIconsRow"
	_relic_icons_row.columns = 5
	_relic_icons_row.add_theme_constant_override("h_separation", 4)
	_relic_icons_row.add_theme_constant_override("v_separation", 4)
	_relic_icons_row.visible = false
	syn_vb.add_child(_relic_icons_row)

	# 3. Expandable Wave Roster Popover (hidden by default; floats cleanly above Triad strip!)
	_wave_roster_popover = PanelContainer.new()
	_wave_roster_popover.name = "WaveRosterPopover"
	_wave_roster_popover.visible = false
	_wave_roster_popover.z_index = 12
	_wave_roster_popover.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_wave_roster_popover.offset_left = 10.0
	_wave_roster_popover.offset_top = 86.0
	_wave_roster_popover.offset_right = 248.0
	_wave_roster_popover.add_theme_stylebox_override("panel", ShiftwardTheme.make_obsidian_pill_panel(Color(0.97, 0.98, 1.0, 0.98), 14.0, 10.0))
	_wave_roster_popover.mouse_filter = Control.MOUSE_FILTER_STOP
	_hud_root.add_child(_wave_roster_popover)

	var wv := VBoxContainer.new()
	wv.add_theme_constant_override("separation", 4)
	wv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wave_roster_popover.add_child(wv)

	_lbl_wave_title = Label.new()
	_lbl_wave_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_wave_title.add_theme_color_override("font_color", ShiftwardTheme.COL_GOLD_BRIGHT)
	_lbl_wave_title.add_theme_font_override("font", ShiftwardTheme.get_font_bold())
	_lbl_wave_title.add_theme_font_size_override("font_size", 12)
	_lbl_wave_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wv.add_child(_lbl_wave_title)

	_lbl_wave_roster = RichTextLabel.new()
	_lbl_wave_roster.bbcode_enabled = true
	_lbl_wave_roster.fit_content = true
	_lbl_wave_roster.scroll_active = false
	_lbl_wave_roster.custom_minimum_size = Vector2(210, 32)
	_lbl_wave_roster.add_theme_font_size_override("normal_font_size", 11)
	_lbl_wave_roster.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wv.add_child(_lbl_wave_roster)

	var nw_sep := HSeparator.new()
	nw_sep.modulate = Color(0.78, 0.61, 0.24, 0.42)
	nw_sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wv.add_child(nw_sep)

	_lbl_next_wave = Label.new()
	_lbl_next_wave.name = "NextWavePreviewLabel"
	_lbl_next_wave.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_next_wave.custom_minimum_size = Vector2(210, 18)
	_lbl_next_wave.add_theme_color_override("font_color", Color("#94E8DF"))
	_lbl_next_wave.add_theme_font_size_override("font_size", 10)
	_lbl_next_wave.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wv.add_child(_lbl_next_wave)


func _build_right_contextual_ui() -> void:
	# 1. Contextual Hover Inspector Popover (HIDDEN when idle — zero permanent right-rail textbook!)
	_inspector_popover = PanelContainer.new()
	_inspector_popover.name = "InspectorPopover"
	_inspector_popover.visible = false
	_inspector_popover.z_index = 14
	_inspector_popover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_inspector_popover.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_inspector_popover.offset_right = -10.0
	_inspector_popover.offset_left = -260.0
	_inspector_popover.offset_top = 48.0
	_inspector_popover.add_theme_stylebox_override("panel", ShiftwardTheme.make_obsidian_pill_panel(Color(0.96, 0.97, 1.0, 0.97), 13.0, 10.0))
	_hud_root.add_child(_inspector_popover)

	_lbl_inspector = RichTextLabel.new()
	_lbl_inspector.bbcode_enabled = true
	_lbl_inspector.fit_content = false
	_lbl_inspector.scroll_active = true
	_lbl_inspector.custom_minimum_size = Vector2(224, 52)
	_lbl_inspector.add_theme_font_size_override("normal_font_size", 11)
	_lbl_inspector.add_theme_font_size_override("bold_font_size", 11)
	_lbl_inspector.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_inspector_popover.add_child(_lbl_inspector)

	# 1b. Non-intrusive Tactical Comms Bark Toast (upper-right safe margin below TopBar, clear of Boss HP & board!)
	_bark_toast_panel = PanelContainer.new()
	_bark_toast_panel.name = "LegendBarkToast"
	_bark_toast_panel.visible = false
	_bark_toast_panel.z_index = 12
	_bark_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bark_toast_panel.anchor_left = 1.0
	_bark_toast_panel.anchor_right = 1.0
	_bark_toast_panel.anchor_top = 0.0
	_bark_toast_panel.anchor_bottom = 0.0
	_bark_toast_panel.offset_right = -14.0
	_bark_toast_panel.offset_left = -14.0 - BARK_TOAST_WIDTH
	_bark_toast_panel.offset_top = 56.0
	_bark_toast_panel.offset_bottom = 56.0 + BARK_TOAST_MIN_H
	_bark_toast_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_bark_toast_panel.grow_vertical = Control.GROW_DIRECTION_END
	_bark_toast_panel.custom_minimum_size = Vector2(BARK_TOAST_WIDTH, BARK_TOAST_MIN_H)
	_bark_style_legend = ShiftwardTheme.make_obsidian_pill_panel(Color(0.98, 0.96, 1.0, 0.96), BARK_TOAST_PAD_H, BARK_TOAST_PAD_V)
	_bark_style_boss = ShiftwardTheme.make_obsidian_pill_panel(Color(1.18, 0.74, 0.78, 0.98), BARK_TOAST_PAD_H, BARK_TOAST_PAD_V)
	_bark_toast_panel.add_theme_stylebox_override("panel", _bark_style_legend)
	_hud_root.add_child(_bark_toast_panel)

	var bark_hb := HBoxContainer.new()
	bark_hb.add_theme_constant_override("separation", 8)
	bark_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bark_toast_panel.add_child(bark_hb)

	_bark_accent_bar = ColorRect.new()
	_bark_accent_bar.name = "LegendBarkAccentBar"
	_bark_accent_bar.custom_minimum_size = Vector2(3, 36)
	_bark_accent_bar.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_bark_accent_bar.color = ShiftwardTheme.COL_GOLD_BRIGHT
	_bark_accent_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bark_hb.add_child(_bark_accent_bar)

	var bark_vb := VBoxContainer.new()
	bark_vb.add_theme_constant_override("separation", 2)
	bark_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bark_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bark_hb.add_child(bark_vb)

	_bark_name_lbl = Label.new()
	_bark_name_lbl.name = "LegendBarkNameLabel"
	_bark_name_lbl.add_theme_font_override("font", ShiftwardTheme.get_font_bold())
	_bark_name_lbl.add_theme_font_size_override("font_size", 10)
	_bark_name_lbl.add_theme_color_override("font_color", ShiftwardTheme.COL_GOLD_BRIGHT)
	_bark_name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bark_vb.add_child(_bark_name_lbl)

	_bark_quote_lbl = Label.new()
	_bark_quote_lbl.name = "LegendBarkQuoteLabel"
	_bark_quote_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bark_quote_lbl.max_lines_visible = -1
	_bark_quote_lbl.custom_minimum_size = Vector2(BARK_TOAST_WIDTH - BARK_TOAST_PAD_H * 2.0 - 11.0, 20.0)
	_bark_quote_lbl.add_theme_font_override("font", ShiftwardTheme.get_font_regular())
	_bark_quote_lbl.add_theme_font_size_override("font_size", 10)
	_bark_quote_lbl.add_theme_color_override("font_color", Color("#EADFC9"))
	_bark_quote_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bark_vb.add_child(_bark_quote_lbl)

	# 2. Compact Tactical Action Pill for the currently selected placed Legend (bottom-left above dock)
	_legend_action_pill = PanelContainer.new()
	_legend_action_pill.name = "LegendActionPill"
	_legend_action_pill.visible = false
	_legend_action_pill.z_index = 10
	_legend_action_pill.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_legend_action_pill.offset_left = 10.0
	_legend_action_pill.offset_right = 212.0
	_legend_action_pill.offset_bottom = -176.0
	_legend_action_pill.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_legend_action_pill.add_theme_stylebox_override("panel", ShiftwardTheme.make_obsidian_pill_panel(Color(1.04, 1.00, 0.92, 0.98), 12.0, 8.0))
	_hud_root.add_child(_legend_action_pill)

	var pill_vb := VBoxContainer.new()
	pill_vb.add_theme_constant_override("separation", 4)
	_legend_action_pill.add_child(pill_vb)

	_lbl_legend_pill_hdr = Label.new()
	_lbl_legend_pill_hdr.name = "LegendPillHeader"
	_lbl_legend_pill_hdr.clip_text = true
	_lbl_legend_pill_hdr.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_lbl_legend_pill_hdr.add_theme_color_override("font_color", ShiftwardTheme.COL_GOLD_BRIGHT)
	_lbl_legend_pill_hdr.add_theme_font_size_override("font_size", 11)
	_lbl_legend_pill_hdr.add_theme_font_override("font", ShiftwardTheme.get_font_bold())
	pill_vb.add_child(_lbl_legend_pill_hdr)

	_btn_legend_targeting = _make_hud_btn("", 176, ShiftwardTheme.COL_BRASS)
	_btn_legend_targeting.name = "LegendTargetingBtn"
	_btn_legend_targeting.custom_minimum_size = Vector2(176, 26)
	_btn_legend_targeting.add_theme_font_size_override("font_size", 10)
	_apply_compact_btn_margins(_btn_legend_targeting, 6)
	_btn_legend_targeting.pressed.connect(_on_legend_targeting_pressed)
	pill_vb.add_child(_btn_legend_targeting)

	_btn_legend_recall = _make_hud_btn("", 176, ShiftwardTheme.COL_AMBER)
	_btn_legend_recall.name = "LegendRecallBtn"
	_btn_legend_recall.custom_minimum_size = Vector2(176, 26)
	_btn_legend_recall.add_theme_font_size_override("font_size", 10)
	_apply_compact_btn_margins(_btn_legend_recall, 6)
	_btn_legend_recall.pressed.connect(_on_legend_recall_pressed)
	pill_vb.add_child(_btn_legend_recall)

	# 3. Collapsible Bottom-Right Combat Ticker / Log Drawer (1-line ribbon default, 5-line drawer on click)
	_combat_log_drawer = VBoxContainer.new()
	_combat_log_drawer.name = "CombatLogDrawer"
	_combat_log_drawer.z_index = 11
	_combat_log_drawer.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_combat_log_drawer.offset_right = -10.0
	_combat_log_drawer.offset_left = -230.0
	_combat_log_drawer.offset_bottom = -174.0
	_combat_log_drawer.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_combat_log_drawer.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_combat_log_drawer.add_theme_constant_override("separation", 4)
	_combat_log_drawer.alignment = BoxContainer.ALIGNMENT_END
	_combat_log_drawer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(_combat_log_drawer)

	_log_expanded_panel = PanelContainer.new()
	_log_expanded_panel.name = "CombatLogExpanded"
	_log_expanded_panel.visible = false
	_log_expanded_panel.custom_minimum_size = Vector2(248, 118)
	_log_expanded_panel.add_theme_stylebox_override("panel", ShiftwardTheme.make_obsidian_pill_panel(Color(0.96, 0.97, 1.0, 0.97), 12.0, 7.0))
	_combat_log_drawer.add_child(_log_expanded_panel)

	var log_vb := VBoxContainer.new()
	log_vb.add_theme_constant_override("separation", 3)
	_log_expanded_panel.add_child(log_vb)

	var log_hdr_row := HBoxContainer.new()
	log_vb.add_child(log_hdr_row)
	_log_expanded_hdr_lbl = Label.new()
	_log_expanded_hdr_lbl.text = Loc.t("combat_log_title")
	_log_expanded_hdr_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_log_expanded_hdr_lbl.add_theme_color_override("font_color", ShiftwardTheme.COL_GOLD_BRIGHT)
	_log_expanded_hdr_lbl.add_theme_font_override("font", ShiftwardTheme.get_font_bold())
	_log_expanded_hdr_lbl.add_theme_font_size_override("font_size", 10)
	log_hdr_row.add_child(_log_expanded_hdr_lbl)

	_lbl_log = RichTextLabel.new()
	_lbl_log.bbcode_enabled = true
	_lbl_log.scroll_active = true
	_lbl_log.scroll_following = true
	_lbl_log.fit_content = false
	_lbl_log.custom_minimum_size = Vector2(224, 84)
	_lbl_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_lbl_log.add_theme_font_size_override("normal_font_size", 10)
	_lbl_log.add_theme_font_size_override("bold_font_size", 10)
	log_vb.add_child(_lbl_log)

	# Miniature Obsidian-and-Brass Camera Controls Pill tucked cleanly above the combat ticker
	_cam_control_pill = PanelContainer.new()
	_cam_control_pill.name = "CameraControlPill"
	_cam_control_pill.size_flags_horizontal = Control.SIZE_SHRINK_END
	_cam_control_pill.add_theme_stylebox_override("panel", ShiftwardTheme.make_obsidian_pill_panel(Color(0.95, 0.96, 1.0, 0.93), 6.0, 3.0))
	_combat_log_drawer.add_child(_cam_control_pill)

	var cam_hb := HBoxContainer.new()
	cam_hb.add_theme_constant_override("separation", 3)
	cam_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	_cam_control_pill.add_child(cam_hb)

	_btn_cam_zoom_out = _make_cam_chip_btn("CamZoomOutBtn", "−", 22.0)
	_btn_cam_zoom_out.pressed.connect(func(): _adjust_camera_zoom(-0.10))
	cam_hb.add_child(_btn_cam_zoom_out)

	_btn_cam_zoom_reset = _make_cam_chip_btn("CamZoomResetBtn", "1.0×", 34.0)
	_btn_cam_zoom_reset.pressed.connect(func(): _set_camera_zoom(1.0))
	cam_hb.add_child(_btn_cam_zoom_reset)

	_btn_cam_zoom_in = _make_cam_chip_btn("CamZoomInBtn", "+", 22.0)
	_btn_cam_zoom_in.pressed.connect(func(): _adjust_camera_zoom(0.10))
	cam_hb.add_child(_btn_cam_zoom_in)

	_btn_cam_pitch = _make_cam_chip_btn("CamPitchBtn", "30°", 30.0)
	_btn_cam_pitch.pressed.connect(_on_cycle_camera_pitch_pressed)
	cam_hb.add_child(_btn_cam_pitch)

	_btn_gfx_quality = _make_cam_chip_btn("GfxQualityBtn", "HI", 28.0)
	_btn_gfx_quality.pressed.connect(_on_cycle_graphics_quality_pressed)
	cam_hb.add_child(_btn_gfx_quality)
	_sync_camera_controls_ui()

	_log_ticker_panel = PanelContainer.new()
	_log_ticker_panel.name = "CombatLogTicker"
	_log_ticker_panel.custom_minimum_size = Vector2(228, 30)
	_log_ticker_panel.size_flags_horizontal = Control.SIZE_SHRINK_END
	_log_ticker_panel.add_theme_stylebox_override("panel", ShiftwardTheme.make_obsidian_pill_panel(Color(0.96, 0.97, 1.0, 0.94), 12.0, 6.0))
	_combat_log_drawer.add_child(_log_ticker_panel)

	var tk_hb := HBoxContainer.new()
	tk_hb.add_theme_constant_override("separation", 6)
	tk_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	tk_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_log_ticker_panel.add_child(tk_hb)

	_log_ticker_lbl = Label.new()
	_log_ticker_lbl.clip_text = true
	_log_ticker_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_log_ticker_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_log_ticker_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_log_ticker_lbl.custom_minimum_size = Vector2(184, 16)
	_log_ticker_lbl.add_theme_color_override("font_color", Color("#DCE4EE"))
	_log_ticker_lbl.add_theme_font_size_override("font_size", 10)
	_log_ticker_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tk_hb.add_child(_log_ticker_lbl)

	_log_ticker_chevron = _ChevronIcon.new()
	_log_ticker_chevron.direction = 2
	tk_hb.add_child(_log_ticker_chevron)

	_log_ticker_btn = Button.new()
	_log_ticker_btn.name = "CombatLogToggleBtn"
	_log_ticker_btn.flat = true
	_log_ticker_btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_log_ticker_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_log_ticker_btn.focus_mode = Control.FOCUS_ALL
	_log_ticker_btn.pressed.connect(_toggle_combat_log_drawer)
	_log_ticker_panel.add_child(_log_ticker_btn)


func _build_bottom_dock() -> void:
	# Soft edge-to-edge bottom-up obsidian fade backdrop (replaces opaque SaaS black wall!)
	var fade_bg := _DockFadeBackdrop.new()
	fade_bg.name = "DockFadeBackdrop"
	fade_bg.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	fade_bg.offset_top = -174.0
	_hud_root.add_child(fade_bg)

	var dock := PanelContainer.new()
	dock.name = "BottomDock"
	dock.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	dock.offset_top = -164.0
	dock.add_theme_stylebox_override("panel", ShiftwardTheme.make_floating_dock_style(12.0, 4.0, 6.0))
	_hud_root.add_child(dock)
	_bottom_dock = dock

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	dock.add_child(row)

	var res_panel := PanelContainer.new()
	res_panel.custom_minimum_size = Vector2(214, 142)
	res_panel.size_flags_vertical = Control.SIZE_SHRINK_END
	res_panel.add_theme_stylebox_override("panel", ShiftwardTheme.make_obsidian_pill_panel(Color(0.95, 0.94, 1.0, 0.92), 14.0, 8.0))
	row.add_child(res_panel)

	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 5)
	rv.alignment = BoxContainer.ALIGNMENT_CENTER
	res_panel.add_child(rv)

	_lbl_energy = Label.new()
	_lbl_energy.add_theme_color_override("font_color", ShiftwardTheme.COL_GOLD_BRIGHT)
	_lbl_energy.add_theme_font_override("font", ShiftwardTheme.get_font_bold())
	_lbl_energy.add_theme_font_size_override("font_size", 16)
	rv.add_child(_lbl_energy)

	_lbl_shifts = Label.new()
	_lbl_shifts.add_theme_color_override("font_color", COL_TEAL)
	_lbl_shifts.add_theme_font_size_override("font_size", 14)
	rv.add_child(_lbl_shifts)

	_lbl_piles = Label.new()
	_lbl_piles.add_theme_color_override("font_color", COL_MUTED)
	_lbl_piles.add_theme_font_size_override("font_size", 10)
	rv.add_child(_lbl_piles)

	var prep_btn_row := HBoxContainer.new()
	prep_btn_row.add_theme_constant_override("separation", 5)
	rv.add_child(prep_btn_row)

	_btn_undo = _make_hud_btn(Loc.t("btn_undo"), 0, COL_AMBER)
	_btn_undo.name = "UndoButton"
	_btn_undo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_undo.custom_minimum_size = Vector2(0, 28)
	_btn_undo.add_theme_font_size_override("font_size", 9)
	_apply_compact_btn_margins(_btn_undo, 3)
	_btn_undo.pressed.connect(_on_undo_pressed)
	prep_btn_row.add_child(_btn_undo)

	_btn_mulligan = _make_hud_btn(Loc.t("btn_mulligan"), 0, COL_TEAL)
	_btn_mulligan.name = "MulliganButton"
	_btn_mulligan.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_mulligan.custom_minimum_size = Vector2(0, 28)
	_btn_mulligan.add_theme_font_size_override("font_size", 9)
	_apply_compact_btn_margins(_btn_mulligan, 3)
	_btn_mulligan.pressed.connect(_on_mulligan_pressed)
	prep_btn_row.add_child(_btn_mulligan)

	var hand_slot := Control.new()
	hand_slot.name = "HandShelfSlot"
	hand_slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hand_slot.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hand_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(hand_slot)

	_hand_card_tray = _HandCardTray.new()
	_hand_card_tray.name = "HandCardTray"
	_hand_card_tray.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hand_card_tray.offset_left = 4.0
	_hand_card_tray.offset_right = -4.0
	_hand_card_tray.offset_top = 4.0
	_hand_card_tray.offset_bottom = 2.0
	hand_slot.add_child(_hand_card_tray)

	_hand_layer = Control.new()
	_hand_layer.name = "CardHandLayer"
	_hand_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hand_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hand_layer.resized.connect(func(): _update_hand_layout(0.0, true))
	hand_slot.add_child(_hand_layer)

	var act_vb := VBoxContainer.new()
	act_vb.custom_minimum_size = Vector2(198, 120)
	act_vb.size_flags_vertical = Control.SIZE_SHRINK_END
	act_vb.alignment = BoxContainer.ALIGNMENT_END
	act_vb.add_theme_constant_override("separation", 8)
	row.add_child(act_vb)

	_btn_start_wave = Button.new()
	_btn_start_wave.name = "StartWaveButton"
	_btn_start_wave.custom_minimum_size = Vector2(204, 78)
	_btn_start_wave.focus_mode = Control.FOCUS_ALL
	var cta := ShiftwardTheme.make_gothic_cta_button_styles()
	for k in cta.keys():
		_btn_start_wave.add_theme_stylebox_override(k, cta[k])
	_btn_start_wave.add_theme_color_override("font_color", ShiftwardTheme.COL_OBSIDIAN_INK)
	_btn_start_wave.add_theme_color_override("font_hover_color", ShiftwardTheme.COL_OBSIDIAN_INK)
	_btn_start_wave.add_theme_color_override("font_focus_color", ShiftwardTheme.COL_OBSIDIAN_INK)
	_btn_start_wave.add_theme_color_override("font_pressed_color", ShiftwardTheme.COL_OBSIDIAN_INK)
	_btn_start_wave.add_theme_color_override("font_disabled_color", ShiftwardTheme.COL_TEXT)
	_btn_start_wave.add_theme_font_size_override("font_size", 12)
	_btn_start_wave.pressed.connect(_on_start_wave_pressed)
	act_vb.add_child(_btn_start_wave)

	_wave_pb = ProgressBar.new()
	_wave_pb.custom_minimum_size = Vector2(194, 12)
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


func _save_run_autosave() -> bool:
	if _capture_mode != "" or sim == null or binder == null:
		return false
	if sim.phase == SimEngine.Phase.VICTORY or sim.phase == SimEngine.Phase.DEFEAT:
		return false
	var saved_ok := binder.save_active_run(sim.serialize_run_state())
	if not saved_ok:
		push_warning("SHIFTWARD: Failed to write mid-run autosave (%s)" % binder.last_autosave_error)
	return saved_ok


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


func _build_milestone_toast_pill() -> void:
	_toast_root = Control.new()
	_toast_root.name = "TelemetryToastRoot"
	_toast_root.theme = theme
	_toast_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_toast_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_telemetry_toast_layer.add_child(_toast_root)

	_milestone_toast_panel = PanelContainer.new()
	_milestone_toast_panel.name = "MilestoneToastPanel"
	_milestone_toast_panel.visible = false
	_milestone_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_milestone_toast_panel.add_theme_stylebox_override("panel", ShiftwardTheme.make_obsidian_pill_panel(Color(1.06, 0.99, 0.86, 0.96), 14.0, 5.0))
	_toast_root.add_child(_milestone_toast_panel)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 7)
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_milestone_toast_panel.add_child(hb)

	var pip_wrap := CenterContainer.new()
	pip_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(pip_wrap)

	_milestone_toast_pip = ColorRect.new()
	_milestone_toast_pip.name = "MilestoneToastPip"
	_milestone_toast_pip.custom_minimum_size = Vector2(7, 7)
	_milestone_toast_pip.color = Color("#FFE28A")
	_milestone_toast_pip.pivot_offset = Vector2(3.5, 3.5)
	_milestone_toast_pip.rotation_degrees = 45.0
	_milestone_toast_pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pip_wrap.add_child(_milestone_toast_pip)

	_milestone_toast_lbl = Label.new()
	_milestone_toast_lbl.name = "MilestoneToastLabel"
	_milestone_toast_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_milestone_toast_lbl.add_theme_font_override("font", ShiftwardTheme.get_font_bold())
	_milestone_toast_lbl.add_theme_font_size_override("font_size", 11)
	_milestone_toast_lbl.add_theme_color_override("font_color", Color("#FFE28A"))
	_milestone_toast_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(_milestone_toast_lbl)


func get_boss_bar_rect() -> Rect2:
	if _boss_bar_panel != null and _boss_bar_panel.visible:
		return _boss_bar_panel.get_global_rect()
	return Rect2()


func get_milestone_toast_rect() -> Rect2:
	if _milestone_toast_panel != null and _milestone_toast_panel.visible:
		return _milestone_toast_panel.get_global_rect()
	return Rect2()


func get_top_banner_positions() -> Dictionary:
	var boss_r := get_boss_bar_rect()
	var toast_r := get_milestone_toast_rect()
	var top_safe_y := 66.0
	if toast_r.has_area():
		top_safe_y = maxf(top_safe_y, toast_r.end.y + 18.0)
	elif boss_r.has_area():
		top_safe_y = maxf(top_safe_y, boss_r.end.y + 20.0)
	var slam_active := false
	if sim != null:
		for e in sim.enemies:
			if bool(e["alive"]) and bool(e["is_boss"]) and float(e["slam_telegraph"]) > 0.0:
				slam_active = true
				break
	var slam_y := maxf(102.0, top_safe_y)
	var banner_y := (slam_y + 34.0) if slam_active else top_safe_y
	return { "top_safe_y": top_safe_y, "slam_active": slam_active, "slam_y": slam_y, "banner_y": banner_y }


func get_spawn_plaque_center() -> Vector2:
	if board_diorama == null:
		return Vector2(458.0, 178.0)
	var sp_p := world_to_screen(board_diorama.cell_center_iso(Board6x6.to_idx(Board6x6.SPAWN_CELL.x, Board6x6.SPAWN_CELL.y), false))
	# Tucked cleanly outside NW outer edge of Spawn slab so it NEVER occludes Morrigan or Boss silhouettes!
	return sp_p + Vector2(-56.0, -34.0)


func get_spawn_plaque_rect() -> Rect2:
	var loc_o := get_node_or_null("/root/Loc") if is_inside_tree() else null
	var sp_lbl := String(loc_o.t("lbl_spawn")) if loc_o != null else "SPAWN"
	var f := ShiftwardTheme.get_font_bold()
	var sz := f.get_string_size(sp_lbl, HORIZONTAL_ALIGNMENT_CENTER, -1, 9) if f != null else Vector2(58.0, 13.0)
	var c := get_spawn_plaque_center()
	return Rect2(c.x - sz.x * 0.5 - 11.0, c.y - sz.y * 0.5 - 5.0, sz.x + 22.0, sz.y + 10.0)


func get_core_plaque_center() -> Vector2:
	if board_diorama == null:
		return Vector2(844.0, 306.0)
	var core_p := world_to_screen(board_diorama.cell_center_iso(Board6x6.to_idx(Board6x6.GOAL_CELL.x, Board6x6.GOAL_CELL.y), false))
	return core_p + Vector2(0.0, -96.0)


func get_core_plaque_rect() -> Rect2:
	var loc_o := get_node_or_null("/root/Loc") if is_inside_tree() else null
	var hp_v := sim.core_hp if sim != null else 15
	var max_hp_v := sim.max_core_hp if sim != null else 15
	var core_lbl := String(loc_o.tf("lbl_core_fmt", [hp_v, max_hp_v])) if loc_o != null else ("CORE %d/%d" % [hp_v, max_hp_v])
	var f := ShiftwardTheme.get_font_bold()
	var sz := f.get_string_size(core_lbl, HORIZONTAL_ALIGNMENT_CENTER, -1, 11) if f != null else Vector2(82.0, 15.0)
	var c := get_core_plaque_center()
	return Rect2(c.x - sz.x * 0.5 - 12.5, c.y - sz.y * 0.5 - 6.0, sz.x + 25.0, sz.y + 12.0)


func get_telemetry_exclusion_rects() -> Array[Rect2]:
	var rects: Array[Rect2] = []
	var boss_r := get_boss_bar_rect()
	if boss_r.has_area():
		rects.append(boss_r.grow_individual(4.0, 4.0, 4.0, 10.0))
	var toast_r := get_milestone_toast_rect()
	if toast_r.has_area():
		rects.append(toast_r.grow(6.0))
	if overlays == null or overlays.current_screen != OverlaysUI.ScreenId.TITLE:
		rects.append(get_spawn_plaque_rect().grow(4.0))
		rects.append(get_core_plaque_rect().grow(4.0))
	for br in _last_oc_badge_rects:
		if br.has_area():
			rects.append(br.grow(4.0))
	if cutin_banner != null and cutin_banner.visible:
		for cr in cutin_banner.get_active_exclusion_rects():
			if cr.has_area():
				rects.append(cr)
	if sim != null and board_diorama != null:
		var std_enemies: Array[Dictionary] = []
		for enemy in sim.enemies:
			if not bool(enemy["alive"]):
				continue
			if bool(enemy["is_boss"]):
				var bw := board_diorama.get_enemy_hp_bar_world_rect(enemy)
				var b_tl := world_to_screen(bw.position)
				var b_br := world_to_screen(bw.end)
				rects.append(Rect2(b_tl, b_br - b_tl).abs().grow_individual(12.0, 12.0, 12.0, 10.0))
			else:
				std_enemies.append(enemy)
		if not std_enemies.is_empty():
			std_enemies.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["max_hp"]) > float(b["max_hp"]))
			for i in range(mini(12, std_enemies.size())):
				var sw := board_diorama.get_enemy_hp_bar_world_rect(std_enemies[i])
				var s_tl := world_to_screen(sw.position)
				var s_br := world_to_screen(sw.end)
				rects.append(Rect2(s_tl, s_br - s_tl).abs().grow_individual(10.0, 10.0, 10.0, 8.0))
	return rects


func sync_juice_exclusion_rects() -> void:
	if juice == null:
		return
	juice.exclusion_rects = get_telemetry_exclusion_rects()
	var ceil_y := JuiceController.PLAYFIELD_MIN_Y
	var boss_r := get_boss_bar_rect()
	if boss_r.has_area():
		ceil_y = maxf(ceil_y, boss_r.end.y + 10.0)
	var toast_r := get_milestone_toast_rect()
	if toast_r.has_area():
		ceil_y = maxf(ceil_y, toast_r.end.y + 10.0)
	juice.callout_ceiling_y = ceil_y


func compute_overclock_badge_layout(sim_ref: SimEngine, dio: BoardDiorama, font_override: Font = null) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	if sim_ref == null or dio == null:
		return results
	var f: Font = font_override if font_override != null else ShiftwardTheme.get_font_bold()
	var tids: Array[int] = []
	for tid_v in sim_ref.towers.keys():
		var tid := int(tid_v)
		if float(sim_ref.towers[tid]["overclock_timer"]) > 0.0:
			tids.append(tid)
	if tids.is_empty():
		return results
	tids.sort()

	var lift_y := -148.0 if dio.xray_slices_enabled else -102.0
	var raw_items: Array[Dictionary] = []
	for tid in tids:
		var t: Dictionary = sim_ref.towers[tid]
		var mult_r := roundf(float(t["overclock_mult"]) * 10.0) / 10.0
		var is_path := String(t.get("deploy_slot", "HIGH")) == "PATH"
		var tp := world_to_screen(dio.cell_center_iso(int(t["cell_idx"]), not is_path))
		raw_items.append({ "pos": tp, "mult": mult_r })

	# Cluster adjacent towers sharing the same Overclock multiplier within 125px screen radius
	var visited := PackedByteArray()
	visited.resize(raw_items.size())
	var clusters: Array[Dictionary] = []
	for i in range(raw_items.size()):
		if visited[i] == 1:
			continue
		visited[i] = 1
		var queue: Array[int] = [i]
		var sum_p := Vector2.ZERO
		var mult_v := float(raw_items[i]["mult"])
		var cnt := 0
		while not queue.is_empty():
			var cur := int(queue.pop_front())
			var cp: Vector2 = raw_items[cur]["pos"]
			sum_p += cp
			cnt += 1
			for j in range(raw_items.size()):
				if visited[j] == 1:
					continue
				if is_equal_approx(float(raw_items[j]["mult"]), mult_v) and cp.distance_to(Vector2(raw_items[j]["pos"])) <= 125.0:
					visited[j] = 1
					queue.append(j)
		clusters.append({ "anchor": sum_p / float(cnt), "mult": mult_v, "count": cnt })

	var vp := get_viewport_rect().size
	if vp.x <= 100.0 or vp.y <= 100.0:
		vp = Vector2(1280.0, 720.0)
	var boss_r := get_boss_bar_rect()
	var toast_r := get_milestone_toast_rect()
	var spawn_r := get_spawn_plaque_rect()
	var core_r := get_core_plaque_rect()
	var static_avoids: Array[Rect2] = []
	if boss_r.has_area():
		static_avoids.append(boss_r.grow_individual(6.0, 6.0, 6.0, 12.0))
	if toast_r.has_area():
		static_avoids.append(toast_r.grow(6.0))
	if spawn_r.has_area():
		static_avoids.append(spawn_r.grow(6.0))
	if core_r.has_area():
		static_avoids.append(core_r.grow(6.0))

	var min_y_global := (boss_r.end.y + 12.0) if boss_r.has_area() else 52.0
	var max_y_global := vp.y - 196.0
	var placed_rects: Array[Rect2] = []
	var offsets: Array[Vector2] = [
		Vector2(0.0, 0.0),
		Vector2(0.0, -28.0),
		Vector2(62.0, 0.0),
		Vector2(-62.0, 0.0),
		Vector2(0.0, -56.0),
		Vector2(62.0, -28.0),
		Vector2(-62.0, -28.0),
		Vector2(108.0, 0.0),
		Vector2(-108.0, 0.0),
		Vector2(0.0, 28.0),
		Vector2(62.0, 28.0),
		Vector2(-62.0, 28.0),
		Vector2(108.0, -28.0),
		Vector2(-108.0, -28.0),
	]

	for cl in clusters:
		var text := "×%.1f" % float(cl["mult"])
		var sz := f.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, 9) if f != null else Vector2(26.0, 12.0)
		var pill_w := sz.x + 22.0
		var pill_h := sz.y + 9.0
		var half_w := pill_w * 0.5
		var half_h := pill_h * 0.5
		var anchor: Vector2 = cl["anchor"]
		var desired := anchor + Vector2(0.0, lift_y)
		var min_cy := min_y_global + half_h
		var max_cy := maxf(min_cy, max_y_global - half_h)
		desired.y = clampf(desired.y, min_cy, max_cy)
		if dio.xray_slices_enabled and spawn_r.has_area():
			var x_near_spawn := (desired.x + half_w + 6.0 >= spawn_r.position.x) and (desired.x - half_w - 6.0 <= spawn_r.end.x)
			if x_near_spawn and (desired.y + half_h > spawn_r.position.y - 6.0):
				desired.y = maxf(min_cy, spawn_r.position.y - 6.0 - half_h)

		var min_cx := 212.0 + half_w
		var max_cx := maxf(min_cx, vp.x - 16.0 - half_w)
		var best_center := Vector2(clampf(desired.x, min_cx, max_cx), clampf(desired.y, min_cy, max_cy))
		var best_pen := INF
		for off in offsets:
			var cand := Vector2(
				clampf(desired.x + off.x, min_cx, max_cx),
				clampf(desired.y + off.y, min_cy, max_cy)
			)
			var crect := Rect2(cand.x - half_w, cand.y - half_h, pill_w, pill_h)
			var pen := 0.0
			for ar in static_avoids:
				var inter := crect.intersection(ar)
				if inter.has_area():
					pen += inter.size.x * inter.size.y * 10.0 + 1000.0
			for pr in placed_rects:
				var pr_g := pr.grow(4.0)
				if crect.intersects(pr_g) or (absf(crect.get_center().y - pr.get_center().y) < 28.0 and absf(crect.get_center().x - pr.get_center().x) < pill_w + 4.0):
					var inter2 := crect.intersection(pr_g)
					pen += inter2.size.x * inter2.size.y * 4.0 + 400.0
			if pen == 0.0:
				best_center = cand
				best_pen = 0.0
				break
			if pen < best_pen:
				best_pen = pen
				best_center = cand
		var final_rect := Rect2(best_center.x - half_w, best_center.y - half_h, pill_w, pill_h)
		placed_rects.append(final_rect)
		results.append({ "center": best_center, "text": text, "rect": final_rect, "count": int(cl["count"]) })
	return results


func is_cutin_blocking_toast() -> bool:
	return (cutin_banner != null and cutin_banner.visible) or _cutin_cooldown_timer > 0.0


func enqueue_toast(msg: String, accent: Color = Color("#FFE28A"), duration: float = MILESTONE_TOAST_DURATION) -> void:
	var clean_msg := msg.strip_edges()
	if clean_msg == "":
		return
	if not _active_toast.is_empty() and String(_active_toast.get("text", "")) == clean_msg:
		return
	for item in _toast_queue:
		if String(item.get("text", "")) == clean_msg:
			return
	while _toast_queue.size() >= MAX_TOAST_QUEUE:
		_toast_queue.pop_front()
	_toast_queue.append({
		"text": clean_msg,
		"accent": accent,
		"duration": maxf(0.4, duration),
	})
	_sync_milestone_toast(0.0)


func clear_toasts() -> void:
	_toast_queue.clear()
	_active_toast = {}
	_toast_age = 0.0
	_cutin_cooldown_timer = 0.0
	if _milestone_toast_panel != null:
		_milestone_toast_panel.visible = false
		_milestone_toast_panel.modulate.a = 1.0


func _layout_milestone_toast_panel() -> void:
	if _milestone_toast_panel == null:
		return
	var vp_w := get_viewport_rect().size.x
	if vp_w <= 100.0:
		vp_w = 1280.0
	var boss_r := get_boss_bar_rect()
	var top_y := maxf(92.0, boss_r.end.y + 10.0) if boss_r.has_area() else 92.0
	var min_sz := _milestone_toast_panel.get_combined_minimum_size()
	_milestone_toast_panel.size = min_sz
	_milestone_toast_panel.position = Vector2(roundf((vp_w - min_sz.x) * 0.5), roundf(top_y))


func _sync_milestone_toast(real_dt: float) -> void:
	if _milestone_toast_panel == null or _milestone_toast_lbl == null:
		return
	if cutin_banner != null and cutin_banner.visible:
		_cutin_cooldown_timer = CUTIN_TOAST_DEFER_SEC
		_milestone_toast_panel.visible = false
		_milestone_toast_panel.modulate.a = 0.0
		return
	if _cutin_cooldown_timer > 0.0:
		_cutin_cooldown_timer = maxf(0.0, _cutin_cooldown_timer - maxf(0.0, real_dt))
		if _cutin_cooldown_timer > 0.0:
			_milestone_toast_panel.visible = false
			_milestone_toast_panel.modulate.a = 0.0
			return
	if overlays != null and overlays.visible:
		_milestone_toast_panel.visible = false
		return

	if _active_toast.is_empty() and not _toast_queue.is_empty():
		_active_toast = _toast_queue.pop_front()
		_toast_age = 0.0
		var accent: Color = _active_toast.get("accent", Color("#FFE28A"))
		_milestone_toast_lbl.text = String(_active_toast.get("text", ""))
		_milestone_toast_lbl.add_theme_color_override("font_color", accent)
		if _milestone_toast_pip != null:
			_milestone_toast_pip.color = accent
		_milestone_toast_panel.visible = true
		_layout_milestone_toast_panel()

	if not _active_toast.is_empty():
		_toast_age += maxf(0.0, real_dt)
		var dur := float(_active_toast.get("duration", MILESTONE_TOAST_DURATION))
		if _toast_age >= dur:
			_active_toast = {}
			_toast_age = 0.0
			_milestone_toast_panel.visible = false
			_milestone_toast_panel.modulate.a = 1.0
			if not _toast_queue.is_empty():
				_sync_milestone_toast(0.0)
			return
		var fade_in := clampf(_toast_age / 0.16, 0.0, 1.0)
		var fade_out := clampf((dur - _toast_age) / 0.30, 0.0, 1.0)
		_milestone_toast_panel.visible = true
		_milestone_toast_panel.modulate.a = minf(fade_in, fade_out)
		_layout_milestone_toast_panel()
	else:
		_milestone_toast_panel.visible = false


func _notify_milestones(newly_unlocked: Array[String]) -> void:
	if newly_unlocked.is_empty():
		return
	AudioManager.play_sfx("ssr_reveal", "SFX_Combo", 0.5, 1.05)
	for mid in newly_unlocked:
		var mname := Loc.t(mid + "_name")
		var msg := Loc.tf("milestone_unlocked_toast", [mname])
		enqueue_toast(msg, Color("#FFE28A"), MILESTONE_TOAST_DURATION)
		_push_log_key("milestone_unlocked_toast", [{ "key": mid + "_name" }], "#FFE28A", true)


func _can_grab_gameplay_focus(ctrl: Control) -> bool:
	if ctrl == null or not is_instance_valid(ctrl) or not ctrl.is_inside_tree():
		return false
	if not ctrl.is_visible_in_tree():
		return false
	if ctrl.focus_mode == Control.FOCUS_NONE:
		return false
	if ctrl is BaseButton and (ctrl as BaseButton).disabled:
		return false
	var ancestor: Node = ctrl
	while ancestor != null:
		if ancestor is Control and (ancestor as Control).focus_behavior_recursive == Control.FOCUS_BEHAVIOR_DISABLED:
			return false
		ancestor = ancestor.get_parent()
	return true


func _grab_initial_gameplay_focus() -> void:
	if _hud_root == null or not _hud_root.visible or (overlays != null and overlays.visible):
		return
	var candidates: Array[Control] = [_btn_start_wave]
	if not _card_widgets.is_empty():
		candidates.append(_card_widgets[0])
	candidates.append_array([
		_btn_pause,
		_btn_field_guide,
		_btn_menu_hud,
		_btn_binder_hud,
		_btn_xray_slices,
		_btn_speed_1,
		_btn_lang,
	])
	for cand in candidates:
		if _can_grab_gameplay_focus(cand):
			cand.grab_focus()
			return


func enter_gameplay_from_title() -> void:
	_clear_run_autosave()
	overlays.current_run_seed = _run_seed
	overlays.hide_overlay()
	_hud_root.visible = true
	_set_hud_modal_locked(false)
	_paused = false
	board_diorama.title_showcase_mode = false
	board_diorama.xray_slices_enabled = false
	_update_world_camera_framing(true)
	_wave_roster_pinned = false
	_wave_chip_hovered = false
	_sync_wave_roster_visibility()
	_hide_inspector_popover()
	_sync_overlay_setting_labels()
	_grab_initial_gameplay_focus()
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
		push_warning("SHIFTWARD: Autosave failed schema restore; preserving save files for recovery.")
		_refresh_title_save_summary()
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
	_update_world_camera_framing(true)
	_clear_board_preview()
	_wave_roster_pinned = false
	_wave_chip_hovered = false
	_sync_wave_roster_visibility()
	_log_expanded = false
	_sync_combat_log_drawer()
	juice.reset_all()
	clear_toasts()
	_last_oc_badge_rects.clear()
	if cutin_banner != null:
		cutin_banner.reset_cutin()
	_selected_card_uid = -1
	_select_tower(-1)
	_dragging_card_uid = -1
	_drag_in_shift_zone = false
	_end_screen_shown = false
	_paused = false
	_sim_accum = 0.0
	_camera_zoom = 1.0
	_camera_zoom_target = 1.0
	_sync_camera_controls_ui()
	_parallax_cur = Vector2.ZERO
	_parallax_target = Vector2.ZERO
	_bark_seen_deploys.clear()
	_bark_cooldown_timer = 0.0
	clear_legend_bark()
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
		_grab_initial_gameplay_focus()
	AudioManager.play_sfx("wave_start_drum", "SFX_Tactile", -1.5, 1.05)
	_push_log_key("log_wave_prep_ready", [sim.wave_index])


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
	_hide_inspector_popover()
	_clear_board_preview()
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
	if _shader_prewarm_root != null and is_instance_valid(_shader_prewarm_root):
		_shader_prewarm_root.queue_free()
	_shader_prewarm_root = null
	_hand_pos_vel.clear()
	_hand_rot_vel.clear()
	_hand_sc_vel.clear()
	_known_hand_uids.clear()
	_drag_vel_smooth = Vector2.ZERO
	_flush_pending_user_prefs()
	if _world_display != null:
		_world_display.position = Vector2.ZERO
		_world_display.rotation = 0.0
		_world_display.scale = Vector2.ONE
	if _screen_overlay != null:
		_screen_overlay.position = Vector2.ZERO
		_screen_overlay.rotation = 0.0
		_screen_overlay.scale = Vector2.ONE
	_cam_zoom = 1.0
	_camera_zoom = 1.0
	_camera_zoom_target = 1.0
	_parallax_cur = Vector2.ZERO
	_parallax_target = Vector2.ZERO
	_cam_pan = Vector2.ZERO
	clear_toasts()
	_last_oc_badge_rects.clear()
	if juice != null:
		juice.reset_all()
	if cutin_banner != null:
		cutin_banner.reset_cutin()


func _close_pause_menu() -> void:
	_flush_pending_user_prefs()
	overlays.hide_overlay()
	_set_hud_modal_locked(false)
	_paused = false
	_grab_initial_gameplay_focus()


func _close_hud_modal_restore_pause() -> void:
	overlays.hide_overlay()
	_set_hud_modal_locked(false)
	_paused = _was_paused_before_overlay
	if overlays == null or not overlays.visible:
		_grab_initial_gameplay_focus()


func _on_return_to_title() -> void:
	_flush_pending_user_prefs()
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
	_clear_board_preview()
	_hand_pos_vel.clear()
	_hand_rot_vel.clear()
	_hand_sc_vel.clear()
	_known_hand_uids.clear()
	_drag_vel_smooth = Vector2.ZERO
	_hand_layout_snapped = false
	juice.reset_all()
	clear_toasts()
	_last_oc_badge_rects.clear()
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
	_camera_zoom = 1.0
	_camera_zoom_target = 1.0
	_sync_camera_controls_ui()
	_parallax_cur = Vector2.ZERO
	_parallax_target = Vector2.ZERO
	_bark_seen_deploys.clear()
	_bark_cooldown_timer = 0.0
	clear_legend_bark()
	_combat_log_lines.clear()
	_wave_roster_pinned = false
	_wave_chip_hovered = false
	_sync_wave_roster_visibility()
	_log_expanded = false
	_sync_combat_log_drawer()
	_refresh_log_displays()
	_tut_step = 0 if _tut_enabled else 2
	_tut_slowmo_nudge = false
	_btn_skip_tut.visible = _tut_enabled

	_push_log_key("log_bastion_ready")
	_rebuild_hand_widgets()
	_update_hand_layout(0.0, true)
	_sync_tutorial_highlights()
	_sync_overlay_setting_labels()
	_refresh_all_hud()
	_set_speed(_speed_mult)
	_set_default_inspector()

	if show_title:
		_refresh_title_save_summary()
		_sync_overlay_setting_labels()
		_hud_root.visible = false
		board_diorama.title_showcase_mode = true
		_update_world_camera_framing(true)
		overlays.show_title_screen()
		_set_hud_modal_locked(true)
		# Give the live Title Diorama a gentle opening breeze wind eye!
		board_diorama.spawn_wind_eye(Vector2(266.0, 178.0), 145.0, 0.85, 1.6)
	else:
		overlays.current_run_seed = _run_seed
		_hud_root.visible = true
		board_diorama.title_showcase_mode = false
		_update_world_camera_framing(true)
		overlays.hide_overlay()
		_set_hud_modal_locked(false)
		_grab_initial_gameplay_focus()


func _process(delta: float) -> void:
	_tick_shader_prewarm()
	if _capture_mode != "":
		_tick_capture_driver(delta)

	var now_usec := Time.get_ticks_usec()
	var cam_dt := delta
	if _capture_mode == "":
		if _last_proc_tick_usec == 0:
			_last_proc_tick_usec = now_usec
		cam_dt = clampf(float(now_usec - _last_proc_tick_usec) / 1_000_000.0, 0.0, 0.1)
	_last_proc_tick_usec = now_usec

	if _prefs_save_pending and now_usec >= _prefs_save_due_usec:
		_flush_pending_user_prefs()

	_decal_cooldown = maxf(0.0, _decal_cooldown - delta)
	_hover_sfx_cooldown = maxf(0.0, _hover_sfx_cooldown - cam_dt)

	# Smooth tactical player zoom (0.94..1.28) + transient impact juice zoom + 2.5D parallax
	_camera_zoom = lerpf(_camera_zoom, _camera_zoom_target, 1.0 - exp(-14.0 * cam_dt))
	if absf(_camera_zoom - _camera_zoom_target) <= 0.0002:
		_camera_zoom = _camera_zoom_target

	var target_juice_zoom := 1.0
	if not juice.reduce_camera_motion:
		target_juice_zoom = 1.0 + clampf(juice.zoom_offset * (juice.shake_strength if juice.shake_enabled else 0.0), 0.0, JuiceController.ZOOM_OFFSET_MAX)
	_cam_zoom = lerpf(_cam_zoom, target_juice_zoom, 1.0 - exp(-18.0 * cam_dt))
	if absf(_cam_zoom - 1.0) <= 0.0001 and absf(target_juice_zoom - 1.0) <= 0.0001:
		_cam_zoom = 1.0

	var vp_sz := get_viewport_rect().size
	if juice.shake_enabled and juice.shake_strength > 0.0 and not juice.reduce_camera_motion and _capture_mode == "" and vp_sz.x > 1.0 and vp_sz.y > 1.0:
		var m_norm := ((get_viewport().get_mouse_position() / vp_sz) - Vector2(0.5, 0.5)) * 2.0
		_parallax_target = Vector2(clampf(m_norm.x, -1.0, 1.0) * -6.8, clampf(m_norm.y, -1.0, 1.0) * -4.2)
	else:
		_parallax_target = Vector2.ZERO
	_parallax_cur = _parallax_cur.lerp(_parallax_target, 1.0 - exp(-8.0 * cam_dt))
	if board_diorama != null:
		board_diorama.set_camera_parallax(_parallax_cur)

	var player_total_zoom := _get_player_total_zoom()
	if _world_viewport != null:
		var vc := Vector2(float(_world_viewport.size.x), float(_world_viewport.size.y)) * 0.5
		var total_s := player_total_zoom * _world_render_scale
		_world_viewport.canvas_transform = Transform2D(
			Vector2(total_s, 0.0),
			Vector2(0.0, total_s),
			vc - (_world_logical_size * 0.5) * total_s
		)
	var max_pan := _world_display.size * maxf(0.0, (_cam_zoom - 1.0) * 0.5)
	_cam_pan = Vector2(
		clampf(_cam_pan.x, -max_pan.x, max_pan.x),
		clampf(_cam_pan.y, -max_pan.y, max_pan.y)
	)
	var clamped_shake := juice.shake_offset.clamp(Vector2(-14.0, -10.0), Vector2(14.0, 10.0))
	var shake_add := Vector2(roundf(clamped_shake.x), roundf(clamped_shake.y))
	var juice_scale_vec := Vector2.ONE if is_equal_approx(_cam_zoom, 1.0) else Vector2.ONE * _cam_zoom
	var cam_rot := 0.0 if juice.reduce_camera_motion else juice.shake_roll
	var cam_center := _world_display.size * 0.5
	if cam_center.x <= 1.0 or cam_center.y <= 1.0:
		cam_center = vp_sz * 0.5
	_world_display.pivot_offset = cam_center
	_world_display.scale = juice_scale_vec
	_world_display.rotation = cam_rot
	_world_display.position = _cam_pan + shake_add
	# Screen overlay already applies player_total_zoom via world_to_screen(); layer ONLY transient juice scale/rot/shake!
	_screen_overlay.rotation = cam_rot
	_screen_overlay.scale = juice_scale_vec
	if is_equal_approx(cam_rot, 0.0) and juice_scale_vec == Vector2.ONE and _cam_pan == Vector2.ZERO and shake_add == Vector2.ZERO:
		_screen_overlay.position = Vector2.ZERO
	else:
		_screen_overlay.position = cam_center + _cam_pan + shake_add - (cam_center * juice_scale_vec).rotated(cam_rot)
	juice.position = _cam_pan + shake_add

	var modal_active := overlays.visible
	# Keep periodic ambient gust flowing across the Title Screen meadow & stream!
	if overlays.current_screen == OverlaysUI.ScreenId.TITLE:
		_title_wind_timer += delta
		if _title_wind_timer >= 2.8:
			_title_wind_timer = 0.0
			board_diorama.spawn_wind_eye(Vector2(randf_range(190.0, 410.0), randf_range(110.0, 235.0)), 130.0, 0.78, 1.5)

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

	# Real Quality Scaling: bypass fullscreen Post-Process completely on LOW preset for genuine WebGL2 speedup!
	if _world_display != null and _world_viewport != null and board_diorama != null:
		var want_post := (_graphics_quality >= 1)
		if want_post:
			if _world_display.material != _world_post_mat:
				_world_display.material = _world_post_mat
			if _world_post_mat != null:
				var lws := _world_logical_size
				var pws := Vector2(maxf(64.0, float(_world_viewport.size.x)), maxf(64.0, float(_world_viewport.size.y)))
				var bc_world := board_diorama.get_board_origin() + Vector2(0.0, 3.0 * board_diorama._cur_tile_h)
				var vc_w := lws * 0.5
				var bc_zoomed := vc_w + (bc_world - vc_w) * player_total_zoom
				var rad_x := (BoardDiorama.TILE_W * 3.25 * player_total_zoom) / lws.x
				var rad_y := (board_diorama._cur_tile_h * 3.35 * player_total_zoom) / lws.y
				_world_post_mat.set_shader_parameter("tex_size", pws)
				_world_post_mat.set_shader_parameter("board_center_uv", bc_zoomed / lws)
				_world_post_mat.set_shader_parameter("board_radii_uv", Vector2(maxf(0.18, rad_x), maxf(0.16, rad_y)))
				var dof_q := 0.0 if (juice.reduce_camera_motion or _graphics_quality <= 1) else 0.42
				var bloom_q := 0.14 if juice.reduce_flashing else (0.26 if _graphics_quality == 1 else 0.36)
				_world_post_mat.set_shader_parameter("dof_strength", dof_q)
				_world_post_mat.set_shader_parameter("bloom_strength", bloom_q)
				_world_post_mat.set_shader_parameter("wave_mood", board_diorama._current_wave_mood)
		else:
			if _world_display.material != null:
				_world_display.material = null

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
				_push_log_key("log_tut_shift")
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
	_sync_milestone_toast(cam_dt)
	_sync_legend_bark_toast(cam_dt)
	sync_juice_exclusion_rects()
	_update_hand_layout(cam_dt)
	_refresh_all_hud()


func _consume_sim_events() -> void:
	sync_juice_exclusion_rects()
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
				var dep_c := Board6x6.from_idx(c_idx)
				_push_log_key("log_deployed", [d_name, dep_c.y + 1, dep_c.x + 1])
				trigger_legend_bark(d_id, "deploy")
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
				_push_log_key("log_awakened", [int(ev["level"])])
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
				_push_log_key("log_spell_row_blast", [int(ev["hits"])])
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
					_push_log_key("log_spell_overdrive", [int(ev.get("extended", 0))])
				elif etype == "spell_detonate":
					_push_log_key("log_spell_detonate", [int(ev.get("hits", 0))])
				elif etype == "spell_cool_axes":
					_push_log_key("log_spell_cool_axes_e" if bool(ev.get("bonus_energy", false)) else "log_spell_cool_axes")
				else:
					var sp_cid := "C06" if etype == "spell_surge" else ("C08" if etype == "spell_draw" else "")
					if sp_cid != "" and sim.card_defs.has(sp_cid):
						_push_log_key("log_spell_cast", [{ "card_id": sp_cid }])
					else:
						_push_log_key("log_spell_cast", [etype.replace("spell_", "").to_upper()])
				need_hand_rebuild = true
			"slab_shifted":
				var remap: Dictionary = ev["cell_remap"]
				var is_pivot := int(ev["kind"]) == SlabShiftEngine.ShiftKind.PIVOT_2X2
				board_diorama.notify_shift_executed(remap, is_pivot)
				board_diorama.notify_slab_shift_vfx(remap.values(), is_pivot)
				AudioManager.play_sfx("slab_pivot_gear" if is_pivot else "slab_slide_heavy", "SFX_Tactile", 0.5)
				var board_center_screen := world_to_screen(board_diorama.grid_to_iso(3.0, 3.0, 1.5))
				juice.feedback(
					JuiceController.FeedbackTier.MEDIUM,
					board_center_screen,
					COL_TEAL,
					{ "trauma": 0.30, "skip_hit_stop": true, "particles": 8 }
				)
				_push_log_key("log_shifted", [{ "key": "vec_pivot" if is_pivot else "vec_row" }])
				if _tut_step == 1:
					_tut_step = 2
					_tut_slowmo_nudge = false
					_btn_skip_tut.visible = false
					_sync_tutorial_highlights()
				need_hand_rebuild = true
			"overclock_cutin":
				clear_legend_bark()
				if cutin_banner != null:
					var oc_lid := String(ev.get("legend_id", ""))
					var oc_bark := _get_bark_line(oc_lid, "overclock")
					cutin_banner.trigger_cutin(ev, oc_bark)
					sync_juice_exclusion_rects()
					if juice != null:
						juice.nudge_popups_clear_of_rects(cutin_banner.get_active_exclusion_rects())
				juice.begin_cutin_freeze(OverclockCutIn.TOTAL_DURATION, JuiceController.DEFAULT_CUTIN_SLOW)
			"enemy_spawned":
				if bool(ev.get("is_boss", false)) and not _bark_seen_deploys.has("boss_spawn"):
					_bark_seen_deploys["boss_spawn"] = true
					trigger_legend_bark("boss_anchor_brute", "spawn", true)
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
				_push_log_key("log_vanguard_drag", [cnt])
				_evaluate_live_milestones()
			"legend_retreated":
				var c_idx := int(ev["cell_idx"])
				var sp := world_to_screen(board_diorama.cell_center_iso(c_idx, false))
				if _selected_tower_id == int(ev.get("tower_id", -1)):
					_select_tower(-1)
				juice.spawn_popup(sp + Vector2(0, -34), Loc.t("call_retreated_discard"), Color("#FCA5A5"), 1.05, 30.0, 1.0)
				var r_id := String(ev["def_id"])
				_push_log_key("log_retreated", [String(sim.tower_defs.get(r_id, {}).get("name", r_id))])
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
					var ci_int := int(ci)
					center_sum += board_diorama.cell_center_iso(ci_int, true)
					var oc_tid := int(sim.board.tower_ids[ci_int])
					if oc_tid != -1 and sim.towers.has(oc_tid):
						var oc_t: Dictionary = sim.towers[oc_tid]
						var cc := Board6x6.from_idx(ci_int)
						var cfx := float(cc.x) + 0.5
						var cfy := float(cc.y) + 0.5
						var tfx := cfx + 0.85
						var tfy := cfy + 0.15
						var best_d := 999.0
						for en in sim.enemies:
							if not bool(en["alive"]):
								continue
							var dx_e := float(en["fx"]) - cfx
							var dy_e := float(en["fy"]) - cfy
							var d2 := dx_e * dx_e + dy_e * dy_e
							if d2 < best_d:
								best_d = d2
								tfx = float(en["fx"])
								tfy = float(en["fy"])
						board_diorama.notify_element_attack_vfx(String(oc_t.get("tag", "KINETIC")), cfx, cfy, tfx, tfy)
				var oc_screen_pos := get_viewport_rect().size * 0.5
				if oc_cells.size() > 0:
					oc_screen_pos = world_to_screen(center_sum / float(oc_cells.size()))
				AudioManager.duck_bgm(0.55, -7.5)
				juice.feedback(JuiceController.FeedbackTier.LARGE, oc_screen_pos, Color(1.0, 0.85, 0.30), { "skip_if_active": true })
				var cutin_showing := cutin_banner != null and cutin_banner.visible
				juice.record_overclock_streak(oc_screen_pos + Vector2(0, -64), mult, not cutin_showing)
				AudioManager.play_overclock_chime(maxi(0, oc_cells.size() - 3))
				_push_log_key("log_overclock", [mult])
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
				var hit_tag := String(ev.get("tag", "KINETIC"))
				if not is_dot:
					var kb_dir := _compute_enemy_knockback_dir(efx, efy)
					board_diorama.notify_enemy_hit(int(ev["enemy_id"]), kb_dir, is_crit or is_oc, hit_tag)
				var spawn_avoid := get_spawn_plaque_rect()
				var eid_key := int(ev.get("enemy_id", -1))
				if eid_key < 0:
					eid_key = 100000 + clampi(int(floor(efx * 2.0)), 0, 15) + clampi(int(floor(efy * 2.0)), 0, 15) * 16
				if is_crit:
					AudioManager.play_sfx("overclock_chime", "SFX_Combat", -6.0, 1.55, 0.05)
					juice.feedback(JuiceController.FeedbackTier.SMALL, hit_screen_pos, Color("#FFE28A"), { "trauma": 0.08, "particles": 4 })
					juice.spawn_damage_popup(eid_key, hit_screen_pos, dmg, Color("#FFE28A"), true, is_oc, spawn_avoid, true)
				elif is_oc:
					juice.spawn_damage_popup(eid_key, hit_screen_pos, dmg, ShiftwardTheme.COL_AMBER_LIGHT, false, true, spawn_avoid, true)
				elif not is_dot and dmg >= 8:
					juice.spawn_damage_popup(eid_key, hit_screen_pos, dmg, Color("#FFB366"), false, false, spawn_avoid, false)
			"enemy_killed":
				var efx := float(ev["fx"])
				var efy := float(ev["fy"])
				var wp := board_diorama.grid_to_iso(efx, efy, 4.0)
				var sp := world_to_screen(wp)
				var is_boss := bool(ev.get("is_boss", false))
				var raw_ecol: Variant = ev.get("color", "#D63442")
				var shatter_col := COL_AMBER if is_boss else (raw_ecol as Color if (raw_ecol is Color) else Color(String(raw_ecol)))
				board_diorama.notify_enemy_death(int(ev["enemy_id"]), efx, efy, COL_AMBER if is_boss else COL_DANGER, is_boss)
				board_diorama.notify_enemy_shatter(efx, efy, shatter_col, is_boss)
				if is_boss:
					board_diorama.spawn_wind_eye(wp, 168.0, 1.35, 1.1)
					juice.feedback(JuiceController.FeedbackTier.LARGE, sp, COL_AMBER)
					AudioManager.duck_bgm(0.75, -8.5)
					juice.spawn_big_callout(Vector2(get_viewport_rect().size.x * 0.5, 175.0), Loc.t("call_boss_shattered"), ShiftwardTheme.COL_AMBER_LIGHT, 1.45, 36.0, 1.5, true)
					_evaluate_live_milestones(true)
				else:
					juice.feedback(JuiceController.FeedbackTier.SMALL, sp, COL_DANGER, { "trauma": 0.10, "particles": 4 })
				if bool(ev.get("gained_shift", false)):
					var shift_popup_pos := Vector2(140.0, get_viewport_rect().size.y - 190.0)
					if _lbl_shifts != null and _lbl_shifts.is_visible_in_tree():
						var srect := _lbl_shifts.get_global_rect()
						var dock_top := _bottom_dock.get_global_rect().position.y if _bottom_dock != null else (get_viewport_rect().size.y - 168.0)
						shift_popup_pos = Vector2(srect.get_center().x, minf(srect.position.y - 14.0, dock_top - 14.0))
					juice.spawn_popup(shift_popup_pos, Loc.t("call_shift_charge"), COL_TEAL, 1.12, 30.0, 1.1, true, true)
					AudioManager.play_sfx("card_morph_shift", "SFX_Tactile", 0.0, 1.25)
				AudioManager.play_sfx("enemy_shatter", "SFX_Combat", -2.5)
			"tower_fired":
				var tid := int(ev["tower_id"])
				board_diorama.notify_tower_recoil(tid)
				var tag := String(ev["tag"])
				var fire_cell := int(ev.get("cell_idx", -1))
				var fcc := Board6x6.from_idx(fire_cell) if (fire_cell >= 0 and fire_cell < Board6x6.CELL_COUNT) else Vector2i(2, 2)
				var from_fx := float(fcc.x) + 0.5
				var from_fy := float(fcc.y) + 0.5
				var to_fx := from_fx + 0.75
				var to_fy := from_fy
				var chain_pts: Array = []
				var found_proj := false
				for p in sim.projectiles:
					if int(p.get("tower_id", -1)) != tid or float(p.get("t", 1.0)) > 0.04:
						continue
					if not found_proj:
						from_fx = float(p["x0"])
						from_fy = float(p["y0"])
						to_fx = float(p["x1"])
						to_fy = float(p["y1"])
						found_proj = true
					else:
						chain_pts.append(Vector2(float(p["x1"]), float(p["y1"])))
				if not found_proj:
					var best_pd := 999.0
					for en in sim.enemies:
						if not bool(en["alive"]):
							continue
						var pdx := float(en["fx"]) - from_fx
						var pdy := float(en["fy"]) - from_fy
						var pd2 := pdx * pdx + pdy * pdy
						if pd2 < best_pd:
							best_pd = pd2
							to_fx = float(en["fx"])
							to_fy = float(en["fy"])
				board_diorama.notify_element_attack_vfx(tag, from_fx, from_fy, to_fx, to_fy, chain_pts)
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
				_push_log_key("boss_telegraph_warn", [r], "#E63946", true)
				trigger_legend_bark("boss_anchor_brute", "phase_lock_50", true)
			"boss_row_locked":
				var r := int(ev["row"])
				var rp := board_diorama.grid_to_iso(3.0, float(r) + 0.5, 2.0)
				var row_screen_pos := world_to_screen(rp)
				board_diorama.spawn_wind_eye(rp, 146.0, 1.2, 0.95)
				juice.feedback(
					JuiceController.FeedbackTier.LARGE,
					row_screen_pos,
					COL_DANGER,
					{ "trauma": 0.68, "hit_stop": 0.09, "particles": 18 }
				)
				AudioManager.play_sfx("slab_lock_clunk", "SFX_Tactile", 2.0, 0.65)
				enqueue_toast(Loc.tf("toast_row_locked", [r]), COL_DANGER, SYSTEM_TOAST_DURATION)
				_push_log_key("log_boss_locked", [r])
			"core_damaged":
				var gate_pos := world_to_screen(board_diorama.cell_center_iso(Board6x6.to_idx(5, 2), false))
				var core_r := get_core_plaque_rect()
				var core_alert_pos := Vector2(core_r.get_center().x, core_r.position.y - 40.0)
				juice.trigger_danger_flash(0.95)
				juice.feedback(
					JuiceController.FeedbackTier.MEDIUM,
					gate_pos,
					COL_DANGER,
					{ "trauma": 0.50, "hit_stop": 0.06, "particles": 14 }
				)
				AudioManager.play_sfx("core_hit_gong", "SFX_Tactile", 1.0)
				juice.spawn_popup(core_alert_pos, Loc.tf("call_core_hp_loss", [int(ev["damage"])]), COL_DANGER, 1.25, 24.0, 1.0, true, false)
				_push_log_key("log_core_hit", [int(ev["damage"]), int(ev["core_hp"]), sim.max_core_hp])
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
					_push_log_key("log_r05_proc" if bool(ev.get("drew", true)) else "log_r05_proc_energy_only")
					need_hand_rebuild = true
				elif rid_t == "R07":
					_push_log_key("log_r07_proc", [int(ev.get("hits", 1))])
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
				_bark_seen_deploys.erase("boss_spawn")
				_cancel_card_selection()
				AudioManager.play_sfx("card_draw", "SFX_Tactile", -1.0)
				_push_log_key("log_wave_prep_ready", [int(ev["wave"])])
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
			_push_log_key("log_quick_flip", [{ "key": "dir_right_lbl" if _shift_dir_flip > 0 else "dir_left_lbl" }])
		get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed(&"camera_zoom_in", false):
		_adjust_camera_zoom(0.10)
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"camera_zoom_out", false):
		_adjust_camera_zoom(-0.10)
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"camera_zoom_reset", false):
		_set_camera_zoom(1.0)
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"camera_toggle_pitch", false) and board_diorama != null:
		_on_cycle_camera_pitch_pressed()
		get_viewport().set_input_as_handled()
		return

	if event is InputEventMouseMotion:
		_handle_board_hover(event.position)

	elif event is InputEventMouseButton:
		var in_board_playfield := not _is_point_over_hud_chrome(event.position)
		if event.pressed and in_board_playfield and not _wave_roster_pinned and not _log_expanded:
			if event.button_index == MOUSE_BUTTON_WHEEL_UP:
				_adjust_camera_zoom(0.08)
				get_viewport().set_input_as_handled()
				return
			elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				_adjust_camera_zoom(-0.08)
				get_viewport().set_input_as_handled()
				return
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


func _is_point_over_hud_chrome(screen_pos: Vector2) -> bool:
	var panels: Array[Control] = [
		_top_bar,
		_bottom_dock,
		_wave_chip_panel,
		_synergy_panel,
		_wave_roster_popover,
		_legend_action_pill,
		_cam_control_pill,
		_log_ticker_panel,
		_log_expanded_panel,
	]
	for p in panels:
		if p != null and p.is_visible_in_tree() and p.get_global_rect().has_point(screen_pos):
			return true
	return false


func _find_hovered_enemy(world_pos: Vector2) -> Dictionary:
	if sim == null or board_diorama == null:
		return {}
	var best: Dictionary = {}
	var best_d := 20.0
	for e in sim.enemies:
		if not bool(e.get("alive", false)):
			continue
		var ep := board_diorama.grid_to_iso(float(e["fx"]), float(e["fy"]), 6.0)
		var d := world_pos.distance_to(ep)
		if d < best_d:
			best_d = d
			best = e
	return best


func _handle_board_hover(mouse_screen_pos: Vector2) -> void:
	var active_uid := _dragging_card_uid if _dragging_card_uid != -1 else _selected_card_uid
	_active_pointer_screen = mouse_screen_pos
	if active_uid == -1 and _is_point_over_hud_chrome(mouse_screen_pos):
		_clear_board_preview(true)
		if _inspector_kind in ["CELL", "TOWER", "ENEMY"]:
			_hide_inspector_popover()
		return
	var world_pos := screen_to_world(mouse_screen_pos)
	var hit := board_diorama.screen_to_hit(world_pos)
	var htype := String(hit["type"])

	board_diorama.hover_cell = int(hit["cell_idx"]) if htype == "CELL" else -1
	board_diorama.hover_rail_row = int(hit["row"]) if htype == "RAIL" else -1
	board_diorama.hover_rail_dir = int(hit["dir"]) if htype == "RAIL" else 0
	board_diorama.hover_pivot = Vector2i(hit["pivot"]) if htype == "PIVOT" else Vector2i(-1, -1)

	if active_uid != -1:
		_hide_inspector_popover()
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
		_clear_board_preview(false)
		var hov_enemy := _find_hovered_enemy(world_pos)
		if not hov_enemy.is_empty():
			_inspect_enemy(hov_enemy)
		elif htype == "CELL":
			_inspect_cell(int(hit["cell_idx"]))
		elif _inspector_kind in ["CELL", "TOWER", "ENEMY"]:
			_hide_inspector_popover()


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


func _clear_board_preview(clear_hover: bool = true) -> void:
	if board_diorama == null:
		return
	if clear_hover:
		board_diorama.hover_rail_row = -1
		board_diorama.hover_rail_dir = 0
		board_diorama.hover_pivot = Vector2i(-1, -1)
		board_diorama.hover_cell = -1
	board_diorama.active_card_dragging = false
	board_diorama.active_card_def = {}
	board_diorama.active_card_is_shift_mode = false
	board_diorama.shift_preview = {}
	board_diorama.build_preview_ok = false
	board_diorama.build_preview_merge = false
	board_diorama.build_preview_reason = ""
	_drag_in_shift_zone = false
	_last_shift_zone_sound = false
	if clear_hover:
		board_diorama.queue_redraw()
		if board_diorama._overlay_draw_node != null:
			board_diorama._overlay_draw_node.queue_redraw()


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

func _step_spring_float(cur: float, target: float, vel: float, stiffness: float, damping: float, dt: float) -> Vector2:
	var sdt := clampf(dt, 0.0, 0.033)
	var acc := (target - cur) * stiffness - vel * damping
	var nvel := vel + acc * sdt
	var ncur := cur + nvel * sdt
	if absf(target - ncur) < 0.04 and absf(nvel) < 0.18:
		return Vector2(target, 0.0)
	return Vector2(ncur, nvel)


func _step_spring_vec2(cur: Vector2, target: Vector2, vel: Vector2, stiffness: float, damping: float, dt: float) -> Array:
	var sx := _step_spring_float(cur.x, target.x, vel.x, stiffness, damping, dt)
	var sy := _step_spring_float(cur.y, target.y, vel.y, stiffness, damping, dt)
	return [Vector2(sx.x, sy.x), Vector2(sx.y, sy.y)]


func _rebuild_hand_widgets() -> void:
	# Preserve existing widget transforms so surviving cards rearrange smoothly instead of teleporting!
	var prev_state: Dictionary = {}
	for w in _card_widgets:
		if w != null and is_instance_valid(w):
			prev_state[w.card_uid] = { "pos": w.position, "rot": w.rotation_degrees, "sc": w.scale }
			w.queue_free()
	_card_widgets.clear()

	var next_uids: Dictionary = {}
	var reduce_m := juice.reduce_camera_motion if juice != null else false
	var animate_draw := _hand_layout_snapped and not reduce_m and _capture_mode == "" and DisplayServer.get_name() != "headless"
	var newly_drawn_idx := 0
	for c in sim.deck.hand:
		var uid := int(c["uid"])
		var cid := String(c["id"])
		var cdef: Dictionary = sim.card_defs[cid]
		var ldef: Dictionary = sim.legend_defs.get(cid, {})
		var w := CardWidget.new()
		w.reduce_flashing = juice.reduce_flashing if juice != null else false
		w.reduce_camera_motion = reduce_m
		w.setup(uid, cdef, c, ldef)
		w.card_pressed.connect(_on_card_pressed)
		w.card_drag_started.connect(_on_card_drag_started)
		w.card_hovered.connect(_on_card_hovered)
		_hand_layer.add_child(w)
		_card_widgets.append(w)
		next_uids[uid] = true
		if prev_state.has(uid):
			var ps: Dictionary = prev_state[uid]
			w.position = ps["pos"] as Vector2
			w.rotation_degrees = float(ps["rot"])
			w.scale = ps["sc"] as Vector2
		elif animate_draw and not _known_hand_uids.has(uid):
			# Balatro-style crisp draw-in entry from left draw pile with damped spring settle!
			w.position = Vector2(-56.0 - float(newly_drawn_idx) * 18.0, 22.0)
			w.rotation_degrees = -12.0
			w.scale = Vector2(0.72, 0.72)
			_hand_pos_vel[uid] = Vector2(260.0, -90.0)
			_hand_rot_vel[uid] = 35.0
			_hand_sc_vel[uid] = 0.8
			newly_drawn_idx += 1

	# Prune stale spring velocity keys so memory stays strictly bounded
	for k in _hand_pos_vel.keys().duplicate():
		if not next_uids.has(k):
			_hand_pos_vel.erase(k)
			_hand_rot_vel.erase(k)
			_hand_sc_vel.erase(k)
	_known_hand_uids = next_uids
	if not animate_draw and prev_state.is_empty():
		_hand_layout_snapped = false
		_update_hand_layout(0.0, true)
	else:
		_update_hand_layout(0.0, not animate_draw)


func _update_hand_layout(delta: float, snap_instant: bool = false) -> void:
	var n := _card_widgets.size()
	if n == 0:
		return
	var instant := snap_instant or not _hand_layout_snapped
	var reduce_m := juice.reduce_camera_motion if juice != null else false
	var hand_w := maxf(480.0, _hand_layer.size.x)
	var spacing := minf(132.0, (hand_w - 28.0) / maxf(1.0, float(n)))
	var total_w := float(n - 1) * spacing + CardWidget.CARD_W
	var start_x := (hand_w - total_w) * 0.5
	var mpos := _synthetic_mouse_pos if _capture_mode != "" else get_viewport().get_mouse_position()
	var lerp_t := 1.0 if instant else (1.0 - exp(-16.0 * delta))
	var morph_t := 1.0 if instant else (1.0 - exp(-14.0 * delta))

	# Track smoothed pointer velocity for elastic Balatro-style drag rotational sway
	if _dragging_card_uid != -1 and not instant and not reduce_m and _capture_mode == "" and delta > 0.0005:
		var inst_vel := (mpos - _drag_prev_mouse) / maxf(0.004, delta)
		_drag_vel_smooth = _drag_vel_smooth.lerp(inst_vel.clamp(Vector2(-1800.0, -1800.0), Vector2(1800.0, 1800.0)), 1.0 - exp(-18.0 * delta))
	else:
		_drag_vel_smooth = _drag_vel_smooth.lerp(Vector2.ZERO, 1.0 if (instant or reduce_m) else (1.0 - exp(-18.0 * delta)))
	_drag_prev_mouse = mpos

	# Locate hovered card index for silky Balatro-style Neighbor Parting
	var hovered_idx := -1
	for i in range(n):
		var cw := _card_widgets[i]
		if cw.is_hovered and cw.card_uid != _dragging_card_uid:
			hovered_idx = i
			break

	for i in range(n):
		var w := _card_widgets[i]
		var uid := w.card_uid
		var cinst := _get_hand_card_inst(uid)
		w.playable_build = sim.deck.energy >= sim.deck.get_effective_cost(cinst)
		w.playable_shift = sim.deck.shift_charges > 0
		w.is_selected = (uid == _selected_card_uid or uid == _dragging_card_uid)
		w.tutorial_pulse = (_tut_step == 0 and w.card_id == "L06") or (_tut_step == 1 and _tut_slowmo_nudge and i == 0)

		var target_morph := 1.0 if (w.is_selected and _drag_in_shift_zone) else 0.0
		w.shift_morph = target_morph if instant else lerpf(w.shift_morph, target_morph, morph_t)

		var norm_idx := 0.0 if n <= 1 else (float(i) / float(n - 1) * 2.0 - 1.0)
		var fan_rot_deg := 0.0 if reduce_m else (norm_idx * HAND_FAN_ANGLE_MAX_DEG)
		var arc_y := 0.0 if reduce_m else (absf(norm_idx) * absf(norm_idx) * HAND_FAN_ARC_PX)

		if uid == _dragging_card_uid:
			var local_m := mpos - _hand_layer.global_position
			var target_pos := local_m + Vector2(-114.0 + w.reject_jiggle_x, 26.0)
			var drag_sc := 0.68 * w.get_pop_scale_mult()
			var has_snap_target := (board_diorama != null and (board_diorama.hover_rail_row != -1 or board_diorama.hover_pivot.x != -1 or (board_diorama.hover_cell != -1 and board_diorama.build_preview_ok)))
			var vel_sway := 0.0 if (reduce_m or _capture_mode != "") else clampf(_drag_vel_smooth.x * DRAG_TILT_VEL_GAIN, -DRAG_TILT_MAX_DEG, DRAG_TILT_MAX_DEG)
			if has_snap_target:
				vel_sway *= 0.25
			var base_drag_rot := (-2.86 if _drag_in_shift_zone else 0.0)
			var drag_rot := base_drag_rot + vel_sway
			if instant or reduce_m:
				w.position = target_pos if instant else w.position.lerp(target_pos, 1.0 - exp(-24.0 * delta))
				w.scale = Vector2(drag_sc, drag_sc) if instant else w.scale.lerp(Vector2(drag_sc, drag_sc), 1.0 - exp(-18.0 * delta))
				w.rotation_degrees = drag_rot if instant else lerpf(w.rotation_degrees, drag_rot, morph_t)
				_hand_pos_vel[uid] = Vector2.ZERO
				_hand_rot_vel[uid] = 0.0
				_hand_sc_vel[uid] = 0.0
			else:
				var p_step := _step_spring_vec2(w.position, target_pos, _hand_pos_vel.get(uid, Vector2.ZERO) as Vector2, 460.0, 34.0, delta)
				w.position = p_step[0] as Vector2
				_hand_pos_vel[uid] = p_step[1] as Vector2
				var r_step := _step_spring_float(w.rotation_degrees, drag_rot, float(_hand_rot_vel.get(uid, 0.0)), 280.0, 22.0, delta)
				w.rotation_degrees = r_step.x
				_hand_rot_vel[uid] = r_step.y
				var s_step := _step_spring_float(w.scale.x, drag_sc, float(_hand_sc_vel.get(uid, 0.0)), 320.0, 26.0, delta)
				w.scale = Vector2(s_step.x, s_step.x)
				_hand_sc_vel[uid] = s_step.y
			w.modulate.a = 0.94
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
			var target_y := -52.0 if lifted else (-28.0 + arc_y)
			var target_pos := Vector2(base_x, target_y)
			var sc := (1.12 if lifted else 0.88) * w.get_pop_scale_mult()
			var target_rot_deg := 0.0 if lifted else fan_rot_deg
			if instant or reduce_m:
				w.position = target_pos if instant else w.position.lerp(target_pos, lerp_t)
				w.scale = Vector2(sc, sc) if instant else w.scale.lerp(Vector2(sc, sc), lerp_t)
				w.rotation_degrees = target_rot_deg if instant else lerpf(w.rotation_degrees, target_rot_deg, lerp_t)
				_hand_pos_vel[uid] = Vector2.ZERO
				_hand_rot_vel[uid] = 0.0
				_hand_sc_vel[uid] = 0.0
			else:
				var p_step := _step_spring_vec2(w.position, target_pos, _hand_pos_vel.get(uid, Vector2.ZERO) as Vector2, HAND_SPRING_STIFFNESS, HAND_SPRING_DAMPING, delta)
				w.position = p_step[0] as Vector2
				_hand_pos_vel[uid] = p_step[1] as Vector2
				var r_step := _step_spring_float(w.rotation_degrees, target_rot_deg, float(_hand_rot_vel.get(uid, 0.0)), HAND_SPRING_STIFFNESS * 0.9, HAND_SPRING_DAMPING * 0.95, delta)
				w.rotation_degrees = r_step.x
				_hand_rot_vel[uid] = r_step.y
				var s_step := _step_spring_float(w.scale.x, sc, float(_hand_sc_vel.get(uid, 0.0)), HAND_SPRING_STIFFNESS, HAND_SPRING_DAMPING * 1.05, delta)
				w.scale = Vector2(s_step.x, s_step.x)
				_hand_sc_vel[uid] = s_step.y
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
	_drag_vel_smooth = Vector2.ZERO
	_drag_prev_mouse = _synthetic_mouse_pos if _capture_mode != "" else get_viewport().get_mouse_position()
	_hide_inspector_popover()


func _on_card_hovered(card_uid: int, is_hov: bool) -> void:
	if is_hov:
		for w in _card_widgets:
			if w != null and w.card_uid == card_uid:
				w.trigger_select_pop()
				break
		if _hover_sfx_cooldown <= 0.0:
			_hover_sfx_cooldown = 0.055
			AudioManager.play_sfx("card_hover", "SFX_Tactile", -8.0, 1.0, 0.05)
		if _dragging_card_uid == -1:
			_inspect_card(card_uid)
	else:
		_hide_inspector_popover("CARD")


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

	if _wave_chip_title_lbl != null:
		_set_label_if_changed(_wave_chip_title_lbl, Loc.tf("wave_chip_endless_fmt", [sim.wave_index]) if sim.endless_mode else Loc.tf("wave_chip_fmt", [sim.wave_index, SimEngine.MAX_WAVES]))
	if _wave_chip_sub_lbl != null:
		var foes_left := _wave_total_enemies if sim.phase == SimEngine.Phase.WAVE_PREP else (sim._count_alive_enemies() + sim._spawn_queue.size())
		_set_label_if_changed(_wave_chip_sub_lbl, Loc.tf("wave_chip_foes_fmt", [foes_left]))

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
		_btn_start_wave.focus_mode = Control.FOCUS_ALL
		_set_btn_if_changed(_btn_start_wave, Loc.tf("start_wave_fmt", [sim.wave_index]))
		_wave_pb.value = 0.0
		_wave_pb.max_value = float(_wave_total_enemies)
	else:
		_btn_start_wave.disabled = true
		if _btn_start_wave.has_focus():
			_btn_start_wave.release_focus()
		_btn_start_wave.focus_mode = Control.FOCUS_NONE
		var rem := sim._count_alive_enemies() + sim._spawn_queue.size()
		_set_btn_if_changed(_btn_start_wave, Loc.tf("combat_prog_fmt", [maxi(0, _wave_total_enemies - rem), _wave_total_enemies]))
		_wave_pb.max_value = float(_wave_total_enemies)
		_wave_pb.value = float(maxi(0, _wave_total_enemies - rem))
	_sync_tutorial_highlights()


func _sync_tutorial_highlights() -> void:
	if not _tut_enabled:
		board_diorama.tutorial_highlight_cell = -1
		board_diorama.tutorial_highlight_rail_row = -1
		board_diorama.tutorial_highlight_rail_dir = 0
		return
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


func _on_wave_chip_toggled() -> void:
	_wave_roster_pinned = not _wave_roster_pinned
	_sync_wave_roster_visibility()


func _sync_wave_roster_visibility() -> void:
	var show_roster := _wave_roster_pinned or _wave_chip_hovered
	if _wave_roster_popover != null:
		_wave_roster_popover.visible = show_roster
		_wave_roster_popover.mouse_filter = Control.MOUSE_FILTER_STOP
	if _wave_chip_chevron != null:
		_wave_chip_chevron.direction = 1 if show_roster else 0


func _toggle_combat_log_drawer() -> void:
	_log_expanded = not _log_expanded
	_sync_combat_log_drawer()


func _sync_combat_log_drawer() -> void:
	if _log_expanded_panel != null:
		_log_expanded_panel.visible = _log_expanded
	if _log_ticker_chevron != null:
		_log_ticker_chevron.direction = 1 if _log_expanded else 2


func _refresh_synergy_panel() -> void:
	if _triad_pips_row == null or _lbl_triad_status == null or sim == null:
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

	for ch in _triad_pips_row.get_children():
		ch.queue_free()
	var pip_count := maxi(3, elems.size())
	for pi in range(mini(4, pip_count)):
		var gem := ColorRect.new()
		gem.custom_minimum_size = Vector2(7, 9)
		gem.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if pi < elems.size():
			gem.color = ShiftwardTheme.element_color(elems[pi])
		else:
			gem.color = Color(0.22, 0.27, 0.36, 0.72)
		_triad_pips_row.add_child(gem)

	var triad_ready := (elems.size() >= 3 or (elems.size() >= 2 and has_wild))
	if triad_ready:
		var eff_triad := maxi(3, elems.size())
		_lbl_triad_status.text = Loc.tf("triad_chip_ready_fmt", [eff_triad])
		_lbl_triad_status.add_theme_color_override("font_color", Color("#FFF2C2"))
		if _triad_ready_star != null:
			_triad_ready_star.visible = true
		if _triad_ready_badge != null:
			var rsb := StyleBoxFlat.new()
			rsb.bg_color = Color(0.24, 0.16, 0.04, 0.94)
			rsb.border_color = Color("#E8C97A")
			rsb.set_border_width_all(1)
			rsb.set_corner_radius_all(3)
			rsb.content_margin_left = 4.0
			rsb.content_margin_right = 4.0
			rsb.content_margin_top = 1.0
			rsb.content_margin_bottom = 1.0
			rsb.shadow_color = Color(1.0, 0.72, 0.22, 0.35)
			rsb.shadow_size = 3
			_triad_ready_badge.add_theme_stylebox_override("panel", rsb)
	else:
		_lbl_triad_status.text = "%d/3" % mini(3, elems.size())
		_lbl_triad_status.add_theme_color_override("font_color", Color("#94E8DF"))
		if _triad_ready_star != null:
			_triad_ready_star.visible = false
		if _triad_ready_badge != null:
			var esb := StyleBoxEmpty.new()
			esb.content_margin_left = 2.0
			esb.content_margin_right = 2.0
			_triad_ready_badge.add_theme_stylebox_override("panel", esb)

	if _relic_icons_row != null:
		for ch in _relic_icons_row.get_children():
			ch.queue_free()
		var has_relics := not sim.relics.is_empty()
		_relic_icons_row.visible = has_relics
		if _lbl_relic_empty != null:
			_lbl_relic_empty.visible = not has_relics
			_lbl_relic_empty.text = Loc.t("relics_chip_empty")
		if has_relics:
			for rid_v in sim.relics:
				var rid := String(rid_v)
				var rtex := ArtRegistry.get_relic_icon(rid)
				if rtex != null:
					var r_rect := TextureRect.new()
					r_rect.name = "RelicIcon_" + rid
					r_rect.texture = rtex
					r_rect.custom_minimum_size = Vector2(28, 28)
					r_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
					r_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
					r_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
					r_rect.mouse_filter = Control.MOUSE_FILTER_STOP
					r_rect.mouse_default_cursor_shape = Control.CURSOR_HELP
					r_rect.mouse_entered.connect(func(): _inspect_relic(rid))
					r_rect.mouse_exited.connect(func(): _hide_inspector_popover("RELIC"))
					_relic_icons_row.add_child(r_rect)


func _show_inspector_popover(bbcode: String, kind: String) -> void:
	if _inspector_popover == null or _lbl_inspector == null:
		return
	if overlays != null and overlays.visible:
		_hide_inspector_popover()
		return
	_inspector_kind = kind
	_lbl_inspector.text = bbcode
	_inspector_popover.visible = true
	if _bark_toast_panel != null:
		_bark_toast_panel.visible = false
	_fit_inspector_popover_height()
	call_deferred("_fit_inspector_popover_height")


func _fit_inspector_popover_height() -> void:
	if _inspector_popover == null or _lbl_inspector == null or not _inspector_popover.visible:
		return
	var vp_h := get_viewport_rect().size.y
	# Reserve TopBar/margin (48) + BottomDock (168) + ticker (30) + CameraControlPill (30) + max expanded log (126) + gap (22)
	var max_panel_h := clampf(vp_h - 424.0, 140.0, 340.0)
	var max_text_h := maxf(48.0, max_panel_h - 20.0)
	_lbl_inspector.size = Vector2(224.0, _lbl_inspector.size.y)
	var content_h := float(_lbl_inspector.get_content_height())
	var target_text_h := clampf(content_h + 6.0, 44.0, max_text_h)
	_lbl_inspector.custom_minimum_size = Vector2(224.0, target_text_h)
	_inspector_popover.offset_bottom = _inspector_popover.offset_top + target_text_h + 20.0
	_inspector_popover.size = Vector2(250.0, target_text_h + 20.0)


func _hide_inspector_popover(expected_kind: String = "") -> void:
	if expected_kind != "" and _inspector_kind != expected_kind:
		return
	_inspector_kind = ""
	if _inspector_popover != null:
		_inspector_popover.visible = false


func _set_default_inspector() -> void:
	_hide_inspector_popover()


func _inspect_relic(relic_id: String) -> void:
	if sim == null or not sim.relic_defs.has(relic_id):
		return
	var rdef: Dictionary = sim.relic_defs[relic_id]
	var rcol := String(rdef.get("color", "#FFE28A"))
	_show_inspector_popover(Loc.tf("insp_relic_body", [rcol, Loc.relic_name(rdef), Loc.relic_desc(rdef)]), "RELIC")


func _inspect_enemy(enemy: Dictionary) -> void:
	if sim == null or enemy.is_empty():
		return
	var eid := String(enemy.get("def_id", ""))
	var edef: Dictionary = sim.enemy_defs.get(eid, {})
	var ename := Loc.enemy_short_name(eid, String(edef.get("name", eid)))
	var ecol := String(edef.get("color", "#FF8A94"))
	var boss_tag := ("  ·  %s" % Loc.t("insp_boss_tag")) if bool(enemy.get("is_boss", false)) else ""
	var statuses: Array[String] = []
	if float(enemy.get("stun_timer", 0.0)) > 0.0:
		statuses.append(Loc.t("status_stun"))
	if float(enemy.get("freeze_timer", 0.0)) > 0.0:
		statuses.append(Loc.t("status_freeze"))
	elif float(enemy.get("slow_timer", 0.0)) > 0.0:
		statuses.append(Loc.t("status_slow"))
	if float(enemy.get("burn_stacks", 0.0)) > 0.0:
		statuses.append(Loc.t("status_burn"))
	if float(enemy.get("shock_timer", 0.0)) > 0.0:
		statuses.append(Loc.t("status_shock"))
	if float(enemy.get("armor", 0.0)) < float(enemy.get("base_armor", enemy.get("armor", 0.0))) - 0.01:
		statuses.append(Loc.t("status_armor_shred"))
	var st_line := Loc.tf("insp_status_fmt", [", ".join(statuses)]) if not statuses.is_empty() else ""
	_show_inspector_popover(Loc.tf("insp_enemy_body", [
		ecol, ename, boss_tag,
		int(ceil(float(enemy.get("hp", 0.0)))), int(ceil(float(enemy.get("max_hp", 1.0)))),
		int(round(float(enemy.get("armor", 0.0)))),
		float(enemy.get("speed", 0.0)),
		int(enemy.get("core_dmg", edef.get("core_dmg", 1))),
		st_line,
	]), "ENEMY")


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
		stat_line = "[color=#FFE5A3]%s · %s · %d/%d%s[/color]  (%s)%s\n" % [
			slot_s, Loc.element_name(String(ldef["tag"])),
			int(ldef["atk"]) + int(cinst.get("bonus_atk", 0)),
			int(ldef["def"]) + int(cinst.get("bonus_def", 0)),
			blk_lbl,
			Loc.t("finish_%d" % clampi(fin, 0, 4)),
			seal_line,
		]
	var sv := String(cdef.get("shift_vector", "ROW_SLIDE"))
	var sv_lbl := Loc.t("vec_pivot") if sv == "PIVOT_2X2" else (Loc.t("vec_any") if sv == "ANY" else Loc.t("vec_row"))
	# Concise hover tooltip (full rulebook & keyword glossary live in [H] Field Guide!)
	_show_inspector_popover((
		"[color=#FF9E2C][b]%s[/b][/color]  ([color=#FF9E2C]%s[/color])\n%s"
		+ "[color=#FF9E2C][b]%s:[/b][/color] %s\n\n"
		+ "[color=#2EE6D6][b]%s (%s):[/b][/color] %s"
	) % [
		Loc.card_name(cdef), Loc.tf("insp_energy_unit", [eff_cost]), stat_line,
		Loc.t("mode_deploy"), Loc.card_build_desc(cdef),
		Loc.t("mode_shift"), sv_lbl, Loc.card_shift_desc(cdef),
	], "CARD")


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
		var eff_stats := sim.get_tower_effective_stats(tid)
		_show_inspector_popover(Loc.tf("insp_tower_body", [
			String(t["color"]), String(t["name"]), lv_i, Loc.element_name(String(t["tag"])), oc_txt,
			float(eff_stats["damage"]),
			float(eff_stats["attack_rate"]), float(eff_stats["range"]),
			int(bonus.get("link_count", 0)), int(round(float(bonus.get("dmg_pct", 0.0)) * 100.0)),
			int(round(float(t["total_dmg"]))),
			Loc.legend_desc(ldef_i), Loc.legend_conduit_desc(ldef_i)
		]), "TOWER")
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
		_show_inspector_popover(Loc.tf("insp_cell_body", [kname, c.x, c.y, rname, c.y, hname]) + String(OverlaysUI.get_glossary()["Heated"]), "CELL")


func _targeting_loc_key(mode: String) -> String:
	match mode.to_upper():
		"STRONGEST": return "tgt_strongest"
		"WEAKEST": return "tgt_weakest"
		"CLOSEST": return "tgt_closest"
		_: return "tgt_first"


func _resolve_log_arg(arg: Variant) -> Variant:
	if arg is Dictionary:
		var ad := arg as Dictionary
		if ad.has("card_id") and sim != null and sim.card_defs.has(String(ad["card_id"])):
			return Loc.card_name(sim.card_defs[String(ad["card_id"])])
		if ad.has("key"):
			var k := String(ad["key"])
			var sub_args: Array = []
			if ad.has("args") and ad["args"] is Array:
				for sa in (ad["args"] as Array):
					sub_args.append(_resolve_log_arg(sa))
			return Loc.tf(k, sub_args) if not sub_args.is_empty() else Loc.t(k)
	return arg


func _format_log_entry(entry: Dictionary) -> String:
	var txt := ""
	var k := String(entry.get("key", ""))
	if k != "":
		var raw_args: Array = entry.get("args", [])
		var resolved: Array = []
		for a in raw_args:
			resolved.append(_resolve_log_arg(a))
		txt = Loc.tf(k, resolved) if not resolved.is_empty() else Loc.t(k)
	else:
		txt = String(entry.get("raw", ""))
	txt = txt.replace(" -> ", " » ").replace("->", "»").replace("[!] ", "").replace("[!]", "")
	if bool(entry.get("bold", false)):
		txt = "[b]%s[/b]" % txt
	var col := String(entry.get("color", ""))
	if col != "":
		txt = "[color=%s]%s[/color]" % [col, txt]
	return txt


func _refresh_log_displays() -> void:
	var rendered: Array[String] = []
	for entry in _combat_log_lines:
		rendered.append(_format_log_entry(entry))
	if _lbl_log != null:
		_lbl_log.text = "\n".join(rendered)
	if _log_ticker_lbl != null:
		if rendered.is_empty():
			_log_ticker_lbl.text = Loc.t("log_pill_btn")
		else:
			if _log_bbcode_re == null:
				_log_bbcode_re = RegEx.new()
				_log_bbcode_re.compile("\\[/?[a-zA-Z0-9_=#,. -]+\\]")
			_log_ticker_lbl.text = _log_bbcode_re.sub(rendered[rendered.size() - 1], "", true).replace("\n", " ")


func _push_log_key(key: String, args: Array = [], color: String = "", bold: bool = false) -> void:
	_combat_log_lines.append({
		"key": key,
		"args": args.duplicate(true),
		"color": color,
		"bold": bold,
		"raw": "",
	})
	if _combat_log_lines.size() > 5:
		_combat_log_lines.pop_front()
	_refresh_log_displays()


func _push_log(bbcode_line: String) -> void:
	_combat_log_lines.append({
		"key": "",
		"args": [],
		"color": "",
		"bold": false,
		"raw": bbcode_line,
	})
	if _combat_log_lines.size() > 5:
		_combat_log_lines.pop_front()
	_refresh_log_displays()


func _toggle_xray_slices() -> void:
	board_diorama.xray_slices_enabled = not board_diorama.xray_slices_enabled
	_sync_overlay_setting_labels()
	AudioManager.play_sfx("card_morph_shift", "SFX_Tactile", -2.5, 1.35 if board_diorama.xray_slices_enabled else 0.85)
	if not overlays.visible:
		_push_log_key("log_xray_toggle", [{ "key": "opt_on" if board_diorama.xray_slices_enabled else "opt_off" }])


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
	_schedule_user_prefs_save()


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
	var allow_flash := (high_tier and juice != null and not juice.reduce_flashing and juice.try_consume_large_flash())
	if overlays != null:
		overlays.spawn_reveal_fx(global_center, reveal_col, high_tier, allow_flash)
	if juice != null and high_tier and not juice.reduce_camera_motion:
		juice.add_trauma(0.14)


func _on_bgm_volume_changed(val: float) -> void:
	AudioManager.set_bus_volume_slider("BGM_Bus", val)
	_sync_overlay_setting_labels()
	_schedule_user_prefs_save()


func _on_sfx_volume_changed(val: float) -> void:
	AudioManager.set_bus_volume_slider("SFX_Bus", val)
	_sync_overlay_setting_labels()
	_schedule_user_prefs_save()


func _toggle_mute() -> void:
	AudioManager.set_muted(not AudioManager.muted)
	_sync_overlay_setting_labels()
	_save_user_prefs()


func _make_cam_chip_btn(node_name: String, txt: String, min_w: float) -> Button:
	var b := Button.new()
	b.name = node_name
	b.text = txt
	b.custom_minimum_size = Vector2(min_w, 20)
	b.focus_mode = Control.FOCUS_ALL
	var chip_styles := ShiftwardTheme.make_compact_metal_chip_styles(false)
	for sk in chip_styles.keys():
		var sb := chip_styles[sk] as StyleBoxFlat
		if sb != null:
			sb.content_margin_left = 3.0
			sb.content_margin_right = 3.0
			sb.content_margin_top = 1.0
			sb.content_margin_bottom = 1.0
			sb.shadow_offset = Vector2(0, 1)
		b.add_theme_stylebox_override(sk, chip_styles[sk])
	b.add_theme_font_override("font", ShiftwardTheme.get_font_bold())
	b.add_theme_font_size_override("font_size", 10)
	b.add_theme_color_override("font_color", Color("#EFE6D5"))
	b.add_theme_color_override("font_hover_color", ShiftwardTheme.COL_AMBER_LIGHT)
	b.add_theme_color_override("font_focus_color", ShiftwardTheme.COL_GOLD_BRIGHT)
	b.add_theme_color_override("font_pressed_color", COL_AMBER)
	return b


func _adjust_camera_zoom(delta_z: float) -> void:
	_set_camera_zoom(_camera_zoom_target + delta_z)


func _set_camera_zoom(target_z: float) -> void:
	_camera_zoom_target = clampf(target_z, CAM_ZOOM_MIN, CAM_ZOOM_MAX)
	_sync_camera_controls_ui()


func _on_cycle_camera_pitch_pressed() -> void:
	if board_diorama == null:
		return
	board_diorama.cycle_camera_pitch()
	_sync_camera_controls_ui()


func _on_cycle_graphics_quality_pressed() -> void:
	_graphics_quality = (_graphics_quality + 1) % 3
	CardWidget.global_pom_quality = _graphics_quality
	for cw in _card_widgets:
		if is_instance_valid(cw):
			cw.apply_pom_quality()
	_update_world_camera_framing(true)
	_sync_camera_controls_ui()
	_save_user_prefs()


func _sync_camera_controls_ui() -> void:
	var loc_n := get_node_or_null("/root/Loc") if is_inside_tree() else null
	if _btn_cam_zoom_out != null:
		_btn_cam_zoom_out.tooltip_text = String(loc_n.t("tip_cam_zoom_out")) if loc_n != null else "Zoom Out (−)"
	if _btn_cam_zoom_in != null:
		_btn_cam_zoom_in.tooltip_text = String(loc_n.t("tip_cam_zoom_in")) if loc_n != null else "Zoom In (+)"
	if _btn_cam_zoom_reset != null:
		_set_btn_if_changed(_btn_cam_zoom_reset, "%.1f×" % _camera_zoom_target)
		_btn_cam_zoom_reset.tooltip_text = String(loc_n.t("tip_cam_zoom_reset")) if loc_n != null else "Reset Zoom (0)"
	if _btn_cam_pitch != null and board_diorama != null:
		_set_btn_if_changed(_btn_cam_pitch, "%d°" % board_diorama.get_camera_pitch_degrees())
		_btn_cam_pitch.tooltip_text = String(loc_n.t("tip_cam_pitch")) if loc_n != null else "Cycle Camera Angle (C)"
	if _btn_gfx_quality != null:
		var q_lbl := "HI" if _graphics_quality >= 2 else ("MD" if _graphics_quality == 1 else "LO")
		_set_btn_if_changed(_btn_gfx_quality, q_lbl)
		var is_vi := (loc_n != null and String(loc_n.lang) == "VI")
		if is_vi:
			var q_vi := "Cao" if _graphics_quality >= 2 else ("Vừa" if _graphics_quality == 1 else "Thấp")
			_btn_gfx_quality.tooltip_text = "Chất lượng hình ảnh: %s" % q_vi
		else:
			var q_en := "High" if _graphics_quality >= 2 else ("Medium" if _graphics_quality == 1 else "Low")
			_btn_gfx_quality.tooltip_text = "Visual Quality: %s" % q_en


func _get_barks_dict() -> Dictionary:
	var dr := get_node_or_null("/root/DataRegistry") if is_inside_tree() else null
	if dr != null and dr.barks is Dictionary and not (dr.barks as Dictionary).is_empty():
		return dr.barks
	return {}


func _get_bark_line(legend_id: String, event_key: String) -> String:
	var barks := _get_barks_dict()
	if not barks.has(legend_id):
		return ""
	var entry: Dictionary = barks[legend_id]
	var lines_v: Variant = entry.get(event_key, {})
	if not (lines_v is Dictionary):
		return ""
	var lines := lines_v as Dictionary
	var lang_k := Loc.lang if Loc != null else "VI"
	return String(lines.get(lang_k, lines.get("EN", ""))).strip_edges()


func trigger_legend_bark(legend_id: String, event_key: String, force: bool = false) -> bool:
	if _bark_toast_panel == null or legend_id == "" or event_key == "":
		return false
	var barks := _get_barks_dict()
	if not barks.has(legend_id):
		return false
	var entry: Dictionary = barks[legend_id]
	if not entry.has(event_key):
		return false
	if event_key == "deploy":
		var first_seen := not _bark_seen_deploys.has(legend_id)
		if not force and not first_seen and _bark_cooldown_timer > 0.0:
			return false
		_bark_seen_deploys[legend_id] = true
		_bark_cooldown_timer = BARK_DEPLOY_COOLDOWN
	elif not force and not _bark_active.is_empty() and _bark_age < 0.45:
		return false
	_bark_active = { "legend_id": legend_id, "event_key": event_key }
	_bark_age = 0.0
	_render_active_legend_bark()
	return true


func clear_legend_bark() -> void:
	_bark_active = {}
	_bark_age = 0.0
	if _bark_toast_panel != null:
		_bark_toast_panel.visible = false
		_bark_toast_panel.modulate.a = 1.0


func _render_active_legend_bark() -> void:
	if _bark_toast_panel == null or _bark_active.is_empty():
		return
	var lid := String(_bark_active.get("legend_id", ""))
	var evk := String(_bark_active.get("event_key", ""))
	var barks := _get_barks_dict()
	if not barks.has(lid):
		clear_legend_bark()
		return
	var entry: Dictionary = barks[lid]
	var lines_v: Variant = entry.get(evk, {})
	if not (lines_v is Dictionary):
		clear_legend_bark()
		return
	var lines := lines_v as Dictionary
	var lang_k := Loc.lang if Loc != null else "VI"
	var quote := String(lines.get(lang_k, lines.get("EN", "")))
	if quote == "":
		clear_legend_bark()
		return
	var ldef: Dictionary = sim.legend_defs.get(lid, {}) if sim != null else {}
	var is_boss_bark := (lid == "boss_anchor_brute")
	var elem_col := Color("#E63946") if is_boss_bark else Color(String(ldef.get("color", "#FFE28A")))
	var disp_name := (Loc.enemy_short_name("anchor_brute", "Anchor Brute").to_upper() if Loc != null else String(entry.get("name", "ANCHOR BRUTE"))) if is_boss_bark else String(ldef.get("name", entry.get("name", lid)))
	var name_col := Color("#FFD0B5") if is_boss_bark else elem_col.lightened(0.22)
	if _bark_style_boss != null and _bark_style_legend != null:
		_bark_toast_panel.add_theme_stylebox_override("panel", _bark_style_boss if is_boss_bark else _bark_style_legend)
	if _bark_accent_bar != null:
		_bark_accent_bar.color = elem_col
	if _bark_name_lbl != null:
		_bark_name_lbl.text = disp_name
		_bark_name_lbl.add_theme_color_override("font_color", name_col)
	if _bark_quote_lbl != null:
		_bark_quote_lbl.text = "“%s”" % quote
		_bark_quote_lbl.max_lines_visible = -1
	var inner_w := BARK_TOAST_WIDTH - BARK_TOAST_PAD_H * 2.0 - 11.0
	var f_reg := ShiftwardTheme.get_font_regular()
	var f_bold := ShiftwardTheme.get_font_bold()
	var name_h := f_bold.get_height(10) if f_bold != null else 14.0
	var ml_sz := f_reg.get_multiline_string_size(_bark_quote_lbl.text, HORIZONTAL_ALIGNMENT_LEFT, inner_w, 10, -1, TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND) if f_reg != null else Vector2(inner_w, 32.0)
	var quote_h := ceilf(ml_sz.y) + 4.0
	if _bark_quote_lbl != null:
		_bark_quote_lbl.custom_minimum_size = Vector2(inner_w, quote_h)
	var target_h := maxf(BARK_TOAST_MIN_H, BARK_TOAST_PAD_V * 2.0 + name_h + 2.0 + quote_h)
	_bark_toast_panel.offset_left = -14.0 - BARK_TOAST_WIDTH
	_bark_toast_panel.offset_right = -14.0
	_bark_toast_panel.offset_top = 56.0
	_bark_toast_panel.offset_bottom = 56.0 + target_h
	_bark_toast_panel.custom_minimum_size = Vector2(BARK_TOAST_WIDTH, target_h)
	_bark_toast_panel.size = Vector2(BARK_TOAST_WIDTH, target_h)
	var hide_bark := (overlays != null and overlays.visible) or (_inspector_popover != null and _inspector_popover.visible) or (cutin_banner != null and cutin_banner.visible)
	_bark_toast_panel.visible = not hide_bark
	_bark_toast_panel.modulate.a = 1.0 if _bark_age >= 0.16 else clampf(_bark_age / 0.16, 0.05, 1.0)


func _sync_legend_bark_toast(real_dt: float) -> void:
	if _bark_cooldown_timer > 0.0:
		_bark_cooldown_timer = maxf(0.0, _bark_cooldown_timer - maxf(0.0, real_dt))
	if _bark_toast_panel == null or _bark_active.is_empty():
		return
	if (overlays != null and overlays.visible) or (_inspector_popover != null and _inspector_popover.visible) or (cutin_banner != null and cutin_banner.visible):
		_bark_toast_panel.visible = false
		return
	_bark_age += maxf(0.0, real_dt)
	if _bark_age >= BARK_DURATION:
		clear_legend_bark()
		return
	var fade_in := clampf(_bark_age / 0.16, 0.0, 1.0)
	var fade_out := clampf((BARK_DURATION - _bark_age) / 0.35, 0.0, 1.0)
	_bark_toast_panel.visible = true
	_bark_toast_panel.modulate.a = minf(fade_in, fade_out)


func _sync_static_hud_locale_labels() -> void:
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
	if _lbl_triad_prefix != null:
		_lbl_triad_prefix.text = Loc.t("triad_chip_lbl")
	if _log_expanded_hdr_lbl != null:
		_log_expanded_hdr_lbl.text = Loc.t("combat_log_title")
	if _wave_chip_btn != null:
		_wave_chip_btn.tooltip_text = Loc.t("wave_roster_close_tip")
	_sync_camera_controls_ui()


func _sync_overlay_setting_labels() -> void:
	_sync_static_hud_locale_labels()
	if _btn_xray_slices != null and board_diorama != null:
		var x_on := board_diorama.xray_slices_enabled
		_btn_xray_slices.text = Loc.t("top_xray_on") if x_on else Loc.t("top_xray")
		_set_btn_accent(_btn_xray_slices, COL_AMBER if x_on else ShiftwardTheme.COL_SLATE_BORDER)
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
	_lbl_legend_pill_hdr.text = "%s · Lv.%d · %s" % [String(t["name"]), int(t["level"]), slot_s]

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
	_push_log_key("toast_targeting_changed", [t_name, { "key": _targeting_loc_key(new_mode) }], "#2EE6D6")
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
	var ref_arg := { "key": "toast_recalled_e" if g_ref <= 0 else "toast_recalled_g", "args": [e_ref if g_ref <= 0 else g_ref] }
	var dest_arg := { "key": "toast_recalled_hand" if bool(recall_outcome.get("returned_to_hand", false)) else "toast_recalled_discard" }
	_push_log_key("toast_recalled", [t_name, ref_arg, dest_arg], "#FF9E2C")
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
	_push_log_key("toast_mulligan", [drawn], "#2EE6D6")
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
		_push_log_key("log_undid")
		_rebuild_hand_widgets()


func _on_start_wave_pressed() -> void:
	if sim.start_wave_combat():
		AudioManager.play_sfx("wave_start_drum", "SFX_Tactile", 0.5)
		_cancel_card_selection()
		_hide_inspector_popover()
		_wave_roster_pinned = false
		_wave_chip_hovered = false
		_sync_wave_roster_visibility()
		_consume_sim_events()
		_push_log_key("log_wave_start", [sim.wave_index])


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
	else:
		AudioManager.play_sfx("blocked_thud", "SFX_Tactile", 0.0, 0.9)
		push_warning("SHIFTWARD: Failed to engrave 24K Heirloom (Binder write rejected/failed).")
		overlays.show_end_screen(true, sim.telemetry, sim.victory_mvp_candidates, sim.heirloom_engraved)


func _open_binder_from_hud() -> void:
	if overlays.visible:
		return
	if juice != null:
		juice.cancel_hit_stop()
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
	if juice != null:
		juice.cancel_hit_stop()
	_was_paused_before_overlay = _paused
	_paused = true
	overlays.show_how_to_play(OverlaysUI.ScreenId.NONE)
	_set_hud_modal_locked(true)


func _on_toggle_language() -> void:
	Loc.toggle_language()


func _on_language_changed(_new_lang: String) -> void:
	if _loading_prefs or sim == null:
		return
	_sync_static_hud_locale_labels()
	_refresh_log_displays()
	_set_default_inspector()
	_rebuild_hand_widgets()
	_refresh_legend_action_pill()
	_sync_overlay_setting_labels()
	_refresh_all_hud()
	_render_active_legend_bark()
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
	_push_log_key("log_endless_start", [int(endless_outcome["wave"])])
	AudioManager.play_sfx("wave_start_drum", "SFX_Tactile", 1.0, 1.15)
	_save_run_autosave()
	_consume_sim_events()
	_rebuild_hand_widgets()
	_refresh_all_hud()


func _on_relic_chosen(relic_id: String) -> void:
	if not sim.pick_relic(relic_id):
		AudioManager.play_sfx("blocked_thud", "SFX_Tactile", 0.0, 0.9)
		return
	overlays.hide_overlay()
	_set_hud_modal_locked(false)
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
				if not _shot6_bark_armed and _capture_timer >= 0.35:
					_shot6_bark_armed = true
					trigger_legend_bark("boss_anchor_brute", "phase_lock_50", true)
					_bark_age = 0.40
					_render_active_legend_bark()
					_capture_timer = 0.0
				elif _shot6_bark_armed and _capture_timer >= 0.12:
					_shot6_bark_armed = false
					_save_viewport_png("shot_06_boss_combat.png")
					var demo_pack: Array[Dictionary] = [
						{ "id": "L01", "finish_tier": 1, "seal_id": "BULWARK", "serial_tag": "001/006", "bonus_atk": 16, "bonus_def": 20, "awaken_lv": 1, "battle_mark": "" },
						{ "id": "L04", "finish_tier": 3, "seal_id": "RESONANT", "serial_tag": "004/006", "bonus_atk": 24, "bonus_def": 18, "awaken_lv": 1, "battle_mark": "" },
						{ "id": "L05", "finish_tier": 4, "seal_id": "SWIFT", "serial_tag": "005/006 · 24K", "bonus_atk": 28, "bonus_def": 24, "awaken_lv": 1, "battle_mark": "WIN#01 · 16.8k DMG", "is_heirloom": true },
					]
					overlays.show_booster_offer(sim.wave_index, demo_pack, sim.card_defs, sim.legend_defs)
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
