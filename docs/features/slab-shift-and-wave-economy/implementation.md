# Slab Shift & Wave Economy: implementation

**Updated:** 2026-12-19 · [Design](design.md) · [Testing](testing.md) · [Architecture](../../ARCHITECTURE.md)

## Approach

All simulation rules live inside pure `RefCounted` classes under `src/core/` with fixed `1/30 s` stepping (`SimEngine.FIXED_DT`), deterministic named RNG streams (`SeededRng`), and zero `SceneTree` or `Node` dependencies. The view layer (`BoardDiorama` and `MainGame`) renders read-only snapshots and animates `sim_events`, keeping headless Monte Carlo simulation bit-identical to live Desktop and WebGL2 play.

## Code map

| File / module | Role in this feature |
|---|---|
| `src/core/board_6x6.gd` | Flat 36-cell grid arrays (`kinds`, `runes`, `tower_ids`, `fixed_flags`, `temp_lock_timers`, `row_heat`, `col_heat`, `pivot_heat`) |
| `src/core/bfs_path_validator.gd` | Reverse BFS distance field from Goal `(5,2)` and anti-blocking path validation (<0.04 ms/call) |
| `src/core/slab_shift_engine.gd` | Non-destructive Row Slide and 2x2 Pivot simulation, cell remap table, and Heat cost calculation |
| `src/core/overclock_solver.gd` | Connected 3-element Triad & Aether wildcard detector (`is_valid_triad_elements`, multiplier & cells) |
| `src/core/damage_pipeline.gd` | 6-phase ordered damage calculation including `-35` Corrode negative armor amplification |
| `src/core/deck_controller.gd` | Draw/hand/limbo/discard piles, zone conservation invariants (`verify_zone_invariants`), Energy & Shift Charges |
| `src/core/seeded_rng.gd` | Deterministic stream-isolated `RandomNumberGenerator` wrapper + Fisher-Yates `shuffle()` |
| `src/core/sim_engine.gd` | Master run state machine, combat tick, Vanguard pinning/drag, Aegis aura, Rift Stalker phase-blink, Boss slams, Relics `R01..R08`, Hazard 0–III, Endless |
| `tools/export_td_curve.py` | Reads `data/{waves,enemies,legends,cards}.json` to generate `tools/td_curve_spec.json` for `td_curve_check.py` |

## Data and config

- **Data tables:** `data/waves.json`, `data/enemies.json`, `data/legends.json`, `data/cards.json`, `data/relics.json`.
- **Key constants:** `SimEngine.FIXED_DT = 1/30`, `SimEngine.MAX_CORE_HP = 15`, `SimEngine.MAX_WAVES = 5`, `SimEngine.KILL_ENERGY_THRESHOLD = 7`, `DeckController.BASE_ENERGY_PER_WAVE = 3`, `DeckController.BASE_SHIFT_CHARGES = 2`, `DeckController.PASSIVE_ENERGY_INTERVAL = 11.0`, `Board6x6.HEAT_DURATION = 6.0`, `DamagePipeline.MIN_NEGATIVE_ARMOR = -35.0`.
- **Persistence:** Run snapshot serialized via `SimEngine.serialize_run_state()` (`RUN_SAVE_VERSION = 2`) and stored atomically by `BinderStore` (see [Save, Input & WebGL2 Readiness](../save-input-and-webgl2/implementation.md)).

## Deviations from design

None — all rules and constants match `design.md` and `data/*.json`.

## History

- 2026-12-18: Pure simulation core and 350-run balance suite completed.
- 2026-12-19: Added `SimEngine.migrate_run_state()` (`v1->v2`), `tools/export_td_curve.py`, and confirmed zero stray global RNG in `src/core/`.
