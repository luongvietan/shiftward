class_name OverlaysUI
extends Control
## Modal Overlays & Nested Keyword Tooltip Renderer for SHIFTWARD Prototype v0.1:
## 1. Draft 1-of-3 Card Overlay (+ Skip for +2 HP & +15g)
## 2. Wave 3 Relic 1-of-3 Choice Overlay
## 3. Victory / Defeat Scorecard Overlay (1-click Play Again + Live Telemetry + Copy JSON)

signal draft_chosen(card_id: String)
signal relic_chosen(relic_id: String)
signal play_again_requested()

const KEYWORD_GLOSSARY: Dictionary = {
	"Overclock": "[color=#FF9E2C][b]OVERCLOCK[/b][/color]: Shift a slab so 3 adjacent towers have 3 distinct tags (Line or L) -> [b]x3.0 DMG[/b] (+0.5x per extra tower) + [b]+45% Armor Pierce[/b] + Seismic Pulse for 4s!",
	"Conduit": "[color=#2EE6D6][b]PASSIVE CONDUIT[/b][/color]: Adjacent towers of DIFFERENT tags link for [b]+15% DMG[/b] + tag bonus (Pyro:+3 Burn, Volt:+1 Chain, Cryo:+15% vs Slow, Kinetic:+20% Spd).",
	"Burn": "[color=#FF5A1F][b]BURN[/b][/color]: Deals 2.5 DMG per stack every 0.5s, decaying by 1 stack per tick.",
	"Slow": "[color=#6EC1FF][b]SLOW[/b][/color]: Reduces enemy movement speed by 30%. Volt towers deal +20% bonus DMG to Slowed foes.",
	"Shock": "[color=#00F0FF][b]SHOCK[/b][/color]: +20% DMG taken from Chain Lightning and Overclocked attacks.",
	"Oil": "[color=#D48C46][b]OIL SLAB[/b][/color]: Enemies walking over Oil take +35% PYRO damage for 3.5s.",
	"Haste": "[color=#F4C430][b]HASTE SLAB[/b][/color]: Tower standing on this slab gains +28% Attack Speed.",
	"Heated": "[color=#FF7043][b]HEATED AXIS[/b][/color]: Sliding the same row twice costs +1 Energy (2x = Overheated, +2 Energy). Cools each wave.",
	"Anchor": "[color=#D4A446][b]ANCHOR[/b][/color]: Fixed obsidian keystone row/slab that never shifts.",
}

var _backdrop: ColorRect
var _modal_box: PanelContainer
var _modal_vbox: VBoxContainer
var _last_telemetry_json: String = ""


static func extract_keywords_bbcode(text: String) -> String:
	var out: Array[String] = []
	for kw in KEYWORD_GLOSSARY.keys():
		if text.findn(kw) != -1:
			out.append(String(KEYWORD_GLOSSARY[kw]))
	return "\n".join(out)


func _ready() -> void:
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	position = Vector2.ZERO
	size = Vector2(1280, 720)
	z_index = 200
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false

	_backdrop = ColorRect.new()
	_backdrop.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_backdrop.position = Vector2.ZERO
	_backdrop.size = Vector2(1280, 720)
	_backdrop.color = Color(0.03, 0.04, 0.07, 0.88)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_backdrop)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_TOP_LEFT)
	center.position = Vector2.ZERO
	center.size = Vector2(1280, 720)
	add_child(center)

	_modal_box = PanelContainer.new()
	_modal_box.custom_minimum_size = Vector2(720, 420)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#131822")
	sb.border_color = Color("#FF9E2C")
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(24)
	_modal_box.add_theme_stylebox_override("panel", sb)
	center.add_child(_modal_box)

	_modal_vbox = VBoxContainer.new()
	_modal_vbox.add_theme_constant_override("separation", 16)
	_modal_box.add_child(_modal_vbox)


func hide_overlay() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clear_modal()


func _clear_modal() -> void:
	for ch in _modal_vbox.get_children():
		ch.queue_free()


func _make_styled_btn(text: String, bg: Color, border: Color, txt_col: Color = Color("#EDF2F7"), min_sz: Vector2 = Vector2(180, 42)) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_sz
	var st := StyleBoxFlat.new()
	st.bg_color = bg
	st.border_color = border
	st.set_border_width_all(2)
	st.set_corner_radius_all(5)
	var hov := st.duplicate()
	hov.bg_color = bg.lightened(0.14)
	var prs := st.duplicate()
	prs.bg_color = bg.darkened(0.12)
	b.add_theme_stylebox_override("normal", st)
	b.add_theme_stylebox_override("hover", hov)
	b.add_theme_stylebox_override("pressed", prs)
	b.add_theme_color_override("font_color", txt_col)
	b.add_theme_color_override("font_hover_color", txt_col)
	b.add_theme_font_size_override("font_size", 14)
	return b


