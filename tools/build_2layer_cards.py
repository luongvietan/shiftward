#!/usr/bin/env python3
"""
SHIFTWARD v0.4 — True 2-Layer Holographic Card Pipeline (L01–L06):
  LAYER 1 (Bottom — 100% Frameless Character Art + 2x2 G-Buffer):
    - Pure full-bleed character/dragon illustration + dark elemental eclipse backdrop
      with ZERO frame/text/stats baked in!
    - Calibrated through official BlacksoilShi/banana-relight-card `scripts/process-gbuffer.mjs`
      into `assets/art/legends/gbuffer/L01..L06_{albedo,depth,normal,mask}.png` (Godot)
      and `builds/web/relight/L01..L06/gbuffer_2x2.webp` (Web <relight-card>).
  LAYER 2 (Top — 100% Vector-Coded 4x-Supersampled Transparent Static PNG Frame):
    - Procedurally rendered at 2928x4156 (4x) and LANCZOS-downsampled to 732x1039 RGBA PNG
      with a 100% transparent center art aperture (alpha = 0) and ZERO shader effects!
    - Saved to `assets/art/legends/frames/L01..L06_frame.png` (Godot) and
      `builds/web/frames/L01..L06_frame.png` (Web <relight-card frame-src="...">).
    - Also composites crisp static thumbnails `builds/web/holo_cards/l01..l06_holo.webp`,
      `media/holo_cards/L01..L06_*_holo_card.png`, and `media/legends_holo_cards_showcase.png`.
"""
from __future__ import annotations

import json
import math
import shutil
import subprocess
import sys
from pathlib import Path

import cv2
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(r"d:\gamstu\shiftward")
sys.path.insert(0, str(ROOT / "tools"))
import build_new5_holo_cards as b5  # noqa: E402

HOLO_DIR = ROOT / "media" / "holo_cards"
MEDIA_DIR = ROOT / "media"
GODOT_GBUF_DIR = ROOT / "assets" / "art" / "legends" / "gbuffer"
GODOT_FRAME_DIR = ROOT / "assets" / "art" / "legends" / "frames"
BACKUP_PORTRAIT_DIR = ROOT / "assets" / "art" / "legends" / "gbuffer_portrait_bak"
WORK_DIR = ROOT / "assets" / "art" / "legends" / "frameless_gbuffer_work"
WEB_RELIGHT_DIR = ROOT / "builds" / "web" / "relight"
WEB_FRAME_DIR = ROOT / "builds" / "web" / "frames"
WEB_CARDS_DIR = ROOT / "builds" / "web" / "holo_cards"
PROCESS_MJS = ROOT / "tools" / "external" / "banana-relight-card" / "scripts" / "process-gbuffer.mjs"

FONT_REG = r"C:\Windows\Fonts\pala.ttf"
FONT_BOLD = r"C:\Windows\Fonts\palab.ttf"

# Exact physical TCG card slab dimensions (aspect 732/1039 = 0.70452 matching 512x727)
CW, CH = 732, 1039
S = 4  # 4x Supersampling -> 2928 x 4156 vector precision!

ELEMENT_PAL = {
    "PYRO":    {"main": (255, 104, 42),  "hi": (255, 206, 138), "dark": (92, 24, 12),  "pill": (52, 18, 12, 242)},
    "VOLT":    {"main": (28, 224, 255),  "hi": (176, 248, 255), "dark": (14, 58, 92),  "pill": (12, 38, 56, 242)},
    "CORRODE": {"main": (110, 228, 128), "hi": (200, 255, 208), "dark": (18, 72, 38),  "pill": (14, 46, 26, 242)},
    "CRYO":    {"main": (106, 194, 255), "hi": (204, 238, 255), "dark": (18, 52, 96),  "pill": (14, 36, 64, 242)},
    "KINETIC": {"main": (244, 196, 56),  "hi": (255, 240, 168), "dark": (94, 64, 14),  "pill": (52, 38, 12, 242)},
    "AETHER":  {"main": (172, 92, 244),  "hi": (232, 194, 255), "dark": (56, 20, 96),  "pill": (38, 16, 62, 242)},
}

ALL_6_META = [
    {
        "id": "L01", "filename": "L01_kazura_holo_card.png", "cost": "1",
        "name": "KAZURA", "subtitle": "CRIMSON WYRMBLADE", "rarity": "SR",
        "element": "PYRO", "slot": "PATH", "stats": [("ATK", "195"), ("DEF", "300"), ("BLK", "2")],
        "shift": "SHIFT: ROW", "serial": "001/006",
    },
    {
        "id": "L02", "filename": "L02_morrigan_holo_card.png", "cost": "2",
        "name": "MORRIGAN", "subtitle": "ABYSSAL SOVEREIGN", "rarity": "SSR",
        "element": "VOLT", "slot": "HIGH", "stats": [("ATK", "285"), ("DEF", "190")],
        "shift": "SHIFT: ROW", "serial": "002/006",
    },
    {
        "id": "L03", "filename": "L03_qingling_holo_card.png", "cost": "1",
        "name": "QINGLING", "subtitle": "JADEFANG GUNNER", "rarity": "SR",
        "element": "CORRODE", "slot": "HIGH", "stats": [("ATK", "175"), ("DEF", "120")],
        "shift": "SHIFT: ROW", "serial": "003/006",
    },
    {
        "id": "L04", "filename": "L04_lingxia_holo_card.png", "cost": "2",
        "name": "LINGXIA", "subtitle": "AZURE WYRMSAGE", "rarity": "SSR",
        "element": "CRYO", "slot": "HIGH", "stats": [("ATK", "245"), ("DEF", "210")],
        "shift": "SHIFT: 2X2", "serial": "004/006",
    },
    {
        "id": "L05", "filename": "L05_rosalyn_holo_card.png", "cost": "1",
        "name": "ROSALYN", "subtitle": "MIRROR KEYMASTER", "rarity": "SR",
        "element": "KINETIC", "slot": "PATH", "stats": [("ATK", "165"), ("DEF", "320"), ("BLK", "2")],
        "shift": "SHIFT: 2X2", "serial": "005/006",
    },
    {
        "id": "L06", "filename": "L06_vespera_holo_card.png", "cost": "2",
        "name": "VESPERA", "subtitle": "OBSIDIAN ECLIPSE", "rarity": "SSR",
        "element": "AETHER", "slot": "HIGH", "stats": [("ATK", "340"), ("DEF", "290")],
        "shift": "SHIFT: ANY", "serial": "006/012",
    },
]


