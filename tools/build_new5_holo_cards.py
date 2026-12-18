#!/usr/bin/env python3
"""
SHIFTWARD v0.4 — Build 5 New Legends (L01–L05) from User-Uploaded Artworks:
1. Extracts clean blank metallic TCG frame kit (neutral obsidian-gold filigree border,
   Cost 1 & 2 gem molds, SR & SSR foil stamps) via git history of master frame geometry.
2. Cleanly keys the 5 white-BG Arknights E2 artworks with OpenCV flood-fill + white-fringe
   color decontamination (preserving interior white clothing while removing white holes/margins).
3. Composites each Legend onto a rich dark elemental eclipse backdrop inside the exact
   832x1248 SHIFTWARD Holo TCG Card frame with 3D break-frame pop-out, GGX + holo foil,
   cosmos starlight bokeh, and 4x supersampled metallic gold serif typography.
4. Synthesizes 4-Plane Physical 2x2 G-Buffer sheets (recessed eclipse sky -> volumetric
   inflated character/dragon -> sculpted gold frame & embossed text -> 3D break-frame pop-out)
   and runs the official BlacksoilShi/banana-relight-card `scripts/process-gbuffer.mjs` CLI!
"""
from __future__ import annotations

import io
import json
import math
import random
import shutil
import subprocess
from pathlib import Path

import cv2
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(r"d:\gamstu\shiftward")
HOLO_DIR = ROOT / "media" / "holo_cards"
REFS_DIR = ROOT / "assets" / "art" / "legends" / "refs"
GODOT_GBUF_DIR = ROOT / "assets" / "art" / "legends" / "gbuffer"
WORK_DIR = ROOT / "assets" / "art" / "legends" / "card_gbuffer_work"
WEB_RELIGHT_DIR = ROOT / "builds" / "web" / "relight"
WEB_CARDS_DIR = ROOT / "builds" / "web" / "holo_cards"
PROCESS_MJS = ROOT / "tools" / "external" / "banana-relight-card" / "scripts" / "process-gbuffer.mjs"

W, H = 832, 1248
CROP_X0, CROP_Y0, CROP_X1, CROP_Y1 = 50, 104, 782, 1143
CW, CH = CROP_X1 - CROP_X0, CROP_Y1 - CROP_Y0  # 732 x 1039

FONT_SERIF_REG = r"C:\Windows\Fonts\pala.ttf"
FONT_SERIF_BOLD = r"C:\Windows\Fonts\palab.ttf"

UPLOAD_DIR = Path(r"C:\Users\admin\.gemini\antigravity\brain\c040baca-d266-43dd-a89f-f3f716776214\.user_uploaded")

ELEMENT_INFO = {
    "PYRO":    {"rgb": (255, 90, 31),   "bg1": (44, 12, 10), "bg2": (12, 6, 8),  "pill_bg": (58, 20, 14), "target_hue": 0.042},
    "VOLT":    {"rgb": (0, 232, 255),   "bg1": (20, 18, 52), "bg2": (8, 8, 18),  "pill_bg": (14, 42, 58), "target_hue": 0.525},
    "CRYO":    {"rgb": (110, 193, 255), "bg1": (12, 32, 54), "bg2": (7, 11, 18), "pill_bg": (16, 40, 66), "target_hue": 0.575},
    "KINETIC": {"rgb": (244, 196, 48),  "bg1": (42, 16, 22), "bg2": (10, 8, 12), "pill_bg": (54, 40, 16), "target_hue": 0.120},
    "CORRODE": {"rgb": (122, 229, 130), "bg1": (14, 38, 28), "bg2": (7, 12, 11), "pill_bg": (16, 52, 30), "target_hue": 0.365},
    "AETHER":  {"rgb": (157, 78, 221),  "bg1": (36, 14, 52), "bg2": (9, 7, 15),  "pill_bg": (42, 20, 64), "target_hue": 0.775},
}

NEW_LEGENDS = [
    {
        "id": "L01",
        "src": UPLOAD_DIR / "media_1797605417561_7aaa6a82.jpg",
        "filename": "L01_kazura_holo_card.png",
        "ref_name": "L01_kazura_ref.png",
        "cost": "1",
        "name": "KAZURA",
        "subtitle": "CRIMSON WYRMBLADE",
        "rarity": "SR",
        "element": "PYRO",
        "slot": "PATH",
        "stats": [("ATK", "195"), ("DEF", "300"), ("BLK", "2")],
        "shift": "SHIFT: ROW",
        "serial": "001/006",
        "bg_tol": 26,
        # Tight masks strictly on detached turnaround insets / top-left knot / signature (NEVER touching dragon!)
        "erase_rects": [(0.0, 0.57, 0.145, 1.0), (0.68, 0.92, 1.0, 1.0), (0.0, 0.0, 0.155, 0.155)],
        # Extra interior pure-white seeds inside the dragon's coils
        "extra_bg_seeds": [
            (0.16, 0.18), (0.85, 0.85), (0.28, 0.85), (0.82, 0.22),
            (0.24, 0.26), (0.20, 0.32), (0.68, 0.21), (0.76, 0.46),
            (0.84, 0.56), (0.62, 0.57), (0.43, 0.58), (0.31, 0.72),
            (0.68, 0.72), (0.14, 0.49), (0.88, 0.36),
        ],
        "protected_body": (0.51, 0.34, 0.11, 0.15),
        "min_hole_frac": 0.00012,
        "hole_strict_tol": 16.0,
        # Card placement (width fraction of 832, center x, center y)
        "fit_w": 775,
        "cx": 424,
        "cy": 618,
        "seed": 101,
    },
    {
        "id": "L02",
        "src": UPLOAD_DIR / "media_1797605384459_d4723140.jpg",
        "filename": "L02_morrigan_holo_card.png",
        "ref_name": "L02_morrigan_ref.png",
        "cost": "2",
        "name": "MORRIGAN",
        "subtitle": "ABYSSAL SOVEREIGN",
        "rarity": "SSR",
        "element": "VOLT",
        "slot": "HIGH",
        "stats": [("ATK", "285"), ("DEF", "190")],
        "shift": "SHIFT: ROW",
        "serial": "002/006",
        "bg_tol": 28,
        "erase_rects": [],
        "extra_bg_seeds": [(0.10, 0.10), (0.90, 0.08), (0.10, 0.88), (0.90, 0.88), (0.34, 0.25)],
        "protected_body": (0.51, 0.44, 0.10, 0.13),
        "min_hole_frac": 0.00009,
        "hole_strict_tol": 20.0,
        "fit_w": 745,
        "cx": 416,
        "cy": 588,
        "seed": 202,
    },
    {
        "id": "L03",
        "src": UPLOAD_DIR / "media_1797605402137_58418615.jpg",
        "filename": "L03_qingling_holo_card.png",
        "ref_name": "L03_qingling_ref.png",
        "cost": "1",
        "name": "QINGLING",
        "subtitle": "JADEFANG GUNNER",
        "rarity": "SR",
        "element": "CORRODE",
        "slot": "HIGH",
        "stats": [("ATK", "175"), ("DEF", "120")],
        "shift": "SHIFT: ROW",
        "serial": "003/006",
        "bg_tol": 24,
        "erase_rects": [],
        "extra_bg_seeds": [(0.05, 0.05), (0.95, 0.05), (0.05, 0.95), (0.95, 0.95), (0.30, 0.24)],
        "protected_body": (0.52, 0.46, 0.14, 0.25),
        "min_hole_frac": 0.00025,
        "hole_strict_tol": 16.0,
        "fit_w": 840,
        "cx": 414,
        "cy": 618,
        "seed": 303,
    },
    {
        "id": "L04",
        "src": UPLOAD_DIR / "media_1797605407873_4bab0aea.jpg",
        "filename": "L04_lingxia_holo_card.png",
        "ref_name": "L04_lingxia_ref.png",
        "cost": "2",
        "name": "LINGXIA",
        "subtitle": "AZURE WYRMSAGE",
        "rarity": "SSR",
        "element": "CRYO",
        "slot": "HIGH",
        "stats": [("ATK", "245"), ("DEF", "210")],
        "shift": "SHIFT: 2X2",
        "serial": "004/006",
        "bg_tol": 24,
        "erase_rects": [],
        "extra_bg_seeds": [(0.04, 0.04), (0.96, 0.04), (0.04, 0.96), (0.96, 0.96), (0.50, 0.28), (0.35, 0.72), (0.76, 0.78)],
        "protected_body": (0.48, 0.46, 0.14, 0.18),
        "fit_w": 845,
        "cx": 418,
        "cy": 615,
        "seed": 404,
    },
    {
        "id": "L05",
        "src": UPLOAD_DIR / "media_1797605392922_555dfc9b.jpg",
        "filename": "L05_rosalyn_holo_card.png",
        "ref_name": "L05_rosalyn_ref.png",
        "cost": "1",
        "name": "ROSALYN",
        "subtitle": "MIRROR KEYMASTER",
        "rarity": "SR",
        "element": "KINETIC",
        "slot": "PATH",
        "stats": [("ATK", "165"), ("DEF", "320"), ("BLK", "2")],
        "shift": "SHIFT: 2X2",
        "serial": "005/006",
        "bg_tol": 24,
        "erase_rects": [],
        "extra_bg_seeds": [(0.04, 0.04), (0.96, 0.04), (0.04, 0.96), (0.96, 0.96)],
        "protected_body": (0.50, 0.52, 0.25, 0.28),
        "fit_w": 810,
        "cx": 416,
        "cy": 620,
        "seed": 505,
    },
]


