extends SceneTree
## Headless Input-Systems Binding Audit, Zero-Raw-KEY_* Gate & InputBindings Unit Test.
## Run: godot --headless --path . --script res://tools/audit_bindings.gd

const InputBindingsScript = preload("res://src/input/input_bindings.gd")
const TEMP_BINDINGS_PATH := "user://_qa_test_input_bindings.json"


func _find_gd_files(dir: String) -> PackedStringArray:
	var found := PackedStringArray()
	for file in DirAccess.get_files_at(dir):
		if file.get_extension() == "gd":
			found.append(dir.path_join(file))
	for sub in DirAccess.get_directories_at(dir):
		if not sub.begins_with("."):
			found.append_array(_find_gd_files(dir.path_join(sub)))
	return found


func _cleanup_temp() -> void:
	for ext: String in ["", ".bak", ".tmp"]:
		var fp: String = TEMP_BINDINGS_PATH + ext
		if FileAccess.file_exists(fp):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(fp))


func _initialize() -> void:
	var problems := PackedStringArray()
	InputMap.load_from_project_settings()

	# 1. Verify all expected gameplay actions exist and have keyboard (physical_keycode) + gamepad (device=-1) bindings, with 0 conflicts
	var expected: Array[StringName] = InputBindingsScript.GAMEPLAY_ACTIONS
	for req in expected:
		if not InputMap.has_action(req):
			problems.append("missing required gameplay action: %s" % String(req))

	var actions: Array[StringName] = []
	for a in InputMap.get_actions():
		if not String(a).begins_with("ui_"):
			actions.append(a)

	for i in range(actions.size()):
		var action: StringName = actions[i]
		var events := InputMap.action_get_events(action)
		var has_kb := false
		var has_pad := false
		for e in events:
			if e is InputEventKey:
				has_kb = true
				var k := e as InputEventKey
				if k.physical_keycode == KEY_NONE:
					problems.append("%s: keyboard binding missing physical_keycode" % String(action))
				if k.keycode != KEY_NONE:
					problems.append("%s: keyboard binding should use physical_keycode with keycode=0" % String(action))
				if k.device != -1:
					problems.append("%s: keyboard binding device=%d expected -1" % [String(action), k.device])
			elif e is InputEventMouseButton:
				has_kb = true
			elif e is InputEventJoypadButton or e is InputEventJoypadMotion:
				has_pad = true
				if e.device != -1:
					problems.append("%s: gamepad binding device=%d expected -1" % [String(action), e.device])
		if not has_kb:
			problems.append("%s: no keyboard or mouse binding" % String(action))
		if not has_pad:
			problems.append("%s: no gamepad binding" % String(action))
		for j in range(i + 1, actions.size()):
			var other: StringName = actions[j]
			for e in events:
				for o in InputMap.action_get_events(other):
					if e.is_match(o, true):
						problems.append("%s and %s share %s" % [String(action), String(other), e.as_text()])

	# 2. Scan ALL src/**/*.gd for raw KEY_* / is_key_pressed gameplay reads (excluding src/input/input_bindings.gd)
	var raw_key_re := RegEx.new()
	raw_key_re.compile("\\b(KEY_[A-Z0-9_]+|is_key_pressed)\\b")
	for path in _find_gd_files("res://src"):
		if path == "res://src/input/input_bindings.gd":
			continue
		var txt := FileAccess.get_file_as_string(path)
		var lines := txt.split("\n")
		for idx in range(lines.size()):
			var line := lines[idx].strip_edges()
			if line.begins_with("#"):
				continue
			var code_part := line.split("#", true, 1)[0]
			var m := raw_key_re.search(code_part)
			if m != null:
				problems.append("%s:%d raw key read '%s' (must use named InputMap action)" % [path, idx + 1, m.get_string(1)])

	# 3. Verify InputBindings conflict detection, radial deadzone, atomic save/load & reset-to-defaults!
	_cleanup_temp()
	var ib: Node = root.get_node_or_null("InputBindings")
	var ib_owned := false
	if ib == null:
		ib = InputBindingsScript.new()
		ib_owned = true

	# Radial deadzone tests
	var dz_in: Vector2 = InputBindingsScript.deadzone_radial(Vector2(0.12, 0.0), 0.2, 1.0)
	var dz_edge: Vector2 = InputBindingsScript.deadzone_radial(Vector2(0.2, 0.0), 0.2, 1.0)
	var dz_mid: Vector2 = InputBindingsScript.deadzone_radial(Vector2(0.6, 0.0), 0.2, 1.0)
	var dz_diag: Vector2 = InputBindingsScript.deadzone_radial(Vector2(0.85, 0.85), 0.2, 1.0)
	if dz_in != Vector2.ZERO or dz_edge != Vector2.ZERO:
		problems.append("deadzone_radial failed inside/edge check: in=%s edge=%s" % [str(dz_in), str(dz_edge)])
	if not is_equal_approx(dz_mid.x, 0.5) or not is_equal_approx(dz_mid.y, 0.0):
		problems.append("deadzone_radial mid rescale failed: got %s expected (0.5, 0)" % str(dz_mid))
	if not is_equal_approx(dz_diag.length(), 1.0) or not is_equal_approx(dz_diag.x, dz_diag.y):
		problems.append("deadzone_radial diagonal failed: got %s len=%.3f" % [str(dz_diag), dz_diag.length()])

	# Conflict detection test: binding action_undo to KEY_SPACE must fail with wave_start_or_pause!
	var ev_space := InputEventKey.new()
	ev_space.physical_keycode = KEY_SPACE
	var conf_res: Dictionary = ib.rebind(&"action_undo", ev_space, false, false)
	if bool(conf_res["ok"]) or conf_res["conflict_action"] != &"wave_start_or_pause":
		problems.append("rebind conflict detection failed: %s" % str(conf_res))

	# Protected-action swap guard test: if action_undo has NO keyboard binding (only gamepad),
	# rebind(allow_swap=true) onto pause_menu's KEY_ESCAPE MUST reject with PROTECTED_ACTION
	# WITHOUT stripping KEY_ESCAPE from pause_menu!
	for ev in InputMap.action_get_events(&"action_undo").duplicate():
		if ev is InputEventKey:
			InputMap.action_erase_event(&"action_undo", ev)
	var ev_escape := InputEventKey.new()
	ev_escape.physical_keycode = KEY_ESCAPE
	var prot_res: Dictionary = ib.rebind(&"action_undo", ev_escape, true, false)
	if bool(prot_res["ok"]) or String(prot_res["reason"]) != "PROTECTED_ACTION" or prot_res["conflict_action"] != &"pause_menu":
		problems.append("protected action swap guard failed: %s" % str(prot_res))
	var pause_still_has_esc := false
	for ev in InputMap.action_get_events(&"pause_menu"):
		if ev is InputEventKey and (ev as InputEventKey).physical_keycode == KEY_ESCAPE:
			pause_still_has_esc = true
	if not pause_still_has_esc:
		problems.append("protected action swap guard mutated pause_menu and stripped KEY_ESCAPE!")
	var undo_stole_esc := false
	for ev in InputMap.action_get_events(&"action_undo"):
		if ev is InputEventKey and (ev as InputEventKey).physical_keycode == KEY_ESCAPE:
			undo_stole_esc = true
	if undo_stole_esc:
		problems.append("protected action swap guard wrongly bound KEY_ESCAPE onto action_undo!")
	ib.reset_to_defaults(false)

	# Valid swap test: when action_undo HAS KEY_Z, swapping with pause_menu's KEY_ESCAPE must succeed and give pause_menu KEY_Z!
	var valid_swap: Dictionary = ib.rebind(&"action_undo", ev_escape, true, false)
	var pause_got_z := false
	for ev in InputMap.action_get_events(&"pause_menu"):
		if ev is InputEventKey and (ev as InputEventKey).physical_keycode == KEY_Z:
			pause_got_z = true
	if not bool(valid_swap["ok"]) or not bool(valid_swap["swapped"]) or not pause_got_z:
		problems.append("valid keyboard swap with pause_menu failed: %s pause_got_z=%s" % [str(valid_swap), str(pause_got_z)])
	ib.reset_to_defaults(false)

	# Non-conflicting rebind + atomic save + reset + reload round-trip
	var ev_u := InputEventKey.new()
	ev_u.physical_keycode = KEY_U
	var ok_res: Dictionary = ib.rebind(&"action_undo", ev_u, false, true, TEMP_BINDINGS_PATH)
	if not bool(ok_res["ok"]):
		problems.append("rebind action_undo -> KEY_U failed: %s" % str(ok_res))
	ib.reset_to_defaults(false)
	if not ib.load_bindings(TEMP_BINDINGS_PATH):
		problems.append("load_bindings() failed after atomic save: %s" % String(ib.last_error))
	var reloaded_has_u := false
	for ev in InputMap.action_get_events(&"action_undo"):
		if ev is InputEventKey and (ev as InputEventKey).physical_keycode == KEY_U:
			reloaded_has_u = true
	if not reloaded_has_u:
		problems.append("reloaded bindings did not restore action_undo -> KEY_U")
	ib.reset_to_defaults(true, TEMP_BINDINGS_PATH)
	var restored_z := false
	for ev in InputMap.action_get_events(&"action_undo"):
		if ev is InputEventKey and (ev as InputEventKey).physical_keycode == KEY_Z:
			restored_z = true
	if not restored_z:
		problems.append("reset_to_defaults() did not restore action_undo -> KEY_Z")

	if ib_owned:
		ib.free()
	_cleanup_temp()

	for p in problems:
		printerr("BINDING: ", p)
	if problems.is_empty():
		print("AUDIT_BINDINGS ok: %d actions, 0 problems" % actions.size())
		quit(0)
	else:
		printerr("AUDIT_BINDINGS FAIL: %d actions, %d problems" % [actions.size(), problems.size()])
		quit(1)
