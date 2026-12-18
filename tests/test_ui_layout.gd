extends SceneTree
## Headless Multi-Resolution UI Layout & Modal Focus Gate
## (awesome-gamedev-agent-skills / godot-ui-control Pattern 4 & game-ui-ux Workflow Step 8).
## Verifies:
## 1. Zero visible HUD Controls clip off-screen at 1280x720 (16:9), 1536x720 (Ultrawide 21:9), and 1280x800 (Steam Deck 16:10)!
## 2. Title Screen and Modal Overlays grab valid focus on open so keyboard/gamepad navigation is never stranded!

const SIZES: Array[Vector2i] = [
	Vector2i(1280, 720), # Standard 16:9 Desktop
	Vector2i(1280, 800), # Steam Deck 16:10
	Vector2i(1536, 720), # Ultrawide 21:9 expand
]


func _initialize() -> void:
	print("=== SHIFTWARD MULTI-RESOLUTION UI LAYOUT & FOCUS AUDIT ===")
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
		# Check Title Screen focus
		var title_focus := vp.gui_get_focus_owner()
		if title_focus == null:
			failed += 1
			push_error("[FAIL] Title screen has NO focused control at %s!" % str(sz))
		else:
			print("  [PASS] %s Title Screen focused: %s" % [str(sz), title_focus.name])

		# Dismiss title screen to inspect live HUD layout across sizes
		if ui.has_method("enter_gameplay_from_title"):
			ui.enter_gameplay_from_title()
			await process_frame
			await process_frame

		for node in ui.find_children("*", "Control", true, false):
			var c := node as Control
			if not c.is_visible_in_tree():
				continue
			if c.get_parent() is ScrollContainer or c is CardWidget:
				continue
			var r := c.get_global_rect()
			if r.size.x <= 0.0 or r.size.y <= 0.0:
				continue
			if not screen.encloses(r):
				clipped += 1
				failed += 1
				push_error("[FAIL] %s clipped off-screen at %s: %s" % [ui.get_path_to(c), str(sz), str(r)])

		if clipped == 0:
			print("  [PASS] %s Live HUD: 0 clipped controls!" % str(sz))

		# Open Pause overlay and verify modal focus grab!
		if ui.has_method("open_pause_menu"):
			ui.open_pause_menu()
			await process_frame
			var pause_focus := vp.gui_get_focus_owner()
			if pause_focus == null:
				failed += 1
				push_error("[FAIL] Pause modal has NO focused control at %s!" % str(sz))
			else:
				print("  [PASS] %s Pause Modal focused: %s" % [str(sz), pause_focus.name])

		vp.queue_free()
		await process_frame

	print("=== UI LAYOUT & FOCUS AUDIT: %s (%d failures) ===" % ["PASS" if failed == 0 else "FAIL", failed])
	quit(0 if failed == 0 else 1)
