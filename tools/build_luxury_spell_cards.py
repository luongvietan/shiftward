#!/usr/bin/env python3
"""
SHIFTWARD v0.4 — Luxury Baroque Obsidian & Gold Arcane Spell / Slab Rune Cards (C05–C10)
+ L06 Vespera 006/006 Serial Frame Patch.

Generates museum-grade matching TCG card slabs for all 6 Spell & Slab Rune cards using the
exact Nano Banana 3 sculpted obsidian-and-gold master frame (`tcg_luxury_obsidian_gold_frame_*.jpg`),
high-res painterly volumetric arcane sigil artwork, matching 4-map G-buffers (`albedo`, `depth`,
`normal`, `mask`), and 2x supersampled metallic gold typography with ZERO clipped text!
"""
from __future__ import annotations

import math
import sys
from pathlib import Path

import cv2
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(r"d:\gamstu\shiftward")
sys.path.insert(0, str(ROOT / "tools"))
import build_nano_hybrid_frames as nhf  # noqa: E402

SPELL_FRAME_DIR = ROOT / "assets" / "art" / "cards" / "frames"
SPELL_GBUF_DIR = ROOT / "assets" / "art" / "cards" / "gbuffer"
MEDIA_DIR = ROOT / "media"

CW, CH = nhf.CW, nhf.CH  # 732 x 1039
GW, GH = 512, 727        # Exact G-Buffer aspect matching L01..L06!

SPELLS_META = [
    {
        "id": "C05", "cost": "1", "name": "FAULTLINE SPARK", "subtitle": "PYROCLASM SPELL",
        "rarity": "SPELL", "element": "PYRO", "slot": "SPELL",
        "stats": [("DMG", "30"), ("DRAW", "+1*")],
        "tagline": "ROW BLAST 30 DMG  •  DRAW 1 IF OVERCLOCK",
        "shift": "SHIFT: ROW (0 HEAT)", "serial": "S01/006",
        "motif": "magma_rift",
    },
    {
        "id": "C06", "cost": "0", "name": "TECTONIC SURGE", "subtitle": "SEISMIC CATALYST",
        "rarity": "SPELL", "element": "KINETIC", "slot": "SPELL",
        "stats": [("SHIFT", "+1"), ("ENG", "+1")],
        "tagline": "GAIN +1 SHIFT CHARGE & +1 ENERGY NOW",
        "shift": "SHIFT: 2X2 (0 HEAT)", "serial": "S02/006",
        "motif": "kinetic_orb",
    },
    {
        "id": "C07", "cost": "1", "name": "OVERDRIVE CONDUIT", "subtitle": "ARCANE AMPLIFIER",
        "rarity": "SPELL", "element": "VOLT", "slot": "SPELL",
        "stats": [("OC", "+2.5s"), ("PULSE", "24")],
        "tagline": "EXTEND OVERCLOCK +2.5s  •  PULSE 24 DMG",
        "shift": "SHIFT: ROW (SHOCK 3s)", "serial": "S03/006",
        "motif": "volt_coil",
    },
    {
        "id": "C08", "cost": "1", "name": "DRAFT BLUEPRINT", "subtitle": "ARCHITECT'S CODEX",
        "rarity": "SPELL", "element": "KINETIC", "slot": "SPELL",
        "stats": [("DRAW", "+2"), ("ENG", "+1")],
        "tagline": "DRAW 2 CARDS & RECOVER +1 ENERGY",
        "shift": "SHIFT: 2X2 (CHILL 2s)", "serial": "S04/006",
        "motif": "astrolabe",
    },
    {
        "id": "C09", "cost": "1", "name": "OIL POUR", "subtitle": "ALCHEMICAL SLAB RUNE",
        "rarity": "RUNE", "element": "PYRO", "slot": "PATH",
        "stats": [("SLOW", "-20%"), ("PYRO", "+35%")],
        "tagline": "COAT PATH SLAB  •  IGNITES PYRO DAMAGE",
        "shift": "SHIFT: ROW (+12 DMG)", "serial": "S05/006",
        "motif": "oil_crucible",
    },
    {
        "id": "C10", "cost": "1", "name": "HASTE MASONRY", "subtitle": "CHRONO SLAB RUNE",
        "rarity": "RUNE", "element": "VOLT", "slot": "HIGH",
        "stats": [("SPD", "+28%"), ("SLAB", "HIGH")],
        "tagline": "RUNE FOUNDATION  •  +28% ATTACK SPEED",
        "shift": "SHIFT: 2X2 (0 HEAT)", "serial": "S06/006",
        "motif": "haste_spire",
    },
]


