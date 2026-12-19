class_name OverlaysUI
extends Control
## Unified Bilingual Responsive Screen Stack & Collector Overlays for SHIFTWARD — Legends of the Faultline.
## Includes:
## - Live 426x240 Highland Meadow Title Screen with featured live 3D Holo SSR Vespera preview & VI/EN toggle
## - Holo Booster Pack Opening Overlay (flip-reveal 3 packs -> scanline reveal Finish Tier & Tectonic Seal -> claim)
## - Collection Binder (001/006..006/006) + 304x431 360° Holo 3D Collector Inspector (5 Finishes + Card Flip)
## - Pause / Accessibility Settings Modal + Visual How-To-Play Guide + Relic Vault
## - Victory Scorecard with Permanent 24K Gold Heirloom Engraving (`user://shiftward_binder.json`)

signal start_campaign_requested()
signal continue_run_requested()
signal continue_endless_requested()
signal hazard_selected(level: int)
signal resume_requested()
signal hud_modal_closed()
signal restart_requested()
signal return_to_title_requested()
signal draft_chosen(card_id: String)
signal booster_picked(pack_index: int)
signal relic_chosen(relic_id: String)
signal heirloom_engrave_requested(legend_id: String)
signal open_binder_requested()
signal language_toggle_requested()
signal slowmo_cycle_requested()
signal shake_toggle_requested()
signal mute_toggle_requested()
signal xray_toggle_requested()
signal bgm_volume_changed(value: float)
signal sfx_volume_changed(value: float)
signal shake_strength_changed(value: float)
signal reduce_flash_toggle_requested()
signal reduce_motion_toggle_requested()
signal booster_revealed(pack_index: int, finish_tier: int, global_center: Vector2)

const AstralSwirlShader = preload("res://src/shaders/astral_swirl.gdshader")

enum ScreenId { NONE = 0, TITLE = 1, PAUSE = 2, HOW_TO_PLAY = 3, DRAFT = 4, RELIC = 5, END = 6, BINDER = 7, INSPECTOR = 8 }

const KEYWORD_GLOSSARY_EN: Dictionary = {
	"Overclock": "[color=#FF9E2C][b]OVERCLOCK[/b][/color]: Shift into 3 distinct Elements (Line or L; AETHER = Wildcard) » [b]×3.0–6.0 DMG[/b] + Legend Cut-In Ultimate!",
	"Conduit": "[color=#2EE6D6][b]CONDUIT[/b][/color]: Adjacent different-element Legends link for [b]+15% DMG[/b] + Element bonus (AETHER amplifies ×1.35!).",
	"PATH": "[color=#3CE8B5][b]VANGUARD[/b][/color]: Stands right on the enemy lane without blocking their route, pinning 1–3 foes and dragging them when the slab slides.",
	"Corrode": "[color=#7AE582][b]CORRODE[/b][/color]: Shreds enemy Armor down to [b]-35 negative Armor[/b] (+52.5% amplified damage!).",
	"Burn": "[color=#FF5A1F][b]BURN[/b][/color]: Deals 1.5 DMG per stack every 0.5s.",
	"Slow": "[color=#6EC1FF][b]SLOW[/b][/color]: -30% enemy speed. VOLT deals +20% bonus DMG vs Slowed foes.",
	"Shock": "[color=#00F0FF][b]SHOCK[/b][/color]: +20% DMG taken from Chain Lightning and Overclock.",
	"Heated": "[color=#FF7043][b]HEATED AXIS[/b][/color]: Sliding the same row twice costs +1E (2× = Locked). Cools each wave.",
}

const KEYWORD_GLOSSARY_VI: Dictionary = {
	"Overclock": "[color=#FF9E2C][b]QUÁ TẢI (OVERCLOCK)[/b][/color]: Trượt ghép 3 Hệ khác nhau (Hàng hoặc chữ L; AETHER vạn năng) » [b]×3.0–6.0 ST[/b] + Tung Tuyệt Kỹ Cut-In!",
	"Conduit": "[color=#2EE6D6][b]LIÊN KẾT (CONDUIT)[/b][/color]: Huyền Thoại khác Hệ đứng cạnh nhau nhận [b]+15% ST[/b] + hiệu ứng Hệ (AETHER khuếch đại ×1.35!).",
	"PATH": "[color=#3CE8B5][b]TIÊN PHONG[/b][/color]: Đứng ngay trên lối đi mà không bít đường quái, ghim 1–3 quái và kéo trượt theo bàn đá.",
	"Corrode": "[color=#7AE582][b]ĂN MÒN (CORRODE)[/b][/color]: Bào giáp địch xuống âm tối đa [b]-35 Giáp[/b] (khuếch đại tới +52.5% sát thương!).",
	"Burn": "[color=#FF5A1F][b]THIÊU ĐỐT (BURN)[/b][/color]: Gây 1.5 ST mỗi cộng dồn sau mỗi 0.5 giây.",
	"Slow": "[color=#6EC1FF][b]LÀM CHẬM (SLOW)[/b][/color]: Giảm 30% tốc chạy địch. Hệ Lôi gây thêm +20% ST lên địch bị Làm Chậm.",
	"Shock": "[color=#00F0FF][b]SỐC ĐIỆN (SHOCK)[/b][/color]: Nhận thêm +20% ST từ Sét Chuỗi và đòn Quá Tải.",
	"Heated": "[color=#FF7043][b]TRỤC QUÁ NHIỆT[/b][/color]: Trượt cùng 1 hàng 2 lần tốn +1 NL (lần 3 bị khóa). Nguội lại sau mỗi đợt.",
}

var current_screen: int = ScreenId.NONE
var _return_screen_after_help: int = ScreenId.TITLE
var _return_screen_after_binder: int = ScreenId.TITLE
var _backdrop: ColorRect
var _booster_swirl: ColorRect
var _booster_swirl_mat: ShaderMaterial
var _booster_swirl_time: float = 0.0
var _root_container: Control
var _reveal_fx: _OverlayRevealFX
var _last_binder_ref: BinderStore = null


class _MilestonePip extends Control:
	var unlocked: bool = false

	func _init() -> void:
		custom_minimum_size = Vector2(12, 12)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size * 0.5
		var r := 4.8
		var pts := PackedVector2Array([
			c + Vector2(0.0, -r),
			c + Vector2(r, 0.0),
			c + Vector2(0.0, r),
			c + Vector2(-r, 0.0),
		])
		if unlocked:
			draw_colored_polygon(pts, Color("#FFE28A"))
			var inner := PackedVector2Array([
				c + Vector2(0.0, -r * 0.45),
				c + Vector2(r * 0.45, 0.0),
				c + Vector2(0.0, r * 0.45),
				c + Vector2(-r * 0.45, 0.0),
			])
			draw_colored_polygon(inner, Color("#FFF7D6"))
			var ring := PackedVector2Array(pts)
			ring.append(pts[0])
			draw_polyline(ring, Color("#D8A646"), 1.0, true)
		else:
			draw_colored_polygon(pts, Color(0.11, 0.14, 0.20, 0.90))
			var ring := PackedVector2Array(pts)
			ring.append(pts[0])
			draw_polyline(ring, Color("#475569"), 1.1, true)


class _OverlayRevealFX extends Control:
	var owner_ov: OverlaysUI = null
	var _bursts: Array[Dictionary] = []
	var _last_tick_usec: int = 0

	func _ready() -> void:
		_last_tick_usec = Time.get_ticks_usec()

	func clear_fx() -> void:
		_bursts.clear()
		queue_redraw()

	func spawn_fx(global_pos: Vector2, color: Color, high_tier: bool, flash_allowed: bool) -> void:
		var local_pos := get_global_transform().affine_inverse() * global_pos if is_inside_tree() else global_pos
		var spark_count := 18 if high_tier else 10
		var sparks: Array[Dictionary] = []
		for i in range(spark_count):
			var ang := (TAU * float(i) / float(spark_count)) + randf_range(-0.16, 0.16)
			var spd := randf_range(120.0, 265.0) if high_tier else randf_range(80.0, 175.0)
			sparks.append({
				"vel": Vector2(cos(ang), sin(ang)) * spd,
				"size": randf_range(4.5, 8.5) if high_tier else randf_range(3.2, 5.8),
			})
		_bursts.append({
			"pos": local_pos,
			"color": color,
			"high_tier": high_tier,
			"flash_allowed": flash_allowed,
			"age": 0.0,
			"dur": 0.52 if high_tier else 0.38,
			"sparks": sparks,
		})
		_last_tick_usec = Time.get_ticks_usec()
		queue_redraw()

	func _process(_delta: float) -> void:
		var now_usec := Time.get_ticks_usec()
		if _last_tick_usec == 0:
			_last_tick_usec = now_usec
		var dt := clampf(float(now_usec - _last_tick_usec) / 1_000_000.0, 0.0, 0.1)
		_last_tick_usec = now_usec
		if _bursts.is_empty():
			return
		var kept: Array[Dictionary] = []
		for b in _bursts:
			var next_age := float(b["age"]) + dt
			if next_age < float(b["dur"]):
				b["age"] = next_age
				kept.append(b)
		_bursts = kept
		queue_redraw()

	func _draw() -> void:
		var reduce_flash := (owner_ov != null and owner_ov.setting_reduce_flash)
		var alpha_cap := 0.35 if reduce_flash else 1.0
		for b in _bursts:
			var p: Vector2 = b["pos"]
			var col: Color = b["color"]
			var high_tier := bool(b["high_tier"])
			var flash_ok := bool(b["flash_allowed"]) and not reduce_flash
			var t := clampf(float(b["age"]) / maxf(0.01, float(b["dur"])), 0.0, 1.0)
			var ease_out := 1.0 - pow(1.0 - t, 3.0)
			var fade := (1.0 - t) * (1.0 - t)
			# Expanding shockwave ring above the revealed card
			var radius := lerpf(28.0, 152.0 if high_tier else 110.0, ease_out)
			var ring_a := minf(alpha_cap, fade * (0.90 if high_tier else 0.72))
			draw_arc(p, radius, 0.0, TAU, 40, Color(col.r, col.g, col.b, ring_a), lerpf(4.5, 1.0, t), true)
			# Brief un-capped inner flash only for high-tier reveals when flash gate allows and Reduce Flash is OFF
			if high_tier and flash_ok and t < 0.24:
				var f_a := (1.0 - t / 0.24) * 0.50
				draw_circle(p, lerpf(16.0, 72.0, t / 0.24), Color(1.0, 0.96, 0.85, f_a))
			# Crisp diamond sparks radiating outward
			var sparks: Array = b["sparks"]
			for sp_var in sparks:
				var sp: Dictionary = sp_var
				var vel: Vector2 = sp["vel"]
				var sz := float(sp["size"]) * (1.0 - t * 0.55)
				var sp_pos := p + vel * (ease_out * 0.55)
				var sp_a := minf(alpha_cap, fade * 0.95)
				var sp_col := Color(col.r, col.g, col.b, sp_a)
				var pts := PackedVector2Array([
					sp_pos + Vector2(0.0, -sz),
					sp_pos + Vector2(sz * 0.65, 0.0),
					sp_pos + Vector2(0.0, sz),
					sp_pos + Vector2(-sz * 0.65, 0.0),
				])
				draw_colored_polygon(pts, sp_col)
var _last_legend_defs: Dictionary = {}
var _last_card_defs: Dictionary = {}
var _last_inspector_legend_id: String = ""
var _last_end_screen_args: Dictionary = {}

# Live setting labels & values mirrored into Title / Pause menus
var setting_slowmo_label: String = "Làm Chậm: 0.25x"
var setting_mute_label: String = "Âm Thanh: Bật"
var setting_xray_label: String = "XEM THỬ LỚP X-RAY (V)"
var setting_bgm_slider: float = 1.0
var setting_sfx_slider: float = 1.0
var setting_shake_strength: float = SettingsStore.DEFAULT_SHAKE_STRENGTH
var setting_reduce_flash: bool = false
var setting_reduce_motion: bool = false
var selected_hazard_level: int = 0
var active_run_summary: Dictionary = {}
var current_run_seed: int = 20261218
var _binder_tab: int = 0 # 0 = Legends Holo Grid, 1 = Milestones & Career Records

var _pause_bgm_slider: HSlider = null
var _pause_bgm_pct: Label = null
var _pause_sfx_slider: HSlider = null
var _pause_sfx_pct: Label = null
var _pause_shake_slider: HSlider = null
var _pause_shake_pct: Label = null
var _pause_flash_btn: Button = null
var _pause_motion_btn: Button = null


static func _get_autoload(aname: String) -> Node:
	var ml := Engine.get_main_loop()
	if ml is SceneTree:
		return (ml as SceneTree).root.get_node_or_null("/root/" + aname)
	return null


static func _loc() -> Node:
	return _get_autoload("Loc")