def _p(x: float, y: float) -> tuple[float, float]:
    return (x * S, y * S)


def _pts(poly: list[tuple[float, float]]) -> list[tuple[float, float]]:
    return [(x * S, y * S) for x, y in poly]


def make_metallic_grad_rgba(w: int, h: int, stops: list[tuple[float, tuple[int, int, int]]], horizontal: bool = False) -> Image.Image:
    """Build smooth metallic RGB image (for clipping crisp gold filigree & typography!)."""
    t = np.linspace(0.0, 1.0, w if horizontal else h, dtype=np.float32)
    rgb = np.zeros((len(t), 3), dtype=np.float32)
    for i in range(len(stops) - 1):
        p0, c0 = stops[i]
        p1, c1 = stops[i + 1]
        m = (t >= p0) & (t <= p1)
        if m.any():
            u = (t[m] - p0) / max(1e-6, p1 - p0)
            rgb[m] = np.array(c0)[None, :] * (1.0 - u[:, None]) + np.array(c1)[None, :] * u[:, None]
    if horizontal:
        arr = np.broadcast_to(rgb[None, :, :], (h, w, 3)).astype(np.uint8)
    else:
        arr = np.broadcast_to(rgb[:, None, :], (h, w, 3)).astype(np.uint8)
    return Image.fromarray(arr, "RGB")


def draw_gold_text(
    canvas: Image.Image,
    pos: tuple[float, float],
    text: str,
    font: ImageFont.FreeTypeFont,
    stops: list[tuple[float, tuple[int, int, int]]],
    horizontal: bool = False,
    shadow_offset: tuple[float, float] = (2.0, 3.0),
) -> None:
    """Render razor-sharp 4x supersampled metallic gradient serif text with crisp drop shadow."""
    bx0, by0, bx1, by1 = font.getbbox(text)
    tw, th = max(1, bx1 - bx0), max(1, by1 - by0)
    pad = int(8 * S)
    x0 = int(round(pos[0] * S))
    y0 = int(round(pos[1] * S))

    # Mask of glyphs
    mask = Image.new("L", (tw + pad * 2, th + pad * 2), 0)
    md = ImageDraw.Draw(mask)
    md.text((pad - bx0, pad - by0), text, fill=255, font=font)

    # Crisp dark drop shadow
    sh = mask.filter(ImageFilter.GaussianBlur(radius=1.6 * S))
    sh_rgba = Image.new("RGBA", sh.size, (4, 6, 12, 235))
    sh_rgba.putalpha(sh)
    canvas.alpha_composite(
        sh_rgba,
        (x0 - pad + int(shadow_offset[0] * S), y0 - pad + int(shadow_offset[1] * S)),
    )

    # Metallic gradient fill clipped to glyphs
    grad = make_metallic_grad_rgba(mask.width, mask.height, stops, horizontal=horizontal).convert("RGBA")
    grad.putalpha(mask)
    canvas.alpha_composite(grad, (x0 - pad, y0 - pad))


