# Save, Input & WebGL2 Readiness: implementation

**Updated:** 2026-12-19 · [Design](design.md) · [Testing](testing.md) · [Architecture](../../ARCHITECTURE.md)

## Approach

Persistence logic is centralized in pure static helpers on `BinderStore` (`save_json_atomic`, `load_json_safe`, `migrate_binder_dict`, `migrate_prefs_dict`) plus `SimEngine.migrate_run_state()` so `src/core/` stays 100% Node/SceneTree-free while Desktop and WebGL2 share identical crash recovery and version guards. Input uses Godot's native `InputMap` (`project.godot` `[input]`) paired with autoload `InputBindings` (`src/input/input_bindings.gd`). Frame-time overhead was cut from `~17 ms` to `1.710 ms avg / 2.165 ms p95` by quantizing `BoardDiorama`'s `_PhysicalVfxBucket` depth bands (`step=20`) with dirty redraw gating, caching `CardWidget` `StyleBoxFlat`s and static shader params, caching `VoxelStackNode` uniform state, and dirty-gating `MainGame._refresh_all_hud()` `RichTextLabel` rebuilds.

## Code map

| File / module | Role in this feature |
|---|---|
| `src/core/binder_store.gd`, `src/core/settings_store.gd` | Atomic `.tmp`/`.bak` IO, `v1->v2` migrations, primary + `.bak` `FUTURE_VERSION` write/delete-lock (`clear_active_run()` guarded) for Binder, Autosave, Prefs & Settings |
| `src/core/sim_engine.gd` | `RUN_SAVE_VERSION = 2` and `migrate_run_state()` (`v1->v2` + future refusal) |
| `src/autoloads/telemetry_logger.gd` | Versioned (`version=1`) atomic telemetry writer via `BinderStore.save_json_atomic()` |
| `src/input/input_bindings.gd` | `InputBindings` autoload: conflict detection, pre-mutation `PROTECTED_ACTION` swap guard, `user://input_bindings.json` atomic IO, reset, `deadzone_radial()` |
| `project.godot` | `msaa_2d=0`, `InputBindings` autoload, 14 named `[input]` actions (`physical_keycode` + `device=-1` gamepad) |
| `src/view/main_game.gd` | Named action `_input()` with `set_input_as_handled()`, exponential camera zoom/hand smoothing, bounds-clamped pan + additive shake, `_vignette_mat` `reduce_flashing` wiring, HUD dirty-caching, user prefs load/save |
| `src/view/board_diorama.gd`, `juice_controller.gd`, `voxel_stack_node.gd`, `src/ui/card_widget.gd` | Exponential smoothing, VFX bucket quantization/dirty redraw, damage popup coalescing (`MAX_DAMAGE_POPUPS = 10`) & spawn-badge avoidance, cached `StyleBoxFlat`s (`_sb_back`) & expanded `hud_sig` |
| `src/shaders/*.gdshader` (10 files) | GLES3 WebGL2 safety fixes (13 inverted `smoothstep` calls fixed, `normalize()` & denominator guards) |
| `steam/app_build.vdf`, `steam/depot_win.vdf`, `steam/STEAM_RELEASE_CHECKLIST.md` | SteamPipe preview build config (AppID `480000`, DepotID `480001`) + accurate AI disclosure checklist |
| `.itch.toml`, `tools/publish_itch.ps1`, `tools/check_itch_html5.py`, `export_presets.cfg` | itch.io launch manifest, butler push script, HTML5 limit checker, clean `.pck` export filters |

## Data and config

- **Config files:** `project.godot`, `export_presets.cfg`, `.itch.toml`, `steam/app_build.vdf`, `steam/depot_win.vdf`.
- **Persistence:** `user://shiftward_binder.json` (v2), `user://shiftward_autosave.json` (v2), `user://shiftward_prefs.json` (v2), `user://input_bindings.json` (v1), `user://shiftward_telemetry.json` (v1).

## Deviations from design

None — every persistence, input, shader, performance, and packaging invariant matches `design.md`.

## History

- 2026-12-19: Implemented across `src/core/`, `src/input/`, `src/shaders/`, `src/ui/`, `src/view/`, `steam/`, `tools/`, and `project.godot`.