def _make_radial_bg(w: int, h: int, c_center: tuple, c_mid: tuple, c_edge: tuple, cy_frac: float = 0.44) -> np.ndarray:
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    nx = (xx - w * 0.5) / (w * 0.55)
    ny = (yy - h * cy_frac) / (h * 0.42)
    r = np.sqrt(nx * nx + ny * ny)
    # Subtle painterly nebula swirl
    ang = np.arctan2(ny, nx)
    swirl = 0.08 * np.sin(ang * 3.0 + r * 5.2) + 0.05 * np.cos(ang * 5.0 - r * 7.5)
    u = np.clip(r + swirl, 0.0, 1.35)
    c0 = np.array(c_center, dtype=np.float32)
    c1 = np.array(c_mid, dtype=np.float32)
    c2 = np.array(c_edge, dtype=np.float32)
    t1 = np.clip(u / 0.52, 0.0, 1.0)[..., None]
    t2 = np.clip((u - 0.52) / 0.72, 0.0, 1.0)[..., None]
    col = c0 * (1.0 - t1) + c1 * t1
    col = col * (1.0 - t2) + c2 * t2
    # Subtle diagonal cathedral light shafts + painterly stone grain & deep vignette
    shaft = np.exp(-(((nx * 0.72 + ny * 0.48 - 0.08) * 3.2) ** 2)) * 26.0
    col += shaft[..., None] * (c0 / 255.0)
    # Multi-frequency organic arcane nebula clouds
    clouds = (
        np.sin(nx * 4.5 + np.cos(ny * 3.8)) * 0.5
        + np.cos(nx * 9.0 - ny * 7.2) * 0.3
        + np.sin((nx + ny) * 14.0) * 0.2
    )
    col += (clouds[..., None] * 14.0) * (c1 / 255.0 + 0.15)
    vig = np.clip(1.0 - np.maximum(0.0, r - 0.52) * 0.72, 0.32, 1.0)
    col *= vig[..., None]
    return np.clip(col, 0, 255).astype(np.uint8)


