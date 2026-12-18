# SHIFTWARD — Playable Prototype v0.3 (Pure-2D Voxel Sprite-Stacking Highland Edition)

**Tectonic Sliding-Slab Roguelike Deckbuilder × Tower Defense** built in **Godot 4.7.2 Stable** (`GL Compatibility`, Pure Typed GDScript 2.0 `SimCore`).

**v0.3 Visual & Technical Overhaul** applies the pure-2D pixel-art engineering architecture popularized by [`@BeyondTheBoxCN`](https://x.com/BeyondTheBoxCN/status/2132076497749917759) (*VX-92 Kestrel*):
- **`426×240` Logical Pixel Canvas (`3×` Nearest-Neighbor)** behind a razor-sharp native-res HUD `CanvasLayer`.
- **17 Articulated Pure-2D Voxel Sprite-Stacking Models** (`26,209` voxels compiled to horizontal `_albedo.png` & `_normal.png` slice strips — **zero 3D engine meshes, 0% generative AI assets in the live build**), with 360° independently rotating tower turrets, material-separated specular (Matte / Metal / Glass / Emissive), and **live `2.15×` Vertical Slice X-Ray Expansion (`V` key)** + automatic `1.65×` Overclock surge!
- **Living Highland Wildflower Meadow & 5-Layer Pebbled Mountain Stream**: `3–6 px` organic grass clustering, unified vector wind field (rolling spring breeze + live slab-shift/Overclock shockwave wind eyes producing dark-teal undersides, **Kajiya-Kay** golden crests on grass, and concentric white-cyan water ripples + bank foam inside a strict water mask), stepped cloud shadows (shifting airborne cherry petals from cool purple-pink to pearl-white), quadratic-spring swaying sakura trees, highland pines & red-and-white windsocks.
- **Anti-Pitfall Engineering**: Strict physical depth sorting `depth = y * cos(30°) + z * sin(30°)` (zero positive bias on dust/debris) + dynamic firelight using `V = m / (1 + 0.68 * m)` soft highlight compression and world-locked `4×4` Bayer ordered dithering.

Every card in your hand is **Dual-Cast**:
- **Drop on a Raised Foundation Slab (Amber)** → **Build / Merge a Tower** (Lv1 → Lv2 → Lv3) or Cast a Spell/Rune.
- **Drop on a Teal Rail Handle (`<>`) or 2×2 Pivot Dial** → **Slide an entire row of slabs (or rotate a 2×2 block 90°) mid-combat** with Auto Slow-Mo (`0.25×`), Live BFS Ghost Path recalculation, Curved Bézier targeting arrows, and **Faultline Overclock ×3.0–6.0** when 3 adjacent towers of 3 distinct elemental tags snap together!

---

## Quick Start

### Play Instantly (Prebuilt v0.3 Exports)
- **Windows x64**: Extract `builds/shiftward_v0.3_win64.zip` and run `Shiftward.exe`.
- **HTML5 / WebGL2 (`itch.io`)**: Upload `builds/shiftward_v0.3_web_itchio.zip` directly to itch.io (no SharedArrayBuffer required — exported with `web_nothreads`). To run locally:
  ```powershell
  python -m http.server 8788 --directory builds/web
  # Open http://127.0.0.1:8788/index.html
  ```

### Controls
- **Drag & Drop** (or **Click Card → Click Target**): Build/Cast on Slabs, Shift on Teal Rail Handles / 2×2 Pivots.
- **`V`**: Toggle **`2.15×` Vertical Pixel Slice X-Ray Mode** (works on Title Screen & live combat!).
- **`Space`**: Pause / Resume | **`1` / `2` / `3`**: Combat Speed | **`Z`**: Undo (Prep Phase) | **`R`**: Flip Pivot Direction | **`Esc`**: Cancel card / Open Pause Menu.

---

## Automated Tests & QA Gates

```powershell
$godot = "C:\Users\admin\AppData\Local\Programs\Godot\4.7.2\Godot_v4.7.2-stable_win64_console.exe"

# 1. Recompile all 17 3D voxel blueprints -> 2D horizontal pixel slice strips + Bayer card icons
python tools/generate_voxel_stacks.py

# 2. Run 35 Deterministic SimCore Unit & Invariant Tests + 500x BFS Latency Benchmark
& $godot --headless --path . --script res://tests/run_core_tests.gd

# 3. Run Headless GLSL Shader Compile Gate (8/8 shaders)
& $godot --headless --path . --script res://tests/compile_shaders.gd

# 4. Run Multi-Resolution UI Layout & Focus Audit (1280x720, 1280x800, 1536x720)
& $godot --headless --path . --script res://tests/test_ui_layout.gd

# 5. Run 300-Run Headless Monte Carlo Balance Simulator
& $godot --headless --path . --script res://tests/run_balance_sim.gd
```

---

## Verification Snapshot (v0.3)
- **SimCore Unit & Invariant Suite**: `35 / 35 PASSED` (`0 FAILED`), BFS Anti-Blocking avg `0.0273 ms/call`.
- **Shader Compile Gate**: `8 / 8` GLSL `.gdshader` files compiled cleanly (`GL Compatibility` / WebGL2 safe).
- **Multi-Resolution UI Layout & Focus Gate**: `0 clipped controls` across `1280×720`, `1280×800` (Steam Deck), and `1536×720` (Ultrawide); Title & Pause Modals grab valid keyboard/gamepad focus.
- **Voxel Slice & Icon Audit (`asset_report.py`)**: `21 / 21` transparent RGBA voxel albedo strips & card icons passed (`0%` generative AI assets in live build).
- **Live Browser WebGL2 Verification**: Verified live in Chrome (`1280×800`) — `0` WebGL/shader/JS errors, `0` `[?]` missing glyphs, live `2.15×` slice X-ray toggle confirmed on both Title Screen and Wave 1 Prep.
- **Technical Breakdown**: See [`docs/BEYONDTHEBOX_V03_TECH_BREAKDOWN.md`](docs/BEYONDTHEBOX_V03_TECH_BREAKDOWN.md).
