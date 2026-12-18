#!/usr/bin/env python3
"""
SHIFTWARD Iteration 3 — New Tactical Enemy 2.5D Voxel Slice Generators
Generates:
  - enemy_aegis_weaver_{albedo,normal}.png (20x20x16):
      Obsidian-brass floating hexagonal shield sentinel with glowing cyan-emerald crystal core & brass shield ring.
  - enemy_rift_stalker_{albedo,normal}.png (18x18x15):
      Sleek crouched obsidian-violet phase assassin with blazing magenta-crimson crescent claws & glowing void visor.

Registers both in assets/voxels/voxel_manifest.json and writes a zoomed preview sheet to
media/new_enemies_preview.png so silhouettes can be visually verified immediately.
"""
import json
import math
import os
import sys
from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TOOLS_DIR = os.path.dirname(os.path.abspath(__file__))
if TOOLS_DIR not in sys.path:
    sys.path.insert(0, TOOLS_DIR)

from generate_voxel_stacks import (  # noqa: E402
    VoxelGrid,
    OUT_DIR,
    MEDIA_DIR,
    MAT_MATTE,
    MAT_METAL,
    MAT_GLASS,
    MAT_EMISSIVE,
    C_OBS_DARK,
    C_OBS_MID,
    C_BRASS_DARK,
    C_BRASS_MID,
    C_BRASS_BRIGHT,
)

# Aegis Weaver — Cyan-Emerald Shield Palette
C_AEGIS_DARK = (16, 118, 122)
C_AEGIS_MID = (46, 230, 214)
C_AEGIS_HOT = (186, 255, 248)
C_AEGIS_EMERALD = (42, 218, 152)

# Rift Stalker — Obsidian-Violet & Blazing Magenta-Crimson Palette
C_VOID_DARK = (26, 18, 42)
C_VOID_MID = (58, 34, 92)
C_VOID_LIGHT = (108, 56, 156)
C_RIFT_MAGENTA = (217, 70, 239)
C_RIFT_CRIMSON = (255, 58, 138)
C_RIFT_HOT = (255, 206, 248)


def _in_hex(dx: float, dy: float, r: float) -> bool:
    ax = abs(dx)
    ay = abs(dy)
    return max(ay, ax * 0.866025 + ay * 0.5) <= r


def build_enemy_aegis_weaver() -> VoxelGrid:
    """20x20x16 Obsidian-brass floating hexagonal shield sentinel with glowing cyan-emerald crystal core."""
    g = VoxelGrid(20, 20, 16)
    cx, cy = 9.5, 9.5

    # Floating lower brass projection emitter & glowing cyan tether node (z=1..3)
    g.fill_cyl(cx, cy, 4.2, 1, 2, C_AEGIS_DARK, MAT_GLASS, hollow=True)
    g.fill_cyl(cx, cy, 2.2, 1, 2, C_AEGIS_MID, MAT_EMISSIVE)
    g.fill_cyl(cx, cy, 5.4, 3, 3, C_BRASS_DARK, MAT_METAL, hollow=True)

    # Outer floating brass hexagonal shield ring (z=5..10)
    for z in range(5, 11):
        ring_r = 8.4 if z in (6, 7, 8, 9) else 7.6
        for y in range(g.sy):
            for x in range(g.sx):
                dx = x - cx
                dy = y - cy
                if _in_hex(dx, dy, ring_r) and not _in_hex(dx, dy, ring_r - 1.45):
                    ang = math.atan2(dy, dx)
                    sec = abs(((ang + math.pi) / (math.pi / 3.0)) % 1.0 - 0.5)
                    if z in (7, 8) and sec < 0.22:
                        g.set(x, y, z, C_AEGIS_MID, MAT_EMISSIVE)
                    elif z in (5, 10):
                        g.set(x, y, z, C_BRASS_BRIGHT, MAT_METAL)
                    else:
                        g.set(x, y, z, C_OBS_DARK if sec > 0.36 else C_BRASS_MID, MAT_METAL if sec <= 0.36 else MAT_MATTE)

    # 3 floating hexagonal obsidian-brass bastion shield plates around perimeter (spaced so cyan core blazes!)
    for deg in (0, 120, 240):
        ang = math.radians(deg)
        px = int(round(cx + math.cos(ang) * 8.0))
        py = int(round(cy + math.sin(ang) * 8.0))
        g.fill_box(px - 1, py - 1, 4, px + 1, py + 1, 10, C_OBS_MID, MAT_MATTE)
        g.fill_box(px - 1, py - 1, 10, px + 1, py + 1, 11, C_BRASS_BRIGHT, MAT_METAL)
        g.set(px, py, 6, C_AEGIS_HOT, MAT_EMISSIVE)
        g.set(px, py, 7, C_AEGIS_MID, MAT_EMISSIVE)
        g.set(px, py, 8, C_AEGIS_EMERALD, MAT_EMISSIVE)

    # Inner faceted obsidian hexagonal chassis caps (open mid-band so cyan-emerald crystal pops!)
    for z in (4, 5, 10, 11):
        body_r = 4.6 if z in (5, 10) else 3.6
        for y in range(g.sy):
            for x in range(g.sx):
                dx = x - cx
                dy = y - cy
                if _in_hex(dx, dy, body_r):
                    g.set(x, y, z, C_OBS_DARK if z < 9 else C_OBS_MID, MAT_MATTE)

    # Large blazing cyan-emerald crystal core (z=4..14)
    for z in range(4, 15):
        if z <= 8:
            r = 1.8 + (z - 4) * 0.72
        else:
            r = max(1.2, 4.7 - (z - 8) * 0.65)
        for y in range(g.sy):
            for x in range(g.sx):
                d = abs(x - cx) + abs(y - cy)
                if d <= r * 1.25:
                    if d <= r * 0.68 or (z in (7, 8, 9) and d <= r * 1.05):
                        g.set(x, y, z, C_AEGIS_HOT if (z >= 8 and d <= 1.8) else C_AEGIS_MID, MAT_EMISSIVE)
                    else:
                        g.set(x, y, z, C_AEGIS_EMERALD if z % 2 == 0 else C_AEGIS_MID, MAT_GLASS)

    # Crown brass shield halo (z=12..15) so silhouette reads unmistakably from high isometric view!
    g.fill_cyl(cx, cy, 6.0, 12, 13, C_BRASS_MID, MAT_METAL, hollow=True)
    for deg in (0, 60, 120, 180, 240, 300):
        ang = math.radians(deg)
        tx = int(round(cx + math.cos(ang) * 5.8))
        ty = int(round(cy + math.sin(ang) * 5.8))
        g.set(tx, ty, 14, C_BRASS_BRIGHT, MAT_METAL)
        g.set(tx, ty, 15, C_AEGIS_HOT, MAT_EMISSIVE)

    # Bright apex crystal tip
    g.fill_box(9, 9, 13, 10, 10, 15, C_AEGIS_HOT, MAT_EMISSIVE)
    return g


