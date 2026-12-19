# SHIFTWARD — Steam Release & Compliance Checklist

**Product:** SHIFTWARD v0.4.0 — *Legends of the Faultline*  
**Engine:** Godot 4.7.2 Stable (`GL Compatibility`, Windows x86_64 + WebGL2)  
**SteamPipe Scripts:** `steam/app_build.vdf` (AppID placeholder `480000`) and `steam/depot_win.vdf` (DepotID placeholder `480001`)

## 1. Steam Content Survey — Generative AI Disclosure (Accurate & Mandatory)

SHIFTWARD **must** answer **Yes — Pre-Generated AI Content** on the Steamworks Content Survey and **No — Live-Generated AI Content**:

- **Pre-Generated AI Content (Disclosed per `assets/asset-manifest.json`):**
  - Legend character portrait references, 2x2 G-Buffer estimation passes, and L06 orthographic turnaround reference sheets generated offline using Nano Banana 3, then deterministically post-processed via open-source `BlacksoilShi/banana-relight-card` (Sobel alignment, OpenGL normal calibration, depth beveling) and `danielwh2/ply2d` (multi-view voxel hull carving & 4-face orthographic color projection).
- **Zero Live Runtime AI Generation:**
  - The shipped game performs zero runtime generative AI calls and requires no network connection or external API keys.
- **100% Deterministic / Procedural Systems:**
  - All 10 GLSL shaders (`relight_holo_card`, `card_frame_foil`, `voxel_slice_lit`, `highland_meadow`, `conduit_arc`, `ghost_path_scroll`, `slab_heat`, `hit_flash`, `tactical_vignette`, `card_tilt3d`), all 17 environmental/enemy/landmark voxel stacks, all procedural WAV SFX + 2-layer Highland BGM, and 100% of GDScript code (`src/`) are deterministic/procedural.
- **Third-Party Font License:**
  - `Be Vietnam Pro` Regular & Bold (`assets/fonts/`) — SIL Open Font License 1.1.

## 2. Pre-Upload Steamworks App Admin Steps (Partner Site)

1. Replace placeholder AppID `480000` and DepotID `480001` in `steam/app_build.vdf` and `steam/depot_win.vdf` with the real Steamworks IDs.
2. In Steamworks App Admin -> **Installation**: set Windows launch executable to `Shiftward.exe` (no leading slash/dot).
3. In **Depots**: configure the Windows depot and attach it to both the **Developer Comp** package and the **Store** package under **Associated Packages & DLC**.
4. **Publish** App Admin changes before running `steamcmd` (unpublished config causes `"Failed to get application info"`).
5. Create a dedicated build account with only **Edit App Metadata** and **Publish App Changes To Steam** permissions (never commit passwords or `config.vdf`).

## 3. Build Validation & Upload Workflow

1. Re-export Windows Desktop build to `builds/windows/Shiftward.exe` + `builds/windows/Shiftward.pck`.
2. Run read-only VDF & depot validator (must exit `0` with 0 errors, 0 warnings):
   ```powershell
   python check_steam_build.py steam/app_build.vdf --strict
   ```
3. Run dry-run preview upload (`"Preview" "1"` in `steam/app_build.vdf`) and verify `steam_output/` manifest lists `Shiftward.exe` and `Shiftward.pck` with zero `.pdb`, `.log`, or `.import` files.
4. Remove `"Preview" "1"`, upload via `steamcmd +login <build_account> +run_app_build ..\steam\app_build.vdf +quit`, assign to a private beta branch first, install & play >= 5 minutes via Steam's Play button, then promote to `default` manually on the Steamworks Builds page.

## 4. Technical & Steam Deck Verification Gates

- [x] `anti_aliasing/quality/msaa_2d=0` in `project.godot` (GL Compatibility + WebGL2 safe).
- [x] Zero missing glyphs in bundled `BeVietnamPro` TTF across all VI/EN UI strings and `data/*.json` (`tests/test_ui_layout.gd`).
- [x] Named `InputMap` actions with `physical_keycode` + `device=-1` gamepad bindings (`tools/audit_bindings.gd`).
- [x] Crash-safe atomic saves (`.tmp` + `.bak` + rename), `v1->v2` migration, and future-version refusal (`tools/save_roundtrip_test.gd`).
- [x] Multi-resolution layout gate passes across `1280x720`, `1280x800` (Steam Deck 16:10), and `1536x720` (`tests/test_ui_layout.gd`).
- [x] All 10 GLSL shaders pass GLES3 WebGL2 safety audit & headless compile gate (`tests/compile_shaders.gd`).
- [x] Steady-state 600-frame headless combat benchmark well within 16.67 ms budget (`tools/frame_stats.gd`).
