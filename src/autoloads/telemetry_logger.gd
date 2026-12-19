extends Node
## Local opt-in playtest telemetry recorder (7_DAY_PROTOTYPE.md Section 3 Day 5 metrics).
## Tracks session runs, voluntary replay count, Shift/Build ratio, time_to_first_shift, etc.

var session_start_msec: int = 0
var total_runs: int = 0
var run_history: Array[Dictionary] = []


func _ready() -> void:
	session_start_msec = Time.get_ticks_msec()


func record_run_end(sim_telemetry: Dictionary) -> String:
	total_runs += 1
	var entry := sim_telemetry.duplicate(true)
	entry["run_number"] = total_runs
	entry["session_duration_sec"] = roundf(float(Time.get_ticks_msec() - session_start_msec) / 1000.0 * 10.0) / 10.0
	entry["timestamp_utc"] = Time.get_datetime_string_from_system(true)
	var b := int(entry.get("build_uses", 0))
	var s := int(entry.get("shift_uses", 0))
	entry["shift_ratio_pct"] = roundf(float(s) / float(maxi(1, b + s)) * 1000.0) / 10.0
	run_history.append(entry)

	# Write atomically to user://shiftward_telemetry.json (graceful on WebGL2 IndexedDB & Windows)
	var payload := {
		"version": 1,
		"game": "SHIFTWARD_v0.4",
		"total_runs": total_runs,
		"session_duration_sec": entry["session_duration_sec"],
		"runs": run_history,
	}
	var json_str := JSON.stringify(payload, "\t")
	BinderStore.save_json_atomic("user://shiftward_telemetry.json", payload, "\t", 1)
	return json_str
