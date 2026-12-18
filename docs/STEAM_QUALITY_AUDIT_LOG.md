# SHIFTWARD — International Steam Bestseller Quality Audit & Iteration Log

**Goal:** Autonomously review, upgrade, test, and visually verify SHIFTWARD across gameplay, visual craft, UX, balance, audio, and Steam commercial readiness until EVERY dimension reaches `>= 9.0 / 10` (matching top-selling `$14.99` indie roguelite tactical deckbuilders like *Balatro*, *Into the Breach*, *Thronefall*, *Slay the Spire*, and *Arknights*).

**Branch:** `feat/gamedev-skills-polish` (baseline commit: `5a8564f`, live server: `http://127.0.0.1:8788/`)

---

## Iteration 0 — Forensic Baseline Audit (`5a8564f`)

### Hard Baseline Metrics
- **Shaders:** 10 / 10 compiled cleanly (`compile_shaders.gd` EXIT=0)
- **Core Unit Tests:** 109 PASSED | 0 FAILED (`run_core_tests.gd` EXIT=0, BFS avg 0.0269 ms/call, Fisher-Yates chi-square 26.028)
- **Multi-Res UI Layout Audit:** PASS (0 failures across 1280×720, 1280×800, 1536×720 in VI & EN)
- **300-Run Monte Carlo Balance (`run_balance_sim.gd`):**
  - `PURE_BUILD` (0 shifts, 0 overclocks): **100.0% WinRate** (`AvgWinHP = 10.0/15`) — **CRITICAL DESIGN DEFECT!**
  - `SHIFT_SPAM`: 29.0% WinRate (`AvgWave = 4.52`)
  - `TACTICAL_OVERCLOCK`: 100.0% WinRate (`AvgWinHP = 14.5/15`)

### 10-Dimension Steam Rubric Scores — Iteration 0 Baseline
| # | Dimension | Score | Key Defects Observed Directly on Screenshots & Data |
|---|---|---:|---|
| 1 | Title Screen & First-10s Hook | 6.5 | Dev jargon (`POM+GGX`, `PLY2D`, `PREVIEW 2.15x SLICES`), mixed EN controls on VI title, no Hazard selector or Continue Run. |
| 2 | Card Craft & Visual Consistency | 6.8 | Spell/Rune cards (`C05–C10`) are flat yellow pixel boxes with truncated text (`Nhận +1 Lượt Trượt và +.`), Vespera serial says `006/012` instead of `006/006`, Seal chip overlaps `SR`/`SSR`, Holo highlights blow out white on Morrigan/Lingxia 24K/SSR. |
| 3 | HUD Cleanliness & Bilingual Purity | 6.0 | Permanent left-sidebar rulebook wall (`LUẬT CHƠI DUAL-CAST v0.4` + `PHÍM TẮT`), top-bar truncated `GỢI Ý 1/2:...`, dev tags (`Slices:1x`, `Slow:.25x`), mixed English wave titles / combat logs / Inspector text / Victory JSON button in VI mode, overlapping Boss + Overclock banners. |
| 4 | Tactical Clarity & Shift Preview | 7.5 | Missing *Into the Breach*-grade Shift destination ghost previews (arrows + landing outlines for Legends & dragged enemies); missing enemy status icons & Lv2/Lv3 board aura visual distinction. |
| 5 | Atmosphere & Combat Spectacle | 7.4 | Static daytime lighting across all 5 waves (no Dawn -> Dusk -> Boss Eclipse progression); overlapping floating popups; Overclock Cut-In needs higher cinematic punch. |
| 6 | Balance, Enemy Roster & Depth | 5.8 | `PURE_BUILD` wins 100% with 0 Shifts; only 4 enemy types, 3 Relics, no Hazard/Ascension tiers, no Endless Overdrive mode. |
| 7 | Card Tactility, Booster & Binder | 7.8 | No spring card fan/parting physics, no rich hover tooltip for full stats, VI Inspector shows raw English JSON text, Booster Pack lacks tear-open burst ceremony. |
| 8 | Audio & Adaptive Music | 7.2 | Single static BGM loop (no Prep/Combat/Boss adaptive layer), too few distinct elemental combat SFX across 6 elements. |
| 9 | Meta-Progression & Steam QOL | 6.5 | No mid-run Auto-Save/Continue, no Career Stats & Unlockable Milestones, no Run Seed display/copy, missing pro hotkeys (`1-5`, `Q/E`, `R`, `M`, `H`). |
| 10 | Stability, QA & WebGL2/Win64 | 8.8 | Strong baseline QA gates & 0 WebGL2 errors — must scale tests with every new feature. |
| | **OVERALL AVERAGE** | **7.03 / 10** | **Target: `>= 9.25 / 10` across all 10 dimensions!** |