def draw_faceted_hex_gem(
    canvas: Image.Image,
    cx: float, cy: float, r: float,
    pal: dict,
    cost_str: str,
    font_cost: ImageFont.FreeTypeFont,
) -> None:
    """Draw a razor-sharp faceted 3D hexagonal elemental Cost Gem at 4x supersampling."""
    d = ImageDraw.Draw(canvas)

    def hex_pts(rad: float) -> list[tuple[float, float]]:
        pts = []
        for k in range(6):
            ang = math.radians(-90 + k * 60)
            pts.append(((cx + rad * math.cos(ang)) * S, (cy + rad * math.sin(ang)) * S))
        return pts

    # Drop shadow behind gem
    sh_layer = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    ImageDraw.Draw(sh_layer).polygon(hex_pts(r + 4.5), fill=(4, 5, 10, 210))
    sh_layer = sh_layer.filter(ImageFilter.GaussianBlur(radius=3.5 * S))
    canvas.alpha_composite(sh_layer)

    # Triple metallic bezel (dark bronze -> bright gold -> champagne highlight)
    d.polygon(hex_pts(r + 3.0), fill=(42, 32, 18, 255))
    d.polygon(hex_pts(r + 1.0), fill=(212, 174, 96, 255))
    d.polygon(hex_pts(r - 3.5), fill=(116, 86, 40, 255))
    d.polygon(hex_pts(r - 5.5), fill=(246, 224, 162, 255))

    # 6 crystal facet triangles converging to center!
    main_c = np.array(pal["main"], dtype=np.float32)
    hi_c = np.array(pal["hi"], dtype=np.float32)
    dk_c = np.array(pal["dark"], dtype=np.float32)
    outer_c = hex_pts(r - 8.5)
    inner_c = hex_pts(r * 0.56)
    center = (cx * S, cy * S)

    facet_shades = [
        tuple(np.clip(hi_c * 0.96, 0, 255).astype(int)),
        tuple(np.clip(main_c * 1.05, 0, 255).astype(int)),
        tuple(np.clip(dk_c * 1.25 + main_c * 0.35, 0, 255).astype(int)),
        tuple(np.clip(dk_c * 0.95, 0, 255).astype(int)),
        tuple(np.clip(main_c * 0.78, 0, 255).astype(int)),
        tuple(np.clip(hi_c * 0.80 + main_c * 0.25, 0, 255).astype(int)),
    ]
    for k in range(6):
        k2 = (k + 1) % 6
        d.polygon([outer_c[k], outer_c[k2], inner_c[k2], inner_c[k]], fill=facet_shades[k] + (255,))
        # Crisp bright facet divider
        d.line([outer_c[k], inner_c[k]], fill=(255, 248, 228, 150), width=int(1.2 * S))

    # Central glowing crystal table
    mid_col = tuple(np.clip(main_c * 0.88 + hi_c * 0.18, 0, 255).astype(int))
    d.polygon(inner_c, fill=mid_col + (255,), outline=tuple(hi_c.astype(int)) + (210,), width=int(1.3 * S))
    # Subtle top-left specular gleam inside gem
    d.polygon([inner_c[5], inner_c[0], inner_c[1], center], fill=(255, 255, 255, 42))

    # Crisp centered Cost numeral
    bx0, by0, bx1, by1 = font_cost.getbbox(cost_str)
    tw = (bx1 - bx0) / S
    th = (by1 - by0) / S
    draw_gold_text(
        canvas,
        (cx - tw * 0.52, cy - th * 0.54),
        cost_str,
        font_cost,
        [(0.0, (255, 253, 242)), (0.48, (250, 232, 178)), (1.0, (206, 158, 72))],
        shadow_offset=(1.5, 2.5),
    )


