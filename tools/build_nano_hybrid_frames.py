#!/usr/bin/env python3
"""
SHIFTWARD v0.4 — Hybrid Nano Banana 3 Sculpted Frame + 4x Code-Gen Typography + Frameless 3D Art (L01–L06):
  1. Uses the Nano Banana 3 museum-grade blank sculpted obsidian-and-gold TCG frame
     (`assets/art/legends/frames/nano_master_frame_raw.jpg`) with solid #00FF00 center window.
  2. Performs studio-grade chroma-green keying + edge spill suppression (ZERO green fringe!)
     and outer rounded-slab alpha clipping -> 100% transparent center art window!
  3. Tints ONLY the sculpted faceted hexagonal crystal Cost Gem, side diamond medallions,
     and subtle sub-pill glass to each Legend's exact Element color (preserving 100% of
     Nano Banana 3's hand-sculpted metallic gold filigree & bevels!).
  4. Renders ALL typography, numbers, Cost digits, SR/SSR badges, stats, role taglines,
     Shift vectors, serials, and engraved SHIFTWARD nameplate via 4x supersampled vector code!
  5. Re-centers all 6 frameless Layer-1 Character G-Buffers (`L01..L06`) cleanly inside the
     sculpted frame's `y = 170..757` window and runs official `process-gbuffer.mjs`!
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

NANO_FRAME_SRC = Path(r"C:\Users\admin\.gemini\antigravity\brain\c040baca-d266-43dd-a89f-f3f716776214\tcg_luxury_obsidian_gold_frame_1797609343185.jpg")
GODOT_FRAME_DIR = ROOT / "assets" / "art" / "legends" / "frames"
GODOT_GBUF_DIR = ROOT / "assets" / "art" / "legends" / "gbuffer"
BACKUP_PORTRAIT_DIR = ROOT / "assets" / "art" / "legends" / "gbuffer_portrait_bak"
WORK_DIR = ROOT / "assets" / "art" / "legends" / "frameless_gbuffer_work"
WEB_FRAME_DIR = ROOT / "builds" / "web" / "frames"
WEB_RELIGHT_DIR = ROOT / "builds" / "web" / "relight"
WEB_CARDS_DIR = ROOT / "builds" / "web" / "holo_cards"
HOLO_DIR = ROOT / "media" / "holo_cards"
MEDIA_DIR = ROOT / "media"
PROCESS_MJS = ROOT / "tools" / "external" / "banana-relight-card" / "scripts" / "process-gbuffer.mjs"

FONT_REG = r"C:\Windows\Fonts\pala.ttf"
FONT_BOLD = r"C:\Windows\Fonts\palab.ttf"

CW, CH = 732, 1039
S = 2  # 2x supersampled crisp typography overlay on 732x1039 sculpted master -> LANCZOS to 732x1039!

ELEMENT_PAL = {
    "PYRO":    {"gem": (255, 102, 36),  "pill": (96, 30, 14),  "glow": (255, 152, 72)},
    "VOLT":    {"gem": (36, 214, 255),  "pill": (16, 62, 86),  "glow": (110, 236, 255)},
    "CORRODE": {"gem": (88, 224, 118),  "pill": (20, 76, 40),  "glow": (146, 245, 162)},
    "CRYO":    {"gem": (92, 186, 255),  "pill": (22, 58, 98),  "glow": (158, 222, 255)},
    "KINETIC": {"gem": (248, 194, 48),  "pill": (88, 64, 18),  "glow": (255, 228, 120)},
    "AETHER":  {"gem": (168, 84, 246),  "pill": (62, 26, 98),  "glow": (212, 156, 255)},
}

ALL_6_META = [
    {
        "id": "L01", "filename": "L01_kazura_holo_card.png", "cost": "1",
        "name": "KAZURA", "subtitle": "CRIMSON WYRMBLADE", "rarity": "SR",
        "element": "PYRO", "slot": "PATH",
        "stats": [("ATK", "195"), ("DEF", "300"), ("BLK", "2")],
        "tagline": "VANGUARD  •  WYRMFLAME CLEAVE +4 BURN",
        "shift": "SHIFT: ROW", "serial": "001/006",
        # Generous scale so crimson dragon coils, horns & tail burst boldly over the sculpted gold rails!
        "win_fit_w": 738, "win_cx": 416, "win_cy": 576,
    },
    {
        "id": "L02", "filename": "L02_morrigan_holo_card.png", "cost": "2",
        "name": "MORRIGAN", "subtitle": "ABYSSAL SOVEREIGN", "rarity": "SSR",
        "element": "VOLT", "slot": "HIGH",
        "stats": [("ATK", "285"), ("DEF", "190")],
        "tagline": "ARCHON  •  CHAIN LIGHTNING +3 BOUNCES",
        "shift": "SHIFT: ROW", "serial": "002/006",
        "win_fit_w": 706, "win_cx": 416, "win_cy": 546,
    },
    {
        "id": "L03", "filename": "L03_qingling_holo_card.png", "cost": "1",
        "name": "QINGLING", "subtitle": "JADEFANG GUNNER", "rarity": "SR",
        "element": "CORRODE", "slot": "HIGH",
        "stats": [("ATK", "175"), ("DEF", "120")],
        "tagline": "MARKSMAN  •  SHREDS ARMOR TO -35",
        "shift": "SHIFT: ROW", "serial": "003/006",
        "win_fit_w": 748, "win_cx": 415, "win_cy": 574,
    },
    {
        "id": "L04", "filename": "L04_lingxia_holo_card.png", "cost": "2",
        "name": "LINGXIA", "subtitle": "AZURE WYRMSAGE", "rarity": "SSR",
        "element": "CRYO", "slot": "HIGH",
        "stats": [("ATK", "245"), ("DEF", "210")],
        "tagline": "SOVEREIGN  •  35% AOE SLOW + FREEZE ULT",
        "shift": "SHIFT: 2X2", "serial": "004/006",
        "win_fit_w": 748, "win_cx": 420, "win_cy": 568,
    },
    {
        "id": "L05", "filename": "L05_rosalyn_holo_card.png", "cost": "1",
        "name": "ROSALYN", "subtitle": "MIRROR KEYMASTER", "rarity": "SR",
        "element": "KINETIC", "slot": "PATH",
        "stats": [("ATK", "165"), ("DEF", "320"), ("BLK", "2")],
        "tagline": "VANGUARD  •  MIRROR THORNS + DRAG ON SHIFT",
        "shift": "SHIFT: 2X2", "serial": "005/006",
        "win_fit_w": 724, "win_cx": 416, "win_cy": 558,
    },
    {
        "id": "L06", "filename": "L06_vespera_holo_card.png", "cost": "2",
        "name": "VESPERA", "subtitle": "OBSIDIAN ECLIPSE", "rarity": "SSR",
        "element": "AETHER", "slot": "HIGH",
        "stats": [("ATK", "340"), ("DEF", "290")],
        "tagline": "WILDCARD TRIAD  •  x1.35 CONDUIT & SINGULARITY",
        "shift": "SHIFT: ANY", "serial": "006/006",
    },
]


def make_metallic_grad_rgba(w: int, h: int, stops: list[tuple[float, tuple[int, int, int]]], horizontal: bool = False) -> Image.Image:
    t = np.linspace(0.0, 1.0, w if horizontal else h, dtype=np.float32)
    rgb = np.zeros((len(t), 3), dtype=np.float32)
    for i in range(len(stops) - 1):
        p0, c0 = stops[i]
        p1, c1 = stops[i + 1]
        m = (t >= p0) & (t <= p1)
        if m.any():
            u = (t[m] - p0) / max(1e-6, p1 - p0)
            rgb[m] = np.array(c0)[None, :] * (1.0 - u[:, None]) + np.array(c1)[None, :] * u[:, None]
    arr = np.broadcast_to(rgb[None, :, :] if horizontal else rgb[:, None, :], (h, w, 3)).astype(np.uint8)
    return Image.fromarray(arr, "RGB")


def draw_metallic_text(
    canvas: Image.Image,
    pos: tuple[float, float],
    text: str,
    font: ImageFont.FreeTypeFont,
    stops: list[tuple[float, tuple[int, int, int]]],
    horizontal: bool = False,
    shadow_offset: tuple[float, float] = (1.6, 2.4),
    shadow_color: tuple[int, int, int, int] = (4, 5, 10, 235),
) -> None:
    bx0, by0, bx1, by1 = font.getbbox(text)
    tw, th = max(1, bx1 - bx0), max(1, by1 - by0)
    pad = int(8 * S)
    x0 = int(round(pos[0] * S))
    y0 = int(round(pos[1] * S))

    mask = Image.new("L", (tw + pad * 2, th + pad * 2), 0)
    ImageDraw.Draw(mask).text((pad - bx0, pad - by0), text, fill=255, font=font)

    sh = mask.filter(ImageFilter.GaussianBlur(radius=1.5 * S))
    sh_rgba = Image.new("RGBA", sh.size, shadow_color)
    sh_rgba.putalpha(sh)
    canvas.alpha_composite(sh_rgba, (x0 - pad + int(shadow_offset[0] * S), y0 - pad + int(shadow_offset[1] * S)))

    grad = make_metallic_grad_rgba(mask.width, mask.height, stops, horizontal=horizontal).convert("RGBA")
    grad.putalpha(mask)
    canvas.alpha_composite(grad, (x0 - pad, y0 - pad))


def prepare_keyed_nano_master(raw_path: Path) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    """
    Crop Nano Banana 3's sculpted frame cleanly to 732x1039, perform studio chroma-green keying
    with zero green spill, crisp outer rounded-slab alpha clipping, and subtle high-frequency
    unsharp refinement so every carved baroque gold filigree scroll is razor-crisp!
    Returns (rgb_u8, alpha_f32, window_mask_f32).
    """
    raw = Image.open(raw_path).convert("RGB")
    slab = raw.crop((41, 79, 791, 1169)).resize((CW, CH), Image.Resampling.LANCZOS)
    # Gentle studio unsharp pass to make carved gold filigree edges extra crisp!
    slab = slab.filter(ImageFilter.UnsharpMask(radius=1.1, percent=65, threshold=2))
    rgb = np.array(slab, dtype=np.float32)

    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    max_rb = np.maximum(r, b)
    green_excess = g - max_rb

    # Connected component of solid chroma-green interior art window
    green_core = ((green_excess > 72.0) & (g > 110.0)).astype(np.uint8)
    n_cc, cc_lbl, cc_stats, _ = cv2.connectedComponentsWithStats(green_core, connectivity=4)
    # Largest green component is the exact center art window!
    win_lbl = 1 + int(np.argmax(cc_stats[1:, cv2.CC_STAT_AREA]))
    win_core = (cc_lbl == win_lbl).astype(np.uint8)

    # Soft anti-aliased edge band (3px around the green window border)
    win_dil = cv2.dilate(win_core, np.ones((7, 7), np.uint8), iterations=1).astype(bool)
    edge_band = win_dil & (win_core == 0)

    # Alpha = 0 inside solid green window, smooth anti-aliased transition on 2-3px border!
    win_alpha = np.where(win_core > 0, 0.0, 1.0).astype(np.float32)
    edge_a = np.clip(1.0 - (green_excess - 8.0) / 86.0, 0.0, 1.0)
    win_alpha = np.where(edge_band, edge_a, win_alpha)
    win_alpha = cv2.GaussianBlur(win_alpha, (3, 3), 0.55)
    win_alpha[win_core > 0] = 0.0

    # Complete chroma-green despill everywhere near the window border (ZERO green halo!)
    despill_zone = cv2.dilate(win_core, np.ones((15, 15), np.uint8), iterations=1).astype(bool)
    rgb_clean = rgb.copy()
    # Replace green excess with warm neutral-gold/obsidian tone
    g_despilled = np.minimum(g, max_rb * 0.96 + 2.0)
    rgb_clean[..., 1] = np.where(despill_zone & (green_excess > 4.0), g_despilled, g)

    # Outer rounded card bezel alpha clip (removes exterior black corners cleanly!)
    outer_mask_im = Image.new("L", (CW * 4, CH * 4), 0)
    ImageDraw.Draw(outer_mask_im).rounded_rectangle([2 * 4, 2 * 4, (CW - 3) * 4, (CH - 3) * 4], radius=24 * 4, fill=255)
    outer_a = np.array(outer_mask_im.resize((CW, CH), Image.Resampling.LANCZOS), dtype=np.float32) / 255.0

    final_alpha = np.clip(win_alpha * outer_a, 0.0, 1.0)
    # Subtle inner shadowbox lip inside transparent window edge for real physical depth!
    return np.clip(rgb_clean, 0, 255).astype(np.uint8), final_alpha, (1.0 - win_alpha)


def make_poly_f32(poly: list[tuple[float, float]], w: int = CW, h: int = CH, blur: float = 1.5) -> np.ndarray:
    im = Image.new("L", (w * 2, h * 2), 0)
    ImageDraw.Draw(im).polygon([(x * 2, y * 2) for x, y in poly], fill=255)
    m = np.array(im.resize((w, h), Image.Resampling.LANCZOS), dtype=np.float32) / 255.0
    if blur > 0:
        m = cv2.GaussianBlur(m, (0, 0), blur)
    return np.clip(m, 0.0, 1.0)


def tint_sculpted_frame_for_element(base_rgb: np.ndarray, base_alpha: np.ndarray, element: str) -> Image.Image:
    """
    Tint ONLY the sculpted hexagonal crystal gem interior, sub-pill glass, and 3 diamond
    medallions with the Legend's Element palette while keeping 100% of Nano Banana 3's
    carved antique-gold filigree & dark obsidian metal completely untouched!
    """
    pal = ELEMENT_PAL[element]
    gem_col = np.array(pal["gem"], dtype=np.float32) / 255.0
    pill_col = np.array(pal["pill"], dtype=np.float32)
    glow_col = np.array(pal["glow"], dtype=np.float32)

    rgb = base_rgb.astype(np.float32)
    luma = (0.299 * rgb[..., 0] + 0.587 * rgb[..., 1] + 0.114 * rgb[..., 2]) / 255.0

    # 1. Faceted hexagonal crystal interior inside Cost Gem (centered at 139.0, 141.0, strictly inside gold bevel!)
    gem_pts = []
    for k in range(6):
        ang = math.radians(-90 + k * 60)
        gem_pts.append((139.0 + 47.0 * math.cos(ang), 141.0 + 49.5 * math.sin(ang)))
    gem_mask = make_poly_f32(gem_pts, blur=1.4)
    # Preserve sculpted bright specular facet lines while richly coloring the crystal!
    crystal_colored = np.clip(
        (luma[..., None] * 0.85 + 0.12) * (gem_col[None, None, :] * 255.0 * 1.15)
        + np.power(np.clip(luma - 0.65, 0.0, 1.0) / 0.35, 1.8)[..., None] * glow_col[None, None, :] * 0.72,
        0, 255,
    )
    rgb = rgb * (1.0 - gem_mask[..., None]) + crystal_colored * gem_mask[..., None]

    # 2. Subtle elemental glass tint inside Sub-Pill plaque (x: 215..405, y: 171..206)
    pill_mask = make_poly_f32([(212, 171), (397, 171), (410, 188), (397, 206), (212, 206)], blur=1.8)
    pill_dark = rgb * 0.48 + pill_col[None, None, :] * 0.52
    rgb = rgb * (1.0 - pill_mask[..., None]) + pill_dark * pill_mask[..., None]

    # 3. Tiny jewel glow strictly centered inside top-center diamond & left/right vertical rail diamonds!
    for dcx, dcy, drx, dry in ((367.0, 40.5, 10.5, 14.5), (47.5, 518.5, 7.5, 10.5), (684.5, 518.5, 7.5, 10.5)):
        dm = make_poly_f32([(dcx, dcy - dry), (dcx + drx, dcy), (dcx, dcy + dry), (dcx - drx, dcy)], blur=0.8)
        d_lit = np.clip((luma[..., None] * 0.75 + 0.25) * (gem_col[None, None, :] * 255.0 * 1.25), 0, 255)
        rgb = rgb * (1.0 - dm[..., None] * 0.78) + d_lit * (dm[..., None] * 0.78)

    rgba = np.dstack([np.clip(rgb, 0, 255).astype(np.uint8), np.clip(base_alpha * 255.0, 0, 255).astype(np.uint8)])
    return Image.fromarray(rgba, "RGBA")


def stamp_4x_typography(frame_rgba: Image.Image, meta: dict) -> Image.Image:
    """Stamp razor-sharp 2x-supersampled metallic serif text, numbers & badges onto the sculpted Nano Banana frame."""
    work = frame_rgba.resize((CW * S, CH * S), Image.Resampling.LANCZOS)

    gold_stops = [(0.0, (255, 250, 226)), (0.45, (238, 204, 128)), (1.0, (176, 132, 62))]
    silver_stops = [(0.0, (244, 248, 255)), (0.55, (206, 214, 228)), (1.0, (152, 160, 178))]
    ssr_stops = [(0.0, (255, 246, 214)), (0.34, (158, 236, 255)), (0.68, (226, 162, 255)), (1.0, (255, 222, 138))]
    cost_stops = [(0.0, (255, 255, 248)), (0.50, (252, 236, 186)), (1.0, (214, 166, 78))]
    engraved_dark = [(0.0, (34, 24, 12)), (1.0, (52, 38, 20))]

    # 1. Cost Numeral centered inside sculpted Hex Crystal Gem (139.5, 139.5)
    f_cost = ImageFont.truetype(FONT_BOLD, int(58 * S))
    cb0, cb1, cb2, cb3 = f_cost.getbbox(meta["cost"])
    cw_t, ch_t = (cb2 - cb0) / S, (cb3 - cb1) / S
    draw_metallic_text(work, (139.5 - cw_t * 0.52, 139.5 - ch_t * 0.54), meta["cost"], f_cost, cost_stops, shadow_offset=(2.0, 3.0))

    # 2. Header Plaque: NAME, SUBTITLE, SR/SSR/SPELL/RUNE Stamp (y: 92..154)
    rar = meta["rarity"]
    rar_pt = 26 if len(rar) >= 4 else 36
    f_rar = ImageFont.truetype(FONT_BOLD, int(rar_pt * S))
    rb0, rb1, rb2, rb3 = f_rar.getbbox(rar)
    rw_t = (rb2 - rb0) / S
    rh_t = (rb3 - rb1) / S
    rar_x = 634 - rw_t
    draw_metallic_text(work, (rar_x, 120 - rh_t * 0.45), rar, f_rar, ssr_stops if rar == "SSR" else gold_stops, horizontal=(rar == "SSR"))

    max_name_w = max(140.0, rar_x - 256.0)
    name_pt = 36
    f_name = ImageFont.truetype(FONT_REG, int(name_pt * S))
    while name_pt > 20:
        nb0, _, nb2, _ = f_name.getbbox(meta["name"])
        if (nb2 - nb0) / S <= max_name_w:
            break
        name_pt -= 2
        f_name = ImageFont.truetype(FONT_REG, int(name_pt * S))
    f_sub = ImageFont.truetype(FONT_REG, int(16 * S))
    name_y = 97 + (36 - name_pt) * 0.42
    draw_metallic_text(work, (238, name_y), meta["name"], f_name, gold_stops)
    draw_metallic_text(work, (240, 136), meta["subtitle"], f_sub, silver_stops, shadow_offset=(1.0, 1.5))

    # 3. Sub-Pill: ELEMENT • SLOT centered cleanly in (x: 218..400, y: 171..206)
    f_pill = ImageFont.truetype(FONT_REG, int(17 * S))
    pill_txt = f"{meta['element']}  •  {meta['slot']}"
    pb0, pb1, pb2, pb3 = f_pill.getbbox(pill_txt)
    ptw, pth = (pb2 - pb0) / S, (pb3 - pb1) / S
    draw_metallic_text(work, (310 - ptw * 0.5, 188 - pth * 0.52), pill_txt, f_pill, [(0.0, (255, 248, 224)), (1.0, (232, 208, 158))], shadow_offset=(1.0, 1.2))

    # 4. Bottom Octagonal Stat Plaque Upper Chamber (y: 776..892): BIG BOLD ATK | DEF | BLK + Role Tagline
    has_blk = len(meta["stats"]) >= 3
    f_slbl = ImageFont.truetype(FONT_REG, int((31 if has_blk else 36) * S))
    f_sval = ImageFont.truetype(FONT_BOLD, int((35 if has_blk else 40) * S))
    f_ssep = ImageFont.truetype(FONT_REG, int((28 if has_blk else 32) * S))
    pieces = []
    for i, (k, v) in enumerate(meta["stats"]):
        if i > 0:
            pieces.append(("  |  ", f_ssep, [(0.0, (186, 152, 92)), (1.0, (124, 96, 52))]))
        pieces.append((k + " ", f_slbl, silver_stops))
        pieces.append((v, f_sval, gold_stops))
    tot_w = sum((f.getbbox(t)[2] - f.getbbox(t)[0]) / S for t, f, _ in pieces)
    cx_t = CW * 0.5 - tot_w * 0.5
    base_y = 804 if has_blk else 800
    for t, f, stp in pieces:
        bw = (f.getbbox(t)[2] - f.getbbox(t)[0]) / S
        y_off = 3.0 if f is f_slbl else (4.0 if f is f_ssep else 0.0)
        draw_metallic_text(work, (cx_t, base_y + y_off), t, f, stp, shadow_offset=(1.4, 2.2))
        cx_t += bw

    # Crisp 1-line Elemental Role Tagline right below stats (y = 858)
    f_tag = ImageFont.truetype(FONT_REG, int(15 * S))
    tb0, tb1, tb2, tb3 = f_tag.getbbox(meta["tagline"])
    ttw = (tb2 - tb0) / S
    draw_metallic_text(
        work,
        (CW * 0.5 - ttw * 0.5, 858),
        meta["tagline"],
        f_tag,
        [(0.0, (218, 224, 236)), (1.0, (164, 174, 192))],
        shadow_offset=(0.8, 1.2),
    )

    # 5. Bottom Lower Chamber (y: 900..946): SHIFT Vector & Serial Number
    f_meta = ImageFont.truetype(FONT_REG, int(18 * S))
    draw_metallic_text(work, (124, 914), meta["shift"], f_meta, silver_stops, shadow_offset=(1.0, 1.4))
    sb0, _, sb2, _ = f_meta.getbbox(meta["serial"])
    sw = (sb2 - sb0) / S
    draw_metallic_text(work, (608 - sw, 914), meta["serial"], f_meta, silver_stops, shadow_offset=(1.0, 1.4))

    # 6. Riveted Brass Nameplate (y: 960..988, center 365, 974): Crisp Engraved SHIFTWARD!
    f_brand = ImageFont.truetype(FONT_BOLD, int(17 * S))
    br0, br1, br2, br3 = f_brand.getbbox("SHIFTWARD")
    brw, brh = (br2 - br0) / S, (br3 - br1) / S
    draw_metallic_text(
        work,
        (365.5 - brw * 0.5, 974.0 - brh * 0.52),
        "SHIFTWARD",
        f_brand,
        engraved_dark,
        shadow_offset=(0.0, 1.1),
        shadow_color=(244, 218, 158, 170),  # Engraved recessed brass bevel highlight!
    )

    return work.resize((CW, CH), Image.Resampling.LANCZOS)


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
        "--mask-boost", "0.14", "--detail", "0.14", "--depth-gamma", "1.12",
        "--webp", "--webp-quality", "93",
    ], capture_output=True, text=True)
    if res.returncode != 0:
        print(f"[ERROR] {lid} process-gbuffer.mjs failed:\n{res.stderr}\n{res.stdout}")
        raise SystemExit(1)

    shutil.copy2(out_dir / "albedo.png", GODOT_GBUF_DIR / f"{lid}_albedo.png")
    shutil.copy2(out_dir / "depth_smooth.png", GODOT_GBUF_DIR / f"{lid}_depth.png")
    shutil.copy2(out_dir / "normal.png", GODOT_GBUF_DIR / f"{lid}_normal.png")
    shutil.copy2(out_dir / "mask.png", GODOT_GBUF_DIR / f"{lid}_mask.png")
    for cp_name in ("albedo.png", "depth_raw.png", "depth_smooth.png", "normal.png", "mask.png", "gbuffer_2x2.png", "_verify_alignment.png"):
        cp = out_dir / cp_name
        if cp.exists():
            cp.unlink()


def build_frame_break_zone(base_alpha: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
    """
    Build the shared 3D Frame-Break Safe Zone map (`frame_break_zone.png`):
      - R channel (`break_zone`): 1.0 on the sculpted gold side rails, upper-right trim under SR/SSR,
        and bottom octagonal divider bezel above ATK/DEF (plus a 14px soft bleed into the open window
        so Layer-3 joins Layer-1 with ZERO seam at any POM tilt!). Strictly 0.0 on ALL text/numbers!
      - G channel (`frame_solid`): exact Nano Banana 3 sculpted frame opacity so real-time drop shadows
        fall ONLY on solid gold frame metal (never floating in the open window!).
    """
    yy, xx = np.mgrid[0:CH, 0:CW].astype(np.float32)

    # 1. Start from the solid sculpted frame dilated 14px inward into the open window (zero-seam overlap)
    frame_bin = (base_alpha > 0.12).astype(np.uint8)
    frame_dil = cv2.dilate(frame_bin, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (29, 29)), iterations=1).astype(np.float32)
    frame_overlap = cv2.GaussianBlur(frame_dil, (0, 0), 5.5)

    # 2. Strict Text & Bottom-Center Bezel Protection:
    #    - Allow FULL dramatic pop-out on LEFT gold rail, RIGHT gold rail, UPPER-RIGHT trim under SR/SSR,
    #      and BOTH angled lower-left / lower-right corners!
    #    - Keep bottom-center horizontal gold divider directly above `ATK | DEF` razor-clean (zero blurry fade across legs!).
    safe_top = np.clip((yy - 160.0) / 12.0, 0.0, 1.0)
    # Side wings (x < 178 or x > 554) can reach cleanly down to y=774 (over angled gold corners);
    # center body (x in [210..522]) stops cleanly behind the horizontal gold divider at y=734!
    side_factor = np.maximum(
        np.clip((196.0 - xx) / 36.0, 0.0, 1.0),
        np.clip((xx - 536.0) / 36.0, 0.0, 1.0),
    )
    bot_limit_y = 732.0 + side_factor * 46.0  # 732 in center -> 778 on left/right rails & angled corners!
    safe_bot = np.clip((bot_limit_y - yy) / 12.0, 0.0, 1.0)
    safe_x = np.clip((xx - 10.0) / 10.0, 0.0, 1.0) * np.clip((CW - 10.0 - xx) / 10.0, 0.0, 1.0)

    # Protect Hex Cost Gem (top-left x < 216, y < 220)
    d_gem = np.hypot((xx - 139.0) / 86.0, (yy - 141.0) / 84.0)
    safe_gem = np.clip((d_gem - 0.96) / 0.14, 0.0, 1.0)

    # Protect Sub-Pill plaque (`ELEMENT • SLOT`, x: 204..416, y: 164..216)
    pill_box = ((xx >= 200.0) & (xx <= 420.0) & (yy >= 162.0) & (yy <= 218.0)).astype(np.float32)
    safe_pill = 1.0 - np.clip(cv2.GaussianBlur(pill_box, (0, 0), 6.0) * 1.35, 0.0, 1.0)

    break_zone = np.clip(frame_overlap * safe_top * safe_bot * safe_x * safe_gem * safe_pill, 0.0, 1.0)
    frame_solid = np.clip(base_alpha, 0.0, 1.0)
    return break_zone, frame_solid


def build_popout_rgba(slab_im: Image.Image, subj_mask_01: np.ndarray, break_zone: np.ndarray, frame_solid: np.ndarray) -> Image.Image:
    """
    Build crisp per-Legend RGBA pop-out cutout (`L0X_popout.png`) for Web `<relight-card>` Layer 3
    and clean 2D showcase composites. Uses crisp subject alpha thresholded to exclude faint outer fog
    while keeping razor-sharp dragon claws, weapons, wings, ribbons, and scythes breaking out over gold!
    """
    rgb = np.array(slab_im.convert("RGB"), dtype=np.float32)
    # Crisp foreground threshold (removes faint atmospheric mist so gold filigree stays clean around limbs!)
    subj_crisp = np.clip((subj_mask_01 - 0.30) / 0.42, 0.0, 1.0)
    # Only keep pixels that actually cross onto or right beside the gold frame (zero full-body double-draw)
    pop_a = np.clip(subj_crisp * break_zone, 0.0, 1.0)
    # Clean stray sub-pixel specks (< 4% alpha)
    pop_a = np.where(pop_a < 0.04, 0.0, pop_a)

    # Subtle bright specular edge polish on popped-out silhouette for crisp pop against dark gold!
    edge = np.clip(cv2.Laplacian(pop_a, cv2.CV_32F), -1.0, 1.0)
    rim_boost = np.clip(-edge * 0.35, 0.0, 0.18) * frame_solid
    rgb_out = np.clip(rgb + rim_boost[..., None] * 180.0, 0, 255).astype(np.uint8)
    rgba = np.dstack([rgb_out, np.clip(pop_a * 255.0, 0, 255).astype(np.uint8)])
    return Image.fromarray(rgba, "RGBA")


def composite_card_with_popout(
    art_im: Image.Image,
    frame_rgba: Image.Image,
    popout_rgba: Image.Image,
    frame_solid: np.ndarray,
) -> Image.Image:
    """Composite 3-layer static preview: Layer 1 Art -> Layer 2 Sculpted Frame -> Cast Shadow -> Layer 3 Pop-Out."""
    comp = art_im.convert("RGBA")
    comp.alpha_composite(frame_rgba)

    # Soft cast drop-shadow falling STRICTLY onto solid gold frame beneath the popped-out character parts!
    pop_arr = np.array(popout_rgba, dtype=np.float32)
    pop_a = pop_arr[..., 3] / 255.0
    sh = np.zeros_like(pop_a)
    dx, dy = 8, 10
    sh[dy:, dx:] = pop_a[:-dy, :-dx]
    sh = cv2.GaussianBlur(sh, (0, 0), 7.5) * frame_solid * 0.68
    sh_rgba = np.zeros((CH, CW, 4), dtype=np.uint8)
    sh_rgba[..., 0] = 6
    sh_rgba[..., 1] = 4
    sh_rgba[..., 2] = 10
    sh_rgba[..., 3] = np.clip(sh * 255.0, 0, 255).astype(np.uint8)
    comp.alpha_composite(Image.fromarray(sh_rgba, "RGBA"))
    comp.alpha_composite(popout_rgba)
    return comp.convert("RGB")


def load_clean_hero_mask(lid: str) -> np.ndarray | None:
    """Load precision SAM+Neural Hero-Only mask (`732x1039` float32 in [0, 1]), pruning stray background specks."""
    mp = WORK_DIR / lid / "sam_hero_mask.png"
    if not mp.exists():
        return None
    m = np.array(Image.open(mp).convert("L").resize((CW, CH), Image.Resampling.LANCZOS), dtype=np.float32) / 255.0
    if lid == "L02":
        # Remove tiny detached lower-left dragon-spine fragment (x < 260, y > 610) — keep strictly Morrigan + staff + pedestal!
        m_bin = (m > 0.45).astype(np.uint8)
        n_cc, cc_lbl, cc_stats, _ = cv2.connectedComponentsWithStats(m_bin, connectivity=8)
        if n_cc > 1:
            main_lbl = 1 + int(np.argmax(cc_stats[1:, cv2.CC_STAT_AREA]))
            m_clean = (cc_lbl == main_lbl).astype(np.float32)
            m = cv2.GaussianBlur(m_clean, (0, 0), 1.8)
    return np.clip(m, 0.0, 1.0)


def grade_figure_ground_albedo(slab_rgb_u8: np.ndarray, c_mask: np.ndarray, hero_m: np.ndarray, element: str) -> Image.Image:
    """
    Vespera-Calibrated Figure-Ground Balance:
    - Preserves full vibrant color & detail of dragons, mirrors, mountains, and VFX (ZERO over-darkening or muddy grey!),
    - Applies only a light natural studio balance (~0.91 on bg props, gentle highlight roll-off strictly above luma 0.78),
    - Adds a refined soft 16% ambient-occlusion contact edge behind the hero so depth separation comes cleanly from
      4-plane 3D POM + subtle studio lighting — matching L06 VESPERA as the visual benchmark!
    """
    rgb = slab_rgb_u8.astype(np.float32)
    luma = (0.299 * rgb[..., 0] + 0.587 * rgb[..., 1] + 0.114 * rgb[..., 2]) / 255.0

    # 1. Gentle Vespera-standard background restraint (keeps vivid dragon scales, ribbons & glow rich!)
    bg_prop = np.clip((1.0 - hero_m) * c_mask, 0.0, 1.0)
    glare_tame = 1.0 - 0.12 * np.clip((luma - 0.76) / 0.24, 0.0, 1.0)
    recess_gain = 0.91 * glare_tame

    # Preserve rich color saturation (subtle contrast lift instead of muddy tint!)
    bg_graded = rgb * recess_gain[..., None]

    # 2. Refined subtle AO contact halo directly behind hero silhouette (16% max — crisp without hiding bg art!)
    ao_halo = cv2.GaussianBlur(hero_m, (0, 0), 15.0) * (1.0 - hero_m)
    ao_darken = 1.0 - 0.16 * np.clip(ao_halo * 1.35, 0.0, 1.0)
    bg_graded = bg_graded * ao_darken[..., None]

    # 3. Subtle crisp studio clarity on Main Hero ONLY!
    hero_pil = Image.fromarray(slab_rgb_u8, "RGB").filter(ImageFilter.UnsharpMask(radius=1.2, percent=42, threshold=3))
    hero_crisp = np.array(hero_pil, dtype=np.float32)
    hero_lit = np.clip(hero_crisp * 1.04 + 2.0, 0.0, 255.0)

    out = rgb * (1.0 - bg_prop[..., None]) + bg_graded * bg_prop[..., None]
    out = out * (1.0 - hero_m[..., None]) + hero_lit * hero_m[..., None]
    return Image.fromarray(np.clip(out, 0, 255).astype(np.uint8), "RGB")


def build_centered_frameless_art_L01_L05(cfg: dict, meta: dict) -> tuple[Image.Image, np.ndarray]:
    """
    Scale & center pure frameless character art with TRUE 4-Plane Semantic Depth + Hero-Only Mask:
      - Plane 1 (0.02..0.07): Deep dark elemental sky
      - Plane 2 (0.18..0.44): Recessed background dragons, mirrors, mountains & VFX (real Depth-Anything-V2 relief!)
      - Plane 3-4 (0.76..0.99): MAIN HERO CHARACTER + handheld weapons (HIGHEST 3D elevation + Hero-Only Mask = 1.0!)
    """
    lid = cfg["id"]
    bg_full = b5.paint_dark_elemental_backdrop(cfg["element"], cfg["seed"]).astype(np.float32)
    art_rgb, art_a = b5.key_white_background(cfg)
    ih, iw = art_rgb.shape[:2]

    scale = meta["win_fit_w"] / float(iw)
    nw = max(1, int(round(iw * scale)))
    nh = max(1, int(round(ih * scale)))
    art_rgb_r = np.array(Image.fromarray(art_rgb, "RGB").resize((nw, nh), Image.Resampling.LANCZOS), dtype=np.float32)
    art_a_r = np.array(
        Image.fromarray(np.clip(art_a * 255.0, 0, 255).astype(np.uint8), "L").resize((nw, nh), Image.Resampling.LANCZOS),
        dtype=np.float32,
    ) / 255.0

    placed_rgb = np.zeros((b5.H, b5.W, 3), dtype=np.float32)
    placed_a = np.zeros((b5.H, b5.W), dtype=np.float32)
    ox = int(round(meta["win_cx"] - nw * 0.5))
    oy = int(round(meta["win_cy"] - nh * 0.5))
    sx0, sy0 = max(0, -ox), max(0, -oy)
    dx0, dy0 = max(0, ox), max(0, oy)
    cw_c = min(nw - sx0, b5.W - dx0)
    ch_c = min(nh - sy0, b5.H - dy0)
    placed_rgb[dy0:dy0 + ch_c, dx0:dx0 + cw_c] = art_rgb_r[sy0:sy0 + ch_c, sx0:sx0 + cw_c]
    placed_a[dy0:dy0 + ch_c, dx0:dx0 + cw_c] = art_a_r[sy0:sy0 + ch_c, sx0:sx0 + cw_c]

    el_rgb = np.array(b5.ELEMENT_INFO[cfg["element"]]["rgb"], dtype=np.float32)
    aura_glow = cv2.GaussianBlur(placed_a, (0, 0), 18.0) * (1.0 - placed_a * 0.72)
    bg_lit = np.clip(bg_full + aura_glow[..., None] * el_rgb[None, None, :] * 0.34, 0, 255)
    comp = bg_lit * (1.0 - placed_a[..., None]) + placed_rgb * placed_a[..., None]

    slab_rgb_raw = np.clip(comp[b5.CROP_Y0:b5.CROP_Y1, b5.CROP_X0:b5.CROP_X1], 0, 255).astype(np.uint8)
    c_mask = placed_a[b5.CROP_Y0:b5.CROP_Y1, b5.CROP_X0:b5.CROP_X1]

    # Load SAM Hero-Only mask + Depth-Anything-V2 neural 3D relief
    hero_m = load_clean_hero_mask(lid)
    nd_path = WORK_DIR / lid / "neural_depth_raw.png"
    if hero_m is not None and nd_path.exists():
        # Clamp hero mask strictly inside cutout silhouette so sky never leaks into hero
        hero_m = np.clip(hero_m * np.clip(c_mask * 1.4, 0.0, 1.0), 0.0, 1.0)
        nd = np.array(Image.open(nd_path).convert("L").resize((CW, CH), Image.Resampling.LANCZOS), dtype=np.float32) / 255.0

        # Apply Cinematic Studio Figure-Ground Grading to Albedo (Hero pops bright, dragons/mirror/mist recede!)
        slab_im = grade_figure_ground_albedo(slab_rgb_raw, c_mask, hero_m, cfg["element"])
        slab_rgb = np.array(slab_im, dtype=np.float32)
        slab_luma = (0.299 * slab_rgb[..., 0] + 0.587 * slab_rgb[..., 1] + 0.114 * slab_rgb[..., 2]) / 255.0
        slab_luma_s = cv2.GaussianBlur(slab_luma, (0, 0), 1.1)

        # Plane 1 (Deep Sky): 0.02..0.07
        d_sky = 0.02 + 0.05 * slab_luma_s

        # Plane 2 (Recessed Background Beasts / Mirror / Mountains / VFX): 0.18..0.44 using real neural depth!
        bg_sel = (c_mask > 0.30) & (hero_m < 0.35)
        if np.any(bg_sel):
            b_lo, b_hi = float(np.percentile(nd[bg_sel], 5)), float(np.percentile(nd[bg_sel], 96))
            nd_bg = np.clip((nd - b_lo) / max(0.05, b_hi - b_lo), 0.0, 1.0)
        else:
            nd_bg = nd
        d_bg_prop = 0.19 + 0.25 * nd_bg  # strictly capped at 0.44 -> huge 3D gap below Hero!

        # Plane 3-4 (MAIN HERO CHARACTER + WEAPONS): 0.76..0.99 (HIGHEST ELEVATION ON CARD!)
        hero_bin = (hero_m > 0.40).astype(np.uint8)
        dt_h = cv2.distanceTransform(hero_bin, cv2.DIST_L2, 5)
        dt_h_norm = np.clip(dt_h / max(14.0, float(np.percentile(dt_h[dt_h > 0], 92) if np.any(dt_h > 0) else 28.0)), 0.0, 1.0)
        hero_sel = hero_m > 0.50
        if np.any(hero_sel):
            h_lo, h_hi = float(np.percentile(nd[hero_sel], 6)), float(np.percentile(nd[hero_sel], 98))
            nd_hero = np.clip((nd - h_lo) / max(0.05, h_hi - h_lo), 0.0, 1.0)
        else:
            nd_hero = nd
        hero_vol = np.clip(0.58 * nd_hero + 0.32 * np.sqrt(dt_h_norm) + 0.10 * slab_luma_s, 0.0, 1.0)
        d_hero = 0.76 + 0.23 * hero_vol  # 0.76..0.99 pure hero relief!

        # Combine 4 planes seamlessly with anti-tear cushion transitions
        hero_blend = cv2.GaussianBlur(hero_m, (0, 0), 2.2)
        prop_blend = np.clip(c_mask, 0.0, 1.0)
        depth_01 = d_sky * (1.0 - prop_blend) + d_bg_prop * prop_blend
        depth_01 = depth_01 * (1.0 - hero_blend) + d_hero * hero_blend
        depth_01 = np.clip(depth_01, 0.0, 1.0)

        # True Sculpted OpenGL 3D Normal Map from fused neural 4-plane depth + fine albedo micro-relief
        depth_for_norm = cv2.GaussianBlur(depth_01, (0, 0), 1.8)
        n_broad = b5.height_to_normal_opengl(depth_for_norm, strength=9.5).astype(np.float32)
        n_fine = b5.height_to_normal_opengl(cv2.GaussianBlur(slab_luma, (0, 0), 0.85), strength=3.4).astype(np.float32)
        c_norm = np.clip(n_broad * 0.65 + n_fine * 0.35, 0, 255)

        # Hero-Only Foreground Mask (1.0 strictly on Main Hero — matches L06 VESPERA!)
        gbuf_mask = hero_m
    else:
        slab_im = Image.fromarray(slab_rgb_raw, "RGB")
        slab_luma = (0.299 * slab_rgb_raw[..., 0] + 0.587 * slab_rgb_raw[..., 1] + 0.114 * slab_rgb_raw[..., 2]).astype(np.float32) / 255.0
        slab_luma_s = cv2.GaussianBlur(slab_luma, (0, 0), 1.2)
        depth_01 = (1.0 - c_mask) * (0.04 + 0.10 * slab_luma_s) + c_mask * (0.50 + 0.44 * slab_luma_s)
        c_norm = b5.height_to_normal_opengl(depth_01, strength=6.5).astype(np.float32)
        gbuf_mask = c_mask

    run_process_gbuffer(
        lid,
        slab_im,
        np.clip(depth_01 * 255.0, 0, 255).astype(np.uint8),
        np.clip(c_norm, 0, 255).astype(np.uint8),
        np.clip(gbuf_mask * 255.0, 0, 255).astype(np.uint8),
    )
    # Return full cutout c_mask for Layer-3 side-rail frame-break popout (dragons/ribbons/wings burst over gold rails!)
    return slab_im, c_mask


def build_centered_frameless_art_L06() -> tuple[Image.Image, np.ndarray]:
    """Scale SSR VESPERA heroically so her crescent scythe & mantle slice boldly over BOTH gold rails & bottom divider!"""
    alb_src = Image.open(BACKUP_PORTRAIT_DIR / "L06_albedo.png").convert("RGB")
    dep_src = Image.open(BACKUP_PORTRAIT_DIR / "L06_depth.png").convert("L")
    nrm_src = Image.open(BACKUP_PORTRAIT_DIR / "L06_normal.png").convert("RGB")
    msk_src = Image.open(BACKUP_PORTRAIT_DIR / "L06_mask.png").convert("L")

    # Place 512x768 -> 698x1047 at y=-46: face heroically framed, full crescent scythe curve visible & left blade slashes over left gold rail!
    def place_in_slab(im: Image.Image, fill) -> Image.Image:
        nw, nh = 698, 1047
        r = im.resize((nw, nh), Image.Resampling.LANCZOS)
        canvas = Image.new(im.mode, (CW, CH), fill)
        canvas.paste(r, ((CW - nw) // 2, -46))
        return canvas

    slab_im = place_in_slab(alb_src, (10, 8, 16))
    dep_u8 = np.array(place_in_slab(dep_src, 14), dtype=np.uint8)
    nrm_u8 = np.array(place_in_slab(nrm_src, (128, 128, 255)), dtype=np.uint8)
    msk_u8 = np.array(place_in_slab(msk_src, 0), dtype=np.uint8)
    run_process_gbuffer("L06", slab_im, dep_u8, nrm_u8, msk_u8)
    return slab_im, msk_u8.astype(np.float32) / 255.0


def main() -> None:
    GODOT_FRAME_DIR.mkdir(parents=True, exist_ok=True)
    WEB_FRAME_DIR.mkdir(parents=True, exist_ok=True)
    WEB_CARDS_DIR.mkdir(parents=True, exist_ok=True)
    WORK_DIR.mkdir(parents=True, exist_ok=True)

    # Archive pristine Nano Banana 3 master frame inside .gdignore work dir
    master_copy = WORK_DIR / "nano_master_frame_raw.jpg"
    if NANO_FRAME_SRC.exists():
        shutil.copy2(NANO_FRAME_SRC, master_copy)

    base_rgb, base_alpha, _ = prepare_keyed_nano_master(master_copy)
    break_zone, frame_solid = build_frame_break_zone(base_alpha)
    zone_rgb = np.dstack([
        np.clip(break_zone * 255.0, 0, 255).astype(np.uint8),
        np.clip(frame_solid * 255.0, 0, 255).astype(np.uint8),
        np.zeros((CH, CW), dtype=np.uint8),
    ])
    Image.fromarray(zone_rgb, "RGB").save(GODOT_FRAME_DIR / "frame_break_zone.png")
    print(f"[SAVED] {GODOT_FRAME_DIR / 'frame_break_zone.png'} (shared 3D frame-break safe zone)")

    cfg_map = {c["id"]: c for c in b5.NEW_LEGENDS}
    showcase_cards = []

    frames_only = "--frames-only" in sys.argv
    for meta in ALL_6_META:
        lid = meta["id"]
        # 1. Layer 1: Generously Scaled Frameless Character Art + 2x2 G-Buffer
        if frames_only:
            art_im = Image.open(WORK_DIR / lid / "hi_res_art.png").convert("RGB")
            subj_mask = np.array(Image.open(GODOT_GBUF_DIR / f"{lid}_mask.png").convert("L").resize((CW, CH), Image.Resampling.LANCZOS), dtype=np.float32) / 255.0
        elif lid == "L06":
            art_im, subj_mask = build_centered_frameless_art_L06()
        else:
            art_im, subj_mask = build_centered_frameless_art_L01_L05(cfg_map[lid], meta)

        # 2. Layer 2: Nano Banana 3 Sculpted Frame + Elemental Crystal Tint + Razor-Sharp Code-Gen Text!
        elem_frame = tint_sculpted_frame_for_element(base_rgb, base_alpha, meta["element"])
        final_frame = stamp_4x_typography(elem_frame, meta)
        final_frame.save(GODOT_FRAME_DIR / f"{lid}_frame.png")
        final_frame.save(WEB_FRAME_DIR / f"{lid}_frame.png")

        # 3. Layer 3: Crisp Frame-Break Pop-Out Cutout for Web `<relight-card>` & 3-layer showcase preview!
        popout_im = build_popout_rgba(art_im, subj_mask, break_zone, frame_solid)
        popout_im.save(WEB_FRAME_DIR / f"{lid}_popout.png")
        pop_pct = float(np.mean(np.array(popout_im)[..., 3] > 64) * 100.0)

        # 4. Clean 3-layer composited preview (Art -> Frame -> Cast Shadow -> Pop-Out!)
        comp_rgb = composite_card_with_popout(art_im, final_frame, popout_im, frame_solid)
        comp_rgb.save(WEB_CARDS_DIR / f"{lid.lower()}_holo.webp", "WEBP", quality=94, method=5)
        studio = Image.new("RGB", (832, 1248), (6, 8, 14))
        studio.paste(comp_rgb, (50, 104))
        studio.save(HOLO_DIR / meta["filename"])
        showcase_cards.append(comp_rgb)
        print(f"[OK] {lid} {meta['name']}: 3-Layer Frame-Break Pop-Out ({pop_pct:.2f}% over gold frame!)")

    # Build 3x2 Showcase Poster
    cw_p, ch_p, pad = 366, 520, 24
    pw = 3 * cw_p + 4 * pad
    ph = 2 * ch_p + 3 * pad + 62
    poster = Image.new("RGB", (pw, ph), (8, 10, 16))
    pd = ImageDraw.Draw(poster)
    f_hdr = ImageFont.truetype(FONT_BOLD, 21)
    hdr = "SHIFTWARD v0.4 — 3D FRAME-BREAK POP-OUT + NANO BANANA 3 SCULPTED FRAMES"
    tw = pd.textlength(hdr, font=f_hdr)
    pd.text(((pw - tw) * 0.5, 18), hdr, fill=(242, 218, 152), font=f_hdr)
    for idx, cim in enumerate(showcase_cards):
        c, r = idx % 3, idx // 3
        poster.paste(cim.resize((cw_p, ch_p), Image.Resampling.LANCZOS), (pad + c * (cw_p + pad), 62 + pad + r * (ch_p + pad)))
    poster.save(MEDIA_DIR / "legends_holo_cards_showcase.png")
    print(f"[SAVED] {MEDIA_DIR / 'legends_holo_cards_showcase.png'}")


if __name__ == "__main__":
    main()
