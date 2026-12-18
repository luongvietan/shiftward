# SHIFTWARD — Playable Prototype v0.1

**Tectonic Sliding-Slab Roguelike Deckbuilder × Tower Defense** built in **Godot 4.7.2 Stable** (`GL Compatibility`, Pure Typed GDScript 2.0 `SimCore`).

Every card in your hand is **Dual-Cast**:
- **Drop on a Raised Foundation Slab (Amber)** → **Build / Merge a Tower** (Lv1 → Lv2 → Lv3) or Cast a Spell/Rune.
- **Drop on a Teal Rail Handle (`<>`) or 2×2 Pivot Dial** → **Slide an entire row of slabs (or rotate a 2×2 block 90°) mid-combat** with Auto Slow-Mo (`0.25×`), Live BFS Ghost Path recalculation, and **Faultline Overclock ×3.0–6.0** when 3 adjacent towers of 3 distinct elemental tags snap together!

---

## Quick Start

### Play Instantly (Prebuilt Exports)
- **Windows x64**: Extract `builds/shiftward_v0.1_win64.zip` and run `Shiftward.exe`.
- **HTML5 / WebGL (`itch.io`)**: Upload `builds/shiftward_v0.1_web_itchio.zip` directly to itch.io (no SharedArrayBuffer required — exported with `web_nothreads`). To run locally:
  ```powershell
  python -m http.server 8765 --directory builds/web
  # Open http://127.0.0.1:8765/index.html
  ```

### Controls
- **Drag & Drop** (or **Click Card → Click Target**): Build/Cast on Slabs, Shift on Teal Rail Handles / 2×2 Pivots.
- **`Space`**: Pause / Resume | **`1` / `2` / `3`**: Combat Speed | **`Z`**: Undo (Prep Phase) | **`R`**: Flip Pivot Direction | **`Esc` / Right-Click**: Cancel card selection.

---

## Automated Tests & Tools

```powershell
$godot = "C:\Users\admin\AppData\Local\Programs\Godot\4.7.2\Godot_v4.7.2-stable_win64_console.exe"

# 1. Run 35 Deterministic SimCore Unit & Invariant Tests + 500x BFS Latency Benchmark
& $godot --headless --path . --script res://tests/run_core_tests.gd

# 2. Run 300-Run Headless Monte Carlo Balance Simulator (PURE_BUILD vs SHIFT_SPAM vs TACTICAL_OVERCLOCK)
& $godot --headless --path . --script res://tests/run_balance_sim.gd

# 3. Regenerate 18 Procedural WAV SFX + Act 1 BGM Loop (0% AI Audio)
python tools/generate_audio.py

# 4. Capture 7 Live 1280x720 State Screenshots
& $godot --path . -- --capture

# 5. Capture 240-Frame Clutch Sequence + Render GIF / MP4 / 231x87 Capsule Test
& $godot --path . -- --capture-video
python tools/render_media.py
```

---

## Directory Structure

```text
shiftward/
├── assets/audio/{sfx,bgm}/   # 18 procedural WAV SFX + Act 1 BGM (Zero-AI-Disclosure compliant)
├── builds/                   # Windows x64 + WebGL itch.io exports & ready-to-upload .zip packages
├── data/                     # Data-driven JSON registries (towers, cards, enemies, waves, relics)
├── docs/                     # Day 1 Clean-Room notes, Day 6 Playtest Kit, Day 7 Gate 1 Report
├── media/                    # 7 verified 1280x720 screenshots, 231x87 capsule, 3s GIF, 10s MP4
├── src/
│   ├── autoloads/            # DataRegistry, AudioManager, TelemetryLogger
│   ├── core/                 # Pure deterministic SimCore (zero SceneTree dependency)
│   ├── shaders/              # 6 custom GLSL canvas_item shaders
│   ├── ui/                   # Dual-Cast CardWidget, Draft/Relic/Victory OverlaysUI
│   └── view/                 # 2.5D Isometric BoardDiorama, JuiceController, MainGame
├── tests/                    # Unit/invariant tests + 300-run Monte Carlo balance simulator
└── tools/                    # Procedural DSP audio synthesizer + FFmpeg/Pillow media pipeline
```

## Verification Snapshot
- **Unit & Invariant Suite**: `35 / 35 PASSED` (`0 FAILED`), BFS Anti-Blocking avg `~0.03 ms/call`.
- **300-Run Monte Carlo Balance**: `PURE_BUILD = 0.0%`, `SHIFT_SPAM = 2.0%`, `TACTICAL_OVERCLOCK = 67.0%` (`7.1/15` avg HP).
- **Steam Zero-AI-Disclosure**: 100% procedural geometric art, custom GLSL shaders, and mathematical DSP audio (`0%` generative AI assets in builds).
