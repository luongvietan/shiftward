# SHIFTWARD v0.4 — Awesome GameDev Agent Skills Visual & Gameplay Upgrade Plan

**Spec Authority:** `tools/external/awesome-gamedev-skills/*.md` (`tower-defense`, `card-game`, `roguelike`, `game-visuals`, `game-feel`, `game-ui-ux`, `audio-design`, `camera-systems`, `shader-programming`, `godot-shaders`, `godot-ui-control`).
**Branch:** `feat/gamedev-skills-polish` (isolated off `master` `3d710aa`).
**Engine:** Godot 4.7.2 (`GL Compatibility` — OpenGL 3.3 + WebGL2).

---

## Global Constraints (Bind ALL Tasks & Reviewers)

1. **Zero Regressions on Existing QA Gates:**
   - `res://tests/compile_shaders.gd` MUST compile ALL shaders with 0 errors and stay 100% WebGL2 / GLES3 safe (NO early `return` inside fragment shaders if any branch ambiguity; constant-bound loops only).
   - `res://tests/run_core_tests.gd` MUST report `0 FAILED` with pristine output (every existing 49 assertions + all new task assertions pass).
   - `res://tests/test_ui_layout.gd` MUST report `PASS (0 failures)` across `(1280, 720)`, `(1280, 800)`, and `(1536, 720)` in both VI and EN.
2. **Core Architecture Invariants:**
   - `SimEngine` (`src/core/*`) MUST remain 100% pure headless deterministic simulation (no SceneTree/Node/DisplayServer calls, uses `SeededRng` streams exclusively — never global `randf()`!).
   - BFS Anti-Blocking invariant MUST never be broken (`[PATH]` Vanguards remain walkable; `BfsPathValidator` guarantees spawn→goal connectivity on every shift).
   - **3-Layer Holo TCG Cards & 0% Skeletal Animation** MUST remain intact (`relight_holo_card.gdshader`, `card_frame_foil.gdshader`, `VoxelStackNode` slice rendering untouched in fidelity).
   - **Bilingual VI/EN (`Loc`):** Every new user-facing UI label, button, tooltip, and toast MUST have both Vietnamese and English entries in `src/autoloads/loc.gd`.
   - **Accessibility (`game-feel` + `game-ui-ux`):** All flashes/shake/audio controls must respect `shake_strength`, `reduce_flashing` (WCAG 2.3.1: `<= 3/sec` large flashes, soft tint replacement), and clean rest-state snap on exit/reset.
   - **Godot Binary for Verification:** `C:\Users\admin\AppData\Local\Programs\Godot\4.7.2\Godot_v4.7.2-stable_win64_console.exe` from `d:\gamstu\shiftward`.

---

## Task 1 — Core Gameplay Depth (`tower-defense` + `card-game` Skills)

**Owned Files:**
- `src/core/deck_controller.gd`
- `src/core/sim_engine.gd`
- `tests/run_core_tests.gd`

**Requirements:**
1. **Per-Legend Targeting Priorities (`tower-defense` Workflow & Economy Table):**
   - Constant `TARGET_MODES: Array[String] = ["FIRST", "STRONGEST", "WEAKEST", "CLOSEST"]` on `SimEngine`.
   - Every tower dictionary placed in `_place_tower_internal()` initializes `"targeting_mode": "FIRST"`.
   - Public method `cycle_tower_targeting(tid: int) -> String`: advances `towers[tid]["targeting_mode"]` cyclically through `TARGET_MODES`, emits `"tower_targeting_changed"` (`{ "tower_id", "mode", "cell_idx" }`), and returns the new mode (or `""` if `tid` invalid).
   - Update `_find_best_target_for_legend()` & `_find_best_enemy_in_range(fx, fy, max_range, mode := "FIRST")`:
     - `[PATH]` Vanguards still attack enemies they are actively blocking first.
     - Otherwise, honor `mode`:
       - `"FIRST"`: smallest `dist_field[idx]` (most path progress toward goal — even if another enemy is geometrically closer!). Tie-break by lower Euclidean distance to goal `(goal_fx, goal_fy)`.
       - `"STRONGEST"`: highest current `hp` (tie-break: closest to goal).
       - `"WEAKEST"`: lowest current `hp` (tie-break: closest to goal).
       - `"CLOSEST"`: smallest Euclidean distance to tower `(fx, fy)`.