def build_enemy_rift_stalker() -> VoxelGrid:
    """18x18x15 Sleek crouched obsidian-violet phase assassin with blazing magenta-crimson crescent claws."""
    g = VoxelGrid(18, 18, 15)

    # Four angular crouched digitigrade stalker legs (braced to lunge +X)
    for sy_off in (-1, 1):
        yc = 8.5 + sy_off * 4.2
        yi = int(round(yc))
        g.fill_box(2, yi - 1, 0, 4, yi, 2, C_VOID_DARK, MAT_MATTE)
        g.fill_box(3, yi - 1, 2, 5, yi, 5, C_VOID_MID, MAT_MATTE)
        g.set(3, yi, 3, C_RIFT_MAGENTA, MAT_EMISSIVE)
        yf = int(round(8.5 + sy_off * 3.2))
        g.fill_box(9, yf - 1, 0, 11, yf, 2, C_VOID_DARK, MAT_MATTE)
        g.fill_box(8, yf - 1, 2, 10, yf, 6, C_VOID_MID, MAT_METAL)

    # Sleek tapered obsidian-violet torso lunging sharply along +X (z=4..9)
    g.fill_box(4, 6, 4, 11, 11, 7, C_VOID_DARK, MAT_MATTE)
    g.fill_box(6, 7, 6, 13, 10, 9, C_VOID_MID, MAT_MATTE)
    g.fill_box(8, 7, 8, 13, 10, 9, C_VOID_LIGHT, MAT_METAL)
    for sx in (5, 7, 9, 11):
        g.set(sx, 8, 9, C_RIFT_MAGENTA, MAT_EMISSIVE)
        g.set(sx, 9, 9, C_RIFT_CRIMSON, MAT_EMISSIVE)

    # Sweeping obsidian-violet horned assassin hood & blazing void visor facing +X
    g.fill_box(11, 7, 8, 15, 10, 11, C_VOID_DARK, MAT_MATTE)
    g.fill_box(12, 7, 10, 14, 10, 12, C_VOID_LIGHT, MAT_METAL)
    g.fill_box(15, 7, 9, 15, 10, 10, C_RIFT_HOT, MAT_EMISSIVE)
    g.set(16, 8, 9, C_RIFT_CRIMSON, MAT_EMISSIVE)
    g.set(16, 9, 9, C_RIFT_CRIMSON, MAT_EMISSIVE)

    # Twin swept-back void assassin horns (solidly rooted to head)
    for sy_h in (6, 11):
        g.fill_box(11, sy_h, 10, 12, sy_h, 12, C_VOID_MID, MAT_METAL)
        g.fill_box(10, sy_h, 11, 11, sy_h, 13, C_RIFT_MAGENTA, MAT_EMISSIVE)
        g.set(9, sy_h, 13, C_RIFT_HOT, MAT_EMISSIVE)
        g.set(9, sy_h, 14, C_RIFT_HOT, MAT_EMISSIVE)

    # Blazing twin magenta-crimson crescent claws solidly mounted to forearms!
    for side in (-1, 1):
        base_y = 5 if side < 0 else 12
        g.fill_box(9, base_y, 5, 12, base_y + (1 if side < 0 else -1), 8, C_VOID_LIGHT, MAT_METAL)
        g.fill_box(10, base_y + side, 5, 12, base_y + side, 7, C_VOID_MID, MAT_METAL)
        arc_pts = [
            (12, base_y + side, 5, C_RIFT_CRIMSON),
            (13, base_y + side, 5, C_RIFT_MAGENTA),
            (13, base_y + side * 2, 6, C_RIFT_CRIMSON),
            (14, base_y + side * 2, 6, C_RIFT_MAGENTA),
            (15, base_y + side * 2, 6, C_RIFT_CRIMSON),
            (15, base_y + side, 6, C_RIFT_MAGENTA),
            (16, base_y + side, 6, C_RIFT_HOT),
            (17, base_y, 6, C_RIFT_HOT),
        ]
        for ax, ay, az, acol in arc_pts:
            g.set(ax, ay, az, acol, MAT_EMISSIVE)
            g.set(ax, ay, az + 1, C_RIFT_CRIMSON if acol != C_RIFT_HOT else C_RIFT_MAGENTA, MAT_EMISSIVE)

    # Solid arching phase-rift scarf / razor tail sweeping upward behind
    tail = [
        (4, 8, 7, C_VOID_MID, MAT_MATTE),
        (3, 8, 8, C_VOID_LIGHT, MAT_MATTE),
        (2, 8, 9, C_RIFT_MAGENTA, MAT_EMISSIVE),
        (1, 8, 10, C_RIFT_CRIMSON, MAT_EMISSIVE),
        (1, 8, 11, C_RIFT_MAGENTA, MAT_EMISSIVE),
        (2, 8, 12, C_RIFT_CRIMSON, MAT_EMISSIVE),
        (3, 8, 13, C_RIFT_HOT, MAT_EMISSIVE),
        (4, 8, 14, C_RIFT_HOT, MAT_EMISSIVE),
    ]
    for tx, ty, tz, tcol, tmat in tail:
        g.set(tx, ty, tz, tcol, tmat)
        g.set(tx, ty + 1, tz, C_VOID_DARK if tmat == MAT_MATTE else C_RIFT_MAGENTA, tmat)

    return g


