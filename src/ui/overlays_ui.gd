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
signal resume_requested()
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

# Live setting labels mirrored into Title / Pause menus
var setting_slowmo_label: String = "Slow-Mo: 0.25x"
var setting_shake_label: String = "Screen Shake: ON"
var setting_mute_label: String = "Audio SFX: ON"
var setting_xray_label: String = "Slices: 1.0x (V)"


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
	for ch in _root_container.get_children():
		ch.queue_free()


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
	var lang_btn := _make_cta("NGÔN NGỮ: VI" if Loc.lang == "VI" else "LANG: EN", Color("#1C132D"), ShiftwardTheme.COL_AETHER, Color("#F3E8FF"), Vector2(126, 32))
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
		vesp.setup(9906, dr.cards["L06"], { "id": "L06", "finish_tier": 3, "seal_id": "RESONANT", "serial_tag": "006/012" }, dr.legends.get("L06", {}))
		feat_row.add_child(vesp)
		left_vb.add_child(feat_row)

	var bot_row := HBoxContainer.new()
	bot_row.add_theme_constant_override("separation", 10)
	left_vb.add_child(bot_row)

	var xray_preview_btn := _make_cta(setting_xray_label, Color(0.08, 0.15, 0.19, 0.90), ShiftwardTheme.COL_TEAL, ShiftwardTheme.COL_TEAL, Vector2(205, 34))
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
	card.custom_minimum_size = Vector2(400, 480)
	card.add_theme_stylebox_override("panel", ShiftwardTheme.make_obsidian_panel(Color(0.06, 0.09, 0.14, 0.92), ShiftwardTheme.COL_BRASS, 10, 24, true))
	right_center.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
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

	var play_btn := _make_cta(Loc.t("btn_play_campaign"), ShiftwardTheme.COL_AMBER, ShiftwardTheme.COL_AMBER_LIGHT, Color("#0E1117"), Vector2(340, 48))
	play_btn.name = "PlayCampaignButton"
	play_btn.add_theme_font_size_override("font_size", 15)
	play_btn.pressed.connect(func(): start_campaign_requested.emit())
	vb.add_child(play_btn)

	var binder_btn := _make_cta(Loc.t("btn_binder"), Color("#201438"), ShiftwardTheme.COL_AETHER, Color("#F3E8FF"), Vector2(340, 42))
	binder_btn.name = "OpenBinderButton"
	binder_btn.pressed.connect(func():
		_return_screen_after_binder = ScreenId.TITLE
		open_binder_requested.emit()
	)
	vb.add_child(binder_btn)

	var help_btn := _make_cta(Loc.t("btn_how_to_play"), Color("#162933"), ShiftwardTheme.COL_TEAL, ShiftwardTheme.COL_TEAL, Vector2(340, 38))
	help_btn.pressed.connect(func(): show_how_to_play(ScreenId.TITLE))
	vb.add_child(help_btn)

	var opt_row := HBoxContainer.new()
	opt_row.alignment = BoxContainer.ALIGNMENT_CENTER
	opt_row.add_theme_constant_override("separation", 8)
	var b_slow := _make_cta(setting_slowmo_label, Color("#17202E"), ShiftwardTheme.COL_SLATE_BORDER, Color("#E2E8F0"), Vector2(166, 32))
	b_slow.add_theme_font_size_override("font_size", 11)
	b_slow.pressed.connect(func():
		slowmo_cycle_requested.emit()
		b_slow.text = setting_slowmo_label
	)
	var b_sfx := _make_cta(setting_mute_label, Color("#17202E"), ShiftwardTheme.COL_SLATE_BORDER, Color("#E2E8F0"), Vector2(166, 32))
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
		meta_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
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
					am.play_sfx("overclock_chime" if fin >= 3 else "card_draw", "SFX_Tactile", -1.5, 1.15 if fin >= 3 else 1.0)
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

	var vb := _create_centered_modal(Vector2(1060, 620), ShiftwardTheme.COL_AETHER, 18)

	var hdr_row := HBoxContainer.new()
	vb.add_child(hdr_row)

	var title := Label.new()
	title.text = Loc.tf("binder_title_fmt", [binder.count_owned(), binder.heirlooms.size()])
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_color_override("font_color", ShiftwardTheme.COL_AMBER_LIGHT)
	title.add_theme_font_size_override("font_size", 19)
	title.add_theme_font_override("font", ShiftwardTheme.get_font_bold())
	hdr_row.add_child(title)

	var prev_all_btn := _make_cta("XEM THỬ 12 THẺ" if Loc.lang == "VI" else "PREVIEW ALL 12", Color("#1C132D"), ShiftwardTheme.COL_AETHER, Color("#F3E8FF"), Vector2(150, 32))
	prev_all_btn.add_theme_font_size_override("font_size", 11)
	prev_all_btn.pressed.connect(func():
		_binder_preview_all = not _binder_preview_all
		show_binder(binder, legend_defs, card_defs)
	)
	hdr_row.add_child(prev_all_btn)

	var close_btn := _make_cta(Loc.t("binder_back"), Color("#261820"), ShiftwardTheme.COL_DANGER, Color("#FCA5A5"), Vector2(150, 32))
	close_btn.add_theme_font_size_override("font_size", 11)
	close_btn.pressed.connect(_close_binder_return)
	hdr_row.add_child(close_btn)

	var sub := Label.new()
	sub.text = Loc.t("binder_sub")
	sub.add_theme_color_override("font_color", Color("#94A3B8"))
	sub.add_theme_font_size_override("font_size", 12)
	vb.add_child(sub)

	var grid := GridContainer.new()
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 10)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vb.add_child(grid)

	var all_ids: Array[String] = ["L01", "L02", "L03", "L04", "L05", "L06", "L07", "L08", "L09", "L10", "L11", "L12"]
	var first_btn: Button = null
	for lid in all_ids:
		var ldef: Dictionary = legend_defs.get(lid, {})
		var cdef: Dictionary = card_defs.get(lid, {})
		var owned := binder.is_owned(lid) or _binder_preview_all
		var heirloom := binder.get_heirloom_for(lid)
		var best_fin := 4 if not heirloom.is_empty() else binder.get_best_finish(lid)

		var cell := PanelContainer.new()
		cell.custom_minimum_size = Vector2(158, 240)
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
			"serial_tag": String(ldef.get("serial", "001/012")),
			"bonus_atk": 0, "bonus_def": 0, "awaken_lv": 1, "battle_mark": "",
		}
		cw.setup(7000 + all_ids.find(lid), cdef, inst, ldef)
		var c_ctr := CenterContainer.new()
		c_ctr.add_child(cw)
		cvb.add_child(c_ctr)

		var insp_btn := _make_cta(
			("%s · 360°" % String(ldef.get("serial", lid))) if owned else ("LOCKED " + String(ldef.get("serial", lid))),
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
		"serial_tag": String(ldef.get("serial", "006/012")),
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

	var mode_names := ["3D HOLO", "SO SÁNH 2D|3D", "CLAY SCULPT"] if Loc.lang == "VI" else ["3D HOLO", "2D | 3D SPLIT", "CLAY SCULPT"]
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
	for ft in range(5):
		var fb := _make_cta(Loc.t("finish_%d" % ft), Color("#1A2233"), Color("#FFE28A") if ft == 4 else accent, Color("#F8FAFC"), Vector2(108, 32))
		fb.add_theme_font_size_override("font_size", 11)
		var cap_ft := ft
		fb.pressed.connect(func():
			big_card.set_finish_tier_live(cap_ft)
			big_card.reveal_wave = 0.0
		)
		fin_row.add_child(fb)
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
	var h_line := ("\n[color=#FFE28A][b]★ HEIRLOOM 24K:[/b] %s (+%d ATK / +%d DEF)[/color]" % [
		String(heirloom["battle_mark"]), int(heirloom["bonus_atk"]), int(heirloom["bonus_def"])
	]) if not heirloom.is_empty() else ""

	rtl.text = (
		"[color=#FF9E2C][b]%s  •  [%s]  •  %s  •  Cost %dE[/b][/color]\n"
		+ "• [b]ATK:[/b] %d   |   [b]DEF:[/b] %d   |   [b]BLOCK:[/b] %d   |   [b]RANGE:[/b] %.2f\n"
		+ "• [color=#FFD599][b]DEPLOY / AWAKEN:[/b][/color] %s\n"
		+ "• [color=#2EE6D6][b]SHIFT:[/b][/color] %s\n"
		+ "• [color=#E0AAFF][b]OVERCLOCK ULTIMATE (%s):[/b][/color] %s\n"
		+ "• [color=#94A3B8][b]CONDUIT:[/b][/color] %s%s"
	) % [
		el_s, slot_s, String(ldef.get("rarity", "R")), int(ldef.get("energy_cost", 1)),
		int(ldef.get("atk", 100)), int(ldef.get("def", 100)), int(ldef.get("block", 0)), float(ldef.get("range", 2.5)),
		Loc.card_build_desc(cdef),
		Loc.card_shift_desc(cdef),
		ult_s, String(ldef.get("desc", "")),
		String(ldef.get("conduit_desc", "")),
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

	var vb := _create_centered_modal(Vector2(430, 470), ShiftwardTheme.COL_TEAL)

	var title := Label.new()
	title.text = Loc.t("pause_title")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", ShiftwardTheme.COL_AMBER)
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_font_override("font", ShiftwardTheme.get_font_bold())
	vb.add_child(title)

	var resume_btn := _make_cta(Loc.t("btn_resume"), ShiftwardTheme.COL_AMBER, ShiftwardTheme.COL_AMBER_LIGHT, Color("#0E1117"), Vector2(340, 44))
	resume_btn.name = "ResumeButton"
	resume_btn.pressed.connect(func(): resume_requested.emit())
	vb.add_child(resume_btn)

	var binder_btn := _make_cta(Loc.t("btn_binder"), Color("#201438"), ShiftwardTheme.COL_AETHER, Color("#F3E8FF"), Vector2(340, 38))
	binder_btn.pressed.connect(func():
		_return_screen_after_binder = ScreenId.PAUSE
		open_binder_requested.emit()
	)
	vb.add_child(binder_btn)

	var help_btn := _make_cta(Loc.t("btn_how_to_play"), Color("#162832"), ShiftwardTheme.COL_TEAL, ShiftwardTheme.COL_TEAL, Vector2(340, 36))
	help_btn.pressed.connect(func(): show_how_to_play(ScreenId.PAUSE))
	vb.add_child(help_btn)

	var lang_btn := _make_cta("NGÔN NGỮ: TIẾNG VIỆT (Đổi sang EN)" if Loc.lang == "VI" else "LANGUAGE: ENGLISH (Switch to VI)", Color("#1C132D"), ShiftwardTheme.COL_AETHER, Color("#F3E8FF"), Vector2(340, 34))
	lang_btn.pressed.connect(func(): language_toggle_requested.emit())
	vb.add_child(lang_btn)

	var b_slow := _make_cta(setting_slowmo_label, Color("#17202E"), ShiftwardTheme.COL_SLATE_BORDER, Color("#E2E8F0"), Vector2(340, 34))
	b_slow.pressed.connect(func():
		slowmo_cycle_requested.emit()
		b_slow.text = setting_slowmo_label
	)
	vb.add_child(b_slow)

	var b_shk := _make_cta(setting_shake_label, Color("#17202E"), ShiftwardTheme.COL_SLATE_BORDER, Color("#E2E8F0"), Vector2(340, 34))
	b_shk.pressed.connect(func():
		shake_toggle_requested.emit()
		b_shk.text = setting_shake_label
	)
	vb.add_child(b_shk)

	var b_sfx := _make_cta(setting_mute_label, Color("#17202E"), ShiftwardTheme.COL_SLATE_BORDER, Color("#E2E8F0"), Vector2(340, 34))
	b_sfx.pressed.connect(func():
		mute_toggle_requested.emit()
		b_sfx.text = setting_mute_label
	)
	vb.add_child(b_sfx)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	var rst_btn := _make_cta(Loc.t("btn_restart"), Color("#2B1A1E"), ShiftwardTheme.COL_DANGER, Color("#FCA5A5"), Vector2(164, 36))
	rst_btn.pressed.connect(func(): restart_requested.emit())
	var ttl_btn := _make_cta(Loc.t("btn_title"), Color("#18202E"), ShiftwardTheme.COL_SLATE_BORDER, Color("#CBD5E1"), Vector2(164, 36))
	ttl_btn.pressed.connect(func(): return_to_title_requested.emit())
	row.add_child(rst_btn)
	row.add_child(ttl_btn)
	vb.add_child(row)

	resume_btn.grab_focus.call_deferred()


func show_how_to_play(return_to: int = ScreenId.TITLE) -> void:
	_clear_root()
	_return_screen_after_help = return_to
	current_screen = ScreenId.HOW_TO_PLAY
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_backdrop.color = Color(0.03, 0.04, 0.07, 0.88)

	var vb := _create_centered_modal(Vector2(820, 450), ShiftwardTheme.COL_TEAL)

	var title := Label.new()
	title.text = "HƯỚNG DẪN CHƠI SHIFTWARD v0.4 — HUYỀN THOẠI ĐỨT GÃY" if Loc.lang == "VI" else "HOW TO PLAY SHIFTWARD v0.4 — LEGENDS OF THE FAULTLINE"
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
			"title": "1. [CAO] & TIÊN PHONG [ĐƯỜNG]" if is_vi else "1. [HIGH] & [PATH] VANGUARDS",
			"col": ShiftwardTheme.COL_AMBER,
			"lid": "L05",
			"body": "Đặt Huyền Thoại [CAO] lên Bệ Đá, hoặc đặt Tiên Phong [ĐƯỜNG] (như ORRIK) ngay trên lối đi để chặn quái (0 chặn BFS!). Thả thẻ trùng nhau để Thức Tỉnh Lv2 -> Lv3 SSR!" if is_vi else "Deploy [HIGH] Legends on Slabs, or drop [PATH] Vanguards (like ORRIK) directly onto the path to block foes (0 BFS block!). Drop duplicates to Awaken Lv2 -> Lv3 SSR!",
		},
		{
			"title": "2. TRƯỢT BÀN & KÉO QUÁI" if is_vi else "2. TECTONIC SHIFT & DRAG FOES",
			"col": ShiftwardTheme.COL_TEAL,
			"lid": "L01",
			"body": "Kéo BẤT KỲ thẻ nào lên Ray Trượt <> hoặc Xoay 2x2 ngay giữa trận! Khi Tiên Phong trượt theo tấm đá, toàn bộ quái đang bị ghìm cũng bị kéo theo vào vùng tiêu diệt!" if is_vi else "Drop ANY card onto a teal Rail <> or 2x2 Pivot mid-wave! When a Vanguard's slab slides, ALL enemies pinned by them drag along straight into your killzone!",
		},
		{
			"title": "3. QUÁ TẢI x3-6 & DI SẢN 24K" if is_vi else "3. OVERCLOCK x3-6 & 24K HEIRLOOM",
			"col": ShiftwardTheme.COL_AETHER,
			"lid": "L06",
			"body": "Trượt ghép 3 Huyền Thoại khác Hệ (AETHER là hệ vạn năng!) để kích Quá Tải x3.0-6.0 + Cut-In Tuyệt Kỹ! Thắng Đợt 5 để khắc vĩnh viễn 1 lá Thẻ Di Sản Vàng 24K!" if is_vi else "Shift 3 distinct Elements together (AETHER is Wildcard!) for Overclock x3.0-6.0 + 3D Holo Cut-In Ultimate! Clear Wave 5 to engrave a permanent 24K Gold Heirloom!",
		},
	]

	for p in pillars:
		var box := PanelContainer.new()
		box.custom_minimum_size = Vector2(246, 300)
		box.add_theme_stylebox_override("panel", ShiftwardTheme.make_obsidian_panel(Color("#151C2B"), p["col"], 6, 12))
		var bvb := VBoxContainer.new()
		bvb.add_theme_constant_override("separation", 8)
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
			tr.custom_minimum_size = Vector2(216, 134)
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

	var back_row := HBoxContainer.new()
	back_row.alignment = BoxContainer.ALIGNMENT_CENTER
	var back_btn := _make_cta("ĐÃ HIỂU — QUAY LẠI" if is_vi else "GOT IT — BACK", ShiftwardTheme.COL_AMBER, ShiftwardTheme.COL_AMBER_LIGHT, Color("#0E1117"), Vector2(220, 40))
	back_btn.pressed.connect(func():
		if _return_screen_after_help == ScreenId.PAUSE:
			show_pause_menu()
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
		nm.text = "* " + String(rdef["name"])
		nm.add_theme_color_override("font_color", rcol)
		nm.add_theme_font_size_override("font_size", 15)
		nm.add_theme_font_override("font", ShiftwardTheme.get_font_bold())
		rvb.add_child(nm)

		var desc := Label.new()
		desc.text = String(rdef["desc"])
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
	current_screen = ScreenId.END
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_backdrop.color = Color(0.03, 0.04, 0.07, 0.90)
	_last_telemetry_json = JSON.stringify(telemetry, "  ")

	var modal_h := 560.0 if (victory and not mvp_candidates.is_empty()) else 400.0
	var vb := _create_centered_modal(Vector2(780, modal_h), Color("#FFE28A") if victory else ShiftwardTheme.COL_DANGER, 18)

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
				cw.setup(6600, cdef, { "id": lid, "finish_tier": 4, "seal_id": String(cand.get("seal_id", "RESONANT")), "serial_tag": String(ldef.get("serial", "001/012")), "battle_mark": "24K HEIRLOOM" }, ldef)
				mbox.add_child(cw)

				var dmg_lbl := Label.new()
				dmg_lbl.text = "%s · %.1fk DMG" % [String(ldef.get("name", lid)), float(cand.get("total_dmg", 0.0)) / 1000.0]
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

	var stats := RichTextLabel.new()
	stats.bbcode_enabled = true
	stats.fit_content = true
	stats.custom_minimum_size = Vector2(700, 108)
	stats.add_theme_font_size_override("normal_font_size", 12)
	stats.text = (
		"[color=#FF9E2C][b]RUN TELEMETRY SCORECARD[/b][/color]\n"
		+ "• Core HP: [b]%d / 15[/b]  |  Wave: [b]%d / 5[/b]  |  Kills: [b]%d[/b]\n"
		+ "• Deploys / Awakenings: [b]%d[/b] (%d Awaken)  |  Shifts: [b]%d[/b] ([color=#2EE6D6][b]%.1f%%[/b][/color])\n"
		+ "• Overclocks: [color=#FF9E2C][b]%d[/b][/color]  |  Vanguard Blocks: [b]%d[/b]  |  Dragged Foes: [b]%d[/b]  |  Time: [b]%.1fs[/b]"
	) % [
		int(telemetry.get("core_hp_end", 0)),
		int(telemetry.get("wave_reached", 1)),
		int(telemetry.get("kills_total", 0)),
		builds,
		int(telemetry.get("merges_done", 0)),
		shifts,
		shift_ratio,
		int(telemetry.get("overclock_triggers", 0)),
		int(telemetry.get("vanguard_blocks", 0)),
		int(telemetry.get("vanguard_drags", 0)),
		float(telemetry.get("run_duration_sec", 0.0)),
	]
	grid_panel.add_child(stats)
	vb.add_child(grid_panel)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 14)

	var again_btn := _make_cta(Loc.t("btn_play_again"), ShiftwardTheme.COL_AMBER, ShiftwardTheme.COL_AMBER_LIGHT, Color("#0E1117"), Vector2(210, 42))
	again_btn.pressed.connect(func(): restart_requested.emit())
	btn_row.add_child(again_btn)

	var copy_btn := _make_cta(Loc.t("btn_copy_json"), Color("#162832"), ShiftwardTheme.COL_TEAL, ShiftwardTheme.COL_TEAL, Vector2(200, 42))
	copy_btn.pressed.connect(func():
		DisplayServer.clipboard_set(_last_telemetry_json)
		copy_btn.text = "COPIED!"
	)
	btn_row.add_child(copy_btn)

	var title_btn := _make_cta(Loc.t("btn_title"), Color("#171E2C"), ShiftwardTheme.COL_SLATE_BORDER, Color("#CBD5E1"), Vector2(150, 42))
	title_btn.pressed.connect(func(): return_to_title_requested.emit())
	btn_row.add_child(title_btn)

	vb.add_child(btn_row)
	again_btn.grab_focus.call_deferred()