2. **Tactical Recall / Reposition (`tower-defense` Economy Table: Sell/Recall refund):**
   - Public method `recall_legend(tid: int) -> Dictionary` on `SimEngine`:
     - Allowed during `Phase.WAVE_PREP` or `Phase.WAVE_COMBAT` if `towers.has(tid)`.
     - Rejects synthetic pre-placed starter Garrison Legends (`int(card_inst.get("uid", -1)) < 0`) with `{ "ok": false, "reason": "GARRISON_LOCKED" }` so deck conservation stays 100% strict (no untracked SSR minting).
     - Pushes undo snapshot first if in `Phase.WAVE_PREP`.
     - Releases any enemies blocked by `tid` (`_release_vanguard_blocks(tid)`), clears `board.tower_ids[cell_idx] = -1`, erases `tid` from `towers`.
     - Returns the Legend's preserved `card_inst` (with its exact `uid >= 0`, `finish_tier`, `seal_id`, `bonus_atk`, `bonus_def`, `battle_mark`) back into `deck.discard_pile` (or `deck.hand` during `Phase.WAVE_PREP` if `deck.hand.size() < DeckController.MAX_HAND_SIZE`, else `deck.discard_pile`) so NO card instance is ever lost or duplicated!
     - Refund: during `Phase.WAVE_PREP`, refunds `mini(1, deploy_cost)` Energy (clamped `<= deck.max_energy + 1`, never exceeding actual cost) + `0` Gold (repositioning without infinite Gold/Energy farming!); during `Phase.WAVE_COMBAT`, refunds `0` Energy + `15` Gold (repositioning possible, never free!).
     - Recomputes path & conduits (`_recompute_path_and_conduits()`), emits `"legend_recalled"` (`{ "tower_id", "def_id", "cell_idx", "energy_refund", "gold_refund", "returned_to_hand" }`), returns `{ "ok": true, ... }`.
3. **Prep Mulligan (`card-game` Gotcha: visible redraw tool instead of hidden pity):**
   - On `DeckController`: add `mulligan_used_this_wave: bool = false` (reset to `false` in `start_wave_hand()`, persisted in `serialize_state()` / `restore_state()`).
   - Add `DeckController.mulligan_hand() -> Dictionary`:
     - Fails cleanly if `mulligan_used_this_wave` is already `true` or `hand.is_empty()`.
     - Moves all current `hand` cards back into `draw_pile`, shuffles `draw_pile` via `rng.shuffle("deck", draw_pile)`, marks `mulligan_used_this_wave = true`, draws `mini(BASE_HAND_DRAW, draw_pile.size() + discard_pile.size())` cards, and returns `{ "ok": true, "drawn": hand.size() }`.
   - Expose `SimEngine.mulligan_prep_hand() -> Dictionary` (valid ONLY in `Phase.PREP`, emits `"hand_mulliganed"`).
4. **Limbo Resolution Zone & Deck Zone Invariant Checker (`card-game` Pattern 1 & Step 6):**
   - Add `limbo: Array[Dictionary] = []` to `DeckController` (cleared on `reset_piles_for_run()`, included in `serialize_state()` / `restore_state()`).
   - Add `move_hand_to_limbo(card_uid: int) -> Dictionary` and `finish_limbo_card(card_uid: int, to_board: bool = false) -> Dictionary`:
     - During `SimEngine.play_card_build_or_cast()` and `SimEngine.play_card_shift()`, move the played card into `limbo` BEFORE executing spell/shift bonus draw effects (`_execute_spell` / `_apply_shift_card_bonus`), then move it from `limbo` to `discard_pile` (or hold on board for deployed Legend) AFTER effects resolve — preventing a draw-on-play spell (like `C05 Faultline Spark`) from ever reshuffling itself back into `draw_pile`!
   - Add `DeckController.verify_zone_invariants(board_card_uids: Array[int] = []) -> Dictionary` returning `{ "ok": bool, "total_tracked": int, "expected": int, "duplicates": Array, "missing": Array }` verifying every `master_deck` card `uid` appears in **exactly one** of `{ draw_pile, hand, discard_pile, limbo, board_card_uids }`.
