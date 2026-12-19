# SHIFTWARD — Reference-Driven Visual, Camera, UI/UX & VFX Upgrade Spec

**Date:** 2026-12-19
**Branch:** `feat/gamedev-skills-polish` (baseline `bb712f9`)
**Verified Visual Benchmarks Inspected:**
1. **Into the Breach** (`gameuidatabase.com` id=483) — Vertical soil/bedrock island cutaway edges, zero-clutter 4-corner slate HUD, red danger hatching, yellow push arrows, crisp tactical clarity.
2. **Isle of Arrows** (`igdb.com/games/isle-of-arrows/presskit`) — Tall carved stone cliff buttresses & archways descending into mist, animated waterfall ribbon off cliff edge, slow volumetric layered clouds (replacing noisy specks), white wireframe placement preview grid, ultra-clean top pill & compact hand tray.
3. **Thronefall** (`igdb.com/games/thronefall/presskit`) — Elevated 35°–40° miniature command angle, hard-edged 45° directional contact shadows, matte desaturated twilight valley ground vs bright high-chroma projectiles & melee slash arcs, minimal chrome during combat.
4. **Bad North** (`igdb.com/games/bad-north/presskit`) — Stepped cliff elevation, dark carved arch openings, concentric shoreline foam rings, crisp silhouette contrast.
5. **Balatro** (`gameuidatabase.com` id=1935) — Recessed tabletop hand shelf, heavy card drop shadows, gentle fanned arc, punchy coalesced multiplier juice.
6. **Tactical Breach Wizards** (`igdb.com/games/tactical-breach-wizards/presskit`) — Warm amber torch braziers vs cool cyan arcane shields (warm/cool focal separation), crisp floor tile outlines, punchy in-character 1-line tactical barks.

---

## Pass A — Camera Rig (Zoom, Parallax, Pitch Angle) & Floating Citadel Diorama Architecture
- **Owned Files:** `src/shaders/highland_meadow.gdshader`, `src/view/board_diorama.gd`, `src/view/main_game.gd`
- **Upgrades:**
  1. **Monumental Floating Citadel Viaduct Cutaway (`board_diorama.gd`):**
     - Deepen the two front cutaway faces (`x = 5` & `y = 5`) into tall carved obsidian-and-basalt **viaduct piers & Gothic arched buttresses** (`~22px` architectural masonry depth fading into shadowed cliff strata & river foam below, inspired by *Isle of Arrows* & *Into the Breach*!).
     - Distinct **Elevation Separation** between `[HIGH]` Foundation pedestals (raised `+3px` chamfered obsidian bastion blocks with burnished antique-gold corner filigree) and `[PATH]` tactical trenches (recessed sunken cobblestone channel with crisp glowing flow chevrons).
     - **Animated Pixel Waterfall Cascade** pouring off the southern viaduct channel into a churning whitewater foam pool + rising valley mist!
     - **4 Carved Corner Fire-Braziers** at the viaduct corners emitting warm flickering honey-gold flame pixels & localized firelight bounce against the cool twilight sanctuary mist (*Tactical Breach Wizards* warm/cool contrast!).
  2. **Calm Volumetric Valley Atmosphere (`highland_meadow.gdshader`):**
     - Replace the noisy scattered pink/white confetti specks (`eval_ambient_mote` clutter flagged by `AGENTS.md`) with **broad, slow-drifting layered volumetric valley mist/cloud banks** (*Isle of Arrows*), soft concentric shoreline foam ripples along the riverbanks, subtle atmospheric depth-haze framing the outer edges, and only 4–6 ultra-restrained slow fireflies/embers far outside the board footprint!
  3. **Interactive Tactical Camera Rig (`board_diorama.gd` + `main_game.gd`):**
     - **Smooth Tactical Zoom (`0.94×` .. `1.28×`):** Mouse wheel & `+`/`-`/`0` hotkeys (plus compact UI pill in Pass C), with exact inverse `screen_to_world()` / `world_to_screen()` so clicking & card-dragging stay 100% pixel-exact at ANY zoom level!
     - **Selectable Camera Pitch Angle (`26.5° Classic` ↔ `33° Elevated Command`, hotkey `C`):** Smoothly transitions board isometric vertical projection (`TILE_H` squash & `voxel_slice_lit` `iso_squash`) so players can inspect deeper elevated diorama architecture (*Thronefall / Isle of Arrows* angle!) with exact hit-testing preserved!
     - **Subtle 2.5D Mouse Depth Parallax:** Gentle `±4px` smooth parallax offset between background meadow/mist (`highland_meadow.gdshader` `camera_parallax` uniform) and foreground stone viaduct (automatically disabled when `shake_strength == 0.0` for motion-sensitive accessibility!).

