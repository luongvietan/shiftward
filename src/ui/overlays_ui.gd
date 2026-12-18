class_name OverlaysUI
extends Control
## Unified Responsive Screen Stack & Modal Overlays for SHIFTWARD v0.2
## (per awesome-gamedev-agent-skills / game-ui-ux & godot-ui-control):
## - True Full-Rect responsive anchoring across 1280x720, 1280x800, and 1536x720 Ultrawide
## - Illustrated Title Screen (featuring Nano Banana 3 key_art_title.png)
## - Pause / Accessibility Settings Modal (Slow-Mo, Shake, Audio, Resume, Restart, Title)
## - Visual Illustrated How-To-Play Guide (3-step tectonic breakdown with painted thumbnails)
## - Illustrated 1-of-3 Dual-Cast Card Draft Overlay
## - Relic Vault 1-of-3 Overlay
## - Victory / Defeat Telemetry Scorecard Overlay
## - Automatic grab_focus() on every screen open for keyboard/gamepad accessibility!

signal start_campaign_requested()
signal resume_requested()
signal restart_requested()
signal return_to_title_requested()
signal draft_chosen(card_id: String)
signal relic_chosen(relic_id: String)
signal slowmo_cycle_requested()
signal shake_toggle_requested()
signal mute_toggle_requested()
signal xray_toggle_requested()

enum ScreenId { NONE = 0, TITLE = 1, PAUSE = 2, HOW_TO_PLAY = 3, DRAFT = 4, RELIC = 5, END = 6 }

const KEYWORD_GLOSSARY: Dictionary = {
	"Overclock": "[color=#FF9E2C][b]OVERCLOCK[/b][/color]: Shift a slab so 3 adjacent towers have 3 distinct tags (Line or L) -> [b]x3.0 DMG[/b] (+0.5x per extra tower) + [b]+45% Armor Pierce[/b] + Seismic Pulse for 4s!",
	"Conduit": "[color=#2EE6D6][b]PASSIVE CONDUIT[/b][/color]: Adjacent towers of DIFFERENT tags link for [b]+15% DMG[/b] + tag bonus (Pyro:+3 Burn, Volt:+1 Chain, Cryo:+15% vs Slow, Kinetic:+20% Spd).",
	"Burn": "[color=#FF5A1F][b]BURN[/b][/color]: Deals 2.5 DMG per stack every 0.5s, decaying by 1 stack per tick.",
	"Slow": "[color=#6EC1FF][b]SLOW[/b][/color]: Reduces enemy movement speed by 30%. Volt towers deal +20% bonus DMG to Slowed foes.",
	"Shock": "[color=#00F0FF][b]SHOCK[/b][/color]: +20% DMG taken from Chain Lightning and Overclocked attacks.",
	"Oil": "[color=#D48C46][b]OIL SLAB[/b][/color]: Enemies walking over Oil take +35% PYRO damage for 3.5s.",
	"Haste": "[color=#F4C430][b]HASTE SLAB[/b][/color]: Tower standing on this slab gains +28% Attack Speed.",
	"Heated": "[color=#FF7043][b]HEATED AXIS[/b][/color]: Sliding the same row twice costs +1 Energy (2x = Overheated, Locked). Cools each wave.",
	"Anchor": "[color=#D4A446][b]ANCHOR[/b][/color]: Fixed obsidian keystone row/slab that never shifts.",
}

var current_screen: int = ScreenId.NONE
var _return_screen_after_help: int = ScreenId.TITLE
var _backdrop: ColorRect
var _root_container: Control
var _last_telemetry_json: String = ""

# Live setting labels mirrored into Title / Pause menus
var setting_slowmo_label: String = "Slow-Mo: 0.25x"
var setting_shake_label: String = "Screen Shake: ON"
var setting_mute_label: String = "Audio SFX: ON"
var setting_xray_label: String = "Slices: 1.0x (V)"


static func extract_keywords_bbcode(text: String) -> String:
	var out: Array[String] = []
	for kw in KEYWORD_GLOSSARY.keys():
		if text.findn(kw) != -1:
			out.append(String(KEYWORD_GLOSSARY[kw]))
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