static func _data_reg() -> Node:
	return _get_autoload("DataRegistry")


static func _audio() -> Node:
	return _get_autoload("AudioManager")


static func get_glossary() -> Dictionary:
	var ln := _loc()
	if ln != null and String(ln.lang) == "VI":
		return KEYWORD_GLOSSARY_VI
	return KEYWORD_GLOSSARY_EN


static func extract_keywords_bbcode(text: String) -> String:
	var g := get_glossary()
	var out: Array[String] = []
	for kw in g.keys():
		if text.findn(kw) != -1:
			out.append(String(g[kw]))
	return "\n".join(out)


func _ready() -> void:
	theme = ShiftwardTheme.build_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false

	_backdrop = ColorRect.new()
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop.color = Color(0.03, 0.04, 0.07, 0.86)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_backdrop)

	# Selective Balatro-inspired Gothic Astral Swirl backdrop strictly for Booster Pack reveals!
	_booster_swirl = ColorRect.new()
	_booster_swirl.name = "BoosterAstralSwirlBackdrop"
	_booster_swirl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_booster_swirl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_booster_swirl.color = Color(1.0, 1.0, 1.0, 0.42)
	_booster_swirl.visible = false
	_booster_swirl_mat = ShaderMaterial.new()
	_booster_swirl_mat.shader = AstralSwirlShader
	_booster_swirl_mat.set_shader_parameter("diagonal_skew", 0.0)
	_booster_swirl_mat.set_shader_parameter("swirl_intensity", 0.72)
	_booster_swirl.material = _booster_swirl_mat
	add_child(_booster_swirl)

	_root_container = Control.new()
	_root_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root_container)

	_reveal_fx = _OverlayRevealFX.new()
	_reveal_fx.name = "OverlayRevealFX"
	_reveal_fx.owner_ov = self
	_reveal_fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_reveal_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reveal_fx.z_index = 200
	add_child(_reveal_fx)


func spawn_reveal_fx(global_pos: Vector2, color: Color, high_tier: bool, flash_allowed: bool) -> void:
	if _reveal_fx != null:
		_reveal_fx.spawn_fx(global_pos, color, high_tier, flash_allowed)


func _process(delta: float) -> void:
	if _booster_swirl != null and _booster_swirl.visible and _booster_swirl_mat != null:
		_booster_swirl_time += delta
		var calm := setting_reduce_motion or CardWidget.global_pom_quality == 0
		_booster_swirl_mat.set_shader_parameter("swirl_time", _booster_swirl_time * 0.55)
		_booster_swirl_mat.set_shader_parameter("reduce_motion", 1.0 if calm else 0.0)
		_booster_swirl_mat.set_shader_parameter("swirl_intensity", 0.32 if setting_reduce_flash else 0.76)


func hide_overlay() -> void:
	current_screen = ScreenId.NONE
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _booster_swirl != null:
		_booster_swirl.visible = false
	_clear_root()


func _clear_root() -> void:
	if _booster_swirl != null:
		_booster_swirl.visible = false
	_pause_bgm_slider = null
	_pause_bgm_pct = null
	_pause_sfx_slider = null
	_pause_sfx_pct = null
	_pause_shake_slider = null
	_pause_shake_pct = null
	_pause_flash_btn = null
	_pause_motion_btn = null
	if _reveal_fx != null:
		_reveal_fx.clear_fx()
	for ch in _root_container.get_children():
		ch.queue_free()


var _slider_grabber_tex: ImageTexture = null
var _slider_grabber_hi_tex: ImageTexture = null


func _get_brass_grabber_tex(highlight: bool = false) -> ImageTexture:
	if highlight and _slider_grabber_hi_tex != null:
		return _slider_grabber_hi_tex
	if not highlight and _slider_grabber_tex != null:
		return _slider_grabber_tex
	var sz := 16
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var cx := 7.5
	var cy := 7.5
	for y in range(sz):
		for x in range(sz):
			var d := absf(float(x) - cx) + absf(float(y) - cy)
			if d <= 7.2:
				if d > 5.8:
					img.set_pixel(x, y, Color("#12151E"))
				elif d > 4.2:
					var top_lit := (float(x) + float(y)) < (cx + cy)
					img.set_pixel(x, y, Color("#F6DF96") if (highlight or top_lit) else Color("#8C6928"))
				else:
					img.set_pixel(x, y, Color("#FFF4C8") if highlight else Color("#D4A74A"))
	var tex := ImageTexture.create_from_image(img)
	if highlight:
		_slider_grabber_hi_tex = tex
	else:
		_slider_grabber_tex = tex
	return tex


func _make_styled_slider(min_v: float, max_v: float, step_v: float, init_v: float, fill_col: Color) -> HSlider:
	var s := HSlider.new()
	s.min_value = min_v
	s.max_value = max_v
	s.step = step_v
	s.value = clampf(init_v, min_v, max_v)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.custom_minimum_size = Vector2(140, 22)
	s.focus_mode = Control.FOCUS_ALL

	var track := StyleBoxFlat.new()
	track.bg_color = ShiftwardTheme.COL_VOID
	track.border_color = ShiftwardTheme.COL_BRONZE_DEEP
	track.set_border_width_all(1)
	track.set_corner_radius_all(3)
	track.content_margin_top = 4
	track.content_margin_bottom = 4

	var area := StyleBoxFlat.new()
	area.bg_color = ShiftwardTheme.COL_BRASS if fill_col == ShiftwardTheme.COL_TEAL else ShiftwardTheme.COL_GOLD_BRIGHT
	area.set_corner_radius_all(3)
	area.content_margin_top = 4
	area.content_margin_bottom = 4

	var area_hi := area.duplicate()
	area_hi.bg_color = ShiftwardTheme.COL_AMBER_LIGHT

	s.add_theme_stylebox_override("slider", track)
	s.add_theme_stylebox_override("grabber_area", area)
	s.add_theme_stylebox_override("grabber_area_highlight", area_hi)
	# Replace default white Godot circles with sculpted antique-brass diamond medallions (D26)!
	s.add_theme_icon_override("grabber", _get_brass_grabber_tex(false))
	s.add_theme_icon_override("grabber_highlight", _get_brass_grabber_tex(true))
	s.add_theme_icon_override("grabber_disabled", _get_brass_grabber_tex(false))
	return s


func _reduce_flash_text() -> String:
	return "%s: %s" % [Loc.t("lbl_reduce_flash"), Loc.t("opt_on") if setting_reduce_flash else Loc.t("opt_off")]


func _reduce_motion_text() -> String:
	return "%s: %s" % [Loc.t("lbl_reduce_motion"), Loc.t("opt_on") if setting_reduce_motion else Loc.t("opt_off")]


func sync_pause_settings_controls() -> void:
	var am := _audio()
	if am != null:
		setting_bgm_slider = clampf(float(am.bgm_slider), 0.0, 1.0)
		setting_sfx_slider = clampf(float(am.sfx_slider), 0.0, 1.0)
	if _pause_bgm_slider != null:
		_pause_bgm_slider.set_value_no_signal(setting_bgm_slider)
	if _pause_bgm_pct != null:
		_pause_bgm_pct.text = "%d%%" % int(round(setting_bgm_slider * 100.0))
	if _pause_sfx_slider != null:
		_pause_sfx_slider.set_value_no_signal(setting_sfx_slider)
	if _pause_sfx_pct != null:
		_pause_sfx_pct.text = "%d%%" % int(round(setting_sfx_slider * 100.0))
	var clamped_shake := clampf(setting_shake_strength, 0.0, 1.0)
	if _pause_shake_slider != null:
		_pause_shake_slider.set_value_no_signal(clamped_shake)
	if _pause_shake_pct != null:
		_pause_shake_pct.text = "%d%%" % int(round(clamped_shake * 100.0))
	if _pause_flash_btn != null:
		_pause_flash_btn.text = _reduce_flash_text()
	if _pause_motion_btn != null:
		_pause_motion_btn.text = _reduce_motion_text()


func refresh_locale() -> void:
	match current_screen:
		ScreenId.TITLE:
			show_title_screen()
		ScreenId.PAUSE:
			show_pause_menu()
		ScreenId.HOW_TO_PLAY:
			show_how_to_play(_return_screen_after_help)
		ScreenId.BINDER:
			if _last_binder_ref != null:
				show_binder(_last_binder_ref, _last_legend_defs, _last_card_defs)
		ScreenId.INSPECTOR:
			if _last_binder_ref != null and _last_inspector_legend_id != "":
				show_collector_inspector(_last_inspector_legend_id, _last_binder_ref, _last_legend_defs, _last_card_defs)


func _make_cta(
	text: String,
	bg: Color,
	border: Color,
	txt_col: Color = ShiftwardTheme.COL_OBSIDIAN_INK,
	min_sz: Vector2 = Vector2(200, 40),
	use_ornate_gold: bool = false,
	compact_pm: bool = false
) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_sz
	b.focus_mode = Control.FOCUS_ALL
	var styles := ShiftwardTheme.make_cta_button_styles(bg, border, use_ornate_gold, compact_pm)
	for k in styles.keys():
		b.add_theme_stylebox_override(k, styles[k])
	b.add_theme_color_override("font_color", txt_col)
	b.add_theme_color_override("font_hover_color", txt_col)
	b.add_theme_color_override("font_focus_color", txt_col)
	b.add_theme_color_override("font_pressed_color", txt_col)
	b.add_theme_color_override("font_disabled_color", Color("#6C7380"))
	b.add_theme_font_size_override("font_size", 13)
	return b


func _create_centered_modal(min_sz: Vector2, border_col: Color = ShiftwardTheme.COL_AMBER, pad: int = 20) -> VBoxContainer:
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root_container.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = min_sz
	var tint := Color(1.06, 0.89, 0.89, 1.0) if border_col == ShiftwardTheme.COL_DANGER else Color.WHITE
	panel.add_theme_stylebox_override("panel", ShiftwardTheme.make_modal_panel(pad, tint, 40.0))
	center.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	panel.add_child(vb)
	return vb


# ==============================================================================
# 1. LIVE DIORAMA TITLE SCREEN + FEATURED HOLO SSR VESPERA PREVIEW
# ==============================================================================

