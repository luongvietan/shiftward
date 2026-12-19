extends Node
## Autoload InputBindings: Named-action rebinding, physical-keycode conflict detection,
## atomic `user://input_bindings.json` persistence, reset-to-defaults, and radial stick deadzone.
## Strictly zero Godot Object serialization; 100% WebGL2 & Steam Deck safe.

const BINDINGS_PATH: String = "user://input_bindings.json"
const BINDINGS_VERSION: int = 1
const PROTECTED_ACTIONS: Array[StringName] = [&"pause_menu"]

const GAMEPLAY_ACTIONS: Array[StringName] = [
	&"toggle_xray",
	&"toggle_binder",
	&"toggle_guide",
	&"pause_menu",
	&"wave_start_or_pause",
	&"speed_1x",
	&"speed_2x",
	&"speed_3x",
	&"speed_toggle",
	&"action_undo",
	&"action_mulligan",
	&"target_mode_cycle",
	&"cycle_legend",
	&"recall_or_flip",
	&"camera_zoom_in",
	&"camera_zoom_out",
	&"camera_zoom_reset",
	&"camera_toggle_pitch",
]

var last_error: String = ""


func _ready() -> void:
	if DisplayServer.get_name() != "headless":
		load_bindings()


static func deadzone_radial(raw: Vector2, inner: float = 0.2, outer: float = 1.0, curve: float = 1.0) -> Vector2:
	if not (is_finite(raw.x) and is_finite(raw.y) and is_finite(inner) and is_finite(outer) and is_finite(curve)):
		return Vector2.ZERO
	if inner < 0.0 or outer <= inner or outer > 1.0 or curve <= 0.0:
		push_error("deadzone_radial requires 0 <= inner < outer <= 1 and curve > 0.")
		return Vector2.ZERO
	var mag := raw.length()
	if mag <= inner + 1e-6:
		return Vector2.ZERO
	var scaled := clampf((mag - inner) / (outer - inner), 0.0, 1.0)
	return (raw / mag) * pow(scaled, curve)


static func to_physical_binding(e: InputEvent) -> InputEvent:
	if e == null:
		return null
	if e is InputEventKey:
		var src := e as InputEventKey
		var k := InputEventKey.new()
		k.device = -1
		k.keycode = KEY_NONE
		k.physical_keycode = src.physical_keycode if src.physical_keycode != KEY_NONE else src.keycode
		k.alt_pressed = src.alt_pressed
		k.ctrl_pressed = src.ctrl_pressed
		k.shift_pressed = src.shift_pressed
		k.meta_pressed = src.meta_pressed
		return k
	if e is InputEventJoypadButton:
		var jb := (e as InputEventJoypadButton).duplicate() as InputEventJoypadButton
		jb.device = -1
		jb.pressed = false
		return jb
	if e is InputEventJoypadMotion:
		var jm := (e as InputEventJoypadMotion).duplicate() as InputEventJoypadMotion
		jm.device = -1
		jm.axis_value = signf(jm.axis_value)
		return jm
	if e is InputEventMouseButton:
		var mb := (e as InputEventMouseButton).duplicate() as InputEventMouseButton
		mb.device = -1
		mb.pressed = false
		return mb
	return null


func find_conflict(action: StringName, candidate: InputEvent) -> StringName:
	var bound := to_physical_binding(candidate)
	if bound == null:
		return &""
	for other in InputMap.get_actions():
		if other == action or String(other).begins_with("ui_"):
			continue
		for existing in InputMap.action_get_events(other):
			if existing.is_match(bound, true):
				return other
	return &""


func rebind(
	action: StringName,
	captured: InputEvent,
	allow_swap: bool = false,
	persist: bool = true,
	custom_path: String = ""
) -> Dictionary:
	if not InputMap.has_action(action):
		return { "ok": false, "conflict_action": &"", "swapped": false, "reason": "UNKNOWN_ACTION" }
	var bound := to_physical_binding(captured)
	if bound == null:
		return { "ok": false, "conflict_action": &"", "swapped": false, "reason": "INVALID_EVENT" }

	var conflict := find_conflict(action, bound)
	if conflict != &"" and not allow_swap:
		return { "ok": false, "conflict_action": conflict, "swapped": false, "reason": "CONFLICT" }

	var old_matching: Array[InputEvent] = []
	for old_ev in InputMap.action_get_events(action):
		if old_ev.get_class() == bound.get_class():
			old_matching.append(old_ev)

	# Pre-validate PROTECTED_ACTIONS BEFORE mutating InputMap so a protected action
	# can never be stripped of its last binding of the swapped input class (e.g. KEY_ESCAPE on pause_menu)!
	if conflict != &"" and allow_swap and PROTECTED_ACTIONS.has(conflict):
		var remaining_same_class := 0
		for ce in InputMap.action_get_events(conflict):
			if ce.get_class() == bound.get_class() and not ce.is_match(bound, true):
				remaining_same_class += 1
		if old_matching.is_empty() and remaining_same_class == 0:
			return { "ok": false, "conflict_action": conflict, "swapped": false, "reason": "PROTECTED_ACTION" }

	var swapped := false
	if conflict != &"" and allow_swap:
		for ce in InputMap.action_get_events(conflict):
			if ce.is_match(bound, true):
				InputMap.action_erase_event(conflict, ce)
		if not old_matching.is_empty():
			InputMap.action_add_event(conflict, old_matching[0].duplicate())
			swapped = true

	for old_ev in old_matching:
		InputMap.action_erase_event(action, old_ev)
	InputMap.action_add_event(action, bound)

	if persist:
		save_bindings(custom_path)
	return { "ok": true, "conflict_action": conflict, "swapped": swapped, "reason": "" }