5. **Next-Wave Threat Preview (`tower-defense` Step 5 & Gotcha):**
   - Add `SimEngine.get_next_wave_preview() -> Dictionary`: returns preview for `wave_index + 1` (or current wave if before wave 1, or `{ "final_wave": true }` on Wave 5), including `{ "wave", "title", "hp_mult", "intent_summary", "counts": { enemy_id: total_count }, "has_boss": bool }`.
6. **Tests (`tests/run_core_tests.gd`):**
   - Verify all 4 targeting modes (`FIRST` picks enemy with smaller `dist_field` even when farther from tower; `STRONGEST` picks highest HP; `WEAKEST` picks lowest HP; `CLOSEST` picks smallest distance).
   - Verify `recall_legend()` in Prep & Combat (refunds, block release, card conservation via `verify_zone_invariants`).
   - Verify `mulligan_prep_hand()` succeeds once in Prep, rejects second call, rejects during Combat, preserves all card UIDs.
   - Verify Limbo resolution prevents `C05 Faultline Spark` from reshuffling itself when draw pile is empty on play.
   - Verify `card-game` Step 6: 250-turn seeded random draw/discard/play zone invariant stress test + Fisher-Yates shuffle uniformity chi-square test (`< 41.6` for 4-card deck over 12,000 shuffles, `df = 23`).
   - Verify `get_next_wave_preview()` reports Wave 2 Sprinters during Wave 1 and `final_wave = true` on Wave 5.

---

## Task 2 — Visual Atmosphere, Diorama Readability & Combat VFX (`game-visuals` + `shader-programming` + `tower-defense` Skills)

**Owned Files:**
- `src/shaders/highland_meadow.gdshader`
- `src/view/board_diorama.gd`

**Requirements:**
1. **Sunlit Water Glints & Drifting Meadow Petals/Motes (`game-visuals` Match Table):**
   - In `src/shaders/highland_meadow.gdshader` (100% WebGL2 safe, zero aliasing shimmer):
     - Add crisp 1px world-locked **sunlit stream sparkle glints** (`in_water > 0.5`) modulated by `cloud < 0.5` and wave crest phase so water gleams subtly in sunlit patches without buzzing.
     - Add gentle **wind-carried highland petals / sunlit golden dust motes** (sparse, restrained accent — `game-visuals` Gotcha: *"confine brightest accents to a few places; never compete with real gameplay pickups"*).
2. **Interactive Isometric Attack Range Ring & Targeting Mode Badge (`board_diorama.gd`):**
   - Add `selected_tower_id: int = -1` property on `BoardDiorama`.
   - When `selected_tower_id != -1` (or hovering a Legend cell while not dragging a card, or dragging a Legend card over a valid build cell!), draw a crisp **isometric elliptical Attack Range Ring** on the 6×6 stone plane (element-colored outer ring + soft 10% translucent fill + subtle range tick notches) matching the Legend's exact `range` (including Lv2 `+0.25` / Lv3 `+0.20`!).
   - When a Legend is deployed, display a subtle crisp compact **Targeting Mode pill (`1ST` / `MAX` / `MIN` / `NEAR`)** above it ONLY when selected or when mode != `"FIRST"` so the board stays clean by default!
3. **Boss Row-Lock Slam World-Space Telegraph (`tower-defense` + `roguelike` Gotcha):**
   - Add `notify_boss_slam_telegraph(row: int, duration: float)` on `BoardDiorama` (tracked in `_boss_telegraph_row` + `_boss_telegraph_timer` + `_boss_telegraph_max`, ticked in `tick_visuals(dt)`).
   - While `_boss_telegraph_timer > 0.0`, draw an unmistakable **pulsing crimson warning hazard overlay** across all 6 tiles of `_boss_telegraph_row` (animated inward chevron/warning border + crisp shrinking countdown bar on the row edge) so players can shift Legends out of the row BEFORE the slam locks it!