func show_title_screen() -> void:
	_clear_root()
	current_screen = ScreenId.TITLE
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_backdrop.color = Color(0.0, 0.0, 0.0, 0.0)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_right", 38)
	margin.add_theme_constant_override("margin_left", 36)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_bottom", 22)
	_root_container.add_child(margin)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 20)
	margin.add_child(hbox)

	# Left Column: Craft Pill + Featured Live 3D Holo SSR Vespera Card + Bottom Controls
	var left_vb := VBoxContainer.new()
	left_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_vb.add_theme_constant_override("separation", 12)
	hbox.add_child(left_vb)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 10)
	left_vb.add_child(top_row)

	var top_pill := PanelContainer.new()
	top_pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	top_pill.add_theme_stylebox_override("panel", ShiftwardTheme.make_obsidian_pill_panel(Color(0.96, 0.97, 1.0, 0.96), 14.0, 6.0))
	var tp_lbl := Label.new()
	tp_lbl.text = Loc.t("title_pill_top")
	tp_lbl.add_theme_color_override("font_color", ShiftwardTheme.COL_GOLD_BRIGHT)
	tp_lbl.add_theme_font_size_override("font_size", 11)
	top_pill.add_child(tp_lbl)
	top_row.add_child(top_pill)

	# Prominent Language Toggle (TIẾNG VIỆT / ENGLISH)
	var lang_btn := _make_cta(Loc.t("btn_lang_title"), Color("#161A24"), ShiftwardTheme.COL_BRASS, Color("#EFE6D5"), Vector2(126, 32), false, true)
	lang_btn.name = "TitleLangButton"
	lang_btn.add_theme_font_size_override("font_size", 11)
	lang_btn.pressed.connect(func(): language_toggle_requested.emit())
	top_row.add_child(lang_btn)

	# Live Interactive SSR Vespera Holo Card Floating on Left Meadow!
	var spacer_top := Control.new()
	spacer_top.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_vb.add_child(spacer_top)

	var dr := _data_reg()
	if dr != null and dr.cards.has("L06"):
		var feat_row := HBoxContainer.new()
		feat_row.add_theme_constant_override("separation", 12)
		var vesp := CardWidget.new()
		vesp.custom_minimum_size = Vector2(186, 264)
		vesp.size = Vector2(186, 264)
		vesp.showcase_mode = true
		vesp.reduce_flashing = setting_reduce_flash
		vesp.reduce_camera_motion = setting_reduce_motion
		vesp.setup(9906, dr.cards["L06"], { "id": "L06", "finish_tier": 3, "seal_id": "RESONANT", "serial_tag": "006/006" }, dr.legends.get("L06", {}))
		feat_row.add_child(vesp)
		left_vb.add_child(feat_row)

	var bot_row := HBoxContainer.new()
	bot_row.add_theme_constant_override("separation", 10)
	left_vb.add_child(bot_row)

	var xray_preview_btn := _make_cta(setting_xray_label, Color("#141923"), ShiftwardTheme.COL_BRASS, ShiftwardTheme.COL_GOLD_BRIGHT, Vector2(216, 34), false, true)
	xray_preview_btn.add_theme_font_size_override("font_size", 11)
	xray_preview_btn.pressed.connect(func():
		xray_toggle_requested.emit()
		xray_preview_btn.text = setting_xray_label
	)
	bot_row.add_child(xray_preview_btn)

	var badge_pill := PanelContainer.new()
	badge_pill.add_theme_stylebox_override("panel", ShiftwardTheme.make_obsidian_pill_panel(Color(0.94, 0.95, 0.98, 0.94), 14.0, 6.0))
	var badge := Label.new()
	badge.text = Loc.t("title_badge_bot")
	badge.add_theme_color_override("font_color", Color("#D8CCB2"))
	badge.add_theme_font_size_override("font_size", 11)
	badge_pill.add_child(badge)
	bot_row.add_child(badge_pill)

	# Right Floating Ornate Obsidian-and-Gold Command Card
	var right_center := CenterContainer.new()
	hbox.add_child(right_center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(404, 0)
	card.add_theme_stylebox_override("panel", ShiftwardTheme.make_modal_panel(18, Color.WHITE, 40.0))
	right_center.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 7)
	card.add_child(vb)

	var crest_tex := ArtRegistry.get_ui_tex("title_crest")
	if crest_tex != null:
		var crest_rect := TextureRect.new()
		crest_rect.name = "TitleCrestIcon"
		crest_rect.texture = crest_tex
		crest_rect.custom_minimum_size = Vector2(220, 34)
		crest_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		crest_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		crest_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		crest_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(crest_rect)

	var kicker := Label.new()
	kicker.text = Loc.t("title_kicker")
	kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	kicker.add_theme_color_override("font_color", ShiftwardTheme.COL_GOLD_BRIGHT)
	kicker.add_theme_font_size_override("font_size", 10)
	vb.add_child(kicker)

	var title := Label.new()
	title.text = "SHIFTWARD"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", Color("#F0D484"))
	title.add_theme_color_override("font_shadow_color", Color(0.02, 0.02, 0.04, 0.85))
	title.add_theme_constant_override("shadow_offset_y", 2)
	title.add_theme_font_size_override("font_size", 36)
	title.add_theme_font_override("font", ShiftwardTheme.get_font_bold())
	vb.add_child(title)

	var sub_t := Label.new()
	sub_t.text = "— " + Loc.t("title_subtitle") + " —"
	sub_t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_t.add_theme_color_override("font_color", Color("#D8C7A8"))
	sub_t.add_theme_font_size_override("font_size", 13)
	sub_t.add_theme_font_override("font", ShiftwardTheme.get_font_bold())
	vb.add_child(sub_t)

	var pitch := Label.new()
	pitch.text = Loc.t("title_pitch")
	pitch.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pitch.autowrap_mode = TextServer.AUTOWRAP_WORD
	pitch.add_theme_color_override("font_color", Color("#E4DCCB"))
	pitch.add_theme_font_size_override("font_size", 12)
	vb.add_child(pitch)

	var h_sep := HSeparator.new()
	h_sep.modulate = Color(0.78, 0.61, 0.24, 0.55)
	vb.add_child(h_sep)

	# Compact Tectonic Hazard Difficulty Selector (Std | I | II | III)
	var haz_row := HBoxContainer.new()
	haz_row.name = "HazardSelectorRow"
	haz_row.alignment = BoxContainer.ALIGNMENT_CENTER
	haz_row.add_theme_constant_override("separation", 6)
	var haz_lbl := Label.new()
	haz_lbl.text = Loc.t("haz_lbl")
	haz_lbl.add_theme_color_override("font_color", ShiftwardTheme.COL_GOLD_BRIGHT)
	haz_lbl.add_theme_font_size_override("font_size", 11)
	haz_lbl.add_theme_font_override("font", ShiftwardTheme.get_font_bold())
	haz_row.add_child(haz_lbl)

	var haz_btns: Array[Button] = []
	for h_i in range(4):
		var is_sel := (selected_hazard_level == h_i)
		var hb := Button.new()
		hb.text = Loc.t("haz_%d" % h_i)
		hb.custom_minimum_size = Vector2(64 if h_i == 0 else 44, 30)
		hb.focus_mode = Control.FOCUS_ALL
		var hb_styles := ShiftwardTheme.make_compact_metal_chip_styles(is_sel)
		for sk in hb_styles.keys():
			hb.add_theme_stylebox_override(sk, hb_styles[sk])
		var hb_tc := ShiftwardTheme.COL_OBSIDIAN_INK if is_sel else Color("#E8DEC8")
		hb.add_theme_color_override("font_color", hb_tc)
		hb.add_theme_color_override("font_hover_color", ShiftwardTheme.COL_OBSIDIAN_INK if is_sel else ShiftwardTheme.COL_AMBER_LIGHT)
		hb.add_theme_color_override("font_focus_color", ShiftwardTheme.COL_OBSIDIAN_INK if is_sel else ShiftwardTheme.COL_AMBER_LIGHT)
		hb.add_theme_color_override("font_pressed_color", hb_tc)
		hb.name = "HazardBtn%d" % h_i
		hb.tooltip_text = Loc.t("haz_tip_%d" % h_i)
		hb.add_theme_font_size_override("font_size", 11)
		haz_btns.append(hb)
		var cap_h := h_i
		hb.pressed.connect(func():
			selected_hazard_level = cap_h
			for bi in range(haz_btns.size()):
				var sel := (bi == selected_hazard_level)
				var st_map := ShiftwardTheme.make_compact_metal_chip_styles(sel)
				for sk in st_map.keys():
					haz_btns[bi].add_theme_stylebox_override(sk, st_map[sk])
				var tc := ShiftwardTheme.COL_OBSIDIAN_INK if sel else Color("#E8DEC8")
				haz_btns[bi].add_theme_color_override("font_color", tc)
				haz_btns[bi].add_theme_color_override("font_hover_color", ShiftwardTheme.COL_OBSIDIAN_INK if sel else ShiftwardTheme.COL_AMBER_LIGHT)
				haz_btns[bi].add_theme_color_override("font_focus_color", ShiftwardTheme.COL_OBSIDIAN_INK if sel else ShiftwardTheme.COL_AMBER_LIGHT)
				haz_btns[bi].add_theme_color_override("font_pressed_color", tc)
			hazard_selected.emit(cap_h)
		)
		haz_row.add_child(hb)
	vb.add_child(haz_row)

	var has_save := not active_run_summary.is_empty()
	var save_wave := int(active_run_summary.get("wave", 1))
	var save_endless := bool(active_run_summary.get("endless", false))
	var cont_txt := Loc.tf("btn_continue_run_endless_fmt", [save_wave]) if save_endless else Loc.tf("btn_continue_run_fmt", [save_wave])
	var continue_btn := _make_cta(cont_txt, Color("#133A36"), ShiftwardTheme.COL_GOLD_BRIGHT, Color("#ECFDF5"), Vector2(340, 38))
	continue_btn.name = "ContinueRunButton"
	continue_btn.add_theme_font_size_override("font_size", 13)
	continue_btn.visible = has_save
	continue_btn.pressed.connect(func(): continue_run_requested.emit())
	vb.add_child(continue_btn)

	var play_btn := _make_cta(Loc.t("btn_play_campaign"), ShiftwardTheme.COL_AMBER, ShiftwardTheme.COL_AMBER_LIGHT, ShiftwardTheme.COL_OBSIDIAN_INK, Vector2(340, 42))
	play_btn.name = "PlayCampaignButton"
	play_btn.add_theme_font_size_override("font_size", 14)
	play_btn.pressed.connect(func(): start_campaign_requested.emit())
	vb.add_child(play_btn)

	var binder_btn := _make_cta(Loc.t("btn_binder"), Color("#151A26"), ShiftwardTheme.COL_BRASS, Color("#EFE6D5"), Vector2(340, 36))
	binder_btn.name = "OpenBinderButton"
	binder_btn.pressed.connect(func():
		_return_screen_after_binder = ScreenId.TITLE
		open_binder_requested.emit()
	)
	vb.add_child(binder_btn)

	var help_btn := _make_cta(Loc.t("btn_how_to_play"), Color("#141923"), ShiftwardTheme.COL_BRASS_DIM, ShiftwardTheme.COL_GOLD_BRIGHT, Vector2(340, 34), false, true)
	help_btn.pressed.connect(func(): show_how_to_play(ScreenId.TITLE))
	vb.add_child(help_btn)

	var opt_row := HBoxContainer.new()
	opt_row.alignment = BoxContainer.ALIGNMENT_CENTER
	opt_row.add_theme_constant_override("separation", 8)
	var b_slow := _make_cta(setting_slowmo_label, Color("#141923"), ShiftwardTheme.COL_BRASS_DIM, Color("#D8CCB2"), Vector2(166, 30), false, true)
	b_slow.add_theme_font_size_override("font_size", 11)
	b_slow.pressed.connect(func():
		slowmo_cycle_requested.emit()
		b_slow.text = setting_slowmo_label
	)
	var b_sfx := _make_cta(setting_mute_label, Color("#141923"), ShiftwardTheme.COL_BRASS_DIM, Color("#D8CCB2"), Vector2(166, 30), false, true)
	b_sfx.add_theme_font_size_override("font_size", 11)
	b_sfx.pressed.connect(func():
		mute_toggle_requested.emit()
		b_sfx.text = setting_mute_label
	)
	opt_row.add_child(b_slow)
	opt_row.add_child(b_sfx)
	vb.add_child(opt_row)

	var foot := Label.new()
	foot.text = Loc.t("title_foot")
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	foot.add_theme_color_override("font_color", Color("#9C9380"))
	foot.add_theme_font_size_override("font_size", 10)
	vb.add_child(foot)

	if has_save:
		continue_btn.grab_focus.call_deferred()
	else:
		play_btn.grab_focus.call_deferred()


# ==============================================================================
# 2. HOLO BOOSTER PACK REWARD OVERLAY (TEAR OPEN -> SCANLINE REVEAL -> CLAIM!)
# ==============================================================================