---

## Iteration Roadmap
- **Iteration 1:** Luxury Obsidian-Filigree Spell Cards (`C05–C10`), Holo Glare/Seal/Serial Fix, 100% Pure VI/EN Localization, De-Cluttered Steam Tactical HUD + Quick Codex Modal + Staggered Center Callout Queue.
- **Iteration 2:** *Into the Breach* Shift Ghost Previews, Dynamic Wave Biome Lighting (Dawn -> Dusk -> Crimson Eclipse), World-Space Enemy Status Icons, Lv2/Lv3 Board Auras, Spring Card Fanning & Cinematic Cut-In Polish.
- **Iteration 3:** 2 New Tactical Enemies (`aegis_weaver`, `rift_stalker` + 2.5D voxels), 8 Synergistic Relics (`R01–R08`), Tectonic Hazard Tiers `0–3`, Endless Overdrive Mode (`Wave 6+`), & Re-Tuned Balance verified by 300-run Monte Carlo Sim (`PURE_BUILD` cracked ~20–40%, `TACTICAL_OVERCLOCK` ~80–95%).
- **Iteration 4:** Multi-Element Procedural SFX (6 distinct elemental weapons + Booster/Awaken/Boss audio), Adaptive 2-Layer Prep/Combat BGM Crossfade, Mid-Run Autosave & Continue Run, Career Milestones/Achievements & Seed Display, Full Pro Hotkeys.
- **Iteration 5:** Final Red-Team Steam Readiness Audit, Fix Remaining `< 9.0` Items, Full QA + Balance + GPU Showcase + 3s Hook GIF + Win64/WebGL2 Release Exports + Live Chrome Verification.

---

## Iteration 1 — Completed (`20220b0`)
- **Upgrades Shipped:** Luxury Baroque Obsidian-Gold Spell/Rune cards (`C05–C10`) with 4-map G-Buffers + `ArtRegistry`/`CardWidget` integration; `relight_holo_card.gdshader` chalk-glare elimination; Tectonic Seal repositioned cleanly below `SR`/`SSR`; `L06` serial fixed `006/006`; 100% pure VI/EN localization (zero dev jargon, zero mixed Inspector/Log/Title/Victory text); de-cluttered Left Sidebar (`SynergyPanel` + `? Field Guide (H)`); crisp Top Bar toggles with zero status truncation; vertically staggered non-overlapping center banners (`spawn_big_callout`).
- **QA Gates:** Shaders `10/10`, Core `109/109`, UI Layout `0 failures` across 3 viewports VI & EN, OpenGL3 `--capture` EXIT=0.
- **Score Progression (Iter 0 -> Iter 1):** Dim 1 `6.5->8.6`, Dim 2 `6.8->9.1`, Dim 3 `6.0->9.2`, Dim 7 `7.8->8.3`, Overall **`7.03 -> 7.82 / 10`**.
- **Visual Audit Catch:** Re-importing `C05..C10_frame.png` with `mipmaps/generate=true` & refreshing `L06_frame.png` `.ctex` cache so hand-scale Spell typography renders razor-smooth.