## Pass B — 2.5D Voxel Silhouette Polish, 6-Element Combat VFX, Slab-Shift Weight & Coalesced Numbers
- **Owned Files:** `src/shaders/voxel_slice_lit.gdshader`, `src/view/voxel_stack_node.gd`, `src/view/board_diorama.gd`, `src/view/juice_controller.gd`, `src/view/main_game.gd`
- **Upgrades:**
  1. **Voxel Silhouette Contrast & Living Micro-Motion (`voxel_slice_lit.gdshader`, `voxel_stack_node.gd`, `board_diorama.gd`):**
     - Add crisp **45° directional grounded drop shadows** under every Legend, enemy, and tree (*Thronefall* grounding!).
     - Add subtle **top-rim hero backlight + dark contact AO** in `voxel_slice_lit.gdshader` + gentle living **idle breathing bob** (`1px` periodic micro-scale) and snappy **squash-and-stretch landing bounce** on Legend Deploy!
  2. **6 Iconic Elemental Combat VFX Signatures (`board_diorama.gd`):**
     - `PYRO` (`KAZURA`): Sweeping **crimson-gold crescent wyrm-slash arc** + rising ember sparks.
     - `VOLT` (`MORRIGAN`): **Jagged multi-segment branching white-cyan chain-lightning forks** jumping across chained targets!
     - `CORRODE` (`QINGLING`): Dual **emerald-jade railgun tracer beams** + acid droplet splash burst.
     - `CRYO` (`LINGXIA`): Spinning **azure crystal ice-sword projectile** + **hexagonal frost nova burst** + translucent **crystalline ice cage** encasing frozen enemies!
     - `KINETIC` (`ROSALYN`): Shimmering **golden mirror-shard fan reflection** + concentric **seismic golden shockwave rings**!
     - `AETHER` (`VESPERA`): Sweeping **obsidian-violet eclipse crescent wave** + rotating **gravity singularity vortex rings**!
  3. **Tactile Slab-Shift Weight & Enemy Death Shatter (`board_diorama.gd`):**
     - When sliding a row or pivoting `2×2`, emit **carved stone dust puff clouds** + **tectonic golden friction sparks** along moving slab edges!
     - Killed enemies shatter into **6–8 colored voxel debris pixels** bouncing with simple gravity onto the viaduct stone before fading!
  4. **Coalesced Damage Numbers (`juice_controller.gd`):**
     - Merge rapid non-crit small hits near the same world cell (`<= 24px`, `< 0.18s`) into one crisp rising summed value (`AGENTS.md` P0 #2 — eliminates combat text pileups at `XUẤT PHÁT` while preserving bold golden Crits & Overclock callouts!).

## Pass C — Reference UI/UX Polish, *Isle of Arrows* Wireframe Preview, *Balatro* Hand Tray, Camera Controls & Legend Combat Barks
- **Owned Files:** `data/legend_barks.json`, `src/autoloads/loc.gd`, `src/view/board_diorama.gd`, `src/view/main_game.gd`, `src/ui/overlays_ui.gd`, `tests/test_ui_layout.gd`, `tests/run_core_tests.gd`
- **Upgrades:**
  1. **Fix `SẴN` Clipping on Top-Left Synergy Pill:** Replace truncated `SẴN` with crisp glowing antique-gold **`★ 3/3`** Triad Ready badge with generous spacing next to `? (H)` across all 3 viewports in VI & EN!
  2. ***Balatro* Recessed Obsidian-Gold Hand Mat:** Subtle chamfered dark-obsidian card tray framing the fanned 5-card hand with warm brushed-gold upper rail & soft vignette separation from the diorama.
  3. ***Isle of Arrows* Glowing Tile Placement Wireframe (`board_diorama.gd`):** When dragging/targeting a Legend or Slab Rune, illuminate a razor-crisp **glowing isometric tile wireframe + corner elevation brackets** (emerald-gold for valid `[HIGH]`/`[PATH]`, bright crimson `×` for blocked/mismatched tiles!).
  4. **Compact Camera Controls (`main_game.gd`):** Sleek miniature **Zoom (`-` / `1.0×` / `+`)** & **Angle (`26°`/`33°` `C`)** buttons tucked cleanly into the top bar / bottom-right rail without clipping or overlapping anything across `1280×720`, `1280×800`, `1536×720`!
  5. **Authentic In-Universe Legend Combat Barks (`data/legend_barks.json`, `AGENTS.md` P1 #5):**
     - Handcrafted, zero-cliché, distinct-voice 1-line combat barks for all 6 Legends (`KAZURA`, `MORRIGAN`, `QINGLING`, `LINGXIA`, `ROSALYN`, `VESPERA`) on **Deploy**, **Overclock Ult**, and **Boss Phase Lock** in BOTH **VI & EN** (anti-slop verified — zero tutorial advice inside barks!).
     - Rendered as a sleek non-intrusive dark-obsidian & antique-brass **Tactical Comms Bark Toast** in the upper-right safe margin (`2.4s`, auto-dismissing, never blocking board or Boss HP bar!).
