# Holo TCG & Collector Binder

**Status:** implemented · **Updated:** 2026-12-19 · [GDD](../../GDD.md) · [Implementation](implementation.md) · [Testing](testing.md)

Every Legend (`L01..L06`) and Luxury Spell/Rune (`C05..C10`) renders as a tactile 3D collectible TCG slab with live mouse-tilt Parallax Occlusion Mapping (POM), Cook-Torrance GGX metallic specular, 5 progressive holographic finishes (`PBR`, `SAR Etch`, `Cosmos`, `SSR Prism`, `24K Gold Heirloom`), and 6 Tectonic Seals — paired with articulated pure-2D `ply2d` voxel stacks on the battlefield and a local 360-degree Collector Binder tracking 10 Career Milestones and permanent Victory Heirlooms. Serves Pillar 4 (*Tactile Collector Craft Without Monetization*).

## Rules

1. **6-Legend + 6-Spell Roster:** Active roster consists of `L01 KAZURA` (PYRO/PATH), `L02 MORRIGAN` (VOLT/HIGH), `L03 QINGLING` (CORRODE/HIGH), `L04 LINGXIA` (CRYO/HIGH), `L05 ROSALYN` (KINETIC/PATH), and `L06 VESPERA` (AETHER/HIGH Wildcard), plus 6 dual-cast Spells/Runes (`C05..C10`). All 6 Legends start inspectable in the local Binder (`count_owned() == 6`, zero P2W/MTX).
2. **3-Layer Card Slab Stack:** Legend cards (`L01..L06`) compose Layer 1 (`HoloPortrait` with `relight_holo_card.gdshader` POM+GGX), Layer 2 (`StaticCardFrame` with synchronized `card_frame_foil.gdshader` 3D tilt & filigree sparkle), and Layer 3 (`HoloPopOut` with `popout_only=1.0` + dynamic drop-shadow). Luxury Spells/Runes (`C05..C10`) use Layers 1+2 with `popout_only` disabled and default `SAR Etch (finish_tier=1)`.
3. **Holo Awakening & Booster Pack Rolls:** Merging duplicate Legends on the board upgrades Lv1 -> Lv2 (`+35%` stats, Cosmos finish aura) -> Lv3 (`+85%` stats, SSR Prism finish aura + enhanced Ultimate). Clearing a wave opens a 3-card interactive Booster Pack rolling Finish Tier (`0..4`) and Tectonic Seals (`SWIFT`, `VOLTAIC`, `COOLING`, `RESONANT`, `BULWARK`, `BLOODFORGE`).
4. **24K Gold Heirloom Engraving & 10 Career Milestones:** Winning Wave 5 lets the player engrave an MVP Legend as a permanent `finish_tier=4` 24K Gold Heirloom stamped with `WIN#XX · DMG` (`*24K` serial tag, `+ATK/+DEF` bonus) saved to `user://shiftward_binder.json`. Ten Career Milestones (`M01..M10`) unlock locally with live toast callouts and a dedicated Binder Milestones tab.
5. **Bilingual VI/EN & Accurate AI Disclosure:** Every UI string renders in both Vietnamese (`VI`) and English (`EN`) using bundled `Be Vietnam Pro` Regular & Bold (`SIL OFL 1.1`) with zero missing glyphs. Pre-generated AI Legend portrait references and L06 orthographic turnaround sheets are accurately disclosed in `assets/asset-manifest.json` and `steam/STEAM_RELEASE_CHECKLIST.md` (zero live runtime AI generation).

## Numbers

| Name | Value | Unit | Source / What to watch |
|---|---|---|---|
| Active Legends / Spells | 6 / 6 | cards | `data/legends.json`, `data/cards.json` |
| Legend G-Buffer resolution | 512 x 727 (0.7045 aspect) | px | `assets/art/legends/gbuffer/L01..L06_{albedo,depth,normal,mask}.png` |
| Legend `ply2d` voxel strip size | 480 x 20 (24 slices) | px | `assets/voxels/legend_L01..L06_{albedo,normal}.png` |
| Holographic Finish Tiers | 5 (`0=PBR`..`4=24K Gold`) | tiers | `src/shaders/relight_holo_card.gdshader` |
| Tectonic Seals / Career Milestones | 6 / 10 | entries | `DeckController.ALL_SEALS`, `BinderStore.MILESTONE_IDS` |
| Max engraved Heirlooms retained | 24 | records | `BinderStore.engrave_heirloom()` |

## Edge cases

- **Victory -> Binder -> Close return path:** Opening the Collector Binder from the Victory screen and closing it returns cleanly to `ScreenId.END`, never dropping back to `TITLE`.
- **M10 Grand Collector gating:** `M10_GRAND_COLLECTOR` stays locked on a fresh 6-owned profile until at least 3 distinct Legends reach `finish_tier >= 3` or hold a 24K Heirloom.
- **No dev jargon or missing glyphs:** `tests/test_ui_layout.gd` rejects internal strings (`POM+GGX`, `PLY2D`, `RUN TELEMETRY`) and verifies every visible & localized glyph exists in both `BeVietnamPro` TTFs.

## History

- 2026-12-18: 3-layer Holo card stack, 6 ply2d voxel Legends, Booster rip ceremony, 360 Inspector, and 10 Milestones implemented.
- 2026-12-19: Replaced all 4 missing `BeVietnamPro` glyphs (`⇄◆◇★`), cached `CardWidget` `StyleBoxFlat`/shader state, and verified `tools/asset_report.py` + `assets/asset-manifest.json`.
