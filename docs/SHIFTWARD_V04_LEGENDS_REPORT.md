# SHIFTWARD v0.4 — LEGENDS OF THE FAULTLINE

**Build Date:** 2026-12-18  
**Engine:** Godot 4.7.2 Stable (`GL Compatibility` — OpenGL 3.3 Desktop & WebGL2)  
**Target Platform:** Steam PC (Windows x64) + Always-On WebGL2 Playtest (`http://127.0.0.1:8788/`)  
**Languages:** Bilingual **Tiếng Việt (`VI`, default)** + **English (`EN`)** with bundled `Be Vietnam Pro` TTF fonts (SIL OFL 1.1) — 0 tofu glyphs.

---

## 1. Visual & Technical Dual-Pipeline Architecture

| Layer | Pipeline | Spec | Proof Asset |
|---|---|---|---|
| **Holo 3D Character Cards** | Nano Banana 3 → `BlacksoilShi/banana-relight-card` (`process-gbuffer.mjs --hi-res-albedo --size 480 --depth-gamma 1.22`) → `src/shaders/relight_holo_card.gdshader` | 12/12 Legends × 4 calibrated maps (`albedo/depth/normal/mask` = 48 maps), constant-bound Steep POM (`12+4` steps) + sRGB GGX physical relighting + **5 Finish Tiers** (`0=PBR`, `1=SAR Etch`, `2=Cosmos`, `3=SSR Prism 3D`, `4=24K Brushed Gold`) | `media/legends_holo_contact_sheet.png` |
| **2.5D Sprite-Stacked Legends** | Nano Banana 3 (2-Head Chibi 4-View Ortho) → `danielwh2/ply2d` (`views_to_slices.py --round`) + `tools/ply2d_to_shiftward.py` → `VoxelStackNode` (`voxel_slice_lit.gdshader`) | 12/12 Legends (`sx,sy ∈ [20..22]`, `sz ∈ [23..24] ≤ 26`), Material ID normal alpha (`255/192/128/64`), elemental base rings, live yaw aim, cloud shadows, Bayer firelight, `1.65×` Overclock surge & `2.15×` X-Ray Slices (`V`) | `media/legends_ply2d_contact_sheet.png` |
| **Highland Meadow Diorama** | Pure-2D `426×240` SubViewport upscaled `3×` nearest-neighbor (`highland_meadow.gdshader`) | 100K wildflower clusters, 5-layer mountain stream, unified vector wind field, stepped cloud shadows, strict physical depth sorting (`depth = y·cos(30°) + z·sin(30°)`) | `media/shot_00_title_screen.png` |

---

## 2. Complete 12-Legend Roster (`data/legends.json`, 6 Elements × 2 Legends)

| ID | Legend | Element | Slot | Rarity | Cost | ATK / DEF / BLK | Shift Vector | Overclock Ultimate |
|---|---|---|---|---|---:|---|---|---|
| `L01` | **IGNISIA**, Cinder Valkyrie | `PYRO` | `[HIGH]` | `R` | 1 | `160 / 90 / 0` | `ROW_SLIDE` | Cinder Detonate (Detonates Burn AOE) |
| `L02` | **VOLTAIR**, Archon of the Spire | `VOLT` | `[HIGH]` | `R` | 1 | `120 / 80 / 0` | `ROW_SLIDE` | Triad Arc Fence (Chains across Triad) |
| `L03` | **GLACIELLE**, Frostweaver Matron | `CRYO` | `[HIGH]` | `R` | 1 | `100 / 110 / 0` | `PIVOT_2X2` | Absolute Freeze (`1.5s` Hard Freeze) |
| `L04` | **KRONOS-IX**, The Siege Warden | `KINETIC` | `[HIGH]` | `SR` | 2 | `310 / 180 / 0` | `ROW_SLIDE` | Brass Meteors (3× Pierce Meteors) |
| `L05` | **ORRIK**, The Basalt Aegis | `KINETIC` | `[PATH]` | `SR` | 1 | `140 / 320 / 2` | `PIVOT_2X2` | Seismic Taunt (Pull + `1.2s` Stun + Heal) |
| `L06` | **VESPERA**, Obsidian Eclipse | `AETHER` | `[HIGH]` | `SSR` | 2 | `340 / 290 / 0` | `ANY` | Eclipse Singularity (Pull Back `1.2` + True DMG) |
| `L07` | **MALAKOR**, Blight Alchemist | `CORRODE` | `[HIGH]` | `SR` | 1 | `130 / 100 / 0` | `ROW_SLIDE` | Acid Deluge (`-12` Armor AOE down to `-35`) |
| `L08` | **SYLVARA**, Thorn Sentinel | `CORRODE` | `[PATH]` | `R` | 1 | `115 / 260 / 2` | `PIVOT_2X2` | Briar Vortex (`% Max HP` Venom + Full Heal) |
| `L09` | **PYROCLAST**, Forge Titan | `PYRO` | `[PATH]` | `SSR` | 2 | `240 / 340 / 3` | `ROW_SLIDE` | Magma Eruption (+ Lava Lanes on Heated Rows) |
| `L10` | **NYXARA**, Tempest Blade | `VOLT` | `[PATH]` | `SR` | 2 | `260 / 190 / 1` | `ROW_SLIDE` | Tempest Blitz (5× Slashes + Row-Shift Dash) |
| `L11` | **AURELION**, Prism Cantor | `AETHER` | `[HIGH]` | `SR` | 1 | `95 / 140 / 0` | `PIVOT_2X2` | Prism Refraction (`70%` Mirror + 8-Dir Conduits) |
| `L12` | **BOREAS**, Glacier Knight | `CRYO` | `[PATH]` | `SSR` | 2 | `170 / 380 / 3` | `PIVOT_2X2` | Glacier Cataclysm (Chill Aura + 5-Hit Ice Nova) |

