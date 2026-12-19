# Holo TCG & Collector Binder: testing

**Updated:** 2026-12-19 · [Design](design.md) · [Implementation](implementation.md)

## Acceptance criteria

- [x] Merging duplicates awakens `L02 MORRIGAN` from Lv1 -> Lv2 -> Lv3 SSR Prism (`tests/run_core_tests.gd` Test 8).
- [x] Fresh Binder owns all 6 Legends (`L01..L06`), Booster Packs roll 3 cards, and 24K Gold Heirloom engraving persists cleanly across disk reload (`tests/run_core_tests.gd` Test 9).
- [x] All 10 Career Milestones (`M01..M10`) evaluate deterministically with `M10_GRAND_COLLECTOR` gated on 3+ Legends at `finish_tier >= 3`, and career counters persist across reload (`tests/run_core_tests.gd` Test 23).
- [x] All 6 Luxury Spell/Rune cards (`C05..C10`) bind G-Buffer + sculpted frame with popout hidden and `finish_tier == 1` (`tests/test_ui_layout.gd` Spell pipeline check).
- [x] Title, Live HUD, Binder (Legends + 10 Milestones), 360 Collector Inspector, Victory (`Victory->Binder->END`), and Pause modals fit with 0 clipped controls, valid focus ownership, and 0 forbidden dev jargon across `1280x720`, `1280x800`, and `1536x720` in both VI and EN (`tests/test_ui_layout.gd`).
- [x] Every character across `Loc.STRINGS` (VI/EN), `data/*.json`, and all visible UI controls exists in both `BeVietnamPro-Regular.ttf` and `BeVietnamPro-Bold.ttf` with 0 missing glyphs (`tests/test_ui_layout.gd` Zero-Missing-Glyph Audit).
- [x] All 6 Legend G-Buffers (`512x727` RGBA) and 6 `ply2d` voxel strips (`480x20` RGBA with real alpha) pass raster validation (`tools/asset_report.py` + `assets/asset-manifest.json` integrity check).

## Regression risks

- Adding new UI symbols outside `BeVietnamPro`'s 459-glyph cmap — guarded automatically by `tests/test_ui_layout.gd`.
- Modifying `CardWidget` layer visibility or `OverlaysUI` Binder return screen — guarded by `tests/test_ui_layout.gd`.

## History

- 2026-12-19: Verified across all 3 viewports, VI/EN locales, glyph cmap audit, and `tools/asset_report.py`.