def build_vector_static_frame(meta: dict) -> Image.Image:
    """
    Build a 100% vector-coded, 4x supersampled transparent RGBA static TCG card frame (732x1039).
    ZERO AI smudge, ZERO blur, 100% transparent center window (alpha=0) for the 3D Holo art behind it!
    """
    W4, H4 = CW * S, CH * S
    canvas = Image.new("RGBA", (W4, H4), (0, 0, 0, 0))
    d = ImageDraw.Draw(canvas)
    pal = ELEMENT_PAL[meta["element"]]
    el_main = pal["main"]
    el_hi = pal["hi"]
    el_dk = pal["dark"]

    # 1. OUTER OBSIDIAN FRAME SHELL WITH 100% TRANSPARENT INNER WINDOW!
    # Outer slab rounded rect = (0,0)-(732,1039), corner r=26
    # Inner art aperture = (46, 58) - (686, 994)  [in 732x1039 slab coords!]
    shell = Image.new("RGBA", (W4, H4), (0, 0, 0, 0))
    sd = ImageDraw.Draw(shell)
    sd.rounded_rectangle([0, 0, W4 - 1, H4 - 1], radius=26 * S, fill=(14, 17, 25, 255))
    # Subtle outer metallic frame sheen gradient
    frame_grad = make_metallic_grad_rgba(
        W4, H4,
        [(0.0, (24, 28, 40)), (0.25, (14, 17, 26)), (0.75, (13, 16, 24)), (1.0, (22, 25, 36))],
        horizontal=False,
    ).convert("RGBA")
    outer_alpha = shell.split()[3]
    frame_grad.putalpha(outer_alpha)

    # Punch out 100% transparent center art window (x: 45..687, y: 58..994)
    ax0, ay0, ax1, ay1 = 45, 58, 687, 994
    win_cut = Image.new("L", (W4, H4), 255)
    ImageDraw.Draw(win_cut).rounded_rectangle(
        [ax0 * S, ay0 * S, ax1 * S, ay1 * S], radius=10 * S, fill=0
    )
    # Apply cut to shell alpha
    a_np = np.minimum(np.array(outer_alpha), np.array(win_cut))
    frame_grad.putalpha(Image.fromarray(a_np, "L"))
    canvas.alpha_composite(frame_grad)

    # 2. SUBTLE INNER SHADOWBOX DROP-SHADOW INSIDE THE TRANSPARENT WINDOW (gives real physical depth!)
    sh_win = Image.new("RGBA", (W4, H4), (0, 0, 0, 0))
    ImageDraw.Draw(sh_win).rounded_rectangle(
        [ax0 * S, ay0 * S, ax1 * S, ay1 * S], radius=10 * S, outline=(3, 5, 10, 175), width=int(6 * S)
    )
    sh_win = sh_win.filter(ImageFilter.GaussianBlur(radius=4.5 * S))
    # Clip shadow strictly INSIDE the transparent window
    in_mask = Image.new("L", (W4, H4), 0)
    ImageDraw.Draw(in_mask).rounded_rectangle([ax0 * S, ay0 * S, ax1 * S, ay1 * S], radius=10 * S, fill=255)
    sh_a = np.minimum(np.array(sh_win.split()[3]), np.array(in_mask))
    sh_win.putalpha(Image.fromarray(sh_a, "L"))
    canvas.alpha_composite(sh_win)

    # 3. DOUBLE-BEVEL ANTIQUE GOLD OUTER & INNER FILIGREE BORDERS
    GOLD_BRIGHT = (242, 218, 152, 255)
    GOLD_MID = (196, 158, 84, 255)
    GOLD_DARK = (96, 74, 38, 255)

    # Outer precision double metallic edge
    d.rounded_rectangle([2 * S, 2 * S, W4 - 3 * S, H4 - 3 * S], radius=25 * S, outline=(88, 72, 46, 255), width=int(2.5 * S))
    d.rounded_rectangle([6 * S, 6 * S, W4 - 7 * S, H4 - 7 * S], radius=22 * S, outline=GOLD_MID, width=int(2.2 * S))
    d.rounded_rectangle([18 * S, 18 * S, W4 - 19 * S, H4 - 19 * S], radius=16 * S, outline=GOLD_DARK, width=int(1.8 * S))
    d.rounded_rectangle([21 * S, 21 * S, W4 - 22 * S, H4 - 22 * S], radius=14 * S, outline=GOLD_BRIGHT, width=int(1.8 * S))
    # Crisp inner aperture gold frame bezel
    d.rounded_rectangle([ax0 * S, ay0 * S, ax1 * S, ay1 * S], radius=10 * S, outline=GOLD_DARK, width=int(3.2 * S))
    d.rounded_rectangle([(ax0 - 2) * S, (ay0 - 2) * S, (ax1 + 2) * S, (ay1 + 2) * S], radius=11 * S, outline=GOLD_MID, width=int(1.8 * S))

    # 4. ELEMENTAL GLOWING INLAY CHANNELS (Top, Left & Right rails — crisp, zero bleed!)
    def draw_inlay_bar(x0: float, y0: float, x1: float, y1: float) -> None:
        d.rounded_rectangle([x0 * S, y0 * S, x1 * S, y1 * S], radius=3 * S, fill=el_dk + (255,), outline=GOLD_MID, width=int(1.2 * S))
        d.rounded_rectangle([(x0 + 2) * S, (y0 + 2) * S, (x1 - 2) * S, (y1 - 2) * S], radius=2 * S, fill=el_main + (240,))
        cx_m = (x0 + x1) * 0.5
        cy_m = (y0 + y1) * 0.5
        if (x1 - x0) > (y1 - y0):
            d.line([(x0 + 8) * S, cy_m * S, (x1 - 8) * S, cy_m * S], fill=el_hi + (230,), width=int(1.5 * S))
        else:
            d.line([cx_m * S, (y0 + 8) * S, cx_m * S, (y1 - 8) * S], fill=el_hi + (230,), width=int(1.5 * S))

    # Top twin elemental channels flanking center diamond
    draw_inlay_bar(156, 26, 336, 36)
    draw_inlay_bar(396, 26, 576, 36)
    # Left & Right side vertical elemental energy channels (split by mid-rail diamond!)
    draw_inlay_bar(26, 178, 36, 476)
    draw_inlay_bar(26, 542, 36, 868)
    draw_inlay_bar(696, 178, 706, 476)
    draw_inlay_bar(696, 542, 706, 868)

    # 5. CORNER FILIGREE BRACKETS + TOP CREST + MID-RAIL ELEMENTAL DIAMONDS
    def draw_diamond_gem(cx: float, cy: float, rx: float, ry: float) -> None:
        outer = _pts([(cx, cy - ry - 4), (cx + rx + 4, cy), (cx, cy + ry + 4), (cx - rx - 4, cy)])
        mid = _pts([(cx, cy - ry), (cx + rx, cy), (cx, cy + ry), (cx - rx, cy)])
        inner = _pts([(cx, cy - ry * 0.55), (cx + rx * 0.55, cy), (cx, cy + ry * 0.55), (cx - rx * 0.55, cy)])
        d.polygon(outer, fill=(24, 22, 28, 255), outline=GOLD_BRIGHT, width=int(1.8 * S))
        d.polygon(mid, fill=el_main + (255,), outline=GOLD_DARK, width=int(1.0 * S))
        d.polygon(inner, fill=el_hi + (245,))

    draw_diamond_gem(CW * 0.5, 31, 13, 17)
    draw_diamond_gem(31, 509, 10, 14)
    draw_diamond_gem(CW - 31, 509, 10, 14)

    # Sleek gold gothic corner filigree ornaments (all 4 corners)
    for sx_f, sy_f in ((1, 1), (-1, 1), (1, -1), (-1, -1)):
        ox = 18 if sx_f == 1 else CW - 18
        oy = 18 if sy_f == 1 else CH - 18
        c_poly = _pts([
            (ox, oy + 44 * sy_f),
            (ox + 16 * sx_f, oy + 26 * sy_f),
            (ox + 26 * sx_f, oy + 16 * sy_f),
            (ox + 44 * sx_f, oy),
            (ox + 58 * sx_f, oy + 6 * sy_f),
            (ox + 34 * sx_f, oy + 28 * sy_f),
            (ox + 28 * sx_f, oy + 34 * sy_f),
            (ox + 6 * sx_f, oy + 58 * sy_f),
        ])
        d.polygon(c_poly, fill=(28, 26, 32, 255), outline=GOLD_MID, width=int(1.5 * S))
        # Inner gold accent dot
        d.ellipse(
            [(ox + 18 * sx_f - 4) * S, (oy + 18 * sy_f - 4) * S, (ox + 18 * sx_f + 4) * S, (oy + 18 * sy_f + 4) * S],
            fill=GOLD_BRIGHT,
        )

    # 6. HEADER OBSIDIAN PLATE (x: 138..684, y: 60..146 in slab coords)
    hdr_outer = _pts([(136, 58), (660, 58), (686, 103), (660, 148), (136, 148)])
    hdr_inner = _pts([(142, 64), (656, 64), (679, 103), (656, 142), (142, 142)])
    d.polygon(hdr_outer, fill=(10, 13, 21, 246), outline=GOLD_BRIGHT, width=int(2.4 * S))
    d.polygon(hdr_inner, fill=(14, 18, 29, 240), outline=GOLD_DARK, width=int(1.4 * S))
    # Subtle top metallic glass reflection hairline inside header
    d.line([(154 * S, 68 * S), (650 * S, 68 * S)], fill=(255, 244, 214, 58), width=int(1.4 * S))

    # 7. ELEMENT • SLOT CHAMFERED PILL (x: 132..374, y: 151..187 in slab coords)
    pill_outer = _pts([(144, 151), (366, 151), (380, 169), (366, 187), (144, 187), (130, 169)])
    d.polygon(pill_outer, fill=pal["pill"], outline=GOLD_MID, width=int(2.0 * S))
    pill_in = _pts([(147, 154), (363, 154), (374, 169), (363, 184), (147, 184), (136, 169)])
    d.polygon(pill_in, fill=pal["pill"], outline=el_main + (135,), width=int(1.1 * S))

    # 8. FACETED HEXAGONAL COST GEM (centered at 98, 104 — overlaps header left edge cleanly!)
    f_cost = ImageFont.truetype(FONT_BOLD, int(52 * S))
    draw_faceted_hex_gem(canvas, 98.0, 104.0, 52.0, pal, meta["cost"], f_cost)

    # 9. HEADER TYPOGRAPHY (NAME, SUBTITLE, SR/SSR BADGE, ELEMENT • SLOT PILL)
    f_name = ImageFont.truetype(FONT_REG, int(41 * S))
    f_sub = ImageFont.truetype(FONT_REG, int(19 * S))
    f_rar = ImageFont.truetype(FONT_BOLD, int(42 * S))
    f_pill = ImageFont.truetype(FONT_REG, int(19 * S))

    gold_stops = [(0.0, (255, 249, 224)), (0.46, (238, 206, 134)), (1.0, (176, 132, 66))]
    silver_stops = [(0.0, (242, 246, 255)), (0.55, (206, 214, 228)), (1.0, (148, 158, 176))]
    ssr_stops = [(0.0, (255, 246, 214)), (0.34, (168, 236, 255)), (0.68, (226, 164, 255)), (1.0, (255, 224, 146))]

    draw_gold_text(canvas, (166, 72), meta["name"], f_name, gold_stops)
    draw_gold_text(canvas, (168, 117), meta["subtitle"], f_sub, silver_stops, shadow_offset=(1.0, 1.5))

    rar = meta["rarity"]
    rx = 582 if rar == "SSR" else 606
    draw_gold_text(canvas, (rx, 77), rar, f_rar, ssr_stops if rar == "SSR" else gold_stops, horizontal=(rar == "SSR"))

    pill_txt = f"{meta['element']}  •  {meta['slot']}"
    pbx0, pby0, pbx1, pby1 = f_pill.getbbox(pill_txt)
    ptw, pth = (pbx1 - pbx0) / S, (pby1 - pby0) / S
    draw_gold_text(canvas, (255 - ptw * 0.5, 169 - pth * 0.54), pill_txt, f_pill, [(0.0, (255, 246, 222)), (1.0, (234, 212, 164))], shadow_offset=(1.0, 1.2))

    # 10. BOTTOM OCTAGONAL STAT PLATE (x: 44..688, y: 888..994 in slab coords)
    bot_outer = _pts([(74, 888), (658, 888), (688, 940), (654, 994), (78, 994), (44, 940)])
    bot_inner = _pts([(79, 894), (653, 894), (680, 940), (649, 988), (83, 988), (52, 940)])
    d.polygon(bot_outer, fill=(10, 13, 21, 248), outline=GOLD_BRIGHT, width=int(2.4 * S))
    d.polygon(bot_inner, fill=(13, 17, 27, 242), outline=GOLD_DARK, width=int(1.4 * S))
    # Subtle inner divider line separating Stats row from Shift / Serial row
    d.line([(82 * S, 954 * S), (650 * S, 954 * S)], fill=(196, 158, 84, 120), width=int(1.3 * S))

    # Bottom Stats Typography (`ATK 195 | DEF 300 | BLK 2` or `ATK 285 | DEF 190`)
    has_blk = len(meta["stats"]) >= 3
    f_slbl = ImageFont.truetype(FONT_REG, int((31 if has_blk else 36) * S))
    f_sval = ImageFont.truetype(FONT_BOLD, int((35 if has_blk else 40) * S))
    f_ssep = ImageFont.truetype(FONT_REG, int((28 if has_blk else 32) * S))

    pieces = []
    for i, (k, v) in enumerate(meta["stats"]):
        if i > 0:
            pieces.append(("  |  ", f_ssep, [(0.0, (176, 144, 88)), (1.0, (124, 98, 56))]))
        pieces.append((k + " ", f_slbl, silver_stops))
        pieces.append((v, f_sval, gold_stops))
    tot_w = sum((f.getbbox(t)[2] - f.getbbox(t)[0]) / S for t, f, _ in pieces)
    cx_t = CW * 0.5 - tot_w * 0.5
    base_y = 908 if has_blk else 904
    for t, f, stp in pieces:
        bw = (f.getbbox(t)[2] - f.getbbox(t)[0]) / S
        y_off = 3.0 if f is f_slbl else (4.0 if f is f_ssep else 0.0)
        draw_gold_text(canvas, (cx_t, base_y + y_off), t, f, stp, shadow_offset=(1.2, 2.0))
        cx_t += bw

    # Shift Vector & Serial Number
    f_meta = ImageFont.truetype(FONT_REG, int(19 * S))
    draw_gold_text(canvas, (94, 963), meta["shift"], f_meta, silver_stops, shadow_offset=(1.0, 1.2))
    sbx0, _, sbx1, _ = f_meta.getbbox(meta["serial"])
    sw = (sbx1 - sbx0) / S
    draw_gold_text(canvas, (638 - sw, 963), meta["serial"], f_meta, silver_stops, shadow_offset=(1.0, 1.2))

    # 11. BOTTOM CENTER "SHIFTWARD" BRASS NAMEPLATE
    np_poly = _pts([(272, 996), (460, 996), (474, 1012), (456, 1026), (276, 1026), (258, 1012)])
    d.polygon(np_poly, fill=(14, 17, 25, 255), outline=GOLD_MID, width=int(1.8 * S))
    f_brand = ImageFont.truetype(FONT_REG, int(17 * S))
    brx0, bry0, brx1, bry1 = f_brand.getbbox("SHIFTWARD")
    brw, brh = (brx1 - brx0) / S, (bry1 - bry0) / S
    draw_gold_text(canvas, (CW * 0.5 - brw * 0.5, 1011 - brh * 0.52), "SHIFTWARD", f_brand, gold_stops, shadow_offset=(0.8, 1.2))

    # 12. LANCZOS 4x -> 1x Downsample = RAZOR-SHARP VECTOR STATIC FRAME (732 x 1039 RGBA)!
    return canvas.resize((CW, CH), Image.Resampling.LANCZOS)


