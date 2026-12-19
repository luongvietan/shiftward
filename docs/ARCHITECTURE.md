# SHIFTWARD — Architecture

**Updated:** 2026-12-19 · [GDD](GDD.md)

## 1. Stack

| | |
|---|---|
| Engine / framework | Godot 4.7.2 Stable (`GL Compatibility` / OpenGL 3.3 Desktop + HTML5 WebGL2) |
| Language | Pure Typed GDScript 2.0 + GLSL ES 3.00 (`canvas_item` shaders) |
| Data & build tooling | JSON data tables (`data/*.json`), Python 3.12 offline asset/validation scripts (`tools/`) |
| Target runtime | Windows x86_64 (1280x720 / 1280x800 Steam Deck / 1536x720 ultrawide) & WebGL2 browsers |
| Bundled fonts | `Be Vietnam Pro` Regular & Bold (`assets/fonts/`, SIL OFL 1.1, 459 shared VI/EN glyphs) |
| Hosting / distribution | Steam (`steam/app_build.vdf` + `depot_win.vdf`) & itch.io (`.itch.toml` + `tools/publish_itch.ps1`) |

## 2. Structure

```
Boot (Autoloads: Loc, DataRegistry, AudioManager, TelemetryLogger, InputBindings)
  └─> MainGame (src/view/main_game.tscn)
        ├─ PixelWorldViewport (426x240 SubViewport, Nearest-Neighbor 3x upscale)
        │    └─ BoardDiorama (HighlandMeadow shader + VoxelStackNode pool + PhysicalVfxBuckets + ForegroundOverlay)
        ├─ WorldFxLayer (CanvasLayer 4: ScreenTacticalOverlay + JuiceController)
        ├─ VignetteLayer (CanvasLayer 5: TacticalVignette shader)
        ├─ HudLayer (CanvasLayer 10: TopBar, Sidebars, LegendActionPill, BottomDock, CardWidget hand)
        ├─ CutInLayer (CanvasLayer 15: 0.45s OverclockCutIn)
        └─ OverlayLayer (CanvasLayer 20: Title / Pause / Guide / Binder / Inspector / Booster / Relic / End)
```

`MainGame._process(delta)` steps the deterministic simulation inside `SimEngine` at a fixed `SimEngine.FIXED_DT = 1/30 s` accumulator (capped at 8 substeps/frame), drains typed event dictionaries (`sim.drain_events()`), and drives visual/audio feedback cleanly downstream.

## 3. Module map

| Module / folder | Responsibility | Used by features |
|---|---|---|
| `src/core/sim_engine.gd` | Deterministic run state, combat step, Relics, Hazard 0–III, Endless, run serialization/migration | [slab-shift-and-wave-economy](features/slab-shift-and-wave-economy/implementation.md), [save-input-and-webgl2](features/save-input-and-webgl2/implementation.md) |
| `src/core/board_6x6.gd`, `bfs_path_validator.gd`, `slab_shift_engine.gd`, `overclock_solver.gd`, `damage_pipeline.gd` | 6x6 grid model, BFS anti-blocking & flow field, Row/Pivot shifts + heat, Triad Overclock detection, 6-phase damage pipeline | [slab-shift-and-wave-economy](features/slab-shift-and-wave-economy/implementation.md) |
| `src/core/deck_controller.gd`, `seeded_rng.gd` | Draw/hand/limbo/discard zone invariants, Fisher-Yates seeded shuffle, Booster Pack Finish/Seal rolls | [slab-shift-and-wave-economy](features/slab-shift-and-wave-economy/implementation.md), [holo-tcg-and-binder](features/holo-tcg-and-binder/implementation.md) |
| `src/core/binder_store.gd` | Atomic `.tmp`/`.bak` JSON IO, `v1->v2` migrations, `v999` future-version refusal for Binder, Autosave, and Prefs | [holo-tcg-and-binder](features/holo-tcg-and-binder/implementation.md), [save-input-and-webgl2](features/save-input-and-webgl2/implementation.md) |
| `src/input/input_bindings.gd` | Named action conflict detection, physical-keycode rebinding, `user://input_bindings.json` persistence, radial deadzone | [save-input-and-webgl2](features/save-input-and-webgl2/implementation.md) |
| `src/autoloads/` (`loc.gd`, `data_registry.gd`, `audio_manager.gd`, `telemetry_logger.gd`) | VI/EN localization, static JSON data loader, 2-layer adaptive audio & ducking buses, atomic run telemetry | [holo-tcg-and-binder](features/holo-tcg-and-binder/implementation.md), [save-input-and-webgl2](features/save-input-and-webgl2/implementation.md) |
| `src/ui/` (`card_widget.gd`, `overlays_ui.gd`, `overclock_cutin.gd`, `art_registry.gd`, `shiftward_theme.gd`) | 3-layer POM+GGX Holo cards, modal screen stack, focus traps, cut-in banner, theme & font accessors | [holo-tcg-and-binder](features/holo-tcg-and-binder/implementation.md) |
| `src/view/` (`main_game.gd`, `board_diorama.gd`, `voxel_stack_node.gd`, `juice_controller.gd`) | Pure-2D voxel sprite-stacking diorama, camera zoom/shake, HUD dirty-caching, tiered juice & WCAG flash cap | [slab-shift-and-wave-economy](features/slab-shift-and-wave-economy/implementation.md), [save-input-and-webgl2](features/save-input-and-webgl2/implementation.md) |
| `src/shaders/` (10 `.gdshader` files) | GLES3 WebGL2-safe POM+GGX Holo, foil frame, voxel slice lighting, meadow/stream/Bayer firelight, VFX | [holo-tcg-and-binder](features/holo-tcg-and-binder/implementation.md), [save-input-and-webgl2](features/save-input-and-webgl2/implementation.md) |