4. **World-Space Vanguard HP + Block Pip Indicators & Enhanced Elemental Impact Decals (`board_diorama.gd`):**
   - Beneath every `[PATH]` Vanguard Legend, render a super-crisp micro **HP bar + Block Pip squares** (filled cyan/gold pips = currently blocking enemies, hollow pips = remaining block slots!) so Vanguard tanking pressure reads instantly on the 426×240 diorama!
   - Add lightweight pooled **elemental ground impact decals** (`notify_impact_decal(fx, fy, tag)` — max 24 active, 1.1s fade: ember scorch for PYRO, frost hex for CRYO, acid splat for CORRODE, volt arc scar for VOLT, void ring for AETHER, dust crater for KINETIC) + **tapered glowing projectile trails** (`3`-segment trail behind projectiles in `_draw_foreground_overlay`) + **muzzle flash pips** on `notify_tower_recoil(tid)`!
   - Respect `reduce_flashing: bool = false` flag on `BoardDiorama` (replaces bright white flash spikes with smooth elemental tint).

---

## Task 3 — Tiered Game Feel, Camera Micro-Zoom & Adaptive Audio Mixing (`game-feel` + `camera-systems` + `audio-design` Skills)

**Owned Files:**
- `src/view/juice_controller.gd`
- `src/autoloads/audio_manager.gd`

**Requirements:**
1. **Tiered Feedback Bundle, Real-Time Trauma & WCAG 2.3.1 Accessibility (`game-feel` + `camera-systems`):**
   - Add `enum FeedbackTier { SMALL, MEDIUM, LARGE }` and unified `feedback(tier: int, pos: Vector2, color: Color = Color.WHITE) -> void` on `JuiceController`:
     - `SMALL`: trauma `+0.12`, no hit-stop, 3 micro-particles.
     - `MEDIUM`: trauma `+0.34`, hit-stop `0.045s` (capped/non-stacking during active stop!), 10 particles.
     - `LARGE`: trauma `+0.78`, hit-stop `0.105s`, 24 particles, shockwave ring, subtle camera micro-zoom punch (`zoom_punch = 0.032`).
   - Add accessibility properties:
     - `shake_strength: float = 1.0` (0.0, 0.5, 1.0 — scales `shake_offset` smoothly; keeps `shake_enabled` backward-compatible).
     - `reduce_flashing: bool = false`: enforces WCAG 2.3.1 (caps large flash bursts at `<= 3` per rolling 1.0s window, and when `reduce_flashing == true`, converts harsh flash vignettes into calm 35% low-contrast amber/crimson edge tints!).
   - Add **Camera Micro-Zoom & Rest-Snap (`camera-systems` + `game-feel` Gotcha):**
     - Expose `zoom_offset: float = 0.0` (decays smoothly to exact `0.0` in real time using `raw_dt` so zoom NEVER drifts or freezes off-center during hit-stop!).
     - Ensure overlapping hit-stops share one deadline (`maxf(hit_stop_remaining, duration)` and ignore minor hit-stop requests during an already-active stop per `game-feel` Gotcha!) and reset cleanly in `reset_all()`.
   - Add **Overclock Streak Tracker (`record_overclock_streak(pos, mult)`)**: displays punchy scaled `TRANS_BACK`-eased popups (`OVERCLOCK ×3.5! · CHAIN #2!`)!