func show_booster_offer(wave_cleared: int, booster_pack: Array[Dictionary], card_defs: Dictionary, legend_defs: Dictionary) -> void:
	_clear_root()
	current_screen = ScreenId.DRAFT
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_backdrop.color = Color(0.03, 0.04, 0.07, 0.88)
	if _booster_swirl != null:
		_booster_swirl.visible = true
		_booster_swirl_time = 0.0

	var vb := _create_centered_modal(Vector2(860, 520), ShiftwardTheme.COL_AMBER, 18)

	var title := Label.new()
	title.text = Loc.tf("booster_title_fmt", [wave_cleared])
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", ShiftwardTheme.COL_AMBER)
	title.add_theme_font_size_override("font_size", 21)
	title.add_theme_font_override("font", ShiftwardTheme.get_font_bold())
	vb.add_child(title)

	var sub := Label.new()
	sub.text = Loc.t("booster_sub")
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_color_override("font_color", Color("#A8B4C4"))
	sub.add_theme_font_size_override("font_size", 12)
	vb.add_child(sub)

	var hbox := HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 20)
	vb.add_child(hbox)

	var revealed_flags: Array[bool] = []
	var reveal_only_callables: Array[Callable] = []
	var rev_all_ref: Array[Button] = [null]
	var first_focus: Button = null

	for i in range(booster_pack.size()):
		var entry: Dictionary = booster_pack[i]
		var cid := String(entry["id"])
		var cdef: Dictionary = card_defs.get(cid, {})
		var ldef: Dictionary = legend_defs.get(cid, {})
		var fin := int(entry.get("finish_tier", 0))
		var seal := String(entry.get("seal_id", ""))
		var is_h := bool(entry.get("is_heirloom", false))

		var slot_panel := PanelContainer.new()
		slot_panel.name = "BoosterSlot_%d" % i
		slot_panel.custom_minimum_size = Vector2(248, 378)
		var bcol := Color("#FFE28A") if is_h else (ShiftwardTheme.COL_GOLD_BRIGHT if fin >= 3 else ShiftwardTheme.COL_BRASS_DIM)
		var sbg := Color("#1F180D") if is_h else (Color("#161926") if fin >= 3 else Color("#121722"))
		slot_panel.add_theme_stylebox_override("panel", ShiftwardTheme.make_obsidian_panel(sbg, bcol, 8, 12, true))
		hbox.add_child(slot_panel)

		var cvb := VBoxContainer.new()
		cvb.alignment = BoxContainer.ALIGNMENT_CENTER
		cvb.add_theme_constant_override("separation", 8)
		slot_panel.add_child(cvb)

		var cw := CardWidget.new()
		cw.name = "BoosterCard_%d" % i
		cw.custom_minimum_size = Vector2(166, 236)
		cw.size = Vector2(166, 236)
		cw.showcase_mode = true
		cw.show_card_back = true # Sealed Nano Banana 3 foil pack pouch until player clicks to tear open!
		cw.booster_pack_mode = true
		cw.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		cw.reduce_flashing = setting_reduce_flash
		cw.reduce_camera_motion = setting_reduce_motion
		cw.setup(8000 + i, cdef, entry, ldef)

		var cw_center := CenterContainer.new()
		cw_center.add_child(cw)
		cvb.add_child(cw_center)

		var meta_lbl := Label.new()
		meta_lbl.name = "BoosterMetaLabel_%d" % i
		meta_lbl.custom_minimum_size = Vector2(216, 40)
		meta_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		meta_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		meta_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		meta_lbl.add_theme_color_override("font_color", Color("#A8B4C6"))
		meta_lbl.add_theme_font_size_override("font_size", 11)
		# Avoid duplicating the exact button label right above the CTA button!
		meta_lbl.text = ("Gói Niêm Phong #%d  •  Ẩn Hạng Holo" % (i + 1)) if Loc.lang == "VI" else ("Sealed Pack #%d  •  Mystery Foil" % (i + 1))
		cvb.add_child(meta_lbl)

		var action_btn := _make_cta(Loc.t("pack_sealed_tap").replace("\n", " "), Color("#151A26"), ShiftwardTheme.COL_BRASS, Color("#EFE6D5"), Vector2(214, 36))
		action_btn.name = "BoosterActionBtn_%d" % i
		if first_focus == null:
			first_focus = action_btn
		cvb.add_child(action_btn)

		revealed_flags.append(false)
		var flipping: Array[bool] = [false]
		var cap_i := i

		var apply_revealed_ui := func() -> void:
			cw.show_card_back = false
			cw.reveal_wave = -1.0 if setting_reduce_flash else 0.0
			var fin_txt := Loc.t("finish_%d" % clampi(fin, 0, 4))
			var seal_txt := (" • " + Loc.seal_label(seal)) if seal != "" else ""
			meta_lbl.text = "%s%s" % [fin_txt, seal_txt]
			meta_lbl.add_theme_color_override("font_color", Color("#FFE28A") if fin >= 3 else ShiftwardTheme.COL_GOLD_BRIGHT)
			action_btn.text = Loc.t("btn_claim_card")
			var st := ShiftwardTheme.make_cta_button_styles(ShiftwardTheme.COL_AMBER, ShiftwardTheme.COL_AMBER_LIGHT)
			for k in st.keys():
				action_btn.add_theme_stylebox_override(k, st[k])
			action_btn.add_theme_color_override("font_color", ShiftwardTheme.COL_OBSIDIAN_INK)
			action_btn.add_theme_color_override("font_hover_color", ShiftwardTheme.COL_OBSIDIAN_INK)
			action_btn.add_theme_color_override("font_focus_color", ShiftwardTheme.COL_OBSIDIAN_INK)
			action_btn.add_theme_color_override("font_pressed_color", ShiftwardTheme.COL_OBSIDIAN_INK)
			var am := _audio()
			if am != null:
				am.play_sfx("booster_rip", "SFX_Combo", 0.0, 1.0)
				if fin >= 3:
					am.play_sfx("ssr_reveal", "SFX_Combo", 1.0, 1.0)
			booster_revealed.emit(cap_i, fin, cw.get_global_rect().get_center())

		var reveal_only_fn := func() -> void:
			if revealed_flags[cap_i] or flipping[0] or not cw.show_card_back:
				return
			revealed_flags[cap_i] = true
			flipping[0] = true
			var all_open := true
			for rf_v in revealed_flags:
				if not rf_v:
					all_open = false
					break
			if all_open and rev_all_ref[0] != null:
				rev_all_ref[0].visible = false
				rev_all_ref[0].disabled = true
			cw.pivot_offset = cw.size * 0.5
			if setting_reduce_motion:
				apply_revealed_ui.call()
				cw.scale = Vector2.ONE
				cw.modulate.a = 0.7
				var tw_r := cw.create_tween()
				tw_r.set_ignore_time_scale(true)
				tw_r.tween_property(cw, "modulate:a", 1.0, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
				tw_r.tween_callback(func(): flipping[0] = false)
			else:
				var tw := cw.create_tween()
				tw.set_ignore_time_scale(true)
				tw.tween_property(cw, "scale", Vector2(0.04, 1.03), 0.08).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
				tw.tween_callback(apply_revealed_ui)
				tw.tween_property(cw, "scale", Vector2.ONE, 0.20).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
				tw.tween_callback(func(): flipping[0] = false)

		var interact_fn := func() -> void:
			if flipping[0]:
				return
			if not revealed_flags[cap_i] and cw.show_card_back:
				reveal_only_fn.call()
			elif revealed_flags[cap_i]:
				booster_picked.emit(cap_i)

		action_btn.pressed.connect(interact_fn)
		cw.gui_input.connect(func(ev: InputEvent):
			if ev is InputEventMouseButton:
				var mb := ev as InputEventMouseButton
				if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
					interact_fn.call()
		)
		reveal_only_callables.append(reveal_only_fn)

	var bot_row := HBoxContainer.new()
	bot_row.alignment = BoxContainer.ALIGNMENT_CENTER
	bot_row.add_theme_constant_override("separation", 16)
	vb.add_child(bot_row)

	var rev_all := _make_cta(Loc.t("btn_reveal_all"), Color("#151A26"), ShiftwardTheme.COL_BRASS, ShiftwardTheme.COL_GOLD_BRIGHT, Vector2(220, 36))
	rev_all.name = "RevealAllButton"
	rev_all_ref[0] = rev_all
	rev_all.pressed.connect(func():
		for idx in range(reveal_only_callables.size()):
			if not revealed_flags[idx]:
				reveal_only_callables[idx].call()
	)
	bot_row.add_child(rev_all)

	var skip_btn := _make_cta(Loc.t("btn_skip_draft"), Color("#141923"), ShiftwardTheme.COL_BRASS_DIM, Color("#D8CCB2"), Vector2(280, 36))
	skip_btn.pressed.connect(func(): draft_chosen.emit("SKIP_HEAL"))
	bot_row.add_child(skip_btn)

	if first_focus != null:
		first_focus.grab_focus.call_deferred()


func show_draft_offer(wave_cleared: int, card_ids: Array[String], card_defs: Dictionary) -> void:
	## Compatibility wrapper building a rich Booster Pack if called with raw IDs
	var pack: Array[Dictionary] = []
	var dr := _data_reg()
	var ldefs: Dictionary = dr.legends if dr != null else {}
	for i in range(card_ids.size()):
		var cid := card_ids[i]
		pack.append({
			"id": cid,
			"finish_tier": mini(3, i + 1),
			"seal_id": ["SWIFT", "RESONANT", "BULWARK"][i % 3],
			"serial_tag": String(ldefs.get(cid, {}).get("serial", "RUNE")),
			"bonus_atk": 0, "bonus_def": 0, "awaken_lv": 1, "battle_mark": "",
		})
	show_booster_offer(wave_cleared, pack, card_defs, ldefs)


# ==============================================================================
# 3. COLLECTION BINDER (001/006..006/006) & 360° HOLO COLLECTOR INSPECTOR
# ==============================================================================

func show_binder(binder: BinderStore, legend_defs: Dictionary, card_defs: Dictionary, return_screen: int = -1) -> void:
	_clear_root()
	if return_screen != -1:
		_return_screen_after_binder = return_screen
	_last_binder_ref = binder
	_last_legend_defs = legend_defs
	_last_card_defs = card_defs
	current_screen = ScreenId.BINDER
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_backdrop.color = Color(0.03, 0.04, 0.07, 0.90)

	var vb := _create_centered_modal(Vector2(1060, 560), ShiftwardTheme.COL_AETHER, 16)
	vb.add_theme_constant_override("separation", 10)

	var hdr_row := HBoxContainer.new()
	vb.add_child(hdr_row)

	var title := Label.new()
	title.text = Loc.tf("binder_title_fmt", [binder.count_owned(), binder.heirlooms.size()])
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_color_override("font_color", ShiftwardTheme.COL_AMBER_LIGHT)
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_font_override("font", ShiftwardTheme.get_font_bold())
	hdr_row.add_child(title)

	var close_btn := _make_cta(Loc.t("binder_back"), Color("#261519"), ShiftwardTheme.COL_DANGER, Color("#F5C2C7"), Vector2(160, 32), false, true)
	close_btn.add_theme_font_size_override("font_size", 11)
	close_btn.pressed.connect(_close_binder_return)
	hdr_row.add_child(close_btn)

	# Compact Top Tab Bar (Legends 6-Card Grid | Milestones & Career Records)
	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 10)
	vb.add_child(tab_row)

	var tab_legends_btn := _make_cta(
		Loc.tf("binder_tab_legends_fmt", [binder.count_owned()]),
		ShiftwardTheme.COL_AMBER if _binder_tab == 0 else Color("#151A26"),
		ShiftwardTheme.COL_AMBER_LIGHT if _binder_tab == 0 else ShiftwardTheme.COL_BRASS_DIM,
		ShiftwardTheme.COL_OBSIDIAN_INK if _binder_tab == 0 else Color("#D8CCB2"),
		Vector2(240, 32),
		false,
		true
	)
	tab_legends_btn.name = "BinderTabLegendsBtn"
	tab_legends_btn.add_theme_font_size_override("font_size", 12)
	tab_legends_btn.pressed.connect(func():
		_binder_tab = 0
		show_binder(binder, legend_defs, card_defs)
	)
	tab_row.add_child(tab_legends_btn)

	var tab_ms_btn := _make_cta(
		Loc.tf("binder_tab_milestones_fmt", [binder.milestones.size()]),
		ShiftwardTheme.COL_AMBER if _binder_tab == 1 else Color("#151A26"),
		ShiftwardTheme.COL_AMBER_LIGHT if _binder_tab == 1 else ShiftwardTheme.COL_BRASS_DIM,
		ShiftwardTheme.COL_OBSIDIAN_INK if _binder_tab == 1 else Color("#D8CCB2"),
		Vector2(280, 32),
		false,
		true
	)
	tab_ms_btn.name = "BinderTabMilestonesBtn"
	tab_ms_btn.add_theme_font_size_override("font_size", 12)
	tab_ms_btn.pressed.connect(func():
		_binder_tab = 1
		show_binder(binder, legend_defs, card_defs)
	)
	tab_row.add_child(tab_ms_btn)

	if _binder_tab == 1:
		var c_bar := PanelContainer.new()
		c_bar.add_theme_stylebox_override("panel", ShiftwardTheme.make_obsidian_pill_panel(Color(0.98, 0.97, 0.94, 0.98), 16.0, 7.0))
		var top_haz := int(binder.career.get("highest_hazard", -1))
		var top_haz_str := Loc.t("haz_%d" % clampi(top_haz, 0, 3)) if top_haz >= 0 else Loc.t("career_haz_none")
		var c_lbl := Label.new()
		c_lbl.name = "CareerSummaryLabel"
		c_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		c_lbl.add_theme_color_override("font_color", Color("#EFE6D5"))
		c_lbl.add_theme_font_size_override("font_size", 12)
		c_lbl.text = Loc.tf("career_summary_fmt", [
			int(binder.career.get("runs_played", 0)),
			int(binder.career.get("victories", 0)),
			int(binder.career.get("best_score", 0)),
			int(binder.career.get("highest_wave", 0)),
			top_haz_str,
		])
		c_bar.add_child(c_lbl)
		vb.add_child(c_bar)

		var ms_grid := GridContainer.new()
		ms_grid.name = "MilestonesGrid"
		ms_grid.columns = 2
		ms_grid.add_theme_constant_override("h_separation", 12)
		ms_grid.add_theme_constant_override("v_separation", 8)
		ms_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_child(ms_grid)

		for mid in BinderStore.MILESTONE_IDS:
			var is_done := binder.has_milestone(mid)
			var m_card := PanelContainer.new()
			m_card.name = "MilestoneCard_" + mid
			m_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			m_card.custom_minimum_size = Vector2(490, 62)
			m_card.add_theme_stylebox_override("panel", ShiftwardTheme.make_obsidian_pill_panel(Color(1.02, 0.99, 0.92, 0.98) if is_done else Color(0.96, 0.97, 1.0, 0.96), 14.0, 10.0))

			var mvb := VBoxContainer.new()
			mvb.add_theme_constant_override("separation", 2)
			m_card.add_child(mvb)

			var m_top := HBoxContainer.new()
			m_top.add_theme_constant_override("separation", 7)
			m_top.alignment = BoxContainer.ALIGNMENT_CENTER
			var m_pip := _MilestonePip.new()
			m_pip.name = "MilestonePip_" + mid
			m_pip.unlocked = is_done
			m_top.add_child(m_pip)
			var m_name := Label.new()
			m_name.name = "MilestoneName_" + mid
			m_name.text = Loc.t(mid + "_name")
			m_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			m_name.add_theme_color_override("font_color", Color("#FFE28A") if is_done else Color("#94A3B8"))
			m_name.add_theme_font_size_override("font_size", 13)
			m_name.add_theme_font_override("font", ShiftwardTheme.get_font_bold())
			m_top.add_child(m_name)

			var m_badge := Label.new()
			m_badge.text = Loc.t("milestone_state_unlocked") if is_done else Loc.t("milestone_state_locked")
			m_badge.add_theme_color_override("font_color", Color("#34D399") if is_done else Color("#64748B"))
			m_badge.add_theme_font_size_override("font_size", 10)
			m_badge.add_theme_font_override("font", ShiftwardTheme.get_font_bold())
			m_top.add_child(m_badge)
			mvb.add_child(m_top)

			var m_desc := Label.new()
			m_desc.text = Loc.t(mid + "_desc")
			m_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			m_desc.add_theme_color_override("font_color", Color("#F1F5F9") if is_done else Color("#64748B"))
			m_desc.add_theme_font_size_override("font_size", 11)
			mvb.add_child(m_desc)

			ms_grid.add_child(m_card)

		tab_ms_btn.grab_focus.call_deferred()
		return

	var sub := Label.new()
	sub.text = Loc.t("binder_sub")
	sub.add_theme_color_override("font_color", Color("#94A3B8"))
	sub.add_theme_font_size_override("font_size", 12)
	vb.add_child(sub)

	var all_ids: Array[String] = []
	for k in legend_defs.keys():
		all_ids.append(String(k))
	all_ids.sort()
	if all_ids.is_empty():
		all_ids = ["L06"]

	var grid_ctr := CenterContainer.new()
	grid_ctr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid_ctr.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(grid_ctr)

	var grid := GridContainer.new()
	grid.columns = mini(6, maxi(1, all_ids.size()))
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 12)
	grid_ctr.add_child(grid)

	var first_btn: Button = null
	for lid in all_ids:
		var ldef: Dictionary = legend_defs.get(lid, {})
		var cdef: Dictionary = card_defs.get(lid, {})
		var owned := binder.is_owned(lid)
		var heirloom := binder.get_heirloom_for(lid)
		var best_fin := 4 if not heirloom.is_empty() else binder.get_best_finish(lid)

		var cell := PanelContainer.new()
		cell.custom_minimum_size = Vector2(154, 240)
		var bcol := Color("#FFE28A") if best_fin == 4 else (ShiftwardTheme.COL_BRASS if owned else ShiftwardTheme.COL_SLATE_BORDER)
		cell.add_theme_stylebox_override("panel", ShiftwardTheme.make_obsidian_panel(Color("#121622"), bcol, 6, 10, true))
		grid.add_child(cell)

		var cvb := VBoxContainer.new()
		cvb.alignment = BoxContainer.ALIGNMENT_CENTER
		cvb.add_theme_constant_override("separation", 4)
		cell.add_child(cvb)

		var cw := CardWidget.new()
		cw.custom_minimum_size = Vector2(130, 184)
		cw.size = Vector2(130, 184)
		cw.showcase_mode = true
		cw.show_card_back = not owned
		cw.reduce_flashing = setting_reduce_flash
		cw.reduce_camera_motion = setting_reduce_motion
		var inst := heirloom.duplicate(true) if not heirloom.is_empty() else {
			"id": lid,
			"finish_tier": best_fin if owned else 0,
			"seal_id": "",
			"serial_tag": String(ldef.get("serial", "001/006")),
			"bonus_atk": 0, "bonus_def": 0, "awaken_lv": 1, "battle_mark": "",
		}
		cw.setup(7000 + all_ids.find(lid), cdef, inst, ldef)
		var c_ctr := CenterContainer.new()
		c_ctr.add_child(cw)
		cvb.add_child(c_ctr)

		var elem_col := ShiftwardTheme.element_color(String(ldef.get("tag", "")))
		var tag_txt_col := Color("#EFE6D5").lerp(elem_col, 0.42) if owned else Color("#6C7380")
		var insp_btn := _make_cta(
			("%s · 360°" % String(ldef.get("serial", lid))) if owned else Loc.tf("binder_locked_fmt", [String(ldef.get("serial", lid))]),
			Color("#151A26") if owned else Color("#10141E"),
			ShiftwardTheme.COL_BRASS if owned else ShiftwardTheme.COL_BRASS_DIM,
			tag_txt_col,
			Vector2(138, 28),
			false,
			true
		)
		insp_btn.add_theme_font_size_override("font_size", 10)
		insp_btn.disabled = not owned
		var cap_lid := lid
		insp_btn.pressed.connect(func(): show_collector_inspector(cap_lid, binder, legend_defs, card_defs))
		cvb.add_child(insp_btn)
		if first_btn == null and owned:
			first_btn = insp_btn

	if first_btn != null:
		first_btn.grab_focus.call_deferred()


