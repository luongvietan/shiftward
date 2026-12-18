class_name OverlaysUI
extends Control
## Unified Bilingual Responsive Screen Stack & Collector Overlays for SHIFTWARD v0.4 — Legends of the Faultline.
## Includes:
## - Live 426x240 Highland Meadow Title Screen with featured live 3D Holo SSR Vespera preview & VI/EN toggle
## - Holo Booster Pack Opening Overlay (tear open 3 packs -> scanline reveal Finish Tier & Tectonic Seal -> claim)
## - Collection Binder (001/012..012/012) + 300x450 360° Holo 3D POM + GGX Collector Inspector (5 Finishes + Card Flip!)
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
signal shake_strength_cycle_requested()
signal reduce_flash_toggle_requested()

enum ScreenId { NONE = 0, TITLE = 1, PAUSE = 2, HOW_TO_PLAY = 3, DRAFT = 4, RELIC = 5, END = 6, BINDER = 7, INSPECTOR = 8 }

const KEYWORD_GLOSSARY_EN: Dictionary = {
	"Overclock": "[color=#FF9E2C][b]OVERCLOCK[/b][/color]: Shift into 3 distinct Elements (Line or L; AETHER = Wildcard) -> [b]x3.0-6.0 DMG[/b] + Legend Cut-In Ultimate!",
	"Conduit": "[color=#2EE6D6][b]CONDUIT[/b][/color]: Adjacent different-element Legends link for [b]+15% DMG[/b] + Element bonus (AETHER amplifies x1.35!).",
	"PATH": "[color=#3CE8B5][b][PATH] VANGUARD[/b][/color]: Stands directly on PATH_SLAB (0 BFS block!), pins 1-3 foes & drags them along when slab slides!",
	"Corrode": "[color=#7AE582][b]CORRODE[/b][/color]: Shreds enemy Armor down to [b]-35 negative Armor[/b] (+52.5% amplified damage!).",
	"Burn": "[color=#FF5A1F][b]BURN[/b][/color]: Deals 1.5 DMG per stack every 0.5s.",
	"Slow": "[color=#6EC1FF][b]SLOW[/b][/color]: -30% enemy speed. VOLT deals +20% bonus DMG vs Slowed foes.",
	"Shock": "[color=#00F0FF][b]SHOCK[/b][/color]: +20% DMG taken from Chain Lightning and Overclock.",
	"Heated": "[color=#FF7043][b]HEATED AXIS[/b][/color]: Sliding the same row twice costs +1E (2x = Locked). Cools each wave.",
}

const KEYWORD_GLOSSARY_VI: Dictionary = {
	"Overclock": "[color=#FF9E2C][b]QUÁ TẢI (OVERCLOCK)[/b][/color]: Trượt ghép 3 Hệ khác nhau (Hàng hoặc chữ L; AETHER vạn năng) -> [b]x3.0-6.0 ST[/b] + Tung Tuyệt Kỹ Cut-In!",
	"Conduit": "[color=#2EE6D6][b]LIÊN KẾT (CONDUIT)[/b][/color]: Huyền Thoại khác Hệ đứng cạnh nhau nhận [b]+15% ST[/b] + hiệu ứng Hệ (AETHER khuếch đại x1.35!).",
	"PATH": "[color=#3CE8B5][b]TIÊN PHONG [ĐƯỜNG][/b][/color]: Đứng ngay trên Lối Đi (KHÔNG chặn BFS!), ghìm 1-3 quái & kéo theo khi trượt bàn đá!",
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
var _root_container: Control
var _last_telemetry_json: String = ""
var _binder_preview_all: bool = false
var _last_binder_ref: BinderStore = null
var _last_legend_defs: Dictionary = {}
var _last_card_defs: Dictionary = {}
var _last_inspector_legend_id: String = ""
var _last_end_screen_args: Dictionary = {}

# Live setting labels & values mirrored into Title / Pause menus
var setting_slowmo_label: String = "Làm Chậm: 0.25x"
var setting_shake_label: String = "Rung Màn Hình: Bật"
var setting_mute_label: String = "Âm Thanh SFX: Bật"
var setting_xray_label: String = "XEM THỬ LỚP X-RAY (V)"
var setting_bgm_slider: float = 1.0
var setting_sfx_slider: float = 1.0
var setting_shake_strength: float = 1.0
var setting_reduce_flash: bool = false
var selected_hazard_level: int = 0
var active_run_summary: Dictionary = {}
var current_run_seed: int = 20261218
var _binder_tab: int = 0 # 0 = Legends Holo Grid, 1 = Milestones & Career Records

var _pause_bgm_slider: HSlider = null
var _pause_bgm_pct: Label = null
var _pause_sfx_slider: HSlider = null
var _pause_sfx_pct: Label = null
var _pause_shake_btn: Button = null
var _pause_flash_btn: Button = null


static func _loc() -> Node:
	return CardWidget._get_autoload("Loc")


static func _data_reg() -> Node:
	return CardWidget._get_autoload("DataRegistry")


static func _audio() -> Node:
	return CardWidget._get_autoload("AudioManager")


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

	_root_container = Control.new()
	_root_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root_container)


func hide_overlay() -> void:
	current_screen = ScreenId.NONE
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clear_root()


func _clear_root() -> void:
	_pause_bgm_slider = null
	_pause_bgm_pct = null
	_pause_sfx_slider = null
	_pause_sfx_pct = null
	_pause_shake_btn = null
	_pause_flash_btn = null
	for ch in _root_container.get_children():
		ch.queue_free()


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
	track.bg_color = Color("#0D121D")
	track.border_color = ShiftwardTheme.COL_SLATE_BORDER
	track.set_border_width_all(1)
	track.set_corner_radius_all(4)
	track.content_margin_top = 4
	track.content_margin_bottom = 4

	var area := StyleBoxFlat.new()
	area.bg_color = fill_col
	area.set_corner_radius_all(4)
	area.content_margin_top = 4
	area.content_margin_bottom = 4

	var area_hi := area.duplicate()
	area_hi.bg_color = fill_col.lightened(0.18)

	s.add_theme_stylebox_override("slider", track)
	s.add_theme_stylebox_override("grabber_area", area)
	s.add_theme_stylebox_override("grabber_area_highlight", area_hi)
	return s