func show_draft_offer(wave_cleared: int, card_ids: Array[String], card_defs: Dictionary) -> void:
	_clear_modal()
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP

	var title := Label.new()
	title.text = "WAVE %d CLEARED — DRAFT 1 NEW DUAL-CAST CARD" % wave_cleared
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", Color("#FF9E2C"))
	title.add_theme_font_size_override("font_size", 22)
	_modal_vbox.add_child(title)

	var sub := Label.new()
	sub.text = "Every card works BOTH ways: drop on a Slab to Build/Cast, or drop on a teal Rail <> to Tectonic Shift!"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_color_override("font_color", Color("#A8B4C4"))
	sub.add_theme_font_size_override("font_size", 13)
	_modal_vbox.add_child(sub)

	var hbox := HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 20)
	_modal_vbox.add_child(hbox)

	for cid in card_ids:
		var cdef: Dictionary = card_defs[cid]
		var panel := PanelContainer.new()
		panel.custom_minimum_size = Vector2(210, 265)
		var ps := StyleBoxFlat.new()
		ps.bg_color = Color("#1A212E")
		ps.border_color = Color(String(cdef.get("color", "#FF9E2C")))
		ps.set_border_width_all(2)
		ps.set_corner_radius_all(6)
		ps.set_content_margin_all(12)
		panel.add_theme_stylebox_override("panel", ps)

		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 8)
		panel.add_child(vb)

		var hdr := Label.new()
		hdr.text = "[%dE] %s" % [int(cdef["energy_cost"]), String(cdef["name"])]
		hdr.add_theme_color_override("font_color", Color("#FFF2C2"))
		hdr.add_theme_font_size_override("font_size", 15)
		vb.add_child(hdr)

		var b_lbl := Label.new()
		b_lbl.text = "BUILD / CAST:\n" + String(cdef.get("build_desc", ""))
		b_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
		b_lbl.add_theme_color_override("font_color", Color("#FFD599"))
		b_lbl.add_theme_font_size_override("font_size", 12)
		b_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		vb.add_child(b_lbl)

		var s_lbl := Label.new()
		var sv := String(cdef.get("shift_vector", "ROW_SLIDE"))
		var sv_lbl := "PIVOT 2x2" if sv == "PIVOT_2X2" else ("ROW / 2x2" if sv == "ANY" else "SLIDE ROW")
		s_lbl.text = "SHIFT SIDE (%s):\n%s" % [sv_lbl, String(cdef.get("shift_desc", ""))]
		s_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
		s_lbl.add_theme_color_override("font_color", Color("#7BF5EA"))
		s_lbl.add_theme_font_size_override("font_size", 12)
		vb.add_child(s_lbl)

		var pick_btn := _make_styled_btn("ADD TO DECK", Color("#FF9E2C"), Color("#FFF2C2"), Color("#0E1117"), Vector2(180, 36))
		var cap_id := cid
		pick_btn.pressed.connect(func(): draft_chosen.emit(cap_id))
		vb.add_child(pick_btn)

		hbox.add_child(panel)

	var skip_row := HBoxContainer.new()
	skip_row.alignment = BoxContainer.ALIGNMENT_CENTER
	var skip_btn := _make_styled_btn("SKIP DRAFT  (+2 Core HP & +15 Gold)", Color("#1D2532"), Color("#4B5B73"), Color("#DCE5F2"), Vector2(300, 38))
	skip_btn.pressed.connect(func(): draft_chosen.emit("SKIP_HEAL"))
	skip_row.add_child(skip_btn)
	_modal_vbox.add_child(skip_row)