func show_collector_inspector(legend_id: String, binder: BinderStore, legend_defs: Dictionary, card_defs: Dictionary) -> void:
	_clear_root()
	_last_inspector_legend_id = legend_id
	_last_binder_ref = binder
	_last_legend_defs = legend_defs
	_last_card_defs = card_defs
	current_screen = ScreenId.INSPECTOR
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_backdrop.color = Color(0.02, 0.03, 0.06, 0.94)

	var ldef: Dictionary = legend_defs.get(legend_id, {})
	var cdef: Dictionary = card_defs.get(legend_id, {})
	var heirloom := binder.get_heirloom_for(legend_id)
	var accent := ShiftwardTheme.element_color(String(ldef.get("tag", "AETHER")))

	var vb := _create_centered_modal(Vector2(980, 580), accent, 20)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 28)
	vb.add_child(hbox)

	# LEFT: Giant 300x450 Interactive 360° Holo 3D POM + GGX Card!
	var left_col := VBoxContainer.new()
	left_col.alignment = BoxContainer.ALIGNMENT_CENTER
	left_col.add_theme_constant_override("separation", 10)
	hbox.add_child(left_col)

	var big_card := CardWidget.new()
	big_card.name = "CollectorBigHoloCard"
	big_card.custom_minimum_size = Vector2(304, 431)
	big_card.size = Vector2(304, 431)
	big_card.showcase_mode = true
	big_card.reduce_flashing = setting_reduce_flash
	big_card.reduce_camera_motion = setting_reduce_motion
	var start_fin := 4 if not heirloom.is_empty() else maxi(binder.get_best_finish(legend_id), 3 if String(ldef.get("rarity", "")) == "SSR" else 1)
	var start_inst := heirloom.duplicate(true) if not heirloom.is_empty() else {
		"id": legend_id, "finish_tier": start_fin, "seal_id": "",
		"serial_tag": String(ldef.get("serial", "006/006")),
		"bonus_atk": 0, "bonus_def": 0, "awaken_lv": 1, "battle_mark": "",
	}
	big_card.setup(9999, cdef, start_inst, ldef)
	big_card.reveal_wave = 0.0
	left_col.add_child(big_card)

	var ctrl_row := HBoxContainer.new()
	ctrl_row.alignment = BoxContainer.ALIGNMENT_CENTER
	ctrl_row.add_theme_constant_override("separation", 8)
	var flip_btn := _make_cta(Loc.t("btn_flip_card"), Color("#151A26"), ShiftwardTheme.COL_BRASS, ShiftwardTheme.COL_GOLD_BRIGHT, Vector2(168, 32), false, true)
	flip_btn.name = "InspectorFlipBtn"
	flip_btn.add_theme_font_size_override("font_size", 11)
	flip_btn.pressed.connect(func(): big_card.show_card_back = not big_card.show_card_back)
	ctrl_row.add_child(flip_btn)

	var clay_lbl := Loc.t("mode_clay_sculpt")
	var mode_names := ["3D HOLO", Loc.t("insp_compare_2d3d"), clay_lbl]
	var mode_prefix := Loc.t("insp_mode_prefix")
	var mode_btn := _make_cta(mode_prefix + mode_names[0], Color("#151A26"), ShiftwardTheme.COL_BRASS_DIM, Color("#EFE6D5"), Vector2(168, 32), false, true)
	mode_btn.name = "InspectorModeBtn"
	mode_btn.add_theme_font_size_override("font_size", 11)
	mode_btn.pressed.connect(func():
		var next_m := (big_card.debug_mode + 1) % 3
		big_card.set_debug_mode_live(next_m)
		mode_btn.text = mode_prefix + mode_names[next_m]
	)
	ctrl_row.add_child(mode_btn)
	left_col.add_child(ctrl_row)

	# RIGHT: Finish Tier Switcher + Light Controls + Full Bilingual Combat & Lore Sheet
	var right_col := VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.add_theme_constant_override("separation", 12)
	hbox.add_child(right_col)

	var name_lbl := Label.new()
	name_lbl.text = "%s — %s  [%s]" % [
		String(ldef.get("name", legend_id)),
		Loc.legend_title(legend_id, String(ldef.get("title", ""))),
		String(ldef.get("serial", "")),
	]
	name_lbl.add_theme_color_override("font_color", accent.lightened(0.25))
	name_lbl.add_theme_font_size_override("font_size", 22)
	name_lbl.add_theme_font_override("font", ShiftwardTheme.get_font_bold())
	right_col.add_child(name_lbl)

	var hint_lbl := Label.new()
	hint_lbl.text = Loc.t("insp_hint")
	hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	hint_lbl.add_theme_color_override("font_color", Color("#94A3B8"))
	hint_lbl.add_theme_font_size_override("font_size", 12)
	right_col.add_child(hint_lbl)

	# 5 Finish Tier Switcher Buttons (0=PBR, 1=SAR Etch, 2=Cosmos, 3=SSR Prism, 4=24K Gold!)
	var fin_row := HBoxContainer.new()
	fin_row.add_theme_constant_override("separation", 6)
	var fin_btns: Array[Button] = []
	var apply_fin_active := func(active_ft: int) -> void:
		for bi in range(fin_btns.size()):
			var b := fin_btns[bi]
			var is_act := (bi == active_ft)
			var b_bg := ShiftwardTheme.COL_AMBER if is_act else Color("#141923")
			var b_bdr := ShiftwardTheme.COL_AMBER_LIGHT if is_act else (Color("#FFE28A") if bi == 4 else ShiftwardTheme.COL_BRASS_DIM)
			var b_txt := ShiftwardTheme.COL_OBSIDIAN_INK if is_act else (ShiftwardTheme.COL_GOLD_BRIGHT if bi == 4 else Color("#CFC5B2"))
			var st_f := ShiftwardTheme.make_cta_button_styles(b_bg, b_bdr, false, true)
			for sk in st_f.keys():
				b.add_theme_stylebox_override(sk, st_f[sk])
			b.add_theme_color_override("font_color", b_txt)
			b.add_theme_color_override("font_hover_color", ShiftwardTheme.COL_OBSIDIAN_INK if is_act else ShiftwardTheme.COL_AMBER_LIGHT)
			b.add_theme_color_override("font_focus_color", b_txt)
			b.add_theme_color_override("font_pressed_color", b_txt)
	for ft in range(5):
		var fb := _make_cta(Loc.t("finish_%d" % ft), Color("#141923"), Color("#FFE28A") if ft == 4 else ShiftwardTheme.COL_BRASS_DIM, Color("#CFC5B2"), Vector2(108, 32), false, true)
		fb.name = "FinishTierBtn%d" % ft
		fb.add_theme_font_size_override("font_size", 11)
		fin_btns.append(fb)
		var cap_ft := ft
		fb.pressed.connect(func():
			big_card.set_finish_tier_live(cap_ft)
			big_card.reveal_wave = 0.0
			apply_fin_active.call(cap_ft)
		)
		fin_row.add_child(fb)
	apply_fin_active.call(start_fin)
	right_col.add_child(fin_row)

	# Full Lore & Tactical Stats Panel
	var info_panel := PanelContainer.new()
	info_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	info_panel.add_theme_stylebox_override("panel", ShiftwardTheme.make_obsidian_pill_panel(Color(0.96, 0.97, 1.0, 0.98), 18.0, 14.0))
	var rtl := RichTextLabel.new()
	rtl.bbcode_enabled = true
	rtl.scroll_active = true
	rtl.add_theme_font_size_override("normal_font_size", 13)

	var slot_s := Loc.t("slot_path") if String(ldef.get("deploy_slot", "HIGH")) == "PATH" else Loc.t("slot_high")
	var el_s := Loc.element_name(String(ldef.get("tag", "")))
	var ult_s := Loc.legend_ult_name(legend_id, String(ldef.get("overclock_ult", "")))
	var h_line := ("\n[color=#FFE28A][b]%s[/b] %s (%s)[/color]" % [
		Loc.t("insp_heirloom_lbl"), Loc.format_battle_mark(String(heirloom["battle_mark"])),
		Loc.tf("card_buff_pill_fmt", [int(heirloom["bonus_atk"]), int(heirloom["bonus_def"])])
	]) if not heirloom.is_empty() else ""

	rtl.text = (
		"[color=#FF9E2C][b]%s  •  %s  •  %s  •  %s[/b][/color]\n"
		+ "%s\n"
		+ "• [color=#FFD599][b]%s[/b][/color] %s\n"
		+ "• [color=#2EE6D6][b]%s[/b][/color] %s\n"
		+ "• [color=#E0AAFF][b]%s[/b][/color] %s\n"
		+ "• [color=#94A3B8][b]%s[/b][/color] %s%s"
	) % [
		el_s, slot_s, String(ldef.get("rarity", "R")), Loc.tf("insp_cost_fmt", [int(ldef.get("energy_cost", 1))]),
		Loc.tf("insp_stats_fmt", [int(ldef.get("atk", 100)), int(ldef.get("def", 100)), int(ldef.get("block", 0)), float(ldef.get("range", 2.5))]),
		Loc.t("insp_deploy_lbl"), Loc.card_build_desc(cdef),
		Loc.t("insp_shift_lbl"), Loc.card_shift_desc(cdef),
		Loc.tf("insp_ult_lbl", [ult_s]), Loc.legend_desc(ldef),
		Loc.t("insp_conduit_lbl"), Loc.legend_conduit_desc(ldef),
		h_line,
	]
	info_panel.add_child(rtl)
	right_col.add_child(info_panel)

	var back_btn := _make_cta(Loc.t("btn_back_binder"), ShiftwardTheme.COL_AMBER, ShiftwardTheme.COL_AMBER_LIGHT, ShiftwardTheme.COL_OBSIDIAN_INK, Vector2(260, 40))
	back_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back_btn.pressed.connect(func(): show_binder(binder, legend_defs, card_defs))
	right_col.add_child(back_btn)
	back_btn.grab_focus.call_deferred()