static func _serialize_event(ev: InputEvent) -> Dictionary:
	if ev is InputEventKey:
		var k := ev as InputEventKey
		var phys := int(k.physical_keycode) if k.physical_keycode != KEY_NONE else int(k.keycode)
		return {
			"type": "key",
			"physical_keycode": phys,
			"alt": k.alt_pressed,
			"ctrl": k.ctrl_pressed,
			"shift": k.shift_pressed,
			"meta": k.meta_pressed,
		}
	if ev is InputEventJoypadButton:
		var jb := ev as InputEventJoypadButton
		return { "type": "joy_button", "button_index": int(jb.button_index) }
	if ev is InputEventJoypadMotion:
		var jm := ev as InputEventJoypadMotion
		return { "type": "joy_axis", "axis": int(jm.axis), "axis_value": signf(jm.axis_value) }
	if ev is InputEventMouseButton:
		var mb := ev as InputEventMouseButton
		return { "type": "mouse_button", "button_index": int(mb.button_index) }
	return {}


static func _deserialize_event(d: Dictionary) -> InputEvent:
	var t := String(d.get("type", ""))
	match t:
		"key":
			var phys := int(d.get("physical_keycode", 0))
			if phys <= 0:
				return null
			var k := InputEventKey.new()
			k.device = -1
			k.keycode = KEY_NONE
			k.physical_keycode = phys as Key
			k.alt_pressed = bool(d.get("alt", false))
			k.ctrl_pressed = bool(d.get("ctrl", false))
			k.shift_pressed = bool(d.get("shift", false))
			k.meta_pressed = bool(d.get("meta", false))
			return k
		"joy_button":
			var jb := InputEventJoypadButton.new()
			jb.device = -1
			jb.button_index = int(d.get("button_index", 0)) as JoyButton
			return jb
		"joy_axis":
			var jm := InputEventJoypadMotion.new()
			jm.device = -1
			jm.axis = int(d.get("axis", 0)) as JoyAxis
			jm.axis_value = signf(float(d.get("axis_value", 1.0)))
			return jm
		"mouse_button":
			var mb := InputEventMouseButton.new()
			mb.device = -1
			mb.button_index = int(d.get("button_index", 1)) as MouseButton
			return mb
	return null


func save_bindings(custom_path: String = "") -> bool:
	var path := custom_path if custom_path != "" else BINDINGS_PATH
	var actions_map := {}
	for action in InputMap.get_actions():
		var name_str := String(action)
		if name_str.begins_with("ui_"):
			continue
		var ev_list: Array = []
		for ev in InputMap.action_get_events(action):
			var sd := _serialize_event(ev)
			if not sd.is_empty():
				ev_list.append(sd)
		actions_map[name_str] = ev_list
	var payload := {
		"version": BINDINGS_VERSION,
		"actions": actions_map,
	}
	return BinderStore.save_json_atomic(path, payload, "\t", BINDINGS_VERSION) == OK


func load_bindings(custom_path: String = "") -> bool:
	var path := custom_path if custom_path != "" else BINDINGS_PATH
	last_error = ""
	var res := BinderStore.load_json_safe(path, BINDINGS_VERSION)
	if not bool(res["ok"]):
		last_error = String(res["error"])
		return false
	var data: Dictionary = res["data"]
	var actions_raw: Variant = data.get("actions", {})
	if typeof(actions_raw) != TYPE_DICTIONARY:
		last_error = "BAD_SCHEMA"
		return false
	var actions_dict: Dictionary = actions_raw
	for name_key in actions_dict.keys():
		var action := StringName(String(name_key))
		if String(action).begins_with("ui_") or not InputMap.has_action(action):
			continue
		var ev_raw: Variant = actions_dict[name_key]
		if typeof(ev_raw) != TYPE_ARRAY:
			continue
		var rebuilt: Array[InputEvent] = []
		for item in ev_raw:
			if typeof(item) == TYPE_DICTIONARY:
				var ev := _deserialize_event(item as Dictionary)
				if ev != null:
					rebuilt.append(ev)
		if rebuilt.is_empty() and PROTECTED_ACTIONS.has(action):
			continue
		if not rebuilt.is_empty():
			InputMap.action_erase_events(action)
			for ev in rebuilt:
				InputMap.action_add_event(action, ev)
	return true


func reset_to_defaults(persist: bool = true, custom_path: String = "") -> void:
	InputMap.load_from_project_settings()
	if persist:
		var path := custom_path if custom_path != "" else BINDINGS_PATH
		for ext: String in ["", ".bak", ".tmp"]:
			var fp: String = path + ext
			if FileAccess.file_exists(fp):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(fp))


func get_action_key_label(action: StringName) -> String:
	if not InputMap.has_action(action):
		return ""
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey:
			var k := ev as InputEventKey
			var phys := k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode
			if DisplayServer.get_name() != "headless":
				var lbl_code := DisplayServer.keyboard_get_label_from_physical(phys)
				if lbl_code != KEY_NONE:
					return OS.get_keycode_string(lbl_code)
			return OS.get_keycode_string(phys)
	return ""
