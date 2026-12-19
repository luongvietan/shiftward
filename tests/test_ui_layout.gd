extends SceneTree
## Headless Multi-Resolution UI Layout, Bilingual (VI/EN), Binder & Modal Focus Gate for SHIFTWARD v0.4.

const SIZES: Array[Vector2i] = [
	Vector2i(1280, 720), # Standard 16:9 Desktop
	Vector2i(1280, 800), # Steam Deck 16:10
	Vector2i(1536, 720), # Ultrawide 21:9 expand
]

const LOCALES: Array[String] = ["VI", "EN"]
const FORBIDDEN_STRINGS: Array[String] = [
	"POM+GGX",
	"POM + GGX",
	"PLY2D",
	"RUN TELEMETRY",
	"COPY TELEMETRY",
	"006/012",
	"001/012",
]
const SPELL_IDS: Array[String] = ["C05", "C06", "C07", "C08", "C09", "C10"]

var _glyph_bbcode_re: RegEx = null


func _check_string_glyphs(txt: String, ctx: String, f_reg: Font, f_bold: Font, hits: Array[String]) -> void:
	if txt == "":
		return
	# Strip BBCode tags like [color=#FF9E2C], [b], [/b], etc.
	if _glyph_bbcode_re == null:
		_glyph_bbcode_re = RegEx.new()
		_glyph_bbcode_re.compile("\\[/?[a-zA-Z0-9_=#,. -]+\\]")
	var stripped := _glyph_bbcode_re.sub(txt, "", true)
	for i in range(stripped.length()):
		var cp := stripped.unicode_at(i)
		if cp < 32 or cp == 127:
			continue
		if not f_reg.has_char(cp) or not f_bold.has_char(cp):
			hits.append("%s missing BeVietnamPro glyph U+%04X ('%s') in '%s'" % [ctx, cp, stripped.substr(i, 1), stripped.left(80)])
			return


func _scan_variant_glyphs(val: Variant, ctx: String, f_reg: Font, f_bold: Font, hits: Array[String]) -> void:
	if val is String:
		_check_string_glyphs(val as String, ctx, f_reg, f_bold, hits)
	elif val is Dictionary:
		for k in (val as Dictionary).keys():
			_scan_variant_glyphs((val as Dictionary)[k], "%s.%s" % [ctx, str(k)], f_reg, f_bold, hits)
	elif val is Array:
		for idx in range((val as Array).size()):
			_scan_variant_glyphs((val as Array)[idx], "%s[%d]" % [ctx, idx], f_reg, f_bold, hits)


func _scan_forbidden_strings(root_node: Node, ctx: String) -> Array[String]:
	var hits: Array[String] = []
	var f_reg := ShiftwardTheme.get_font_regular()
	var f_bold := ShiftwardTheme.get_font_bold()
	for node in root_node.find_children("*", "Control", true, false):
		var c := node as Control
		if c == null or not c.is_visible_in_tree():
			continue
		var txt := ""
		if c is Label:
			txt = (c as Label).text
		elif c is Button:
			txt = (c as Button).text
		elif c is RichTextLabel:
			txt = (c as RichTextLabel).text
		if txt == "":
			continue
		for bad in FORBIDDEN_STRINGS:
			if txt.findn(bad) != -1:
				hits.append("%s node=%s contains forbidden '%s' in '%s'" % [ctx, root_node.get_path_to(c), bad, txt])
		if f_reg != null and f_bold != null:
			_check_string_glyphs(txt, "%s node=%s" % [ctx, root_node.get_path_to(c)], f_reg, f_bold, hits)
	return hits