2. **Audio Bus Architecture, Squared dB Slider Mapping, BGM Ducking & SFX Anti-Machine-Gun (`audio-design` Patterns 1, 2, 3):**
   - Add dedicated **`BGM_Duck`** bus between `BGM_Bus` and `Master` (`BGM_Bus -> BGM_Duck -> Master`) so dynamic ducking NEVER overwrites the player's Music volume slider (`audio-design` Gotcha!).
   - Add `set_bus_volume_slider(bus_name: String, slider01: float) -> void` implementing `audio-design` Pattern 1: clamps `0..1`, mutes bus cleanly at `<= 0.001`, applies squared gain `gain * gain` via `linear_to_db(gain * gain)` (persisted in `sfx_slider` / `bgm_slider` floats so UI sliders reflect exact state!).
   - Add `duck_bgm(duration_sec: float = 0.55, depth_db: float = -7.5) -> void`: smoothly dips `BGM_Duck` (fast 25ms attack, smooth 380ms release — zero pumping!).
   - Add subtle **±1.5 dB volume jitter** (`vol_jitter_db := 1.5` on `SFX_Combat`) alongside pitch jitter in `play_sfx()` to kill repetitive "machine-gun" combat SFX!
   - Support headless-safe state updates (`sfx_slider`, `bgm_slider`, `duck_bgm`) even when `DisplayServer.get_name() == "headless"` so unit tests can assert slider/mute state cleanly without crashing.

---

## Task 4 — Tactical HUD Controls, Next-Wave Preview, Settings Accessibility & Full Wiring (`game-ui-ux` + `godot-ui-control` + `main_game` Integration)

**Owned Files:**
- `src/autoloads/loc.gd`
- `src/ui/overlays_ui.gd`
- `src/view/main_game.gd`
- `tests/test_ui_layout.gd`

**Requirements:**
1. **Bilingual VI/EN Strings (`src/autoloads/loc.gd`):**
   - Add complete VI & EN keys for:
     - Targeting modes (`tgt_first`, `tgt_strongest`, `tgt_weakest`, `tgt_closest`, `btn_targeting`, `btn_recall`, `toast_recalled`, `toast_targeting_changed`)
     - Prep Mulligan (`btn_mulligan`, `btn_mulligan_used`, `toast_mulligan`)
     - Next-Wave Preview (`next_wave_hdr`, `next_wave_final`, `boss_telegraph_warn`)
     - Settings / Accessibility (`lbl_sfx_vol`, `lbl_bgm_vol`, `lbl_shake_strength`, `lbl_reduce_flash`, `opt_off`, `opt_half`, `opt_full`)
2. **Interactive Placed-Legend Tactical Action Bar + Prep Mulligan + Next-Wave Preview (`src/view/main_game.gd`):**
   - **Click placed Legend on 6×6 board** (when not dragging a card): selects that Legend (`diorama.selected_tower_id = tid`), draws its isometric attack range ring, and reveals a sleek compact **Legend Action Pill** (anchored cleanly above the bottom-right Start/Combat panel or inside the right inspector — ZERO overlap with board or cards!) containing:
     - Legend Name + Lv + Targeting Cycle button (`Mục tiêu: ĐẦU` / `Target: FIRST` — clicking calls `sim.cycle_tower_targeting(tid)` + tactile SFX + updates diorama badge!).
     - Recall button (`Thu hồi (+1E)` / `Recall (+1E)` in Prep, `Thu hồi (+15V)` / `Recall (+15G)` in Combat; disabled with tooltip for starter Garrison Legends whose `card_inst.uid < 0` — clicking calls `sim.recall_legend(tid)` + `JuiceController.feedback(SMALL, ...)`!).
     - Clicking an empty board cell or pressing `Esc` clears selection cleanly.
   - **Prep Mulligan Button (`Đổi Bài 1×` / `Mulligan 1×`)**: Placed cleanly in the left Energy/Deck card beside `< Hoàn Tác (Z)` during Prep; calls `sim.mulligan_prep_hand()`, triggers `card_draw` SFX, disables after use or during Combat.
   - **Next-Wave Threat Preview**: Inside the top-left Wave Briefing card, add a crisp 2-line **Next Wave Preview** footer populated from `sim.get_next_wave_preview()` (localized VI/EN).
   - **Wire Task 2 & Task 3 Events in `main_game.gd`:**
     - `boss_slam_telegraph` -> `diorama.notify_boss_slam_telegraph(row, 2.0)` + `AudioManager.duck_bgm(0.65, -8.0)` + `juice.feedback(MEDIUM, ...)` + localized warning toast!
     - `overclock_triggered` -> `AudioManager.duck_bgm(0.55, -7.5)` + `juice.feedback(LARGE, ...)` + `juice.record_overclock_streak(...)`!
     - `enemy_damaged` -> `diorama.notify_impact_decal(fx, fy, tag)` (throttled cleanly on direct hits, not DOT ticks!)
     - `enemy_killed` (boss) -> `juice.feedback(LARGE, ...)` + `AudioManager.duck_bgm(0.75, -8.5)`!
     - Apply `juice.zoom_offset` subtly to the diorama container's scale (centered around diorama center, snapped cleanly to `1.0` when `zoom_offset == 0.0`!).
