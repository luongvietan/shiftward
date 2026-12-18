#!/usr/bin/env python3
"""
SHIFTWARD v0.4 — Full Holo TCG Card 2x2 G-Buffer Builder + Official
BlacksoilShi/banana-relight-card `scripts/process-gbuffer.mjs` Runner.

For every Legend L01..L12:
1. Crops the finished luxury Holo TCG Card (media/holo_cards/L0X_*_holo_card.png)
   cleanly to the physical rounded card slab (732x1039).
2. Aligns the Legend's existing calibrated Nano Banana 3 portrait G-Buffer
   (depth, normal, mask) onto the card art aperture via multi-scale Sobel-edge NCC.
3. Synthesizes a 4-Plane Physical Collector Card G-Buffer 2x2 sheet:
     - Plane 0 (0.06..0.28): Recessed arena sky background behind hero
     - Plane 1 (0.34..0.68): Sculpted Legend body & armor (real Nano Banana depth/normal)
     - Plane 2 (0.70..0.85): Raised beveled obsidian-and-gold filigree TCG frame,
                             faceted hexagonal Cost Gem, R/SR/SSR stamp & embossed text
     - Plane 3 (0.87..0.99): 3D Break-Frame protruding weapons/shields/energy popping
                             IN FRONT of the metallic border!
4. Invokes the official `tools/external/banana-relight-card/scripts/process-gbuffer.mjs`
   Node CLI (--hi-res-albedo, --size 512, anti-tear beveling, normal calibration, --webp).
5. Publishes calibrated outputs to:
     - Godot game runtime: assets/art/legends/gbuffer/L01..L12_{albedo,depth,normal,mask}.png
     - Live Web <relight-card> gallery: builds/web/relight/L01..L12/gbuffer_2x2.webp
"""
from __future__ import annotations

import json
import os
import shutil
import subprocess
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(r"d:\gamstu\shiftward")
HOLO_DIR = ROOT / "media" / "holo_cards"
REFS_DIR = ROOT / "assets" / "art" / "legends" / "refs"
GODOT_GBUF_DIR = ROOT / "assets" / "art" / "legends" / "gbuffer"
BACKUP_PORTRAIT_DIR = ROOT / "assets" / "art" / "legends" / "gbuffer_portrait_bak"
WORK_DIR = ROOT / "assets" / "art" / "legends" / "card_gbuffer_work"
WEB_RELIGHT_DIR = ROOT / "builds" / "web" / "relight"
PROCESS_MJS = ROOT / "tools" / "external" / "banana-relight-card" / "scripts" / "process-gbuffer.mjs"

# Exact card slab crop inside 832x1248 studio shot
CROP_X0, CROP_Y0, CROP_X1, CROP_Y1 = 50, 104, 782, 1143
CW = CROP_X1 - CROP_X0  # 732
CH = CROP_Y1 - CROP_Y0  # 1039

LEGENDS = [
    ("L01", "L01_ignisia_holo_card.png",   "L01_ignisia_ref.png",   None),
    ("L02", "L02_voltair_holo_card.png",   "L02_voltair_ref.png",   None),
    ("L03", "L03_glacielle_holo_card.png", "L03_glacielle_ref.png", None),
    ("L04", "L04_kronos_holo_card.png",    "L04_kronos_ref.png",    None),
    ("L05", "L05_orrik_holo_card.png",     "L05_orrik_ref.png",     None),
    ("L06", "L06_vespera_holo_card.png",   "L06_vespera_ref.png",   None),
    ("L07", "L07_malakor_holo_card.png",   "L07_malakor_ref.png",   (0.90, 22, 55)),
    ("L08", "L08_sylvara_holo_card.png",   "L08_sylvara_ref.png",   None),
    ("L09", "L09_pyroclast_holo_card.png", "L09_pyroclast_ref.png", (0.91, 8, 85)),
    ("L10", "L10_nyxara_holo_card.png",    "L10_nyxara_ref.png",    (0.91, 0, 80)),
    ("L11", "L11_aurelion_holo_card.png",  "L11_aurelion_ref.png",  (0.92, -4, 75)),
    ("L12", "L12_boreas_holo_card.png",    "L12_boreas_ref.png",    (0.92, -14, 58)),
]