def main() -> None:
    manifest_path = os.path.join(OUT_DIR, "voxel_manifest.json")
    manifest = {}
    if os.path.exists(manifest_path):
        with open(manifest_path, "r", encoding="utf-8") as f:
            manifest = json.load(f)

    builders = {
        "enemy_aegis_weaver": build_enemy_aegis_weaver,
        "enemy_rift_stalker": build_enemy_rift_stalker,
    }

    grids = {}
    for name, fn in builders.items():
        g = fn()
        grids[name] = g
        meta = g.export_slice_strips(name)
        manifest[name] = meta
        print(f"  [VOXEL] {name:<22} | {meta['sx']}x{meta['sy']}x{meta['sz']} | {meta['voxels']:5d} voxels")

    with open(manifest_path, "w", encoding="utf-8") as f:
        json.dump(manifest, f, indent=2)

    previews = [
        ("Aegis Weaver (20x20x16)", grids["enemy_aegis_weaver"].render_preview(35.0, 1.0, 4)),
        ("Aegis Weaver 2.15x", grids["enemy_aegis_weaver"].render_preview(35.0, 2.15, 3)),
        ("Rift Stalker (18x18x15)", grids["enemy_rift_stalker"].render_preview(35.0, 1.0, 4)),
        ("Rift Stalker 2.15x", grids["enemy_rift_stalker"].render_preview(35.0, 2.15, 3)),
    ]
    cw, ch = 220, 220
    sheet = Image.new("RGB", (cw * 2, ch * 2), (24, 34, 30))
    draw = ImageDraw.Draw(sheet)
    for idx, (label, im) in enumerate(previews):
        r, c = divmod(idx, 2)
        x0, y0 = c * cw, r * ch
        draw.rectangle([x0 + 4, y0 + 4, x0 + cw - 4, y0 + ch - 4], fill=(32, 46, 38), outline=(72, 96, 78))
        im_fit = im.copy()
        im_fit.thumbnail((cw - 20, ch - 36), Image.Resampling.NEAREST)
        px = x0 + (cw - im_fit.width) // 2
        py = y0 + (ch - 24 - im_fit.height) // 2
        sheet.paste(im_fit, (px, py), im_fit)
        draw.text((x0 + 12, y0 + ch - 22), label, fill=(244, 232, 192))

    out_preview = os.path.join(MEDIA_DIR, "new_enemies_preview.png")
    sheet.save(out_preview)
    print(f"[DONE] Updated {manifest_path} and wrote {out_preview}")


if __name__ == "__main__":
    main()