def build_frameless_gbuffer_L01_L05(cfg: dict) -> Image.Image:
    """Build pure frameless full-bleed character+backdrop art (732x1039) & 2x2 calibrated G-Buffer."""
    lid = cfg["id"]
    bg_full = b5.paint_dark_elemental_backdrop(cfg["element"], cfg["seed"]).astype(np.float32)  # 832x1248
    art_rgb, art_a = b5.key_white_background(cfg)
    ih, iw = art_rgb.shape[:2]

    # Slightly trim fit_w so character fits heroically inside the clean art window (x: 45..687, y: 150..888)
    scale = (cfg["fit_w"] * 0.90) / float(iw)
    nw = max(1, int(round(iw * scale)))
    nh = max(1, int(round(ih * scale)))
    art_rgb_r = np.array(Image.fromarray(art_rgb, "RGB").resize((nw, nh), Image.Resampling.LANCZOS), dtype=np.float32)
    art_a_r = np.array(
        Image.fromarray(np.clip(art_a * 255.0, 0, 255).astype(np.uint8), "L").resize((nw, nh), Image.Resampling.LANCZOS),
        dtype=np.float32,
    ) / 255.0

    placed_rgb = np.zeros((b5.H, b5.W, 3), dtype=np.float32)
    placed_a = np.zeros((b5.H, b5.W), dtype=np.float32)
    ox = int(round(cfg["cx"] - nw * 0.5))
    oy = int(round((cfg["cy"] + 8) - nh * 0.5))
    sx0, sy0 = max(0, -ox), max(0, -oy)
    dx0, dy0 = max(0, ox), max(0, oy)
    cw_c = min(nw - sx0, b5.W - dx0)
    ch_c = min(nh - sy0, b5.H - dy0)
    placed_rgb[dy0:dy0 + ch_c, dx0:dx0 + cw_c] = art_rgb_r[sy0:sy0 + ch_c, sx0:sx0 + cw_c]
    placed_a[dy0:dy0 + ch_c, dx0:dx0 + cw_c] = art_a_r[sy0:sy0 + ch_c, sx0:sx0 + cw_c]

    # Elemental rim glow behind character
    el_rgb = np.array(b5.ELEMENT_INFO[cfg["element"]]["rgb"], dtype=np.float32)
    aura_glow = cv2.GaussianBlur(placed_a, (0, 0), 18.0) * (1.0 - placed_a * 0.72)
    bg_lit = np.clip(bg_full + aura_glow[..., None] * el_rgb[None, None, :] * 0.38, 0, 255)
    comp = bg_lit * (1.0 - placed_a[..., None]) + placed_rgb * placed_a[..., None]

    # Volumetric depth & OpenGL 3D normal strictly on character + dragon!
    fg_bin = (placed_a > 0.35).astype(np.uint8)
    dt = cv2.distanceTransform(fg_bin, cv2.DIST_L2, 5)
    dt_norm = np.clip(dt / max(18.0, float(np.percentile(dt[dt > 0], 92) if np.any(dt > 0) else 40.0)), 0.0, 1.0)
    yy_f, xx_f = np.mgrid[0:b5.H, 0:b5.W].astype(np.float32)
    center_prox = np.exp(-(((xx_f - b5.W * 0.5) / 260.0) ** 2 + ((yy_f - b5.H * 0.48) / 360.0) ** 2))
    art_luma = (0.299 * comp[..., 0] + 0.587 * comp[..., 1] + 0.114 * comp[..., 2]) / 255.0
    vol_h = np.clip(cv2.GaussianBlur(np.sqrt(dt_norm) * 0.62 + center_prox * 0.28 + art_luma * 0.10, (0, 0), 4.5), 0.0, 1.0)

    n_broad = b5.height_to_normal_opengl(vol_h * placed_a, strength=6.5).astype(np.float32)
    luma_fine = cv2.GaussianBlur(art_luma, (0, 0), 0.9)
    n_fine = b5.height_to_normal_opengl(luma_fine, strength=3.2).astype(np.float32)
    char_norm = np.clip(n_broad * 0.62 + n_fine * 0.38, 0, 255)

    # Crop exact 732x1039 slab region (100% FRAMELESS!)
    slab_rgb = np.clip(comp[b5.CROP_Y0:b5.CROP_Y1, b5.CROP_X0:b5.CROP_X1], 0, 255).astype(np.uint8)
    slab_im = Image.fromarray(slab_rgb, "RGB")

    c_mask = placed_a[b5.CROP_Y0:b5.CROP_Y1, b5.CROP_X0:b5.CROP_X1]
    c_vol = vol_h[b5.CROP_Y0:b5.CROP_Y1, b5.CROP_X0:b5.CROP_X1]
    c_norm = char_norm[b5.CROP_Y0:b5.CROP_Y1, b5.CROP_X0:b5.CROP_X1]

    slab_luma = (0.299 * slab_rgb[..., 0] + 0.587 * slab_rgb[..., 1] + 0.114 * slab_rgb[..., 2]).astype(np.float32) / 255.0
    slab_luma_s = cv2.GaussianBlur(slab_luma, (0, 0), 1.2)

    # Pure 2-plane physical depth: Recessed eclipse sky (0.06..0.24) -> Volumetric hero/dragon (0.36..0.94)!
    depth_01 = (1.0 - c_mask) * (0.06 + 0.18 * slab_luma_s) + c_mask * (0.38 + 0.56 * c_vol)
    depth_u8 = np.clip(depth_01 * 255.0, 0, 255).astype(np.uint8)
    norm_u8 = np.clip(c_norm, 0, 255).astype(np.uint8)
    mask_u8 = np.clip(c_mask * 255.0, 0, 255).astype(np.uint8)

    run_process_gbuffer(lid, slab_im, depth_u8, norm_u8, mask_u8)
    return slab_im


