# Slab Shift & Wave Economy

**Status:** implemented · **Updated:** 2026-12-19 · [GDD](../../GDD.md) · [Implementation](implementation.md) · [Testing](testing.md)

Players defend a 6x6 isometric stone viaduct by combining dual-cast Legend deployments (`[HIGH]` ranged Foundations and `[PATH]` blocking Vanguards) with real-time Row Slides and 2x2 Pivots that physically displace towers and pinned enemies to ignite 3-element Faultline Overclocks (`x3.0–6.0`). Serves Pillars 1 (*Every Card Shifts the Board*), 2 (*Spatial Synergy Beats Raw Stat Stacking*), and 3 (*Deterministic Tactical Clarity*).

## Rules

1. **Anti-Blocking 6x6 BFS:** Spawn `(0,2)`, Anchor Pillar `(2,2)`, and Core Citadel `(5,2)` are permanently locked on Row 2 (`fixed_flags=1`). Any Shift preview or execution runs `BfsPathValidator.validate_and_build_flow()` first; moves that sever the path from Spawn (or any live enemy) to Goal are rejected with `PATH_BLOCKED`, and moves touching locked cells return `ANCHOR_LOCKED`.
2. **Row Slides & 2x2 Pivots with Heat:** Sliding an unlocked row (`0, 1, 3, 4, 5`) or rotating an unlocked 2x2 pivot (`+/- 90°`) consumes 1 Shift Charge (`BASE_SHIFT_CHARGES = 2`, +1 with `R01`, refilled via kills/spells). Shifting an axis adds 1 Heat (`HEAT_DURATION = 6.0s`): Cold (`0`) costs `0E`, Heated I (`1`) costs `+1E` unless the card has `FREE_HEAT` or `COOLING` seal, Overheated (`2`) locks the axis until cooled.
3. **`[PATH]` Vanguard Blocking & Drag-on-Shift:** `L01 KAZURA` and `L05 ROSALYN` deploy directly onto walkable `PATH` slabs without violating BFS walkability, pinning up to `block_cap` (`2`, +1 with `BULWARK`/`R04`/Lv2) enemies. When a Vanguard's slab shifts, pinned enemies are dragged along with the slab; defeated Vanguards retreat safely to `discard_pile`.
4. **Conduits & Faultline Overclock:** Orthogonally adjacent different-element Legends form Passive Conduits (`+15%` DMG, `+25%` with `R03`, amplified `x1.35` by `L06` Aether). Completing a connected 3-element Triad (or Aether wildcard) via a Slab Shift triggers Faultline Overclock (`x3.0` for 3 towers, scaling up to `x6.0`, lasting `4.0s` + `+1.0s` Aether + `+1.0s` `RESONANT` seal), a 0.45s Holographic Cut-In, and signature Legend Ultimates.
5. **6-Phase Damage Pipeline & Negative Armor:** Damage resolves strictly in order: `Base -> Flat -> Additive % (Conduit/Slow/Oil/Shock/Disorient) -> Multiplicative (0.55x Chain) -> Overclock -> Armor`. Positive armor mitigates via `k_armor = 100 / (100 + eff_armor * 2.5)`; `L03 QINGLING` Corrode shreds armor below zero down to `-35`, amplifying damage up to `+52.5%` (`1 + (-armor) * 0.015`).
6. **Tactical Agency & Run Escalation:** Players have 1 free Prep Mulligan per wave, Prep Undo stack, per-Legend targeting priorities (`FIRST`/`STRONGEST`/`WEAKEST`/`CLOSEST`), Legend Recall (`+1E` to hand in Prep, `+15G` to discard in Combat; starter Garrisons `L02`/`L04` locked), Hazard 0–III scaling (Core HP `15/15/12/10`, Hazard III dual Anchor Brute slams at 65% & 30% HP), and Endless Overdrive Wave 6+ (boss every 3rd wave starting Wave 8).

## Numbers

| Name | Value | Unit | Source / What to watch |
|---|---|---|---|
| Initial 6x6 BFS kill zone | 11 | tiles | `Board6x6.reset_default_layout()` Spawn `(0,2)` -> Goal `(5,2)` |
| Pre-placed starter Legends | 2 (`L02`, `L04`) | units | `SimEngine.start_new_run()` (`4E` board value + `3E` Wave 1 start = `7.0E`) |
| Base Energy / Shift Charges per wave | 3 / 2 | E / charges | `DeckController.BASE_ENERGY_PER_WAVE`, `BASE_SHIFT_CHARGES` |
| Passive Energy / Kill Energy cadence | 11.0 / 7 | sec / kills | `DeckController.PASSIVE_ENERGY_INTERVAL`, `SimEngine.KILL_ENERGY_THRESHOLD` |
| Campaign wave HP multipliers (W1–W5) | 1.0 / 1.60 / 2.45 / 4.05 / 6.50 | mult | `data/waves.json` |
| Wave 5 Anchor Brute Boss | 1050 base HP (6825 W5), 26 Armor, 0.50 spd | stats | `data/enemies.json`; slams row at 50% HP (4s lock; H3 65%/30% 5.5s) |
| Reference Legend unit (TD curve model) | 1.50E cost, 55.26 eff. DPS, 0.70 efficiency | Energy / DPS | Derived directly by `tools/export_td_curve.py` from `data/legends.json` + `data/cards.json` |
| TD Curve Pressure (Waves 1–5) | 0.22 / 0.25 / 0.30 / 0.45 / 0.95 | ratio | `td_curve_check.py --strict`: early mean `0.24`, late mean `0.57`, 0 errors, 0 warnings |

### Economy Model Notes (`tools/export_td_curve.py`)

Because SHIFTWARD deploys Legends for **Energy** rather than Gold, `tools/export_td_curve.py` maps Energy directly into `td_curve_check.py`'s economy slot using zero fabricated values:
- `start_gold = 7.0E` (`L02` 2E + `L04` 2E pre-placed starters + `3.0E` Wave 1 base Energy).
- `bounty = 1/7 ≈ 0.1429E` per kill (`SimEngine.KILL_ENERGY_THRESHOLD = 7`).
- `clear_bonus = 3.0E + 0.5E (C06 expected draw) + wave_duration / 11.0s`.
- Effective enemy crossing speed accounts for pre-placed starter `L04`'s real `slow_pct = 0.35` at conservative 40% kill-zone uptime (`0.86x`).
- Reference tower DPS averages all 6 Legends (`L01..L06`) in `data/legends.json` including real `chain_bounces` (`0.55x`), `splash_radius`, Burn/Corrode/Thorns, +15% Conduit, and Overclock duty cycle.

## Edge cases

- **Limbo spell resolution:** Spells that draw cards (`C05` during Overclock) stay in `DeckController.limbo` until resolution finishes so a cast spell can never reshuffle and draw itself.
- **Full hand or cap recall:** Recalling a Legend in Prep with a full hand (`MAX_HAND_SIZE = 7`) sends the card to `discard_pile`; recalling a `0E` `SWIFT` Legend or recalling above `max_energy + 1` refunds `0E`.
- **Mid-combat autosave coercion:** Restoring a mid-combat snapshot coerces cleanly to `WAVE_PREP`, clearing transient boss locks, `blocked_enemy_ids`, cooldowns, and restoring Vanguard HP.

## History

- 2026-12-18: Core 6x6 shift engine, 6 Legends, 8 Relics, Hazard 0–III, and Endless Wave 6+ implemented.
- 2026-12-19: Exported real data economy curve via `tools/export_td_curve.py` and verified `td_curve_check.py --strict` (0 errors, 0 warnings).
