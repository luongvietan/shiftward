# Holo TCG & Collector Binder: implementation

**Updated:** 2026-12-19 · [Design](design.md) · [Testing](testing.md) · [Architecture](../../ARCHITECTURE.md)

## Approach

`CardWidget` layers three synchronized `TextureRect` planes sharing identical `tilt_uv_3d()` planar perspective math (`relight_holo_card.gdshader` + `card_frame_foil.gdshader`) so 4x frame typography stays razor-sharp while character silhouettes and weapons pop forward in 3D parallax. `VoxelStackNode` renders horizontal 2D voxel slice strips inside the 426x240 nearest-neighbor `SubViewport` with per-voxel normal lighting, quadratic wind bend, and 2.15x X-Ray vertical expansion (`V`). `OverlaysUI` hosts the modal screen stack (Title, Booster Pack, Relic Vault, 2-tab Binder, 360 Collector Inspector, Guide, Pause, End) with closed keyboard/gamepad focus traps.

## Code map

| File / module | Role in this feature |
|---|---|
| `src/ui/card_widget.gd` | 3-layer POM+GGX + Foil Frame + Break-Frame Popout widget; cached `StyleBoxFlat` & static uniform dirty-checking |
| `src/ui/art_registry.gd` | Cached texture loader for 512x727 G-Buffers, sculpted card frames, and frame-break zones |
| `src/ui/overlays_ui.gd` | Modal screen stack (Title, Booster rip, Relic Vault, Binder + Milestones tab, 360 Inspector, Pause, End) |
| `src/ui/overclock_cutin.gd` | 0.45s Holographic Legend Overclock cut-in banner with `reduce_flashing` support |
| `src/ui/shiftward_theme.gd` | Obsidian/Brass theme builder and `BeVietnamPro` Regular/Bold font singletons |
| `src/autoloads/loc.gd` | Complete VI/EN string registry (`STRINGS`) and formatted localization helpers |
| `src/view/voxel_stack_node.gd` | Pure-2D sprite-stacked voxel renderer with cached shader uniform updates |
| `src/shaders/relight_holo_card.gdshader`, `card_frame_foil.gdshader`, `voxel_slice_lit.gdshader` | GLES3 WebGL2-safe POM+GGX, foil filigree, and voxel slice lighting shaders |
| `assets/asset-manifest.json`, `tools/asset_report.py` | Asset provenance (accurate Pre-Generated AI disclosure) and raster dimension/alpha verifier |

## Data and config

- **Assets:** `assets/art/legends/gbuffer/L01..L06_*`, `assets/art/legends/frames/*`, `assets/voxels/legend_L01..L06_*`, `assets/fonts/BeVietnamPro-{Regular,Bold}.ttf`.
- **Persistence:** `BinderStore` (`user://shiftward_binder.json`, `BINDER_VERSION = 2`) persists `wins`, `unlocked`, `heirlooms`, `career`, and `milestones` atomically.

## Deviations from design

None — all visual layers, Binder rules, and asset disclosures match `design.md` and `assets/asset-manifest.json`.

## History

- 2026-12-18: Full 3-layer Holo cards, 6 ply2d Legends, 360 Inspector, and VI/EN localization shipped.
- 2026-12-19: Eliminated per-frame `StyleBoxFlat.new()` allocations in `CardWidget._draw()`, cached `VoxelStackNode` uniform pushes, and updated `assets/asset-manifest.json` with all 10 shaders.
