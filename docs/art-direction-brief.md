# Art Direction Brief — SHIFTWARD ("Legends of the Faultline")

## Master Visual Reference — VESPERA ("Obsidian Eclipse")

- **Primary Visual Anchor:** `L06 VESPERA — Obsidian Eclipse` (`media/legends_holo_cards_showcase.png`, bottom-right). Every card, battlefield slab, architectural prop, HUD frame, and VFX accent MUST harmonize with Vespera's Gothic Dark Fantasy visual identity:
  - **Materials:** Volcanic obsidian stone (`#0A0D14`–`#181E2B`), burnished antique engraved gold filigree (`#5C4622` → `#C89B3C` → `#E8C97A`), pale moonlit cloth/metal highlights, faceted amethyst arcane energy (`#9D4EDD` / `#C77DFF`), and deep crimson-wine accents (`#8F1D32` / `#C42B48`).
  - **Hybrid Rendering Pillar:** High-resolution dark-fantasy anime collector cards (layered POM+GGX, selective foil, controlled frame-break) paired with a crisp **HD-2D Tactical Diorama** (pixel-consistent `640×360` `Nearest` battlefield + `hd2d_diorama_post.gdshader` outer tilt-shift DOF & selective warm-lantern/arcane bloom) and a slim translucent obsidian-gold HUD.
  - **Selective Benchmark Synthesis:** World rendering & camera discipline (*Triangle Strategy*), siege dread & pixel combat readability (*The Last Spell*), layered frame-break card craft (*Marvel Snap*), spring interaction & combo escalation (*Balatro*), physical slab weight (*Kenshō*), and transparent tactical prediction (*Into the Breach*).

## Game frame

- **Player fantasy:** High-stakes dark-fantasy tactician commanding mythic elemental Legends across a shifting obsidian-and-gold mechanical viaduct suspended over a twilight highland sanctuary, snapping triads into Overclock explosions with museum-grade foil TCG cards.
- **Core verbs:** Deploy Legends (`[HIGH]` & `[PATH]`), cast arcane Spells & Slab Runes, drag cards onto tectonic rails to slide rows or pivot 2x2 slab clusters, align elemental triads for Overclock cut-in ultimates, collect & inspect 3D Holo cards and forged Relics.
- **Engine and renderer:** Godot 4.7.2 (`GL Compatibility` / OpenGL 3.3 desktop + WebGL2), hybrid dual-layer viewport:
  1. Native `1280x720` (16:9, tested also at `1280x800` & `1536x720`) crisp UI + 3D POM/GGX Holo TCG cards (`LinearWithMipmaps`).
  2. `426x240` logical-pixel SubViewport upscaled 3x `Nearest` for the pure-2D voxel sprite-stacked tactical diorama.
- **Target platforms:** Windows Desktop (Steam) and WebGL2 browser builds.
- **Camera/view/facing:**
  - World diorama: 2:1 isometric 30-degree elevation (`cos(30°)=0.866`, `sin(30°)=0.5`), strict physical depth sorting (`depth = y*cos(E) + z*sin(E)`).
  - Cards & UI ornaments: flat orthographic front elevation with real-time mouse-driven perspective tilt on Holo cards.
- **Native viewport and common display scale:** `1280x720` reference viewport (`426x240` x3 diorama); hand cards display at `134x190px`, showcase/inspector cards at `186x264px` to `304x431px`, relic icons at `48x48px` to `64x64px` (authored at `128x128px`).
- **Typical asset size on screen:**
  - Spell/Rune G-Buffer cards (`C05..C10`): `512x727` source albedo/depth/normal/mask behind `732x1039` sculpted gold frame.
  - UI 9-slice frames: `256x256` (panels/modals) and `256x96` (buttons) scaled cleanly via `StyleBoxTexture`.
  - Relic medallion icons (`R01..R08`): `128x128` RGBA.
  - Collector card back: `512x727` RGB/RGBA.
  - Title ceremonial crest: `320x64` RGBA.