def load_git_image(commit_path: str) -> np.ndarray:
    """Read an image blob cleanly from git history in memory without restoring deleted files."""
    raw = subprocess.check_output(["git", "-C", str(ROOT), "show", commit_path])
    return np.array(Image.open(io.BytesIO(raw)).convert("RGB"))


def rgb_to_hsv_np(rgb: np.ndarray) -> np.ndarray:
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    maxc = np.maximum(np.maximum(r, g), b)
    minc = np.minimum(np.minimum(r, g), b)
    v = maxc
    deltac = maxc - minc
    s = np.where(maxc > 1e-6, deltac / np.maximum(maxc, 1e-6), 0.0)
    mask = deltac > 1e-6
    rc = np.where(mask, (maxc - r) / np.maximum(deltac, 1e-6), 0.0)
    gc = np.where(mask, (maxc - g) / np.maximum(deltac, 1e-6), 0.0)
    bc = np.where(mask, (maxc - b) / np.maximum(deltac, 1e-6), 0.0)
    h = np.where(r == maxc, bc - gc, np.where(g == maxc, 2.0 + rc - bc, 4.0 + gc - rc))
    h = np.where(mask, (h / 6.0) % 1.0, 0.0)
    return np.stack([h, s, v], axis=-1)


def hsv_to_rgb_np(hsv: np.ndarray) -> np.ndarray:
    h, s, v = hsv[..., 0], hsv[..., 1], hsv[..., 2]
    i = np.floor(h * 6.0).astype(np.int32) % 6
    f = (h * 6.0) - np.floor(h * 6.0)
    p = v * (1.0 - s)
    q = v * (1.0 - s * f)
    t = v * (1.0 - s * (1.0 - f))
    out = np.zeros(hsv.shape, dtype=np.float32)
    out = np.where((i == 0)[..., None], np.stack([v, t, p], axis=-1), out)
    out = np.where((i == 1)[..., None], np.stack([q, v, p], axis=-1), out)
    out = np.where((i == 2)[..., None], np.stack([p, v, t], axis=-1), out)
    out = np.where((i == 3)[..., None], np.stack([p, q, v], axis=-1), out)
    out = np.where((i == 4)[..., None], np.stack([t, p, v], axis=-1), out)
    out = np.where((i == 5)[..., None], np.stack([v, p, q], axis=-1), out)
    return out


def make_poly_mask(poly: list[tuple[float, float]], w: int = W, h: int = H, scale: int = 4) -> np.ndarray:
    im = Image.new("L", (w * scale, h * scale), 0)
    d = ImageDraw.Draw(im)
    d.polygon([(x * scale, y * scale) for x, y in poly], fill=255)
    im = im.resize((w, h), Image.Resampling.LANCZOS)
    return np.array(im, dtype=np.float32) / 255.0


def build_frame_masks() -> dict[str, np.ndarray]:
    inner_rect = make_poly_mask([(95, 163), (737, 163), (737, 1098), (95, 1098)])
    header_glass = make_poly_mask([(194, 173), (703, 173), (727, 210), (703, 248), (194, 248)])
    header_outer = make_poly_mask([(190, 164), (708, 164), (738, 210), (708, 255), (190, 255)])
    header_bevel = np.clip(header_outer - header_glass, 0.0, 1.0)
    bottom_glass = make_poly_mask([(129, 1003), (703, 1003), (729, 1044), (699, 1090), (133, 1090), (103, 1044)])
    bottom_outer = make_poly_mask([(124, 993), (708, 993), (739, 1044), (704, 1099), (128, 1099), (93, 1044)])
    bottom_bevel = np.clip(bottom_outer - bottom_glass, 0.0, 1.0)
    hex_gem = make_poly_mask([(149, 146), (201, 177), (201, 240), (149, 271), (97, 240), (97, 177)])
    hex_crystal = make_poly_mask([(149, 162), (188, 185), (188, 232), (149, 255), (110, 232), (110, 185)])
    outer_frame = np.clip(1.0 - inner_rect, 0.0, 1.0)

    inlay_mask = np.zeros((H, W), dtype=np.float32)
    inlay_mask[115:155, 195:640] = 1.0
    inlay_mask[270:980, 68:95] = 1.0
    inlay_mask[270:980, 736:764] = 1.0
    inlay_mask = cv2.GaussianBlur(inlay_mask, (0, 0), 2.4)

    return {
        "inner_rect": inner_rect,
        "header_glass": header_glass,
        "header_bevel": header_bevel,
        "bottom_glass": bottom_glass,
        "bottom_bevel": bottom_bevel,
        "hex_gem": hex_gem,
        "hex_crystal": hex_crystal,
        "outer_frame": outer_frame,
        "inlay_mask": inlay_mask,
    }