def build_frameless_gbuffer_L06() -> Image.Image:
    """Use SSR VESPERA's genuine Nano Banana 3 frameless portrait + real G-Buffer from gbuffer_portrait_bak!"""
    lid = "L06"
    alb_src = Image.open(BACKUP_PORTRAIT_DIR / "L06_albedo.png").convert("RGB")
    dep_src = Image.open(BACKUP_PORTRAIT_DIR / "L06_depth.png").convert("L")
    nrm_src = Image.open(BACKUP_PORTRAIT_DIR / "L06_normal.png").convert("RGB")
    msk_src = Image.open(BACKUP_PORTRAIT_DIR / "L06_mask.png").convert("L")

    # Fit 512x768 -> 732x1039 cleanly preserving her face, crimson hair, black eclipse & scythe!
    def fit_cover(im: Image.Image, tw: int, th: int) -> Image.Image:
        sw, sh = im.size
        sc = max(tw / float(sw), th / float(sh))
        nw, nh = int(round(sw * sc)), int(round(sh * sc))
        r = im.resize((nw, nh), Image.Resampling.LANCZOS)
        ox = (nw - tw) // 2
        oy = max(0, int((nh - th) * 0.28))  # Bias slightly upward so eclipse & head sit comfortably below header!
        return r.crop((ox, oy, ox + tw, oy + th))

    slab_im = fit_cover(alb_src, CW, CH)
    dep_u8 = np.array(fit_cover(dep_src, CW, CH), dtype=np.uint8)
    nrm_u8 = np.array(fit_cover(nrm_src, CW, CH), dtype=np.uint8)
    msk_u8 = np.array(fit_cover(msk_src, CW, CH), dtype=np.uint8)

    run_process_gbuffer(lid, slab_im, dep_u8, nrm_u8, msk_u8)
    return slab_im


