# Slab Shift & Wave Economy: testing

**Updated:** 2026-12-19 · [Design](design.md) · [Implementation](implementation.md)

## Acceptance criteria

- [x] Initial 6x6 BFS path is valid (`>= 8` cells, 11 steps) and 500x BFS benchmark averages `< 0.25 ms/call` (`tests/run_core_tests.gd` Test 1).
- [x] Anchor Pillar Row 2 and touching 2x2 pivots reject shifts with `ANCHOR_LOCKED`, and walling off Spawn returns `PATH_BLOCKED` (`tests/run_core_tests.gd` Tests 2 & 10).
- [x] Wave 1 deploy (`L03`) + Row 4 LEFT shift triggers Faultline Overclock `x3.0`, emits `overclock_cutin`, and Prep Undo restores pre-shift state cleanly (`tests/run_core_tests.gd` Tests 3 & 4).
- [x] `[PATH]` Vanguards (`L01`, `L05`) never block BFS walkability, pin enemies, drag pinned enemies on Slab Shift, and retreat to `discard_pile` (`tests/run_core_tests.gd` Test 5).
- [x] Corrode `-35` negative armor amplifies 100 base damage to `152`, and Aether (`L06`) wildcard Triad grants `x1.35` Conduit amp and `6.0s` Overclock with `RESONANT` (`tests/run_core_tests.gd` Tests 6 & 7).
- [x] Per-Legend targeting priorities (`FIRST`/`STRONGEST`/`WEAKEST`/`CLOSEST`), Garrison lock, Prep/Combat Recall, Prep Mulligan, and Limbo self-draw guard all preserve deck zone invariants (`tests/run_core_tests.gd` Tests 11–14).
- [x] 250 random draw/discard/limbo cycles maintain zone conservation and 12,000x 4-card Fisher-Yates shuffle passes chi-square `< 41.6` (`26.028`) (`tests/run_core_tests.gd` Test 15).
- [x] Aegis Weaver `+18` Armor Aura, Rift Stalker phase-blink suppression by Slow/Block, Relics `R01..R08`, Hazard 0–III dual Boss slams, and Endless Wave 6–8 all pass deterministic assertions (`tests/run_core_tests.gd` Tests 16–21).
- [x] Real data economy curve passes `td_curve_check.py --strict` with 0 errors and 0 warnings (`0.22 / 0.25 / 0.30 / 0.45 / 0.95`, early mean `0.24`, late mean `0.57`) (`tools/export_td_curve.py` + `td_curve_check.py --strict`).
- [x] 350-run Monte Carlo balance simulation confirms `TACTICAL_OVERCLOCK` cleanly outperforms `PURE_BUILD` and `SHIFT_SPAM` on H0 and clears H2 (`tests/run_balance_sim.gd`).

## Regression risks

- Changing `data/waves.json`, `data/enemies.json`, or `data/legends.json` without re-running `tools/export_td_curve.py` + `td_curve_check.py --strict` and `tests/run_balance_sim.gd`.
- Introducing global `randf()`/`randi()` calls in `src/core/`, breaking deterministic replay (`tests/run_core_tests.gd` Test 10).

## History

- 2026-12-19: Acceptance criteria verified against `tests/run_core_tests.gd`, `tests/run_balance_sim.gd`, and `td_curve_check.py --strict`.