func _check_button_text_fits(btn: Button, label_ctx: String) -> String:
	if btn == null:
		return "%s is null" % label_ctx
	if btn.text.strip_edges() == "":
		return "%s has empty text" % label_ctx
	var f: Font = btn.get_theme_font("font")
	if f == null:
		f = ShiftwardTheme.get_font_bold()
	var fsize := btn.get_theme_font_size("font_size")
	var txt_w := f.get_string_size(btn.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
	var sb := btn.get_theme_stylebox("normal")
	var pad_x := 8.0
	if sb != null:
		pad_x = sb.get_content_margin(SIDE_LEFT) + sb.get_content_margin(SIDE_RIGHT)
	var avail_w := btn.size.x - pad_x
	if txt_w > avail_w + 1.5:
		return "%s text '%s' overflows (txt=%.1f > avail=%.1f, btn_w=%.1f, pad=%.1f)" % [label_ctx, btn.text, txt_w, avail_w, btn.size.x, pad_x]
	return ""


func _make_padded_board_diamond_poly(ui: Node, pad_px: float = 20.0) -> PackedVector2Array:
	var b_t: Vector2 = ui.world_to_screen(ui.board_diorama.grid_to_iso(0.0, 0.0, 0.0))
	var b_r: Vector2 = ui.world_to_screen(ui.board_diorama.grid_to_iso(6.0, 0.0, 0.0))
	var b_b: Vector2 = ui.world_to_screen(ui.board_diorama.grid_to_iso(6.0, 6.0, 0.0))
	var b_l: Vector2 = ui.world_to_screen(ui.board_diorama.grid_to_iso(0.0, 6.0, 0.0))
	var ctr := (b_t + b_r + b_b + b_l) * 0.25
	var poly := PackedVector2Array()
	for pt: Vector2 in [b_t, b_r, b_b, b_l]:
		var dir := (pt - ctr).normalized()
		poly.append(pt + dir * pad_px)
	return poly


func _rect_intersects_poly(r: Rect2, poly: PackedVector2Array) -> bool:
	if not r.has_area() or poly.size() < 3:
		return false
	var rpoly := PackedVector2Array([
		r.position,
		Vector2(r.end.x, r.position.y),
		r.end,
		Vector2(r.position.x, r.end.y),
	])
	return not Geometry2D.intersect_polygons(rpoly, poly).is_empty()


func _initialize() -> void:
	print("=== SHIFTWARD v0.4 MULTI-RES UI, VI/EN & BINDER LAYOUT AUDIT ===")
	var failed := 0
	var scene: PackedScene = load("res://src/view/main_game.tscn")
	if scene == null:
		push_error("Could not load res://src/view/main_game.tscn")
		quit(1)
		return

	var loc_node: Node = root.get_node_or_null("Loc")
	var audio_node: Node = root.get_node_or_null("AudioManager")

	for sz in SIZES:
		var vp := SubViewport.new()
		vp.size = sz
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		root.add_child(vp)

		if loc_node != null:
			loc_node.set_language("VI")
		if audio_node != null:
			audio_node.set_bus_volume_slider("BGM_Bus", 1.0)
			audio_node.set_bus_volume_slider("SFX_Bus", 1.0)

		var ui := scene.instantiate()
		vp.add_child(ui)
		await process_frame
		await process_frame

		var screen := Rect2(Vector2(-2.0, -2.0), Vector2(sz) + Vector2(4.0, 4.0))

		# 1. Title Screen focus + forbidden jargon scan (VI & EN)
		var title_focus := vp.gui_get_focus_owner()
		if title_focus == null:
			failed += 1
			push_error("[FAIL] Title screen has NO focused control at %s!" % str(sz))
		else:
			print("  [PASS] %s Title Screen (VI) focused: %s" % [str(sz), title_focus.name])
		for lang_t in LOCALES:
			if loc_node != null:
				loc_node.set_language(lang_t)
				await process_frame
			for hit in _scan_forbidden_strings(ui.overlays, "Title[%s/%s]" % [str(sz), lang_t]):
				failed += 1
				push_error("[FAIL] " + hit)
			# Verify Title Screen Hazard Selector fits cleanly with 0 clipping!
			var haz_row := ui.overlays.find_child("HazardSelectorRow", true, false) as HBoxContainer
			if haz_row == null or not haz_row.is_visible_in_tree():
				failed += 1
				push_error("[FAIL] HazardSelectorRow missing or hidden on Title at %s (%s)!" % [str(sz), lang_t])
			else:
				var title_card := haz_row.get_parent().get_parent() as PanelContainer
				var tc_rect := title_card.get_global_rect() if title_card != null else screen
				if not screen.encloses(tc_rect):
					failed += 1
					push_error("[FAIL] Title command card clipped at %s (%s): %s" % [str(sz), lang_t, str(tc_rect)])
				for hi in range(4):
					var hb := ui.overlays.find_child("HazardBtn%d" % hi, true, false) as Button
					if hb == null or not hb.is_visible_in_tree():
						failed += 1
						push_error("[FAIL] HazardBtn%d missing at %s (%s)!" % [hi, str(sz), lang_t])
					else:
						var herr := _check_button_text_fits(hb, "HazardBtn%d[%s/%s]" % [hi, str(sz), lang_t])
						if herr != "":
							failed += 1
							push_error("[FAIL] " + herr)
						if not tc_rect.grow(2.0).encloses(hb.get_global_rect()):
							failed += 1
							push_error("[FAIL] HazardBtn%d overflows Title card at %s (%s)!" % [hi, str(sz), lang_t])
		if loc_node != null:
			loc_node.set_language("VI")
			await process_frame

		# 1b. Verify ContinueRunButton hidden state & visible state on Title Screen (VI & EN)
		for show_save in [false, true]:
			ui.overlays.active_run_summary = { "wave": 3, "hazard": 1, "core_hp": 11, "max_core_hp": 15, "endless": false } if show_save else {}
			for lang_c in LOCALES:
				if loc_node != null:
					loc_node.set_language(lang_c)
				ui.overlays.show_title_screen()
				await process_frame
				var cont_btn := ui.overlays.find_child("ContinueRunButton", true, false) as Button
				var play_btn := ui.overlays.find_child("PlayCampaignButton", true, false) as Button
				if cont_btn == null or play_btn == null:
					failed += 1
					push_error("[FAIL] ContinueRunButton or PlayCampaignButton missing on Title at %s (%s)!" % [str(sz), lang_c])
				elif cont_btn.visible != show_save:
					failed += 1
					push_error("[FAIL] ContinueRunButton.visible=%s expected %s at %s (%s)!" % [str(cont_btn.visible), str(show_save), str(sz), lang_c])
				elif show_save:
					var cerr := _check_button_text_fits(cont_btn, "ContinueRunButton[%s/%s]" % [str(sz), lang_c])
					if cerr != "":
						failed += 1
						push_error("[FAIL] " + cerr)
					var t_card := cont_btn.get_parent().get_parent() as PanelContainer
					if t_card != null:
						if not screen.encloses(t_card.get_global_rect()):
							failed += 1
							push_error("[FAIL] Title card with ContinueRunButton clipped at %s (%s): %s" % [str(sz), lang_c, str(t_card.get_global_rect())])
						if not t_card.get_global_rect().grow(2.0).encloses(cont_btn.get_global_rect()):
							failed += 1
							push_error("[FAIL] ContinueRunButton overflows Title card at %s (%s)!" % [str(sz), lang_c])
		ui.overlays.active_run_summary = {}
		if loc_node != null:
			loc_node.set_language("VI")
		ui.overlays.show_title_screen()
		await process_frame
		print("  [PASS] %s Title Screen ContinueRunButton (hidden & visible, VI/EN) OK!" % str(sz))

		# Enter gameplay
		if ui.has_method("enter_gameplay_from_title"):
			ui.enter_gameplay_from_title()
			await process_frame
			await process_frame
			var gp_focus := vp.gui_get_focus_owner()
			if gp_focus == null:
				failed += 1
				push_error("[FAIL] Gameplay entry has NO focused control at %s!" % str(sz))
			else:
				print("  [PASS] %s Gameplay entry focused: %s" % [str(sz), gp_focus.name])

		# Pass 1 Metrics: Unobstructed Playfield Ratio >= 0.65 & 6x6 Board Diamond Footprint + Picking Roundtrip
		var top_bar_c := ui.find_child("TopBar", true, false) as Control
		var dock_c := ui.find_child("BottomDock", true, false) as Control
		var wchip_c := ui.find_child("WaveChipPanel", true, false) as Control
		var syn_c := ui.find_child("SynergyPanel", true, false) as Control
		var ticker_c := ui.find_child("CombatLogTicker", true, false) as Control
		var chrome_area := 0.0
		var chrome_panels: Array[Control] = [top_bar_c, dock_c, wchip_c, syn_c, ticker_c]
		for pc in chrome_panels:
			if pc != null and pc.is_visible_in_tree():
				var pr_a: Rect2 = pc.get_global_rect()
				chrome_area += pr_a.size.x * pr_a.size.y
		var vp_area := float(sz.x) * float(sz.y)
		var open_ratio := 1.0 - (chrome_area / maxf(1.0, vp_area))
		var b_top: Vector2 = ui.world_to_screen(ui.board_diorama.grid_to_iso(0.0, 0.0, 0.0))
		var b_right: Vector2 = ui.world_to_screen(ui.board_diorama.grid_to_iso(6.0, 0.0, 0.0))
		var b_bot: Vector2 = ui.world_to_screen(ui.board_diorama.grid_to_iso(6.0, 6.0, 0.0))
		var b_left: Vector2 = ui.world_to_screen(ui.board_diorama.grid_to_iso(0.0, 6.0, 0.0))
		var b_w := b_right.x - b_left.x
		var b_h := b_bot.y - b_top.y
		var diamond_pct := (0.5 * b_w * b_h / maxf(1.0, vp_area)) * 100.0
		var adj_c0: Vector2 = ui.world_to_screen(ui.board_diorama.grid_to_iso(1.5, 2.5, 0.0))
		var adj_c1: Vector2 = ui.world_to_screen(ui.board_diorama.grid_to_iso(2.5, 2.5, 0.0))
		var adj_spacing := adj_c0.distance_to(adj_c1)
		if open_ratio < 0.65:
			failed += 1
			push_error("[FAIL] %s Unobstructed playfield ratio %.3f < 0.65!" % [str(sz), open_ratio])
		else:
			print("  [PASS] %s Open playfield: %.1f%% | 6x6 board diamond: %.0fx%.0f (%.1f%% diamond, %.1f%% bbox) | adj_spacing=%.1fpx | subvp=%s" % [str(sz), open_ratio * 100.0, b_w, b_h, diamond_pct, diamond_pct * 2.0, adj_spacing, str(ui._world_viewport.size)])
		if sz == Vector2i(1280, 720):
			if b_w < 880.0 or adj_spacing < 80.0:
				failed += 1
				push_error("[FAIL] Panoramic Board & Legend Spacing Check failed at (1280, 720): b_w=%.1fpx (need >=880), adj_spacing=%.1fpx (need >=80)" % [b_w, adj_spacing])
			else:
				print("  [PASS] (1280, 720) Panoramic Board & Legend Spacing OK: b_w=%.1fpx >= 880, adj_spacing=%.1fpx >= 80" % [b_w, adj_spacing])
		var padded_diamond := _make_padded_board_diamond_poly(ui, 20.0)

		# Picking roundtrip invariance under expanded 4x framing
		var pick_pts: Array[Vector2] = [
			ui.board_diorama.cell_center_iso(Board6x6.to_idx(0, 0), true),
			ui.board_diorama.cell_center_iso(Board6x6.to_idx(3, 4), true),
			ui.board_diorama.cell_center_iso(Board6x6.to_idx(5, 5), true),
			ui.board_diorama.get_rail_handle_pos(4, -1),
			ui.board_diorama.get_rail_handle_pos(0, 1),
			ui.board_diorama.get_pivot_handle_pos(2, 2),
		]
		var pick_ok := true
		for wpt in pick_pts:
			var sp_pt: Vector2 = ui.world_to_screen(wpt)
			var back_pt: Vector2 = ui.screen_to_world(sp_pt)
			if back_pt.distance_to(wpt) > 0.01:
				pick_ok = false
				failed += 1
				push_error("[FAIL] Picking roundtrip drift at %s: %s -> %s -> %s" % [str(sz), str(wpt), str(sp_pt), str(back_pt)])
		var rail_hit: Dictionary = ui.board_diorama.screen_to_hit(ui.screen_to_world(ui.world_to_screen(ui.board_diorama.get_rail_handle_pos(4, -1))))
		if String(rail_hit.get("type", "")) != "RAIL" or int(rail_hit.get("row", -1)) != 4 or int(rail_hit.get("dir", 0)) != -1:
			pick_ok = false
			failed += 1
			push_error("[FAIL] Rail handle (4,-1) screen->world pick mismatch at %s: %s" % [str(sz), str(rail_hit)])
		if pick_ok:
			print("  [PASS] %s 4x Gameplay Picking Roundtrip (cells + rails + pivot) OK!" % str(sz))

		# Verify all 6 Luxury Spell/Rune cards (C05..C10) bind G-Buffers, sculpted frames, NO popout, finish_tier==1
		if sz == SIZES[0]:
			var spells_ok := 0
			for sid in SPELL_IDS:
				if not ui.sim.card_defs.has(sid):
					failed += 1
					push_error("[FAIL] Missing card_def for spell %s!" % sid)
					continue
				var scw := CardWidget.new()
				scw.size = Vector2(CardWidget.CARD_W, CardWidget.CARD_H)
				vp.add_child(scw)
				scw.setup(5000 + spells_ok, ui.sim.card_defs[sid], { "id": sid, "finish_tier": 0 }, {})
				await process_frame
				var ok_gb: bool = scw._using_holo_gbuffer
				var ok_fr: bool = scw._frame_view != null and scw._frame_view.texture != null and scw._frame_view.visible
				var ok_no_pop: bool = scw._popout_view != null and not scw._popout_view.visible
				var ok_fin: bool = scw.finish_tier == 1
				if not (ok_gb and ok_fr and ok_no_pop and ok_fin):
					failed += 1
					push_error("[FAIL] Spell %s luxury pipeline bad: gb=%s frame=%s no_popout=%s fin=%d" % [sid, str(ok_gb), str(ok_fr), str(ok_no_pop), scw.finish_tier])
				else:
					spells_ok += 1
				scw.queue_free()
			await process_frame
			if spells_ok == SPELL_IDS.size():
				print("  [PASS] All %d/%d Luxury Spell/Rune cards (C05..C10) G-Buffer + Frame (no popout, SAR Etch=1) OK!" % [spells_ok, SPELL_IDS.size()])

			# Verify JuiceController.spawn_big_callout() staggers simultaneous center banners vertically!
			ui.juice.reset_all()
			ui.juice.spawn_big_callout(Vector2(640.0, 150.0), "BOSS WARNING!", Color.RED, 1.2, 20.0, 1.5)
			ui.juice.spawn_big_callout(Vector2(640.0, 150.0), "BOSS SHATTERED!", Color.YELLOW, 1.4, 30.0, 1.5)
			ui.juice.spawn_big_callout(Vector2(640.0, 150.0), "OVERCLOCK x3.5!", Color.ORANGE, 1.4, 30.0, 1.5)
			var ys: Array[float] = []
			for p in ui.juice._popups:
				ys.append(float(Vector2(p["pos"]).y))
			ys.sort()
			if ys.size() != 3 or absf(ys[1] - ys[0]) < 34.0 or absf(ys[2] - ys[1]) < 34.0:
				failed += 1
				push_error("[FAIL] Big callout stagger overlap detected: ys=%s" % str(ys))
			else:
				print("  [PASS] Big callout vertical stagger OK: ys=%s" % str(ys))
			ui.juice.reset_all()

		# Audit Live HUD + MulliganButton + NextWavePreviewLabel + LegendActionPill in BOTH VI and EN!
		for lang in LOCALES:
			if loc_node != null:
				loc_node.set_language(lang)
				await process_frame
				await process_frame

			var clipped := 0
			for node in ui.find_children("*", "Control", true, false):
				var c := node as Control
				if not c.is_visible_in_tree():
					continue
				if c.get_parent() is ScrollContainer or c is CardWidget or c.get_parent() is CardWidget:
					continue
				var r := c.get_global_rect()
				if r.size.x <= 0.0 or r.size.y <= 0.0:
					continue
				if not screen.encloses(r):
					clipped += 1
					failed += 1
					push_error("[FAIL] %s clipped off-screen at %s (%s): %s" % [ui.get_path_to(c), str(sz), lang, str(r)])

			# 2a. MulliganButton + UndoButton check
			var mull_btn := ui.find_child("MulliganButton", true, false) as Button
			var undo_btn := ui.find_child("UndoButton", true, false) as Button
			if mull_btn == null or not mull_btn.is_visible_in_tree():
				failed += 1
				push_error("[FAIL] MulliganButton missing or hidden during WAVE_PREP at %s (%s)!" % [str(sz), lang])
			else:
				var merr := _check_button_text_fits(mull_btn, "MulliganButton[%s/%s]" % [str(sz), lang])
				if merr != "":
					failed += 1
					push_error("[FAIL] " + merr)
			if undo_btn != null and undo_btn.is_visible_in_tree():
				var uerr := _check_button_text_fits(undo_btn, "UndoButton[%s/%s]" % [str(sz), lang])
				if uerr != "":
					failed += 1
					push_error("[FAIL] " + uerr)

			# 2b. WaveChip + Expandable WaveRosterPopover & NextWavePreviewLabel check!
			var wave_pop := ui.find_child("WaveRosterPopover", true, false) as PanelContainer
			var wave_chip_btn := ui.find_child("WaveChipButton", true, false) as Button
			if wave_pop == null or wave_chip_btn == null:
				failed += 1
				push_error("[FAIL] WaveRosterPopover or WaveChipButton missing at %s (%s)!" % [str(sz), lang])
			elif wave_pop.visible:
				failed += 1
				push_error("[FAIL] WaveRosterPopover must be collapsed by default at %s (%s)!" % [str(sz), lang])
			else:
				wave_chip_btn.pressed.emit()
				await process_frame
				var wp_rect := wave_pop.get_global_rect()
				if not wave_pop.is_visible_in_tree() or not screen.encloses(wp_rect):
					failed += 1
					push_error("[FAIL] Expanded WaveRosterPopover hidden or clipped at %s (%s): %s" % [str(sz), lang, str(wp_rect)])
				if wave_pop.mouse_filter != Control.MOUSE_FILTER_STOP:
					failed += 1
					push_error("[FAIL] Pinned WaveRosterPopover must use MOUSE_FILTER_STOP to block click-through at %s (%s)!" % [str(sz), lang])
				var nw_lbl := ui.find_child("NextWavePreviewLabel", true, false) as Label
				if nw_lbl == null or not nw_lbl.is_visible_in_tree() or nw_lbl.text.strip_edges() == "":
					failed += 1
					push_error("[FAIL] NextWavePreviewLabel missing, hidden, or empty when expanded at %s (%s)!" % [str(sz), lang])
				elif not wp_rect.grow(2.0).encloses(nw_lbl.get_global_rect()):
					failed += 1
					push_error("[FAIL] NextWavePreviewLabel overflows WaveRosterPopover at %s (%s): lbl=%s panel=%s" % [str(sz), lang, str(nw_lbl.get_global_rect()), str(wp_rect)])
				wave_chip_btn.pressed.emit()
				await process_frame
				if wave_pop.visible:
					failed += 1
					push_error("[FAIL] WaveRosterPopover did not collapse on second click at %s (%s)!" % [str(sz), lang])

			# 2b-bis. Cleaner Upper-Left SynergyPanel + ? (H) FieldGuideButton + hidden InspectorPopover + collapsed CombatLogDrawer!
			var syn_panel := ui.find_child("SynergyPanel", true, false) as PanelContainer
			var fg_btn := ui.find_child("FieldGuideButton", true, false) as Button
			if syn_panel == null or not syn_panel.is_visible_in_tree():
				failed += 1
				push_error("[FAIL] SynergyPanel missing or hidden at %s (%s)!" % [str(sz), lang])
			elif not screen.encloses(syn_panel.get_global_rect()) or syn_panel.size.x > 198.0:
				failed += 1
				push_error("[FAIL] SynergyPanel clipped or too wide (>198px) at %s (%s): %s" % [str(sz), lang, str(syn_panel.get_global_rect())])
			elif _rect_intersects_poly(syn_panel.get_global_rect(), padded_diamond):
				failed += 1
				push_error("[FAIL] SynergyPanel intersects padded board diamond at %s (%s): %s" % [str(sz), lang, str(syn_panel.get_global_rect())])
			if fg_btn == null or not fg_btn.is_visible_in_tree():
				failed += 1
				push_error("[FAIL] FieldGuideButton missing or hidden at %s (%s)!" % [str(sz), lang])
			else:
				var ferr := _check_button_text_fits(fg_btn, "FieldGuideButton[%s/%s]" % [str(sz), lang])
				if ferr != "":
					failed += 1
					push_error("[FAIL] " + ferr)

			var insp_pop := ui.find_child("InspectorPopover", true, false) as PanelContainer
			if insp_pop == null:
				failed += 1
				push_error("[FAIL] InspectorPopover missing at %s (%s)!" % [str(sz), lang])
			elif insp_pop.visible:
				failed += 1
				push_error("[FAIL] InspectorPopover must be HIDDEN when idle at %s (%s)!" % [str(sz), lang])
			else:
				# Hover a card -> InspectorPopover visible & <= 254px wide; unhover -> hidden again!
				if not ui._card_widgets.is_empty():
					var h_uid: int = int(ui._card_widgets[0].card_uid)
					ui._on_card_hovered(h_uid, true)
					await process_frame
					if not insp_pop.is_visible_in_tree() or insp_pop.size.x > 256.0 or not screen.encloses(insp_pop.get_global_rect()):
						failed += 1
						push_error("[FAIL] InspectorPopover bad on card hover at %s (%s): vis=%s rect=%s" % [str(sz), lang, str(insp_pop.visible), str(insp_pop.get_global_rect())])
					ui._on_card_hovered(h_uid, false)
					await process_frame
					if insp_pop.visible:
						failed += 1
						push_error("[FAIL] InspectorPopover stayed visible after card unhover at %s (%s)!" % [str(sz), lang])

				# Board hover -> move onto HUD chrome clears board hover & hides board-triggered InspectorPopover!
				var slab_screen: Vector2 = ui.world_to_screen(ui.board_diorama.cell_center_iso(Board6x6.to_idx(2, 4), true))
				ui._handle_board_hover(slab_screen)
				await process_frame
				var had_insp_before: bool = insp_pop.visible
				ui._handle_board_hover(Vector2(float(sz.x) * 0.5, 18.0))
				await process_frame
				if not had_insp_before or insp_pop.visible or ui.board_diorama.hover_cell != -1 or ui.board_diorama.hover_rail_row != -1 or ui.board_diorama.hover_rail_dir != 0 or ui.board_diorama.hover_pivot != Vector2i(-1, -1):
					failed += 1
					push_error("[FAIL] Moving over HUD chrome left stale board hover or InspectorPopover at %s (%s): before=%s after=%s cell=%d rail=%d" % [str(sz), lang, str(had_insp_before), str(insp_pop.visible), ui.board_diorama.hover_cell, ui.board_diorama.hover_rail_row])

			var log_exp := ui.find_child("CombatLogExpanded", true, false) as PanelContainer
			var log_tk := ui.find_child("CombatLogTicker", true, false) as PanelContainer
			var log_btn := ui.find_child("CombatLogToggleBtn", true, false) as Button
			if log_exp == null or log_tk == null or log_btn == null:
				failed += 1
				push_error("[FAIL] CombatLogDrawer controls missing at %s (%s)!" % [str(sz), lang])
			elif log_exp.visible or log_tk.size.x > 242.0 or log_tk.size.y > 32.0:
				failed += 1
				push_error("[FAIL] CombatLogTicker default size/state bad at %s (%s): exp=%s tk=%s" % [str(sz), lang, str(log_exp.visible), str(log_tk.size)])
			else:
				log_btn.pressed.emit()
				await process_frame
				if not log_exp.is_visible_in_tree() or log_exp.size.x > 260.0 or log_exp.size.y > 126.0 or not screen.encloses(log_exp.get_global_rect()):
					failed += 1
					push_error("[FAIL] CombatLogExpanded bad bounds (>126px tall or clipped) at %s (%s): %s" % [str(sz), lang, str(log_exp.get_global_rect())])
				# Simultaneous Sealed Legend Card Inspector + 5 wrapped log lines non-overlap check!
				if insp_pop != null and not ui.sim.deck.hand.is_empty():
					var orig_log_lines: Array[Dictionary] = ui._combat_log_lines.duplicate(true)
					var orig_seal: String = String(ui.sim.deck.hand[0].get("seal_id", ""))
					var orig_fin: int = int(ui.sim.deck.hand[0].get("finish_tier", 0))
					ui.sim.deck.hand[0]["seal_id"] = "BULWARK"
					ui.sim.deck.hand[0]["finish_tier"] = 4
					for li in range(5):
						ui._push_log("[color=#FF9E2C]Long combat log line %d: Overclock ×3.5 chained with Vanguard drag![/color]" % (li + 1))
					ui._inspect_card(int(ui.sim.deck.hand[0]["uid"]))
					await process_frame
					await process_frame
					var ir: Rect2 = insp_pop.get_global_rect()
					var lr: Rect2 = log_exp.get_global_rect()
					if ir.intersects(lr) or lr.size.y > 126.0 or not screen.encloses(ir):
						failed += 1
						push_error("[FAIL] Sealed InspectorPopover overlaps CombatLogExpanded or overflows at %s (%s): insp=%s log=%s" % [str(sz), lang, str(ir), str(lr)])
					ui._hide_inspector_popover()
					ui.sim.deck.hand[0]["seal_id"] = orig_seal
					ui.sim.deck.hand[0]["finish_tier"] = orig_fin
					ui._combat_log_lines = orig_log_lines
					ui._refresh_log_displays()
				log_btn.pressed.emit()
				await process_frame
				if log_exp.visible:
					failed += 1
					push_error("[FAIL] CombatLogExpanded failed to collapse at %s (%s)!" % [str(sz), lang])

			# 8-Relic Wrap Check: all R01..R08 equipped must stay <= 196px wide inside SynergyPanel!
			var orig_relics: Array = ui.sim.relics.duplicate()
			ui.sim.relics.clear()
			for r_idx in range(1, 9):
				ui.sim.relics.append("R0%d" % r_idx)
			ui._hud_synergy_sig = ""
			ui._refresh_synergy_panel()
			await process_frame
			await process_frame
			var relic_grid := ui.find_child("RelicIconsRow", true, false) as GridContainer
			if relic_grid == null or relic_grid.columns != 5 or relic_grid.get_child_count() != 8:
				failed += 1
				push_error("[FAIL] RelicIconsRow GridContainer bad with 8 relics at %s (%s)!" % [str(sz), lang])
			elif syn_panel != null and (syn_panel.size.x > 196.0 or not screen.encloses(syn_panel.get_global_rect())):
				failed += 1
				push_error("[FAIL] SynergyPanel overflowed 196px cap with 8 relics at %s (%s): %s" % [str(sz), lang, str(syn_panel.get_global_rect())])
			ui.sim.relics.clear()
			for rv in orig_relics:
				ui.sim.relics.append(rv)
			ui._hud_synergy_sig = ""
			ui._refresh_synergy_panel()
			await process_frame

			# Pass C: CameraControlPill visibility, unclipped, non-overlap & live pitch cycling (30° -> 34° -> 26° -> 30°)
			var cam_pill := ui.find_child("CameraControlPill", true, false) as PanelContainer
			var cam_out_btn := ui.find_child("CamZoomOutBtn", true, false) as Button
			var cam_rst_btn := ui.find_child("CamZoomResetBtn", true, false) as Button
			var cam_in_btn := ui.find_child("CamZoomInBtn", true, false) as Button
			var cam_pitch_btn := ui.find_child("CamPitchBtn", true, false) as Button
			if cam_pill == null or cam_out_btn == null or cam_rst_btn == null or cam_in_btn == null or cam_pitch_btn == null:
				failed += 1
				push_error("[FAIL] CameraControlPill buttons missing at %s (%s)!" % [str(sz), lang])
			elif not cam_pill.is_visible_in_tree() or not screen.encloses(cam_pill.get_global_rect()):
				failed += 1
				push_error("[FAIL] CameraControlPill hidden or clipped at %s (%s): %s" % [str(sz), lang, str(cam_pill.get_global_rect())])
			else:
				var cpr := cam_pill.get_global_rect()
				var dock_chk := ui.find_child("BottomDock", true, false) as Control
				if dock_chk != null and cpr.intersects(dock_chk.get_global_rect()):
					failed += 1
					push_error("[FAIL] CameraControlPill overlaps BottomDock at %s (%s): %s vs %s" % [str(sz), lang, str(cpr), str(dock_chk.get_global_rect())])
				if log_tk != null and cpr.intersects(log_tk.get_global_rect()):
					failed += 1
					push_error("[FAIL] CameraControlPill overlaps CombatLogTicker at %s (%s): %s vs %s" % [str(sz), lang, str(cpr), str(log_tk.get_global_rect())])
				if _rect_intersects_poly(cpr, padded_diamond):
					failed += 1
					push_error("[FAIL] CameraControlPill intersects padded board diamond at %s (%s): %s" % [str(sz), lang, str(cpr)])
				var orig_pitch_m: int = int(ui.board_diorama.camera_pitch_mode)
				ui.board_diorama.camera_pitch_mode = 1
				ui.board_diorama.snap_camera_pitch()
				ui._sync_camera_controls_ui()
				var p0 := cam_pitch_btn.text
				cam_pitch_btn.pressed.emit()
				await process_frame
				var p1 := cam_pitch_btn.text
				cam_pitch_btn.pressed.emit()
				await process_frame
				var p2 := cam_pitch_btn.text
				cam_pitch_btn.pressed.emit()
				await process_frame
				var p3 := cam_pitch_btn.text
				if p0 != "30°" or p1 != "34°" or p2 != "26°" or p3 != "30°":
					failed += 1
					push_error("[FAIL] CamPitchBtn cycle mismatch at %s (%s): %s -> %s -> %s -> %s" % [str(sz), lang, p0, p1, p2, p3])
				ui.board_diorama.camera_pitch_mode = orig_pitch_m
				ui.board_diorama.snap_camera_pitch()
				ui._sync_camera_controls_ui()

			# Pass C: Balatro-style HandCardTray sits cleanly inside BottomDock without overlapping Energy or StartWave panels!
			var hand_tray := ui.find_child("HandCardTray", true, false) as Control
			var hand_slot := ui.find_child("HandShelfSlot", true, false) as Control
			var start_wave_b := ui.find_child("StartWaveButton", true, false) as Control
			if hand_tray == null or hand_slot == null or not hand_tray.is_visible_in_tree():
				failed += 1
				push_error("[FAIL] HandCardTray missing or hidden at %s (%s)!" % [str(sz), lang])
			else:
				var htr := hand_tray.get_global_rect()
				if start_wave_b != null and htr.intersects(start_wave_b.get_global_rect()):
					failed += 1
					push_error("[FAIL] HandCardTray overlaps StartWaveButton at %s (%s): %s vs %s" % [str(sz), lang, str(htr), str(start_wave_b.get_global_rect())])
				if hand_tray.get_index() >= ui._hand_layer.get_index():
					failed += 1
					push_error("[FAIL] HandCardTray must render behind CardHandLayer at %s (%s)!" % [str(sz), lang])

			# Pass C: Triad Ready Badge (★ 3/3 / 4/3) unclipped inside SynergyPanel with clearance before ? (H)!
			var triad_badge := ui.find_child("TriadReadyBadge", true, false) as PanelContainer
			var triad_star := ui.find_child("TriadReadyStar", true, false) as Control
			var triad_lbl := ui.find_child("TriadStatusLabel", true, false) as Label
			var guide_b := ui.find_child("FieldGuideButton", true, false) as Control
			var orig_towers_c: Dictionary = ui.sim.towers.duplicate(true)
			ui.sim.towers[9901] = { "id": 9901, "def_id": "L01", "name": "KAZURA", "tag": "PYRO", "deploy_slot": "PATH", "color": "#FF5A1F", "level": 1, "cell_idx": Board6x6.to_idx(1, 4), "hp": 300.0, "max_hp": 300.0, "block_cap": 2, "blocked_enemy_ids": [], "cooldown": 99.0, "overclock_timer": 0.0, "overclock_mult": 1.0, "total_dmg": 0.0, "range": 1.35, "targeting_mode": "FIRST" }
			ui.sim.towers[9902] = { "id": 9902, "def_id": "L03", "name": "QINGLING", "tag": "CORRODE", "deploy_slot": "HIGH", "color": "#7AE582", "level": 1, "cell_idx": Board6x6.to_idx(3, 4), "hp": 120.0, "max_hp": 120.0, "block_cap": 0, "blocked_enemy_ids": [], "cooldown": 99.0, "overclock_timer": 0.0, "overclock_mult": 1.0, "total_dmg": 0.0, "range": 2.85, "targeting_mode": "FIRST" }
			ui._hud_synergy_sig = ""
			ui._refresh_synergy_panel()
			await process_frame
			await process_frame
			if triad_badge == null or triad_star == null or triad_lbl == null or guide_b == null:
				failed += 1
				push_error("[FAIL] Triad ready badge nodes missing at %s (%s)!" % [str(sz), lang])
			elif not triad_star.visible or not triad_lbl.text.ends_with("/3"):
				failed += 1
				push_error("[FAIL] Triad ready badge did not activate (star=%s text='%s') at %s (%s)!" % [str(triad_star.visible), triad_lbl.text, str(sz), lang])
			elif syn_panel != null and (not syn_panel.get_global_rect().encloses(triad_badge.get_global_rect()) or triad_badge.get_global_rect().end.x > guide_b.get_global_rect().position.x - 4.0):
				failed += 1
				push_error("[FAIL] TriadReadyBadge clipped or crowding FieldGuideButton at %s (%s): badge=%s guide=%s" % [str(sz), lang, str(triad_badge.get_global_rect()), str(guide_b.get_global_rect())])
			ui.sim.towers = orig_towers_c
			ui._hud_synergy_sig = ""
			ui._refresh_synergy_panel()
			await process_frame

			# Pass 3: Zero-Clip Legend & Boss Bark Toast across ALL L01..L06 + boss_anchor_brute, plus Inspector & Cut-In suppression!
			var bark_toast := ui.find_child("LegendBarkToast", true, false) as PanelContainer
			var top_bar_b := ui.find_child("TopBar", true, false) as Control
			var boss_was_vis: bool = ui._boss_bar_panel.visible
			ui._boss_bar_panel.visible = true
			var barks_all: Dictionary = ui._get_barks_dict()
			var bark_ok := true
			var f_bark_reg := ShiftwardTheme.get_font_regular()
			for b_id_v in barks_all.keys():
				var b_id := String(b_id_v)
				var b_entry: Dictionary = barks_all[b_id]
				for b_ev_v in b_entry.keys():
					var b_ev := String(b_ev_v)
					if not (b_entry[b_ev] is Dictionary):
						continue
					ui.trigger_legend_bark(b_id, b_ev, true)
					ui._bark_age = 0.40
					ui._render_active_legend_bark()
					await process_frame
					if bark_toast == null or not bark_toast.is_visible_in_tree():
						bark_ok = false
						push_error("[FAIL] LegendBarkToast hidden for %s.%s at %s (%s)!" % [b_id, b_ev, str(sz), lang])
						continue
					var btr := bark_toast.get_global_rect()
					if not screen.encloses(btr) or btr.size.x > 292.0 or btr.size.y < 64.0 or btr.size.y > 124.0:
						bark_ok = false
						push_error("[FAIL] LegendBarkToast bounds bad for %s.%s at %s (%s): %s" % [b_id, b_ev, str(sz), lang, str(btr)])
					if top_bar_b != null and btr.intersects(top_bar_b.get_global_rect()):
						bark_ok = false
						push_error("[FAIL] LegendBarkToast overlaps TopBar for %s.%s at %s (%s): %s" % [b_id, b_ev, str(sz), lang, str(btr)])
					if ui._boss_bar_panel != null and btr.intersects(ui._boss_bar_panel.get_global_rect()):
						bark_ok = false
						push_error("[FAIL] LegendBarkToast overlaps Boss HP bar for %s.%s at %s (%s): %s vs %s" % [b_id, b_ev, str(sz), lang, str(btr), str(ui._boss_bar_panel.get_global_rect())])
					if _rect_intersects_poly(btr, padded_diamond):
						bark_ok = false
						push_error("[FAIL] LegendBarkToast intersects padded board diamond for %s.%s at %s (%s): %s" % [b_id, b_ev, str(sz), lang, str(btr)])
					var q_lbl: Label = ui._bark_quote_lbl
					if q_lbl != null and f_bark_reg != null:
						var q_rect: Rect2 = q_lbl.get_global_rect()
						var ml_req: float = f_bark_reg.get_multiline_string_size(q_lbl.text, HORIZONTAL_ALIGNMENT_LEFT, maxf(10.0, q_rect.size.x), 10, -1, TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND).y
						var bot_pad: float = btr.end.y - q_rect.end.y
						if q_rect.size.y + 1.0 < ml_req or bot_pad < 8.0:
							bark_ok = false
							push_error("[FAIL] LegendBarkToast clips %s.%s at %s (%s): q_h=%.1f req=%.1f bot_pad=%.1f text='%s'" % [b_id, b_ev, str(sz), lang, q_rect.size.y, ml_req, bot_pad, q_lbl.text])
			# Suppress during InspectorPopover
			ui.trigger_legend_bark("L01", "deploy", true)
			ui._bark_age = 0.40
			ui._render_active_legend_bark()
			ui._show_inspector_popover("Test Inspector", "CARD")
			await process_frame
			if bark_toast != null and bark_toast.visible:
				bark_ok = false
				push_error("[FAIL] LegendBarkToast stayed visible while InspectorPopover open at %s (%s)!" % [str(sz), lang])
			ui._hide_inspector_popover()
			# Suppress during OverclockCutInBanner + passes bark line
			ui.trigger_legend_bark("L01", "deploy", true)
			ui._bark_age = 0.40
			ui._render_active_legend_bark()
			ui.cutin_banner.manual_clock = true
			ui.sim.sim_events.append({ "type": "overclock_cutin", "legend_id": "L02", "tag": "VOLT", "finish_tier": 3, "multiplier": 3.5, "ult_id": "STORM_FENCE", "name": "MORRIGAN" })
			ui._consume_sim_events()
			await process_frame
			if (bark_toast != null and bark_toast.visible) or ui.cutin_banner._bark_line == "":
				bark_ok = false
				push_error("[FAIL] OverclockCutIn did not suppress bark toast or dropped signature bark at %s (%s): bark_vis=%s line='%s'" % [str(sz), lang, str(bark_toast.visible if bark_toast else false), ui.cutin_banner._bark_line])
			ui.cutin_banner.reset_cutin()
			ui.cutin_banner.manual_clock = false
			ui.clear_legend_bark()
			ui._boss_bar_panel.visible = boss_was_vis
			if not bark_ok:
				failed += 1
			else:
				print("  [PASS] Pass 3 Legend & Boss Bark zero-clip + Inspector/Cut-In suppression at %s (%s) OK!" % [str(sz), lang])
			await process_frame

			# Forbidden jargon scan on live HUD
			for hit in _scan_forbidden_strings(ui, "HUD[%s/%s]" % [str(sz), lang]):
				failed += 1
				push_error("[FAIL] " + hit)

			# Top Bar status pill zero-truncation check (hint_1, hint_2, status_prep)
			var st_lbl: Label = ui._lbl_status_pill
			if st_lbl != null and st_lbl.is_visible_in_tree():
				var st_font: Font = st_lbl.get_theme_font("font")
				if st_font == null:
					st_font = ShiftwardTheme.get_font_regular()
				var st_fsize := st_lbl.get_theme_font_size("font_size")
				for sk in ["hint_1", "hint_2", "status_prep"]:
					var st_txt := String(loc_node.t(sk)) if loc_node != null else st_lbl.text
					var st_w := st_font.get_string_size(st_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, st_fsize).x
					if st_w > st_lbl.size.x + 1.5:
						failed += 1
						push_error("[FAIL] TopBar status pill (%s) truncated at %s (%s): '%s' (txt=%.1f > avail=%.1f)" % [sk, str(sz), lang, st_txt, st_w, st_lbl.size.x])

			# 2c. LegendActionPill check on starter Garrison Legend (uid < 0)
			var garrison_tid := -1
			for tid_key in ui.sim.towers.keys():
				var t: Dictionary = ui.sim.towers[tid_key]
				if int(t.get("card_inst", {}).get("uid", -1)) < 0:
					garrison_tid = int(tid_key)
					break
			if garrison_tid == -1:
				failed += 1
				push_error("[FAIL] No starter Garrison Legend found at %s (%s)!" % [str(sz), lang])
			else:
				ui.select_tower_for_ui(garrison_tid)
				await process_frame
				var pill := ui.find_child("LegendActionPill", true, false) as PanelContainer
				var tgt_btn := ui.find_child("LegendTargetingBtn", true, false) as Button
				var rec_btn := ui.find_child("LegendRecallBtn", true, false) as Button
				var dock := ui.find_child("BottomDock", true, false) as Control
				if pill == null or not pill.is_visible_in_tree():
					failed += 1
					push_error("[FAIL] LegendActionPill not visible for Garrison Legend at %s (%s)!" % [str(sz), lang])
				else:
					var pr := pill.get_global_rect()
					if not screen.encloses(pr):
						failed += 1
						push_error("[FAIL] LegendActionPill clipped at %s (%s): %s" % [str(sz), lang, str(pr)])
					if dock != null and pr.intersects(dock.get_global_rect()):
						failed += 1
						push_error("[FAIL] LegendActionPill overlaps BottomDock at %s (%s): pill=%s dock=%s" % [str(sz), lang, str(pr), str(dock.get_global_rect())])
					if _rect_intersects_poly(pr, padded_diamond):
						failed += 1
						push_error("[FAIL] LegendActionPill intersects padded board diamond at %s (%s): pill=%s" % [str(sz), lang, str(pr)])
					var terr := _check_button_text_fits(tgt_btn, "LegendTargetingBtn[%s/%s]" % [str(sz), lang])
					if terr != "":
						failed += 1
						push_error("[FAIL] " + terr)
					if tgt_btn != null:
						var saw_strongest := false
						for _step in range(4):
							tgt_btn.pressed.emit()
							await process_frame
							var cur_mode := String(ui.sim.towers[garrison_tid].get("targeting_mode", ""))
							if cur_mode == "STRONGEST":
								saw_strongest = true
								var serr := _check_button_text_fits(tgt_btn, "LegendTargetingBtn(STRONGEST)[%s/%s]" % [str(sz), lang])
								if serr != "":
									failed += 1
									push_error("[FAIL] " + serr)
						if not saw_strongest:
							failed += 1
							push_error("[FAIL] LegendTargetingBtn failed to cycle through STRONGEST at %s (%s)!" % [str(sz), lang])
					var rerr := _check_button_text_fits(rec_btn, "LegendRecallBtn(Garrison)[%s/%s]" % [str(sz), lang])
					if rerr != "":
						failed += 1
						push_error("[FAIL] " + rerr)
					if rec_btn == null or not rec_btn.disabled or rec_btn.tooltip_text.strip_edges() == "":
						failed += 1
						push_error("[FAIL] Garrison Recall button should be disabled with tooltip at %s (%s)!" % [str(sz), lang])
				ui.select_tower_for_ui(-1)
				await process_frame

			if clipped == 0:
				print("  [PASS] %s Live HUD + Mulligan + NextWave + Garrison Pill (%s): 0 clipped!" % [str(sz), lang])

		# 2d. Deploy a player Legend (uid >= 0), verify LegendActionPill targeting cycle & recall auto-hide!
		var player_uid := -1
		for c in ui.sim.deck.hand:
			if String(c["id"]) == "L03" or String(c["id"]) == "L06":
				player_uid = int(c["uid"])
				break
		if player_uid != -1:
			var dep_res: Dictionary = ui.sim.play_card_build_or_cast(player_uid, Board6x6.to_idx(3, 4))
			if bool(dep_res.get("ok", false)):
				var dep_tid: int = int(ui.sim.board.tower_ids[Board6x6.to_idx(3, 4)])
				ui.select_tower_for_ui(dep_tid)
				await process_frame
				var pill_p := ui.find_child("LegendActionPill", true, false) as PanelContainer
				var tgt_p := ui.find_child("LegendTargetingBtn", true, false) as Button
				var rec_p := ui.find_child("LegendRecallBtn", true, false) as Button
				if pill_p == null or not pill_p.is_visible_in_tree() or rec_p == null or rec_p.disabled:
					failed += 1
					push_error("[FAIL] Player-deployed LegendActionPill missing or Recall disabled at %s!" % str(sz))
				else:
					var rerr_p := _check_button_text_fits(rec_p, "LegendRecallBtn(Player)[%s]" % str(sz))
					if rerr_p != "":
						failed += 1
						push_error("[FAIL] " + rerr_p)
					var prev_mode: String = String(ui.sim.towers[dep_tid].get("targeting_mode", "FIRST"))
					tgt_p.pressed.emit()
					await process_frame
					var new_mode: String = String(ui.sim.towers[dep_tid].get("targeting_mode", "FIRST"))
					if new_mode == prev_mode:
						failed += 1
						push_error("[FAIL] LegendTargetingBtn did not cycle targeting mode at %s!" % str(sz))
					rec_p.pressed.emit()
					await process_frame
					if pill_p.visible or ui.board_diorama.selected_tower_id != -1:
						failed += 1
						push_error("[FAIL] Recalling Legend did not clear selection & hide LegendActionPill at %s!" % str(sz))
					else:
						print("  [PASS] %s Player Legend Action Pill (Target + Recall) OK!" % str(sz))
			else:
				failed += 1
				push_error("[FAIL] Could not deploy player Legend for LegendActionPill test at %s: %s" % [str(sz), str(dep_res)])

		# 3. Collection Binder, 360° Collector Inspector & Victory Screen forbidden-string checks!
		if ui.has_method("_open_binder_from_hud"):
			ui._open_binder_from_hud()
			await process_frame
			var b_foc := vp.gui_get_focus_owner()
			if b_foc == null:
				failed += 1
				push_error("[FAIL] Collection Binder has NO focused control at %s!" % str(sz))
			else:
				print("  [PASS] %s Collection Binder focused & bounded!" % str(sz))
			for hit in _scan_forbidden_strings(ui.overlays, "Binder[%s]" % str(sz)):
				failed += 1
				push_error("[FAIL] " + hit)

			# Verify Binder tabs (Legends | Milestones & Records) switch cleanly and all 10 Milestone cards fit bounded in VI & EN!
			for lang_b in LOCALES:
				if loc_node != null:
					loc_node.set_language(lang_b)
					await process_frame
				var tab_ms := ui.overlays.find_child("BinderTabMilestonesBtn", true, false) as Button
				var tab_lg := ui.overlays.find_child("BinderTabLegendsBtn", true, false) as Button
				if tab_ms == null or tab_lg == null:
					failed += 1
					push_error("[FAIL] Binder tab buttons missing at %s (%s)!" % [str(sz), lang_b])
				else:
					tab_ms.pressed.emit()
					await process_frame
					var ms_grid := ui.overlays.find_child("MilestonesGrid", true, false) as GridContainer
					var c_lbl := ui.overlays.find_child("CareerSummaryLabel", true, false) as Label
					if ms_grid == null or c_lbl == null or c_lbl.text.strip_edges() == "":
						failed += 1
						push_error("[FAIL] Binder Milestones tab missing grid or career label at %s (%s)!" % [str(sz), lang_b])
					else:
						var b_panel := ms_grid.get_parent().get_parent() as PanelContainer
						var bp_rect := b_panel.get_global_rect() if b_panel != null else screen
						if not screen.encloses(bp_rect):
							failed += 1
							push_error("[FAIL] Binder Milestones modal clipped off-screen at %s (%s): %s" % [str(sz), lang_b, str(bp_rect)])
						var ms_count := 0
						for mid in BinderStore.MILESTONE_IDS:
							var mc := ui.overlays.find_child("MilestoneCard_" + mid, true, false) as PanelContainer
							if mc == null or not mc.is_visible_in_tree():
								failed += 1
								push_error("[FAIL] Missing MilestoneCard_%s at %s (%s)!" % [mid, str(sz), lang_b])
							elif not bp_rect.grow(2.0).encloses(mc.get_global_rect()):
								failed += 1
								push_error("[FAIL] MilestoneCard_%s overflows Binder modal at %s (%s): %s vs %s" % [mid, str(sz), lang_b, str(mc.get_global_rect()), str(bp_rect)])
							else:
								ms_count += 1
						if ms_count == 10 and lang_b == "EN":
							print("  [PASS] %s Binder Milestones Tab (10/10 bounded, VI/EN) OK!" % str(sz))
					var tab_lg2 := ui.overlays.find_child("BinderTabLegendsBtn", true, false) as Button
					if tab_lg2 != null:
						tab_lg2.pressed.emit()
						await process_frame
			if loc_node != null:
				loc_node.set_language("VI")
				await process_frame

			# Open 360° Collector Inspector on L06 VESPERA!
			for lang_i in LOCALES:
				if loc_node != null:
					loc_node.set_language(lang_i)
				ui.overlays.show_collector_inspector("L06", ui.binder, ui.sim.legend_defs, ui.sim.card_defs)
				await process_frame
				var i_foc := vp.gui_get_focus_owner()
				if i_foc == null:
					failed += 1
					push_error("[FAIL] 360° Collector Inspector has NO focused control at %s (%s)!" % [str(sz), lang_i])
				elif lang_i == "VI":
					print("  [PASS] %s 360° Collector Inspector focused!" % str(sz))
				for ft_i in range(5):
					if ui.overlays.find_child("FinishTierBtn%d" % ft_i, true, false) == null:
						failed += 1
						push_error("[FAIL] Missing FinishTierBtn%d in Inspector at %s (%s)!" % [ft_i, str(sz), lang_i])
				var mode_btn := ui.overlays.find_child("InspectorModeBtn", true, false) as Button
				var flip_btn := ui.overlays.find_child("InspectorFlipBtn", true, false) as Button
				if mode_btn == null or flip_btn == null:
					failed += 1
					push_error("[FAIL] InspectorModeBtn or InspectorFlipBtn missing at %s (%s)!" % [str(sz), lang_i])
				else:
					var ferr_i := _check_button_text_fits(flip_btn, "InspectorFlipBtn[%s/%s]" % [str(sz), lang_i])
					if ferr_i != "":
						failed += 1
						push_error("[FAIL] " + ferr_i)
					# Cycle to mode 1 (2D|3D COMPARE / SO SÁNH 2D|3D — longest label!) and check fit
					mode_btn.pressed.emit()
					await process_frame
					var merr_i := _check_button_text_fits(mode_btn, "InspectorModeBtn(2D3D)[%s/%s]" % [str(sz), lang_i])
					if merr_i != "":
						failed += 1
						push_error("[FAIL] " + merr_i)
				for hit in _scan_forbidden_strings(ui.overlays, "Inspector[%s/%s]" % [str(sz), lang_i]):
					failed += 1
					push_error("[FAIL] " + hit)
			if loc_node != null:
				loc_node.set_language("VI")
				await process_frame

			# Verify Victory End Screen has ZERO dev telemetry jargon & ContinueEndlessButton fits cleanly across all 3 viewports!
			ui.sim.telemetry["victory"] = true
			ui.sim.telemetry["wave_reached"] = 5
			ui.sim.telemetry["core_hp_end"] = 12
			ui.sim._build_victory_mvp_candidates()
			for lang_v in LOCALES:
				if loc_node != null:
					loc_node.set_language(lang_v)
				ui.overlays.show_end_screen(true, ui.sim.telemetry, ui.sim.victory_mvp_candidates, false)
				await process_frame
				for hit in _scan_forbidden_strings(ui.overlays, "Victory[%s/%s]" % [str(sz), lang_v]):
					failed += 1
					push_error("[FAIL] " + hit)
				var end_btn := ui.overlays.find_child("ContinueEndlessButton", true, false) as Button
				if end_btn == null or not end_btn.is_visible_in_tree():
					failed += 1
					push_error("[FAIL] ContinueEndlessButton missing on Victory screen at %s (%s)!" % [str(sz), lang_v])
				else:
					var eerr := _check_button_text_fits(end_btn, "ContinueEndlessButton[%s/%s]" % [str(sz), lang_v])
					if eerr != "":
						failed += 1
						push_error("[FAIL] " + eerr)
					if not screen.encloses(end_btn.get_global_rect()):
						failed += 1
						push_error("[FAIL] ContinueEndlessButton clipped at %s (%s): %s" % [str(sz), lang_v, str(end_btn.get_global_rect())])
					var end_modal := end_btn.get_parent().get_parent().get_parent() as PanelContainer
					if end_modal != null and not end_modal.get_global_rect().grow(2.0).encloses(end_btn.get_global_rect()):
						failed += 1
						push_error("[FAIL] ContinueEndlessButton overflows Victory modal at %s (%s)!" % [str(sz), lang_v])
			if loc_node != null:
				loc_node.set_language("VI")
				await process_frame
			# Verify Victory -> Binder -> Close Binder returns cleanly to ScreenId.END (NOT TITLE!)
			var v_binder_btn := ui.overlays.find_child("VictoryOpenBinderBtn", true, false) as Button
			if v_binder_btn == null:
				failed += 1
				push_error("[FAIL] VictoryOpenBinderBtn missing on Victory screen at %s!" % str(sz))
			else:
				v_binder_btn.pressed.emit()
				await process_frame
				if ui.overlays.current_screen != ui.overlays.ScreenId.BINDER:
					failed += 1
					push_error("[FAIL] VictoryOpenBinderBtn did not open Binder at %s!" % str(sz))
				ui.overlays._close_binder_return()
				await process_frame
				if ui.overlays.current_screen != ui.overlays.ScreenId.END:
					failed += 1
					push_error("[FAIL] Closing Binder opened from Victory must return to ScreenId.END (got %d) at %s!" % [ui.overlays.current_screen, str(sz)])
			print("  [PASS] %s Victory Screen (VI/EN) ContinueEndlessButton + Victory->Binder->END + zero dev jargon OK!" % str(sz))

		# 4. Pause Modal check in BOTH VI and EN (bounds, focus trap, initial ResumeButton focus, sliders & accessibility toggles!)
		for lang in LOCALES:
			if loc_node != null:
				loc_node.set_language(lang)
				await process_frame
			if ui.has_method("open_pause_menu"):
				ui.open_pause_menu()
				await process_frame
				await process_frame
				var pause_focus := vp.gui_get_focus_owner()
				if pause_focus == null or pause_focus.name != "ResumeButton":
					failed += 1
					push_error("[FAIL] Pause modal (%s) expected ResumeButton initial focus at %s, got %s!" % [lang, str(sz), pause_focus.name if pause_focus != null else "null"])
				else:
					print("  [PASS] %s Pause Modal (%s) focused: %s" % [str(sz), lang, pause_focus.name])

				var bgm_sl := ui.overlays.find_child("BgmVolumeSlider", true, false) as HSlider
				var sfx_sl := ui.overlays.find_child("SfxVolumeSlider", true, false) as HSlider
				var shk_sl := ui.overlays.find_child("ShakeStrengthSlider", true, false) as HSlider
				var fls_btn := ui.overlays.find_child("ReduceFlashButton", true, false) as Button
				var mot_btn := ui.overlays.find_child("ReduceMotionButton", true, false) as Button
				var res_btn := ui.overlays.find_child("ResumeButton", true, false) as Button
				if bgm_sl == null or sfx_sl == null or shk_sl == null or fls_btn == null or mot_btn == null:
					failed += 1
					push_error("[FAIL] Pause modal (%s) missing settings controls at %s!" % [lang, str(sz)])
				else:
					var pause_panel := res_btn.get_parent().get_parent() as PanelContainer
					var pp_rect := pause_panel.get_global_rect() if pause_panel != null else screen
					if not screen.encloses(pp_rect):
						failed += 1
						push_error("[FAIL] Pause modal panel overflows viewport at %s (%s): %s" % [str(sz), lang, str(pp_rect)])
					var seed_lbl := ui.overlays.find_child("PauseSeedLabel", true, false) as Label
					if seed_lbl == null or not seed_lbl.is_visible_in_tree() or seed_lbl.text.find("SEED #") == -1:
						failed += 1
						push_error("[FAIL] PauseSeedLabel missing or bad text at %s (%s)!" % [str(sz), lang])
					elif not pp_rect.grow(2.0).encloses(seed_lbl.get_global_rect()):
						failed += 1
						push_error("[FAIL] PauseSeedLabel overflows Pause modal at %s (%s)!" % [str(sz), lang])
					for ctrl in [res_btn, bgm_sl, sfx_sl, shk_sl, fls_btn, mot_btn]:
						if not ctrl.is_visible_in_tree():
							failed += 1
							push_error("[FAIL] Pause control %s hidden at %s (%s)!" % [ctrl.name, str(sz), lang])
						elif not pp_rect.grow(2.0).encloses(ctrl.get_global_rect()):
							failed += 1
							push_error("[FAIL] Pause control %s overflows modal at %s (%s): %s vs %s" % [ctrl.name, str(sz), lang, str(ctrl.get_global_rect()), str(pp_rect)])
					for b_chk in [fls_btn, mot_btn]:
						var berr := _check_button_text_fits(b_chk, "%s[%s/%s]" % [b_chk.name, str(sz), lang])
						if berr != "":
							failed += 1
							push_error("[FAIL] " + berr)
					# Verify ALL 13 nodes of the modal focus_next / focus_previous ring stay closed inside overlays!
					if res_btn.focus_neighbor_top.is_empty() or res_btn.focus_neighbor_bottom.is_empty():
						failed += 1
						push_error("[FAIL] ResumeButton missing focus trap neighbors at %s (%s)!" % [str(sz), lang])
					else:
						var top_n := res_btn.get_node_or_null(res_btn.focus_neighbor_top)
						if top_n == null or not ui.overlays.is_ancestor_of(top_n):
							failed += 1
							push_error("[FAIL] ResumeButton focus_neighbor_top escapes Pause modal at %s (%s)!" % [str(sz), lang])
					var fwd_seen: Array[Control] = []
					var cur_fwd: Control = res_btn
					var fwd_ok := true
					for _fi in range(13):
						if cur_fwd == null or not ui.overlays.is_ancestor_of(cur_fwd) or fwd_seen.has(cur_fwd):
							fwd_ok = false
							break
						fwd_seen.append(cur_fwd)
						cur_fwd = cur_fwd.get_node_or_null(cur_fwd.focus_next) as Control
					if not fwd_ok or cur_fwd != res_btn or fwd_seen.size() != 13:
						failed += 1
						push_error("[FAIL] Pause modal focus_next ring broken at %s (%s): visited=%d closed=%s!" % [str(sz), lang, fwd_seen.size(), str(cur_fwd == res_btn)])
					var bwd_seen: Array[Control] = []
					var cur_bwd: Control = res_btn
					var bwd_ok := true
					for _bi in range(13):
						if cur_bwd == null or not ui.overlays.is_ancestor_of(cur_bwd) or bwd_seen.has(cur_bwd):
							bwd_ok = false
							break
						bwd_seen.append(cur_bwd)
						cur_bwd = cur_bwd.get_node_or_null(cur_bwd.focus_previous) as Control
					if not bwd_ok or cur_bwd != res_btn or bwd_seen.size() != 13:
						failed += 1
						push_error("[FAIL] Pause modal focus_previous ring broken at %s (%s): visited=%d closed=%s!" % [str(sz), lang, bwd_seen.size(), str(cur_bwd == res_btn)])
					# Row-aware neighbor checks: sliders must NOT override left/right; all row neighbors stay inside overlays!
					for sl_chk in [bgm_sl, sfx_sl, shk_sl]:
						if not sl_chk.focus_neighbor_left.is_empty() or not sl_chk.focus_neighbor_right.is_empty():
							failed += 1
							push_error("[FAIL] Slider %s must NOT override focus_neighbor_left/right at %s (%s)!" % [sl_chk.name, str(sz), lang])
					var rst_n := mot_btn.get_node_or_null(mot_btn.focus_neighbor_bottom) as Control
					var ttl_n := rst_n.get_node_or_null(rst_n.focus_neighbor_right) as Control if rst_n != null else null
					var row_checks: Array[Control] = [sfx_sl, shk_sl, fls_btn, mot_btn]
					if rst_n != null:
						row_checks.append(rst_n)
					if ttl_n != null:
						row_checks.append(ttl_n)
					else:
						failed += 1
						push_error("[FAIL] Could not resolve Pause modal rst/ttl row neighbors at %s (%s)!" % [str(sz), lang])
					for rc in row_checks:
						var is_sl := rc is HSlider
						var dirs := ["focus_neighbor_top", "focus_neighbor_bottom"] if is_sl else ["focus_neighbor_top", "focus_neighbor_bottom", "focus_neighbor_left", "focus_neighbor_right"]
						for dn in dirs:
							var np: NodePath = rc.get(dn)
							var tgt_n := rc.get_node_or_null(np) if not np.is_empty() else null
							if tgt_n == null or not ui.overlays.is_ancestor_of(tgt_n):
								failed += 1
								push_error("[FAIL] Pause control %s.%s escapes modal at %s (%s)!" % [rc.name, dn, str(sz), lang])

					# Exercise sliders, SFX_Bus mix preservation, firelight reduce_flashing & accessibility toggles (on EN pass)
					if lang == "EN":
						var flash_before: bool = ui.juice.reduce_flashing
						fls_btn.pressed.emit()
						await process_frame
						if ui.juice.reduce_flashing == flash_before or ui.board_diorama.reduce_flashing != ui.juice.reduce_flashing or ui.cutin_banner.reduce_flashing != ui.juice.reduce_flashing:
							failed += 1
							push_error("[FAIL] ReduceFlashButton did not sync juice, board_diorama & cutin_banner at %s!" % str(sz))
						# Restore reduce_flashing
						fls_btn.pressed.emit()
						await process_frame

						var motion_before: bool = ui.juice.reduce_camera_motion
						mot_btn.pressed.emit()
						await process_frame
						if ui.juice.reduce_camera_motion == motion_before or ui.board_diorama.reduce_camera_motion != ui.juice.reduce_camera_motion or ui.cutin_banner.reduce_camera_motion != ui.juice.reduce_camera_motion:
							failed += 1
							push_error("[FAIL] ReduceMotionButton did not sync juice, board_diorama & cutin_banner at %s!" % str(sz))
						# Restore reduce_camera_motion
						mot_btn.pressed.emit()
						await process_frame

						# Verify BoardDiorama.spawn_fire_light() centralizes 0.48x reduce_flashing attenuation
						var bd: BoardDiorama = ui.board_diorama
						bd.reset_visuals()
						bd.reduce_flashing = false
						bd.spawn_fire_light(Vector2(213.0, 120.0), 72.0, 3.0, 0.65)
						var fl_norm: float = float(bd._fire_lights[bd._fire_lights.size() - 1]["max_intensity"])
						bd.reduce_flashing = true
						bd.spawn_fire_light(Vector2(213.0, 120.0), 72.0, 3.0, 0.65)
						var fl_dim: float = float(bd._fire_lights[bd._fire_lights.size() - 1]["max_intensity"])
						bd.reduce_flashing = false
						bd.reset_visuals()
						if not (is_equal_approx(fl_norm, 3.0) and is_equal_approx(fl_dim, 3.0 * 0.48)):
							failed += 1
							push_error("[FAIL] BoardDiorama.spawn_fire_light reduce_flashing mismatch at %s (norm=%.3f dim=%.3f)!" % [str(sz), fl_norm, fl_dim])

						var s0: float = ui.juice.shake_strength
						shk_sl.value = 0.05
						await process_frame
						if not is_equal_approx(ui.overlays.setting_shake_strength, 0.05) or not is_equal_approx(ui.juice.shake_strength, 0.05):
							failed += 1
							push_error("[FAIL] 5%% shake slider did not propagate to overlays/juice at %s (ov=%.2f j=%.2f)!" % [str(sz), ui.overlays.setting_shake_strength, ui.juice.shake_strength])
						shk_sl.value = 0.50
						var s1: float = ui.juice.shake_strength
						var en1: bool = ui.juice.shake_enabled
						ui.juice.trauma = 0.6
						shk_sl.value = 0.0
						var s2: float = ui.juice.shake_strength
						var en2: bool = ui.juice.shake_enabled
						var tr2: float = ui.juice.trauma
						shk_sl.value = 1.0
						var s3: float = ui.juice.shake_strength
						var en3: bool = ui.juice.shake_enabled
						shk_sl.value = SettingsStore.DEFAULT_SHAKE_STRENGTH
						if not (is_equal_approx(s0, SettingsStore.DEFAULT_SHAKE_STRENGTH) and is_equal_approx(s1, 0.50) and en1 and is_equal_approx(s2, 0.0) and not en2 and is_equal_approx(tr2, 0.0) and is_equal_approx(s3, 1.0) and en3):
							failed += 1
							push_error("[FAIL] ShakeStrengthSlider behavior mismatch at %s (s0=%.2f s1=%.2f/%s s2=%.2f/%s tr=%.2f s3=%.2f/%s)!" % [str(sz), s0, s1, str(en1), s2, str(en2), tr2, s3, str(en3)])
						bgm_sl.value = 0.5
						sfx_sl.value = 0.75
						await process_frame
						if audio_node != null:
							if not is_equal_approx(float(audio_node.bgm_slider), 0.5) or not is_equal_approx(float(audio_node.sfx_slider), 0.75):
								failed += 1
								push_error("[FAIL] Volume sliders did not propagate to AudioManager at %s!" % str(sz))
							var sfx_bus_idx := AudioServer.get_bus_index("SFX_Bus")
							var tac_idx := AudioServer.get_bus_index("SFX_Tactile")
							var cbt_idx := AudioServer.get_bus_index("SFX_Combat")
							var cmb_idx := AudioServer.get_bus_index("SFX_Combo")
							var exp_sfx_db := linear_to_db(0.75 * 0.75)
							if sfx_bus_idx == -1 or not is_equal_approx(AudioServer.get_bus_volume_db(sfx_bus_idx), exp_sfx_db):
								failed += 1
								push_error("[FAIL] SFX_Bus volume mismatch at %s (got %.3f dB, expected %.3f dB)!" % [str(sz), AudioServer.get_bus_volume_db(sfx_bus_idx) if sfx_bus_idx != -1 else -999.0, exp_sfx_db])
							if tac_idx == -1 or AudioServer.get_bus_send(tac_idx) != "SFX_Bus" or not is_equal_approx(AudioServer.get_bus_volume_db(tac_idx), -1.5):
								failed += 1
								push_error("[FAIL] SFX_Tactile mix offset/send mismatch at %s!" % str(sz))
							if cbt_idx == -1 or AudioServer.get_bus_send(cbt_idx) != "SFX_Bus" or not is_equal_approx(AudioServer.get_bus_volume_db(cbt_idx), -4.0):
								failed += 1
								push_error("[FAIL] SFX_Combat mix offset/send mismatch at %s!" % str(sz))
							if cmb_idx == -1 or AudioServer.get_bus_send(cmb_idx) != "SFX_Bus" or not is_equal_approx(AudioServer.get_bus_volume_db(cmb_idx), 0.0):
								failed += 1
								push_error("[FAIL] SFX_Combo mix offset/send mismatch at %s!" % str(sz))
						print("  [PASS] %s Pause Settings (SFX_Bus Mix/Firelight/ShakeSlider/ReduceFlash/ReduceMotion + 13-Node FocusTrap) OK!" % str(sz))
						# Verify toggle_xray (KEY_V) does NOT toggle X-Ray while Pause Modal is open!
						var xray_before: bool = ui.board_diorama.xray_slices_enabled
						var ev_v := InputEventKey.new()
						ev_v.keycode = KEY_V
						ev_v.physical_keycode = KEY_V
						ev_v.pressed = true
						ui._input(ev_v)
						await process_frame
						if ui.board_diorama.xray_slices_enabled != xray_before:
							failed += 1
							push_error("[FAIL] KEY_V leaked through Pause Modal and toggled X-Ray at %s!" % str(sz))

		# 4b. How-To-Play & Booster RevealAllButton zero-jargon/zero-tofu check (both VI & EN)
		for lang_h in LOCALES:
			if loc_node != null:
				loc_node.set_language(lang_h)
			ui.overlays.show_how_to_play(ui.overlays.ScreenId.TITLE)
			await process_frame
			for hit in _scan_forbidden_strings(ui.overlays, "HowToPlay[%s/%s]" % [str(sz), lang_h]):
				failed += 1
				push_error("[FAIL] " + hit)
		if sz == SIZES[0]:
			var test_pack: Array[Dictionary] = [
				{ "id": "L01", "finish_tier": 1, "seal_id": "BULWARK", "serial_tag": "001/006" },
				{ "id": "L04", "finish_tier": 3, "seal_id": "RESONANT", "serial_tag": "004/006" },
				{ "id": "L06", "finish_tier": 2, "seal_id": "SWIFT", "serial_tag": "006/006" },
			]
			# Verify top-layer OverlayRevealFX sits above _root_container with MOUSE_FILTER_IGNORE & z_index 200
			var fx_node := ui.overlays.find_child("OverlayRevealFX", true, false) as Control
			if fx_node == null or fx_node.z_index != 200 or fx_node.mouse_filter != Control.MOUSE_FILTER_IGNORE:
				failed += 1
				push_error("[FAIL] OverlayRevealFX missing or misconfigured!")

			# 4c. Booster propagation + direct gui_input click + mid-flip guard + scale==ONE + post-flip claim!
			var picked_indices: Array[int] = []
			var rev_events: Array[Dictionary] = []
			var pick_cb := func(idx: int): picked_indices.append(idx)
			var rev_cb := func(pidx: int, ftier: int, gctr: Vector2): rev_events.append({ "idx": pidx, "tier": ftier, "pos": gctr })
			ui.overlays.booster_picked.connect(pick_cb)
			ui.overlays.booster_revealed.connect(rev_cb)
			ui.overlays.setting_reduce_flash = true
			ui.overlays.setting_reduce_motion = true
			ui.overlays.show_booster_offer(1, test_pack, ui.sim.card_defs, ui.sim.legend_defs)
			await process_frame
			var cw0_rm := ui.overlays.find_child("BoosterCard_0", true, false) as CardWidget
			if cw0_rm == null or not cw0_rm.reduce_flashing or not cw0_rm.reduce_camera_motion:
				failed += 1
				push_error("[FAIL] OverlaysUI did not propagate reduce_flashing & reduce_camera_motion to BoosterCard_0!")
			elif cw0_rm.mouse_default_cursor_shape != Control.CURSOR_POINTING_HAND:
				failed += 1
				push_error("[FAIL] BoosterCard_0 should show CURSOR_POINTING_HAND!")
			else:
				var mb_rm := InputEventMouseButton.new()
				mb_rm.button_index = MOUSE_BUTTON_LEFT
				mb_rm.pressed = true
				cw0_rm.gui_input.emit(mb_rm)
				var rm_t0 := Time.get_ticks_usec()
				while Time.get_ticks_usec() - rm_t0 < 220_000:
					await process_frame
				if cw0_rm.show_card_back or cw0_rm.scale != Vector2.ONE or rev_events.size() != 1:
					failed += 1
					push_error("[FAIL] Reduce-motion BoosterCard_0 flip bad (back=%s scale=%s rev=%d)!" % [str(cw0_rm.show_card_back), str(cw0_rm.scale), rev_events.size()])

			# Standard 2-phase flip test (reduce_motion = false): double-click mid-flip blocked, exact Vector2.ONE after flip, claim works after!
			picked_indices.clear()
			rev_events.clear()
			ui.overlays.setting_reduce_flash = false
			ui.overlays.setting_reduce_motion = false
			ui.overlays.show_booster_offer(1, test_pack, ui.sim.card_defs, ui.sim.legend_defs)
			await process_frame
			var cw0 := ui.overlays.find_child("BoosterCard_0", true, false) as CardWidget
			var btn0 := ui.overlays.find_child("BoosterActionBtn_0", true, false) as Button
			if cw0 == null or btn0 == null:
				failed += 1
				push_error("[FAIL] BoosterCard_0 or BoosterActionBtn_0 missing!")
			else:
				var mb := InputEventMouseButton.new()
				mb.button_index = MOUSE_BUTTON_LEFT
				mb.pressed = true
				cw0.gui_input.emit(mb)
				# Immediately try double-clicking card AND pressing action button while mid-flip!
				cw0.gui_input.emit(mb)
				btn0.pressed.emit()
				if not picked_indices.is_empty():
					failed += 1
					push_error("[FAIL] Mid-flip double-click/claim prematurely emitted booster_picked: %s" % str(picked_indices))
				var flip_t0 := Time.get_ticks_usec()
				while Time.get_ticks_usec() - flip_t0 < 400_000:
					await process_frame
				if cw0.show_card_back or not cw0.scale.is_equal_approx(Vector2.ONE) or rev_events.size() != 1:
					failed += 1
					push_error("[FAIL] BoosterCard_0 2-phase flip bad (back=%s scale=%s rev=%d)!" % [str(cw0.show_card_back), str(cw0.scale), rev_events.size()])
				btn0.pressed.emit()
				await process_frame
				if picked_indices.size() != 1 or picked_indices[0] != 0:
					failed += 1
					push_error("[FAIL] Clicking BoosterActionBtn_0 after reveal must emit booster_picked(0), got %s!" % str(picked_indices))
				# Verify RevealAllButton on remaining fresh pack is idempotent (0 claims!)
				picked_indices.clear()
				rev_events.clear()
				ui.overlays.show_booster_offer(1, test_pack, ui.sim.card_defs, ui.sim.legend_defs)
				await process_frame
				var rev_all_btn := ui.overlays.find_child("RevealAllButton", true, false) as Button
				if rev_all_btn == null:
					failed += 1
					push_error("[FAIL] RevealAllButton missing from Booster overlay at %s!" % str(sz))
				else:
					rev_all_btn.pressed.emit()
					var all_t0 := Time.get_ticks_usec()
					while Time.get_ticks_usec() - all_t0 < 400_000:
						await process_frame
					rev_all_btn.pressed.emit()
					await process_frame
					if not picked_indices.is_empty():
						failed += 1
						push_error("[FAIL] RevealAllButton must NEVER emit booster_picked (got %s)!" % str(picked_indices))
					elif rev_all_btn.visible or not rev_all_btn.disabled:
						failed += 1
						push_error("[FAIL] RevealAllButton must hide and disable once all 3 packs open (vis=%s dis=%s)!" % [str(rev_all_btn.visible), str(rev_all_btn.disabled)])
					else:
						print("  [PASS] %s Booster Flip (gui_input, mid-flip guard, scale==ONE, reduce_motion, RevealAll hide/disable, OverlayRevealFX) OK!" % str(sz))
			# Pass 3: Booster horizontal alignment parity (2-line Card 0 vs 1-line Cards 1 & 2) in BOTH VI & EN!
			var align_pack: Array[Dictionary] = [
				{ "id": "L01", "finish_tier": 1, "seal_id": "BULWARK", "serial_tag": "001/006", "bonus_atk": 16, "bonus_def": 20, "awaken_lv": 1, "battle_mark": "" },
				{ "id": "L04", "finish_tier": 3, "seal_id": "RESONANT", "serial_tag": "004/006", "bonus_atk": 24, "bonus_def": 18, "awaken_lv": 1, "battle_mark": "" },
				{ "id": "L05", "finish_tier": 4, "seal_id": "SWIFT", "serial_tag": "005/006 · 24K", "bonus_atk": 28, "bonus_def": 24, "awaken_lv": 1, "battle_mark": "WIN#01 · 16.8k DMG", "is_heirloom": true },
			]
			var boost_align_ok := true
			for lang_ba in LOCALES:
				if loc_node != null:
					loc_node.set_language(lang_ba)
				ui.overlays.setting_reduce_motion = true
				ui.overlays.show_booster_offer(5, align_pack, ui.sim.card_defs, ui.sim.legend_defs)
				await process_frame
				var ra_b := ui.overlays.find_child("RevealAllButton", true, false) as Button
				if ra_b != null:
					ra_b.pressed.emit()
				await process_frame
				await process_frame
				await process_frame
				var bc0 := ui.overlays.find_child("BoosterCard_0", true, false) as Control
				var bc1 := ui.overlays.find_child("BoosterCard_1", true, false) as Control
				var bc2 := ui.overlays.find_child("BoosterCard_2", true, false) as Control
				var bb0 := ui.overlays.find_child("BoosterActionBtn_0", true, false) as Control
				var bb1 := ui.overlays.find_child("BoosterActionBtn_1", true, false) as Control
				var bb2 := ui.overlays.find_child("BoosterActionBtn_2", true, false) as Control
				if bc0 == null or bc1 == null or bc2 == null or bb0 == null or bb1 == null or bb2 == null:
					boost_align_ok = false
					push_error("[FAIL] Booster alignment test missing card/btn nodes (%s)!" % lang_ba)
				else:
					var cy0 := bc0.get_global_rect().position.y
					var cy1 := bc1.get_global_rect().position.y
					var cy2 := bc2.get_global_rect().position.y
					var by0 := bb0.get_global_rect().position.y
					var by1 := bb1.get_global_rect().position.y
					var by2 := bb2.get_global_rect().position.y
					if absf(cy0 - cy1) >= 1.0 or absf(cy1 - cy2) >= 1.0 or absf(by0 - by1) >= 1.0 or absf(by1 - by2) >= 1.0:
						boost_align_ok = false
						push_error("[FAIL] Booster 3-card Y alignment drift (%s): card_y=[%.1f, %.1f, %.1f] btn_y=[%.1f, %.1f, %.1f]" % [lang_ba, cy0, cy1, cy2, by0, by1, by2])
					if ra_b != null and (ra_b.visible or not ra_b.disabled):
						boost_align_ok = false
						push_error("[FAIL] RevealAllButton remained visible/enabled after opening all 3 packs (%s)!" % lang_ba)
			ui.overlays.setting_reduce_motion = false
			if loc_node != null:
				loc_node.set_language("VI")
			if not boost_align_ok:
				failed += 1
			else:
				print("  [PASS] Pass 3 Booster 3-Card Y Alignment (<1px delta) & RevealAll Hide (VI/EN) OK!")
			ui.overlays.booster_picked.disconnect(pick_cb)
			ui.overlays.booster_revealed.disconnect(rev_cb)
			ui.overlays.hide_overlay()

			# 4d. Non-destructive MainGame._load_user_prefs() test: EN startup with sim==null, legacy migration, v999 lock!
			var orig_sim = ui.sim
			var orig_settings: SettingsStore = ui.settings
			var orig_prefs_path: String = ui.binder.prefs_path
			var tmp_en := "user://_test_t4_en_settings.json"
			var tmp_missing := "user://_test_t4_missing_settings.json"
			var tmp_legacy := "user://_test_t4_legacy_prefs.json"
			var tmp_v999 := "user://_test_t4_v999_settings.json"
			var cleanup_paths := [tmp_en, tmp_missing, tmp_legacy, tmp_v999]
			for cp in cleanup_paths:
				BinderStore.remove_save_files(cp)

			# (a) Saved lang == "EN" while ui.sim == null must NOT crash!
			var st_en := SettingsStore.new(tmp_en)
			st_en.lang = "EN"
			st_en.bgm_volume = 0.40
			st_en.shake_strength = 0.55
			st_en.reduce_camera_motion = true
			st_en.save_to_disk()
			if loc_node != null:
				loc_node.set_language("VI")
			ui.sim = null
			ui.settings = SettingsStore.new(tmp_en)
			ui._load_user_prefs()
			if loc_node == null or String(loc_node.lang) != "EN" or not is_equal_approx(ui.juice.shake_strength, 0.55) or not ui.juice.reduce_camera_motion:
				failed += 1
				push_error("[FAIL] _load_user_prefs() EN startup (sim==null) mismatch!")
			elif ui._btn_lang.text != "EN" or ui._btn_binder_hud.text != String(loc_node.t("btn_binder_short")) or ui._btn_menu_hud.text != String(loc_node.t("btn_menu")) or ui._btn_skip_tut.text != String(loc_node.t("btn_skip_hint")) or ui._btn_field_guide.text != String(loc_node.t("btn_guide_short")):
				failed += 1
				push_error("[FAIL] _load_user_prefs() EN startup left stale static HUD button labels (lang=%s binder=%s menu=%s skip=%s guide=%s)!" % [ui._btn_lang.text, ui._btn_binder_hud.text, ui._btn_menu_hud.text, ui._btn_skip_tut.text, ui._btn_field_guide.text])
			ui.sim = orig_sim

			# (b) Legacy prefs migration when settings file is NOT_FOUND
			var leg_store := BinderStore.new("user://_test_t4_unused_binder.json", "user://_test_t4_unused_autosave.json", tmp_legacy)
			leg_store.save_prefs({ "lang": "EN", "bgm_slider": 0.35, "sfx_slider": 0.60, "muted": false, "shake_enabled": true, "shake_strength": 0.45, "reduce_flashing": true, "slowmo_setting": 1 })
			ui.binder.prefs_path = tmp_legacy
			ui.settings = SettingsStore.new(tmp_missing)
			ui.settings.save_locked_future_version = false
			if loc_node != null:
				loc_node.set_language("VI")
			ui._load_user_prefs()
			var leg_ok: bool = (is_equal_approx(ui.settings.bgm_volume, 0.35) and is_equal_approx(ui.settings.sfx_volume, 0.60) and is_equal_approx(ui.settings.shake_strength, 0.45) and ui.settings.reduce_flashing and ui.settings.slowmo_mode == 1)
			if not leg_ok:
				failed += 1
				push_error("[FAIL] _load_user_prefs() legacy migration failed!")

			# (c) Future v999 settings file must lock save & MUST NOT fall back to legacy prefs!
			var vf := FileAccess.open(tmp_v999, FileAccess.WRITE)
			if vf != null:
				vf.store_string("{\"version\":999,\"lang\":\"VI\"}")
				vf.close()
			ui.settings = SettingsStore.new(tmp_v999)
			ui._load_user_prefs()
			var v999_ok: bool = (ui.settings.save_locked_future_version and not ui.settings.save_to_disk() and not is_equal_approx(ui.settings.bgm_volume, 0.35))
			if not ui.settings.save_locked_future_version or ui.settings.save_to_disk():
				failed += 1
				push_error("[FAIL] _load_user_prefs() v999 future-version lock failed!")
			elif is_equal_approx(ui.settings.bgm_volume, 0.35):
				failed += 1
				push_error("[FAIL] _load_user_prefs() must NOT migrate legacy prefs when SettingsStore hit FUTURE_VERSION!")
			elif leg_ok and v999_ok:
				print("  [PASS] _load_user_prefs() EN(sim=null), Legacy Migration & v999 Lock OK!")

			# P0 Restart Rail-Hover Regression Test: reset_visuals(), _clear_board_preview(), and _start_fresh_run()
			var dio_r: BoardDiorama = ui.board_diorama
			dio_r.hover_rail_row = 4
			dio_r.hover_rail_dir = -1
			dio_r.hover_pivot = Vector2i(2, 2)
			dio_r.hover_cell = 14
			dio_r.reset_visuals()
			var rst_ok := (dio_r.hover_rail_row == -1 and dio_r.hover_rail_dir == 0 and dio_r.hover_pivot == Vector2i(-1, -1) and dio_r.hover_cell == -1)
			dio_r.hover_rail_row = 4
			dio_r.hover_rail_dir = -1
			dio_r.hover_pivot = Vector2i(2, 2)
			dio_r.hover_cell = 14
			ui._clear_board_preview()
			rst_ok = rst_ok and (dio_r.hover_rail_row == -1 and dio_r.hover_rail_dir == 0 and dio_r.hover_pivot == Vector2i(-1, -1) and dio_r.hover_cell == -1)
			dio_r.hover_rail_row = 4
			dio_r.hover_rail_dir = -1
			dio_r.hover_pivot = Vector2i(2, 2)
			dio_r.hover_cell = 14
			ui._start_fresh_run(ui._run_seed + 137, false)
			await process_frame
			rst_ok = rst_ok and (dio_r.hover_rail_row == -1 and dio_r.hover_rail_dir == 0 and dio_r.hover_pivot == Vector2i(-1, -1) and dio_r.hover_cell == -1)
			if not rst_ok:
				failed += 1
				push_error("[FAIL] Stuck rail/pivot/cell hover state after reset/clear/restart at %s (row=%d dir=%d piv=%s cell=%d)!" % [str(sz), dio_r.hover_rail_row, dio_r.hover_rail_dir, str(dio_r.hover_pivot), dio_r.hover_cell])
			else:
				print("  [PASS] %s P0 Restart Rail-Hover Reset Regression OK!" % str(sz))

			# Pass 2 Telemetry Hierarchy, Toast Defer, Core Separation & X-Ray Badge Clearance!
			var hud_layer_n := ui.find_child("HudLayer", false, false) as CanvasLayer
			var toast_layer_n := ui.find_child("TelemetryToastLayer", false, false) as CanvasLayer
			var cutin_layer_n := ui.find_child("CutInLayer", false, false) as CanvasLayer
			var toast_panel_n := ui.find_child("MilestoneToastPanel", true, false) as PanelContainer
			var layers_ok: bool = (
				hud_layer_n != null and toast_layer_n != null and cutin_layer_n != null
				and toast_layer_n.layer > hud_layer_n.layer
				and toast_layer_n.layer < cutin_layer_n.layer
				and ui.juice.get_parent() == toast_layer_n
				and toast_panel_n != null and toast_panel_n.mouse_filter == Control.MOUSE_FILTER_IGNORE
			)
			if not layers_ok:
				failed += 1
				push_error("[FAIL] Pass 2 CanvasLayer hierarchy invalid (hud=%s toast=%s cutin=%s)!" % [str(hud_layer_n.layer if hud_layer_n else -1), str(toast_layer_n.layer if toast_layer_n else -1), str(cutin_layer_n.layer if cutin_layer_n else -1)])
			else:
				print("  [PASS] Pass 2 CanvasLayer hierarchy OK (Hud=%d < TelemetryToast=%d < CutIn=%d)" % [hud_layer_n.layer, toast_layer_n.layer, cutin_layer_n.layer])

			# -1 CORE HP! popup does NOT intersect CORE plaque rect (both normal & X-Ray)
			var core_ok := true
			for xray_m in [false, true]:
				ui.board_diorama.xray_slices_enabled = xray_m
				ui.juice.reset_all()
				ui.sync_juice_exclusion_rects()
				ui.sim.sim_events.append({ "type": "core_damaged", "damage": 1, "core_hp": 14 })
				ui._consume_sim_events()
				var core_r: Rect2 = ui.get_core_plaque_rect()
				if ui.juice._popups.is_empty():
					core_ok = false
					push_error("[FAIL] core_damaged did not spawn popup (xray=%s)!" % str(xray_m))
				else:
					var cp_d: Dictionary = ui.juice._popups[0]
					var cp_r: Rect2 = ui.juice._estimate_popup_rect(Vector2(cp_d["pos"]), String(cp_d["text"]), float(cp_d["scale"]))
					if cp_r.intersects(core_r) or cp_r.end.y > core_r.position.y - 12.0:
						core_ok = false
						push_error("[FAIL] Core HP alert overlaps or crowds CORE plaque (xray=%s): alert=%s core=%s" % [str(xray_m), str(cp_r), str(core_r)])
			ui.board_diorama.xray_slices_enabled = false
			if not core_ok:
				failed += 1
			else:
				print("  [PASS] Pass 2 -1 CORE HP! clears CORE plaque (normal & X-Ray) OK!")

			# Milestone toast clears BossBarPanel >= 8px AND defers while OverclockCutInBanner is visible!
			ui.clear_toasts()
			ui.sim._spawn_enemy("anchor_brute")
			ui._refresh_all_hud()
			await process_frame
			var boss_r_chk: Rect2 = ui.get_boss_bar_rect()
			ui.enqueue_toast("MILESTONE UNLOCKED: First Faultline", Color("#FFE28A"), 2.0)
			await process_frame
			var toast_r_chk: Rect2 = ui.get_milestone_toast_rect()
			var gap_ok: bool = boss_r_chk.has_area() and toast_r_chk.has_area() and (toast_r_chk.position.y - boss_r_chk.end.y >= 8.0)
			if not gap_ok:
				failed += 1
				push_error("[FAIL] MilestoneToastPanel failed >=8px clearance under BossBarPanel: boss=%s toast=%s" % [str(boss_r_chk), str(toast_r_chk)])
			# Trigger Cut-In -> active toast must hide immediately and incoming toast must queue/defer!
			ui.cutin_banner.manual_clock = true
			ui.cutin_banner.trigger_cutin({ "legend_id": "L06", "tag": "AETHER", "finish_tier": 3, "multiplier": 3.5, "ult_id": "OVERCLOCK", "name": "L06" })
			ui._sync_milestone_toast(0.05)
			ui.enqueue_toast("ROW 2 LOCKED!", Color("#E63946"), 1.5)
			var deferred_ok: bool = (not toast_panel_n.visible and ui.is_cutin_blocking_toast() and ui._toast_queue.size() == 1)
			ui.cutin_banner.reset_cutin()
			ui._sync_milestone_toast(0.05)
			var cooldown_ok: bool = (not toast_panel_n.visible)
			ui._sync_milestone_toast(0.20)
			var resumed_ok: bool = toast_panel_n.visible
			ui.cutin_banner.manual_clock = false
			ui.clear_toasts()
			if not (deferred_ok and cooldown_ok and resumed_ok):
				failed += 1
				push_error("[FAIL] Milestone toast Cut-In defer/cooldown/resume broken: def=%s cool=%s res=%s" % [str(deferred_ok), str(cooldown_ok), str(resumed_ok)])
			elif gap_ok:
				print("  [PASS] Pass 2 Milestone Toast BossBar gap (%.1fpx >= 8px) + Cut-In defer/resume OK!" % (toast_r_chk.position.y - boss_r_chk.end.y))

			# X-Ray x3.5 Overclock badges clear BossBarPanel (+12px), SPAWN plaque, and each other!
			ui.board_diorama.xray_slices_enabled = true
			for tid_k in ui.sim.towers.keys():
				ui.sim.towers[tid_k]["overclock_timer"] = 4.0
				ui.sim.towers[tid_k]["overclock_mult"] = 3.5
			var oc_layout: Array[Dictionary] = ui.compute_overclock_badge_layout(ui.sim, ui.board_diorama, ShiftwardTheme.get_font_bold())
			var spawn_r_chk: Rect2 = ui.get_spawn_plaque_rect()
			var badge_ok: bool = not oc_layout.is_empty()
			for bi in range(oc_layout.size()):
				var br: Rect2 = oc_layout[bi]["rect"] as Rect2
				if boss_r_chk.has_area() and br.position.y < boss_r_chk.end.y + 11.5:
					badge_ok = false
					push_error("[FAIL] Overclock badge overlaps BossBarPanel clearance: badge=%s boss=%s" % [str(br), str(boss_r_chk)])
				if br.intersects(spawn_r_chk):
					badge_ok = false
					push_error("[FAIL] Overclock badge overlaps SPAWN plaque: badge=%s spawn=%s" % [str(br), str(spawn_r_chk)])
				for bj in range(bi + 1, oc_layout.size()):
					if br.intersects(oc_layout[bj]["rect"] as Rect2):
						badge_ok = false
						push_error("[FAIL] Overclock badges overlap: %s vs %s" % [str(br), str(oc_layout[bj]["rect"])])
			ui.board_diorama.xray_slices_enabled = false
			ui.juice.reset_all()
			if not badge_ok:
				failed += 1
			else:
				print("  [PASS] Pass 2 X-Ray ×3.5 Overclock badge layout (%d clustered badge(s), 0 overlaps) OK!" % oc_layout.size())

			# Pass 2 Fix Round 1: Simultaneous Boss Slam warning pill + Shift preview pill maintain >= 28px vertical separation!
			var boss_slam_ok := false
			var slam_pos_info: Dictionary = {}
			for e_chk in ui.sim.enemies:
				if bool(e_chk["alive"]) and bool(e_chk["is_boss"]):
					e_chk["slam_telegraph"] = 1.6
					e_chk["slam_target_row"] = 4
					break
			ui._refresh_all_hud()
			await process_frame
			slam_pos_info = ui.get_top_banner_positions()
			var slam_y_v: float = float(slam_pos_info.get("slam_y", 0.0))
			var ban_y_v: float = float(slam_pos_info.get("banner_y", 0.0))
			var boss_r_slam: Rect2 = ui.get_boss_bar_rect()
			boss_slam_ok = (
				bool(slam_pos_info.get("slam_active", false))
				and slam_y_v >= boss_r_slam.end.y + 18.0
				and (ban_y_v - slam_y_v) >= 28.0
			)
			if not boss_slam_ok:
				failed += 1
				push_error("[FAIL] Boss Slam warning pill + Shift preview pill overlap/crowding: %s boss=%s" % [str(slam_pos_info), str(boss_r_slam)])
			else:
				print("  [PASS] Pass 2 Fix 1 Boss Slam + Shift preview separation OK (slam_y=%.1f, banner_y=%.1f, sep=%.1fpx >= 28px)" % [slam_y_v, ban_y_v, ban_y_v - slam_y_v])

			# Pass 3: Live Combat Log Locale Switch Test (VI -> EN -> VI, zero stale-language lines!)
			if loc_node != null:
				var saved_logs: Array[Dictionary] = ui._combat_log_lines.duplicate(true)
				loc_node.set_language("VI")
				ui._combat_log_lines.clear()
				ui._push_log_key("log_bastion_ready")
				ui._push_log_key("log_wave_start", [1])
				ui._push_log_key("log_shifted", [{ "key": "vec_row" }])
				ui._push_log_key("boss_telegraph_warn", [2], "#E63946", true)
				ui._push_log_key("log_core_hit", [2, 13, 15])
				await process_frame
				var vi_log_txt: String = ui._lbl_log.text
				var vi_tk_txt: String = ui._log_ticker_lbl.text
				loc_node.set_language("EN")
				await process_frame
				var en_log_txt: String = ui._lbl_log.text
				var en_tk_txt: String = ui._log_ticker_lbl.text
				var en_bad_tokens := ["Thành Lũy", "Đợt 1", "Đã trượt", "CẢNH BÁO", "Trúng Lõi", "[!]", "->"]
				var log_sw_ok := (en_log_txt.find("Bastion ready") != -1 and en_log_txt.find("Core hit!") != -1 and en_tk_txt.find("Core hit!") != -1)
				for bt in en_bad_tokens:
					if en_log_txt.find(bt) != -1 or en_tk_txt.find(bt) != -1:
						log_sw_ok = false
						push_error("[FAIL] Stale VI or ASCII slop token '%s' in EN combat log/ticker: log='%s' tk='%s'" % [bt, en_log_txt, en_tk_txt])
				loc_node.set_language("VI")
				await process_frame
				var vi2_log_txt: String = ui._lbl_log.text
				var vi2_tk_txt: String = ui._log_ticker_lbl.text
				var vi_bad_tokens := ["Bastion ready", "Wave 1 Launched", "Shifted", "WARNING!", "Core hit!", "[!]", "->"]
				if vi2_log_txt != vi_log_txt or vi2_tk_txt != vi_tk_txt:
					log_sw_ok = false
					push_error("[FAIL] Combat log roundtrip VI->EN->VI drifted!")
				for bt2 in vi_bad_tokens:
					if vi2_log_txt.find(bt2) != -1 or vi2_tk_txt.find(bt2) != -1:
						log_sw_ok = false
						push_error("[FAIL] Stale EN or ASCII slop token '%s' in VI combat log/ticker: log='%s' tk='%s'" % [bt2, vi2_log_txt, vi2_tk_txt])
				ui._combat_log_lines = saved_logs
				ui._refresh_log_displays()
				if not log_sw_ok:
					failed += 1
				else:
					print("  [PASS] Pass 3 Live Combat Log Locale Switch (VI » EN » VI, 0 stale lines) OK!")

			# Pass 3: Hand Card Bilingual Micro-Plaque Fit, 360 Inspector Hide & VI Spell Nameplate Bounds!
			var f_b_chk := ShiftwardTheme.get_font_bold()
			var card_fit_ok := true
			var max_inner_w := CardWidget.CARD_W * 0.792 - 8.0
			for lang_cp in LOCALES:
				if loc_node != null:
					loc_node.set_language(lang_cp)
				for cid_chk in ["C05", "C06", "C07", "C08", "C09", "C10", "L01", "L02", "L03", "L04", "L05", "L06"]:
					if cid_chk.begins_with("L") and lang_cp == "EN":
						continue
					var cd_chk: Dictionary = ui.sim.card_defs.get(cid_chk, {})
					var ld_chk: Dictionary = ui.sim.legend_defs.get(cid_chk, {})
					var l1 := ""
					var l2 := ""
					if cid_chk.begins_with("L"):
						var role_s := String(loc_node.t("role_vanguard" if String(ld_chk.get("deploy_slot", "HIGH")) == "PATH" else "role_high"))
						l1 = "%s · %s" % [String(loc_node.element_name(String(ld_chk.get("tag", "")))), role_s]
						if int(ld_chk.get("block", 0)) > 0:
							l2 = String(loc_node.tf("card_stat_block_fmt", [int(ld_chk.get("atk", 0)), int(ld_chk.get("def", 0)), int(ld_chk.get("block", 0))]))
						else:
							l2 = String(loc_node.tf("card_stat_fmt", [int(ld_chk.get("atk", 0)), int(ld_chk.get("def", 0))]))
					elif lang_cp == "VI":
						l1 = String(loc_node.t("insp_card_mode_rune" if String(cd_chk.get("category", "")) == "SLAB_RUNE" else "insp_card_mode_spell"))
						l2 = String(loc_node.card_micro_effect(cd_chk))
					else:
						l1 = String(loc_node.card_name(cd_chk)).to_upper()
						l2 = String(loc_node.card_micro_effect(cd_chk))
					var f1_w := f_b_chk.get_string_size(l1, HORIZONTAL_ALIGNMENT_LEFT, -1, 6).x
					var f2_w := f_b_chk.get_string_size(l2, HORIZONTAL_ALIGNMENT_LEFT, -1, 6).x
					if f1_w > max_inner_w + 1.0 or f2_w > max_inner_w + 1.0:
						card_fit_ok = false
						push_error("[FAIL] Hand micro-plaque overflows 134px card (%s/%s): l1='%s'(%.1fpx) l2='%s'(%.1fpx) max=%.1fpx" % [cid_chk, lang_cp, l1, f1_w, l2, f2_w, max_inner_w])
			# 360° Inspector (>= 220px) hides VI micro-plaque; hand scale (134px) shows it!
			if CardWidget.should_show_micro_plaque("L02", "VI", 304.0, 0) or not CardWidget.should_show_micro_plaque("L02", "VI", 134.0, 0):
				card_fit_ok = false
				push_error("[FAIL] CardWidget micro-plaque width gate broken for L02 VI!")
			# VI Spell top nameplate clears left mana gem (x<=0.298) & stays inside card bounds
			var np_r := CardWidget.get_vi_spell_nameplate_rect(Vector2(CardWidget.CARD_W, CardWidget.CARD_H))
			if np_r.position.x <= CardWidget.CARD_W * 0.298 or np_r.end.x >= CardWidget.CARD_W * 0.90 or np_r.position.y < CardWidget.CARD_H * 0.08 or np_r.end.y > CardWidget.CARD_H * 0.152:
				card_fit_ok = false
				push_error("[FAIL] VI Spell top nameplate bounds unsafe: %s" % str(np_r))
			if loc_node != null:
				loc_node.set_language("VI")
			if not card_fit_ok:
				failed += 1
			else:
				print("  [PASS] Pass 3 Hand Card Plaque Fit + 360 Hide + VI Spell Nameplate Bounds OK!")

			# Pass 3: Boss World-HP Bar Exclusion & Damage Popup Separation
			var saved_enemies: Array = ui.sim.enemies.duplicate(true)
			ui.sim.enemies.clear()
			ui.sim._spawn_enemy("anchor_brute")
			var test_boss: Dictionary = ui.sim.enemies.back()
			test_boss["fx"] = 2.0
			test_boss["fy"] = 3.0
			ui.sync_juice_exclusion_rects()
			var boss_hp_ctr: Vector2 = ui.world_to_screen(ui.board_diorama.get_enemy_hp_bar_world_pos(test_boss))
			var found_boss_excl: bool = false
			var boss_excl_rect: Rect2 = Rect2()
			for ex_r in ui.get_telemetry_exclusion_rects():
				if ex_r.has_point(boss_hp_ctr) and ex_r.size.x >= 68.0 and ex_r.size.y >= 26.0:
					found_boss_excl = true
					boss_excl_rect = ex_r
					break
			ui.juice._popups.clear()
			ui.juice.spawn_damage_popup(9991, boss_hp_ctr, 60, Color("#FFB366"), false, false, Rect2(), false)
			var dmg_sep_ok: bool = found_boss_excl and ui.juice._popups.size() == 1
			if dmg_sep_ok:
				var dp: Dictionary = ui.juice._popups[0]
				var dp_rect: Rect2 = ui.juice._estimate_popup_rect(Vector2(dp["pos"]), String(dp["text"]), float(dp["scale"]))
				if dp_rect.intersects(boss_excl_rect):
					dmg_sep_ok = false
					push_error("[FAIL] Boss damage popup intersects Boss world-HP bar exclusion: popup=%s excl=%s" % [str(dp_rect), str(boss_excl_rect)])
			else:
				push_error("[FAIL] Boss world-HP bar exclusion rect missing or popup dropped: found=%s count=%d" % [str(found_boss_excl), ui.juice._popups.size()])
			ui.juice._popups.clear()
			ui.sim.enemies = saved_enemies
			ui.sync_juice_exclusion_rects()
			if not dmg_sep_ok:
				failed += 1
			else:
				print("  [PASS] Pass 3 Boss World-HP Bar Exclusion & Damage Separation OK!")

			# Pass 3: Binder Milestones clean pip check (zero "* " or "- " Markdown prefixes!)
			ui.overlays.show_binder(ui.binder, ui.sim.legend_defs, ui.sim.card_defs, ui.overlays.ScreenId.TITLE)
			ui.overlays._binder_tab = 1
			ui.overlays.show_binder(ui.binder, ui.sim.legend_defs, ui.sim.card_defs, ui.overlays.ScreenId.TITLE)
			await process_frame
			var ms_clean_ok := true
			for mid_c in BinderStore.MILESTONE_IDS:
				var mn := ui.overlays.find_child("MilestoneName_" + mid_c, true, false) as Label
				var mp := ui.overlays.find_child("MilestonePip_" + mid_c, true, false) as Control
				if mn == null or mp == null or mn.text.begins_with("* ") or mn.text.begins_with("- "):
					ms_clean_ok = false
					push_error("[FAIL] Milestone %s missing pip or contains Markdown bullet: '%s'" % [mid_c, mn.text if mn != null else "null"])
			ui.overlays._binder_tab = 0
			ui.overlays.hide_overlay()
			if not ms_clean_ok:
				failed += 1
			else:
				print("  [PASS] Pass 3 Binder Milestones clean vector pips (0 Markdown bullets) OK!")

			# Pass 4: EN Hand Legend Micro-Plaque + Modal Craft + Focus Recovery + Clean Deploy Log + Skip Hint + Cut-In Dedupe
			var p4_ok := true
			# 4a. EN hand-scale Legend micro-plaque enabled (<220px), 360 Inspector unobstructed (>=220px)
			if not CardWidget.should_show_micro_plaque("L01", "EN", 134.0, 0) or CardWidget.should_show_micro_plaque("L01", "EN", 304.0, 0):
				p4_ok = false
				push_error("[FAIL] Pass 4: CardWidget.should_show_micro_plaque failed EN Legend width gate!")
			# 4b. Defeat modal height <= 320 & PlayAgainButton width >= 220
			var empty_mvps: Array[Dictionary] = []
			ui.overlays.show_end_screen(false, ui.sim.telemetry, empty_mvps, false)
			await process_frame
			await process_frame
			var again_btn := ui.overlays.find_child("PlayAgainButton", true, false) as Button
			var defeat_panel: PanelContainer = null
			if again_btn != null:
				var anc: Node = again_btn.get_parent()
				while anc != null:
					if anc is PanelContainer and anc.get_parent() is CenterContainer:
						defeat_panel = anc as PanelContainer
						break
					anc = anc.get_parent()
			if defeat_panel == null or defeat_panel.size.y > 320.0:
				p4_ok = false
				push_error("[FAIL] Pass 4: Defeat modal height exceeds 320px dead-void cap: %.1f" % (defeat_panel.size.y if defeat_panel != null else -1.0))
			if again_btn == null or again_btn.size.x < 220.0:
				p4_ok = false
				push_error("[FAIL] Pass 4: Defeat PlayAgainButton width < 220px: %.1f" % (again_btn.size.x if again_btn != null else -1.0))
			# 4c. Pause modal 2-col button width >= 220 & closing Pause/Guide restores non-null focus
			ui.overlays.show_pause_menu()
			await process_frame
			await process_frame
			var p_binder_btn := ui.overlays.find_child("PauseBinderButton", true, false) as Button
			var p_guide_btn := ui.overlays.find_child("PauseGuideButton", true, false) as Button
			if p_binder_btn == null or p_binder_btn.size.x < 220.0 or p_guide_btn == null or p_guide_btn.size.x < 220.0:
				p4_ok = false
				push_error("[FAIL] Pass 4: Pause 2-col button width < 220px (binder=%.1f guide=%.1f)" % [
					p_binder_btn.size.x if p_binder_btn != null else -1.0,
					p_guide_btn.size.x if p_guide_btn != null else -1.0,
				])
			ui._close_pause_menu()
			await process_frame
			if vp.gui_get_focus_owner() == null:
				p4_ok = false
				push_error("[FAIL] Pass 4: Closing Pause menu left gui_get_focus_owner() == null!")
			ui._open_field_guide_from_hud()
			await process_frame
			ui._close_hud_modal_restore_pause()
			await process_frame
			if vp.gui_get_focus_owner() == null:
				p4_ok = false
				push_error("[FAIL] Pass 4: Closing [H] Field Guide left gui_get_focus_owner() == null!")
			# 4c2. WAVE_COMBAT modal-close focus restoration (_btn_start_wave disabled & CardWidget FOCUS_NONE)
			ui._start_fresh_run(ui._run_seed + 1, false)
			await process_frame
			ui._btn_start_wave.pressed.emit()
			await process_frame
			if ui.sim.phase != SimEngine.Phase.WAVE_COMBAT or not ui._btn_start_wave.disabled or ui._btn_start_wave.focus_mode != Control.FOCUS_NONE:
				p4_ok = false
				push_error("[FAIL] Pass 4: Could not enter WAVE_COMBAT with disabled StartWaveButton for combat focus check!")
			else:
				ui.open_pause_menu()
				await process_frame
				ui.overlays.resume_requested.emit()
				await process_frame
				var combat_pause_owner := vp.gui_get_focus_owner()
				if combat_pause_owner == null or not is_instance_valid(combat_pause_owner):
					p4_ok = false
					push_error("[FAIL] Pass 4: WAVE_COMBAT closing Pause left invalid/null gui_get_focus_owner() (%s)!" % str(combat_pause_owner))
				ui._open_field_guide_from_hud()
				await process_frame
				ui.overlays.hud_modal_closed.emit()
				await process_frame
				var combat_guide_owner := vp.gui_get_focus_owner()
				if combat_guide_owner == null or not is_instance_valid(combat_guide_owner):
					p4_ok = false
					push_error("[FAIL] Pass 4: WAVE_COMBAT closing [H] Field Guide left invalid/null gui_get_focus_owner() (%s)!" % str(combat_guide_owner))
			ui._start_fresh_run(ui._run_seed + 1, false)
			await process_frame
			# 4d. Deploy combat log contains zero raw (d,d) coordinate tuple in EN & VI
			var re_coord := RegEx.new()
			re_coord.compile("\\(\\d+,\\s*\\d+\\)")
			if loc_node != null:
				for lng_d in ["EN", "VI"]:
					loc_node.set_language(lng_d)
					var dep_line := String(loc_node.tf("log_deployed", ["KAZURA", 3, 4]))
					if re_coord.search(dep_line) != null:
						p4_ok = false
						push_error("[FAIL] Pass 4: log_deployed (%s) leaked raw coord tuple: %s" % [lng_d, dep_line])
				loc_node.set_language("VI")
			# 4e. Overclock Cut-In suppresses duplicate big callout when spawn_callout=false & adds exclusion rects
			ui.juice._popups.clear()
			var streak_before: int = ui.juice._overclock_streak
			ui.juice.record_overclock_streak(Vector2(640, 140), 3.5, false)
			if ui.juice._overclock_streak != streak_before + 1 or not ui.juice._popups.is_empty():
				p4_ok = false
				push_error("[FAIL] Pass 4: record_overclock_streak(..., false) must increment streak without spawning duplicate callout!")
			# 4f. Skip Hint persists across Restart Run
			var orig_tut_flag: bool = ui._tut_enabled
			ui._tut_enabled = true
			ui._btn_skip_tut.pressed.emit()
			ui._start_fresh_run(ui._run_seed + 1, false)
			await process_frame
			if ui._tut_enabled or ui._tut_step < 2 or ui._btn_skip_tut.visible:
				p4_ok = false
				push_error("[FAIL] Pass 4: Skip Hint did not persist across Restart Run!")
			ui._tut_enabled = orig_tut_flag
			if not p4_ok:
				failed += 1
			else:
				print("  [PASS] Pass 4 Modal Craft + Focus Recovery + EN Legend Plaques + Clean Deploy Log + Skip Hint + Cut-In Dedupe OK!")

			# Clean test boss & restore run cleanly before cleanup
			ui._start_fresh_run(ui._run_seed + 1, false)
			await process_frame

			# Restore original state & delete all temp files
			ui.sim = orig_sim
			ui.settings = orig_settings
			ui.binder.prefs_path = orig_prefs_path
			for cp in cleanup_paths:
				BinderStore.remove_save_files(cp)
			BinderStore.remove_save_files("user://_test_t4_unused_binder.json")
			BinderStore.remove_save_files("user://_test_t4_unused_autosave.json")

		# Restore defaults before next viewport size
		if loc_node != null:
			loc_node.set_language("VI")
			await process_frame
		if audio_node != null:
			audio_node.set_bus_volume_slider("BGM_Bus", 1.0)
			audio_node.set_bus_volume_slider("SFX_Bus", 1.0)
		ui.juice.shake_strength = SettingsStore.DEFAULT_SHAKE_STRENGTH
		ui.juice.shake_enabled = true
		ui.juice.reduce_flashing = false
		ui.juice.reduce_camera_motion = false
		ui.board_diorama.reduce_flashing = false
		ui.board_diorama.reduce_camera_motion = false
		ui.cutin_banner.reduce_flashing = false
		ui.cutin_banner.reduce_camera_motion = false
		ui._sync_overlay_setting_labels()

		vp.queue_free()
		await process_frame

	# 5. Strict Zero-Missing-Glyph Check across ALL Loc.STRINGS (VI & EN) and ALL data/*.json!
	var f_reg_all := ShiftwardTheme.get_font_regular()
	var f_bold_all := ShiftwardTheme.get_font_bold()
	var glyph_hits: Array[String] = []
	if f_reg_all == null or f_bold_all == null:
		failed += 1
		push_error("[FAIL] BeVietnamPro fonts failed to load for glyph audit!")
	else:
		if loc_node != null:
			_scan_variant_glyphs(loc_node.STRINGS, "Loc.STRINGS", f_reg_all, f_bold_all, glyph_hits)
		var ov_script := load("res://src/ui/overlays_ui.gd") as Script
		if ov_script == null:
			failed += 1
			push_error("[FAIL] Could not load res://src/ui/overlays_ui.gd for KEYWORD_GLOSSARY glyph audit!")
		else:
			var ov_consts := ov_script.get_script_constant_map()
			var gloss_en: Variant = ov_consts.get("KEYWORD_GLOSSARY_EN", {})
			var gloss_vi: Variant = ov_consts.get("KEYWORD_GLOSSARY_VI", {})
			if not (gloss_en is Dictionary and not (gloss_en as Dictionary).is_empty() and gloss_vi is Dictionary and not (gloss_vi as Dictionary).is_empty()):
				failed += 1
				push_error("[FAIL] KEYWORD_GLOSSARY_EN/VI missing or empty in overlays_ui.gd constant map!")
			else:
				_scan_variant_glyphs(gloss_en, "OverlaysUI.KEYWORD_GLOSSARY_EN", f_reg_all, f_bold_all, glyph_hits)
				_scan_variant_glyphs(gloss_vi, "OverlaysUI.KEYWORD_GLOSSARY_VI", f_reg_all, f_bold_all, glyph_hits)
		var dr_node: Node = root.get_node_or_null("DataRegistry")
		if dr_node != null:
			_scan_variant_glyphs(dr_node.get_bundle(), "DataRegistry", f_reg_all, f_bold_all, glyph_hits)
		if glyph_hits.is_empty():
			print("  [PASS] Strict Zero-Missing-Glyph Audit (BeVietnamPro Regular & Bold vs Loc.STRINGS + OverlaysUI.KEYWORD_GLOSSARY + data/*.json + live UI): 0 missing glyphs!")
		else:
			for gh in glyph_hits:
				failed += 1
				push_error("[FAIL] " + gh)

	# 6. Pass 3 Zero Dev-Jargon & Zero ASCII-Slop Audit across Loc, Glossary & Data JSON!
	var slop_tokens: Array[String] = [
		"PATH_SLAB", "BFS", "->", "<>", "[!]", "(3,4)",
		"[HIGH]", "[PATH]", "[CAO]", "[ĐƯỜNG]",
		"[Heated]", "[Oil]", "[Haste]", "[Overclock]", "[Shift]", "[Shock]", "[Slow]",
		"[Quá Tải]", "[Nhiệt]", "[Dầu]", "[Gia Tốc]", "[Sốc Điện]",
	]
	var slop_hits: Array[String] = []
	if loc_node != null:
		_scan_variant_slop(loc_node.STRINGS, "Loc.STRINGS", slop_tokens, slop_hits)
		_scan_variant_slop(loc_node.REASON_STRINGS, "Loc.REASON_STRINGS", slop_tokens, slop_hits)
		_scan_variant_slop(loc_node.RELIC_VI, "Loc.RELIC_VI", slop_tokens, slop_hits)
		_scan_variant_slop(loc_node.LEGEND_VI, "Loc.LEGEND_VI", slop_tokens, slop_hits)
	var ov_script_s := load("res://src/ui/overlays_ui.gd") as Script
	if ov_script_s != null:
		var oc_s := ov_script_s.get_script_constant_map()
		_scan_variant_slop(oc_s.get("KEYWORD_GLOSSARY_EN", {}), "OverlaysUI.KEYWORD_GLOSSARY_EN", slop_tokens, slop_hits)
		_scan_variant_slop(oc_s.get("KEYWORD_GLOSSARY_VI", {}), "OverlaysUI.KEYWORD_GLOSSARY_VI", slop_tokens, slop_hits)
	var dr_node_s: Node = root.get_node_or_null("DataRegistry")
	if dr_node_s != null:
		_scan_variant_slop(dr_node_s.get_bundle(), "DataRegistry", slop_tokens, slop_hits)
	if slop_hits.is_empty():
		print("  [PASS] Pass 3 Zero Dev-Jargon & Zero ASCII-Slop Audit (Loc + Glossary + DataRegistry): 0 hits!")
	else:
		for sh in slop_hits:
			failed += 1
			push_error("[FAIL] " + sh)

	print("=== UI LAYOUT & FOCUS AUDIT: %s (%d failures) ===" % ["PASS" if failed == 0 else "FAIL", failed])
	quit(0 if failed == 0 else 1)


func _scan_variant_slop(val: Variant, ctx: String, slop_tokens: Array[String], hits: Array[String]) -> void:
	if val is String:
		var sv := val as String
		for tok in slop_tokens:
			if sv.find(tok) != -1:
				hits.append("%s contains '%s' in '%s'" % [ctx, tok, sv.left(90)])
	elif val is Dictionary:
		for k in (val as Dictionary).keys():
			_scan_variant_slop((val as Dictionary)[k], "%s.%s" % [ctx, str(k)], slop_tokens, hits)
	elif val is Array:
		for idx in range((val as Array).size()):
			_scan_variant_slop((val as Array)[idx], "%s[%d]" % [ctx, idx], slop_tokens, hits)