def sobel_mag(gray: np.ndarray) -> np.ndarray:
    """Fast 3x3 Sobel edge magnitude on float32 2D array."""
    p = np.pad(gray, 1, mode="edge")
    gx = (
        -p[:-2, :-2] + p[:-2, 2:]
        - 2.0 * p[1:-1, :-2] + 2.0 * p[1:-1, 2:]
        - p[2:, :-2] + p[2:, 2:]
    )
    gy = (
        -p[:-2, :-2] - 2.0 * p[:-2, 1:-1] - p[:-2, 2:]
        + p[2:, :-2] + 2.0 * p[2:, 1:-1] + p[2:, 2:]
    )
    return np.hypot(gx, gy)


def find_art_alignment(card_full: Image.Image, ref_im: Image.Image) -> tuple[float, int, int, float]:
    """Coarse-to-fine Sobel-edge NCC to align 832x1248 ref onto 832x1248 Holo card art window."""
    # Downsample 4x -> 208x312 for blazing fast search over scale & (dx, dy)
    ds = 4
    w_s, h_s = 832 // ds, 1248 // ds
    c_gray = np.array(card_full.convert("L").resize((w_s, h_s), Image.Resampling.BILINEAR), dtype=np.float32)
    c_edge = sobel_mag(c_gray)

    # Compare ONLY inside the clean unobstructed inner art window (x: 115..715, y: 295..975)
    rx0, ry0, rx1, ry1 = 115 // ds, 295 // ds, 715 // ds, 975 // ds
    roi_c = c_edge[ry0:ry1, rx0:rx1]
    roi_c = roi_c - roi_c.mean()
    norm_c = float(np.linalg.norm(roi_c)) + 1e-6

    best = (0.90, 0, 50, -1.0)
    r_gray_full = ref_im.convert("L")

    for sc in np.linspace(0.76, 1.02, 14):
        nw, nh = int(round(w_s * sc)), int(round(h_s * sc))
        rg = np.array(r_gray_full.resize((nw, nh), Image.Resampling.BILINEAR), dtype=np.float32)
        re = sobel_mag(rg)
        for dy_s in range(-10, 32, 2):
            for dx_s in range(-12, 13, 2):
                ox = (w_s - nw) // 2 + dx_s
                oy = (h_s - nh) // 2 + dy_s
                # Extract window matching [ry0:ry1, rx0:rx1]
                sy0, sx0 = ry0 - oy, rx0 - ox
                sy1, sx1 = ry1 - oy, rx1 - ox
                if sy0 < 0 or sx0 < 0 or sy1 > nh or sx1 > nw:
                    # Pad-clamp safely
                    patch = np.zeros_like(roi_c)
                    iy0, ix0 = max(0, sy0), max(0, sx0)
                    iy1, ix1 = min(nh, sy1), min(nw, sx1)
                    if iy1 <= iy0 or ix1 <= ix0:
                        continue
                    patch[iy0 - sy0:iy1 - sy0, ix0 - sx0:ix1 - sx0] = re[iy0:iy1, ix0:ix1]
                else:
                    patch = re[sy0:sy1, sx0:sx1]
                p0 = patch - patch.mean()
                ncc = float(np.sum(roi_c * p0)) / (norm_c * (float(np.linalg.norm(p0)) + 1e-6))
                if ncc > best[3]:
                    best = (float(sc), int(dx_s * ds), int(dy_s * ds), ncc)

    # Fine pass around best (+/- 0.025 scale, +/- 8px)
    sc0, dx0, dy0, _ = best
    for sc in np.linspace(max(0.70, sc0 - 0.025), min(1.06, sc0 + 0.025), 5):
        nw, nh = int(round(w_s * sc)), int(round(h_s * sc))
        rg = np.array(r_gray_full.resize((nw, nh), Image.Resampling.BILINEAR), dtype=np.float32)
        re = sobel_mag(rg)
        for dy_s in range(dy0 // ds - 2, dy0 // ds + 3):
            for dx_s in range(dx0 // ds - 2, dx0 // ds + 3):
                ox = (w_s - nw) // 2 + dx_s
                oy = (h_s - nh) // 2 + dy_s
                sy0, sx0 = ry0 - oy, rx0 - ox
                sy1, sx1 = ry1 - oy, rx1 - ox
                patch = np.zeros_like(roi_c)
                iy0, ix0 = max(0, sy0), max(0, sx0)
                iy1, ix1 = min(nh, sy1), min(nw, sx1)
                if iy1 <= iy0 or ix1 <= ix0:
                    continue
                patch[iy0 - sy0:iy1 - sy0, ix0 - sx0:ix1 - sx0] = re[iy0:iy1, ix0:ix1]
                p0 = patch - patch.mean()
                ncc = float(np.sum(roi_c * p0)) / (norm_c * (float(np.linalg.norm(p0)) + 1e-6))
                if ncc > best[3]:
                    best = (float(sc), int(dx_s * ds), int(dy_s * ds), ncc)

    return best


def make_poly_mask_slab(poly_full: list[tuple[float, float]], scale: int = 2) -> np.ndarray:
    """Anti-aliased mask in cropped slab coordinates (CW x CH) from 832x1248 coordinates."""
    im = Image.new("L", (CW * scale, CH * scale), 0)
    d = ImageDraw.Draw(im)
    pts = [((x - CROP_X0) * scale, (y - CROP_Y0) * scale) for x, y in poly_full]
    d.polygon(pts, fill=255)
    im = im.resize((CW, CH), Image.Resampling.LANCZOS)
    return np.array(im, dtype=np.float32) / 255.0


def build_slab_masks() -> dict[str, np.ndarray]:
    inner_art = make_poly_mask_slab([(96, 164), (736, 164), (736, 1098), (96, 1098)])
    header_box = make_poly_mask_slab([(190, 164), (708, 164), (738, 210), (708, 255), (190, 255)])
    header_glass = make_poly_mask_slab([(196, 174), (702, 174), (726, 210), (702, 247), (196, 247)])
    bottom_box = make_poly_mask_slab([(124, 993), (708, 993), (739, 1044), (704, 1099), (128, 1099), (93, 1044)])
    bottom_glass = make_poly_mask_slab([(130, 1004), (702, 1004), (728, 1044), (698, 1089), (134, 1089), (104, 1044)])
    hex_gem = make_poly_mask_slab([(149, 146), (201, 177), (201, 240), (149, 271), (97, 240), (97, 177)])
    sub_pill = make_poly_mask_slab([(195, 256), (430, 256), (442, 275), (430, 294), (195, 294), (183, 275)])

    # Regions where frame bevel/filigree sits (outer border + header bevel + bottom bevel + hex gem + sub_pill)
    frame_struct = np.clip(
        (1.0 - inner_art)
        + np.clip(header_box - header_glass, 0.0, 1.0)
        + np.clip(bottom_box - bottom_glass, 0.0, 1.0)
        + hex_gem
        + sub_pill,
        0.0,
        1.0,
    )
    ui_glass = np.clip(header_glass + bottom_glass, 0.0, 1.0)
    # Break-frame allowed border zones (left/right vertical edges + top bevel of bottom stat bar)
    bf_zone = np.zeros((CH, CW), dtype=np.float32)
    bf_zone[290 - CROP_Y0:1012 - CROP_Y0, 0:115 - CROP_X0] = 1.0
    bf_zone[290 - CROP_Y0:1012 - CROP_Y0, 718 - CROP_X0:CW] = 1.0
    bf_zone[972 - CROP_Y0:1014 - CROP_Y0, 90 - CROP_X0:742 - CROP_X0] = 1.0
    bf_zone = np.array(
        Image.fromarray((bf_zone * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(3.0)),
        dtype=np.float32,
    ) / 255.0

    return {
        "inner_art": inner_art,
        "frame_struct": frame_struct,
        "ui_glass": ui_glass,
        "hex_gem": hex_gem,
        "sub_pill": sub_pill,
        "header_box": header_box,
        "bottom_box": bottom_box,
        "bf_zone": bf_zone,
    }


def height_to_normal_opengl(height_01: np.ndarray, strength: float = 4.5) -> np.ndarray:
    """Derive OpenGL tangent-space normal map (R=+X right, G=+Y up, B=+Z out) from [0,1] heightfield."""
    p = np.pad(height_01.astype(np.float32), 1, mode="edge")
    # dx positive -> height rises to right -> normal points left (-X)
    dx = (
        (-p[:-2, :-2] + p[:-2, 2:])
        + 2.0 * (-p[1:-1, :-2] + p[1:-1, 2:])
        + (-p[2:, :-2] + p[2:, 2:])
    ) * 0.125
    # dy positive downward in image -> height rises downward -> in OpenGL (+Y up), normal points UP (+Y)!
    dy = (
        (-p[:-2, :-2] - 2.0 * p[:-2, 1:-1] - p[:-2, 2:])
        + (p[2:, :-2] + 2.0 * p[2:, 1:-1] + p[2:, 2:])
    ) * 0.125
    nx = -dx * strength
    ny = dy * strength
    nz = np.ones_like(nx, dtype=np.float32)
    inv_l = 1.0 / np.sqrt(nx * nx + ny * ny + nz * nz + 1e-8)
    nx *= inv_l
    ny *= inv_l
    nz *= inv_l
    rgb = np.stack([(nx * 0.5 + 0.5) * 255.0, (ny * 0.5 + 0.5) * 255.0, (nz * 0.5 + 0.5) * 255.0], axis=-1)
    return np.clip(rgb, 0, 255).astype(np.uint8)


def place_and_crop_portrait_map(im: Image.Image, sc: float, dx: int, dy: int, fill) -> np.ndarray:
    """Transform an 832x1248 portrait map by (sc, dx, dy) and crop to the 732x1039 card slab."""
    nw, nh = int(round(832 * sc)), int(round(1248 * sc))
    ox = (832 - nw) // 2 + dx
    oy = (1248 - nh) // 2 + dy
    scaled = im.resize((nw, nh), Image.Resampling.LANCZOS)
    canvas = Image.new(im.mode, (832, 1248), fill)
    canvas.paste(scaled, (ox, oy))
    return np.array(canvas.crop((CROP_X0, CROP_Y0, CROP_X1, CROP_Y1)))


def backup_original_portrait_gbuffers() -> None:
    """Safely archive the v0.4 portrait-only G-Buffers once before upgrading to full TCG card G-Buffers."""
    if BACKUP_PORTRAIT_DIR.exists() and any(BACKUP_PORTRAIT_DIR.glob("L06_*.png")):
        return
    BACKUP_PORTRAIT_DIR.mkdir(parents=True, exist_ok=True)
    (BACKUP_PORTRAIT_DIR / ".gdignore").write_text("", encoding="utf-8")
    for p in GODOT_GBUF_DIR.glob("L*.png"):
        shutil.copy2(p, BACKUP_PORTRAIT_DIR / p.name)
    print(f"Backed up original portrait G-Buffers -> {BACKUP_PORTRAIT_DIR}")


def main() -> None:
    backup_original_portrait_gbuffers()
    WORK_DIR.mkdir(parents=True, exist_ok=True)
    (WORK_DIR / ".gdignore").write_text("", encoding="utf-8")
    WEB_RELIGHT_DIR.mkdir(parents=True, exist_ok=True)

    # Compute pixelwise median card slab across all 12 cards for clean break-frame detection on outer borders!
    all_slabs = []
    for lid, hfile, _, _ in LEGENDS:
        sl = np.array(Image.open(HOLO_DIR / hfile).convert("RGB").crop((CROP_X0, CROP_Y0, CROP_X1, CROP_Y1)))
        all_slabs.append(sl)
    median_slab = np.median(np.stack(all_slabs, axis=0), axis=0).astype(np.float32)
    masks = build_slab_masks()

    # Pre-build domed height for the faceted hexagonal Cost Gem (centered at 149-50=99, 208-104=104)
    yy, xx = np.mgrid[0:CH, 0:CW].astype(np.float32)
    gem_cx, gem_cy = 149.0 - CROP_X0, 208.0 - CROP_Y0
    gem_r = np.hypot((xx - gem_cx) / 48.0, (yy - gem_cy) / 56.0)
    gem_dome = np.clip(1.0 - gem_r * gem_r, 0.0, 1.0) * masks["hex_gem"]

    summary = []
    for lid, hfile, rfile, known_tf in LEGENDS:
        card_full = Image.open(HOLO_DIR / hfile).convert("RGB")
        ref_im = Image.open(REFS_DIR / rfile).convert("RGB")

        if known_tf is not None:
            sc, dx, dy = known_tf
            ncc = 1.0
        else:
            sc, dx, dy, ncc = find_art_alignment(card_full, ref_im)

        card_slab_im = card_full.crop((CROP_X0, CROP_Y0, CROP_X1, CROP_Y1))
        card_rgb = np.array(card_slab_im, dtype=np.float32)
        card_luma = (0.299 * card_rgb[..., 0] + 0.587 * card_rgb[..., 1] + 0.114 * card_rgb[..., 2]) / 255.0

        # Load backed-up portrait G-Buffer maps & align them onto the card slab!
        p_depth = Image.open(BACKUP_PORTRAIT_DIR / f"{lid}_depth.png").convert("L")
        p_normal = Image.open(BACKUP_PORTRAIT_DIR / f"{lid}_normal.png").convert("RGB")
        p_mask = Image.open(BACKUP_PORTRAIT_DIR / f"{lid}_mask.png").convert("L")

        c_depth = place_and_crop_portrait_map(p_depth, sc, dx, dy, 0).astype(np.float32) / 255.0
        c_normal = place_and_crop_portrait_map(p_normal, sc, dx, dy, (128, 128, 255)).astype(np.float32)
        c_mask = place_and_crop_portrait_map(p_mask, sc, dx, dy, 0).astype(np.float32) / 255.0

        # Detect REAL 3D Break-Frame pixels crossing the metallic border or top edge of bottom stat bar!
        # Where the card differs strongly in color/brightness from the median frame inside bf_zone,
        # AND either portrait mask is active OR bright weapon/energy breaks out.
        border_diff = np.linalg.norm(card_rgb - median_slab, axis=2) / 255.0
        # Exclude hue-only shifts along the glowing elemental inlay channel (keep high structural diff)
        is_breakframe = np.clip((border_diff - 0.22) / 0.18, 0.0, 1.0) * masks["bf_zone"]
        # Suppress false positives on thin outer elemental light bar unless portrait mask is near
        c_mask_dil = np.array(
            Image.fromarray((c_mask * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(15)),
            dtype=np.float32,
        ) / 255.0
        is_breakframe = np.clip(is_breakframe * (0.35 + 0.65 * c_mask_dil), 0.0, 1.0)
        is_breakframe = np.array(
            Image.fromarray((is_breakframe * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.2)),
            dtype=np.float32,
        ) / 255.0

        # === BUILD 4-PLANE METRIC DEPTH (Q2) ===
        # Plane 0 (0.06..0.28): deep background sky inside art aperture
        # Plane 1 (0.32..0.70): character torso, armor & midground inside art aperture
        # Plane 3a (0.70..0.94): closest protruding weapon inside art aperture (high c_depth)
        art_depth = np.where(
            c_mask > 0.35,
            0.34 + 0.44 * c_depth + 0.18 * np.clip((c_depth - 0.72) / 0.28, 0.0, 1.0),
            0.06 + 0.20 * c_depth,
        )
        # Smoothly blend background/subject transition
        art_depth = (1.0 - c_mask) * (0.06 + 0.20 * c_depth) + c_mask * (
            0.34 + 0.44 * c_depth + 0.18 * np.clip((c_depth - 0.72) / 0.28, 0.0, 1.0)
        )

        # Plane 2 (0.71..0.85): Raised obsidian-and-gold filigree TCG frame + domed hex Cost Gem + embossed text
        # Smooth luma relief for sculpted gold curls & embossed letters
        luma_smooth = np.array(
            Image.fromarray((card_luma * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.2)),
            dtype=np.float32,
        ) / 255.0
        frame_depth = 0.71 + 0.08 * np.clip((luma_smooth - 0.18) / 0.65, 0.0, 1.0) + 0.10 * gem_dome
        # Smoked-obsidian header & bottom stat glass sits slightly recessed at 0.70, while bright embossed text rises to 0.78!
        glass_text_bump = np.clip((luma_smooth - 0.36) / 0.44, 0.0, 1.0)
        ui_glass_depth = 0.69 + 0.09 * glass_text_bump

        # Combine inner art -> ui glass -> outer filigree frame -> 3D Break-Frame weapons IN FRONT!
        depth_01 = art_depth.copy()
        depth_01 = depth_01 * (1.0 - masks["ui_glass"]) + ui_glass_depth * masks["ui_glass"]
        depth_01 = depth_01 * (1.0 - masks["frame_struct"]) + frame_depth * masks["frame_struct"]
        # Plane 3b (0.88..0.98): Break-frame weapons pop proudly ABOVE the gold border!
        bf_depth = 0.88 + 0.10 * np.maximum(c_depth, luma_smooth)
        depth_01 = depth_01 * (1.0 - is_breakframe) + bf_depth * is_breakframe
        # Subtle outer rounded card bezel bevel near very edge of slab
        depth_u8 = np.clip(depth_01 * 255.0, 0, 255).astype(np.uint8)

        # === BUILD OPENGL 3D NORMAL MAP (Q3) ===
        # Derive crisp sculpted metallic normals for the gold filigree frame, hex gem, and embossed typography!
        # Combine broader structural relief + crisp engraved filigree detail from card luminance
        frame_relief = np.clip(0.45 * frame_depth + 0.55 * luma_smooth, 0.0, 1.0)
        frame_norm = height_to_normal_opengl(frame_relief, strength=5.4).astype(np.float32)
        glass_relief = np.clip(0.35 * ui_glass_depth + 0.65 * glass_text_bump, 0.0, 1.0)
        glass_norm = height_to_normal_opengl(glass_relief, strength=4.2).astype(np.float32)

        # Blend portrait normal -> glass normal -> sculpted gold frame normal -> break-frame weapon normal!
        norm_rgb = c_normal.copy()
        norm_rgb = norm_rgb * (1.0 - masks["ui_glass"][..., None]) + glass_norm * masks["ui_glass"][..., None]
        norm_rgb = norm_rgb * (1.0 - masks["frame_struct"][..., None]) + frame_norm * masks["frame_struct"][..., None]
        # On break-frame weapons crossing the border, blend calibrated weapon normal + fine edge detail
        bf_detail_norm = height_to_normal_opengl(luma_smooth, strength=3.6).astype(np.float32)
        bf_norm = np.where(c_mask[..., None] > 0.35, c_normal * 0.72 + bf_detail_norm * 0.28, bf_detail_norm)
        norm_rgb = norm_rgb * (1.0 - is_breakframe[..., None]) + bf_norm * is_breakframe[..., None]
        norm_u8 = np.clip(norm_rgb, 0, 255).astype(np.uint8)

        # === BUILD SUBJECT & METALLIC FOIL MASK (Q4) ===
        # White (1.0) on foreground hero, break-frame weapons, gold filigree frame, hex cost gem & embossed letters!
        # Dark (0.0) on deep sky background & dark smoked-obsidian glass backing (for Cosmos/Prism/SAR foil!)
        frame_metal = masks["frame_struct"] * np.clip((luma_smooth - 0.14) / 0.30, 0.22, 1.0)
        glass_letters = masks["ui_glass"] * np.clip((luma_smooth - 0.34) / 0.32, 0.0, 1.0)
        mask_01 = c_mask.copy()
        mask_01 = mask_01 * (1.0 - masks["ui_glass"]) + glass_letters * masks["ui_glass"]
        mask_01 = np.maximum(mask_01 * (1.0 - masks["frame_struct"]), frame_metal)
        mask_01 = np.maximum(mask_01, is_breakframe)
        mask_01 = np.maximum(mask_01, masks["hex_gem"])
        mask_u8 = np.clip(mask_01 * 255.0, 0, 255).astype(np.uint8)

        # === ASSEMBLE PIXEL-ALIGNED 2x2 SHEET (Q1 Albedo, Q2 Depth, Q3 Normal, Q4 Mask) ===
        raw_card_dir = WORK_DIR / lid
        raw_card_dir.mkdir(parents=True, exist_ok=True)
        hi_albedo_path = raw_card_dir / "hi_res_card.png"
        card_slab_im.save(hi_albedo_path)

        sheet = Image.new("RGB", (CW * 2, CH * 2))
        sheet.paste(card_slab_im, (0, 0))
        sheet.paste(Image.fromarray(depth_u8, "L").convert("RGB"), (CW, 0))
        sheet.paste(Image.fromarray(norm_u8, "RGB"), (0, CH))
        sheet.paste(Image.fromarray(mask_u8, "L").convert("RGB"), (CW, CH))
        raw_sheet_path = raw_card_dir / "raw_2x2.png"
        sheet.save(raw_sheet_path)

        # === RUN OFFICIAL BlacksoilShi/banana-relight-card `scripts/process-gbuffer.mjs` ===
        out_card_dir = WEB_RELIGHT_DIR / lid
        out_card_dir.mkdir(parents=True, exist_ok=True)
        cmd = [
            "node",
            str(PROCESS_MJS),
            str(raw_sheet_path),
            str(out_card_dir),
            "--hi-res-albedo", str(hi_albedo_path),
            "--size", "512",
            "--dilate", "2",
            "--smooth", "4",
            "--bevel", "4",
            "--mask-boost", "0.06",
            "--detail", "0.14",
            "--depth-gamma", "1.06",
            "--webp",
            "--webp-quality", "93",
        ]
        res = subprocess.run(cmd, capture_output=True, text=True)
        if res.returncode != 0:
            print(f"[ERROR] {lid} process-gbuffer.mjs failed:\n{res.stderr}\n{res.stdout}")
            raise SystemExit(1)

        # Copy calibrated individual maps directly into Godot's gbuffer folder!
        shutil.copy2(out_card_dir / "albedo.png", GODOT_GBUF_DIR / f"{lid}_albedo.png")
        shutil.copy2(out_card_dir / "depth_smooth.png", GODOT_GBUF_DIR / f"{lid}_depth.png")
        shutil.copy2(out_card_dir / "normal.png", GODOT_GBUF_DIR / f"{lid}_normal.png")
        shutil.copy2(out_card_dir / "mask.png", GODOT_GBUF_DIR / f"{lid}_mask.png")

        # Keep web directory lean (only gbuffer_2x2.webp & gbuffer_meta.json needed on web; keep _verify in work dir)
        shutil.copy2(out_card_dir / "_verify_alignment.png", raw_card_dir / "_verify_alignment.png")
        meta = json.loads((out_card_dir / "gbuffer_meta.json").read_text(encoding="utf-8"))
        # Clean redundant heavy raw PNGs inside builds/web/relight/<lid> (keep gbuffer_2x2.webp + gbuffer_meta.json!)
        for cleanup_name in ("albedo.png", "depth_raw.png", "depth_smooth.png", "normal.png", "mask.png", "gbuffer_2x2.png", "_verify_alignment.png"):
            cp = out_card_dir / cleanup_name
            if cp.exists():
                cp.unlink()

        nc = meta.get("normalCalibration", {})
        ds_m = meta.get("depthStats", {})
        print(
            f"[OK] {lid}: align=({sc:.3f}, dx={dx:+d}, dy={dy:+d}, ncc={ncc:.3f}) | "
            f"out={meta.get('quadrantSize')} | corrX={nc.get('corrX')} corrY={nc.get('corrY')} "
            f"flipY={nc.get('flippedY')} | depthP95={ds_m.get('p95')}"
        )
        summary.append({"id": lid, "align": [sc, dx, dy, round(ncc, 3)], "meta": meta})

    # Copy official relight-card.js Web Component into builds/web/relight/
    shutil.copy2(
        ROOT / "tools" / "external" / "banana-relight-card" / "src" / "relight-card.js",
        WEB_RELIGHT_DIR / "relight-card.js",
    )
    (WORK_DIR / "summary.json").write_text(json.dumps(summary, indent=2), encoding="utf-8")
    print(f"\nALL 12 LEGENDS PROCESSED VIA OFFICIAL banana-relight-card CLI!")


if __name__ == "__main__":
    main()