## Visual system

- **Preservation Lock (Gold-Standard Benchmark):** The 6 active Holo 3D Legend cards (`L01..L06` G-buffers, sculpted obsidian-gold frames, and break-frame masks), 6 articulated `ply2d` voxel Legends (`legend_L01..L06`), 6 voxel enemies, and 2 voxel landmarks (`landmark_core`, `landmark_anchor`) are the immutable visual anchor. Every upgraded asset must belong to this exact visual world.
- **Shape language:**
  - Architectural & UI chrome: chamfered octagonal obsidian stone plaques, recessed bevel channels, ornate symmetrical baroque filigree scrolls, riveted brushed-brass clasps, and diamond/hexagonal inset bezels. Avoid generic rounded SaaS rectangles, thin 1px neon wireframe outlines, and bouncy pill shapes.
  - Arcane spells & relics: crisp sculpted silhouettes combining carved dark-basalt geometry with sweeping ink-brush elemental ribbons, crystalline focal points, and brass astronomical/alchemical rings.
  - Environment diorama: organic layered hillside contours and terraced mossy riverbanks framing the crisp geometric 6x6 dark-obsidian slab viaduct.
- **Silhouette priorities:**
  - The 6x6 dark-obsidian & gold-inlaid tactical slab + glowing Legend/enemy voxel figures must always carry the highest figure-ground contrast on screen.
  - Spell illustrations must read cleanly at `134x190px` hand size via one unmistakable central emblem/phenomenon over a dark vignette backdrop.
  - Relic medallions must read at `48x48px` via a dark circular/octagonal gilded bezel framing one bold glowing central artifact.
- **Value structure:**
  - Deep Sanctuary Background (Meadow & River): restrained low-to-mid values (`L = 12%–34%`) so the playfield NEVER fights the board, units, or projectiles.
  - Obsidian Architectural Slabs & UI Panels: dark charcoal-obsidian (`L = 8%–22%`) with crisp specular antique-gold rim highlights (`L = 62%–86%`).
  - Focal Accents (Projectiles, Overclock, Primary CTA Metal, Card Art Focal Highlights): high luminance (`L = 70%–96%`), strictly budgeted to interactive and combat cues.
- **Palette roles and exact swatches:**
  - **Obsidian Base & Panel Interior:** `#0A0D13` (deep void), `#10151F` (obsidian stone), `#181F2C` (raised bevel slate), `#222B3B` (lit basalt).
  - **Antique Brushed Gold & Brass (Primary Chrome & Filigree):** `#5C4622` (deep bronze shadow), `#9E7834` (aged brass), `#C89B3C` (primary brushed gold), `#E8C97A` (burnished gold highlight), `#FFF2C2` (specular glint).
  - **Twilight Emerald-Slate Sanctuary Meadow (Wave 1–2):** `#0E1C1D` (deep pine shadow), `#162B29` (twilight moss), `#203D37` (mid highland emerald), `#2E5247` (moonlit sage crest), `#7A6E43` (warm lantern-gold breeze tip); stream `#0B1C26` -> `#14323F` -> `#285564` with `#94C7CE` soft moonlit shimmer.
  - **Golden Tectonic Dusk (Wave 3–4):** `#16161B` (twilight slate), `#28221D` (warm umber turf), `#4A3724` (dusk bronze), `#C88234` (amber canyon glint).
  - **Obsidian Crimson Eclipse (Wave 5 / Boss):** `#090A14` (eclipse indigo), `#141222` (shadowed basalt), `#26182C` (violet-ash turf), `#A82436` / `#E05228` (volcanic chasm rim glow).
  - **Twilight Flora Props:** Dusk-Blossom Sakura (`#1E1622` ebony bark, `#5E2844` deep plum blossom shadow, `#9C4D70` muted rose-sakura mid, `#E4B6CA` moonlit petal tip); Highland Cedar (`#102422`, `#1C3C36`, `#305E52`); Sanctuary War Banner (`#1C1E26` obsidian-brass pole, `#9E2232` deep crimson silk, `#D8A646` gold trim & lantern finial).
  - **Elemental Semantic Accents (Strict Restraint — Used on Gems, Glyphs & VFX Only, Never as Flat SaaS Box Outlines):** Pyro `#FF5A1F`, Volt `#00F0FF`, Cryo `#6EC1FF`, Kinetic `#F4C430`, Corrode `#7AE582`, Aether `#9D4EDD`, Danger `#D63442`.