def key_white_background(cfg: dict) -> tuple[np.ndarray, np.ndarray]:
    """
    Studio-grade white/cream background removal for Arknights E2 cutout art:
    - Erases optional turnaround/signature insets
    - Flood-fills connected near-white exterior & specified background pockets
    - Protects hero interior white clothing/skin
    - Unmultiplies white fringe along soft edges so dark obsidian compositing has ZERO white halo!
    """
    im = Image.open(cfg["src"]).convert("RGB")
    rgb = np.array(im, dtype=np.uint8)
    ih, iw, _ = rgb.shape

    # Sample reference exterior paper color from image corners
    paper = np.median(np.array([rgb[2, 2], rgb[2, iw - 3], rgb[ih - 3, 2], rgb[ih - 3, iw - 3]]), axis=0).astype(np.float32)

    # Erase unwanted turnaround insets / signatures by filling with paper color
    work = rgb.copy()
    for (x0f, y0f, x1f, y1f) in cfg["erase_rects"]:
        work[int(y0f * ih):int(y1f * ih), int(x0f * iw):int(x1f * iw)] = paper.astype(np.uint8)

    # For L01 KAZURA: strip the artist's thin grey outer sketch-box lines BEFORE flood-filling!
    # The sketch box sits along ~y=9.5%, ~y=91.5%, ~x=13.5%, ~x=92.5% as thin neutral-grey strokes.
    if cfg["id"] == "L01":
        d_pre = np.linalg.norm(work.astype(np.float32) - paper[None, None, :], axis=2)
        s_pre = (work.max(axis=2).astype(np.float32) - work.min(axis=2).astype(np.float32))
        fg_pre = ((d_pre >= 18.0) | (s_pre >= 20.0)).astype(np.uint8)
        # Thin strokes vanish under 5x5 morphological opening
        thick_fg = cv2.morphologyEx(fg_pre, cv2.MORPH_OPEN, np.ones((5, 5), np.uint8))
        thin_grey = (fg_pre > 0) & (thick_fg == 0) & (s_pre < 22.0) & (d_pre < 195.0)
        # Restrict sketch-box stripping to the 4 outer border bands where the pencil square runs
        yy_b, xx_b = np.mgrid[0:ih, 0:iw]
        in_sketch_band = (
            ((yy_b >= int(0.08 * ih)) & (yy_b <= int(0.115 * ih))) |
            ((yy_b >= int(0.895 * ih)) & (yy_b <= int(0.955 * ih)) & (xx_b >= int(0.36 * iw))) |
            ((xx_b >= int(0.115 * iw)) & (xx_b <= int(0.155 * iw)) & (yy_b <= int(0.35 * ih))) |
            ((xx_b >= int(0.905 * iw)) & (xx_b <= int(0.950 * iw)))
        )
        work[thin_grey & in_sketch_band] = paper.astype(np.uint8)
        # Also cleanly erase the thin horizontal bottom pencil line under the tail (y>0.905, x>0.41)
        bot_band = (yy_b >= int(0.902 * ih)) & (xx_b >= int(0.41 * iw))
        work[bot_band & (s_pre < 26.0)] = paper.astype(np.uint8)
        # And erase any tiny detached turnaround/knot/signature islands strictly on the far bottom-left (x<0.165, y>0.55)
        d_pre2 = np.linalg.norm(work.astype(np.float32) - paper[None, None, :], axis=2)
        fg_pre2 = (d_pre2 >= 20.0).astype(np.uint8)
        n_cc, cc_map, cc_stats, _ = cv2.connectedComponentsWithStats(fg_pre2, connectivity=8)
        largest_lbl = 1 + int(np.argmax(cc_stats[1:, cv2.CC_STAT_AREA])) if n_cc > 1 else 0
        for cid in range(1, n_cc):
            if cid == largest_lbl:
                continue
            cx_b = cc_stats[cid, cv2.CC_STAT_LEFT] + cc_stats[cid, cv2.CC_STAT_WIDTH] * 0.5
            cy_b = cc_stats[cid, cv2.CC_STAT_TOP] + cc_stats[cid, cv2.CC_STAT_HEIGHT] * 0.5
            area_b = cc_stats[cid, cv2.CC_STAT_AREA]
            if (cx_b < 0.17 * iw and cy_b > 0.54 * ih) or (cy_b > 0.90 * ih) or (cx_b > 0.90 * iw and area_b < 800) or area_b < 140:
                work[cc_map == cid] = paper.astype(np.uint8)

    # Distance from exterior paper color + low saturation check
    dist_paper = np.linalg.norm(work.astype(np.float32) - paper[None, None, :], axis=2)
    sat = (work.max(axis=2).astype(np.float32) - work.min(axis=2).astype(np.float32))
    tol = float(cfg["bg_tol"])

    # Candidate background pixels: very close to exterior paper color & low chroma
    bg_cand = ((dist_paper < tol) & (sat < 26.0)).astype(np.uint8)

    # Protected central hero body oval (never punch background flood into white robe/face!)
    px, py, rx, ry = cfg["protected_body"]
    yy, xx = np.mgrid[0:ih, 0:iw].astype(np.float32)
    prot = (((xx / iw - px) / rx) ** 2 + ((yy / ih - py) / ry) ** 2) < 1.0
    bg_cand[prot] = 0

    # Connected components of bg_cand -> mark exterior border-touching components + extra seeds as BG!
    num_lbl, lbl_map = cv2.connectedComponents(bg_cand, connectivity=4)
    bg_labels = set()
    # All border pixels
    bg_labels.update(np.unique(lbl_map[0, :]).tolist())
    bg_labels.update(np.unique(lbl_map[-1, :]).tolist())
    bg_labels.update(np.unique(lbl_map[:, 0]).tolist())
    bg_labels.update(np.unique(lbl_map[:, -1]).tolist())
    for sx_f, sy_f in cfg["extra_bg_seeds"]:
        sx, sy = int(np.clip(sx_f * iw, 0, iw - 1)), int(np.clip(sy_f * ih, 0, ih - 1))
        # Search tiny 11x11 neighborhood around seed for a bg component
        patch = lbl_map[max(0, sy - 5):min(ih, sy + 6), max(0, sx - 5):min(iw, sx + 6)]
        for lval in np.unique(patch):
            if lval > 0:
                bg_labels.add(int(lval))
    bg_labels.discard(0)

    is_bg = np.isin(lbl_map, list(bg_labels))

    # Also catch trapped pure-white negative-space holes inside dragon coils / cape rips!
    hole_frac = float(cfg.get("min_hole_frac", 0.0018))
    hole_tol = float(cfg.get("hole_strict_tol", tol))
    min_hole_px = max(45, int(ih * iw * hole_frac))
    strict_bg_cand = ((dist_paper < hole_tol) & (sat < 16.0)).astype(np.uint8)
    strict_bg_cand[prot] = 0
    n_sh, sh_lbl, sh_stats, _ = cv2.connectedComponentsWithStats(strict_bg_cand, connectivity=4)
    for lval in range(1, n_sh):
        if sh_stats[lval, cv2.CC_STAT_AREA] >= min_hole_px:
            # Verify the pocket's median color is genuinely pure paper white (not cream belly or pale blue cloud!)
            pmask = (sh_lbl == lval)
            if float(np.median(dist_paper[pmask])) < hole_tol * 0.72:
                is_bg |= pmask
    # Slightly dilate interior holes by 1px to eat crisp white anti-aliasing outline inside cutouts
    if cfg["id"] in ("L01", "L02"):
        is_bg_u8 = is_bg.astype(np.uint8)
        # Keep protected hero body untouched
        dil = cv2.dilate(is_bg_u8, np.ones((3, 3), np.uint8), iterations=1).astype(bool)
        is_bg = is_bg | (dil & (dist_paper < tol * 1.45) & (sat < 26.0) & (~prot))

    # Build crisp soft foreground alpha matte with anti-aliased transition band around BG boundary
    fg_bin = (~is_bg).astype(np.uint8)
    dist_inside = cv2.distanceTransform(fg_bin, cv2.DIST_L2, 5)
    # Soft matte along 2.5px rim where white paper blends into ink/colors
    rim_zone = (dist_inside > 0.0) & (dist_inside < 3.2)
    alpha = fg_bin.astype(np.float32)
    # In the immediate 2.5px rim, derive fractional alpha from how far color is from white paper!
    rim_alpha = np.clip((dist_paper - tol * 0.55) / (tol * 1.65), 0.0, 1.0)
    alpha = np.where(rim_zone, np.minimum(alpha, rim_alpha + (dist_inside / 3.2) * 0.55), alpha)
    alpha = np.clip(alpha, 0.0, 1.0)
    alpha = cv2.GaussianBlur(alpha, (3, 3), 0.65)
    alpha[is_bg] = 0.0

    # Color decontamination (unmultiply white fringe near edge so ZERO pale halo shows on dark obsidian!)
    rgb_f = work.astype(np.float32)
    edge_band = (alpha > 0.02) & (alpha < 0.96)
    a_safe = np.maximum(alpha, 0.18)
    decontam = np.clip((rgb_f - (1.0 - alpha[..., None]) * paper[None, None, :]) / a_safe[..., None], 0.0, 255.0)
    # Blend decontaminated RGB smoothly on edge pixels
    rgb_clean = np.where(edge_band[..., None], decontam * 0.80 + rgb_f * 0.20, rgb_f)

    # Subtle contrast boost for rich dark-fantasy card pop
    rgb_clean = np.clip((rgb_clean - 128.0) * 1.06 + 128.0, 0.0, 255.0)
    return rgb_clean.astype(np.uint8), (alpha * 255.0).astype(np.uint8)