func _close_binder_return() -> void:
	if _return_screen_after_binder == ScreenId.TITLE:
		show_title_screen()
	elif _return_screen_after_binder == ScreenId.PAUSE:
		show_pause_menu()
	elif _return_screen_after_binder == ScreenId.END and not _last_end_screen_args.is_empty():
		show_end_screen(
			bool(_last_end_screen_args["victory"]),
			_last_end_screen_args["telemetry"] as Dictionary,
			_last_end_screen_args["mvp_candidates"] as Array[Dictionary],
			bool(_last_end_screen_args["engraved_done"])
		)
	elif _return_screen_after_binder == ScreenId.NONE:
		hud_modal_closed.emit()
	else:
		resume_requested.emit()


# ==============================================================================
# 4. PAUSE MENU & VISUAL HOW-TO-PLAY
# ==============================================================================

func show_pause_menu() -> void:
	_clear_root()
	current_screen = ScreenId.PAUSE
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_backdrop.color = Color(0.03, 0.04, 0.07, 0.82)

	var am := _audio()
	if am != null:
		setting_bgm_slider = clampf(float(am.bgm_slider), 0.0, 1.0)
		setting_sfx_slider = clampf(float(am.sfx_slider), 0.0, 1.0)

	var vb := _create_centered_modal(Vector2(520, 0), ShiftwardTheme.COL_TEAL, 16)
	vb.add_theme_constant_override("separation", 9)

	var title := Label.new()
	title.text = Loc.t("pause_title")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", ShiftwardTheme.COL_AMBER)
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_font_override("font", ShiftwardTheme.get_font_bold())
	vb.add_child(title)

	var resume_btn := _make_cta(Loc.t("btn_resume"), ShiftwardTheme.COL_AMBER, ShiftwardTheme.COL_AMBER_LIGHT, ShiftwardTheme.COL_OBSIDIAN_INK, Vector2(280, 40))
	resume_btn.name = "ResumeButton"
	resume_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	resume_btn.pressed.connect(func(): resume_requested.emit())
	vb.add_child(resume_btn)

	var nav_row := HBoxContainer.new()
	nav_row.alignment = BoxContainer.ALIGNMENT_CENTER
	nav_row.add_theme_constant_override("separation", 10)
	var binder_btn := _make_cta(Loc.t("btn_binder"), Color("#151A26"), ShiftwardTheme.COL_BRASS, Color("#EFE6D5"), Vector2(228, 36), false, true)
	binder_btn.name = "PauseBinderButton"
	binder_btn.add_theme_font_size_override("font_size", 11)
	binder_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	binder_btn.pressed.connect(func():
		_return_screen_after_binder = ScreenId.PAUSE
		open_binder_requested.emit()
	)
	var help_btn := _make_cta(Loc.t("btn_how_to_play"), Color("#151A26"), ShiftwardTheme.COL_BRASS_DIM, ShiftwardTheme.COL_GOLD_BRIGHT, Vector2(228, 36), false, true)
	help_btn.name = "PauseGuideButton"
	help_btn.add_theme_font_size_override("font_size", 11)
	help_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	help_btn.pressed.connect(func(): show_how_to_play(ScreenId.PAUSE))
	nav_row.add_child(binder_btn)
	nav_row.add_child(help_btn)
	vb.add_child(nav_row)

	var util_row := HBoxContainer.new()
	util_row.alignment = BoxContainer.ALIGNMENT_CENTER
	util_row.add_theme_constant_override("separation", 8)
	var lang_btn := _make_cta(("NGÔN NGỮ: %s" % Loc.lang) if Loc.lang == "VI" else ("LANG: %s" % Loc.lang), Color("#151A26"), ShiftwardTheme.COL_BRASS, Color("#EFE6D5"), Vector2(150, 32), false, true)
	lang_btn.add_theme_font_size_override("font_size", 11)
	lang_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lang_btn.pressed.connect(func(): language_toggle_requested.emit())
	var b_slow := _make_cta(setting_slowmo_label, Color("#141923"), ShiftwardTheme.COL_BRASS_DIM, Color("#D8CCB2"), Vector2(150, 32), false, true)
	b_slow.add_theme_font_size_override("font_size", 11)
	b_slow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_slow.pressed.connect(func():
		slowmo_cycle_requested.emit()
		b_slow.text = setting_slowmo_label
	)
	var b_sfx := _make_cta(setting_mute_label, Color("#141923"), ShiftwardTheme.COL_BRASS_DIM, Color("#D8CCB2"), Vector2(150, 32), false, true)
	b_sfx.add_theme_font_size_override("font_size", 11)
	b_sfx.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_sfx.pressed.connect(func():
		mute_toggle_requested.emit()
		b_sfx.text = setting_mute_label
	)
	util_row.add_child(lang_btn)
	util_row.add_child(b_slow)
	util_row.add_child(b_sfx)
	vb.add_child(util_row)

	# Clean recessed Audio & Accessibility Panel (hairline brass border — no inner ornate corner flourishes!)
	var set_panel := PanelContainer.new()
	var set_sb := StyleBoxFlat.new()
	set_sb.bg_color = Color("#0A101B")
	set_sb.border_color = Color(ShiftwardTheme.COL_BRASS_DIM.r, ShiftwardTheme.COL_BRASS_DIM.g, ShiftwardTheme.COL_BRASS_DIM.b, 0.58)
	set_sb.set_border_width_all(1)
	set_sb.border_width_top = 2
	set_sb.set_corner_radius_all(6)
	set_sb.content_margin_left = 14.0
	set_sb.content_margin_right = 14.0
	set_sb.content_margin_top = 12.0
	set_sb.content_margin_bottom = 12.0
	set_panel.add_theme_stylebox_override("panel", set_sb)
	var svb := VBoxContainer.new()
	svb.add_theme_constant_override("separation", 8)
	set_panel.add_child(svb)

	var set_hdr := Label.new()
	set_hdr.text = Loc.t("lbl_settings_hdr")
	set_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	set_hdr.add_theme_color_override("font_color", ShiftwardTheme.COL_GOLD_BRIGHT)
	set_hdr.add_theme_font_size_override("font_size", 10)
	set_hdr.add_theme_font_override("font", ShiftwardTheme.get_font_bold())
	svb.add_child(set_hdr)

	var bgm_row := HBoxContainer.new()
	bgm_row.add_theme_constant_override("separation", 8)
	var bgm_lbl := Label.new()
	bgm_lbl.text = Loc.t("lbl_bgm_vol")
	bgm_lbl.custom_minimum_size = Vector2(118, 0)
	bgm_lbl.add_theme_color_override("font_color", Color("#E2E8F0"))
	bgm_lbl.add_theme_font_size_override("font_size", 11)
	_pause_bgm_slider = _make_styled_slider(0.0, 1.0, 0.05, setting_bgm_slider, ShiftwardTheme.COL_TEAL)
	_pause_bgm_slider.name = "BgmVolumeSlider"
	_pause_bgm_pct = Label.new()
	_pause_bgm_pct.custom_minimum_size = Vector2(40, 0)
	_pause_bgm_pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_pause_bgm_pct.add_theme_color_override("font_color", ShiftwardTheme.COL_AMBER_LIGHT)
	_pause_bgm_pct.add_theme_font_size_override("font_size", 11)
	_pause_bgm_slider.value_changed.connect(func(v: float):
		setting_bgm_slider = v
		if _pause_bgm_pct != null:
			_pause_bgm_pct.text = "%d%%" % int(round(v * 100.0))
		bgm_volume_changed.emit(v)
	)
	bgm_row.add_child(bgm_lbl)
	bgm_row.add_child(_pause_bgm_slider)
	bgm_row.add_child(_pause_bgm_pct)
	svb.add_child(bgm_row)

	var sfx_row := HBoxContainer.new()
	sfx_row.add_theme_constant_override("separation", 8)
	var sfx_lbl := Label.new()
	sfx_lbl.text = Loc.t("lbl_sfx_vol")
	sfx_lbl.custom_minimum_size = Vector2(118, 0)
	sfx_lbl.add_theme_color_override("font_color", Color("#E2E8F0"))
	sfx_lbl.add_theme_font_size_override("font_size", 11)
	_pause_sfx_slider = _make_styled_slider(0.0, 1.0, 0.05, setting_sfx_slider, ShiftwardTheme.COL_AMBER)
	_pause_sfx_slider.name = "SfxVolumeSlider"
	_pause_sfx_pct = Label.new()
	_pause_sfx_pct.custom_minimum_size = Vector2(40, 0)
	_pause_sfx_pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_pause_sfx_pct.add_theme_color_override("font_color", ShiftwardTheme.COL_AMBER_LIGHT)
	_pause_sfx_pct.add_theme_font_size_override("font_size", 11)
	_pause_sfx_slider.value_changed.connect(func(v: float):
		setting_sfx_slider = v
		if _pause_sfx_pct != null:
			_pause_sfx_pct.text = "%d%%" % int(round(v * 100.0))
		sfx_volume_changed.emit(v)
	)
	sfx_row.add_child(sfx_lbl)
	sfx_row.add_child(_pause_sfx_slider)
	sfx_row.add_child(_pause_sfx_pct)
	svb.add_child(sfx_row)

	var shake_row := HBoxContainer.new()
	shake_row.add_theme_constant_override("separation", 8)
	var shake_lbl := Label.new()
	shake_lbl.text = Loc.t("lbl_shake_strength")
	shake_lbl.custom_minimum_size = Vector2(118, 0)
	shake_lbl.add_theme_color_override("font_color", Color("#E2E8F0"))
	shake_lbl.add_theme_font_size_override("font_size", 11)
	_pause_shake_slider = _make_styled_slider(0.0, 1.0, 0.05, setting_shake_strength, ShiftwardTheme.COL_TEAL)
	_pause_shake_slider.name = "ShakeStrengthSlider"
	_pause_shake_pct = Label.new()
	_pause_shake_pct.custom_minimum_size = Vector2(40, 0)
	_pause_shake_pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_pause_shake_pct.add_theme_color_override("font_color", ShiftwardTheme.COL_AMBER_LIGHT)
	_pause_shake_pct.add_theme_font_size_override("font_size", 11)
	_pause_shake_slider.value_changed.connect(func(v: float):
		setting_shake_strength = v
		if _pause_shake_pct != null:
			_pause_shake_pct.text = "%d%%" % int(round(v * 100.0))
		shake_strength_changed.emit(v)
	)
	shake_row.add_child(shake_lbl)
	shake_row.add_child(_pause_shake_slider)
	shake_row.add_child(_pause_shake_pct)
	svb.add_child(shake_row)

	var access_row := HBoxContainer.new()
	access_row.alignment = BoxContainer.ALIGNMENT_CENTER
	access_row.add_theme_constant_override("separation", 10)
	_pause_flash_btn = _make_cta(_reduce_flash_text(), Color("#141923"), ShiftwardTheme.COL_BRASS_DIM, Color("#EFE6D5"), Vector2(214, 34), false, true)
	_pause_flash_btn.name = "ReduceFlashButton"
	_pause_flash_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pause_flash_btn.add_theme_font_size_override("font_size", 11)
	_pause_flash_btn.pressed.connect(func():
		reduce_flash_toggle_requested.emit()
		if _pause_flash_btn != null:
			_pause_flash_btn.text = _reduce_flash_text()
	)
	_pause_motion_btn = _make_cta(_reduce_motion_text(), Color("#141923"), ShiftwardTheme.COL_BRASS_DIM, Color("#EFE6D5"), Vector2(214, 34), false, true)
	_pause_motion_btn.name = "ReduceMotionButton"
	_pause_motion_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pause_motion_btn.add_theme_font_size_override("font_size", 11)
	_pause_motion_btn.pressed.connect(func():
		reduce_motion_toggle_requested.emit()
		if _pause_motion_btn != null:
			_pause_motion_btn.text = _reduce_motion_text()
	)
	access_row.add_child(_pause_flash_btn)
	access_row.add_child(_pause_motion_btn)
	svb.add_child(access_row)
	vb.add_child(set_panel)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	var rst_btn := _make_cta(Loc.t("btn_restart"), Color("#2B161A"), ShiftwardTheme.COL_DANGER, Color("#F5C2C7"), Vector2(228, 36), false, true)
	rst_btn.add_theme_font_size_override("font_size", 11)
	rst_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rst_btn.pressed.connect(func(): restart_requested.emit())
	var ttl_btn := _make_cta(Loc.t("btn_title"), Color("#141923"), ShiftwardTheme.COL_BRASS_DIM, Color("#D8CCB2"), Vector2(228, 36), false, true)
	ttl_btn.add_theme_font_size_override("font_size", 11)
	ttl_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ttl_btn.pressed.connect(func(): return_to_title_requested.emit())
	row.add_child(rst_btn)
	row.add_child(ttl_btn)
	vb.add_child(row)

	var seed_lbl := Label.new()
	seed_lbl.name = "PauseSeedLabel"
	seed_lbl.text = Loc.tf("seed_fmt", [current_run_seed])
	seed_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	seed_lbl.add_theme_color_override("font_color", ShiftwardTheme.COL_MUTED)
	seed_lbl.add_theme_font_size_override("font_size", 10)
	vb.add_child(seed_lbl)

	sync_pause_settings_controls()

	# Strict 13-node modal focus trap (loops top <-> bottom and Tab/Shift+Tab inside pause_modal!)
	var focus_order: Array[Control] = [
		resume_btn, binder_btn, help_btn, lang_btn, b_slow, b_sfx,
		_pause_bgm_slider, _pause_sfx_slider, _pause_shake_slider,
		_pause_flash_btn, _pause_motion_btn, rst_btn, ttl_btn,
	]
	for i in range(focus_order.size()):
		var cur := focus_order[i]
		var prev_c := focus_order[(i - 1 + focus_order.size()) % focus_order.size()]
		var next_c := focus_order[(i + 1) % focus_order.size()]
		cur.focus_previous = cur.get_path_to(prev_c)
		cur.focus_next = cur.get_path_to(next_c)

	# Row-aware vertical/horizontal neighbors so arrow keys never escape the modal
	resume_btn.focus_neighbor_top = resume_btn.get_path_to(rst_btn)
	resume_btn.focus_neighbor_bottom = resume_btn.get_path_to(binder_btn)
	resume_btn.focus_neighbor_left = resume_btn.get_path_to(resume_btn)
	resume_btn.focus_neighbor_right = resume_btn.get_path_to(resume_btn)

	binder_btn.focus_neighbor_top = binder_btn.get_path_to(resume_btn)
	binder_btn.focus_neighbor_bottom = binder_btn.get_path_to(lang_btn)
	binder_btn.focus_neighbor_left = binder_btn.get_path_to(help_btn)
	binder_btn.focus_neighbor_right = binder_btn.get_path_to(help_btn)
	help_btn.focus_neighbor_top = help_btn.get_path_to(resume_btn)
	help_btn.focus_neighbor_bottom = help_btn.get_path_to(b_sfx)
	help_btn.focus_neighbor_left = help_btn.get_path_to(binder_btn)
	help_btn.focus_neighbor_right = help_btn.get_path_to(binder_btn)

	lang_btn.focus_neighbor_top = lang_btn.get_path_to(binder_btn)
	lang_btn.focus_neighbor_bottom = lang_btn.get_path_to(_pause_bgm_slider)
	lang_btn.focus_neighbor_left = lang_btn.get_path_to(b_sfx)
	lang_btn.focus_neighbor_right = lang_btn.get_path_to(b_slow)
	b_slow.focus_neighbor_top = b_slow.get_path_to(binder_btn)
	b_slow.focus_neighbor_bottom = b_slow.get_path_to(_pause_bgm_slider)
	b_slow.focus_neighbor_left = b_slow.get_path_to(lang_btn)
	b_slow.focus_neighbor_right = b_slow.get_path_to(b_sfx)
	b_sfx.focus_neighbor_top = b_sfx.get_path_to(help_btn)
	b_sfx.focus_neighbor_bottom = b_sfx.get_path_to(_pause_bgm_slider)
	b_sfx.focus_neighbor_left = b_sfx.get_path_to(b_slow)
	b_sfx.focus_neighbor_right = b_sfx.get_path_to(lang_btn)

	_pause_bgm_slider.focus_neighbor_top = _pause_bgm_slider.get_path_to(lang_btn)
	_pause_bgm_slider.focus_neighbor_bottom = _pause_bgm_slider.get_path_to(_pause_sfx_slider)
	_pause_sfx_slider.focus_neighbor_top = _pause_sfx_slider.get_path_to(_pause_bgm_slider)
	_pause_sfx_slider.focus_neighbor_bottom = _pause_sfx_slider.get_path_to(_pause_shake_slider)

	_pause_shake_slider.focus_neighbor_top = _pause_shake_slider.get_path_to(_pause_sfx_slider)
	_pause_shake_slider.focus_neighbor_bottom = _pause_shake_slider.get_path_to(_pause_flash_btn)

	_pause_flash_btn.focus_neighbor_top = _pause_flash_btn.get_path_to(_pause_shake_slider)
	_pause_flash_btn.focus_neighbor_bottom = _pause_flash_btn.get_path_to(rst_btn)
	_pause_flash_btn.focus_neighbor_left = _pause_flash_btn.get_path_to(_pause_motion_btn)
	_pause_flash_btn.focus_neighbor_right = _pause_flash_btn.get_path_to(_pause_motion_btn)

	_pause_motion_btn.focus_neighbor_top = _pause_motion_btn.get_path_to(_pause_shake_slider)
	_pause_motion_btn.focus_neighbor_bottom = _pause_motion_btn.get_path_to(rst_btn)
	_pause_motion_btn.focus_neighbor_left = _pause_motion_btn.get_path_to(_pause_flash_btn)
	_pause_motion_btn.focus_neighbor_right = _pause_motion_btn.get_path_to(_pause_flash_btn)

	rst_btn.focus_neighbor_top = rst_btn.get_path_to(_pause_flash_btn)
	rst_btn.focus_neighbor_bottom = rst_btn.get_path_to(resume_btn)
	rst_btn.focus_neighbor_left = rst_btn.get_path_to(ttl_btn)
	rst_btn.focus_neighbor_right = rst_btn.get_path_to(ttl_btn)
	ttl_btn.focus_neighbor_top = ttl_btn.get_path_to(_pause_motion_btn)
	ttl_btn.focus_neighbor_bottom = ttl_btn.get_path_to(resume_btn)
	ttl_btn.focus_neighbor_left = ttl_btn.get_path_to(rst_btn)
	ttl_btn.focus_neighbor_right = ttl_btn.get_path_to(rst_btn)

	resume_btn.grab_focus.call_deferred()


