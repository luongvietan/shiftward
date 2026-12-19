# SHIFTWARD — Game Design Document

**Version:** 0.4.0 · **Updated:** 2026-12-19 · [Architecture](ARCHITECTURE.md) · [Features](#feature-index) · [Decisions](#decisions) · [Change log](#change-log)

## Summary

SHIFTWARD (*Legends of the Faultline*) is a single-player tactical roguelike tower defense deckbuilder set on a 6x6 sliding stone viaduct above a living highland meadow. Every card is dual-cast: deploy `[HIGH]` ranged or `[PATH]` Vanguard Legends (or cast Spells/Runes) for Energy, or slide any unlocked Row or 2x2 Pivot mid-wave to drag pinned enemies and align 3 distinct elements into a Faultline Overclock (`x3.0–6.0`) with a 0.45s holographic cut-in. A campaign run spans 5 escalating waves culminating in the Anchor Brute boss (with optional Hazard 0–III scaling and Wave 6+ Endless Overdrive), feeding permanent 24K Gold Heirloom engravings and 10 Career Milestones in a local 360-degree Collector Binder.

| | |
|---|---|
| Genre and camera | 2.5D isometric sliding-grid roguelike TD x collectible Holo TCG; 426x240 nearest-neighbor pixel diorama + crisp native HUD |
| Audience | Core tactical deckbuilder & tower-defense players (PC, Steam Deck, WebGL2) |
| Platforms and input | Windows x86_64 (Steam / itch.io) & HTML5 WebGL2; mouse drag/click + 14 named keyboard (`physical_keycode`) & gamepad actions |
| Session | 8–12 min per 5-wave campaign run; Endless Overdrive + Hazard I–III + 24K Heirloom collection across sessions |
| Engine | Godot 4.7.2 Stable (`GL Compatibility`, Pure Typed GDScript 2.0, zero external runtime dependencies) |
| Scope | Commercial Steam Next Fest / itch.io release build (v0.4.0, bilingual VI/EN) |
| References | *Arknights* (dual `[HIGH]`/`[PATH]` lane deployment & Vanguard blocking), *Into the Breach* (readable deterministic grid displacement), *Balatro* (tactile card fan, seals & collector finishes) |

## Pillars

1. **Every Card Shifts the Board.** Every Legend and Spell card can either be deployed/cast for Energy or consumed to slide a Row or rotate a 2x2 Pivot for Shift Charges; this rules out dead draws and forces players to choose between board presence and spatial combo setup.
2. **Spatial Synergy Beats Raw Stat Stacking.** Aligning 3 distinct elements (or Aether wildcard) via a Slab Shift triggers Faultline Overclock (`x3.0–6.0`) plus signature Ultimates, while passive pure-build play stalls against Wave 4–5 armor and Aegis Weavers.
3. **Deterministic Tactical Clarity.** Pathfinding (6x6 BFS), anti-blocking, RNG streams, and damage modifiers are 100% deterministic and previewed live before committing; players never lose a run to opaque pathing or silent rule surprises.
4. **Tactile Collector Craft Without Monetization.** Five real-time 3D POM + GGX holographic finishes, 6 Tectonic Seals, and permanent 24K Gold Victory Heirlooms reward mastery 100% locally with zero microtransactions.

## Core loop

```
Prep (Deploy / Mulligan / Undo) -> Wave Combat (Slide Slabs + Overclock x3-6) -> Booster Pack + Relic Draft -> Wave 5 Boss -> 24K Heirloom / Endless Wave 6+
```

- **Seconds:** Select/drag dual-cast card -> preview `[HIGH]`/`[PATH]` build or Row/2x2 Shift ghost path -> trigger Passive Conduits, Vanguard drag, and Faultline Overclock (`[Slab Shift & Wave Economy](features/slab-shift-and-wave-economy/design.md)`).
- **Minutes:** Clear wave -> rip 3-card Holo Booster Pack (rolled Finish + Seal) -> draft Relics after Waves 2 & 4 (`[Holo TCG & Collector Binder](features/holo-tcg-and-binder/design.md)`).
- **Session and between sessions:** Defeat Wave 5 Anchor Brute -> engrave permanent 24K Gold Heirloom -> unlock 10 Career Milestones -> escalate Hazard I–III or continue Endless Overdrive with atomic mid-run autosave (`[Save, Input & WebGL2 Readiness](features/save-input-and-webgl2/design.md)`).

## Feature index

| Feature | Status | Scope | Summary | Docs |
|---|---|---|---|---|
| Slab Shift & Wave Economy | implemented | MVP | 6x6 BFS anti-blocking viaduct, Row/2x2 Shifts, Heat, Vanguard drag, Overclock x3–6, 5-wave + Endless curve | [design](features/slab-shift-and-wave-economy/design.md) |
| Holo TCG & Collector Binder | implemented | MVP | 6 Legends + 6 Spells/Runes, 3-layer 3D POM+GGX Holo shaders, 5 finishes, 6 Seals, Booster rip, 360 Binder & 10 Milestones | [design](features/holo-tcg-and-binder/design.md) |
| Save, Input & WebGL2 Readiness | implemented | Release | Atomic `.tmp`/`.bak` saves with v1->v2 migration & v999 guard, 14 named InputMap actions, GLES3 WebGL2 shaders, Steam/itch gates | [design](features/save-input-and-webgl2/design.md) |

## Milestones

1. **M1, Core 6x6 Shift Loop:** Pure deterministic `SimEngine`, 6x6 BFS, Row/Pivot Shifts, Overclock x3, 5 waves · done when: `tests/run_core_tests.gd` passes 100%.
2. **M2, Legends & 3D Holo TCG:** 6 ply2d voxel Legends, 3-layer POM+GGX Holo cards, 8 Relics, Hazard 0–III, Endless Wave 6+, 2-layer adaptive audio · done when: 350-run Monte Carlo sim proves Tactical Overclock dominates Pure Build & Shift Spam.
3. **M3, Release Hardening (v0.4.0):** Atomic versioned saves, named InputMap + gamepad bindings, `msaa_2d=0`, zero missing `BeVietnamPro` glyphs, WebGL2 GLES3 shader audit, `<16.67ms` p95 frame benchmark, SteamPipe & itch.io checks · done when: all 12 automated gates exit 0.

## Decisions

| ID | Date | Decision | Alternatives considered | Why | Affects |
|---|---|---|---|---|---|
| D-001 | 2026-12-18 | Keep `src/core/` 100% pure RefCounted with zero `SceneTree`/`Node`/`Input` dependencies | Putting simulation on `Node2D` scripts | Guarantees identical deterministic replay across Desktop, WebGL2, and 350-run headless Monte Carlo sims | [Architecture](ARCHITECTURE.md), [Slab Shift & Wave Economy](features/slab-shift-and-wave-economy/implementation.md) |
| D-002 | 2026-12-18 | Use dual-currency Energy (deployments) + Shift Charges (board slides) with 2 pre-placed starter SSR Legends (`L02`, `L04`) | Single Gold currency for both towers and shifts | Prevents players from hoarding currency for pure-build and guarantees an immediate Wave 1 Overclock tutorial setup | [Slab Shift & Wave Economy](features/slab-shift-and-wave-economy/design.md) |
| D-003 | 2026-12-18 | Use 3-layer card stack (POM+GGX Base + Foil Frame + Break-Frame Popout) paired with 426x240 ply2d voxel diorama | Single baked PNG cards or full 3D meshes | Preserves razor-sharp 4x card text with genuine 3D specular relief while keeping WebGL2 GL Compatibility fast | [Holo TCG & Collector Binder](features/holo-tcg-and-binder/design.md) |
| D-004 | 2026-12-19 | Standardize all persistence (`binder`, `autosave`, `prefs`, `input_bindings`, `telemetry`) on atomic `.tmp` + `.bak` + rename with WebGL2 fallback, v1->v2 migration, and v999 refusal | Direct `FileAccess.open(..., WRITE)` overwrites | Prevents crash truncation and protects newer-version player saves byte-for-byte | [Save, Input & WebGL2 Readiness](features/save-input-and-webgl2/design.md) |
| D-005 | 2026-12-19 | Disable `msaa_2d` (`0`), eliminate all 4 missing `BeVietnamPro` glyphs (`⇄◆◇★`), and fix all GLSL ES 3.00 inverted `smoothstep` calls | Relying on OS fallback fonts and desktop OpenGL leniency | Prevents WebGL2 tofu boxes, framebuffer stalls, and ANGLE/Safari shader UB | [Save, Input & WebGL2 Readiness](features/save-input-and-webgl2/design.md) |
| D-006 | 2026-12-19 | Disclose pre-generated AI Legend reference art accurately in `assets/asset-manifest.json` and `steam/STEAM_RELEASE_CHECKLIST.md` | Omitting disclosure or regenerating all art | Full Steam Content Survey and itch.io policy compliance while preserving approved Holo 3D Legend assets | [Holo TCG & Collector Binder](features/holo-tcg-and-binder/design.md) |

## Change log

- **0.4.0 (2026-12-19):** Curated gamedev-skills engineering & release pass: atomic v2 saves + roundtrip test, 14 named InputMap actions + `InputBindings`, WebGL2 GLES3 shader & `msaa_2d=0` hardening, zero missing `BeVietnamPro` glyphs, `td_curve_check.py` strict pass, `<3.2ms` p95 600-frame combat benchmark, SteamPipe VDF + itch.io HTML5 validators, and living docs (`D-004`, `D-005`, `D-006`).
- **0.4.0-rc (2026-12-18):** 6-Legend roster (`L01..L06`), 8 Relics, Hazard 0–III, Endless Wave 6+, 10 Career Milestones, adaptive 2-layer Highland BGM, and bilingual VI/EN localization (`D-001`, `D-002`, `D-003`).
