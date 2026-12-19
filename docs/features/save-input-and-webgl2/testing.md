# Save, Input & WebGL2 Readiness: testing

**Updated:** 2026-12-19 · [Design](design.md) · [Implementation](implementation.md)

## Acceptance criteria

- [x] Binder, mid-run autosave, prefs, and SettingsStore pass clean round-trip, corrupted primary `.bak` recovery, `v1->v2` migration, `v999` primary + `.bak`-only future-version refusal, and `clear_active_run()` future-version guard with byte-for-byte file preservation (`tools/save_roundtrip_test.gd`, 48 assertions).
- [x] Mid-combat autosave restoration sanitizes transient locks, cooldowns, Vanguard HP, and deduplicates relic offers (`tests/run_core_tests.gd` Tests 22 & 25).
- [x] All 14 gameplay/UI `InputMap` actions have `physical_keycode` (`keycode=0`) + `device=-1` gamepad bindings, 0 conflicts, 0 raw `KEY_*` gameplay reads in `src/`, and `InputBindings` conflict detection, pre-mutation `PROTECTED_ACTION` swap guard, atomic save/load, reset, and `deadzone_radial` pass (`tools/audit_bindings.gd`).
- [x] All 10 `.gdshader` files pass GLES3 WebGL2 safety audit and compile with valid uniform reflection (`tests/compile_shaders.gd`).
- [x] Headless 600-frame active combat benchmark meets the 16.67 ms frame budget with `p95 = 3.338 ms` (`0/600` over budget) (`tools/frame_stats.gd`).
- [x] `anti_aliasing/quality/msaa_2d=0` is set in `project.godot`, Pause modal blocks `toggle_xray` leak, and 0 missing `BeVietnamPro` glyphs exist across `Loc.STRINGS`, `data/*.json`, and live UI (`tests/test_ui_layout.gd`).
- [x] SteamPipe VDF config and freshly exported `builds/windows/Shiftward.exe` pass strict validation with 0 errors and 0 warnings (`check_steam_build.py steam/app_build.vdf --strict`).
- [x] Freshly exported `builds/web/` passes every itch.io HTML5 limit with 0 stray `.import` files and 0 root-absolute URLs (`tools/check_itch_html5.py`).

## Regression risks

- Re-introducing raw `KEY_*` reads in `src/` — caught immediately by `tools/audit_bindings.gd`.
- Opening a save file with direct `FileAccess.WRITE` or bumping schema version without a migration — caught by `tools/save_roundtrip_test.gd`.
- Exporting builds without `builds/.gdignore` or leaving `.import` files under `builds/web/` — caught by `tools/check_itch_html5.py` and `check_steam_build.py --strict`.

## History

- 2026-12-19: All save, input, shader, performance, SteamPipe, and itch.io HTML5 checks verified.