def paint_dark_elemental_backdrop(element: str, seed: int) -> np.ndarray:
    """Paint a rich dark-fantasy obsidian-eclipse studio backdrop matching L06 VESPERA."""
    el = ELEMENT_INFO[element]
    rng = np.random.default_rng(seed)
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    cx, cy = W * 0.50, H * 0.44
    r = np.sqrt(((xx - cx) / 360.0) ** 2 + ((yy - cy) / 480.0) ** 2)

    bg1 = np.array(el["bg1"], dtype=np.float32)
    bg2 = np.array(el["bg2"], dtype=np.float32)
    el_rgb = np.array(el["rgb"], dtype=np.float32)

    # Deep atmospheric radial gradient
    w_rad = np.exp(-r * r * 1.35)
    bg = bg2[None, None, :] * (1.0 - w_rad[..., None]) + bg1[None, None, :] * w_rad[..., None]

    # Subtle ethereal dark-eclipse corona ring behind hero head/shoulders (matches Vespera dark-fantasy aesthetic!)
    r_ring = np.hypot((xx - cx) / 195.0, (yy - (cy - 30.0)) / 195.0)
    corona = np.exp(-((r_ring - 1.0) ** 2) / 0.032) * 0.42
    bg += el_rgb[None, None, :] * corona[..., None] * 0.55

    # Soft wispy obsidian-colored atmospheric nebula smoke (multi-octave blurred noise)
    n1 = cv2.resize(rng.random((24, 16), dtype=np.float32), (W, H), interpolation=cv2.INTER_CUBIC)
    n2 = cv2.resize(rng.random((64, 42), dtype=np.float32), (W, H), interpolation=cv2.INTER_CUBIC)
    smoke = np.clip((n1 * 0.65 + n2 * 0.35 - 0.35) * 1.8, 0.0, 1.0) * w_rad
    bg += el_rgb[None, None, :] * smoke[..., None] * 0.16

    # Subtle diagonal ink-brush speed-lines + glowing elemental embers/sparks
    r_py = random.Random(seed + 77)
    for _ in range(58):
        sx = r_py.randint(95, 735)
        sy = r_py.randint(250, 1020)
        rad = r_py.uniform(1.2, 3.8)
        bright = r_py.uniform(0.35, 0.95)
        col = el_rgb * 0.72 + 70.0 if r_py.random() < 0.7 else np.array([255.0, 245.0, 222.0])
        ri = int(math.ceil(rad * 4))
        x0, x1 = max(0, sx - ri), min(W, sx + ri + 1)
        y0, y1 = max(0, sy - ri), min(H, sy + ri + 1)
        gy, gx = np.mgrid[y0:y1, x0:x1].astype(np.float32)
        d2 = (gx - sx) ** 2 + (gy - sy) ** 2
        glow = np.exp(-d2 / (rad * rad * 1.1)) * bright * 0.65
        bg[y0:y1, x0:x1] += glow[..., None] * col[None, None, :]

    return np.clip(bg, 0, 255).astype(np.uint8)


def extract_clean_element_frame(
    median_frame: np.ndarray,
    donor_top_map: dict[str, np.ndarray],
    element: str,
    masks: dict[str, np.ndarray],
) -> np.ndarray:
    med = median_frame.astype(np.float32)
    out = med.copy()
    med_hsv = rgb_to_hsv_np(med / 255.0)
    is_gold = (med_hsv[..., 0] >= 0.06) & (med_hsv[..., 0] <= 0.16) & (med_hsv[..., 1] > 0.28)
    inlay_glow = masks["inlay_mask"] * np.clip((med_hsv[..., 2] - 0.36) / 0.42, 0.0, 1.0) * (~is_gold).astype(np.float32)

    target_hsv = med_hsv.copy()
    target_hsv[..., 0] = ELEMENT_INFO[element]["target_hue"]
    core_whiteness = np.clip((med_hsv[..., 2] - 0.78) / 0.22, 0.0, 1.0)
    target_hsv[..., 1] = np.clip(0.84 * (1.0 - 0.55 * core_whiteness), 0.18, 0.94)
    target_hsv[..., 2] = np.clip(med_hsv[..., 2] * 1.12, 0.0, 1.0)
    tinted = hsv_to_rgb_np(target_hsv) * 255.0
    out = out * (1.0 - inlay_glow[..., None]) + tinted * inlay_glow[..., None]

    # Blend clean top horizontal bar from matching element donor
    if element in donor_top_map:
        top_blend = np.zeros((H, W), dtype=np.float32)
        top_blend[112:163, 190:645] = 1.0
        top_blend = cv2.GaussianBlur(top_blend, (0, 0), 2.0)
        out = out * (1.0 - top_blend[..., None]) + donor_top_map[element].astype(np.float32) * top_blend[..., None]

    return np.clip(out, 0, 255).astype(np.uint8)