func show_relic_offer(relic_ids: Array[String], relic_defs: Dictionary) -> void:
	_clear_modal()
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP

	var title := Label.new()
	title.text = "TECTONIC RELIC VAULT — CHOOSE 1 PERMANENT RELIC"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", Color("#2EE6D6"))
	title.add_theme_font_size_override("font_size", 22)
	_modal_vbox.add_child(title)

	var sub := Label.new()
	sub.text = "Wave 4 Siege & Wave 5 Mini-Boss Anchor Brute lie ahead. Empower your build!"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_color_override("font_color", Color("#A8B4C4"))
	sub.add_theme_font_size_override("font_size", 13)
	_modal_vbox.add_child(sub)

	var hbox := HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 20)
	_modal_vbox.add_child(hbox)

	for rid in relic_ids:
		var rdef: Dictionary = relic_defs[rid]
		var panel := PanelContainer.new()
		panel.custom_minimum_size = Vector2(210, 235)
		var ps := StyleBoxFlat.new()
		ps.bg_color = Color("#15202B")
		ps.border_color = Color(String(rdef.get("color", "#2EE6D6")))
		ps.set_border_width_all(2)
		ps.set_corner_radius_all(6)
		ps.set_content_margin_all(14)
		panel.add_theme_stylebox_override("panel", ps)

		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 10)
		panel.add_child(vb)

		var nm := Label.new()
		nm.text = "* " + String(rdef["name"])
		nm.add_theme_color_override("font_color", Color(String(rdef.get("color", "#2EE6D6"))))
		nm.add_theme_font_size_override("font_size", 16)
		vb.add_child(nm)

		var desc := Label.new()
		desc.text = String(rdef["desc"])
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD
		desc.add_theme_color_override("font_color", Color("#EDF2F7"))
		desc.add_theme_font_size_override("font_size", 13)
		desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		vb.add_child(desc)

		var btn := _make_styled_btn("EQUIP RELIC", Color("#2EE6D6"), Color("#FFF2C2"), Color("#0E1117"), Vector2(180, 38))
		var cap_rid := rid
		btn.pressed.connect(func(): relic_chosen.emit(cap_rid))
		vb.add_child(btn)

		hbox.add_child(panel)


func show_end_screen(victory: bool, telemetry: Dictionary) -> void:
	_clear_modal()
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_last_telemetry_json = JSON.stringify(telemetry, "  ")

	var title := Label.new()
	title.text = "CITADEL SECURED — VICTORY!" if victory else "CORE BREACHED — DEFEAT"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", Color("#FF9E2C") if victory else Color("#E63946"))
	title.add_theme_font_size_override("font_size", 28)
	_modal_vbox.add_child(title)

	var sub := Label.new()
	sub.text = "Anchor Brute shattered! All 5 Waves survived." if victory else (
		"Reached Wave %d/5. Tip: Trigger Faultline Overclock x3.0 by sliding 3 different tower tags together!" % int(telemetry.get("wave_reached", 1))
	)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_color_override("font_color", Color("#CBD5E1"))
	sub.add_theme_font_size_override("font_size", 14)
	_modal_vbox.add_child(sub)

	# Scorecard Grid
	var grid_panel := PanelContainer.new()
	var gs := StyleBoxFlat.new()
	gs.bg_color = Color("#0F131B")
	gs.border_color = Color("#2C374A")
	gs.set_border_width_all(1)
	gs.set_corner_radius_all(6)
	gs.set_content_margin_all(16)
	grid_panel.add_theme_stylebox_override("panel", gs)

	var builds := int(telemetry.get("build_uses", 0))
	var shifts := int(telemetry.get("shift_uses", 0))
	var shift_ratio := float(shifts) / maxf(1.0, float(builds + shifts)) * 100.0
	var t_build := float(telemetry.get("time_to_first_build_sec", -1.0))
	var t_shift := float(telemetry.get("time_to_first_shift_sec", -1.0))

	var stats := RichTextLabel.new()
	stats.bbcode_enabled = true
	stats.fit_content = true
	stats.custom_minimum_size = Vector2(620, 145)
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
	_modal_vbox.add_child(grid_panel)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 18)

	var again_btn := _make_styled_btn("> PLAY AGAIN (NEW SEED)", Color("#FF9E2C"), Color("#FFF2C2"), Color("#0E1117"), Vector2(240, 44))
	again_btn.pressed.connect(func(): play_again_requested.emit())
	btn_row.add_child(again_btn)

	var copy_btn := _make_styled_btn("COPY TELEMETRY JSON", Color("#1C2736"), Color("#2EE6D6"), Color("#2EE6D6"), Vector2(210, 44))
	copy_btn.pressed.connect(func():
		DisplayServer.clipboard_set(_last_telemetry_json)
		copy_btn.text = "COPIED TO CLIPBOARD!"
	)
	btn_row.add_child(copy_btn)
	_modal_vbox.add_child(btn_row)