func show_how_to_play(return_to: int = ScreenId.TITLE) -> void:
	_clear_root()
	_return_screen_after_help = return_to
	current_screen = ScreenId.HOW_TO_PLAY
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_backdrop.color = Color(0.03, 0.04, 0.07, 0.88)

	var vb := _create_centered_modal(Vector2(820, 440), ShiftwardTheme.COL_TEAL, 16)
	vb.add_theme_constant_override("separation", 10)

	var title := Label.new()
	title.text = Loc.t("htp_title")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", ShiftwardTheme.COL_AMBER)
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_font_override("font", ShiftwardTheme.get_font_bold())
	vb.add_child(title)

	var cols := HBoxContainer.new()
	cols.alignment = BoxContainer.ALIGNMENT_CENTER
	cols.add_theme_constant_override("separation", 16)
	vb.add_child(cols)

	var pillars := [
		{
			"title": Loc.t("htp_p1_title"),
			"col": ShiftwardTheme.COL_AMBER,
			"lid": "L01",
			"body": Loc.t("htp_p1_body"),
		},
		{
			"title": Loc.t("htp_p2_title"),
			"col": ShiftwardTheme.COL_TEAL,
			"lid": "L04",
			"body": Loc.t("htp_p2_body"),
		},
		{
			"title": Loc.t("htp_p3_title"),
			"col": ShiftwardTheme.COL_AETHER,
			"lid": "L06",
			"body": Loc.t("htp_p3_body"),
		},
	]

	for p in pillars:
		var box := PanelContainer.new()
		box.custom_minimum_size = Vector2(246, 260)
		box.add_theme_stylebox_override("panel", ShiftwardTheme.make_obsidian_pill_panel(Color(0.96, 0.97, 1.0, 0.98), 14.0, 11.0))
		var bvb := VBoxContainer.new()
		bvb.add_theme_constant_override("separation", 6)
		box.add_child(bvb)

		var lbl := Label.new()
		lbl.text = String(p["title"])
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.add_theme_color_override("font_color", p["col"])
		lbl.add_theme_font_size_override("font_size", 12)
		lbl.add_theme_font_override("font", ShiftwardTheme.get_font_bold())
		bvb.add_child(lbl)

		var gb := ArtRegistry.get_legend_gbuffer(String(p["lid"]))
		if gb.has("albedo"):
			var tr := TextureRect.new()
			tr.texture = gb["albedo"] as Texture2D
			tr.custom_minimum_size = Vector2(216, 114)
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			bvb.add_child(tr)

		var desc := Label.new()
		desc.text = String(p["body"])
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD
		desc.add_theme_color_override("font_color", Color("#E2E8F0"))
		desc.add_theme_font_size_override("font_size", 11)
		bvb.add_child(desc)
		cols.add_child(box)

	var hk_panel := PanelContainer.new()
	hk_panel.add_theme_stylebox_override("panel", ShiftwardTheme.make_obsidian_pill_panel(Color(0.96, 0.97, 1.0, 0.98), 14.0, 10.0))
	var hk_vb := VBoxContainer.new()
	hk_vb.add_theme_constant_override("separation", 2)
	hk_panel.add_child(hk_vb)
	var hk_hdr := Label.new()
	hk_hdr.text = Loc.t("hotkeys_guide_hdr")
	hk_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hk_hdr.add_theme_color_override("font_color", ShiftwardTheme.COL_GOLD_BRIGHT)
	hk_hdr.add_theme_font_size_override("font_size", 10)
	hk_hdr.add_theme_font_override("font", ShiftwardTheme.get_font_bold())
	hk_vb.add_child(hk_hdr)
	var hk_body := Label.new()
	hk_body.text = Loc.t("hotkeys_guide_body")
	hk_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hk_body.autowrap_mode = TextServer.AUTOWRAP_WORD
	hk_body.add_theme_color_override("font_color", Color("#D8CCB2"))
	hk_body.add_theme_font_size_override("font_size", 11)
	hk_vb.add_child(hk_body)
	vb.add_child(hk_panel)

	var back_row := HBoxContainer.new()
	back_row.alignment = BoxContainer.ALIGNMENT_CENTER
	var back_btn := _make_cta(Loc.t("htp_back"), ShiftwardTheme.COL_AMBER, ShiftwardTheme.COL_AMBER_LIGHT, ShiftwardTheme.COL_OBSIDIAN_INK, Vector2(220, 40))
	back_btn.pressed.connect(func():
		if _return_screen_after_help == ScreenId.PAUSE:
			show_pause_menu()
		elif _return_screen_after_help == ScreenId.NONE:
			hud_modal_closed.emit()
		else:
			show_title_screen()
	)
	back_row.add_child(back_btn)
	vb.add_child(back_row)
	back_btn.grab_focus.call_deferred()