- **Materials and surface cues:**
  - Obsidian stone: fine micro-grain matte dark slate with sharp chamfered edge catches.
  - Antique gold/brass: satin-brushed metallic sheen with warm ochre shadows and crisp specular highlights at corners and bevel ridges.
  - Ink-brush arcane magic (Spell cards): sumi-ink dark washes transitioning smoothly into luminous translucent elemental filaments, embers, and gold dust.
  - Voxel diorama materials: Matte foliage/stone (`A=255`), Brushed metal (`A=192`), Crystal/glass (`A=128`), Self-lit emissive (`A=64`).
- **Edge/line treatment:**
  - Card illustrations & UI chrome: crisp carved metallic edges, refined ink contours, zero fuzzy chromatic halos, zero rough 1px neon stroke outlines.
  - Voxel diorama (`426x240`): strict pixel-aligned integer geometry and nearest-neighbor sampling; zero blurry anti-aliased circles or noisy random per-pixel checkerboard static.
- **Lighting direction and contrast:**
  - Locked single key light from **upper-left front** (`(-0.52, -0.46, 0.72)` in diorama space; matching upper-left specular bevel falloff on all 9-slice UI panels, buttons, spell illustrations, and relic medallions).
  - Cool twilight teal-indigo ambient shadow fill; warm honey-gold firelight & Overclock bounce (`V = m / (1 + 0.68 * m)` Bayer-dithered in diorama).
- **Detail density and focal hierarchy:**
  - Background meadow/stream: low visual frequency (broad smooth contours, subtle stonework, gentle ripples).
  - UI frame borders: rich carved ornament concentrated strictly in the 18–26px perimeter corners/filigree; panel interiors stay calm, dark, and clean for maximum VI/EN text legibility.
  - Cards & combat units: highest visual detail and luminous contrast.
- **Motion character:**
  - Heavy carved-stone tectonic slide inertia on slabs, crisp snappy card elevation and 3D POM specular sweep, gentle rolling wind-field wave across meadow, banners, and petals.
- **Explicit exclusions:**
  - ZERO AI-generated text, letters, numerals, watermarks, or gibberish logos inside any generated raster image (all functional text remains 100% code-native via Be Vietnam Pro / Palatino supersampling).
  - ZERO flat solid bright-orange SaaS CTA rectangles or generic 1px neon cyan/purple/yellow wireframe panel borders.
  - ZERO bright lime-green retro checkerboard grass static, blinding white jagged river noise, cotton-candy pink sphere trees, or red-and-white airport windsocks.
  - ZERO crude flat-vector PIL clipart inside spell cards (`C05..C10`) or lumpy `draw_circle` yellow dot rail handles.
  - ZERO modifications or regressions to `L01..L06` Holo cards or `legend_L01..L06` voxel models.

## Technical contract

