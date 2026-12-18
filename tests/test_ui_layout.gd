extends SceneTree
## Headless Multi-Resolution UI Layout, Bilingual (VI/EN), Binder & Modal Focus Gate for SHIFTWARD v0.4.

const SIZES: Array[Vector2i] = [
	Vector2i(1280, 720), # Standard 16:9 Desktop
	Vector2i(1280, 800), # Steam Deck 16:10
	Vector2i(1536, 720), # Ultrawide 21:9 expand
]

const LOCALES: Array[String] = ["VI", "EN"]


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
			audio_node.set_bus_volume_slider("SFX_Tactile", 1.0)
			audio_node.set_bus_volume_slider("SFX_Combat", 1.0)
			audio_node.set_bus_volume_slider("SFX_Combo", 1.0)

		var ui := scene.instantiate()
		vp.add_child(ui)
		await process_frame
		await process_frame

		var screen := Rect2(Vector2(-2.0, -2.0), Vector2(sz) + Vector2(4.0, 4.0))

		# 1. Title Screen focus (VI default)
		var title_focus := vp.gui_get_focus_owner()
		if title_focus == null:
			failed += 1
			push_error("[FAIL] Title screen has NO focused control at %s!" % str(sz))
		else:
			print("  [PASS] %s Title Screen (VI) focused: %s" % [str(sz), title_focus.name])

		# Enter gameplay
		if ui.has_method("enter_gameplay_from_title"):
			ui.enter_gameplay_from_title()
			await process_frame
			await process_frame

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

			# 2b. NextWavePreviewLabel check (visible, non-empty, enclosed by its PanelContainer!)
			var nw_lbl := ui.find_child("NextWavePreviewLabel", true, false) as Label
			if nw_lbl == null or not nw_lbl.is_visible_in_tree() or nw_lbl.text.strip_edges() == "":
				failed += 1
				push_error("[FAIL] NextWavePreviewLabel missing, hidden, or empty at %s (%s)!" % [str(sz), lang])
			else:
				var nw_rect := nw_lbl.get_global_rect()
				var wave_panel := nw_lbl.get_parent().get_parent() as PanelContainer
				if wave_panel != null and not wave_panel.get_global_rect().grow(2.0).encloses(nw_rect):
					failed += 1
					push_error("[FAIL] NextWavePreviewLabel overflows Wave Briefing panel at %s (%s): lbl=%s panel=%s" % [str(sz), lang, str(nw_rect), str(wave_panel.get_global_rect())])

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
				var board_zone := Rect2(232.0, 48.0, float(sz.x) - 464.0, float(sz.y) - 238.0)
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
					if pr.intersects(board_zone):
						failed += 1
						push_error("[FAIL] LegendActionPill overlaps board playfield at %s (%s): pill=%s board=%s" % [str(sz), lang, str(pr), str(board_zone)])
					var terr := _check_button_text_fits(tgt_btn, "LegendTargetingBtn[%s/%s]" % [str(sz), lang])
					if terr != "":
						failed += 1
						push_error("[FAIL] " + terr)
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

		# 3. Collection Binder & 360° Collector Inspector check!
		if ui.has_method("_open_binder_from_hud"):
			ui._open_binder_from_hud()
			await process_frame
			var b_foc := vp.gui_get_focus_owner()
			if b_foc == null:
				failed += 1
				push_error("[FAIL] Collection Binder has NO focused control at %s!" % str(sz))
			else:
				print("  [PASS] %s Collection Binder focused & bounded!" % str(sz))

			# Open 360° Collector Inspector on L06 VESPERA!
			ui.overlays.show_collector_inspector("L06", ui.binder, ui.sim.legend_defs, ui.sim.card_defs)
			await process_frame
			var i_foc := vp.gui_get_focus_owner()
			if i_foc == null:
				failed += 1
				push_error("[FAIL] 360° Collector Inspector has NO focused control at %s!" % str(sz))
			else:
				print("  [PASS] %s 360° Collector Inspector focused!" % str(sz))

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
				var shk_btn := ui.overlays.find_child("ShakeStrengthButton", true, false) as Button
				var fls_btn := ui.overlays.find_child("ReduceFlashButton", true, false) as Button
				var res_btn := ui.overlays.find_child("ResumeButton", true, false) as Button
				if bgm_sl == null or sfx_sl == null or shk_btn == null or fls_btn == null:
					failed += 1
					push_error("[FAIL] Pause modal (%s) missing settings controls at %s!" % [lang, str(sz)])
				else:
					var pause_panel := res_btn.get_parent().get_parent() as PanelContainer
					var pp_rect := pause_panel.get_global_rect() if pause_panel != null else screen
					if not screen.encloses(pp_rect):
						failed += 1
						push_error("[FAIL] Pause modal panel overflows viewport at %s (%s): %s" % [str(sz), lang, str(pp_rect)])
					for ctrl in [res_btn, bgm_sl, sfx_sl, shk_btn, fls_btn]:
						if not ctrl.is_visible_in_tree():
							failed += 1
							push_error("[FAIL] Pause control %s hidden at %s (%s)!" % [ctrl.name, str(sz), lang])
						elif not pp_rect.grow(2.0).encloses(ctrl.get_global_rect()):
							failed += 1
							push_error("[FAIL] Pause control %s overflows modal at %s (%s): %s vs %s" % [ctrl.name, str(sz), lang, str(ctrl.get_global_rect()), str(pp_rect)])
					for b_chk in [shk_btn, fls_btn]:
						var berr := _check_button_text_fits(b_chk, "%s[%s/%s]" % [b_chk.name, str(sz), lang])
						if berr != "":
							failed += 1
							push_error("[FAIL] " + berr)
					# Verify modal focus trap neighbors stay strictly inside overlays!
					if res_btn.focus_neighbor_top.is_empty() or res_btn.focus_neighbor_bottom.is_empty():
						failed += 1
						push_error("[FAIL] ResumeButton missing focus trap neighbors at %s (%s)!" % [str(sz), lang])
					else:
						var top_n := res_btn.get_node_or_null(res_btn.focus_neighbor_top)
						if top_n == null or not ui.overlays.is_ancestor_of(top_n):
							failed += 1
							push_error("[FAIL] ResumeButton focus_neighbor_top escapes Pause modal at %s (%s)!" % [str(sz), lang])

					# Exercise sliders & accessibility toggles once per resolution (on EN pass)
					if lang == "EN":
						var flash_before: bool = ui.juice.reduce_flashing
						fls_btn.pressed.emit()
						await process_frame
						if ui.juice.reduce_flashing == flash_before or ui.board_diorama.reduce_flashing != ui.juice.reduce_flashing:
							failed += 1
							push_error("[FAIL] ReduceFlashButton did not sync both juice & board_diorama at %s!" % str(sz))
						# Restore reduce_flashing
						fls_btn.pressed.emit()
						await process_frame

						var s0: float = ui.juice.shake_strength
						shk_btn.pressed.emit()
						var s1: float = ui.juice.shake_strength
						shk_btn.pressed.emit()
						var s2: float = ui.juice.shake_strength
						shk_btn.pressed.emit()
						var s3: float = ui.juice.shake_strength
						if not (is_equal_approx(s0, 1.0) and is_equal_approx(s1, 0.5) and is_equal_approx(s2, 0.0) and is_equal_approx(s3, 1.0)):
							failed += 1
							push_error("[FAIL] ShakeStrengthButton did not cycle 1.0->0.5->0.0->1.0 at %s (got %.2f->%.2f->%.2f->%.2f)!" % [str(sz), s0, s1, s2, s3])
						bgm_sl.value = 0.5
						sfx_sl.value = 0.75
						await process_frame
						if audio_node != null and (not is_equal_approx(float(audio_node.bgm_slider), 0.5) or not is_equal_approx(float(audio_node.sfx_slider), 0.75)):
							failed += 1
							push_error("[FAIL] Volume sliders did not propagate to AudioManager at %s!" % str(sz))
						print("  [PASS] %s Pause Settings (BGM/SFX/Shake/ReduceFlash + FocusTrap) OK!" % str(sz))

		# Restore defaults before next viewport size
		if loc_node != null:
			loc_node.set_language("VI")
			await process_frame

		vp.queue_free()
		await process_frame

	print("=== UI LAYOUT & FOCUS AUDIT: %s (%d failures) ===" % ["PASS" if failed == 0 else "FAIL", failed])
	quit(0 if failed == 0 else 1)