## 4. Cross-cutting conventions

- **Pure Core Boundary:** `src/core/` contains zero `SceneTree`, `Node`, `Input`, or global `randf()`/`randi()`/`randomize()` calls. All randomness flows through `SeededRng` named streams (`"deck"`, `"combat"`, `"reward"`, `"endless"`).
- **Events:** `SimEngine` appends plain Dictionary events to `sim_events`; `MainGame._consume_sim_events()` drains them once per simulation step.
- **Data / Content:** All cards, Legends, enemies, waves, and relics live in `data/{cards,legends,enemies,waves,relics,towers}.json`, loaded once by `DataRegistry`.
- **Persistence:** Plain JSON Dictionaries with integer `version` (`BINDER_VERSION=2`, `AUTOSAVE_VERSION=2`, `PREFS_VERSION=2`, `BINDINGS_VERSION=1`). All writes go through `BinderStore.save_json_atomic()` (`.tmp` -> `.bak` -> rename, with WebGL2 IndexedDB fallback). Any primary file with `version > MAX_VERSION` is refused without modifying disk bytes.
- **Input:** 14 named gameplay/UI actions in `project.godot` `[input]`, bound exclusively via `physical_keycode` (`keycode=0`) + `device=-1` gamepad buttons. Zero raw `KEY_*` gameplay reads in `src/`.
- **Rendering & WebGL2 Hygiene:** `anti_aliasing/quality/msaa_2d=0`, zero inverted `smoothstep(hi, lo, x)` calls, guarded `normalize()`/denominators across all 10 shaders, and strict zero-missing-glyph verification against bundled `BeVietnamPro` TTF cmaps.

## 5. File layout

```
shiftward/
├─ assets/        # Fonts (BeVietnamPro), G-Buffers, frames, ply2d voxel strips, procedural WAV audio, asset-manifest.json
├─ builds/        # Ignored local exports (builds/windows/Shiftward.exe, builds/web/index.html, builds/.gdignore)
├─ data/          # JSON tables (cards, legends, enemies, waves, relics, towers)
├─ docs/          # Living GDD.md, ARCHITECTURE.md, features/<slug>/*, plus historical milestone logs
├─ src/           # core/ (pure), autoloads/, input/, shaders/, ui/, view/
├─ steam/         # SteamPipe app_build.vdf, depot_win.vdf, STEAM_RELEASE_CHECKLIST.md
├─ tests/         # Core invariants, 350-run balance sim, multi-res UI & glyph gate, shader compile gate
└─ tools/         # save_roundtrip_test.gd, audit_bindings.gd, frame_stats.gd, export_td_curve.py, check_itch_html5.py, publish_itch.ps1, asset_report.py
```

## 6. Performance budget

- **Target:** 60 FPS (`<= 16.67 ms` frame budget) on Windows Desktop, Steam Deck, and WebGL2.
- **Measured headless 600-frame active combat benchmark (`tools/frame_stats.gd`):** `avg = 1.710 ms`, `p50 = 1.635 ms`, `p95 = 2.165 ms`, `p99 = 2.570 ms`, `max = 2.736 ms` (`0/600` frames over budget).
- **Hot-path rules:** Zero per-frame `StyleBoxFlat.new()` allocations in `CardWidget._draw()`; dirty-signature gating on HUD `RichTextLabel` updates (`_refresh_all_hud`), `CardWidget` shader static params, `VoxelStackNode` shader uniforms, and quantized `_PhysicalVfxBucket` depth bands (`step=20`).

## 7. Testing and tooling

- `tests/run_core_tests.gd` — 166 deterministic unit & invariant assertions (BFS, shifts, Overclock, Vanguards, Limbo, Fisher-Yates chi-square, Relics, Hazard 0–III, Endless, autosave sanitization).
- `tests/run_balance_sim.gd` — 350-run Monte Carlo balance simulator (3 strategies x 100 seeds H0 + 50 seeds H2).
- `tests/test_ui_layout.gd` — Multi-resolution (`1280x720`, `1280x800`, `1536x720`) VI/EN clipping, focus-trap, forbidden-string, and zero-missing-glyph gate.
- `tests/compile_shaders.gd` — Compiles all 10 `.gdshader` files and verifies uniform reflection.
- `tools/save_roundtrip_test.gd`, `tools/audit_bindings.gd`, `tools/frame_stats.gd`, `tools/export_td_curve.py` + `td_curve_check.py`, `tools/check_itch_html5.py`, `tools/asset_report.py`, `check_steam_build.py --strict`, `check_docs.py --strict`.

## 8. Build and release

- **Export Windows Desktop:** `Godot_v4.7.2-stable_win64_console.exe --headless --path . --export-release "Windows Desktop" builds/windows/Shiftward.exe`
- **Export WebGL2:** `Godot_v4.7.2-stable_win64_console.exe --headless --path . --export-release "Web" builds/web/index.html`
- **SteamPipe:** Validate with `check_steam_build.py steam/app_build.vdf --strict`, dry-run with `"Preview" "1"`, then upload via `steamcmd` (see `steam/STEAM_RELEASE_CHECKLIST.md`).
- **itch.io:** Validate HTML5 with `python tools/check_itch_html5.py`, then publish with `tools/publish_itch.ps1 -Target <user/game> -Version 0.4.0`.
