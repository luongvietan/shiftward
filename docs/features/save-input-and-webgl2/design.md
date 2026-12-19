# Save, Input & WebGL2 Readiness

**Status:** implemented · **Updated:** 2026-12-19 · [GDD](../../GDD.md) · [Implementation](implementation.md) · [Testing](testing.md)

Hardens SHIFTWARD for commercial Steam Windows and itch.io HTML5 WebGL2 release across persistence, named input & rebinding, GLES3 shader safety, camera smoothing, steady-state 60 FPS frame budgets, and automated store packaging checks. Serves Pillars 3 (*Deterministic Tactical Clarity*) and 4 (*Tactile Collector Craft Without Monetization*).

## Rules

1. **Crash-Safe Atomic Versioned Saves:** Every persistent file (`user://shiftward_binder.json`, `user://shiftward_autosave.json`, `user://shiftward_prefs.json`, `user://input_bindings.json`, `user://shiftward_telemetry.json`) stores plain JSON data (zero Godot Objects) with an integer `version` field and writes atomically via `.tmp` -> previous saved as `.bak` -> rename (with WebGL2 IndexedDB fallback).
2. **Migration & Future-Version Refusal:** Older saves migrate step-by-step (`v1 -> v2`) on load; corrupted primary files fall back automatically to `.bak`. Any file stamped with `version > CURRENT_VERSION` (e.g., `v999`) is explicitly refused (`FUTURE_VERSION`) and write-locked so the player's newer save file remains byte-for-byte intact on disk.
3. **Named Input Actions & Physical Rebinding:** All 14 gameplay/UI controls live in `project.godot` `[input]` with `physical_keycode` (`keycode=0`, layout-independent on AZERTY/QWERTZ) and `device=-1` gamepad bindings, with zero raw `KEY_*` reads in gameplay `src/`. `InputBindings` enforces conflict detection, optional swap, protected `pause_menu` unbind guard, atomic `user://input_bindings.json` persistence, reset-to-defaults, and radial stick deadzone (`deadzone_radial`).
4. **WebGL2 GLES3 & Font Safety:** `anti_aliasing/quality/msaa_2d=0` in `project.godot`; all 10 `.gdshader` files eliminate GLSL ES 3.00 undefined behavior (zero inverted `smoothstep(edge0 >= edge1)`, guarded `normalize()` and denominators); zero missing `BeVietnamPro` glyphs across `src/` and `data/`.
5. **Camera Smoothing & 60 FPS Frame Budget:** Camera zoom, vignette, diorama animations, and card fan transitions use frame-rate-independent `1.0 - exp(-rate * dt)` smoothing, zoom-aware pan bounds clamping, and strictly additive trauma shake. Steady-state 600-frame active combat headless benchmark must maintain `p95 <= 16.67 ms`.
6. **SteamPipe & itch.io Packaging Hygiene:** `builds/.gdignore` prevents Godot from importing export artifacts, zero stray `*.import` files exist under `builds/`, `steam/*` and `.itch.toml` are excluded from `.pck` exports, `steam/app_build.vdf` passes `check_steam_build.py --strict` with 0 errors/warnings, and `builds/web/` passes `tools/check_itch_html5.py`.

## Numbers

| Name | Value | Unit | Source / What to watch |
|---|---|---|---|
| Save schema versions (`Binder` / `Autosave` / `Prefs` / `Bindings`) | `2 / 2 / 2 / 1` | int | `BinderStore`, `SimEngine.RUN_SAVE_VERSION`, `InputBindings.BINDINGS_VERSION` |
| Named gameplay/UI `InputMap` actions | 14 | actions | `project.godot` `[input]` + `InputBindings.GAMEPLAY_ACTIONS` |
| `anti_aliasing/quality/msaa_2d` | `0` | mode | `project.godot` `[rendering]` (WebGL2 safe) |
| Headless 600-frame active combat benchmark | `avg 1.710 / p50 1.635 / p95 2.165 / p99 2.570 / max 2.736` | ms | `tools/frame_stats.gd` (`0/600` frames over `16.67 ms`) |
| GLSL ES 3.00 compiled shaders | 10 / 10 | shaders | `tests/compile_shaders.gd` |
| itch.io HTML5 limits | `<1000` files, `<500 MB` total, `<200 MB`/file, `<240` char path | caps | `tools/check_itch_html5.py` |

## Edge cases

- **Float32 vs Float64 deadzone boundary:** `InputBindings.deadzone_radial()` compares `raw.length() <= inner + 1e-6` so exact boundary inputs like `Vector2(0.2, 0.0)` cleanly return `Vector2.ZERO` despite `Vector2` float32 representation.
- **Headless prefs isolation:** `MainGame` skips reading/writing `user://shiftward_prefs.json` during headless automated UI runs so multi-viewport tests stay deterministic, while `tools/save_roundtrip_test.gd` exercises `BinderStore.save_prefs()`/`load_prefs()` directly on isolated temp paths.
- **Pause modal hotkey isolation:** Pressing `toggle_xray` (`V`) while Pause modal is open is blocked so X-Ray cannot leak behind Pause.

## History

- 2026-12-19: Full save-systems, input-systems, WebGL2 shader/glyph/MSAA, camera smoothing, frame-budget optimization, and Steam/itch release pass implemented.