def build_cost_gem(gem_donors: dict[tuple[str, str], np.ndarray], cost: str, element: str, masks: dict[str, np.ndarray]) -> tuple[np.ndarray, np.ndarray]:
    if (cost, element) in gem_donors:
        return gem_donors[(cost, element)].copy(), masks["hex_gem"]
    donor_key = ("2", "KINETIC") if cost == "2" else ("1", "CRYO")
    src = gem_donors[donor_key].astype(np.float32)
    hsv = rgb_to_hsv_np(src / 255.0)
    in_crys = masks["hex_crystal"]
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    num_dist = ((xx - 149.0) / 24.0) ** 2 + ((yy - 207.0) / 31.0) ** 2
    in_num_zone = np.clip(1.0 - np.clip((num_dist - 0.85) / 0.45, 0.0, 1.0), 0.0, 1.0)
    is_numeral = in_num_zone * np.clip((hsv[..., 2] - 0.62) / 0.20, 0.0, 1.0) * np.clip((0.38 - hsv[..., 1]) / 0.22, 0.0, 1.0)
    shift_w = cv2.GaussianBlur(np.clip(in_crys * (1.0 - is_numeral), 0.0, 1.0), (0, 0), 1.0) * in_crys

    new_hsv = hsv.copy()
    target_h = ELEMENT_INFO[element]["target_hue"]
    base_h = 0.11 if cost == "2" else 0.57
    delta_h = (hsv[..., 0] - base_h + 0.5) % 1.0 - 0.5
    new_hsv[..., 0] = (target_h + delta_h * 0.35) % 1.0
    new_hsv[..., 1] = np.clip(hsv[..., 1] * 1.18 + 0.12, 0.0, 0.96)
    new_hsv[..., 2] = np.clip(hsv[..., 2] * 1.03, 0.0, 1.0)
    recolored = hsv_to_rgb_np(new_hsv) * 255.0
    out = src * (1.0 - shift_w[..., None]) + recolored * shift_w[..., None]
    return np.clip(out, 0, 255).astype(np.uint8), masks["hex_gem"]


def extract_rarity_stamp(stamp_donors: dict[str, np.ndarray], rarity: str) -> tuple[np.ndarray, np.ndarray, tuple[int, int]]:
    donor = stamp_donors[rarity]
    if rarity == "SSR":
        x0, y0, x1, y1 = 602, 180, 706, 240
    elif rarity == "SR":
        x0, y0, x1, y1 = 632, 180, 706, 240
    else:
        x0, y0, x1, y1 = 656, 180, 706, 240
    patch = donor[y0:y1, x0:x1].astype(np.float32)
    bg = np.median(np.concatenate([patch[:5, :, :], patch[-5:, :, :]], axis=0), axis=(0, 1))
    diff = np.linalg.norm(patch - bg[None, None, :], axis=2)
    alpha = np.clip((diff - 26.0) / 42.0, 0.0, 1.0)
    alpha_clean = cv2.GaussianBlur(alpha, (3, 3), 0.5)
    alpha = np.clip(np.where(alpha > 0.12, alpha, alpha_clean * 0.5), 0.0, 1.0)
    return patch.astype(np.uint8), alpha, (x0, y0)