func _make_cta(text: String, bg: Color, border: Color, txt_col: Color = Color("#0E1117"), min_sz: Vector2 = Vector2(210, 42)) -> Button:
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
	b.add_theme_font_size_override("font_size", 14)
	return b


func _create_centered_modal(min_sz: Vector2, border_col: Color = ShiftwardTheme.COL_AMBER) -> VBoxContainer:
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root_container.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = min_sz
	panel.add_theme_stylebox_override("panel", ShiftwardTheme.make_obsidian_panel(Color("#121722"), border_col, 8, 22, true))
	center.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	panel.add_child(vb)
	return vb


# ==============================================================================
# 1. LIVE ANIMATED PURE-2D VOXEL HIGHLAND DIORAMA TITLE SCREEN
# ==============================================================================

func show_title_screen() -> void:
	_clear_root()
	current_screen = ScreenId.TITLE
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	# Keep backdrop fully transparent so the LIVE 426x240 highland meadow, stream,
	# swaying cherry blossoms & rotating voxel towers breathe behind the Title UI!
	_backdrop.color = Color(0.0, 0.0, 0.0, 0.0)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_right", 44)
	margin.add_theme_constant_override("margin_left", 40)
	margin.add_theme_constant_override("margin_top", 28)
	margin.add_theme_constant_override("margin_bottom", 28)
	_root_container.add_child(margin)

	var hbox := HBoxContainer.new()
	margin.add_child(hbox)

	# Left Column: Clean @BeyondTheBoxCN-style minimal craft badges letting live diorama shine!
	var left_vb := VBoxContainer.new()
	left_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_vb.add_theme_constant_override("separation", 10)
	hbox.add_child(left_vb)

	var top_pill := PanelContainer.new()
	top_pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	top_pill.add_theme_stylebox_override("panel", ShiftwardTheme.make_obsidian_panel(Color(0.05, 0.08, 0.11, 0.80), ShiftwardTheme.COL_TEAL, 6, 10))
	var tp_lbl := Label.new()
	tp_lbl.text = "PURE 2D PIXEL SLICES  •  426x240 x3 NEAREST  •  ZERO 3D MESH"
	tp_lbl.add_theme_color_override("font_color", ShiftwardTheme.COL_TEAL)
	tp_lbl.add_theme_font_size_override("font_size", 11)
	top_pill.add_child(tp_lbl)
	left_vb.add_child(top_pill)

	var left_spacer := Control.new()
	left_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_vb.add_child(left_spacer)

	var bot_row := HBoxContainer.new()
	bot_row.add_theme_constant_override("separation", 10)
	left_vb.add_child(bot_row)

	var xray_preview_btn := _make_cta("PREVIEW 2.15x SLICES (V)", Color(0.08, 0.15, 0.19, 0.90), ShiftwardTheme.COL_TEAL, ShiftwardTheme.COL_TEAL, Vector2(215, 34))
	xray_preview_btn.add_theme_font_size_override("font_size", 11)
	xray_preview_btn.pressed.connect(func():
		xray_toggle_requested.emit()
		xray_preview_btn.text = setting_xray_label
	)
	bot_row.add_child(xray_preview_btn)

	var badge_pill := PanelContainer.new()
	badge_pill.add_theme_stylebox_override("panel", ShiftwardTheme.make_obsidian_panel(Color(0.05, 0.07, 0.10, 0.82), ShiftwardTheme.COL_BRASS_DIM, 6, 8))
	var badge := Label.new()
	badge.text = "SHIFTWARD v0.3  |  17 ARTICULATED VOXEL STACKS  |  5 WAVES + MINI-BOSS"
	badge.add_theme_color_override("font_color", Color("#E2E8F0"))
	badge.add_theme_font_size_override("font_size", 11)
	badge_pill.add_child(badge)
	bot_row.add_child(badge_pill)

	# Right Floating Obsidian Command Card
	var right_center := CenterContainer.new()
	hbox.add_child(right_center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(380, 430)
	card.add_theme_stylebox_override("panel", ShiftwardTheme.make_obsidian_panel(Color(0.06, 0.09, 0.13, 0.90), ShiftwardTheme.COL_BRASS, 10, 26, true))
	right_center.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	card.add_child(vb)

	var kicker := Label.new()
	kicker.text = "TECTONIC VOXEL-SLICE DECKBUILDER TD"
	kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	kicker.add_theme_color_override("font_color", ShiftwardTheme.COL_TEAL)
	kicker.add_theme_font_size_override("font_size", 11)
	vb.add_child(kicker)

	var title := Label.new()
	title.text = "SHIFTWARD"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", ShiftwardTheme.COL_AMBER)
	title.add_theme_font_size_override("font_size", 42)
	vb.add_child(title)

	var pitch := Label.new()
	pitch.text = "Every card builds a tower OR shifts the highland viaduct.\nSnap 3 distinct tower tags together mid-wave to unleash Faultline Overclock x3.0!"
	pitch.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pitch.autowrap_mode = TextServer.AUTOWRAP_WORD
	pitch.add_theme_color_override("font_color", Color("#E2E8F0"))
	pitch.add_theme_font_size_override("font_size", 13)
	vb.add_child(pitch)

	var sep := HSeparator.new()
	vb.add_child(sep)

	var play_btn := _make_cta("PLAY CAMPAIGN (5 WAVES)", ShiftwardTheme.COL_AMBER, ShiftwardTheme.COL_AMBER_LIGHT, Color("#0E1117"), Vector2(320, 50))
	play_btn.name = "PlayCampaignButton"
	play_btn.add_theme_font_size_override("font_size", 16)
	play_btn.pressed.connect(func(): start_campaign_requested.emit())
	vb.add_child(play_btn)

	var help_btn := _make_cta("HOW TO PLAY (VISUAL GUIDE)", Color("#162933"), ShiftwardTheme.COL_TEAL, ShiftwardTheme.COL_TEAL, Vector2(320, 42))
	help_btn.pressed.connect(func(): show_how_to_play(ScreenId.TITLE))
	vb.add_child(help_btn)

	# Quick Accessibility / Audio Settings Row
	var opt_row := HBoxContainer.new()
	opt_row.alignment = BoxContainer.ALIGNMENT_CENTER
	opt_row.add_theme_constant_override("separation", 8)
	var b_slow := _make_cta(setting_slowmo_label, Color("#17202E"), ShiftwardTheme.COL_SLATE_BORDER, Color("#E2E8F0"), Vector2(156, 34))
	b_slow.add_theme_font_size_override("font_size", 11)
	b_slow.pressed.connect(func():
		slowmo_cycle_requested.emit()
		b_slow.text = setting_slowmo_label
	)
	var b_sfx := _make_cta(setting_mute_label, Color("#17202E"), ShiftwardTheme.COL_SLATE_BORDER, Color("#E2E8F0"), Vector2(156, 34))
	b_sfx.add_theme_font_size_override("font_size", 11)
	b_sfx.pressed.connect(func():
		mute_toggle_requested.emit()
		b_sfx.text = setting_mute_label
	)
	opt_row.add_child(b_slow)
	opt_row.add_child(b_sfx)
	vb.add_child(opt_row)

	var foot := Label.new()
	foot.text = "Drag or Click-to-Target  |  V: 2.15x Slices  |  Space: Pause  |  Z: Undo"
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	foot.add_theme_color_override("font_color", ShiftwardTheme.COL_MUTED)
	foot.add_theme_font_size_override("font_size", 11)
	vb.add_child(foot)

	# Mandatory gamepad/keyboard focus on open (game-ui-ux Pattern #4)
	play_btn.grab_focus.call_deferred()


# ==============================================================================
# 2. PAUSE & ACCESSIBILITY SETTINGS MENU
# ==============================================================================

func show_pause_menu() -> void:
	_clear_root()
	current_screen = ScreenId.PAUSE
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_backdrop.color = Color(0.03, 0.04, 0.07, 0.80)

	var vb := _create_centered_modal(Vector2(420, 390), ShiftwardTheme.COL_TEAL)

	var title := Label.new()
	title.text = "TACTICAL PAUSE"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", ShiftwardTheme.COL_AMBER)
	title.add_theme_font_size_override("font_size", 24)
	vb.add_child(title)

	var resume_btn := _make_cta("RESUME BATTLE", ShiftwardTheme.COL_AMBER, ShiftwardTheme.COL_AMBER_LIGHT, Color("#0E1117"), Vector2(340, 44))
	resume_btn.name = "ResumeButton"
	resume_btn.pressed.connect(func(): resume_requested.emit())
	vb.add_child(resume_btn)

	var help_btn := _make_cta("HOW TO PLAY", Color("#162832"), ShiftwardTheme.COL_TEAL, ShiftwardTheme.COL_TEAL, Vector2(340, 38))
	help_btn.pressed.connect(func(): show_how_to_play(ScreenId.PAUSE))
	vb.add_child(help_btn)

	# Accessibility toggles (per game-feel Workflow #4!)
	var b_slow := _make_cta(setting_slowmo_label, Color("#17202E"), ShiftwardTheme.COL_SLATE_BORDER, Color("#E2E8F0"), Vector2(340, 36))
	b_slow.pressed.connect(func():
		slowmo_cycle_requested.emit()
		b_slow.text = setting_slowmo_label
	)
	vb.add_child(b_slow)

	var b_shk := _make_cta(setting_shake_label, Color("#17202E"), ShiftwardTheme.COL_SLATE_BORDER, Color("#E2E8F0"), Vector2(340, 36))
	b_shk.pressed.connect(func():
		shake_toggle_requested.emit()
		b_shk.text = setting_shake_label
	)
	vb.add_child(b_shk)

	var b_sfx := _make_cta(setting_mute_label, Color("#17202E"), ShiftwardTheme.COL_SLATE_BORDER, Color("#E2E8F0"), Vector2(340, 36))
	b_sfx.pressed.connect(func():
		mute_toggle_requested.emit()
		b_sfx.text = setting_mute_label
	)
	vb.add_child(b_sfx)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	var rst_btn := _make_cta("RESTART RUN", Color("#2B1A1E"), ShiftwardTheme.COL_DANGER, Color("#FCA5A5"), Vector2(164, 38))
	rst_btn.pressed.connect(func(): restart_requested.emit())
	var ttl_btn := _make_cta("TITLE SCREEN", Color("#18202E"), ShiftwardTheme.COL_SLATE_BORDER, Color("#CBD5E1"), Vector2(164, 38))
	ttl_btn.pressed.connect(func(): return_to_title_requested.emit())
	row.add_child(rst_btn)
	row.add_child(ttl_btn)
	vb.add_child(row)

	resume_btn.grab_focus.call_deferred()


# ==============================================================================
# 3. VISUAL HOW-TO-PLAY OVERLAY (WITH PAINTED ART THUMBNAILS)
# ==============================================================================

func show_how_to_play(return_to: int = ScreenId.TITLE) -> void:
	_clear_root()
	_return_screen_after_help = return_to
	current_screen = ScreenId.HOW_TO_PLAY
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_backdrop.color = Color(0.03, 0.04, 0.07, 0.88)

	var vb := _create_centered_modal(Vector2(780, 440), ShiftwardTheme.COL_TEAL)

	var title := Label.new()
	title.text = "HOW TO PLAY SHIFTWARD — MASTER THE FAULTLINE"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", ShiftwardTheme.COL_AMBER)
	title.add_theme_font_size_override("font_size", 22)
	vb.add_child(title)

	var cols := HBoxContainer.new()
	cols.alignment = BoxContainer.ALIGNMENT_CENTER
	cols.add_theme_constant_override("separation", 16)
	vb.add_child(cols)

	var pillars := [
		{
			"title": "1. BUILD & MERGE (AMBER)",
			"col": ShiftwardTheme.COL_AMBER,
			"tex": ArtRegistry.get_tex("tower_T01"),
			"body": "Drop any Tower card onto a raised Obsidian Slab to build. Drop an identical card onto an existing tower to MERGE it up to Lv3!"
		},
		{
			"title": "2. TECTONIC SHIFT (TEAL)",
			"col": ShiftwardTheme.COL_TEAL,
			"tex": ArtRegistry.get_tex("card_surge"),
			"body": "Drop ANY card onto a teal Rail Handle (<>) to slide that entire row mid-combat (or use Pivot 2x2). Auto Slow-Mo lets you preview the Ghost Path safely!"
		},
		{
			"title": "3. OVERCLOCK x3.0 (GOLD)",
			"col": ShiftwardTheme.COL_AMBER_LIGHT,
			"tex": ArtRegistry.get_tex("card_overclock"),
			"body": "Shift so 3 adjacent towers of 3 DIFFERENT tags form a Line or L-Triad! Triggers x3.0 DMG, +45% Armor Shred & an explosive Seismic Pulse!"
		},
	]

	for p in pillars:
		var box := PanelContainer.new()
		box.custom_minimum_size = Vector2(232, 285)
		box.add_theme_stylebox_override("panel", ShiftwardTheme.make_obsidian_panel(Color("#171E2C"), p["col"], 6, 12))
		var bvb := VBoxContainer.new()
		bvb.add_theme_constant_override("separation", 10)
		box.add_child(bvb)

		var lbl := Label.new()
		lbl.text = String(p["title"])
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.add_theme_color_override("font_color", p["col"])
		lbl.add_theme_font_size_override("font_size", 13)
		bvb.add_child(lbl)

		if p["tex"] != null:
			var tr := TextureRect.new()
			tr.texture = p["tex"]
			tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			tr.custom_minimum_size = Vector2(204, 112)
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			bvb.add_child(tr)

		var desc := Label.new()
		desc.text = String(p["body"])
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD
		desc.add_theme_color_override("font_color", Color("#E2E8F0"))
		desc.add_theme_font_size_override("font_size", 12)
		bvb.add_child(desc)
		cols.add_child(box)

	var back_row := HBoxContainer.new()
	back_row.alignment = BoxContainer.ALIGNMENT_CENTER
	var back_btn := _make_cta("GOT IT — BACK", ShiftwardTheme.COL_AMBER, ShiftwardTheme.COL_AMBER_LIGHT, Color("#0E1117"), Vector2(220, 42))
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
# 4. ILLUSTRATED DRAFT 1-OF-3 CARD OVERLAY
# ==============================================================================

func show_draft_offer(wave_cleared: int, card_ids: Array[String], card_defs: Dictionary) -> void:
	_clear_root()
	current_screen = ScreenId.DRAFT
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_backdrop.color = Color(0.03, 0.04, 0.07, 0.86)

	var vb := _create_centered_modal(Vector2(760, 460), ShiftwardTheme.COL_AMBER)

	var title := Label.new()
	title.text = "WAVE %d CLEARED — DRAFT 1 DUAL-CAST CARD" % wave_cleared
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", ShiftwardTheme.COL_AMBER)
	title.add_theme_font_size_override("font_size", 22)
	vb.add_child(title)

	var sub := Label.new()
	sub.text = "Every card works BOTH ways: drop on a Slab to Build/Cast, or drop on a teal Rail <> to Tectonic Shift!"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_color_override("font_color", Color("#A8B4C4"))
	sub.add_theme_font_size_override("font_size", 13)
	vb.add_child(sub)

	var hbox := HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 18)
	vb.add_child(hbox)

	var first_btn: Button = null
	for cid in card_ids:
		var cdef: Dictionary = card_defs[cid]
		var panel := PanelContainer.new()
		panel.custom_minimum_size = Vector2(222, 312)
		var border_col := ShiftwardTheme.COL_AMBER if String(cdef.get("category", "")) == "TOWER" else ShiftwardTheme.COL_TEAL
		panel.add_theme_stylebox_override("panel", ShiftwardTheme.make_obsidian_panel(Color("#182030"), border_col, 7, 12, true))

		var cvb := VBoxContainer.new()
		cvb.add_theme_constant_override("separation", 7)
		panel.add_child(cvb)

		var hdr := Label.new()
		hdr.text = "[%dE] %s" % [int(cdef["energy_cost"]), String(cdef["name"])]
		hdr.add_theme_color_override("font_color", ShiftwardTheme.COL_AMBER_LIGHT)
		hdr.add_theme_font_size_override("font_size", 14)
		cvb.add_child(hdr)

		# Pure-2D Voxel / Bayer Pixel Artwork Preview!
		var art_tex := ArtRegistry.get_card_art(cdef)
		if art_tex != null:
			var art_box := PanelContainer.new()
			art_box.add_theme_stylebox_override("panel", ShiftwardTheme.make_obsidian_panel(Color("#0D1119"), ShiftwardTheme.COL_BRASS_DIM, 4, 2))
			var tr := TextureRect.new()
			tr.texture = art_tex
			tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			tr.custom_minimum_size = Vector2(190, 92)
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED if ArtRegistry.is_card_art_sprite(cdef) else TextureRect.STRETCH_KEEP_ASPECT_COVERED
			art_box.add_child(tr)
			cvb.add_child(art_box)

		var b_lbl := Label.new()
		b_lbl.text = "BUILD / CAST:\n" + String(cdef.get("build_desc", ""))
		b_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
		b_lbl.add_theme_color_override("font_color", Color("#FFD599"))
		b_lbl.add_theme_font_size_override("font_size", 11)
		b_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		cvb.add_child(b_lbl)

		var s_lbl := Label.new()
		var sv := String(cdef.get("shift_vector", "ROW_SLIDE"))
		var sv_lbl := "PIVOT 2x2" if sv == "PIVOT_2X2" else ("ROW / 2x2" if sv == "ANY" else "SLIDE ROW")
		s_lbl.text = "SHIFT (%s):\n%s" % [sv_lbl, String(cdef.get("shift_desc", ""))]
		s_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
		s_lbl.add_theme_color_override("font_color", Color("#7BF5EA"))
		s_lbl.add_theme_font_size_override("font_size", 11)
		cvb.add_child(s_lbl)

		var pick_btn := _make_cta("ADD TO DECK", ShiftwardTheme.COL_AMBER, ShiftwardTheme.COL_AMBER_LIGHT, Color("#0E1117"), Vector2(194, 34))
		var cap_id := cid
		pick_btn.pressed.connect(func(): draft_chosen.emit(cap_id))
		cvb.add_child(pick_btn)
		if first_btn == null:
			first_btn = pick_btn
		hbox.add_child(panel)

	var skip_row := HBoxContainer.new()
	skip_row.alignment = BoxContainer.ALIGNMENT_CENTER
	var skip_btn := _make_cta("SKIP DRAFT  (+2 Core HP & +15 Gold)", Color("#1A2332"), ShiftwardTheme.COL_SLATE_BORDER, Color("#DCE5F2"), Vector2(310, 36))
	skip_btn.pressed.connect(func(): draft_chosen.emit("SKIP_HEAL"))
	skip_row.add_child(skip_btn)
	vb.add_child(skip_row)

	if first_btn != null:
		first_btn.grab_focus.call_deferred()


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
	title.text = "TECTONIC RELIC VAULT — CHOOSE 1 PERMANENT RELIC"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", ShiftwardTheme.COL_TEAL)
	title.add_theme_font_size_override("font_size", 22)
	vb.add_child(title)

	var sub := Label.new()
	sub.text = "Wave 4 Siege & Wave 5 Mini-Boss Anchor Brute lie ahead. Empower your bastion!"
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
		nm.add_theme_font_size_override("font_size", 16)
		rvb.add_child(nm)

		var desc := Label.new()
		desc.text = String(rdef["desc"])
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD
		desc.add_theme_color_override("font_color", Color("#F1F5F9"))
		desc.add_theme_font_size_override("font_size", 13)
		desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		rvb.add_child(desc)

		var btn := _make_cta("EQUIP RELIC", ShiftwardTheme.COL_TEAL, ShiftwardTheme.COL_AMBER_LIGHT, Color("#0E1117"), Vector2(184, 38))
		var cap_rid := rid
		btn.pressed.connect(func(): relic_chosen.emit(cap_rid))
		rvb.add_child(btn)
		if first_btn == null:
			first_btn = btn
		hbox.add_child(panel)

	if first_btn != null:
		first_btn.grab_focus.call_deferred()


