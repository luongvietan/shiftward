# SHIFTWARD — Project Agent Rules (`D:\gamstu\shiftward`)

For any game-development task, load the `router` skill first and follow the skill it points to.

## Project Identity & Runtime

- **Game:** Holo 3D TCG × 2.5D `ply2d` Voxel-Slice × 6×6 Sliding-Slab Roguelike Tower Defense (`Godot 4.7.2-stable`, `GL Compatibility`, Bilingual `VI` / `EN`, 100% Single-Player).
- **Signature Fantasy:** Slide stone tectonic slabs on a crisp miniature highland board, drag pinned enemies with `[PATH]` Vanguards into tri-element `OVERCLOCK` alignments, and unleash holographic 3D collector Legends.
- **Local WebGL2 Server:** `python tools/serve_web.py 8788` → `http://127.0.0.1:8788/`
- **QA Commands:**
  - `Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/compile_shaders.gd`
  - `Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/run_core_tests.gd`
  - `Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/test_ui_layout.gd`
  - `Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/run_balance_sim.gd`

## Selective Skills Installed (`.agents/skills/` — 20 skills)

- **Core Anti-Slop (15):** `router`, `create-game-assets`, `game-visuals`, `game-ui-ux`, `godot-ui-control`, `godot-animation`, `godot-nodes-scenes`, `godot-resources`, `game-feel`, `audio-design`, `godot-audio`, `dialogue-systems`, `input-systems`, `web-game-playtest`, `game-loop`
- **Shiftward Specialists (5):**
  - `tower-defense` — 5-wave + Endless curve (`tools/td_curve_spec.json`), counter-play for Armor/Phase-Blink/Boss, targeting priorities.
  - `card-game` — Energy/Shift/Draw economy, Spell vs Legend power budget, deterministic trigger resolution.
  - `godot-shaders` + `shader-programming` — calibrate POM+GGX holo card glare/roughness, highland atmosphere lighting, WebGL2 `pow()` safety.
  - `performance-optimization` — keep 10 custom shaders + 217 PNGs smooth at 60 FPS in WebGL2 browsers.

## Project-Specific Anti-Slop Rules

- **Ban 40%-Width Tutorial Sidebars:** Never pin dense rulebooks (`KÍNH SOI CHIẾN THUẬT`, `TECTONIC RULES`, multi-line wave lists, verbose `NHẬT KÝ TRẬN ĐẤU`) permanently across the left/right edges (`media/shot_06_boss_combat.png`). Move rules into an on-demand `[H]` Field Guide modal and compact hover tooltips so the **6×6 sliding board commands >= 65% of screen focus**.
- **Zero Combat Text Overlap:** Floating damage numbers, `QUÁ TẢI ×3.5!`, `XUẤT PHÁT`, and Boss HP bars must NEVER collide into an unreadable text pile (`media/shot_06_boss_combat.png`). Use coalesced damage numbers, lane-staggered status tags, and dedicated top-safe zones for Boss/Overclock callouts.
- **Unify the 3-Way Art Style Clash:** Harmonize ultra-detailed anime POM holo cards (`media/legends_holo_contact_sheet.png`), chunky nearest-neighbor voxel diorama, ornate spell cards, and flat dark-slate UI chrome through one cohesive palette, border language, and background contrast discipline. Tone down noisy falling petals/specks behind the board during combat.
- **Give 12 Legends Real Voices (Zero Cliché Clones):** Avoid generic gacha bio clichés and coordinate naming with sibling studio projects (note: `Vespera` already clashes with `warclock` — give each Legend distinct characterization & short combat barks via `dialogue-systems` + `anti-slop`).
- **Steam AI Disclosure Hygiene:** Keep `assets/asset-manifest.json` accurately tracking every pre-generated Nano Banana 3 / G-buffer asset.

## Prioritized Anti-Slop Roadmap