func _shake_strength_text() -> String:
	var opt := Loc.t("opt_full")
	if setting_shake_strength <= 0.05:
		opt = Loc.t("opt_off")
	elif setting_shake_strength <= 0.75:
		opt = Loc.t("opt_half")
	return "%s: %s" % [Loc.t("lbl_shake_strength"), opt]


func _reduce_flash_text() -> String:
	return "%s: %s" % [Loc.t("lbl_reduce_flash"), Loc.t("opt_on") if setting_reduce_flash else Loc.t("opt_off")]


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
	if _pause_shake_btn != null:
		_pause_shake_btn.text = _shake_strength_text()
	if _pause_flash_btn != null:
		_pause_flash_btn.text = _reduce_flash_text()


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


func _make_cta(text: String, bg: Color, border: Color, txt_col: Color = Color("#0E1117"), min_sz: Vector2 = Vector2(200, 40)) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_sz
	b.focus_mode = Control.FOCUS_ALL
	var styles := ShiftwardTheme.make_cta_button_styles(bg, border)
	for k in styles.keys():
		b.add_theme_stylebox_override(k, styles[k])
	b.add_theme_color_override("font_color", txt_col)
	b.add_theme_color_override("font_hover_color", txt_col)
	b.add_theme_color_override("font_focus_color", txt_col)
	b.add_theme_font_size_override("font_size", 13)
	return b