def run_process_gbuffer(lid: str, slab_im: Image.Image, depth_u8: np.ndarray, norm_u8: np.ndarray, mask_u8: np.ndarray) -> None:
    raw_dir = WORK_DIR / lid
    raw_dir.mkdir(parents=True, exist_ok=True)
    hi_path = raw_dir / "hi_res_art.png"
    slab_im.save(hi_path)

    sheet = Image.new("RGB", (CW * 2, CH * 2))
    sheet.paste(slab_im, (0, 0))
    sheet.paste(Image.fromarray(depth_u8, "L").convert("RGB"), (CW, 0))
    sheet.paste(Image.fromarray(norm_u8, "RGB"), (0, CH))
    sheet.paste(Image.fromarray(mask_u8, "L").convert("RGB"), (CW, CH))
    raw_sheet = raw_dir / "raw_2x2.png"
    sheet.save(raw_sheet)

    out_dir = WEB_RELIGHT_DIR / lid
    out_dir.mkdir(parents=True, exist_ok=True)
    res = subprocess.run([
        "node", str(PROCESS_MJS), str(raw_sheet), str(out_dir),
        "--hi-res-albedo", str(hi_path),
        "--size", "512", "--dilate", "2", "--smooth", "4", "--bevel", "4",
        "--mask-boost", "0.10", "--detail", "0.14", "--depth-gamma", "1.06",
        "--webp", "--webp-quality", "93",
    ], capture_output=True, text=True)
    if res.returncode != 0:
        print(f"[ERROR] {lid} process-gbuffer.mjs failed:\n{res.stderr}\n{res.stdout}")
        raise SystemExit(1)

    shutil.copy2(out_dir / "albedo.png", GODOT_GBUF_DIR / f"{lid}_albedo.png")
    shutil.copy2(out_dir / "depth_smooth.png", GODOT_GBUF_DIR / f"{lid}_depth.png")
    shutil.copy2(out_dir / "normal.png", GODOT_GBUF_DIR / f"{lid}_normal.png")
    shutil.copy2(out_dir / "mask.png", GODOT_GBUF_DIR / f"{lid}_mask.png")
    shutil.copy2(out_dir / "_verify_alignment.png", raw_dir / "_verify_alignment.png")
    meta = json.loads((out_dir / "gbuffer_meta.json").read_text(encoding="utf-8"))
    for cp_name in ("albedo.png", "depth_raw.png", "depth_smooth.png", "normal.png", "mask.png", "gbuffer_2x2.png", "_verify_alignment.png"):
        cp = out_dir / cp_name
        if cp.exists():
            cp.unlink()
    nc = meta.get("normalCalibration", {})
    print(f"[OK] {lid} frameless G-buffer: corrX={nc.get('corrX')} corrY={nc.get('corrY')} flipY={nc.get('flippedY')}")