3. **Pause / Settings Accessibility & Audio Controls (`src/ui/overlays_ui.gd`):**
   - Inside the Pause Modal (`pause_modal`), add clean, compact, gamepad-navigable controls:
     - **Music Volume slider (`0–100%`)** wired to `AudioManager.set_bus_volume_slider("BGM_Bus", val)`.
     - **SFX Volume slider (`0–100%`)** wired to `AudioManager.set_bus_volume_slider("SFX_Tactile", val)` + `SFX_Combat` + `SFX_Combo`.
     - **Shake Strength cycler (`0% / 50% / 100%`)** wired to `juice.shake_strength`.
     - **Reduce Flashing toggle (`ON / OFF`)** wired to `juice.reduce_flashing` & `diorama.reduce_flashing`.
   - Maintain crisp **Modal Focus Trap (`game-ui-ux` Gotcha)** and ensure `ResumeButton` grabs focus cleanly on open (`test_ui_layout.gd` requirement!).
4. **UI Layout & Focus Regression Coverage (`tests/test_ui_layout.gd`):**
   - Extend `tests/test_ui_layout.gd` to assert:
     - Prep Mulligan button exists, is visible and unclipped on all 3 resolutions (`1280×720`, `1280×800`, `1536×720`).
     - Next-Wave Preview label is non-empty and unclipped.
     - Pause Modal contains the new Audio sliders + Shake Strength + Reduce Flashing controls, zero clipped controls, and `ResumeButton` retains initial focus!
     - Clicking/selecting a deployed Legend shows the Tactical Action Pill unclipped without overlapping hand cards.

---

## Cross-Task Interface Contracts

| Producer | Consumer | Contract |
|---|---|---|
| Task 1 (`SimEngine`) | Task 2 (`BoardDiorama`) | `t["targeting_mode"]` (`"FIRST"\|"STRONGEST"\|"WEAKEST"\|"CLOSEST"`), `t["block_cap"]`, `t["blocked_enemy_ids"]`, `t["hp"]`, `t["max_hp"]` |
| Task 1 (`SimEngine`) | Task 4 (`MainGame`) | `cycle_tower_targeting(tid) -> String`, `recall_legend(tid) -> Dictionary`, `mulligan_prep_hand() -> Dictionary`, `get_next_wave_preview() -> Dictionary` |
| Task 2 (`BoardDiorama`) | Task 4 (`MainGame`) | `selected_tower_id: int`, `reduce_flashing: bool`, `notify_boss_slam_telegraph(row, dur)`, `notify_impact_decal(fx, fy, tag)` |
| Task 3 (`JuiceController`) | Task 4 (`MainGame`, `OverlaysUI`) | `FeedbackTier`, `feedback(tier, pos, col)`, `record_overclock_streak(pos, mult)`, `shake_strength: float`, `reduce_flashing: bool`, `zoom_offset: float` |
| Task 3 (`AudioManager`) | Task 4 (`MainGame`, `OverlaysUI`) | `set_bus_volume_slider(bus_name, slider01)`, `duck_bgm(dur, depth_db)`, `sfx_slider: float`, `bgm_slider: float` |
