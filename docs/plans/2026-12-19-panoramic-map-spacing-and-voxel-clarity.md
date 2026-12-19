# SHIFTWARD v0.4 — Panoramic Map Scale, Legend Spacing & Voxel Clarity Spec

**Date:** 2026-12-19  
**Skills Applied:** `router`, `game-visuals`, `game-ui-ux`, `godot-shaders`, `web-game-playtest`  
**Research Scope Note (REA Honesty):** Direct binary decompilation via REA (`reverse-engineer-anything`) was not run because no locally owned third-party game binaries were designated as REA targets. All benchmark spatial metrics below are reverse-engineered from documented technical specifications, public pixel-grid breakdowns, GDC/dev analyses, and inspected press screenshots of *Into the Breach*, *Arknights*, *Isle of Arrows*, *Tactical Breach Wizards*, *Emberward*, and *Triangle Strategy*.

---

## 1. Root-Cause Spatial Diagnosis (Why the v0.4.0 Board Felt Cramped)

| Spatial Metric (`1280×720` Display) | *Into the Breach* (`640×360`, 8×8) | 2:1 Iso Tactics Standard (*TBW* / *Isle of Arrows* / *Emberward*) | *Arknights* (TD) | **SHIFTWARD Before (`426×240`, 6×6)** | **SHIFTWARD Target (`640×360`, 6×6)** |
|---|---:|---:|---:|---:|---:|
| **Logical Canvas & 720p Scale** | `640×360` (`2.0×` exact) | `640×360`–`1280×720` | Native HD (`1.0×`) | `426×240` (`3.245×` frac) | **`640×360` (`2.0×` exact integer!)** |
| **Tile Footprint (World / Screen)** | `56×42w` (`112×84px`) | `64×32w` (`128×64px`) | `~95×95px` | `34×19.5w` (`110×63px`) | **`78×35w` (`156×70px`)** |
| **Adjacent Tile Center Spacing** | `35.0w` (`70px`) | `35.8w` (`72px`) | `~95px` | `19.6w` (`63.6px`) | **`42.7w` (`85.5px`, +34%!)** |
| **Hero Width vs Adj. Spacing** | `59–80%` (clear gap) | `56–69%` (clear gap) | `~65%` (clear gap) | **`112%` (overlapping!)** | **`56–65%` (+29..38px air gap!)** |
| **Hero Voxel / Pixel Fidelity** | `33–45px` crisp pixel | `48–64px` silhouette | High-res chibi | `20×20×24` (`~1.3k` vox) | **`28×28×32` (`~3.2k` vox, +145%!)** |
| **6×6 Board Screen Footprint** | `~52%` screen area | `45–55%` playfield | `65–75%` playfield | `662×380px` (`13.6%` diam) | **`936×420px` (`21.3%` diam, `73%` W!)** |
| **Aspect Ratio Scaling (`16:10` / `21:9`)** | Aspect-safe framing | Uncropped pan/expand | Expand edges | Cover-crop (`maxf`) clips top/bottom at `1536×720` | **Dynamic exact-integer SubViewport (`640×400` @ 16:10, `768×360` @ 21:9 — 0 crop!)** |

### Core Takeaways from Benchmark Games
1. **Character Footprint vs. Tile Spacing (*Into the Breach*, *Arknights*):** Every deployed Legend must occupy **≤ 65% of adjacent tile center-to-center distance** so that forming mandatory 3-Legend **Overclock Triads** leaves `~30–38 screen px` of open stone and air between silhouettes, weapons, and elemental rings.
2. **Height & Silhouette Separation (*Triangle Strategy*, *Tactical Breach Wizards*):** Keep regular enemies visibly lower/compact relative to tall `28×28×32` Legends; anchor Legend status/HP/block pips at the foot ring while enemy HP/status sit above heads so overlapping combat bars disappear.
3. **2× Exact Integer Pixel Grid (`640×360` -> `1280×720`):** Eliminates fractional `3.245×` shimmer, unlocks `+125%` logical pixel budget for carved basalt seams (`2.5w` mortar gaps), detailed Gothic viaduct arches, crisp `28×28×32` Legend voxels, and spacious 6-element combat VFX arcs.
4. **Layered, Non-Whiteout Combat VFX:** Keep AoE decals grounded on the stone plane (`Tier 1`), draw wide readable elemental slashes/lightning/railguns across the spacious `85.5px` tile intervals (`Tier 2`), and keep impact flashes brief and alpha-capped (`Tier 3`).