def render_metallic_text(
    text: str,
    font_path: str,
    font_size: int,
    top_rgb=(255, 248, 228),
    mid_rgb=(238, 212, 162),
    bot_rgb=(190, 152, 92),
    tracking: float = 0.0,
    scale: int = 4,
) -> Image.Image:
    font = ImageFont.truetype(font_path, font_size * scale)
    advances = [font.getlength(ch) + tracking * scale for ch in text]
    total_w = int(math.ceil(sum(advances))) + 24 * scale
    ascent, descent = font.getmetrics()
    total_h = (ascent + descent) + 16 * scale
    mask = Image.new("L", (total_w, total_h), 0)
    d = ImageDraw.Draw(mask)
    cx, cy = 10 * scale, 6 * scale
    for ch, adv in zip(text, advances):
        d.text((cx, cy), ch, font=font, fill=255)
        cx += adv
    m_arr = np.array(mask, dtype=np.float32) / 255.0
    ys, xs = np.where(m_arr > 0.05)
    if len(ys) == 0:
        return Image.new("RGBA", (10, 10), (0, 0, 0, 0))
    y_min, y_max, x_min, x_max = int(ys.min()), int(ys.max()), int(xs.min()), int(xs.max())
    t = np.clip((np.arange(total_h, dtype=np.float32) - y_min) / max(1.0, float(y_max - y_min)), 0.0, 1.0)
    top_c, mid_c, bot_c = np.array(top_rgb, np.float32), np.array(mid_rgb, np.float32), np.array(bot_rgb, np.float32)
    c_row = np.where(
        t[:, None] < 0.55,
        top_c[None, :] * (1.0 - t[:, None] / 0.55) + mid_c[None, :] * (t[:, None] / 0.55),
        mid_c[None, :] * (1.0 - (t[:, None] - 0.55) / 0.45) + bot_c[None, :] * ((t[:, None] - 0.55) / 0.45),
    )
    grad = np.broadcast_to(c_row[:, None, :], (total_h, total_w, 3)).copy()
    sh_mask = Image.new("L", (total_w, total_h), 0)
    sh_mask.paste(mask, (int(1.6 * scale), int(2.2 * scale)))
    sh_mask = sh_mask.filter(ImageFilter.GaussianBlur(1.4 * scale))
    sh_arr = (np.array(sh_mask, dtype=np.float32) / 255.0) * 0.85
    out_a = np.clip(m_arr + sh_arr * (1.0 - m_arr), 0.0, 1.0)
    out_rgb = np.where(
        out_a[..., None] > 1e-5,
        (grad * m_arr[..., None] + 6.0 * sh_arr[..., None] * (1.0 - m_arr[..., None])) / np.maximum(out_a[..., None], 1e-5),
        0.0,
    )
    rgba_hi = np.dstack([np.clip(out_rgb, 0, 255), np.clip(out_a * 255.0, 0, 255)]).astype(np.uint8)
    pad = 4 * scale
    crop = Image.fromarray(rgba_hi, "RGBA").crop((
        max(0, x_min - pad), max(0, y_min - pad),
        min(total_w, x_max + pad + int(3 * scale)), min(total_h, y_max + pad + int(3 * scale)),
    ))
    return crop.resize((max(1, crop.width // scale), max(1, crop.height // scale)), Image.Resampling.LANCZOS)


def draw_sub_pill(canvas: Image.Image, label: str, element: str) -> None:
    scale = 4
    el = ELEMENT_INFO[element]
    txt_img = render_metallic_text(
        label, FONT_SERIF_REG, font_size=19,
        top_rgb=(252, 248, 238), mid_rgb=(234, 224, 202), bot_rgb=(205, 190, 160), tracking=0.8,
    )
    pill_w = max(186, txt_img.width + 44)
    pill_h = 35
    x0, y0 = 197, 257
    layer = Image.new("RGBA", (pill_w * scale + 24, pill_h * scale + 24), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    ox, oy, ch, pw, ph = 12, 12, 11 * scale, pill_w * scale, pill_h * scale
    outer_poly = [
        (ox + ch, oy), (ox + pw - ch, oy), (ox + pw, oy + ph // 2),
        (ox + pw - ch, oy + ph), (ox + ch, oy + ph), (ox, oy + ph // 2),
    ]
    sh_layer = Image.new("RGBA", layer.size, (0, 0, 0, 0))
    ImageDraw.Draw(sh_layer).polygon([(x, y + 6) for x, y in outer_poly], fill=(0, 0, 0, 180))
    sh_layer = sh_layer.filter(ImageFilter.GaussianBlur(8))
    d.polygon(outer_poly, fill=(178, 146, 94, 245))
    ins = 2.6 * scale
    inner_poly = [
        (ox + ch + ins * 0.5, oy + ins), (ox + pw - ch - ins * 0.5, oy + ins),
        (ox + pw - ins * 1.2, oy + ph // 2), (ox + pw - ch - ins * 0.5, oy + ph - ins),
        (ox + ch + ins * 0.5, oy + ph - ins), (ox + ins * 1.2, oy + ph // 2),
    ]
    bg, er = el["pill_bg"], el["rgb"]
    d.polygon(inner_poly, fill=(bg[0], bg[1], bg[2], 232))
    d.line(inner_poly + [inner_poly[0]], fill=(er[0], er[1], er[2], 145), width=int(1.4 * scale))
    pill_1x = Image.alpha_composite(sh_layer, layer).resize(
        ((pill_w * scale + 24) // scale, (pill_h * scale + 24) // scale), Image.Resampling.LANCZOS
    )
    canvas.alpha_composite(pill_1x, (x0 - 3, y0 - 3))
    canvas.alpha_composite(txt_img, (x0 + (pill_w - txt_img.width) // 2, y0 + (pill_h - txt_img.height) // 2))


def height_to_normal_opengl(height_01: np.ndarray, strength: float = 4.6) -> np.ndarray:
    p = np.pad(height_01.astype(np.float32), 1, mode="edge")
    dx = ((-p[:-2, :-2] + p[:-2, 2:]) + 2.0 * (-p[1:-1, :-2] + p[1:-1, 2:]) + (-p[2:, :-2] + p[2:, 2:])) * 0.125
    dy = ((-p[:-2, :-2] - 2.0 * p[:-2, 1:-1] - p[:-2, 2:]) + (p[2:, :-2] + 2.0 * p[2:, 1:-1] + p[2:, 2:])) * 0.125
    nx = -dx * strength
    ny = dy * strength
    nz = np.ones_like(nx, dtype=np.float32)
    inv_l = 1.0 / np.sqrt(nx * nx + ny * ny + nz * nz + 1e-8)
    rgb = np.stack([(nx * inv_l * 0.5 + 0.5) * 255.0, (ny * inv_l * 0.5 + 0.5) * 255.0, (nz * inv_l * 0.5 + 0.5) * 255.0], axis=-1)
    return np.clip(rgb, 0, 255).astype(np.uint8)


def build_slab_masks() -> dict[str, np.ndarray]:
    def slab_poly(pts):
        return make_poly_mask([(x - CROP_X0, y - CROP_Y0) for x, y in pts], w=CW, h=CH, scale=2)
    inner_art = slab_poly([(96, 164), (736, 164), (736, 1098), (96, 1098)])
    header_box = slab_poly([(190, 164), (708, 164), (738, 210), (708, 255), (190, 255)])
    header_glass = slab_poly([(196, 174), (702, 174), (726, 210), (702, 247), (196, 247)])
    bottom_box = slab_poly([(124, 993), (708, 993), (739, 1044), (704, 1099), (128, 1099), (93, 1044)])
    bottom_glass = slab_poly([(130, 1004), (702, 1004), (728, 1044), (698, 1089), (134, 1089), (104, 1044)])
    hex_gem = slab_poly([(149, 146), (201, 177), (201, 240), (149, 271), (97, 240), (97, 177)])
    sub_pill = slab_poly([(195, 256), (430, 256), (442, 275), (430, 294), (195, 294), (183, 275)])
    frame_struct = np.clip(
        (1.0 - inner_art) + np.clip(header_box - header_glass, 0.0, 1.0) + np.clip(bottom_box - bottom_glass, 0.0, 1.0) + hex_gem + sub_pill,
        0.0, 1.0,
    )
    ui_glass = np.clip(header_glass + bottom_glass, 0.0, 1.0)
    return {"inner_art": inner_art, "frame_struct": frame_struct, "ui_glass": ui_glass, "hex_gem": hex_gem}


def main() -> None:
    HOLO_DIR.mkdir(parents=True, exist_ok=True)
    REFS_DIR.mkdir(parents=True, exist_ok=True)
    GODOT_GBUF_DIR.mkdir(parents=True, exist_ok=True)
    WORK_DIR.mkdir(parents=True, exist_ok=True)
    WEB_RELIGHT_DIR.mkdir(parents=True, exist_ok=True)
    WEB_CARDS_DIR.mkdir(parents=True, exist_ok=True)

    # Extract clean blank metallic TCG frame template in memory from git commit bf88cc7 (never restores deleted Legends!)
    donor_commits = [
        "bf88cc7:media/holo_cards/L01_ignisia_holo_card.png",
        "bf88cc7:media/holo_cards/L02_voltair_holo_card.png",
        "bf88cc7:media/holo_cards/L03_glacielle_holo_card.png",
        "bf88cc7:media/holo_cards/L04_kronos_holo_card.png",
        "bf88cc7:media/holo_cards/L05_orrik_holo_card.png",
        "bf88cc7:media/holo_cards/L06_vespera_holo_card.png",
        "bf88cc7:media/holo_cards/L08_sylvara_holo_card.png",
    ]
    donors = [load_git_image(cp) for cp in donor_commits]
    median_frame = np.median(np.stack(donors, axis=0), axis=0).astype(np.uint8)
    donor_top_map = {
        "PYRO": donors[0],
        "VOLT": donors[1],
        "CRYO": donors[2],
        "KINETIC": donors[3],
        "AETHER": donors[5],
        "CORRODE": donors[6],
    }
    gem_donors = {
        ("1", "PYRO"): donors[0],
        ("1", "VOLT"): donors[1],
        ("1", "CRYO"): donors[2],
        ("2", "KINETIC"): donors[3],
        ("1", "KINETIC"): donors[4],
        ("2", "AETHER"): donors[5],
        ("1", "CORRODE"): donors[6],
    }
    stamp_donors = {"R": donors[0], "SR": donors[3], "SSR": donors[5]}

    masks = build_frame_masks()
    slab_masks = build_slab_masks()
    yy_s, xx_s = np.mgrid[0:CH, 0:CW].astype(np.float32)
    gem_r = np.hypot((xx_s - (149.0 - CROP_X0)) / 48.0, (yy_s - (208.0 - CROP_Y0)) / 56.0)
    gem_dome = np.clip(1.0 - gem_r * gem_r, 0.0, 1.0) * slab_masks["hex_gem"]

    for cfg in NEW_LEGENDS:
        lid = cfg["id"]
        element = cfg["element"]
        rarity = cfg["rarity"]

        # 1. Key uploaded artwork cleanly off white paper
        fg_rgb, fg_a_u8 = key_white_background(cfg)
        sh_orig, sw_orig = fg_a_u8.shape

        # Scale & place keyed foreground cleanly onto 832x1248 card canvas
        scale_f = float(cfg["fit_w"]) / float(sw_orig)
        nw, nh = int(round(sw_orig * scale_f)), int(round(sh_orig * scale_f))
        fg_rgb_rs = np.array(Image.fromarray(fg_rgb).resize((nw, nh), Image.Resampling.LANCZOS), dtype=np.float32)
        fg_a_rs = np.array(Image.fromarray(fg_a_u8).resize((nw, nh), Image.Resampling.LANCZOS), dtype=np.float32) / 255.0

        placed_rgb = np.zeros((H, W, 3), dtype=np.float32)
        placed_a = np.zeros((H, W), dtype=np.float32)
        ox = int(cfg["cx"] - nw // 2)
        oy = int(cfg["cy"] - nh // 2)
        dx0, dy0 = max(0, ox), max(0, oy)
        dx1, dy1 = min(W, ox + nw), min(H, oy + nh)
        sx0, sy0 = dx0 - ox, dy0 - oy
        sx1, sy1 = sx0 + (dx1 - dx0), sy0 + (dy1 - dy0)
        placed_rgb[dy0:dy1, dx0:dx1] = fg_rgb_rs[sy0:sy1, sx0:sx1]
        placed_a[dy0:dy1, dx0:dx1] = fg_a_rs[sy0:sy1, sx0:sx1]

        # 2. Composite onto dark elemental collector backdrop -> save official ref portrait!
        backdrop = paint_dark_elemental_backdrop(element, cfg["seed"]).astype(np.float32)
        # Subtle elemental back-rim glow behind keyed character silhouette
        sil_glow = cv2.GaussianBlur(placed_a, (0, 0), 16.0) * (1.0 - placed_a * 0.7)
        el_rgb = np.array(ELEMENT_INFO[element]["rgb"], dtype=np.float32)
        backdrop = np.clip(backdrop + el_rgb[None, None, :] * sil_glow[..., None] * 0.34, 0, 255)

        full_art = backdrop * (1.0 - placed_a[..., None]) + placed_rgb * placed_a[..., None]
        full_art_u8 = np.clip(full_art, 0, 255).astype(np.uint8)
        Image.fromarray(full_art_u8).save(REFS_DIR / cfg["ref_name"])

        # 3. Synthesize smooth volumetric 3D depth + normal for the keyed character/dragon!
        fg_bin = (placed_a > 0.35).astype(np.uint8)
        dt = cv2.distanceTransform(fg_bin, cv2.DIST_L2, 5)
        dt_norm = np.clip(dt / max(18.0, float(np.percentile(dt[dt > 0], 92) if np.any(dt > 0) else 40.0)), 0.0, 1.0)
        # Smooth dome-like volumetric inflation + central hero proximity boost
        yy_f, xx_f = np.mgrid[0:H, 0:W].astype(np.float32)
        center_prox = np.exp(-(((xx_f - W * 0.5) / 260.0) ** 2 + ((yy_f - H * 0.48) / 360.0) ** 2))
        art_luma = (0.299 * full_art[..., 0] + 0.587 * full_art[..., 1] + 0.114 * full_art[..., 2]) / 255.0
        vol_h = cv2.GaussianBlur(np.sqrt(dt_norm) * 0.62 + center_prox * 0.28 + art_luma * 0.10, (0, 0), 4.5)
        vol_h = np.clip(vol_h, 0.0, 1.0)

        # Character tangent-space normal: blend broad smooth volumetric slope + crisp sculpted anime micro-detail!
        n_broad = height_to_normal_opengl(vol_h * placed_a, strength=6.5).astype(np.float32)
        luma_fine = cv2.GaussianBlur(art_luma, (0, 0), 0.9)
        n_fine = height_to_normal_opengl(luma_fine, strength=3.2).astype(np.float32)
        char_norm = np.clip(n_broad * 0.62 + n_fine * 0.38, 0, 255)

        # 4. Build luxury 832x1248 SHIFTWARD Holo TCG Card!
        elem_frame = extract_clean_element_frame(median_frame, donor_top_map, element, masks)
        if rarity == "SSR":
            card_sil = (median_frame.max(axis=2) > 20).astype(np.float32)
            bezel_band = np.zeros((H, W), dtype=np.float32)
            bezel_band[104:1143, 50:781] = 1.0
            bezel_band[116:1131, 64:767] = 0.0
            bezel_band *= card_sil
            ph = ((xx_f / W) * 1.45 + (yy_f / H) * 0.95) % 1.0
            rb = hsv_to_rgb_np(np.stack([ph, np.full_like(ph, 0.82), np.ones_like(ph)], axis=-1)) * 255.0
            elem_frame = np.clip(elem_frame.astype(np.float32) + rb * bezel_band[..., None] * 0.16, 0, 255).astype(np.uint8)

        # Composite artwork -> smoked obsidian header/stat glass -> outer filigree frame
        comp = full_art.copy()
        glass_diag = np.exp(-((((xx_f / W) * 0.85 + (yy_f / H) * 0.35) - 0.56) ** 2) / 0.008) * 32.0
        glass_diag2 = np.exp(-((((xx_f / W) * 0.85 + (yy_f / H) * 0.35) - 0.72) ** 2) / 0.006) * 26.0
        for g_key in ("header_glass", "bottom_glass"):
            gm = masks[g_key][..., None]
            dark_glass = comp * 0.24 + np.array([12.0, 15.0, 22.0])[None, None, :] * 0.76
            dark_glass = np.clip(dark_glass + (glass_diag if g_key == "header_glass" else glass_diag2)[..., None], 0, 255)
            comp = comp * (1.0 - gm) + dark_glass * gm

        frame_alpha = np.clip(masks["outer_frame"] + masks["header_bevel"] + masks["bottom_bevel"], 0.0, 1.0)[..., None]
        comp = comp * (1.0 - frame_alpha) + elem_frame.astype(np.float32) * frame_alpha

        # TRUE 3D BREAK-FRAME POP-OUT (keyed character/dragon edges bursting over left/right borders & bottom stat bevel!)
        bf_zone = np.zeros((H, W), dtype=np.float32)
        bf_zone[292:1008, 44:108] = 1.0
        bf_zone[292:1008, 724:788] = 1.0
        bf_zone[974:1010, 95:737] = 1.0
        bf_zone = cv2.GaussianBlur(bf_zone, (0, 0), 3.5)
        # Keep strictly inside outer card silhouette with subtle bleed allowed up to x=44..788
        bf_alpha = np.clip(placed_a * bf_zone, 0.0, 1.0)

        # Grounded drop shadow cast by break-frame dragon/weapon onto gold border behind it
        sh_bf = np.zeros((H, W), dtype=np.float32)
        sh_bf[6:, 5:] = bf_alpha[:-6, :-5]
        sh_bf = cv2.GaussianBlur(sh_bf, (0, 0), 4.5) * frame_alpha[..., 0] * 0.62
        comp = comp * (1.0 - sh_bf[..., None])
        comp = comp * (1.0 - bf_alpha[..., None]) + placed_rgb * bf_alpha[..., None]

        # Cost Gem + Rarity Stamp
        gem_rgb, gem_a = build_cost_gem(gem_donors, cfg["cost"], element, masks)
        comp = comp * (1.0 - gem_a[..., None]) + gem_rgb.astype(np.float32) * gem_a[..., None]

        st_rgb, st_a, (sx_r, sy_r) = extract_rarity_stamp(stamp_donors, rarity)
        sh_h, sh_w = st_a.shape
        roi = comp[sy_r:sy_r + sh_h, sx_r:sx_r + sh_w]
        comp[sy_r:sy_r + sh_h, sx_r:sx_r + sh_w] = roi * (1.0 - st_a[..., None]) + st_rgb.astype(np.float32) * st_a[..., None]

        # Crisp 4x Supersampled Metallic Gold Serif Typography + Sub-Pill
        canvas = Image.fromarray(np.clip(comp, 0, 255).astype(np.uint8), "RGB").convert("RGBA")
        title_img = render_metallic_text(cfg["name"], FONT_SERIF_REG, font_size=39, tracking=1.4)
        sub_img = render_metallic_text(
            cfg["subtitle"], FONT_SERIF_REG, font_size=18,
            top_rgb=(245, 232, 200), mid_rgb=(218, 194, 146), bot_rgb=(176, 146, 98), tracking=1.1,
        )
        canvas.alpha_composite(title_img, (220, 182))
        canvas.alpha_composite(sub_img, (221, 222))
        draw_sub_pill(canvas, f"{element} • {cfg['slot']}", element)

        stats = cfg["stats"]
        is_three = len(stats) == 3
        lbl_sz, val_sz = (33, 44) if is_three else (36, 48)
        parts = []
        for idx, (k, v) in enumerate(stats):
            if idx > 0:
                parts.append(("pipe", render_metallic_text("|", FONT_SERIF_REG, font_size=lbl_sz + 4, top_rgb=(215, 186, 130), mid_rgb=(176, 146, 94), bot_rgb=(130, 104, 62))))
            parts.append(("key", render_metallic_text(k, FONT_SERIF_REG, font_size=lbl_sz, tracking=0.6)))
            parts.append(("val", render_metallic_text(v, FONT_SERIF_BOLD, font_size=val_sz, tracking=0.5)))
        gap_kv, gap_pipe = (10, 18) if is_three else (13, 24)
        total_w = sum(p[1].width for p in parts) + sum(
            gap_kv if (parts[i][0] == "key" and parts[i + 1][0] == "val") else gap_pipe
            for i in range(len(parts) - 1)
        )
        cur_x, base_y = 416 - total_w // 2, 1049
        for i, (kind, im_p) in enumerate(parts):
            py_t = base_y - im_p.height + (4 if kind == "pipe" else (1 if kind == "key" else 3))
            canvas.alpha_composite(im_p, (cur_x, py_t))
            cur_x += im_p.width
            if i < len(parts) - 1:
                cur_x += gap_kv if (kind == "key" and parts[i + 1][0] == "val") else gap_pipe

        ImageDraw.Draw(canvas).line([(125, 1060), (707, 1060)], fill=(156, 132, 92, 90), width=1)
        shift_img = render_metallic_text(cfg["shift"], FONT_SERIF_REG, font_size=17, top_rgb=(245, 236, 214), mid_rgb=(220, 202, 164), bot_rgb=(180, 156, 114), tracking=0.6)
        serial_img = render_metallic_text(cfg["serial"], FONT_SERIF_REG, font_size=18, top_rgb=(245, 236, 214), mid_rgb=(220, 202, 164), bot_rgb=(180, 156, 114), tracking=0.5)
        canvas.alpha_composite(shift_img, (139, 1067))
        canvas.alpha_composite(serial_img, (693 - serial_img.width, 1066))

        holo_card_im = canvas.convert("RGB")
        holo_card_path = HOLO_DIR / cfg["filename"]
        holo_card_im.save(holo_card_path, optimize=True)

        # 5. BUILD 4-PLANE 2x2 G-BUFFER SHEET & RUN OFFICIAL banana-relight-card CLI!
        slab_im = holo_card_im.crop((CROP_X0, CROP_Y0, CROP_X1, CROP_Y1))
        slab_im.save(WEB_CARDS_DIR / f"{lid.lower()}_holo.webp", "WEBP", quality=92, method=5)

        slab_rgb = np.array(slab_im, dtype=np.float32)
        slab_luma = (0.299 * slab_rgb[..., 0] + 0.587 * slab_rgb[..., 1] + 0.114 * slab_rgb[..., 2]) / 255.0
        slab_luma_s = cv2.GaussianBlur(slab_luma, (0, 0), 1.2)

        c_mask = placed_a[CROP_Y0:CROP_Y1, CROP_X0:CROP_X1]
        c_vol = vol_h[CROP_Y0:CROP_Y1, CROP_X0:CROP_X1]
        c_norm = char_norm[CROP_Y0:CROP_Y1, CROP_X0:CROP_X1]
        c_bf = bf_alpha[CROP_Y0:CROP_Y1, CROP_X0:CROP_X1]

        # Plane 0 (0.06..0.24) sky -> Plane 1 (0.34..0.72) volumetric character/dragon
        art_d = (1.0 - c_mask) * (0.07 + 0.16 * slab_luma_s) + c_mask * (0.36 + 0.36 * c_vol)
        # Plane 2 (0.71..0.85) sculpted obsidian-gold frame + domed Cost gem + sub_pill + embossed text
        frame_d = 0.71 + 0.08 * np.clip((slab_luma_s - 0.18) / 0.65, 0.0, 1.0) + 0.10 * gem_dome
        glass_txt = np.clip((slab_luma_s - 0.36) / 0.44, 0.0, 1.0)
        ui_glass_d = 0.69 + 0.09 * glass_txt

        depth_01 = art_d * (1.0 - slab_masks["ui_glass"]) + ui_glass_d * slab_masks["ui_glass"]
        depth_01 = depth_01 * (1.0 - slab_masks["frame_struct"]) + frame_d * slab_masks["frame_struct"]
        # Plane 3 (0.88..0.98) 3D Break-Frame dragon coils/weapons/keys popping OVER the gold frame!
        bf_d = 0.88 + 0.10 * np.maximum(c_vol, slab_luma_s)
        depth_01 = depth_01 * (1.0 - c_bf) + bf_d * c_bf
        depth_u8 = np.clip(depth_01 * 255.0, 0, 255).astype(np.uint8)

        # OpenGL 3D Normal Map
        frame_norm = height_to_normal_opengl(np.clip(0.45 * frame_d + 0.55 * slab_luma_s, 0.0, 1.0), strength=5.4).astype(np.float32)
        glass_norm = height_to_normal_opengl(np.clip(0.35 * ui_glass_d + 0.65 * glass_txt, 0.0, 1.0), strength=4.2).astype(np.float32)
        norm_rgb = c_norm * (1.0 - slab_masks["ui_glass"][..., None]) + glass_norm * slab_masks["ui_glass"][..., None]
        norm_rgb = norm_rgb * (1.0 - slab_masks["frame_struct"][..., None]) + frame_norm * slab_masks["frame_struct"][..., None]
        norm_rgb = norm_rgb * (1.0 - c_bf[..., None]) + c_norm * c_bf[..., None]
        norm_u8 = np.clip(norm_rgb, 0, 255).astype(np.uint8)

        # Subject + Metallic Frame Foil Mask
        frame_metal = slab_masks["frame_struct"] * np.clip((slab_luma_s - 0.14) / 0.30, 0.22, 1.0)
        glass_letters = slab_masks["ui_glass"] * np.clip((slab_luma_s - 0.34) / 0.32, 0.0, 1.0)
        mask_01 = c_mask * (1.0 - slab_masks["ui_glass"]) + glass_letters * slab_masks["ui_glass"]
        mask_01 = np.maximum(mask_01 * (1.0 - slab_masks["frame_struct"]), frame_metal)
        mask_01 = np.maximum(mask_01, c_bf)
        mask_01 = np.maximum(mask_01, slab_masks["hex_gem"])
        mask_u8 = np.clip(mask_01 * 255.0, 0, 255).astype(np.uint8)

        raw_dir = WORK_DIR / lid
        raw_dir.mkdir(parents=True, exist_ok=True)
        hi_path = raw_dir / "hi_res_card.png"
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
            "--mask-boost", "0.08", "--detail", "0.14", "--depth-gamma", "1.06",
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
        print(f"[OK] {lid} {cfg['name']}: card={holo_card_path.name} | corrX={nc.get('corrX')} corrY={nc.get('corrY')} flipY={nc.get('flippedY')}")


if __name__ == "__main__":
    main()