# ==============================================================================
# 5. RELIC VAULT OVERLAY
# ==============================================================================

func show_relic_offer(relic_ids: Array[String], relic_defs: Dictionary) -> void:
	_clear_root()
	current_screen = ScreenId.RELIC
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_backdrop.color = Color(0.03, 0.04, 0.07, 0.86)

	var vb := _create_centered_modal(Vector2(760, 410), ShiftwardTheme.COL_BRASS, 20)

	var title := Label.new()
	title.text = Loc.t("relic_title")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", ShiftwardTheme.COL_GOLD_BRIGHT)
	title.add_theme_font_size_override("font_size", 21)
	title.add_theme_font_override("font", ShiftwardTheme.get_font_bold())
	vb.add_child(title)

	var sub := Label.new()
	sub.text = Loc.t("relic_sub")
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_color_override("font_color", Color("#C9BFA9"))
	sub.add_theme_font_size_override("font_size", 13)
	vb.add_child(sub)

	var hbox := HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 18)
	vb.add_child(hbox)

	var first_btn: Button = null
	for rid in relic_ids:
		var rdef: Dictionary = relic_defs[rid]
		var rcol := Color(String(rdef.get("color", "#E8C97A")))
		var panel := PanelContainer.new()
		panel.custom_minimum_size = Vector2(220, 276)
		panel.add_theme_stylebox_override("panel", ShiftwardTheme.make_obsidian_panel(Color("#121722"), ShiftwardTheme.COL_BRASS, 7, 14, true))

		var rvb := VBoxContainer.new()
		rvb.add_theme_constant_override("separation", 8)
		panel.add_child(rvb)

		var icon_tex := ArtRegistry.get_relic_icon(rid)
		if icon_tex != null:
			var icon_ctr := CenterContainer.new()
			var icon_rect := TextureRect.new()
			icon_rect.name = "RelicIcon_%s" % rid
			icon_rect.texture = icon_tex
			icon_rect.custom_minimum_size = Vector2(64, 64)
			icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			icon_ctr.add_child(icon_rect)
			rvb.add_child(icon_ctr)

		var nm := Label.new()
		nm.text = Loc.relic_name(rdef)
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nm.add_theme_color_override("font_color", Color("#F0E4C8").lerp(rcol, 0.35))
		nm.add_theme_font_size_override("font_size", 15)
		nm.add_theme_font_override("font", ShiftwardTheme.get_font_bold())
		rvb.add_child(nm)

		var desc := Label.new()
		desc.text = Loc.relic_desc(rdef)
		desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD
		desc.add_theme_color_override("font_color", Color("#EFE6D5"))
		desc.add_theme_font_size_override("font_size", 12)
		desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		rvb.add_child(desc)

		var btn := _make_cta(Loc.t("btn_equip_relic"), ShiftwardTheme.COL_AMBER, ShiftwardTheme.COL_AMBER_LIGHT, ShiftwardTheme.COL_OBSIDIAN_INK, Vector2(184, 38))
		var cap_rid := rid
		btn.pressed.connect(func(): relic_chosen.emit(cap_rid))
		rvb.add_child(btn)
		if first_btn == null:
			first_btn = btn
		hbox.add_child(panel)

	if first_btn != null:
		first_btn.grab_focus.call_deferred()


# ==============================================================================
# 6. VICTORY / DEFEAT TELEMETRY SCORECARD + 24K GOLD HEIRLOOM ENGRAVING!
# ==============================================================================

func show_end_screen(victory: bool, telemetry: Dictionary, mvp_candidates: Array[Dictionary] = [], engraved_done: bool = false) -> void:
	_clear_root()
	_last_end_screen_args = {
		"victory": victory,
		"telemetry": telemetry.duplicate(true),
		"mvp_candidates": mvp_candidates.duplicate(true),
		"engraved_done": engraved_done,
	}
	current_screen = ScreenId.END
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_backdrop.color = Color(0.03, 0.04, 0.07, 0.90)

	var modal_w := 920.0 if victory else 840.0
	var modal_h := 540.0 if (victory and not mvp_candidates.is_empty()) else 0.0
	var vb := _create_centered_modal(Vector2(modal_w, modal_h), Color("#FFE28A") if victory else ShiftwardTheme.COL_DANGER, 18)

	var title := Label.new()
	title.text = Loc.t("victory_title") if victory else Loc.t("defeat_title")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", Color("#FFE28A") if victory else ShiftwardTheme.COL_DANGER)
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_font_override("font", ShiftwardTheme.get_font_bold())
	vb.add_child(title)

	# Permanent 24K Gold Heirloom Engraving Bar on Wave 5 Victory!
	if victory and not mvp_candidates.is_empty():
		var h_panel := PanelContainer.new()
		h_panel.add_theme_stylebox_override("panel", ShiftwardTheme.make_obsidian_panel(Color("#1C160C"), Color("#FFE28A"), 7, 12, true))
		var hvb := VBoxContainer.new()
		hvb.add_theme_constant_override("separation", 8)
		h_panel.add_child(hvb)

		var h_lbl := Label.new()
		h_lbl.text = Loc.t("heirloom_done") if engraved_done else Loc.t("heirloom_hdr")
		h_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		h_lbl.add_theme_color_override("font_color", Color("#FFE28A"))
		h_lbl.add_theme_font_size_override("font_size", 12)
		h_lbl.add_theme_font_override("font", ShiftwardTheme.get_font_bold())
		hvb.add_child(h_lbl)

		if not engraved_done:
			var mvp_row := HBoxContainer.new()
			mvp_row.alignment = BoxContainer.ALIGNMENT_CENTER
			mvp_row.add_theme_constant_override("separation", 14)
			for cand in mvp_candidates:
				var lid := String(cand["id"])
				var dr2 := _data_reg()
				var ldef: Dictionary = dr2.legends.get(lid, {}) if dr2 != null else {}
				var cdef: Dictionary = dr2.cards.get(lid, {}) if dr2 != null else {}
				var mbox := VBoxContainer.new()
				mbox.alignment = BoxContainer.ALIGNMENT_CENTER
				mbox.add_theme_constant_override("separation", 4)

				var cw := CardWidget.new()
				cw.custom_minimum_size = Vector2(114, 162)
				cw.size = Vector2(114, 162)
				cw.showcase_mode = true
				cw.reduce_flashing = setting_reduce_flash
				cw.reduce_camera_motion = setting_reduce_motion
				var is_already_engraved := bool(cand.get("is_heirloom", false))
				var preview_finish := 4 if is_already_engraved else clampi(int(cand.get("best_finish", 3 if String(ldef.get("rarity", "")) == "SSR" else 1)), 0, 3)
				var preview_mark := Loc.t("heirloom_badge_short") if is_already_engraved else ""
				cw.setup(6600, cdef, { "id": lid, "finish_tier": preview_finish, "seal_id": String(cand.get("seal_id", "RESONANT")), "serial_tag": String(ldef.get("serial", "001/006")), "battle_mark": preview_mark }, ldef)
				mbox.add_child(cw)

				var dmg_lbl := Label.new()
				dmg_lbl.text = Loc.tf("dmg_fmt_k", [String(ldef.get("name", lid)), float(cand.get("total_dmg", 0.0)) / 1000.0])
				dmg_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				dmg_lbl.add_theme_color_override("font_color", Color("#FFE5A3"))
				dmg_lbl.add_theme_font_size_override("font_size", 10)
				mbox.add_child(dmg_lbl)

				var ebtn := _make_cta(Loc.t("btn_engrave"), ShiftwardTheme.COL_AMBER, ShiftwardTheme.COL_AMBER_LIGHT, ShiftwardTheme.COL_OBSIDIAN_INK, Vector2(146, 30), false, true)
				ebtn.add_theme_font_size_override("font_size", 11)
				var cap_lid := lid
				ebtn.pressed.connect(func(): heirloom_engrave_requested.emit(cap_lid))
				mbox.add_child(ebtn)
				mvp_row.add_child(mbox)
			hvb.add_child(mvp_row)
		vb.add_child(h_panel)

	var grid_panel := PanelContainer.new()
	grid_panel.add_theme_stylebox_override("panel", ShiftwardTheme.make_obsidian_pill_panel(Color(0.96, 0.97, 1.0, 0.98), 18.0, 14.0))

	var builds := int(telemetry.get("build_uses", 0))
	var shifts := int(telemetry.get("shift_uses", 0))
	var shift_ratio := float(shifts) / maxf(1.0, float(builds + shifts)) * 100.0
	var max_hp_end := int(telemetry.get("max_core_hp", SimEngine.MAX_CORE_HP))
	var haz_lv := int(telemetry.get("hazard_level", 0))
	var haz_str := Loc.t("haz_%d" % clampi(haz_lv, 0, 3))
	var score_val := int(telemetry.get("run_score", 0))
	var w_reached := int(telemetry.get("wave_reached", 1))
	var w_str := Loc.tf("wave_endless_fmt", [w_reached]) if bool(telemetry.get("endless_mode", false)) else ("%d / 5" % w_reached)
	var end_seed := int(telemetry.get("seed", current_run_seed))

	var stats := RichTextLabel.new()
	stats.bbcode_enabled = true
	stats.fit_content = true
	stats.scroll_active = false
	stats.custom_minimum_size = Vector2(760, 78)
	stats.add_theme_font_size_override("normal_font_size", 12)
	stats.text = (
		"[color=#FF9E2C][b]%s[/b][/color]  |  %s: [color=#2EE6D6][b]%s[/b][/color]  |  %s: [color=#FFE28A][b]%d[/b][/color]  |  [color=#94A3B8]%s[/color]\n"
		+ "• %s: [b]%d / %d[/b]  |  %s: [b]%s[/b]  |  %s: [b]%d[/b]\n"
		+ "• %s  |  %s\n"
		+ "• %s: [color=#FF9E2C][b]%d[/b][/color]  |  %s: [b]%d[/b]  |  %s: [b]%d[/b]  |  %s: [b]%.1fs[/b]"
	) % [
		Loc.t("summary_hdr"),
		Loc.t("summary_hazard"), haz_str,
		Loc.t("summary_score"), score_val,
		Loc.tf("seed_fmt", [end_seed]),
		Loc.t("summary_core"), int(telemetry.get("core_hp_end", 0)), max_hp_end,
		Loc.t("summary_wave"), w_str,
		Loc.t("summary_kills"), int(telemetry.get("kills_total", 0)),
		Loc.tf("summary_deploys", [builds, int(telemetry.get("merges_done", 0))]),
		Loc.tf("summary_shifts", [shifts, shift_ratio]),
		Loc.t("summary_overclocks"), int(telemetry.get("overclock_triggers", 0)),
		Loc.t("summary_blocks"), int(telemetry.get("vanguard_blocks", 0)),
		Loc.t("summary_drags"), int(telemetry.get("vanguard_drags", 0)),
		Loc.t("summary_time"), float(telemetry.get("run_duration_sec", 0.0)),
	]
	grid_panel.add_child(stats)
	vb.add_child(grid_panel)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 10)

	if victory:
		var endless_btn := _make_cta(Loc.t("btn_continue_endless"), Color("#133A36"), ShiftwardTheme.COL_GOLD_BRIGHT, Color("#ECFDF5"), Vector2(236, 42))
		endless_btn.name = "ContinueEndlessButton"
		endless_btn.add_theme_font_size_override("font_size", 12)
		endless_btn.pressed.connect(func(): continue_endless_requested.emit())
		btn_row.add_child(endless_btn)

	var again_btn := _make_cta(Loc.t("btn_play_again"), ShiftwardTheme.COL_AMBER, ShiftwardTheme.COL_AMBER_LIGHT, ShiftwardTheme.COL_OBSIDIAN_INK, Vector2(236, 42))
	again_btn.name = "PlayAgainButton"
	again_btn.add_theme_font_size_override("font_size", 12)
	again_btn.pressed.connect(func(): restart_requested.emit())
	btn_row.add_child(again_btn)

	var binder_btn := _make_cta(Loc.t("btn_binder"), Color("#171C28"), ShiftwardTheme.COL_BRASS, Color("#EFE6D5"), Vector2(236, 42))
	binder_btn.name = "VictoryOpenBinderBtn"
	binder_btn.add_theme_font_size_override("font_size", 11)
	binder_btn.pressed.connect(func():
		_return_screen_after_binder = ScreenId.END
		open_binder_requested.emit()
	)
	btn_row.add_child(binder_btn)

	var title_btn := _make_cta(Loc.t("btn_title"), Color("#121722"), ShiftwardTheme.COL_BRASS_DIM, Color("#D8CCB2"), Vector2(136, 42))
	title_btn.add_theme_font_size_override("font_size", 12)
	title_btn.pressed.connect(func(): return_to_title_requested.emit())
	btn_row.add_child(title_btn)

	vb.add_child(btn_row)
	again_btn.grab_focus.call_deferred()
