# SHIFTWARD — Playable Prototype v0.2 (Nano Banana 3 Art & Studio UI/UX)

**Tectonic Sliding-Slab Roguelike Deckbuilder × Tower Defense** built in **Godot 4.7.2 Stable** (`GL Compatibility`, Pure Typed GDScript 2.0 `SimCore`), upgraded with [`awesome-gamedev-agent-skills`](https://github.com/gamedev-skills/awesome-gamedev-agent-skills) (`create-game-assets`, `game-visuals`, `game-ui-ux`, `godot-ui-control`, `godot-shaders`, `game-feel`, `card-game`) and **16 Nano Banana 3 hand-painted assets**!

Every card in your hand is **Dual-Cast**:
- **Drop on a Raised Foundation Slab (Amber)** → **Build / Merge a Tower** (Lv1 → Lv2 → Lv3) or Cast a Spell/Rune.
- **Drop on a Teal Rail Handle (`<>`) or 2×2 Pivot Dial** → **Slide an entire row of slabs (or rotate a 2×2 block 90°) mid-combat** with Auto Slow-Mo (`0.25×`), Live BFS Ghost Path recalculation, Curved Bézier targeting arrows, and **Faultline Overclock ×3.0–6.0** when 3 adjacent towers of 3 distinct elemental tags snap together!

---

## Quick Start

### Play Instantly (Prebuilt v0.2 Exports)
- **Windows x64**: Extract `builds/shiftward_v0.2_win64.zip` and run `Shiftward.exe`.
- **HTML5 / WebGL (`itch.io`)**: Upload `builds/shiftward_v0.2_web_itchio.zip` directly to itch.io (no SharedArrayBuffer required — exported with `web_nothreads`). To run locally:
  ```powershell
  python -m http.server 8765 --directory builds/web
  # Open http://127.0.0.1:8765/index.html
  ```

### Controls
- **Drag & Drop** (or **Click Card → Click Target**): Build/Cast on Slabs, Shift on Teal Rail Handles / 2×2 Pivots.
- **`Space`**: Pause / Resume | **`1` / `2` / `3`**: Combat Speed | **`Z`**: Undo (Prep Phase) | **`R`**: Flip Pivot Direction | **`Esc`**: Cancel card / Open Pause Menu.

---

## Automated Tests & QA Gates

```powershell
$godot = "C:\Users\admin\AppData\Local\Programs\Godot\4.7.2\Godot_v4.7.2-stable_win64_console.exe"

# 1. Run 35 Deterministic SimCore Unit & Invariant Tests + 500x BFS Latency Benchmark
& $godot --headless --path . --script res://tests/run_core_tests.gd

# 2. Run Multi-Resolution UI Layout & Focus Audit (1280x720, 1280x800, 1536x720)
& $godot --headless --path . --script res://tests/test_ui_layout.gd

# 3. Run Headless GLSL Shader Compile Gate (6/6 shaders)
& $godot --headless --path . --script res://tests/compile_shaders.gd

# 4. Run 300-Run Headless Monte Carlo Balance Simulator
& $godot --headless --path . --script res://tests/run_balance_sim.gd

# 5. Run create-game-assets Official Raster QA (alpha, dimensions)
python tools/asset_report.py assets/art/sprites/*.png --expect-size 256x256 --require-alpha
```

---

## Verification Snapshot (v0.2)
- **SimCore Unit & Invariant Suite**: `35 / 35 PASSED` (`0 FAILED`), BFS Anti-Blocking avg `0.027 ms/call`.
- **Multi-Resolution UI Layout & Focus Gate**: `0 clipped controls` across `1280×720`, `1280×800` (Steam Deck), and `1536×720` (Ultrawide); Title & Pause Modals grab valid keyboard/gamepad focus.
- **Shader Compile Gate**: `6 / 6` GLSL `.gdshader` files compiled cleanly.
- **Raster Asset QA (`asset_report.py`)**: `10 / 10` transparent RGBA sprites passed (`256×256`, zero green halos, bottom-center anchored); provenance tracked in `assets/asset-manifest.json` (Steam Pre-Generated AI Content disclosure documented in `docs/UI_UX_ART_UPGRADE_REPORT.md`).
- **300-Run Monte Carlo Balance**: `PURE_BUILD = 0.0%`, `SHIFT_SPAM = 2.0%`, `TACTICAL_OVERCLOCK = 67.0%` (`7.1/15` avg HP).