func _create_centered_modal(min_sz: Vector2, border_col: Color = ShiftwardTheme.COL_AMBER, pad: int = 20) -> VBoxContainer:
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root_container.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = min_sz
	panel.add_theme_stylebox_override("panel", ShiftwardTheme.make_obsidian_panel(Color("#101520"), border_col, 8, pad, true))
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
	top_pill.add_theme_stylebox_override("panel", ShiftwardTheme.make_obsidian_panel(Color(0.05, 0.08, 0.12, 0.86), ShiftwardTheme.COL_TEAL, 6, 9))
	var tp_lbl := Label.new()
	tp_lbl.text = Loc.t("title_pill_top")
	tp_lbl.add_theme_color_override("font_color", ShiftwardTheme.COL_TEAL)
	tp_lbl.add_theme_font_size_override("font_size", 11)
	top_pill.add_child(tp_lbl)
	top_row.add_child(top_pill)

	# Prominent Language Toggle (TIẾNG VIỆT / ENGLISH)
	var lang_btn := _make_cta(Loc.t("btn_lang_title"), Color("#1C132D"), ShiftwardTheme.COL_AETHER, Color("#F3E8FF"), Vector2(126, 32))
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
		vesp.setup(9906, dr.cards["L06"], { "id": "L06", "finish_tier": 3, "seal_id": "RESONANT", "serial_tag": "006/006" }, dr.legends.get("L06", {}))
		feat_row.add_child(vesp)
		left_vb.add_child(feat_row)

	var bot_row := HBoxContainer.new()
	bot_row.add_theme_constant_override("separation", 10)
	left_vb.add_child(bot_row)

	var xray_preview_btn := _make_cta(setting_xray_label, Color(0.08, 0.15, 0.19, 0.90), ShiftwardTheme.COL_TEAL, ShiftwardTheme.COL_TEAL, Vector2(216, 34))
	xray_preview_btn.add_theme_font_size_override("font_size", 11)
	xray_preview_btn.pressed.connect(func():
		xray_toggle_requested.emit()
		xray_preview_btn.text = setting_xray_label
	)
	bot_row.add_child(xray_preview_btn)

	var badge_pill := PanelContainer.new()
	badge_pill.add_theme_stylebox_override("panel", ShiftwardTheme.make_obsidian_panel(Color(0.05, 0.07, 0.10, 0.86), ShiftwardTheme.COL_BRASS_DIM, 6, 8))
	var badge := Label.new()
	badge.text = Loc.t("title_badge_bot")
	badge.add_theme_color_override("font_color", Color("#E2E8F0"))
	badge.add_theme_font_size_override("font_size", 11)
	badge_pill.add_child(badge)
	bot_row.add_child(badge_pill)

	# Right Floating Obsidian Command Card
	var right_center := CenterContainer.new()
	hbox.add_child(right_center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(400, 0)
	card.add_theme_stylebox_override("panel", ShiftwardTheme.make_obsidian_panel(Color(0.06, 0.09, 0.14, 0.92), ShiftwardTheme.COL_BRASS, 10, 20, true))
	right_center.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	card.add_child(vb)

	var kicker := Label.new()
	kicker.text = Loc.t("title_kicker")
	kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	kicker.add_theme_color_override("font_color", ShiftwardTheme.COL_TEAL)
	kicker.add_theme_font_size_override("font_size", 10)
	vb.add_child(kicker)

	var title := Label.new()
	title.text = "SHIFTWARD"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", ShiftwardTheme.COL_AMBER)
	title.add_theme_font_size_override("font_size", 40)
	title.add_theme_font_override("font", ShiftwardTheme.get_font_bold())
	vb.add_child(title)

	var sub_t := Label.new()
	sub_t.text = "— " + Loc.t("title_subtitle") + " —"
	sub_t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_t.add_theme_color_override("font_color", Color("#E0AAFF"))
	sub_t.add_theme_font_size_override("font_size", 13)
	sub_t.add_theme_font_override("font", ShiftwardTheme.get_font_bold())
	vb.add_child(sub_t)

	var pitch := Label.new()
	pitch.text = Loc.t("title_pitch")
	pitch.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pitch.autowrap_mode = TextServer.AUTOWRAP_WORD
	pitch.add_theme_color_override("font_color", Color("#E2E8F0"))
	pitch.add_theme_font_size_override("font_size", 12)
	vb.add_child(pitch)

	vb.add_child(HSeparator.new())

	# Compact Tectonic Hazard Difficulty Selector (Std | I | II | III)
	var haz_row := HBoxContainer.new()
	haz_row.name = "HazardSelectorRow"
	haz_row.alignment = BoxContainer.ALIGNMENT_CENTER
	haz_row.add_theme_constant_override("separation", 6)
	var haz_lbl := Label.new()
	haz_lbl.text = Loc.t("haz_lbl")
	haz_lbl.add_theme_color_override("font_color", ShiftwardTheme.COL_AMBER_LIGHT)
	haz_lbl.add_theme_font_size_override("font_size", 11)
	haz_lbl.add_theme_font_override("font", ShiftwardTheme.get_font_bold())
	haz_row.add_child(haz_lbl)

	var haz_btns: Array[Button] = []
	var haz_colors: Array[Color] = [ShiftwardTheme.COL_TEAL, Color("#FACC15"), ShiftwardTheme.COL_AMBER, ShiftwardTheme.COL_DANGER]
	for h_i in range(4):
		var is_sel := (selected_hazard_level == h_i)
		var hcol: Color = haz_colors[h_i]
		var hb := _make_cta(
			Loc.t("haz_%d" % h_i),
			hcol if is_sel else Color("#141B29"),
			hcol.lightened(0.2) if is_sel else ShiftwardTheme.COL_SLATE_BORDER,
			Color("#0E1117") if is_sel else Color("#E2E8F0"),
			Vector2(62 if h_i == 0 else 44, 30)
		)
		hb.name = "HazardBtn%d" % h_i
		hb.tooltip_text = Loc.t("haz_tip_%d" % h_i)
		hb.add_theme_font_size_override("font_size", 11)
		haz_btns.append(hb)
		var cap_h := h_i
		hb.pressed.connect(func():
			selected_hazard_level = cap_h
			for bi in range(haz_btns.size()):
				var sel := (bi == selected_hazard_level)
				var bc: Color = haz_colors[bi]
				var st_map := ShiftwardTheme.make_cta_button_styles(bc if sel else Color("#141B29"), bc.lightened(0.2) if sel else ShiftwardTheme.COL_SLATE_BORDER)
				for sk in st_map.keys():
					haz_btns[bi].add_theme_stylebox_override(sk, st_map[sk])
				var tc := Color("#0E1117") if sel else Color("#E2E8F0")
				haz_btns[bi].add_theme_color_override("font_color", tc)
				haz_btns[bi].add_theme_color_override("font_hover_color", tc)
				haz_btns[bi].add_theme_color_override("font_focus_color", tc)
			hazard_selected.emit(cap_h)
		)
		haz_row.add_child(hb)
	vb.add_child(haz_row)

	var has_save := not active_run_summary.is_empty()
	var save_wave := int(active_run_summary.get("wave", 1))
	var save_endless := bool(active_run_summary.get("endless", false))
	var cont_txt := Loc.tf("btn_continue_run_endless_fmt", [save_wave]) if save_endless else Loc.tf("btn_continue_run_fmt", [save_wave])
	var continue_btn := _make_cta(cont_txt, Color("#0F766E"), Color("#34D399"), Color("#ECFDF5"), Vector2(340, 38))
	continue_btn.name = "ContinueRunButton"
	continue_btn.add_theme_font_size_override("font_size", 13)
	continue_btn.visible = has_save
	continue_btn.pressed.connect(func(): continue_run_requested.emit())
	vb.add_child(continue_btn)

	var play_btn := _make_cta(Loc.t("btn_play_campaign"), ShiftwardTheme.COL_AMBER, ShiftwardTheme.COL_AMBER_LIGHT, Color("#0E1117"), Vector2(340, 42))
	play_btn.name = "PlayCampaignButton"
	play_btn.add_theme_font_size_override("font_size", 14)
	play_btn.pressed.connect(func(): start_campaign_requested.emit())
	vb.add_child(play_btn)

	var binder_btn := _make_cta(Loc.t("btn_binder"), Color("#201438"), ShiftwardTheme.COL_AETHER, Color("#F3E8FF"), Vector2(340, 36))
	binder_btn.name = "OpenBinderButton"
	binder_btn.pressed.connect(func():
		_return_screen_after_binder = ScreenId.TITLE
		open_binder_requested.emit()
	)
	vb.add_child(binder_btn)

	var help_btn := _make_cta(Loc.t("btn_how_to_play"), Color("#162933"), ShiftwardTheme.COL_TEAL, ShiftwardTheme.COL_TEAL, Vector2(340, 34))
	help_btn.pressed.connect(func(): show_how_to_play(ScreenId.TITLE))
	vb.add_child(help_btn)

	var opt_row := HBoxContainer.new()
	opt_row.alignment = BoxContainer.ALIGNMENT_CENTER
	opt_row.add_theme_constant_override("separation", 8)
	var b_slow := _make_cta(setting_slowmo_label, Color("#17202E"), ShiftwardTheme.COL_SLATE_BORDER, Color("#E2E8F0"), Vector2(166, 30))
	b_slow.add_theme_font_size_override("font_size", 11)
	b_slow.pressed.connect(func():
		slowmo_cycle_requested.emit()
		b_slow.text = setting_slowmo_label
	)
	var b_sfx := _make_cta(setting_mute_label, Color("#17202E"), ShiftwardTheme.COL_SLATE_BORDER, Color("#E2E8F0"), Vector2(166, 30))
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
	foot.add_theme_color_override("font_color", ShiftwardTheme.COL_MUTED)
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

	var reveal_callables: Array[Callable] = []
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
		slot_panel.custom_minimum_size = Vector2(248, 366)
		var bcol := Color("#FFE28A") if is_h else (ShiftwardTheme.COL_AETHER if fin >= 3 else ShiftwardTheme.COL_BRASS)
		slot_panel.add_theme_stylebox_override("panel", ShiftwardTheme.make_obsidian_panel(Color("#141B29"), bcol, 8, 12, true))
		hbox.add_child(slot_panel)

		var cvb := VBoxContainer.new()
		cvb.alignment = BoxContainer.ALIGNMENT_CENTER
		cvb.add_theme_constant_override("separation", 8)
		slot_panel.add_child(cvb)

		var cw := CardWidget.new()
		cw.custom_minimum_size = Vector2(166, 236)
		cw.size = Vector2(166, 236)
		cw.showcase_mode = true
		cw.show_card_back = true # Sealed foil pack until player clicks to tear open!
		cw.setup(8000 + i, cdef, entry, ldef)

		var cw_center := CenterContainer.new()
		cw_center.add_child(cw)
		cvb.add_child(cw_center)

		var meta_lbl := Label.new()
		meta_lbl.custom_minimum_size = Vector2(0, 32)
		meta_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		meta_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		meta_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
		meta_lbl.add_theme_color_override("font_color", Color("#94A3B8"))
		meta_lbl.add_theme_font_size_override("font_size", 11)
		meta_lbl.text = Loc.t("pack_sealed_tap")
		cvb.add_child(meta_lbl)

		var action_btn := _make_cta(Loc.t("pack_sealed_tap").replace("\n", " "), Color("#1E1633"), ShiftwardTheme.COL_AETHER, Color("#F3E8FF"), Vector2(214, 36))
		if first_focus == null:
			first_focus = action_btn
		cvb.add_child(action_btn)

		var cap_i := i
		var reveal_fn := func():
			if cw.show_card_back:
				cw.show_card_back = false
				cw.reveal_wave = 0.0
				cw.pivot_offset = cw.size * 0.5
				cw.scale = Vector2(0.84, 0.84)
				var tw := cw.create_tween()
				tw.tween_property(cw, "scale", Vector2(1.05, 1.05), 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
				tw.tween_property(cw, "scale", Vector2.ONE, 0.10).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
				var fin_txt := Loc.t("finish_%d" % clampi(fin, 0, 4))
				var seal_txt := (" • " + Loc.seal_label(seal)) if seal != "" else ""
				meta_lbl.text = "%s%s" % [fin_txt, seal_txt]
				meta_lbl.add_theme_color_override("font_color", Color("#FFE28A") if fin >= 3 else ShiftwardTheme.COL_TEAL)
				action_btn.text = Loc.t("btn_claim_card")
				var st := ShiftwardTheme.make_cta_button_styles(ShiftwardTheme.COL_AMBER, ShiftwardTheme.COL_AMBER_LIGHT)
				for k in st.keys():
					action_btn.add_theme_stylebox_override(k, st[k])
				action_btn.add_theme_color_override("font_color", Color("#0E1117"))
				action_btn.add_theme_color_override("font_hover_color", Color("#0E1117"))
				var am := _audio()
				if am != null:
					am.play_sfx("booster_rip", "SFX_Combo", 0.0, 1.0)
					if fin >= 3:
						am.play_sfx("ssr_reveal", "SFX_Combo", 1.0, 1.0)
			else:
				booster_picked.emit(cap_i)

		action_btn.pressed.connect(reveal_fn)
		reveal_callables.append(reveal_fn)

	var bot_row := HBoxContainer.new()
	bot_row.alignment = BoxContainer.ALIGNMENT_CENTER
	bot_row.add_theme_constant_override("separation", 16)
	vb.add_child(bot_row)

	var rev_all := _make_cta(Loc.t("btn_reveal_all"), Color("#162933"), ShiftwardTheme.COL_TEAL, ShiftwardTheme.COL_TEAL, Vector2(220, 36))
	rev_all.pressed.connect(func():
		for fn in reveal_callables:
			fn.call()
	)
	bot_row.add_child(rev_all)

	var skip_btn := _make_cta(Loc.t("btn_skip_draft"), Color("#1A2332"), ShiftwardTheme.COL_SLATE_BORDER, Color("#DCE5F2"), Vector2(280, 36))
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
# 3. COLLECTION BINDER (001/012..012/012) & 360° HOLO COLLECTOR INSPECTOR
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

	var close_btn := _make_cta(Loc.t("binder_back"), Color("#261820"), ShiftwardTheme.COL_DANGER, Color("#FCA5A5"), Vector2(160, 32))
	close_btn.add_theme_font_size_override("font_size", 11)
	close_btn.pressed.connect(_close_binder_return)
	hdr_row.add_child(close_btn)

	# Compact Top Tab Bar (Legends 6-Card Grid | Milestones & Career Records)
	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 10)
	vb.add_child(tab_row)

	var tab_legends_btn := _make_cta(
		Loc.tf("binder_tab_legends_fmt", [binder.count_owned()]),
		ShiftwardTheme.COL_AETHER if _binder_tab == 0 else Color("#151C2B"),
		Color("#F3E8FF") if _binder_tab == 0 else ShiftwardTheme.COL_SLATE_BORDER,
		Color("#0E1117") if _binder_tab == 0 else Color("#CBD5E1"),
		Vector2(240, 32)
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
		ShiftwardTheme.COL_AMBER if _binder_tab == 1 else Color("#151C2B"),
		ShiftwardTheme.COL_AMBER_LIGHT if _binder_tab == 1 else ShiftwardTheme.COL_SLATE_BORDER,
		Color("#0E1117") if _binder_tab == 1 else Color("#CBD5E1"),
		Vector2(280, 32)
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
		c_bar.add_theme_stylebox_override("panel", ShiftwardTheme.make_obsidian_panel(Color("#121927"), ShiftwardTheme.COL_TEAL, 6, 8, false))
		var top_haz := int(binder.career.get("highest_hazard", -1))
		var top_haz_str := Loc.t("haz_%d" % clampi(top_haz, 0, 3)) if top_haz >= 0 else Loc.t("career_haz_none")
		var c_lbl := Label.new()
		c_lbl.name = "CareerSummaryLabel"
		c_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		c_lbl.add_theme_color_override("font_color", Color("#E2E8F0"))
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
			var m_bg := Color("#1E180F") if is_done else Color("#111722")
			var m_bd := Color("#FFE28A") if is_done else Color("#2B364A")
			m_card.add_theme_stylebox_override("panel", ShiftwardTheme.make_obsidian_panel(m_bg, m_bd, 6, 8, false))

			var mvb := VBoxContainer.new()
			mvb.add_theme_constant_override("separation", 2)
			m_card.add_child(mvb)

			var m_top := HBoxContainer.new()
			m_top.add_theme_constant_override("separation", 8)
			var m_name := Label.new()
			m_name.text = ("★ " if is_done else "◇ ") + Loc.t(mid + "_name")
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
		var owned := binder.is_owned(lid) or _binder_preview_all
		var heirloom := binder.get_heirloom_for(lid)
		var best_fin := 4 if not heirloom.is_empty() else binder.get_best_finish(lid)

		var cell := PanelContainer.new()
		cell.custom_minimum_size = Vector2(154, 240)
		var bcol := Color("#FFE28A") if best_fin == 4 else (ShiftwardTheme.element_color(String(ldef.get("tag", ""))) if owned else Color("#242D3E"))
		cell.add_theme_stylebox_override("panel", ShiftwardTheme.make_obsidian_panel(Color("#121826"), bcol, 6, 6, true))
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

		var insp_btn := _make_cta(
			("%s · 360°" % String(ldef.get("serial", lid))) if owned else Loc.tf("binder_locked_fmt", [String(ldef.get("serial", lid))]),
			Color("#192334") if owned else Color("#10141E"),
			bcol if owned else Color("#2A3346"),
			Color("#F8FAFC") if owned else Color("#64748B"),
			Vector2(140, 28)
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
	var flip_btn := _make_cta(Loc.t("btn_flip_card"), Color("#162832"), ShiftwardTheme.COL_TEAL, ShiftwardTheme.COL_TEAL, Vector2(148, 32))
	flip_btn.add_theme_font_size_override("font_size", 11)
	flip_btn.pressed.connect(func(): big_card.show_card_back = not big_card.show_card_back)
	ctrl_row.add_child(flip_btn)

	var clay_lbl := Loc.t("mode_clay_sculpt")
	var mode_names := ["3D HOLO", "SO SÁNH 2D|3D", clay_lbl] if Loc.lang == "VI" else ["3D HOLO", "2D | 3D SPLIT", clay_lbl]
	var mode_btn := _make_cta("XEM: " + mode_names[0] if Loc.lang == "VI" else "MODE: " + mode_names[0], Color("#1C132D"), ShiftwardTheme.COL_AETHER, Color("#F3E8FF"), Vector2(148, 32))
	mode_btn.add_theme_font_size_override("font_size", 11)
	mode_btn.pressed.connect(func():
		var next_m := (big_card.debug_mode + 1) % 3
		big_card.set_debug_mode_live(next_m)
		mode_btn.text = ("XEM: " if Loc.lang == "VI" else "MODE: ") + mode_names[next_m]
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
			var b_bdr := Color("#FFE28A") if bi == 4 else (Color("#A5F3FC") if is_act else accent.darkened(0.15))
			var b_bg := (Color("#4A3510") if bi == 4 else Color("#123947")) if is_act else Color("#141B29")
			var b_txt := Color("#FFF6CC") if (is_act and bi == 4) else (Color("#F8FAFC") if is_act else Color("#94A3B8"))
			var st_f := ShiftwardTheme.make_cta_button_styles(b_bg, b_bdr)
			for sk in st_f.keys():
				if is_act:
					var sb_act := st_f[sk] as StyleBoxFlat
					if sb_act != null:
						sb_act.set_border_width_all(2)
						sb_act.shadow_color = Color(b_bdr.r, b_bdr.g, b_bdr.b, 0.45)
						sb_act.shadow_size = 6
				b.add_theme_stylebox_override(sk, st_f[sk])
			b.add_theme_color_override("font_color", b_txt)
			b.add_theme_color_override("font_hover_color", Color("#FFFFFF"))
			b.add_theme_color_override("font_focus_color", b_txt)
	for ft in range(5):
		var fb := _make_cta(Loc.t("finish_%d" % ft), Color("#141B29"), Color("#FFE28A") if ft == 4 else accent, Color("#94A3B8"), Vector2(108, 32))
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
	info_panel.add_theme_stylebox_override("panel", ShiftwardTheme.make_obsidian_panel(Color("#0D121C"), ShiftwardTheme.COL_SLATE_BORDER, 6, 14))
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
		"[color=#FF9E2C][b]%s  •  [%s]  •  %s  •  %s[/b][/color]\n"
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

	var back_btn := _make_cta(Loc.t("btn_back_binder"), ShiftwardTheme.COL_AMBER, ShiftwardTheme.COL_AMBER_LIGHT, Color("#0E1117"), Vector2(240, 38))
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

	var vb := _create_centered_modal(Vector2(448, 0), ShiftwardTheme.COL_TEAL, 16)
	vb.add_theme_constant_override("separation", 8)

	var title := Label.new()
	title.text = Loc.t("pause_title")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", ShiftwardTheme.COL_AMBER)
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_font_override("font", ShiftwardTheme.get_font_bold())
	vb.add_child(title)

	var resume_btn := _make_cta(Loc.t("btn_resume"), ShiftwardTheme.COL_AMBER, ShiftwardTheme.COL_AMBER_LIGHT, Color("#0E1117"), Vector2(400, 40))
	resume_btn.name = "ResumeButton"
	resume_btn.pressed.connect(func(): resume_requested.emit())
	vb.add_child(resume_btn)

	var nav_row := HBoxContainer.new()
	nav_row.alignment = BoxContainer.ALIGNMENT_CENTER
	nav_row.add_theme_constant_override("separation", 8)
	var binder_btn := _make_cta(Loc.t("btn_binder"), Color("#201438"), ShiftwardTheme.COL_AETHER, Color("#F3E8FF"), Vector2(196, 34))
	binder_btn.add_theme_font_size_override("font_size", 11)
	binder_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	binder_btn.pressed.connect(func():
		_return_screen_after_binder = ScreenId.PAUSE
		open_binder_requested.emit()
	)
	var help_btn := _make_cta(Loc.t("btn_how_to_play"), Color("#162832"), ShiftwardTheme.COL_TEAL, ShiftwardTheme.COL_TEAL, Vector2(196, 34))
	help_btn.add_theme_font_size_override("font_size", 11)
	help_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	help_btn.pressed.connect(func(): show_how_to_play(ScreenId.PAUSE))
	nav_row.add_child(binder_btn)
	nav_row.add_child(help_btn)
	vb.add_child(nav_row)

	var util_row := HBoxContainer.new()
	util_row.alignment = BoxContainer.ALIGNMENT_CENTER
	util_row.add_theme_constant_override("separation", 8)
	var lang_btn := _make_cta(Loc.t("btn_lang_short"), Color("#1C132D"), ShiftwardTheme.COL_AETHER, Color("#F3E8FF"), Vector2(128, 32))
	lang_btn.add_theme_font_size_override("font_size", 11)
	lang_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lang_btn.pressed.connect(func(): language_toggle_requested.emit())
	var b_slow := _make_cta(setting_slowmo_label, Color("#17202E"), ShiftwardTheme.COL_SLATE_BORDER, Color("#E2E8F0"), Vector2(128, 32))
	b_slow.add_theme_font_size_override("font_size", 11)
	b_slow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_slow.pressed.connect(func():
		slowmo_cycle_requested.emit()
		b_slow.text = setting_slowmo_label
	)
	var b_sfx := _make_cta(setting_mute_label, Color("#17202E"), ShiftwardTheme.COL_SLATE_BORDER, Color("#E2E8F0"), Vector2(128, 32))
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

	# Compact Audio & Accessibility Panel
	var set_panel := PanelContainer.new()
	set_panel.add_theme_stylebox_override("panel", ShiftwardTheme.make_obsidian_panel(Color("#0D131F"), ShiftwardTheme.COL_SLATE_BORDER, 6, 10, true))
	var svb := VBoxContainer.new()
	svb.add_theme_constant_override("separation", 8)
	set_panel.add_child(svb)

	var set_hdr := Label.new()
	set_hdr.text = Loc.t("lbl_settings_hdr")
	set_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	set_hdr.add_theme_color_override("font_color", ShiftwardTheme.COL_TEAL)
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

	_pause_shake_btn = _make_cta(_shake_strength_text(), Color("#17202E"), ShiftwardTheme.COL_SLATE_BORDER, Color("#E2E8F0"), Vector2(380, 32))
	_pause_shake_btn.name = "ShakeStrengthButton"
	_pause_shake_btn.add_theme_font_size_override("font_size", 11)
	_pause_shake_btn.pressed.connect(func():
		shake_strength_cycle_requested.emit()
		if _pause_shake_btn != null:
			_pause_shake_btn.text = _shake_strength_text()
	)
	svb.add_child(_pause_shake_btn)

	_pause_flash_btn = _make_cta(_reduce_flash_text(), Color("#17202E"), ShiftwardTheme.COL_SLATE_BORDER, Color("#E2E8F0"), Vector2(380, 32))
	_pause_flash_btn.name = "ReduceFlashButton"
	_pause_flash_btn.add_theme_font_size_override("font_size", 11)
	_pause_flash_btn.pressed.connect(func():
		reduce_flash_toggle_requested.emit()
		if _pause_flash_btn != null:
			_pause_flash_btn.text = _reduce_flash_text()
	)
	svb.add_child(_pause_flash_btn)
	vb.add_child(set_panel)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	var rst_btn := _make_cta(Loc.t("btn_restart"), Color("#2B1A1E"), ShiftwardTheme.COL_DANGER, Color("#FCA5A5"), Vector2(194, 34))
	rst_btn.add_theme_font_size_override("font_size", 11)
	rst_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rst_btn.pressed.connect(func(): restart_requested.emit())
	var ttl_btn := _make_cta(Loc.t("btn_title"), Color("#18202E"), ShiftwardTheme.COL_SLATE_BORDER, Color("#CBD5E1"), Vector2(194, 34))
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

	# Strict modal focus trap (loops top <-> bottom and Tab/Shift+Tab inside pause_modal!)
	var focus_order: Array[Control] = [
		resume_btn, binder_btn, help_btn, lang_btn, b_slow, b_sfx,
		_pause_bgm_slider, _pause_sfx_slider, _pause_shake_btn, _pause_flash_btn,
		rst_btn, ttl_btn,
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
	_pause_sfx_slider.focus_neighbor_bottom = _pause_sfx_slider.get_path_to(_pause_shake_btn)

	_pause_shake_btn.focus_neighbor_top = _pause_shake_btn.get_path_to(_pause_sfx_slider)
	_pause_shake_btn.focus_neighbor_bottom = _pause_shake_btn.get_path_to(_pause_flash_btn)
	_pause_shake_btn.focus_neighbor_left = _pause_shake_btn.get_path_to(_pause_shake_btn)
	_pause_shake_btn.focus_neighbor_right = _pause_shake_btn.get_path_to(_pause_shake_btn)

	_pause_flash_btn.focus_neighbor_top = _pause_flash_btn.get_path_to(_pause_shake_btn)
	_pause_flash_btn.focus_neighbor_bottom = _pause_flash_btn.get_path_to(rst_btn)
	_pause_flash_btn.focus_neighbor_left = _pause_flash_btn.get_path_to(_pause_flash_btn)
	_pause_flash_btn.focus_neighbor_right = _pause_flash_btn.get_path_to(_pause_flash_btn)

	rst_btn.focus_neighbor_top = rst_btn.get_path_to(_pause_flash_btn)
	rst_btn.focus_neighbor_bottom = rst_btn.get_path_to(resume_btn)
	rst_btn.focus_neighbor_left = rst_btn.get_path_to(ttl_btn)
	rst_btn.focus_neighbor_right = rst_btn.get_path_to(ttl_btn)
	ttl_btn.focus_neighbor_top = ttl_btn.get_path_to(_pause_flash_btn)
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
	title.text = "HƯỚNG DẪN CHƠI SHIFTWARD — HUYỀN THOẠI ĐỨT GÃY" if Loc.lang == "VI" else "HOW TO PLAY SHIFTWARD — LEGENDS OF THE FAULTLINE"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", ShiftwardTheme.COL_AMBER)
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_font_override("font", ShiftwardTheme.get_font_bold())
	vb.add_child(title)

	var cols := HBoxContainer.new()
	cols.alignment = BoxContainer.ALIGNMENT_CENTER
	cols.add_theme_constant_override("separation", 16)
	vb.add_child(cols)

	var is_vi := (Loc.lang == "VI")
	var pillars := [
		{
			"title": "1. TRIỂN KHAI [CAO] & [ĐƯỜNG]" if is_vi else "1. DEPLOY [HIGH] & [PATH]",
			"col": ShiftwardTheme.COL_AMBER,
			"lid": "L01",
			"body": "Đặt Tiên Phong [ĐƯỜNG] (KAZURA, ROSALYN) để ghìm 2 quái trực tiếp trên lối đi, hoặc Xạ Thủ/Pháp Sư [CAO] trên Bệ Đá! Thả thẻ trùng để Thức Tỉnh Lv2 -> Lv3 SSR Prism!" if is_vi else "Deploy [PATH] Vanguards (KAZURA, ROSALYN) to block 2 foes on the road, or [HIGH] Legends on Foundation Slabs! Drop duplicates to Awaken Lv2 -> Lv3 SSR Prism!",
		},
		{
			"title": "2. TRƯỢT BÀN ĐÁ & KÉO QUÁI" if is_vi else "2. TECTONIC SHIFT & DRAG",
			"col": ShiftwardTheme.COL_TEAL,
			"lid": "L04",
			"body": "Kéo thẻ vào Ray Trượt tương ứng (Ray Hàng <> hoặc Xoay 2x2; riêng VESPERA trượt TỰ DO!) ngay giữa trận! Khi hàng đá trượt, Tiên Phong KÉO LUÔN CẢ BẦY QUÁI đang ghìm vào vùng Quá Tải!" if is_vi else "Drop a card onto its matching Shift rail (Row <> or 2x2 Pivot; VESPERA fits ANY!) mid-wave! Sliding slabs DRAG pinned foes alongside your Vanguards straight into Overclock killzones!",
		},
		{
			"title": "3. QUÁ TẢI x3-6 & DI SẢN 24K" if is_vi else "3. OVERCLOCK x3-6 & 24K HEIRLOOM",
			"col": ShiftwardTheme.COL_AETHER,
			"lid": "L06",
			"body": "Trượt ghép cụm 3 Huyền Thoại khác Hệ (AETHER VESPERA là hệ vạn năng!) để kích Quá Tải x3.0-6.0 + Cut-In Tuyệt Kỹ! Thắng Đợt 5 để khắc vĩnh viễn Thẻ Di Sản Vàng 24K!" if is_vi else "Shift 3 different Elements into a Line or L-Triad (AETHER VESPERA = Wildcard!) for Overclock x3.0-6.0 + Ultimate Cut-In! Clear Wave 5 to engrave a 24K Gold Heirloom!",
		},
	]

	for p in pillars:
		var box := PanelContainer.new()
		box.custom_minimum_size = Vector2(246, 260)
		box.add_theme_stylebox_override("panel", ShiftwardTheme.make_obsidian_panel(Color("#151C2B"), p["col"], 6, 10))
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
	hk_panel.add_theme_stylebox_override("panel", ShiftwardTheme.make_obsidian_panel(Color("#0D131F"), ShiftwardTheme.COL_SLATE_BORDER, 6, 8, false))
	var hk_vb := VBoxContainer.new()
	hk_vb.add_theme_constant_override("separation", 2)
	hk_panel.add_child(hk_vb)
	var hk_hdr := Label.new()
	hk_hdr.text = Loc.t("hotkeys_guide_hdr")
	hk_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hk_hdr.add_theme_color_override("font_color", ShiftwardTheme.COL_TEAL)
	hk_hdr.add_theme_font_size_override("font_size", 10)
	hk_hdr.add_theme_font_override("font", ShiftwardTheme.get_font_bold())
	hk_vb.add_child(hk_hdr)
	var hk_body := Label.new()
	hk_body.text = Loc.t("hotkeys_guide_body")
	hk_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hk_body.autowrap_mode = TextServer.AUTOWRAP_WORD
	hk_body.add_theme_color_override("font_color", Color("#CBD5E1"))
	hk_body.add_theme_font_size_override("font_size", 11)
	hk_vb.add_child(hk_body)
	vb.add_child(hk_panel)

	var back_row := HBoxContainer.new()
	back_row.alignment = BoxContainer.ALIGNMENT_CENTER
	var back_btn := _make_cta("ĐÃ HIỂU — QUAY LẠI" if is_vi else "GOT IT — BACK", ShiftwardTheme.COL_AMBER, ShiftwardTheme.COL_AMBER_LIGHT, Color("#0E1117"), Vector2(220, 40))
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

	var vb := _create_centered_modal(Vector2(740, 380), ShiftwardTheme.COL_TEAL)

	var title := Label.new()
	title.text = Loc.t("relic_title")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", ShiftwardTheme.COL_TEAL)
	title.add_theme_font_size_override("font_size", 21)
	title.add_theme_font_override("font", ShiftwardTheme.get_font_bold())
	vb.add_child(title)

	var sub := Label.new()
	sub.text = Loc.t("relic_sub")
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_color_override("font_color", Color("#A8B4C4"))
	sub.add_theme_font_size_override("font_size", 13)
	vb.add_child(sub)

	var hbox := HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 18)
	vb.add_child(hbox)

	var first_btn: Button = null
	for rid in relic_ids:
		var rdef: Dictionary = relic_defs[rid]
		var rcol := Color(String(rdef.get("color", "#2EE6D6")))
		var panel := PanelContainer.new()
		panel.custom_minimum_size = Vector2(215, 240)
		panel.add_theme_stylebox_override("panel", ShiftwardTheme.make_obsidian_panel(Color("#15202E"), rcol, 7, 14, true))

		var rvb := VBoxContainer.new()
		rvb.add_theme_constant_override("separation", 10)
		panel.add_child(rvb)

		var nm := Label.new()
		nm.text = "* " + Loc.relic_name(rdef)
		nm.add_theme_color_override("font_color", rcol)
		nm.add_theme_font_size_override("font_size", 15)
		nm.add_theme_font_override("font", ShiftwardTheme.get_font_bold())
		rvb.add_child(nm)

		var desc := Label.new()
		desc.text = Loc.relic_desc(rdef)
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD
		desc.add_theme_color_override("font_color", Color("#F1F5F9"))
		desc.add_theme_font_size_override("font_size", 12)
		desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		rvb.add_child(desc)

		var btn := _make_cta(Loc.t("btn_equip_relic"), ShiftwardTheme.COL_TEAL, ShiftwardTheme.COL_AMBER_LIGHT, Color("#0E1117"), Vector2(184, 38))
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
	_last_telemetry_json = JSON.stringify(telemetry, "  ")

	var modal_h := 560.0 if (victory and not mvp_candidates.is_empty()) else 410.0
	var vb := _create_centered_modal(Vector2(860, modal_h), Color("#FFE28A") if victory else ShiftwardTheme.COL_DANGER, 18)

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
		h_panel.add_theme_stylebox_override("panel", ShiftwardTheme.make_obsidian_panel(Color("#1A1610"), Color("#FFE28A"), 7, 12, true))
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
				cw.setup(6600, cdef, { "id": lid, "finish_tier": 4, "seal_id": String(cand.get("seal_id", "RESONANT")), "serial_tag": String(ldef.get("serial", "001/006")), "battle_mark": Loc.t("heirloom_badge_short") }, ldef)
				mbox.add_child(cw)

				var dmg_lbl := Label.new()
				dmg_lbl.text = Loc.tf("dmg_fmt_k", [String(ldef.get("name", lid)), float(cand.get("total_dmg", 0.0)) / 1000.0])
				dmg_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				dmg_lbl.add_theme_color_override("font_color", Color("#FFE5A3"))
				dmg_lbl.add_theme_font_size_override("font_size", 10)
				mbox.add_child(dmg_lbl)

				var ebtn := _make_cta(Loc.t("btn_engrave"), Color("#D8A646"), Color("#FFF2C2"), Color("#0E1117"), Vector2(146, 30))
				ebtn.add_theme_font_size_override("font_size", 11)
				var cap_lid := lid
				ebtn.pressed.connect(func(): heirloom_engrave_requested.emit(cap_lid))
				mbox.add_child(ebtn)
				mvp_row.add_child(mbox)
			hvb.add_child(mvp_row)
		vb.add_child(h_panel)

	var grid_panel := PanelContainer.new()
	grid_panel.add_theme_stylebox_override("panel", ShiftwardTheme.make_obsidian_panel(Color("#0D1119"), ShiftwardTheme.COL_SLATE_BORDER, 6, 12))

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
	stats.custom_minimum_size = Vector2(780, 108)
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
		var endless_btn := _make_cta(Loc.t("btn_continue_endless"), ShiftwardTheme.COL_TEAL, Color("#A5F3FC"), Color("#0E1117"), Vector2(246, 42))
		endless_btn.name = "ContinueEndlessButton"
		endless_btn.add_theme_font_size_override("font_size", 12)
		endless_btn.pressed.connect(func(): continue_endless_requested.emit())
		btn_row.add_child(endless_btn)

	var again_btn := _make_cta(Loc.t("btn_play_again"), ShiftwardTheme.COL_AMBER, ShiftwardTheme.COL_AMBER_LIGHT, Color("#0E1117"), Vector2(180, 42))
	again_btn.add_theme_font_size_override("font_size", 12)
	again_btn.pressed.connect(func(): restart_requested.emit())
	btn_row.add_child(again_btn)

	var binder_btn := _make_cta(Loc.t("btn_binder"), Color("#201438"), ShiftwardTheme.COL_AETHER, Color("#F3E8FF"), Vector2(228, 42))
	binder_btn.name = "VictoryOpenBinderBtn"
	binder_btn.add_theme_font_size_override("font_size", 11)
	binder_btn.pressed.connect(func():
		_return_screen_after_binder = ScreenId.END
		open_binder_requested.emit()
	)
	btn_row.add_child(binder_btn)

	var title_btn := _make_cta(Loc.t("btn_title"), Color("#171E2C"), ShiftwardTheme.COL_SLATE_BORDER, Color("#CBD5E1"), Vector2(138, 42))
	title_btn.add_theme_font_size_override("font_size", 12)
	title_btn.pressed.connect(func(): return_to_title_requested.emit())
	btn_row.add_child(title_btn)

	vb.add_child(btn_row)
	again_btn.grab_focus.call_deferred()