def main() -> None:
    GODOT_FRAME_DIR.mkdir(parents=True, exist_ok=True)
    WEB_FRAME_DIR.mkdir(parents=True, exist_ok=True)
    WEB_CARDS_DIR.mkdir(parents=True, exist_ok=True)
    WORK_DIR.mkdir(parents=True, exist_ok=True)
    (WORK_DIR / ".gdignore").write_text("", encoding="utf-8")

    cfg_map = {c["id"]: c for c in b5.NEW_LEGENDS}
    showcase_cards = []

    for meta in ALL_6_META:
        lid = meta["id"]
        # 1. Build Layer 1: Pure Frameless Character Art + 2x2 G-Buffer
        if lid == "L06":
            art_im = build_frameless_gbuffer_L06()
        else:
            art_im = build_frameless_gbuffer_L01_L05(cfg_map[lid])

        # 2. Build Layer 2: 4x Supersampled Vector Static Transparent Frame PNG (732x1039 RGBA)
        frame_im = build_vector_static_frame(meta)
        frame_im.save(GODOT_FRAME_DIR / f"{lid}_frame.png")
        frame_im.save(WEB_FRAME_DIR / f"{lid}_frame.png")

        # 3. Composite clean static preview card (Layer 1 + Layer 2) for thumbnails & showcase poster!
        comp = art_im.convert("RGBA")
        comp.alpha_composite(frame_im)
        comp_rgb = comp.convert("RGB")
        comp_rgb.save(WEB_CARDS_DIR / f"{lid.lower()}_holo.webp", "WEBP", quality=94, method=5)
        # Also save full 832x1248 studio preview onto dark matte
        studio = Image.new("RGB", (832, 1248), (6, 8, 14))
        studio.paste(comp_rgb, (50, 104))
        studio.save(HOLO_DIR / meta["filename"])
        showcase_cards.append(comp_rgb)
        print(f"[OK] {lid} {meta['name']}: vector frame saved ({frame_im.size}) + composited preview")

    # Build crisp 3x2 Showcase Poster (6 Legends)
    cw_p, ch_p, pad = 366, 520, 24
    pw = 3 * cw_p + 4 * pad
    ph = 2 * ch_p + 3 * pad + 62
    poster = Image.new("RGB", (pw, ph), (8, 10, 16))
    pd = ImageDraw.Draw(poster)
    f_hdr = ImageFont.truetype(FONT_BOLD, 22)
    hdr = "SHIFTWARD v0.4 — 2-LAYER HOLO CARDS (FRAMELESS 3D ART + 4x VECTOR STATIC FRAME)"
    tw = pd.textlength(hdr, font=f_hdr)
    pd.text(((pw - tw) * 0.5, 18), hdr, fill=(242, 218, 152), font=f_hdr)
    for idx, cim in enumerate(showcase_cards):
        c, r = idx % 3, idx // 3
        poster.paste(cim.resize((cw_p, ch_p), Image.Resampling.LANCZOS), (pad + c * (cw_p + pad), 62 + pad + r * (ch_p + pad)))
    poster.save(MEDIA_DIR / "legends_holo_cards_showcase.png")
    print(f"[SAVED] {MEDIA_DIR / 'legends_holo_cards_showcase.png'}")


if __name__ == "__main__":
    main()
