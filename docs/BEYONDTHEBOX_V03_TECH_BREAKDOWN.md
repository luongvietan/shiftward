# SHIFTWARD v0.3 — `@BeyondTheBoxCN` Pure-2D Voxel Sprite-Stacking & Living Highland Meadow Overhaul

> **Reference Study**: [`https://x.com/BeyondTheBoxCN/status/2132076497749917759`](https://x.com/BeyondTheBoxCN/status/2132076497749917759) (Author technical thread `2132076701119086924` & `2132076898448531822` — *VX-92 Kestrel*)
> **Engine & Renderer**: Godot 4.7.2 (`GL Compatibility` — Desktop OpenGL 3.3 + WebGL2)
> **Build Verification**: 8/8 GLSL shaders PASS • 35/35 SimCore unit tests PASS • 0 UI layout clips (`1280×720`, `1280×800`, `1536×720`) • Windows x64 + WebGL live verified • **0% Generative AI assets in v0.3 live build**

---

## 1. Visual & Architectural Transformation (v0.2 → v0.3)

| Dimension | SHIFTWARD v0.2 | SHIFTWARD v0.3 (`@BeyondTheBoxCN` Architecture) |
|---|---|---|
| **Rendering Pipeline** | Native `1280×720` static raster sprites over painted arena backdrop | **`426×240` logical pixel canvas (`SubViewport`) upscaled `3×` nearest-neighbor (`1278×720`)** behind a crisp native-res HUD `CanvasLayer` |
| **3D Volume / Entities** | 2D static sprites (single viewing angle, static lighting) | **17 Articulated Pure-2D Voxel Slice Models** (`26,209` voxels compiled to horizontal `_albedo.png` + `_normal.png` slice strips — **zero 3D engine meshes!**) |
| **Turret Articulation** | Fixed sprite orientation | **Split 2-part Towers**: fixed octagonal plinth + **360° independently rotating Turret** tracking live enemies with per-voxel rotated 3D normal specular |
| **Signature Craft Reveal** | N/A | **Live `2.15×` Vertical Slice X-Ray Mode** (`V` hotkey & Top Bar button `Slices:1x/2.15`) + automatic `1.65×` vertical slice surge during Faultline Overclock ×3.0 |
| **Environment & Map** | Dark volcanic static backdrop | **Living Highland Wildflower Meadow** (`3–6 px` organic clusters) + **5-Layer Pebbled Mountain Stream** flowing under the stone viaduct |
| **Wind & Water Simulation** | Ambient rising ember dots | **Unified Vector Wind Field**: rolling spring breeze + up to 4 live **Shockwave Wind Eyes** (slab shifts, tower drops, Overclock ×3.0) with dark-teal flattened grass backs, **Kajiya-Kay** golden crests, and **white-cyan concentric water ripples + bank foam** inside the strict water mask |
| **Cloud Shadows & Flora** | Static lighting | **Drifting Stepped Cloud Shadows** cooling meadow, stream, slabs, voxel entities, and shifting airborne cherry petals (**cool purple-pink `#C97CA8` in shadow → pearl-white `#FFF4F7` in sunlight**); quadratic-spring bending on 16 perimeter Sakura trees, Highland Pines & Red-and-White Windsocks |
| **Depth Sorting (Pitfall #1)** | Simple painter order | **Strict Physical Depth Formula**: `depth = y * cos(E) + z * sin(E)` (`E = 30°`) with **zero positive depth bias** on dust puffs, debris, grass clippings, and petals |
| **Firelight (Pitfall #2)** | Naive alpha circles | **Exact Soft Highlight Compression**: `V = m / (1 + 0.68 * m)` + **world-locked `4×4` Bayer ordered dithering** → warm honey-gold grass tips preserving deep emerald roots |
| **Card & UI Cohesion** | Mixed raster art | **100% Unified Pixel-Slice & Bayer Card Art**: crisp `128×128` voxel tower renders + `64×36 → 256×144` Bayer-dithered pixel spell cards + **Live Animated Highland Diorama Title Screen** |

---

## 2. Exact Technical Implementation Breakdown

### A. 3D Voxel-to-2D Pixel Slice Compiler (`tools/generate_voxel_stacks.py`)
- Compiles **17 procedural 3D voxel blueprints** (`26,209` voxels total) into pure 2D horizontal slice strips:
  - **4 Articulated Towers (8 models)**: `tower_T01_base/turret` (Ember Ballista), `tower_T04_base/turret` (Arc Pylon), `tower_T07_base/turret` (Frost Spire), `tower_T10_base/turret` (Stone Trebuchet).
  - **4 Enemies & Boss**: `enemy_crawler`, `enemy_sprinter`, `enemy_golem`, `enemy_anchor_brute` (`28×28×26`, `4,112` voxels!).
  - **2 Landmarks**: `landmark_core` (rotating floating golden crystal), `landmark_anchor` (antique-brass gear seal).
  - **3 Living Highland Props**: `prop_sakura_tree`, `prop_pine_tree`, `prop_windsock`.
- **3D Surface Normals & Material IDs**: Computed analytically via `3×3×3` occupancy density gradients and packed into `<name>_normal.png` (`RGB = normal`, `Alpha = Material ID`: `255` Matte Stone/Foliage, `192` Brushed Brass/Steel, `128` Faceted Crystal/Glass, `64` Self-Lit Emissive Core).
- **Unified Card Art Pipeline**: Generates `assets/voxels/icons/icon_T01..T10.png` (`128×128` nearest-neighbor voxel renders) and `card_magma/surge/overclock/cryo.png` (`64×36` Bayer-dithered pixel art scaled `4×` nearest-neighbor).

### B. Pure-2D Sprite-Stacking Fragment Shader (`src/shaders/voxel_slice_lit.gdshader`)
- Composites horizontal 2D slice strips top-down (`z = sz-1 .. 0`) with a compile-time constant loop bound (`28`) for 100% WebGL2 / ANGLE safety.
- Applies live **`yaw`** inverse rotation per slice, **quadratic-spring height bend** (`wind_bend * (z / sz)^2`), and live **`z_stretch`** (`1.0` normal, `1.65` Overclock surge, **`2.15` X-Ray Slice Mode**).
- Rotates the sampled per-voxel 3D normal by `+yaw` and evaluates **material-separated lighting** (soft Lambertian for Matte, sharp metallic specular for Brass/Steel, gleaming specular + Fresnel rim for Glass/Crystal, shadow-bypass glow for Emissive), stepped cloud shadow dimming, dynamic firelight bounce (`V = m / (1 + 0.68 * m)`), Cryo chill, Overclock gold rim, and crisp white-gold hit-flash.

### C. Living Highland Meadow, Stream, Wind & Bayer Shader (`src/shaders/highland_meadow.gdshader`)
- **Strict Water Mask**: Carves a diagonal 5-layer pebbled mountain stream (`deep cobalt channel → submerged quantized pebbles → shallow turquoise bank → flowing current streaks + sunlit glints → shoreline foam`) flowing cleanly underneath the 6×6 basalt viaduct — *zero grass in water, zero water on banks*.
- **Anti-Pitfall #3 Grass Clustering**: Groups wildflower grass blades into organic **3–6 px stepped light/dark clusters** so H.264 video compression preserves crisp pixel texture without turning into noisy mush.
- **Unified Vector Wind Field**: Combines rolling spring breeze with up to 4 live `wind_eye` shockwaves triggered by slab shifts, tower slams, and Overclock bursts:
  - On **meadow grass**: depresses inner ring into dark-teal undersides and lifts outer wave rims into golden-yellow **Kajiya-Kay** crests.
  - On **mountain stream**: seamlessly converts the exact same wind energy into **white-cyan concentric water ripples** and whipped bank foam.
- **Anti-Pitfall #2 Firelight**: Accumulates up to 4 dynamic fire/Overclock light sources (`m`), applies `V = m / (1 + 0.68 * m)` highlight compression, and thresholds against a **strictly world-locked `4×4` Bayer ordered dithering matrix** (`floor(px)`) to paint warm honey-gold grass tips while keeping deep emerald roots intact.

### D. Physical Depth Sorting & Native-Res HUD Split (`src/view/board_diorama.gd`, `src/view/main_game.gd`)
- **Anti-Pitfall #1**: Every voxel entity (`VoxelStackNode`), airborne cherry blossom petal, basalt dust puff, grass clipping, and spark is assigned `z_index` from `depth = y * cos(30°) + z * sin(30°)` with **zero positive depth bias** — ensuring ground dust never floats falsely over elevated tower crowns.
- **Crisp Dual-Resolution Split**: The `426×240` pixel-art world renders in `SubViewport` with `TEXTURE_FILTER_NEAREST` (`3×` upscale), while HUD panels, collectible Dual-Cast cards, floating combat numbers, and the curved Bézier targeting arrow render at crisp native `1280×720+` resolution with pixel-exact `world_to_screen` / `screen_to_world` coordinate mapping.

---

## 3. Automated QA & Media Deliverables

- **Shaders**: `8 / 8` GLSL shaders compiled clean (`tests/compile_shaders.gd`).
- **SimCore**: `35 / 35` unit & invariant tests PASS (`tests/run_core_tests.gd`, BFS `0.0273 ms/call`).
- **UI Layout & Focus**: `0` clipped HUD controls across `1280×720`, `1280×800`, and `1536×720`; Title & Pause keyboard focus verified (`tests/test_ui_layout.gd`).
- **Asset Audit**: `21 / 21` voxel albedo strips & card icons PASS `tools/asset_report.py --require-alpha`.
- **Showcase Media**:
  - `media/voxel_stacks_contact_sheet.png` — All 17 voxel models + `2.15×` slice splits + Bayer spell cards.
  - `media/v03_shots/shot_00_title_screen.png` .. `shot_08_victory_scorecard.png` (including `shot_04_overclock_explosion.png` & `shot_05_slice_xray_215x.png`).
  - `media/shiftward_v0.3_3s_hook.gif` (`640×360`, nearest-neighbor `flags=neighbor`, 256-color custom palette).
  - `media/shiftward_v0.3_10s_clutch.mp4` (`1280×720 @ 24fps`, crisp high-bitrate `h264_mf`).
- **Release Builds**:
  - `builds/shiftward_v0.3_win64.zip` (Windows x64 standalone, smoke-tested).
  - `builds/shiftward_v0.3_web_itchio.zip` (itch.io HTML5/WebGL2 build, live browser verified).
