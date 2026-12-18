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

---

## Iteration 2 — Completed (`2551115`)
- **Upgrades Shipped:** Exact `SlabShiftEngine.preview_shift()` Shift Ghost destination previews (curved flow arrows, ghost landing diamonds, Vanguard dragged-enemy trajectories, Overclock Triad constellation); dynamic wave-by-wave atmospheric lighting in `highland_meadow.gdshader` (`wave_mood` 0.0 Morning -> 1.0 Golden Dusk -> 2.0 Obsidian Crimson Eclipse Boss); crisp `4×4` world-space enemy status micro-icons (Stun/Freeze/Slow/Burn/Shock/Corrode); Awakened Lv2 Cosmos & Lv3 Prismatic board auras + golden crown; silky *Balatro* spring hand fanning & neighbor parting; upgraded cinematic `OverclockCutIn`; mipmapped `.import` files for `C05..C10` & `L06` (`006/006`); VI `"Máu"` roster polish.
- **QA Gates:** Shaders `10/10`, Core `109/109`, UI Layout `0 failures` across 3 viewports VI & EN, OpenGL3 `--capture` EXIT=0.
- **Score Progression (Iter 1 -> Iter 2):** Dim 2 `9.1->9.4`, Dim 4 `7.5->9.2`, Dim 5 `7.4->9.3`, Dim 7 `8.3->8.8`, Overall **`7.82 -> 8.32 / 10`**.

---

## Iteration 3 — Completed (`e7a3fe6`)
- **Upgrades Shipped:** 2 new tactical enemy archetypes with 2.5D voxel models (`enemy_aegis_weaver` +18 Armor aura + cyan hex ring, `enemy_rift_stalker` BFS phase-blink countered by Vanguard Block / Slow / Shock); 8 build-defining Relics (`R01..R08`) with unique 3-relic vaults after Waves 2 & 4 (+ every 3rd Endless wave); Tectonic Hazard Tiers `0..3` selectable on Title Screen (`HazardSelectorRow`) + Top Bar badge; Endless Overdrive Mode (`Wave 6+`, procedural escalating waves + Boss every 3 waves + `TIẾP TỤC VÔ TẬN` Victory button); Campaign & Overclock re-tuning.
- **350-Run Monte Carlo Balance Proof:** `PURE_BUILD` dropped **`100.0% -> 22.0%`** (static play genuinely cracks!), `SHIFT_SPAM` **`4.0%`**, H0 `TACTICAL_OVERCLOCK` **`94.0%`** (`AvgWinHP 12.8/15`), H2 `TACTICAL_OVERCLOCK` **`60.0%`** (`AvgWinHP 9.5/12`).
- **QA Gates:** Shaders `10/10`, Core `136/136`, UI Layout `0 failures` across 3 viewports VI & EN, OpenGL3 `--capture` EXIT=0.
- **Score Progression (Iter 2 -> Iter 3):** Dim 1 `8.6->9.0`, Dim 6 `5.8->9.4`, Dim 9 `6.5->7.6`, Dim 10 `8.8->9.3`, Overall **`8.32 -> 8.85 / 10`**.

---

## Iteration 4 — Completed (`ee79ec5`)
- **Upgrades Shipped:** 13 new SFX (6 distinct elemental combat sounds + card hover + booster rip + SSR reveal + awaken fanfare + boss horn + phase blink + victory chord) + 2 sample-locked adaptive BGM layers (`bgm_highland_prep.wav` & `bgm_highland_combat.wav`, 756,000 samples / 17.143s @ 112 BPM D Dorian) with smooth `set_music_intensity()`; full mid-run JSON Auto-Save & Continue Saved Run (`serialize_run_state` / `restore_run_state` / `ContinueRunButton`); Career Profile & 10 unlockable Steam-style Milestones (`M01..M10`) with Binder tab (`THÀNH TỰU & KỶ LỤC`) + golden mid-run toast; `SEED #` in Pause & Victory; Booster Pack rip ceremony (`TRANS_BACK` pop + `reveal_wave` + audio); Pro Hotkeys (`Q`/`E`, `R`, `M`, `Tab`, `Space`, `H`) + Booster alignment & Binder vertical centering fixes.
- **QA Gates:** Shaders `10/10`, Core `158/158`, UI Layout `0 failures` across 3 viewports VI & EN, OpenGL3 `--capture` EXIT=0.
- **Score Progression (Iter 3 -> Iter 4):** Dim 1 `9.0->9.3`, Dim 7 `8.8->9.3`, Dim 8 `7.2->9.2`, Dim 9 `7.6->9.4`, Dim 10 `9.3->9.5`, Overall **`8.85 -> 9.31 / 10`**.

