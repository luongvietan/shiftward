extends SceneTree
## Headless Save-Systems Round-Trip, Atomic .bak Recovery, v1->v2 Migration & Future-Version Guard Test.
## Run: godot --headless --path . --script res://tools/save_roundtrip_test.gd

const DataRegistryScript = preload("res://src/autoloads/data_registry.gd")

const BINDER_P := "user://_qa_rt_binder.json"
const AUTOSAVE_P := "user://_qa_rt_autosave.json"
const PREFS_P := "user://_qa_rt_prefs.json"
const SETTINGS_P := "user://_qa_rt_settings.json"

var passed: int = 0
var failed: int = 0


func _check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		printerr("[SAVE_TEST FAIL] ", msg)


func _cleanup_paths(paths: Array[String]) -> void:
	for p in paths:
		for ext: String in ["", ".bak", ".tmp"]:
			var fp: String = p + ext
			if FileAccess.file_exists(fp):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(fp))


func _initialize() -> void:
	var all_paths: Array[String] = [BINDER_P, AUTOSAVE_P, PREFS_P, SETTINGS_P]
	_cleanup_paths(all_paths)
	var data: Dictionary = DataRegistryScript.load_bundle_static()

	# ------------------------------------------------------------------
	# 1. CLEAN ROUND-TRIP: Binder + Mid-Run Autosave + Prefs
	# ------------------------------------------------------------------
	var bs := BinderStore.new(BINDER_P, AUTOSAVE_P, PREFS_P)
	bs.engrave_heirloom("L02", "VOLTAIC", 30, 22, 18500.0, "002/006")
	bs.evaluate_milestones({ "overclock_triggers": 2, "heirloom_engraved": true })
	_check(bs.save_to_disk(), "Binder second save_to_disk() must succeed and create .bak")
	_check(FileAccess.file_exists(BINDER_P) and FileAccess.file_exists(BINDER_P + ".bak"), "Atomic save must keep .bak after second write")

	var bs_reload := BinderStore.new(BINDER_P, AUTOSAVE_P, PREFS_P)
	_check(bs_reload.wins == 1 and bs_reload.heirlooms.size() == 1 and bs_reload.has_milestone("M01_FIRST_OVERCLOCK"), "Binder round-trip must preserve wins, heirlooms, and milestones")
	var raw_binder := BinderStore.load_json_safe(BINDER_P, BinderStore.BINDER_VERSION)
	_check(bool(raw_binder["ok"]) and raw_binder["data"].get("version") is int and int(raw_binder["data"]["version"]) == BinderStore.BINDER_VERSION, "Binder file must have integer version == BINDER_VERSION")

	var sim_a := SimEngine.new()
	sim_a.init_with_data(data, 424242, bs_reload, 2)
	sim_a.wave_index = 4
	sim_a.gold = 215
	sim_a.core_hp = 9
	sim_a.relics = ["R01", "R05"]
	var run_v2_a := sim_a.serialize_run_state()
	_check(run_v2_a.get("version") is int and int(run_v2_a["version"]) == SimEngine.RUN_SAVE_VERSION, "serialize_run_state() must stamp integer RUN_SAVE_VERSION")
	_check(bs_reload.save_active_run(run_v2_a), "First save_active_run() must succeed")

	sim_a.gold = 330
	sim_a.core_hp = 8
	var run_v2_b := sim_a.serialize_run_state()
	_check(bs_reload.save_active_run(run_v2_b), "Second save_active_run() must succeed (first becomes .bak)")

	var loaded_run := bs_reload.load_active_run()
	_check(not loaded_run.is_empty() and loaded_run.get("version") is int and int(loaded_run["gold"]) == 330 and int(loaded_run["core_hp"]) == 8, "Mid-run autosave round-trip must preserve gold=330 and core_hp=8")
	var sim_restored := SimEngine.new()
	_check(sim_restored.restore_run_state(loaded_run, data, bs_reload) and sim_restored.gold == 330 and sim_restored.hazard_level == 2 and sim_restored.has_relic("R05"), "SimEngine.restore_run_state() must restore mid-run autosave cleanly")

	var p1 := { "lang": "EN", "bgm_slider": 0.45, "sfx_slider": 0.80, "muted": false, "shake_enabled": true, "shake_strength": 0.5, "reduce_flashing": true, "slowmo_setting": 1 }
	var p2 := { "lang": "VI", "bgm_slider": 0.75, "sfx_slider": 0.60, "muted": true, "shake_enabled": false, "shake_strength": 0.0, "reduce_flashing": false, "slowmo_setting": 2 }
	_check(bs_reload.save_prefs(p1), "First save_prefs() must succeed")
	_check(bs_reload.save_prefs(p2), "Second save_prefs() must succeed (p1 becomes .bak)")
	var lp := bs_reload.load_prefs()
	_check(lp.get("version") is int and int(lp["version"]) == BinderStore.PREFS_VERSION and String(lp["lang"]) == "VI" and is_equal_approx(float(lp["bgm_slider"]), 0.75) and bool(lp["muted"]) and int(lp["slowmo_setting"]) == 2, "Prefs round-trip must preserve all fields cleanly")

	# ------------------------------------------------------------------
	# 2. CORRUPTED PRIMARY JSON -> AUTOMATIC FALLBACK TO .bak
	# ------------------------------------------------------------------
	# Truncate binder primary -> must fall back to .bak!
	var fb := FileAccess.open(BINDER_P, FileAccess.WRITE)
	fb.store_string("{\"version\": 2, \"wins\": 99, \"heir")
	fb.close()
	var bs_bak := BinderStore.new(BINDER_P, AUTOSAVE_P, PREFS_P)
	_check(bs_bak.last_load_source == "backup" and bs_bak.wins == 1 and bs_bak.heirlooms.size() == 1, "Corrupted binder primary must fall back to .bak cleanly (src=%s, wins=%d)" % [bs_bak.last_load_source, bs_bak.wins])

	# Truncate autosave primary -> must fall back to first save (gold=215, core_hp=9)!
	var fa := FileAccess.open(AUTOSAVE_P, FileAccess.WRITE)
	fa.store_string("{corrupt truncated json")
	fa.close()
	var run_bak := bs_bak.load_active_run()
	_check(bs_bak.last_autosave_source == "backup" and int(run_bak.get("gold", -1)) == 215 and int(run_bak.get("core_hp", -1)) == 9, "Corrupted autosave primary must fall back to .bak (gold=215, got %s)" % str(run_bak.get("gold", -1)))

	# Truncate prefs primary -> must fall back to p1 (lang=EN, bgm=0.45, reduce_flashing=true)!
	var fp := FileAccess.open(PREFS_P, FileAccess.WRITE)
	fp.store_string("{\"version\": 2, \"lang\": ")
	fp.close()
	var prefs_bak := bs_bak.load_prefs()
	_check(bs_bak.last_prefs_source == "backup" and String(prefs_bak.get("lang", "")) == "EN" and is_equal_approx(float(prefs_bak.get("bgm_slider", -1.0)), 0.45) and bool(prefs_bak.get("reduce_flashing", false)), "Corrupted prefs primary must fall back to .bak (lang=EN, bgm=0.45)")

	# ------------------------------------------------------------------
	# 3. v1 -> current (v2) MIGRATION CHAIN: Binder + Autosave + Prefs
	# ------------------------------------------------------------------
	_cleanup_paths(all_paths)

	# Legacy v1 Binder (no career, no milestones)
	var f_b1 := FileAccess.open(BINDER_P, FileAccess.WRITE)
	f_b1.store_string(JSON.stringify({
		"version": 1,
		"wins": 3,
		"unlocked": { "L01": { "owned": true, "copies": 2, "best_finish": 3, "seals": ["BULWARK"] } },
	}))
	f_b1.close()
	var bs_mig := BinderStore.new(BINDER_P, AUTOSAVE_P, PREFS_P)
	_check(bs_mig.wins == 3 and int(bs_mig.career.get("victories", 0)) == 3 and bs_mig.count_owned() == 6 and bs_mig.get_best_finish("L01") == 3, "Binder v1->v2 migration must preserve wins=3, lift career.victories=3, and keep all 6 Legends owned")

	# Legacy v1 Mid-Run Autosave (version=1, missing hazard_level/endless_mode/relics)
	var v1_run := sim_a.serialize_run_state()
	v1_run["version"] = 1
	v1_run.erase("hazard_level")
	v1_run.erase("endless_mode")
	v1_run.erase("relics")
	v1_run.erase("r05_used_this_wave")
	var f_a1 := FileAccess.open(AUTOSAVE_P, FileAccess.WRITE)
	f_a1.store_string(JSON.stringify(v1_run))
	f_a1.close()
	var loaded_v1_run := bs_mig.load_active_run()
	_check(int(loaded_v1_run.get("version", 0)) == SimEngine.RUN_SAVE_VERSION and int(loaded_v1_run.get("hazard_level", -1)) == 0 and not bool(loaded_v1_run.get("endless_mode", true)), "Autosave v1->v2 migration must upgrade version to 2 and fill default hazard/endless/relics")
	var sim_v1 := SimEngine.new()
	_check(sim_v1.restore_run_state(loaded_v1_run, data, bs_mig), "SimEngine.restore_run_state() must restore migrated v1 save cleanly")

	# Legacy v1 Prefs (version=1, shake_enabled=false, no shake_strength / reduce_flashing)
	var f_p1 := FileAccess.open(PREFS_P, FileAccess.WRITE)
	f_p1.store_string(JSON.stringify({ "version": 1, "lang": "EN", "shake_enabled": false }))
	f_p1.close()
	var loaded_v1_prefs := bs_mig.load_prefs()
	_check(int(loaded_v1_prefs.get("version", 0)) == BinderStore.PREFS_VERSION and String(loaded_v1_prefs.get("lang", "")) == "EN" and is_equal_approx(float(loaded_v1_prefs.get("shake_strength", -1.0)), 0.0) and not bool(loaded_v1_prefs.get("reduce_flashing", true)), "Prefs v1->v2 migration must derive shake_strength=0.0 from shake_enabled=false and fill defaults")

	# ------------------------------------------------------------------
	# 4. FUTURE-VERSION REFUSAL (v999) — ZERO BYTE-FOR-BYTE OVERWRITE!
	# ------------------------------------------------------------------
	_cleanup_paths(all_paths)

	var fut_binder_raw := "{\"version\":999,\"wins\":42,\"future_field\":\"do_not_touch\"}"
	var fb999 := FileAccess.open(BINDER_P, FileAccess.WRITE)
	fb999.store_string(fut_binder_raw)
	fb999.close()
	var bs_fut := BinderStore.new(BINDER_P, AUTOSAVE_P, PREFS_P)
	_check(bs_fut.last_load_error == "FUTURE_VERSION" and bs_fut.save_locked_future_version, "Binder v999 must be explicitly refused with FUTURE_VERSION")
	_check(not bs_fut.save_to_disk(), "save_to_disk() must refuse to overwrite a v999 Binder file")
	_check(FileAccess.get_file_as_string(BINDER_P) == fut_binder_raw, "v999 Binder file must remain byte-for-byte identical on disk!")

	var fut_auto_raw := "{\"version\":999,\"wave_index\":99,\"future_mode\":true}"
	var fa999 := FileAccess.open(AUTOSAVE_P, FileAccess.WRITE)
	fa999.store_string(fut_auto_raw)
	fa999.close()
	var loaded_fut_auto := bs_fut.load_active_run()
	_check(loaded_fut_auto.is_empty() and bs_fut.last_autosave_error == "FUTURE_VERSION", "Autosave v999 must be explicitly refused with FUTURE_VERSION")
	_check(not bs_fut.save_active_run(run_v2_a), "save_active_run() must refuse to overwrite a v999 Autosave file")
	_check(not bs_fut.clear_active_run(), "clear_active_run() must refuse to delete a v999 Autosave file")
	_check(FileAccess.file_exists(AUTOSAVE_P) and FileAccess.get_file_as_string(AUTOSAVE_P) == fut_auto_raw, "v999 Autosave file must remain byte-for-byte identical on disk after save/clear attempts!")

	var fut_prefs_raw := "{\"version\":999,\"lang\":\"JP\",\"hdr\":true}"
	var fp999 := FileAccess.open(PREFS_P, FileAccess.WRITE)
	fp999.store_string(fut_prefs_raw)
	fp999.close()
	var loaded_fut_prefs := bs_fut.load_prefs()
	_check(loaded_fut_prefs.is_empty() and bs_fut.last_prefs_error == "FUTURE_VERSION", "Prefs v999 must be explicitly refused with FUTURE_VERSION")
	_check(not bs_fut.save_prefs(p1), "save_prefs() must refuse to overwrite a v999 Prefs file")
	_check(FileAccess.get_file_as_string(PREFS_P) == fut_prefs_raw, "v999 Prefs file must remain byte-for-byte identical on disk!")

	# ------------------------------------------------------------------
	# 5. SettingsStore atomic round-trip, .bak recovery, v1->v2 & v999 guard
	# ------------------------------------------------------------------
	var ss := SettingsStore.new(SETTINGS_P, false)
	ss.lang = "EN"
	ss.bgm_volume = 0.55
	ss.reduce_flashing = true
	_check(ss.save_to_disk(), "SettingsStore first atomic save must succeed")
	ss.bgm_volume = 0.25
	_check(ss.save_to_disk(), "SettingsStore second atomic save must succeed (creates .bak)")
	var ss_re := SettingsStore.new(SETTINGS_P, true)
	_check(ss_re.lang == "EN" and is_equal_approx(ss_re.bgm_volume, 0.25) and ss_re.reduce_flashing, "SettingsStore round-trip must preserve lang, bgm_volume=0.25, reduce_flashing")
	var fs_cor := FileAccess.open(SETTINGS_P, FileAccess.WRITE)
	fs_cor.store_string("{broken settings")
	fs_cor.close()
	var ss_bak := SettingsStore.new(SETTINGS_P, true)
	_check(ss_bak.last_load_source == "backup" and is_equal_approx(ss_bak.bgm_volume, 0.55), "SettingsStore corrupted primary must fall back to .bak (bgm=0.55)")
	_cleanup_paths([SETTINGS_P])
	var fs_v1 := FileAccess.open(SETTINGS_P, FileAccess.WRITE)
	fs_v1.store_string(JSON.stringify({ "version": 1, "lang": "EN", "shake_enabled": false }))
	fs_v1.close()
	var ss_v1 := SettingsStore.new(SETTINGS_P, true)
	_check(ss_v1.lang == "EN" and is_equal_approx(ss_v1.shake_strength, 0.0) and not ss_v1.reduce_camera_motion, "SettingsStore v1->v2 migration must derive shake_strength=0.0")
	var fut_ss_raw := "{\"version\":999,\"lang\":\"EN\",\"future\":1}"
	var fs_999 := FileAccess.open(SETTINGS_P, FileAccess.WRITE)
	fs_999.store_string(fut_ss_raw)
	fs_999.close()
	var ss_fut := SettingsStore.new(SETTINGS_P, true)
	_check(ss_fut.last_load_error == "FUTURE_VERSION" and ss_fut.save_locked_future_version and not ss_fut.save_to_disk(), "SettingsStore v999 must be refused and write-locked")
	_check(FileAccess.get_file_as_string(SETTINGS_P) == fut_ss_raw, "SettingsStore v999 file must remain byte-for-byte identical on disk!")

	# ------------------------------------------------------------------
	# 6. .bak-ONLY FUTURE-VERSION (v999) PROTECTION (no primary file)
	# ------------------------------------------------------------------
	_cleanup_paths(all_paths)

	var fb_bak999 := FileAccess.open(BINDER_P + ".bak", FileAccess.WRITE)
	fb_bak999.store_string(fut_binder_raw)
	fb_bak999.close()
	var bs_bak999 := BinderStore.new(BINDER_P, AUTOSAVE_P, PREFS_P)
	_check(bs_bak999.last_load_error == "FUTURE_VERSION" and bs_bak999.save_locked_future_version, ".bak-only v999 Binder must be refused with FUTURE_VERSION")
	_check(not bs_bak999.save_to_disk(), "save_to_disk() must refuse to clobber a .bak-only v999 Binder")
	_check(not FileAccess.file_exists(BINDER_P) and FileAccess.get_file_as_string(BINDER_P + ".bak") == fut_binder_raw, ".bak-only v999 Binder must remain byte-for-byte intact!")

	var fa_bak999 := FileAccess.open(AUTOSAVE_P + ".bak", FileAccess.WRITE)
	fa_bak999.store_string(fut_auto_raw)
	fa_bak999.close()
	_check(bs_bak999.load_active_run().is_empty() and bs_bak999.last_autosave_error == "FUTURE_VERSION", ".bak-only v999 Autosave must be refused with FUTURE_VERSION")
	_check(not bs_bak999.save_active_run(run_v2_a), "save_active_run() must refuse to clobber a .bak-only v999 Autosave")
	_check(not bs_bak999.clear_active_run(), "clear_active_run() must refuse to delete a .bak-only v999 Autosave")
	_check(not FileAccess.file_exists(AUTOSAVE_P) and FileAccess.get_file_as_string(AUTOSAVE_P + ".bak") == fut_auto_raw, ".bak-only v999 Autosave must remain byte-for-byte intact!")

	var fp_bak999 := FileAccess.open(PREFS_P + ".bak", FileAccess.WRITE)
	fp_bak999.store_string(fut_prefs_raw)
	fp_bak999.close()
	_check(bs_bak999.load_prefs().is_empty() and bs_bak999.last_prefs_error == "FUTURE_VERSION", ".bak-only v999 Prefs must be refused with FUTURE_VERSION")
	_check(not bs_bak999.save_prefs(p1), "save_prefs() must refuse to clobber a .bak-only v999 Prefs")
	_check(not FileAccess.file_exists(PREFS_P) and FileAccess.get_file_as_string(PREFS_P + ".bak") == fut_prefs_raw, ".bak-only v999 Prefs must remain byte-for-byte intact!")

	var fs_bak999 := FileAccess.open(SETTINGS_P + ".bak", FileAccess.WRITE)
	fs_bak999.store_string(fut_ss_raw)
	fs_bak999.close()
	var ss_bak999 := SettingsStore.new(SETTINGS_P, true)
	_check(ss_bak999.last_load_error == "FUTURE_VERSION" and ss_bak999.save_locked_future_version and not ss_bak999.save_to_disk(), ".bak-only v999 SettingsStore must be refused and write-locked")
	_check(not FileAccess.file_exists(SETTINGS_P) and FileAccess.get_file_as_string(SETTINGS_P + ".bak") == fut_ss_raw, ".bak-only v999 SettingsStore must remain byte-for-byte intact!")

	_cleanup_paths(all_paths)
	if failed == 0:
		print("SAVE_ROUNDTRIP ok (%d assertions passed)" % passed)
		quit(0)
	else:
		printerr("SAVE_ROUNDTRIP FAIL (%d passed, %d failed)" % [passed, failed])
		quit(1)