# ==============================================================================
# 6. VICTORY / DEFEAT TELEMETRY SCORECARD
# ==============================================================================

func show_end_screen(victory: bool, telemetry: Dictionary) -> void:
	_clear_root()
	current_screen = ScreenId.END
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_backdrop.color = Color(0.03, 0.04, 0.07, 0.88)
	_last_telemetry_json = JSON.stringify(telemetry, "  ")

	var vb := _create_centered_modal(Vector2(700, 390), ShiftwardTheme.COL_AMBER if victory else ShiftwardTheme.COL_DANGER)

	var title := Label.new()
	title.text = "CITADEL SECURED — VICTORY!" if victory else "CORE BREACHED — DEFEAT"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", ShiftwardTheme.COL_AMBER if victory else ShiftwardTheme.COL_DANGER)
	title.add_theme_font_size_override("font_size", 28)
	vb.add_child(title)

	var sub := Label.new()
	sub.text = "Anchor Brute shattered! All 5 Waves survived." if victory else (
		"Reached Wave %d/5. Tip: Trigger Faultline Overclock x3.0 by sliding 3 different tower tags together!" % int(telemetry.get("wave_reached", 1))
	)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_color_override("font_color", Color("#CBD5E1"))
	sub.add_theme_font_size_override("font_size", 14)
	vb.add_child(sub)

	var grid_panel := PanelContainer.new()
	grid_panel.add_theme_stylebox_override("panel", ShiftwardTheme.make_obsidian_panel(Color("#0D1119"), ShiftwardTheme.COL_SLATE_BORDER, 6, 16))

	var builds := int(telemetry.get("build_uses", 0))
	var shifts := int(telemetry.get("shift_uses", 0))
	var shift_ratio := float(shifts) / maxf(1.0, float(builds + shifts)) * 100.0
	var t_build := float(telemetry.get("time_to_first_build_sec", -1.0))
	var t_shift := float(telemetry.get("time_to_first_shift_sec", -1.0))

	var stats := RichTextLabel.new()
	stats.bbcode_enabled = true
	stats.fit_content = true
	stats.custom_minimum_size = Vector2(620, 140)
	stats.text = (
		"[color=#FF9E2C][b]RUN TELEMETRY SCORECARD[/b][/color]\n"
		+ "• Core HP Remaining: [b]%d / 15[/b]    |    Wave Reached: [b]%d / 5[/b]    |    Enemies Defeated: [b]%d[/b]\n"
		+ "• Builds / Merges: [b]%d[/b] (%d Merges)    |    Tectonic Shifts: [b]%d[/b] ([color=#2EE6D6][b]%.1f%% Shift Ratio[/b][/color])\n"
		+ "• Faultline Overclocks Triggered: [color=#FF9E2C][b]%d[/b][/color]    |    Blocked Shift Attempts: [b]%d[/b]\n"
		+ "• Time to 1st Build: [b]%s[/b]    |    Time to 1st Shift: [b]%s[/b]    |    Run Time: [b]%.1fs[/b]"
	) % [
		int(telemetry.get("core_hp_end", 0)),
		int(telemetry.get("wave_reached", 1)),
		int(telemetry.get("kills_total", 0)),
		builds,
		int(telemetry.get("merges_done", 0)),
		shifts,
		shift_ratio,
		int(telemetry.get("overclock_triggers", 0)),
		int(telemetry.get("blocked_shift_attempts", 0)),
		("%.1fs" % t_build) if t_build >= 0.0 else "N/A",
		("%.1fs" % t_shift) if t_shift >= 0.0 else "N/A",
		float(telemetry.get("run_duration_sec", 0.0)),
	]
	grid_panel.add_child(stats)
	vb.add_child(grid_panel)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 16)

	var again_btn := _make_cta("PLAY AGAIN (NEW SEED)", ShiftwardTheme.COL_AMBER, ShiftwardTheme.COL_AMBER_LIGHT, Color("#0E1117"), Vector2(220, 44))
	again_btn.pressed.connect(func(): restart_requested.emit())
	btn_row.add_child(again_btn)

	var copy_btn := _make_cta("COPY TELEMETRY JSON", Color("#162832"), ShiftwardTheme.COL_TEAL, ShiftwardTheme.COL_TEAL, Vector2(205, 44))
	copy_btn.pressed.connect(func():
		DisplayServer.clipboard_set(_last_telemetry_json)
		copy_btn.text = "COPIED TO CLIPBOARD!"
	)
	btn_row.add_child(copy_btn)

	var title_btn := _make_cta("TITLE SCREEN", Color("#171E2C"), ShiftwardTheme.COL_SLATE_BORDER, Color("#CBD5E1"), Vector2(150, 44))
	title_btn.pressed.connect(func(): return_to_title_requested.emit())
	btn_row.add_child(title_btn)

	vb.add_child(btn_row)
	again_btn.grab_focus.call_deferred()