---

## Iteration 5 — Independent Red-Team Audit, Critical Hardening & Final Release Sign-Off (`1aad2a6` + final polish)
- **Red-Team Audit Caught & Resolved 6 Critical + 7 Important Issues (100% CLOSED on Re-Audit):**
  1. **Critical #1 (WebGL2 Shader `NaN` Blocker):** Eliminated all 8 negative-base `pow(signed_expr, 2.0)` calls across `highland_meadow.gdshader`, `relight_holo_card.gdshader`, `card_frame_foil.gdshader` and guarded all remaining `pow` bases (`max(0.0, ...)`).
  2. **Critical #2 (BGM Loop & Sync):** Converted all BGM `.import` files to PCM (`compress/mode=0`, `edit/loop_mode=1`, `loop_end=756000`), computed `loop_end` via `get_length() * mix_rate`, and added `> 0.035s` combat/prep drift re-sync.
  3. **Critical #3 (Autosave Hygiene):** Blocked mid-combat overwrite on Return-to-Title and hardened `restore_run_state()` to sanitize `blocked_enemy_ids`, `overclock_*`, `cooldown`, `hit_flash`, Vanguard HP, `temp_lock_timers`, `_r05_used_this_wave`, relic offer deduplication, and string `seed_value`.
  4. **Critical #4 (`C07` Ghost Card):** Wired `"spell_overdrive"`, `"spell_detonate"`, `"spell_cool_axes"` in `main_game.gd`.
  5. **Critical #5 (WebGL2 Autoplay & Controls):** Added `AudioManager.ensure_bgm_started()` (first gesture, `enter_gameplay_from_title()`, `set_muted(false)`) and `toggle_bgm()`.
  6. **Critical #6 (Thumbnail Stippling):** Enabled `mipmaps/generate=true` on all 55 Legend/Spell G-buffer & frame `.import` files + `filter_linear_mipmap` + continuous `textureLod` + `card_scale` micro-attenuation — completely eliminating Binder & Victory thumbnail stippling.
  7. **Important #7–#13:** Earned `M10_GRAND_COLLECTOR` (`count_high_tier_legends() >= 3`), Victory->Binder->END return preservation, Hazard III distinct dual-row Boss slam, accurate Shift/Overheat/Boss/Inspector formulas, 100% VI/EN purity (including final `overlays_ui.gd` & `btn_recall_prep` cleanup), `KEY_V` modal gate + pause preservation, `R06` crit feedback, inactive rail dimming, damage number scatter, and Inspector active Finish highlight.
- **Final Verification Gates (All PASS, 0 Errors):**
  - `compile_shaders.gd`: **10 / 10 OK**
  - `run_core_tests.gd`: **166 PASSED | 0 FAILED**
  - `test_ui_layout.gd`: **PASS (0 failures)** across `1280×720`, `1280×800`, `1536×720` in VI & EN
  - `run_balance_sim.gd` (350 runs): H0 `PURE_BUILD` `22.0%`, `SHIFT_SPAM` `4.0%`, `TACTICAL_OVERCLOCK` `94.0%`, H2 `TACTICAL_OVERCLOCK` `60.0%`
  - **Live Chrome WebGL2 (`http://127.0.0.1:8788/?v=0.60`):** `0` JS/WASM/WebGL2/404 errors; verified Title Hazard selector, 5 fanned luxury cards, range ring + `Q` hotkey, smooth Binder + Milestones tab, Pause Modal + `SEED #`, Return-to-Title Autosave & Continue Run persistence.
- **Final Independent Red-Team Re-Audit Verdict:** **9.5 / 10 — GO SIGN-OFF** (all 10 Steam dimensions `>= 9.2 / 10`!).