### P0 — Critical Quality Blockers
1. **De-Clutter Combat HUD & Eliminate All Text/Callout Overlaps** (`game-ui-ux` + `godot-ui-control` + `game-feel`)
   - Files: `src/view/main_game.gd`, `src/ui/overlays_ui.gd`, `src/ui/shiftward_theme.gd`, `src/view/board_diorama.gd`.
   - Fix: Collapse persistent left/right tutorial walls into compact icons/hover popovers + `[H]` Codex; expand the 6×6 board viewport; implement deterministic non-overlapping lanes & coalescing for damage numbers, `XUẤT PHÁT`/`LÕI`, and Overclock banners.
2. **Harmonize Visual Hierarchy Across Holo Cards, Voxel Board & Spell Cards** (`create-game-assets` + `game-visuals` + `godot-shaders` + `shader-programming`)
   - Files: `docs/art-direction-brief.md`, `src/ui/card_widget.gd`, `src/shaders/highland_meadow.gdshader`, `src/shaders/relight_holo_card.gdshader`, `src/shaders/voxel_slice_lit.gdshader`, `src/ui/shiftward_theme.gd`.
   - Fix: Calm background petal/terrain noise so units & path previews pop cleanly; align UI chrome with the obsidian-and-antique-brass card language; ensure hand-scale Spell card text (`C05–C10`) is legible at `1280×720` without squinting.
3. **Tighten Cut-In Overclock & Slab-Shift Combat Feel** (`godot-animation` + `game-feel`)
   - Files: `src/ui/overclock_cutin.gd`, `src/view/juice_controller.gd`, `src/view/voxel_stack_node.gd`, `src/view/board_diorama.gd`.
   - Fix: Give sliding stone slabs tactile weight, dust bursts, and clear dragged-enemy motion; make `OverclockCutIn` punchy (`<= 0.45s`) without hiding critical HP bars or blocking player input recovery.

### P1 — Gameplay Balance, Legend Barks & Adaptive Audio
4. **Re-Audit Dual TD × Deckbuilder Balance Across Hazard 0–3 & Endless** (`tower-defense` + `card-game`)
   - Files: `data/waves.json`, `data/cards.json`, `data/legends.json`, `data/relics.json`, `src/core/damage_pipeline.gd`, `src/core/deck_controller.gd`, `tools/td_curve_spec.json`.
   - Fix: Verify Build vs Shift vs Spell power budgets so static tower play genuinely fails while tactical sliding shines across all 6 elements.
5. **Add Legend Combat Barks & Boss Encounter Dialogue** (`dialogue-systems` + `anti-slop` + `humanizer`)
   - Files: `data/legends.json`, new `data/legend_barks.json`, `src/ui/overclock_cutin.gd`.
   - Fix: Trigger crisp 1-line character barks on deploy, tri-element Overclock combos, and Boss phase locks so the 12 Holo Legends feel alive.
6. **Upgrade Prep/Combat/Boss Adaptive Music & Elemental Audio Polish** (`audio-design` + `godot-audio`)
   - Files: `src/autoloads/audio_manager.gd`, `assets/audio/`.
   - Fix: Migrate manual drift-resync WAV switching to `AudioStreamSynchronized` / `AudioStreamInteractive` with clean elemental impact signatures.

### P2 — WebGL2 Performance, Architecture & Live Verification
7. **Profile 10-Shader + 217-PNG WebGL2 Frame Times & Warm Shaders** (`performance-optimization`)
   - Files: `tools/frame_stats.gd`, `src/view/board_diorama.gd`, `src/ui/art_registry.gd`.
   - Eliminate first-use shader compile hitches on Overclock Cut-In and Booster Pack reveal.
8. **Clean Raw `KEY_*` Reads & Extract Composable Scenes/Resources** (`input-systems` + `godot-nodes-scenes` + `godot-resources`)
   - Files: `src/input/input_bindings.gd`, `src/view/main_game.tscn`, `src/ui/card_widget.gd`, `src/view/voxel_stack_node.gd`, `src/ui/overclock_cutin.gd` (extract into dedicated `.tscn` sub-scenes).
9. **End-to-End Browser Playtest on WebGL2** (`web-game-playtest` + `game-loop`)
   - Verify Deploy → Shift → Overclock Cut-In → Boss Wave 5 → Booster Pack → Binder 360° Inspector on `http://127.0.0.1:8788/` across `1280×720` & `1280×800` in both `VI` & `EN`.
