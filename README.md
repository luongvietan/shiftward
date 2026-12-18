# SHIFTWARD v0.4 — Legends of the Faultline

**Holo 3D TCG × 2.5D `ply2d` Voxel-Slice × 6×6 Sliding-Slab Roguelike Tower Defense**  
*Built in Godot 4.7.2 (`GL Compatibility` — Desktop OpenGL 3.3 & WebGL2) · Bilingual Vietnamese (`VI`) & English (`EN`) · 100% Single-Player (0% P2W)*

![SHIFTWARD v0.4 Gameplay Hook](media/shiftward_v0.4_3s_hook.gif)

## Highlights (v0.4)
- **12 Original Holo 3D Legends (`L01–L12`) across 6 Elements (`PYRO`, `VOLT`, `CRYO`, `KINETIC`, `CORRODE`, `AETHER`):**
  - Calibrated 2×2 G-Buffers via `BlacksoilShi/banana-relight-card` rendered live in Godot with Steep Parallax Occlusion Mapping (POM) + sRGB GGX relighting across **5 Finish Tiers** (`PBR`, `SAR Etch`, `Cosmos`, `SSR Prism`, `24K Gold Heirloom`).
  - Articulated 2.5D sprite-stacked chibi models via `danielwh2/ply2d` on a crisp `426×240` ×3 nearest-neighbor Highland Meadow diorama with `2.15×` X-Ray Slice Mode (`V`).
- **Dual-Cast `[HIGH]` Foundation & `[PATH]` Vanguard Gameplay:**
  - Deploy `[PATH]` Vanguards directly onto walkable lanes (**0% BFS blocking**) to pin `1–3` foes, drag pinned enemies onto new cells when sliding stone rows, and trigger `0.45s` Holographic 3D Parallax Overclock Cut-In Ultimates (`×3.0–6.0`).
- **Single-Player Collector Loop (`user://shiftward_binder.json`):**
  - Wave-clear **Holo Booster Pack** flip-reveal rolling Finishes & 6 **Tectonic Seals**, **Collection Binder (`001/012`..`012/012`) + 360° Collector Inspector**, and **Wave 5 Victory 24K Gold Heirloom Engraving**.
- **Full Bilingual `VI / EN` Support:** Bundled `Be Vietnam Pro` TTF fonts (SIL OFL 1.1) with instant 1-click language switching on Title, Top Bar, and Pause Menu.

## Showcase Contact Sheets
- All 12 Holo 3D Legends: `media/legends_holo_contact_sheet.png`
- All 12 `ply2d` 2.5D Voxel Legends (+ `2.15×` X-Ray): `media/legends_ply2d_contact_sheet.png`
- Full technical & QA report: `docs/SHIFTWARD_V04_LEGENDS_REPORT.md`
- Provenance & Steam Pre-Generated AI Content Disclosure: `assets/asset-manifest.json`

## Quick Run & QA Verification
```powershell
# Run all 4 automated QA gates
Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/compile_shaders.gd
Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/run_core_tests.gd
Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/test_ui_layout.gd
Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/run_balance_sim.gd

# Serve WebGL2 build locally (always-on playtest server)
python tools/serve_web.py 8788
# Open http://127.0.0.1:8788/
```