def _draw_glowing_layer(base: Image.Image, draw_fn, blur_r: float = 10.0, alpha_boost: float = 1.0) -> Image.Image:
    layer = Image.new("RGBA", base.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    draw_fn(d)
    glow = layer.filter(ImageFilter.GaussianBlur(blur_r))
    if alpha_boost != 1.0:
        arr = np.array(glow, dtype=np.float32)
        arr[..., 3] = np.clip(arr[..., 3] * alpha_boost, 0, 255)
        glow = Image.fromarray(arr.astype(np.uint8), "RGBA")
    out = Image.alpha_composite(base, glow)
    return Image.alpha_composite(out, layer)


def _poly_star(cx: float, cy: float, r_out: float, r_in: float, pts: int, rot: float = 0.0) -> list[tuple[float, float]]:
    res = []
    for i in range(pts * 2):
        a = rot + i * math.pi / pts
        r = r_out if i % 2 == 0 else r_in
        res.append((cx + math.cos(a) * r, cy + math.sin(a) * r))
    return res


def _draw_arcane_sigil_art(meta: dict) -> tuple[Image.Image, np.ndarray, np.ndarray]:
    """Synthesizes crisp high-res dark-fantasy arcane spell art + height & subject mask."""
    W, H = GW, GH
    cx, cy = W * 0.5, H * 0.445
    motif = meta["motif"]
    elem = meta["element"]

    palettes = {
        "PYRO":    ((255, 160, 70),  (138, 36, 18),  (18, 8, 12)),
        "KINETIC": ((255, 224, 118), (118, 78, 22),  (16, 12, 10)),
        "VOLT":    ((120, 245, 255), (18, 72, 118),  (10, 14, 26)),
    }
    p_hi, p_mid, p_dark = palettes.get(elem, palettes["VOLT"])
    bg = _make_radial_bg(W, H, p_hi, p_mid, p_dark, cy_frac=0.445)
    canvas = Image.fromarray(bg, "RGB").convert("RGBA")

    # Separate depth/height canvas (float 0..1) and hero mask (0..1)
    hmap = np.full((H, W), 0.16, dtype=np.float32)
    mask_img = Image.new("L", (W, H), 0)
    md = ImageDraw.Draw(mask_img)

    # Background sacred geometry rings (mid-depth 0.34)
    def draw_bg_rings(d: ImageDraw.ImageDraw) -> None:
        ring_col = (p_hi[0], p_hi[1], p_hi[2], 115)
        for rad, w in [(166, 2), (148, 4), (116, 2), (82, 2)]:
            d.ellipse((cx - rad, cy - rad, cx + rad, cy + rad), outline=ring_col, width=w)
        # Rune ticks around outer ring
        for i in range(24):
            a = i * math.tau / 24.0
            r1 = 148 if i % 2 == 0 else 154
            r2 = 166
            d.line(
                [(cx + math.cos(a) * r1, cy + math.sin(a) * r1),
                 (cx + math.cos(a) * r2, cy + math.sin(a) * r2)],
                fill=(p_hi[0], p_hi[1], p_hi[2], 140), width=2,
            )
        # Inscribed hexagram
        for rot in (0.0, math.pi / 6.0):
            pts = [(cx + math.cos(rot + k * math.tau / 3.0) * 144, cy + math.sin(rot + k * math.tau / 3.0) * 144) for k in range(3)]
            d.polygon(pts, outline=(p_hi[0], p_hi[1], p_hi[2], 85), width=2)

    canvas = _draw_glowing_layer(canvas, draw_bg_rings, blur_r=5.5, alpha_boost=0.85)
    # Add mid-depth for rings
    ring_m = Image.new("L", (W, H), 0)
    rd = ImageDraw.Draw(ring_m)
    rd.ellipse((cx - 166, cy - 166, cx + 166, cy + 166), outline=180, width=10)
    rd.ellipse((cx - 118, cy - 118, cx + 118, cy + 118), outline=140, width=6)
    hmap = np.maximum(hmap, np.array(ring_m.filter(ImageFilter.GaussianBlur(3.0)), dtype=np.float32) / 255.0 * 0.42)

    # Motif-specific centerpiece (high-relief foreground hero 0.65..0.95!)
    fg_h = Image.new("L", (W, H), 0)
    fhd = ImageDraw.Draw(fg_h)

    if motif == "magma_rift":
        # Molten diagonal volcanic lightning fissure + fractured basalt shards
        def draw_magma(d: ImageDraw.ImageDraw) -> None:
            pts = [(cx - 155, cy + 95), (cx - 72, cy + 20), (cx - 18, cy + 44), (cx + 42, cy - 36), (cx + 96, cy - 12), (cx + 160, cy - 102)]
            d.line(pts, fill=(255, 86, 22, 235), width=24, joint="curve")
            d.line(pts, fill=(255, 206, 92, 255), width=11, joint="curve")
            d.line(pts, fill=(255, 250, 228, 255), width=4, joint="curve")
            # Floating obsidian rock shards flanking the rift
            shards = [
                [(cx - 95, cy - 68), (cx - 40, cy - 92), (cx - 28, cy - 36), (cx - 78, cy - 22)],
                [(cx + 44, cy + 40), (cx + 105, cy + 18), (cx + 118, cy + 72), (cx + 58, cy + 88)],
                [(cx - 118, cy + 28), (cx - 88, cy + 4), (cx - 78, cy + 48)],
                [(cx + 76, cy - 82), (cx + 116, cy - 96), (cx + 102, cy - 52)],
            ]
            for sh in shards:
                d.polygon(sh, fill=(32, 24, 34, 245), outline=(255, 168, 72, 235), width=3)
            # Central solar flare star
            d.polygon(_poly_star(cx, cy, 62, 18, 8, math.pi / 8.0), fill=(255, 235, 175, 245), outline=(255, 110, 32, 255), width=3)
        canvas = _draw_glowing_layer(canvas, draw_magma, blur_r=14.0, alpha_boost=1.25)
        fhd.polygon(_poly_star(cx, cy, 68, 22, 8, math.pi / 8.0), fill=245)
        fhd.line([(cx - 155, cy + 95), (cx - 72, cy + 20), (cx - 18, cy + 44), (cx + 42, cy - 36), (cx + 96, cy - 12), (cx + 160, cy - 102)], fill=230, width=28)
        md.polygon(_poly_star(cx, cy, 74, 26, 8, math.pi / 8.0), fill=255)
        md.line([(cx - 155, cy + 95), (cx + 160, cy - 102)], fill=230, width=40)

    elif motif == "kinetic_orb":
        # Golden brass tectonic gyroscope + emerald-cyan energy core
        def draw_kinetic(d: ImageDraw.ImageDraw) -> None:
            for rx, ry, col, w in [
                (128, 54, (245, 194, 68, 245), 9),
                (54, 128, (245, 194, 68, 245), 9),
                (96, 96, (255, 226, 134, 240), 6),
            ]:
                d.ellipse((cx - rx, cy - ry, cx + rx, cy + ry), outline=col, width=w)
            # 4 cardinal brass arrowheads (2x2 tectonic pivot)
            for k in range(4):
                a = k * math.pi * 0.5 + math.pi * 0.25
                px, py = cx + math.cos(a) * 116, cy + math.sin(a) * 116
                d.polygon(_poly_star(px, py, 20, 9, 4, a), fill=(255, 214, 96, 255), outline=(120, 72, 16, 255), width=2)
            # Radiant emerald-teal core crystal
            d.polygon(_poly_star(cx, cy, 56, 28, 4, 0.0), fill=(52, 232, 214, 250), outline=(255, 248, 204, 255), width=4)
            d.polygon(_poly_star(cx, cy, 30, 14, 4, math.pi / 4.0), fill=(242, 255, 252, 255))
        canvas = _draw_glowing_layer(canvas, draw_kinetic, blur_r=12.0, alpha_boost=1.15)
        fhd.ellipse((cx - 110, cy - 110, cx + 110, cy + 110), outline=210, width=18)
        fhd.polygon(_poly_star(cx, cy, 62, 32, 4, 0.0), fill=250)
        md.ellipse((cx - 128, cy - 128, cx + 128, cy + 128), fill=235)

    elif motif == "volt_coil":
        # Twin obsidian-brass Tesla prism pillars arcing vivid cyan overdrive lightning!
        def draw_volt(d: ImageDraw.ImageDraw) -> None:
            for side in (-1, 1):
                px = cx + side * 88
                pillar = [(px - 20, cy + 118), (px - 14, cy - 78), (px, cy - 108), (px + 14, cy - 78), (px + 20, cy + 118)]
                d.polygon(pillar, fill=(24, 34, 52, 248), outline=(196, 164, 92, 245), width=3)
                for y_ring in (-58, -22, 16, 54):
                    d.rectangle((px - 22, cy + y_ring, px + 22, cy + y_ring + 7), fill=(235, 198, 98, 250))
                d.ellipse((px - 18, cy - 118, px + 18, cy - 82), fill=(86, 238, 255, 255), outline=(255, 255, 255, 255), width=3)
            # Crackling triple lightning arcs between coils
            for dy, col, w in [(-96, (0, 240, 255, 245), 8), (-42, (165, 248, 255, 245), 5), (18, (158, 120, 255, 230), 6)]:
                pts = [(cx - 84, cy + dy), (cx - 42, cy + dy - 18), (cx, cy + dy + 14), (cx + 42, cy + dy - 14), (cx + 84, cy + dy)]
                d.line(pts, fill=col, width=w)
                d.line(pts, fill=(255, 255, 255, 255), width=max(2, w // 3))
            # Center diamond overload prism
            d.polygon(_poly_star(cx, cy - 28, 44, 18, 4, 0.0), fill=(210, 252, 255, 255), outline=(0, 232, 255, 255), width=4)
        canvas = _draw_glowing_layer(canvas, draw_volt, blur_r=12.0, alpha_boost=1.2)
        fhd.rectangle((cx - 112, cy - 118, cx - 64, cy + 118), fill=225)
        fhd.rectangle((cx + 64, cy - 118, cx + 112, cy + 118), fill=225)
        fhd.polygon(_poly_star(cx, cy - 28, 50, 22, 4, 0.0), fill=252)
        md.rectangle((cx - 118, cy - 122, cx + 118, cy + 122), fill=240)

    elif motif == "astrolabe":
        # Golden celestial tactical astrolabe + floating glowing blueprint scroll crystals
        def draw_astro(d: ImageDraw.ImageDraw) -> None:
            for r, w in [(126, 7), (92, 5), (56, 4)]:
                d.ellipse((cx - r, cy - r, cx + r, cy + r), outline=(245, 206, 98, 250), width=w)
            # Orbital compass arms
            for ang in (0.35, 1.92, -0.65):
                x1, y1 = cx - math.cos(ang) * 140, cy - math.sin(ang) * 140
                x2, y2 = cx + math.cos(ang) * 140, cy + math.sin(ang) * 140
                d.line([(x1, y1), (x2, y2)], fill=(255, 226, 134, 240), width=4)
            # Two floating illuminated blueprint card silhouettes
            for dx, dy, rot_c in [(-66, -12, (72, 232, 218, 235)), (66, 12, (255, 198, 72, 235))]:
                box = [(cx + dx - 30, cy + dy - 44), (cx + dx + 30, cy + dy - 44), (cx + dx + 30, cy + dy + 44), (cx + dx - 30, cy + dy + 44)]
                d.polygon(box, fill=(18, 30, 44, 235), outline=rot_c, width=4)
                d.polygon(_poly_star(cx + dx, cy + dy, 16, 7, 4, 0.0), fill=rot_c)
            d.polygon(_poly_star(cx, cy, 34, 12, 8, 0.0), fill=(255, 248, 210, 255), outline=(245, 190, 56, 255), width=3)
        canvas = _draw_glowing_layer(canvas, draw_astro, blur_r=10.0, alpha_boost=1.1)
        fhd.ellipse((cx - 126, cy - 126, cx + 126, cy + 126), outline=215, width=16)
        fhd.ellipse((cx - 56, cy - 56, cx + 56, cy + 56), fill=240)
        md.ellipse((cx - 134, cy - 134, cx + 134, cy + 134), fill=235)

    elif motif == "oil_crucible":
        # Glowing carved obsidian slab tile drenched in molten amber-crimson alchemical oil + flame sigil
        def draw_oil(d: ImageDraw.ImageDraw) -> None:
            # Isometric stone slab base
            slab_top = [(cx, cy - 26), (cx + 138, cy + 42), (cx, cy + 110), (cx - 138, cy + 42)]
            slab_l = [(cx - 138, cy + 42), (cx, cy + 110), (cx, cy + 142), (cx - 138, cy + 74)]
            slab_r = [(cx + 138, cy + 42), (cx, cy + 110), (cx, cy + 142), (cx + 138, cy + 74)]
            d.polygon(slab_l, fill=(28, 22, 32, 250), outline=(145, 92, 48, 220), width=2)
            d.polygon(slab_r, fill=(18, 15, 24, 250), outline=(120, 74, 38, 220), width=2)
            d.polygon(slab_top, fill=(44, 24, 28, 250), outline=(242, 168, 72, 245), width=3)
            # Glossy dark-amber oil pool & rising ignition flame
            d.ellipse((cx - 92, cy + 4, cx + 92, cy + 84), fill=(18, 10, 14, 245), outline=(255, 118, 36, 245), width=4)
            d.ellipse((cx - 64, cy + 18, cx + 64, cy + 70), fill=(186, 52, 16, 220), outline=(255, 198, 86, 255), width=3)
            # Stylized rising alchemical flame rune
            flame = [(cx, cy - 122), (cx + 46, cy - 42), (cx + 26, cy + 28), (cx, cy + 48), (cx - 26, cy + 28), (cx - 46, cy - 42)]
            d.polygon(flame, fill=(255, 92, 24, 242), outline=(255, 218, 110, 255), width=4)
            inner_f = [(cx, cy - 78), (cx + 22, cy - 22), (cx, cy + 32), (cx - 22, cy - 22)]
            d.polygon(inner_f, fill=(255, 242, 186, 255))
        canvas = _draw_glowing_layer(canvas, draw_oil, blur_r=12.0, alpha_boost=1.2)
        fhd.polygon([(cx, cy - 122), (cx + 48, cy - 42), (cx + 138, cy + 42), (cx, cy + 142), (cx - 138, cy + 42), (cx - 48, cy - 42)], fill=238)
        md.polygon([(cx, cy - 126), (cx + 142, cy + 42), (cx, cy + 146), (cx - 142, cy + 42)], fill=245)

    else:  # haste_spire
        # Electrified chrono-runic foundation pedestal with twin wing chevrons & sapphire lightning clock
        def draw_haste(d: ImageDraw.ImageDraw) -> None:
            slab_top = [(cx, cy - 18), (cx + 136, cy + 48), (cx, cy + 114), (cx - 136, cy + 48)]
            slab_l = [(cx - 136, cy + 48), (cx, cy + 114), (cx, cy + 144), (cx - 136, cy + 78)]
            slab_r = [(cx + 136, cy + 48), (cx, cy + 114), (cx, cy + 144), (cx + 136, cy + 78)]
            d.polygon(slab_l, fill=(22, 34, 52, 250), outline=(88, 214, 245, 220), width=2)
            d.polygon(slab_r, fill=(14, 24, 40, 250), outline=(66, 178, 218, 220), width=2)
            d.polygon(slab_top, fill=(24, 44, 68, 250), outline=(120, 245, 255, 245), width=3)
            # Ascending triple speed chevrons (>> pointing upward)
            for idx, dy in enumerate([16, -28, -72]):
                w_c = 72 - idx * 12
                pts = [(cx - w_c, cy + dy + 28), (cx, cy + dy - 18), (cx + w_c, cy + dy + 28)]
                d.line(pts, fill=(46, 234, 255, 250), width=12 - idx * 2, joint="curve")
                d.line(pts, fill=(238, 255, 255, 255), width=4)
            # Chrono crystal core
            d.polygon(_poly_star(cx, cy + 36, 44, 18, 6, 0.0), fill=(255, 224, 118, 250), outline=(0, 240, 255, 255), width=3)
        canvas = _draw_glowing_layer(canvas, draw_haste, blur_r=11.0, alpha_boost=1.18)
        fhd.polygon([(cx, cy - 96), (cx + 136, cy + 48), (cx, cy + 144), (cx - 136, cy + 48)], fill=238)
        md.polygon([(cx, cy - 102), (cx + 140, cy + 48), (cx, cy + 148), (cx - 140, cy + 48)], fill=245)

    # Sparse luminous motes around centerpiece
    rng = np.random.default_rng(abs(hash(meta["id"])) % 100000)
    def draw_sparks(d: ImageDraw.ImageDraw) -> None:
        for _ in range(36):
            ang = rng.uniform(0, math.tau)
            rad = rng.uniform(35, 195)
            sx, sy = cx + math.cos(ang) * rad, cy + math.sin(ang) * rad * 1.05
            rr = rng.uniform(1.5, 4.2)
            col = (255, 248, 224, int(rng.uniform(140, 245))) if rng.random() > 0.4 else (p_hi[0], p_hi[1], p_hi[2], 210)
            d.ellipse((sx - rr, sy - rr, sx + rr, sy + rr), fill=col)
    canvas = _draw_glowing_layer(canvas, draw_sparks, blur_r=3.0, alpha_boost=0.95)

    # Smooth heightmap & Sobel normal map
    fg_blur = np.array(fg_h.filter(ImageFilter.GaussianBlur(7.0)), dtype=np.float32) / 255.0
    hmap = np.clip(np.maximum(hmap, fg_blur * 0.88 + 0.08), 0.04, 0.96)
    mask_arr = np.array(mask_img.filter(ImageFilter.GaussianBlur(3.0)), dtype=np.uint8)

    return canvas.convert("RGB"), (hmap * 255.0).astype(np.uint8), mask_arr


def _height_to_normal(depth_u8: np.ndarray, strength: float = 3.2) -> np.ndarray:
    d = depth_u8.astype(np.float32) / 255.0
    gx = cv2.Sobel(d, cv2.CV_32F, 1, 0, ksize=3) * strength
    gy = cv2.Sobel(d, cv2.CV_32F, 0, 1, ksize=3) * strength
    nx = -gx
    ny = gy  # OpenGL +Y up
    nz = np.ones_like(d)
    inv = 1.0 / np.sqrt(nx * nx + ny * ny + nz * nz + 1e-6)
    out = np.stack([(nx * inv) * 0.5 + 0.5, (ny * inv) * 0.5 + 0.5, (nz * inv) * 0.5 + 0.5], axis=-1)
    return np.clip(out * 255.0, 0, 255).astype(np.uint8)


def main() -> None:
    SPELL_FRAME_DIR.mkdir(parents=True, exist_ok=True)
    SPELL_GBUF_DIR.mkdir(parents=True, exist_ok=True)

    print("1. Keying Nano Banana 3 sculpted master frame...")
    base_rgb, base_alpha, _ = nhf.prepare_keyed_nano_master(nhf.NANO_FRAME_SRC)

    # 2. Re-stamp L06 Vespera frame cleanly with fixed serial 006/006!
    print("2. Updating L06 VESPERA frame serial -> 006/006...")
    l06_meta = [m for m in nhf.ALL_6_META if m["id"] == "L06"][0]
    l06_meta["serial"] = "006/006"
    l06_tinted = nhf.tint_sculpted_frame_for_element(base_rgb, base_alpha, l06_meta["element"])
    l06_frame = nhf.stamp_4x_typography(l06_tinted, l06_meta)
    l06_path = nhf.GODOT_FRAME_DIR / "L06_frame.png"
    l06_frame.save(l06_path, "PNG", optimize=True)
    if nhf.WEB_FRAME_DIR.exists():
        l06_frame.save(nhf.WEB_FRAME_DIR / "L06_frame.png", "PNG", optimize=True)
    print(f"   Saved {l06_path}")

    # 3. Generate all 6 Luxury Spell / Slab Rune frames + G-buffers!
    print("3. Generating 6 Luxury Baroque Spell / Slab Rune Cards (C05–C10)...")
    sheet_tiles = []
    for meta in SPELLS_META:
        cid = meta["id"]
        tinted = nhf.tint_sculpted_frame_for_element(base_rgb, base_alpha, meta["element"])
        frame_img = nhf.stamp_4x_typography(tinted, meta)
        frame_out = SPELL_FRAME_DIR / f"{cid}_frame.png"
        frame_img.save(frame_out, "PNG", optimize=True)

        albedo_img, depth_u8, mask_u8 = _draw_arcane_sigil_art(meta)
        normal_u8 = _height_to_normal(depth_u8, strength=3.4)

        albedo_img.save(SPELL_GBUF_DIR / f"{cid}_albedo.png", "PNG", optimize=True)
        Image.fromarray(depth_u8, "L").save(SPELL_GBUF_DIR / f"{cid}_depth.png", "PNG", optimize=True)
        Image.fromarray(normal_u8, "RGB").save(SPELL_GBUF_DIR / f"{cid}_normal.png", "PNG", optimize=True)
        Image.fromarray(mask_u8, "L").save(SPELL_GBUF_DIR / f"{cid}_mask.png", "PNG", optimize=True)

        # Compose quick preview tile for contact sheet
        comp = albedo_img.resize((CW, CH), Image.Resampling.LANCZOS).convert("RGBA")
        comp = Image.alpha_composite(comp, frame_img)
        sheet_tiles.append(comp.resize((280, 397), Image.Resampling.LANCZOS))
        print(f"   Built {cid} ({meta['name']}): frame + 4-map G-buffer")

    # Contact sheet preview (3x2)
    sheet = Image.new("RGB", (280 * 3 + 40, 397 * 2 + 30), (10, 14, 22))
    for i, tile in enumerate(sheet_tiles):
        r, c = divmod(i, 3)
        sheet.paste(tile.convert("RGB"), (10 + c * 290, 10 + r * 407))
    cs_path = MEDIA_DIR / "spells_luxury_contact_sheet.png"
    sheet.save(cs_path, "PNG", optimize=True)
    print(f"Saved contact sheet: {cs_path}")


if __name__ == "__main__":
    main()