---

## 2. Architecture Changes

### Pass 1 — `28×28×32` High-Detail Legend Voxels & Silhouette Shader
- `src/shaders/voxel_slice_lit.gdshader`:
  - Raise WebGL2 compile-time slice loop bound from `28` to `36` (`sz <= 34` safe).
  - Add zero-extra-loop dark grazing-edge contour darkening on matte undersides + crisp upper elemental `hero_rim_boost` so Legends read sharply against both dark basalt slabs and neighboring units.
- `tools/build_new5_voxels.py`:
  - Upgrade `L01 KAZURA`, `L02 MORRIGAN`, `L03 QINGLING`, `L04 LINGXIA`, `L05 ROSALYN` to `28×28×32` sculpted chibi voxel strips (`+145%` voxel volume: clearer faces/eyes, layered outfits, prominent dragons, twin-dragon throne, dual jade railguns, floating ice swords + golden lantern, gothic mirror monolith + silver keys, and proportional elemental ground rings).
- `tools/ply2d_to_shiftward.py`:
  - Re-carve `L06 VESPERA` directly from her real 4-view turnaround (`assets/art/legends/ply2d_work/L06/sheet_chibi_boosted.png`) at `28×28×32` (`target_h = 31`, `max_xy = 28`), preserving her crimson hair, pale gothic mantle, eclipse halo, and sweeping crescent scythe.
- `assets/voxels/voxel_manifest.json`: Update dimensions and voxel counts for `legend_L01..L06`.

### Pass 2 — `640×360` Dynamic Panoramic `BoardDiorama`, `highland_meadow.gdshader` & Camera Framing
- `src/view/board_diorama.gd`:
  - Reference logical resolution: `REF_WORLD_W = 640.0`, `REF_WORLD_H = 360.0` with dynamic `world_w` / `world_h` matching viewport aspect ratio (zero cropping on `1280×720`, `1280×800`, `1536×720`).
  - Panoramic tile metrics: `TILE_W = 78.0`, `SLAB_DEPTH = 11.0`, `FOUNDATION_LIFT = 5.0`, `VIADUCT_HEIGHT = 23.0`, `PITCH_MODES = [ {tile_h: 31.0, iso_squash: 0.52, deg: 26}, {tile_h: 35.0, iso_squash: 0.57, deg: 30}, {tile_h: 39.0, iso_squash: 0.63, deg: 34} ]`.
  - Title showcase framing: shift board center slightly left (`world_w * 0.43`) with clean showcase scale (`0.84×`) so the widened citadel never collides with the right Title Panel or bottom-left Vespera card.
  - Scale all procedural coordinates (meadow props relative to board center, waterfall width/foam, viaduct piers/arches, rail handles, path chevrons, 6-element VFX radii, dust puffs, shatter shards, enemy/landmark/prop voxel scales) harmoniously to the `640×360` coordinate space.
- `src/shaders/highland_meadow.gdshader`:
  - Add `uniform float tile_w = 78.0;` and anchor stream centerline, flagstone viaduct approaches, mist diamond mask, and firelight radii dynamically to `board_origin`, `tile_w`, `tile_h`, and `world_size`.
- `src/view/main_game.gd`:
  - Set `GAMEPLAY_BASE_ZOOM = 1.0`, `CAM_ZOOM_MIN = 0.85`, `CAM_ZOOM_MAX = 1.35`.
  - Size `_world_viewport` dynamically via `base_s = minf(vp.x / 640.0, vp.y / 360.0)` so `1280×720` (`640×360`), `1280×800` (`640×400`), and `1536×720` (`768×360`) all run at exact `2.0×` nearest-neighbor pixel precision with zero vertical or horizontal cropping.

### Pass 3 — QA Invariants, Visual Audit & Live WebGL2 Verification
- Update `tests/test_ui_layout.gd` to validate:
  - True geometric polygon clearance between corner HUD pills (`LegendActionPill`, `SynergyPanel`, `CameraControlPill`, `LegendBarkToast`) and the padded 6×6 citadel diamond across `(1280, 720)`, `(1280, 800)`, and `(1536, 720)`.
  - Panoramic board width `>= 880 px` and adjacent Legend screen spacing `>= 80 px` (`>= 1.35×` Legend body width) at `1280×720`.
- Re-run all 4 headless QA suites + OpenGL 3.3 `--capture`, inspect screenshots directly, export Win64 + WebGL2, and playtest live on `http://127.0.0.1:8788/?v=0.80`.