- **Asset dimensions/aspect (all multiples of 4 except legacy G-Buffer `512x727` exact contract):**
  - Spell/Rune G-Buffers (`assets/art/cards/gbuffer/C05..C10_{albedo,depth,normal,mask}.png`): `512x727` (exact `CARD_ASPECT` match with `L01..L06`, RGB/L opaque).
  - Sculpted 9-slice UI panels (`assets/art/ui/ui_panel_obsidian_gold.png`, `assets/art/ui/ui_panel_modal_ornate.png`): `256x256` RGBA, 9-slice patch margins `38px` (panels) / `56px` (modals).
  - Sculpted 9-slice UI buttons (`assets/art/ui/ui_btn_gold_primary.png`, `assets/art/ui/ui_btn_obsidian_slate.png`): `256x96` RGBA, 9-slice patch margins `32px` horizontal, `22px` vertical.
  - Title ornamental crest (`assets/art/ui/ui_title_crest.png`): `320x64` RGBA, centered transparent silhouette.
  - Collector card back (`assets/art/ui/card_back_obsidian_gold.png`): `512x727` RGBA (rounded card corners with true alpha exterior).
  - Relic medallion icons (`assets/art/ui/relics/relic_R01.png`..`relic_R08.png`): `128x128` RGBA, centered with `6px` safe margin, true alpha exterior.
  - Upgraded perimeter voxel strips (`assets/voxels/prop_sakura_tree_*`, `prop_pine_tree_*`, `prop_windsock_*`): exact existing `sx*sz x sy` dimensions from `voxel_manifest.json` (`576x24`, `480x24`, `396x12`).
- **Alpha/background:** All transparent sprites/UI frames/icons must have true alpha transparency verified via `asset_report.py --require-alpha`, exterior flood-fill chroma matting + spill suppression + outward RGB color bleed into `alpha==0` pixels to eliminate linear/mipmap halos.
- **Anchor/pivot/baseline:** UI 9-slices symmetrically centered; relic icons optically centered inside `128x128`; spell art centered to clear the sculpted header (`y < 170`) and bottom stat plaque (`y > 757`) of the `732x1039` frame.
- **Filtering/mipmaps/compression:** `LinearWithMipmaps` for cards & UI textures; `Nearest` with no mipmaps for the `426x240` diorama viewport and all `assets/voxels/*` strips.
- **Color space:** sRGB for albedo/UI/icon PNGs; linear data interpretation for `_depth`, `_normal`, and `_mask` maps.
- **Naming and folders:**
  - Reference seed: `assets/art_refs/hero_visual_target.png`
  - Raw generation scratch (git-ignored): `.godot/art_work/raw/`
  - Production UI & Relics: `assets/art/ui/`, `assets/art/ui/relics/`
  - Production Spell G-Buffers: `assets/art/cards/gbuffer/C05..C10_{albedo,depth,normal,mask}.png`
  - Production QA contact sheets: `media/qa_ui_chrome_sheet.png`, `media/qa_relic_icons_sheet.png`, `media/spells_luxury_contact_sheet.png`

## Visual target

- **Approved seed/reference paths:** `assets/art_refs/hero_visual_target.png` (locked in Step 3 before producing asset families) + existing `media/legends_holo_cards_showcase.png` (`L01..L06` gold standard).
- **Required do/don't examples:**
  - DO: dark obsidian stone + satin brushed antique-gold corner filigree + low-contrast twilight emerald-slate sanctuary backdrop letting the board and Holo cards pop.
  - DON'T: flat neon cyan/purple/yellow 1px box outlines, flat bright-orange CTA buttons, lime-green checkerboard grass noise, airport windsocks, or PIL geometric clipart inside spell cards.
- **Native-scale gameplay capture:** `media/shot_00_title_screen.png`, `media/shot_01_prep_board.png`, `media/shot_03_shift_overclock_preview.png`, `media/shot_04_overclock_cutin.png`, `media/shot_06_boss_combat.png`, `media/shot_07_booster_pack.png`, `media/shot_08_binder_grid.png`, `media/shot_09_binder_inspector_360.png`, `media/shot_10_victory_heirloom.png` (1280x720 OpenGL 3.3 live captures).
- **Approval owner/date:** Autonomous Game Art Director & SDD Controller — 2026-12-19.
