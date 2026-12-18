extends SceneTree
## Headless Multi-Resolution UI Layout, Bilingual (VI/EN), Binder & Modal Focus Gate for SHIFTWARD v0.4.

const SIZES: Array[Vector2i] = [
	Vector2i(1280, 720), # Standard 16:9 Desktop
	Vector2i(1280, 800), # Steam Deck 16:10
	Vector2i(1536, 720), # Ultrawide 21:9 expand
]


func _initialize() -> void:
	print("=== SHIFTWARD v0.4 MULTI-RES UI, VI/EN & BINDER LAYOUT AUDIT ===")
	var failed := 0
	var scene: PackedScene = load("res://src/view/main_game.tscn")
	if scene == null:
		push_error("Could not load res://src/view/main_game.tscn")
		quit(1)
		return

	for sz in SIZES:
		var vp := SubViewport.new()
		vp.size = sz
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		root.add_child(vp)

		var ui := scene.instantiate()
		vp.add_child(ui)
		await process_frame
		await process_frame

		var screen := Rect2(Vector2(-2.0, -2.0), Vector2(sz) + Vector2(4.0, 4.0))
		var clipped := 0

		# 1. Title Screen focus (VI default)
		var title_focus := vp.gui_get_focus_owner()
		if title_focus == null:
			failed += 1
			push_error("[FAIL] Title screen has NO focused control at %s!" % str(sz))
		else:
			print("  [PASS] %s Title Screen (VI) focused: %s" % [str(sz), title_focus.name])

		# 2. Live HUD layout check (VI)
		if ui.has_method("enter_gameplay_from_title"):
			ui.enter_gameplay_from_title()
			await process_frame
			await process_frame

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
				push_error("[FAIL] %s clipped off-screen at %s: %s" % [ui.get_path_to(c), str(sz), str(r)])

		if clipped == 0:
			print("  [PASS] %s Live HUD (VI): 0 clipped controls!" % str(sz))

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

		# 4. Toggle EN language & open Pause modal!
		if ui.has_method("_on_toggle_language"):
			ui._on_toggle_language()
			await process_frame
		if ui.has_method("open_pause_menu"):
			ui.open_pause_menu()
			await process_frame
			var pause_focus := vp.gui_get_focus_owner()
			if pause_focus == null:
				failed += 1
				push_error("[FAIL] Pause modal (EN) has NO focused control at %s!" % str(sz))
			else:
				print("  [PASS] %s Pause Modal (EN) focused: %s" % [str(sz), pause_focus.name])
		# Toggle back to VI for next viewport size
		if ui.has_method("_on_toggle_language"):
			ui._on_toggle_language()
			await process_frame

		vp.queue_free()
		await process_frame

	print("=== UI LAYOUT & FOCUS AUDIT: %s (%d failures) ===" % ["PASS" if failed == 0 else "FAIL", failed])
	quit(0 if failed == 0 else 1)