Plus 6 Classic Tactical Spells & Slab Runes (`C05..C10`) = **18 Dual-Cast Cards**.

---

## 3. Core Gameplay & Single-Player Collector Systems

1. **Dual-Cast `[HIGH]` + `[PATH]` Vanguards (0% BFS Blocking):**
   - `Board6x6.is_walkable(idx)` remains strictly `true` on `PATH_SLAB` even with a Vanguard standing on it (`BfsPathValidator` invariant never broken).
   - `[PATH]` Vanguards pin `1–3` enemies, fight melee, trigger thorns/auras, **drag all blocked enemies onto the destination slab when shifted**, and retreat cleanly to `discard_pile` if HP hits `0`.
2. **Merge → Holo Awakening & `0.45s` 3D Parallax Cut-In:**
   - Duplicate drop upgrades `Lv1 (Base PBR)` → `Lv2 (+35% ATK/DEF + Cosmos/Etch)` → `Lv3 (+85% ATK/DEF + SSR Prism 3D)`.
   - Shifting into 3 distinct Elements (`AETHER` acts as Wildcard + `×1.35` Conduit + `+1.0s` Overclock) launches the **`0.45s` Holographic 3D Parallax Legend Cut-In Banner** (`src/ui/overclock_cutin.gd`) and signature Overclock Ultimates.
3. **100% Single-Player Collector Ownership (`user://shiftward_binder.json`, 0% P2W):**
   - **Booster Pack Reward Overlay:** Tear open 3 packs with diagonal scanline reveal rolling Finish Tier (`0..3` or engraved `24K Gold Heirloom`) + 1 of 6 **Tectonic Seals** (`SWIFT`, `VOLTAIC`, `COOLING`, `RESONANT`, `BULWARK`, `BLOODFORGE`).
   - **Collection Binder (`001/012`..`012/012`) & 360° Collector Inspector (`300×444`):** Interactive POM + GGX mouse tilt, 5 live Finish Tier buttons, and Front/Back card flip.
   - **Victory Heirloom Engraving:** Wave 5 Victory lets the player permanently engrave 1 MVP Legend as a **`24K Gold Heirloom`** (`WIN#01 · XX.Xk DMG`) into Binder, eligible to appear in future Booster Packs.

---

## 4. Automated QA Gates & 300-Run Monte Carlo Balance Proof

| QA Gate | Command | Result |
|---|---|---|
| **Gate 1 — Shaders (GL Compatibility / WebGL2)** | `tests/compile_shaders.gd` | **PASS — `9 / 9` shaders compiled** (including `relight_holo_card.gdshader` 18 uniforms & `voxel_slice_lit.gdshader` 17 uniforms) |
| **Gate 2 — SimCore Unit & Invariant Suite** | `tests/run_core_tests.gd` | **PASS — `49 / 49` tests, `0` failures** (`0.0348 ms/call` BFS, `[PATH]` Vanguard block/drag/retreat, `-35` Corrode armor, `AETHER` wildcard, Awakening `Lv1→3`, Binder persistence & 24K Heirloom) |
| **Gate 3 — Multi-Res UI, VI/EN & Binder Layout** | `tests/test_ui_layout.gd` | **PASS — `0` clipped controls** across `1280×720`, `1280×800`, `1536×720` (Title VI, Live HUD VI, Binder, 360° Inspector, Pause EN) |
| **Gate 4 — 300-Run Monte Carlo Balance Sim** | `tests/run_balance_sim.gd` | **PASS:** `PURE_BUILD` `14.0%` WinRate (AvgWave `4.79`), `SHIFT_SPAM` `1.0%` WinRate (AvgWave `3.36`), **`TACTICAL_OVERCLOCK` `91.0%` WinRate** (AvgWinHP `10.8/15`, Shift Ratio `55.4%`, Avg Overclocks `13.2`, Vanguard Blocks `45.8`) |
| **Exports & Live WebGL2** | Win64 + WebGL2 + Chrome Audit | `builds/shiftward_v0.4_win64.zip`, `builds/shiftward_v0.4_web_itchio.zip`, live WebGL2 server on `http://127.0.0.1:8788/` |
