#!/usr/bin/env python3
"""Deterministic Nano Banana 3 HD-2D Asset Normalization Pipeline for SHIFTWARD.

Converts raw Nano Banana 3 plates (chroma-green #00FF00, chroma-magenta #FF00FF,
emissive-on-black #000000, and 16:9 environment + depth plates) into engine-ready,
zero-halo RGBA PNGs + calibrated tangent-space normal maps under `assets/art/hd2d/`
and `assets/art/ui/booster_pack_foil.png`.

Features:
  - Exterior flood-fill + interior enclosed chroma-hole keying (green & magenta)
  - AA unmixing + 14px despill + Euclidean Voronoi RGB color bleed (zero halos!)
  - Crisp pixel-art alpha hardening for nearest-neighbor HD-2D sprites
  - Emissive-on-black luminance/max-channel alpha extraction for combat VFX
  - Dual-scale spherical + luminance Sobel normal map synthesis for HD-2D relighting
  - Exact bounding-box tight cropping for isometric slabs so 6x6 grid seats 1:1
  - Automatic contact sheet generation & manifest metadata export
"""

from __future__ import annotations

import json
import os
import shutil
from pathlib import Path

os.environ.setdefault("OMP_NUM_THREADS", "1")
os.environ.setdefault("OPENBLAS_NUM_THREADS", "1")

import cv2
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import distance_transform_edt

ROOT = Path(__file__).resolve().parent.parent
ARTIFACT_DIR = Path(r"C:\Users\admin\.gemini\antigravity\brain\53dffb8f-b5fd-4166-9a50-0fa043a7c488")
RAW_STAGE_DIR = ROOT / ".godot" / "art_work" / "raw" / "hd2d_v2"
OUT_HD2D = ROOT / "assets" / "art" / "hd2d"
OUT_UNITS = OUT_HD2D / "units"
OUT_SLABS = OUT_HD2D / "slabs"
OUT_PROPS = OUT_HD2D / "props"
OUT_ENV = OUT_HD2D / "env"
OUT_VFX = OUT_HD2D / "vfx"
OUT_UI = ROOT / "assets" / "art" / "ui"
SHEET_DIR = ARTIFACT_DIR / "hd2d_contact_sheets"


def smoothstep(edge0: float, edge1: float, x: np.ndarray) -> np.ndarray:
    t = np.clip((x - edge0) / max(edge1 - edge0, 1e-6), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def voronoi_rgb_bleed(rgb_u8: np.ndarray, alpha_u8: np.ndarray, seed_thresh: int = 180) -> np.ndarray:
    src_mask = alpha_u8 >= seed_thresh
    if not np.any(src_mask):
        src_mask = alpha_u8 >= 16
    if not np.any(src_mask) or np.all(src_mask):
        return rgb_u8.copy()
    _, indices = distance_transform_edt(~src_mask, return_distances=True, return_indices=True)
    bled = rgb_u8[indices[0], indices[1]]
    out = rgb_u8.copy()
    fill_mask = alpha_u8 < 24
    out[fill_mask] = bled[fill_mask]
    return out


def key_chroma_rgba(
    rgb_u8: np.ndarray,
    chroma: str = "green",
    key_interior_holes: bool = True,
    label: str = "",
) -> np.ndarray:
    """Exterior flood-fill + optional pure-chroma interior-hole keying + despill + Voronoi bleed."""
    h, w, _ = rgb_u8.shape
    rf = rgb_u8[:, :, 0].astype(np.float32)
    gf = rgb_u8[:, :, 1].astype(np.float32)
    bf = rgb_u8[:, :, 2].astype(np.float32)

    if chroma == "magenta":
        exc = np.minimum(rf, bf) - gf
        strong_bg = ((exc > 42.0) & (rf > 110.0) & (bf > 110.0)).astype(np.uint8)
        pure_hole = (exc > 78.0) & (rf > 165.0) & (bf > 165.0) & (gf < 95.0)
    else:
        exc = gf - np.maximum(rf, bf)
        strong_bg = ((exc > 42.0) & (gf > 95.0)).astype(np.uint8)
        pure_hole = (exc > 72.0) & (gf > 160.0) & (rf < 105.0) & (bf < 105.0)

    num_c, labels, stats, _ = cv2.connectedComponentsWithStats(strong_bg, connectivity=8)
    border_labels = set(
        int(v)
        for v in np.concatenate([labels[0, :], labels[-1, :], labels[:, 0], labels[:, -1]])
        if v > 0
    )
    bg_mask = np.isin(labels, list(border_labels))

    holes_keyed = 0
    if key_interior_holes:
        # Key enclosed pure-chroma background gaps (e.g., between legs, scythe shaft, astrolabe rings)
        interior_holes = pure_hole & (~bg_mask)
        if np.any(interior_holes):
            holes_keyed = int(interior_holes.sum())
            bg_mask = bg_mask | interior_holes

    # Smooth AA alpha along 5px boundary band
    k5 = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (11, 11))
    band = (cv2.dilate(bg_mask.astype(np.uint8), k5) > 0) & (~bg_mask)

    alpha = np.ones((h, w), dtype=np.float32)
    alpha[bg_mask] = 0.0
    if np.any(band):
        alpha[band] = 1.0 - smoothstep(10.0, 86.0, exc[band])

    # Remove stray isolated specks outside main foreground component(s)
    fg_bin = (alpha > 0.14).astype(np.uint8)
    num_f, f_labels, f_stats, _ = cv2.connectedComponentsWithStats(fg_bin, connectivity=8)
    if num_f > 2:
        areas = f_stats[1:, cv2.CC_STAT_AREA]
        max_area = int(areas.max())
        keep_ids = [idx + 1 for idx, ar in enumerate(areas) if ar >= max(36, int(max_area * 0.0025))]
        keep_mask = np.isin(f_labels, keep_ids)
        alpha[~keep_mask] = 0.0

    # Unmix chroma color along semi-transparent AA edge pixels
    out_rgb = rgb_u8.astype(np.float32).copy()
    aa = (alpha > 0.02) & (alpha < 0.98)
    if np.any(aa):
        a_safe = np.maximum(alpha[aa], 0.25)
        if chroma == "magenta":
            out_rgb[aa, 0] = np.clip((out_rgb[aa, 0] - (1.0 - alpha[aa]) * 255.0) / a_safe, 0.0, 255.0)
            out_rgb[aa, 1] = np.clip(out_rgb[aa, 1] / a_safe, 0.0, 255.0)
            out_rgb[aa, 2] = np.clip((out_rgb[aa, 2] - (1.0 - alpha[aa]) * 255.0) / a_safe, 0.0, 255.0)
        else:
            out_rgb[aa, 0] = np.clip(out_rgb[aa, 0] / a_safe, 0.0, 255.0)
            out_rgb[aa, 1] = np.clip((out_rgb[aa, 1] - (1.0 - alpha[aa]) * 255.0) / a_safe, 0.0, 255.0)
            out_rgb[aa, 2] = np.clip(out_rgb[aa, 2] / a_safe, 0.0, 255.0)

    # Despill 12px border band around all transparent regions
    k_desp = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (25, 25))
    desp_zone = cv2.dilate((alpha < 0.98).astype(np.uint8), k_desp) > 0
    if np.any(desp_zone):
        rz = out_rgb[desp_zone, 0]
        gz = out_rgb[desp_zone, 1]
        bz = out_rgb[desp_zone, 2]
        if chroma == "magenta":
            # Clamp pure magenta excess strictly near edge without touching warm peach/crimson
            mag_ex = np.minimum(rz, bz) - gz
            bad = mag_ex > 14.0
            if np.any(bad):
                cap = gz[bad] + 10.0
                rz[bad] = np.minimum(rz[bad], cap)
                bz[bad] = np.minimum(bz[bad], cap)
                out_rgb[desp_zone, 0] = rz
                out_rgb[desp_zone, 2] = bz
        else:
            g_cap = np.maximum(rz, bz) * 0.94 + 2.0
            out_rgb[desp_zone, 1] = np.minimum(gz, g_cap)

    out_rgb_u8 = np.clip(np.rint(out_rgb), 0, 255).astype(np.uint8)
    alpha_u8 = np.clip(np.rint(alpha * 255.0), 0, 255).astype(np.uint8)
    bled_rgb = voronoi_rgb_bleed(out_rgb_u8, alpha_u8, seed_thresh=180)

    if label:
        vis = alpha_u8 >= 128
        pct = 100.0 * float(vis.sum()) / float(h * w)
        print(f"  [KEY-{chroma[0].upper()}] {label}: {w}x{h} fg={pct:.1f}% holes={holes_keyed}px")
    return np.dstack([bled_rgb, alpha_u8])


def extract_emissive_from_black(rgb_u8: np.ndarray, target_size: tuple[int, int], label: str = "") -> np.ndarray:
    """Convert emissive VFX on pure #000000 black into clean unpremultiplied RGBA with zero dark halo."""
    rf = rgb_u8[:, :, 0].astype(np.float32) / 255.0
    gf = rgb_u8[:, :, 1].astype(np.float32) / 255.0
    bf = rgb_u8[:, :, 2].astype(np.float32) / 255.0
    max_c = np.maximum(np.maximum(rf, gf), bf)
    # Soft noise floor removes JPEG block artifacts in deep black margin
    alpha = smoothstep(0.035, 0.72, max_c)
    alpha = np.power(alpha, 0.78)
    # Unpremultiply RGB smoothly so semi-transparent glow edges stay luminous and saturated
    denom = np.maximum(alpha, 0.08)
    out_r = np.clip(rf / denom, 0.0, 1.0)
    out_g = np.clip(gf / denom, 0.0, 1.0)
    out_b = np.clip(bf / denom, 0.0, 1.0)

    rgba = np.dstack([
        np.clip(np.rint(out_r * 255.0), 0, 255).astype(np.uint8),
        np.clip(np.rint(out_g * 255.0), 0, 255).astype(np.uint8),
        np.clip(np.rint(out_b * 255.0), 0, 255).astype(np.uint8),
        np.clip(np.rint(alpha * 255.0), 0, 255).astype(np.uint8),
    ])
    # Tightly center-crop to non-empty VFX bounding box with 6% margin, then resize premultiplied
    ys, xs = np.where(rgba[:, :, 3] > 10)
    if ys.size > 0:
        y0, y1 = int(ys.min()), int(ys.max()) + 1
        x0, x1 = int(xs.min()), int(xs.max()) + 1
        side = max(y1 - y0, x1 - x0)
        pad = int(round(side * 0.08))
        cx = (x0 + x1) // 2
        cy = (y0 + y1) // 2
        half = side // 2 + pad
        h, w = rgba.shape[:2]
        sq = np.zeros((half * 2, half * 2, 4), dtype=np.uint8)
        sx0 = max(0, cx - half)
        sy0 = max(0, cy - half)
        sx1 = min(w, cx + half)
        sy1 = min(h, cy + half)
        dx0 = sx0 - (cx - half)
        dy0 = sy0 - (cy - half)
        sq[dy0 : dy0 + (sy1 - sy0), dx0 : dx0 + (sx1 - sx0)] = rgba[sy0:sy1, sx0:sx1]
        rgba = sq

    res = resize_rgba_premultiplied(rgba, target_size[0], target_size[1], bleed=True)
    if label:
        print(f"  [VFX] {label}: -> {target_size[0]}x{target_size[1]}")
    return res


def crop_to_bbox(rgba: np.ndarray, thresh: int = 24) -> np.ndarray:
    ys, xs = np.where(rgba[:, :, 3] > thresh)
    if ys.size == 0:
        raise ValueError("Empty alpha after keying")
    return rgba[int(ys.min()) : int(ys.max()) + 1, int(xs.min()) : int(xs.max()) + 1]


def resize_rgba_premultiplied(
    rgba: np.ndarray,
    tw: int,
    th: int,
    bleed: bool = True,
    crisp_pixel_alpha: bool = False,
) -> np.ndarray:
    rgb = rgba[:, :, :3].astype(np.float32)
    a = rgba[:, :, 3:4].astype(np.float32) / 255.0
    pm = np.concatenate([rgb * a, a * 255.0], axis=-1)
    pm_img = Image.fromarray(np.clip(np.rint(pm), 0, 255).astype(np.uint8), "RGBA")
    pm_res = np.array(pm_img.resize((tw, th), Image.Resampling.LANCZOS), dtype=np.float32)
    a_out = pm_res[:, :, 3:4] / 255.0
    rgb_out = np.zeros_like(pm_res[:, :, :3])
    nz = a_out[:, :, 0] > 0.02
    rgb_out[nz] = np.clip(pm_res[nz, :3] / np.maximum(a_out[nz, :], 0.02), 0.0, 255.0)
    out_rgb_u8 = np.clip(np.rint(rgb_out), 0, 255).astype(np.uint8)
    out_a_u8 = np.clip(np.rint(pm_res[:, :, 3]), 0, 255).astype(np.uint8)
    if crisp_pixel_alpha:
        # Clean crisp nearest-neighbor HD-2D pixel silhouette (zero fuzzy border pixels!)
        out_a_u8 = np.where(out_a_u8 >= 122, 255, 0).astype(np.uint8)
    else:
        out_a_u8[out_a_u8 < 10] = 0
    if bleed:
        out_rgb_u8 = voronoi_rgb_bleed(out_rgb_u8, out_a_u8, seed_thresh=200 if crisp_pixel_alpha else 180)
    return np.dstack([out_rgb_u8, out_a_u8])


def place_sprite_on_canvas(
    crop: np.ndarray,
    canvas_w: int,
    canvas_h: int,
    bottom_pad: int = 2,
    side_pad: int = 2,
    top_pad: int = 2,
    crisp_pixel_alpha: bool = True,
    stretch_fill: bool = False,
) -> np.ndarray:
    ch, cw = crop.shape[:2]
    max_w = max(1, canvas_w - 2 * side_pad)
    max_h = max(1, canvas_h - top_pad - bottom_pad)
    if stretch_fill:
        tw, th = max_w, max_h
    else:
        scale = min(max_w / cw, max_h / ch)
        tw = max(1, int(round(cw * scale)))
        th = max(1, int(round(ch * scale)))
    resized = resize_rgba_premultiplied(crop, tw, th, bleed=True, crisp_pixel_alpha=crisp_pixel_alpha)
    canvas = np.zeros((canvas_h, canvas_w, 4), dtype=np.uint8)
    ox = (canvas_w - tw) // 2
    oy = canvas_h - bottom_pad - th
    canvas[oy : oy + th, ox : ox + tw] = resized
    canvas[:, :, :3] = voronoi_rgb_bleed(canvas[:, :, :3], canvas[:, :, 3], seed_thresh=200 if crisp_pixel_alpha else 180)
    return canvas


def synthesize_sprite_normal(rgba: np.ndarray, relief_strength: float = 1.65, dome_strength: float = 0.52) -> np.ndarray:
    """Synthesize tangent-space normal map from sprite alpha distance dome + luminance Sobel micro-detail."""
    h, w = rgba.shape[:2]
    alpha = (rgba[:, :, 3] >= 128).astype(np.float32)
    rgb = rgba[:, :, :3].astype(np.float32) / 255.0
    luma = rgb[:, :, 0] * 0.299 + rgb[:, :, 1] * 0.587 + rgb[:, :, 2] * 0.114

    # 1. Smooth silhouette dome height from interior Euclidean distance transform
    dist = distance_transform_edt(alpha > 0.5).astype(np.float32)
    max_d = max(float(dist.max()), 1.0)
    dome = np.sqrt(np.clip(dist / max_d, 0.0, 1.0))
    dome = cv2.GaussianBlur(dome, (5, 5), 1.2)

    # 2. Micro-relief height from luminance gradients
    luma_smooth = cv2.GaussianBlur(luma, (3, 3), 0.7)
    height = dome * dome_strength + luma_smooth * 0.48

    gx = cv2.Sobel(height, cv2.CV_32F, 1, 0, ksize=3) * relief_strength
    gy = cv2.Sobel(height, cv2.CV_32F, 0, 1, ksize=3) * relief_strength
    # Tangent space: +X right, +Y up (invert screen gy), +Z toward camera
    nx = -gx
    ny = gy
    nz = np.ones_like(nx, dtype=np.float32)
    nlen = np.sqrt(nx * nx + ny * ny + nz * nz) + 1e-6
    nx /= nlen
    ny /= nlen
    nz /= nlen

    out_rgb = np.dstack([
        np.clip(np.rint((nx * 0.5 + 0.5) * 255.0), 0, 255).astype(np.uint8),
        np.clip(np.rint((ny * 0.5 + 0.5) * 255.0), 0, 255).astype(np.uint8),
        np.clip(np.rint((nz * 0.5 + 0.5) * 255.0), 0, 255).astype(np.uint8),
    ])
    # Neutral flat normal outside silhouette
    flat = np.array([128, 128, 255], dtype=np.uint8)
    out_rgb[rgba[:, :, 3] < 128] = flat
    return out_rgb


def synthesize_env_normal(albedo_rgb: np.ndarray, depth_gray: np.ndarray) -> np.ndarray:
    """Combine Nano Banana 1:1 depth map macro slopes + stone masonry Sobel relief into tangent normal map."""
    d_f = depth_gray.astype(np.float32) / 255.0
    d_smooth = cv2.GaussianBlur(d_f, (9, 9), 2.2)
    alb_f = albedo_rgb.astype(np.float32) / 255.0
    luma = alb_f[:, :, 0] * 0.299 + alb_f[:, :, 1] * 0.587 + alb_f[:, :, 2] * 0.114
    luma_s = cv2.GaussianBlur(luma, (3, 3), 0.8)

    gx = cv2.Sobel(d_smooth, cv2.CV_32F, 1, 0, ksize=5) * 2.2 + cv2.Sobel(luma_s, cv2.CV_32F, 1, 0, ksize=3) * 1.1
    gy = cv2.Sobel(d_smooth, cv2.CV_32F, 0, 1, ksize=5) * 2.2 + cv2.Sobel(luma_s, cv2.CV_32F, 0, 1, ksize=3) * 1.1
    nx = -gx
    ny = gy
    nz = np.ones_like(nx, dtype=np.float32)
    nlen = np.sqrt(nx * nx + ny * ny + nz * nz) + 1e-6
    nx /= nlen
    ny /= nlen
    nz /= nlen
    return np.dstack([
        np.clip(np.rint((nx * 0.5 + 0.5) * 255.0), 0, 255).astype(np.uint8),
        np.clip(np.rint((ny * 0.5 + 0.5) * 255.0), 0, 255).astype(np.uint8),
        np.clip(np.rint((nz * 0.5 + 0.5) * 255.0), 0, 255).astype(np.uint8),
    ])


def find_latest(pattern: str) -> Path:
    matches = sorted(ARTIFACT_DIR.glob(pattern), key=lambda p: p.stat().st_mtime)
    if not matches:
        raise FileNotFoundError(f"No raw Nano Banana file matching {pattern} in {ARTIFACT_DIR}")
    return matches[-1]


def build_contact_sheet(items: list[tuple[str, Path]], out_path: Path, cell_sz: int = 160, cols: int = 4) -> None:
    if not items:
        return
    rows = (len(items) + cols - 1) // cols
    sheet = Image.new("RGBA", (cols * cell_sz, rows * cell_sz), (20, 24, 34, 255))
    draw = ImageDraw.Draw(sheet)
    # Checkerboard background inside each cell to visually prove true clean alpha!
    chk = 12
    for idx, (lbl, path) in enumerate(items):
        r, c = divmod(idx, cols)
        x0, y0 = c * cell_sz, r * cell_sz
        for yy in range(y0 + 20, y0 + cell_sz - 4, chk):
            for xx in range(x0 + 4, x0 + cell_sz - 4, chk):
                col = (34, 40, 56, 255) if ((xx // chk + yy // chk) % 2 == 0) else (22, 26, 38, 255)
                draw.rectangle([xx, yy, min(xx + chk, x0 + cell_sz - 4), min(yy + chk, y0 + cell_sz - 4)], fill=col)
        im = Image.open(path).convert("RGBA")
        # Integer-friendly nearest upscale for pixel art inspection
        avail = cell_sz - 30
        scale = min(avail / im.width, avail / im.height)
        tw = max(1, int(round(im.width * scale)))
        th = max(1, int(round(im.height * scale)))
        im_r = im.resize((tw, th), Image.Resampling.NEAREST if im.width <= 160 else Image.Resampling.LANCZOS)
        sheet.alpha_composite(im_r, (x0 + (cell_sz - tw) // 2, y0 + 22 + (avail - th) // 2))
        draw.rectangle([x0, y0, x0 + cell_sz - 1, y0 + cell_sz - 1], outline=(160, 128, 62, 255))
        draw.text((x0 + 6, y0 + 4), f"{lbl} ({im.width}x{im.height})", fill=(242, 224, 172, 255))
    out_path.parent.mkdir(parents=True, exist_ok=True)
    sheet.convert("RGB").save(out_path, "PNG")
    print(f"  [SHEET] Wrote {out_path}")


def main() -> None:
    for d in [RAW_STAGE_DIR, OUT_UNITS, OUT_SLABS, OUT_PROPS, OUT_ENV, OUT_VFX, OUT_UI, SHEET_DIR]:
        d.mkdir(parents=True, exist_ok=True)

    manifest_entries: list[dict] = []

    def stage_raw(src: Path, name: str) -> np.ndarray:
        dst = RAW_STAGE_DIR / f"{name}.jpg"
        shutil.copy2(src, dst)
        return np.array(Image.open(src).convert("RGB"), dtype=np.uint8)

    # 1. ENVIRONMENT BACKDROP + 1:1 DEPTH + TANGENT NORMAL
    print("=== 1. Environment Backdrop & Depth/Normal ===")
    bg_src = find_latest("sanctuary_bg_albedo_raw_v2_*.jpg")
    dep_src = find_latest("sanctuary_bg_depth_map_*.jpg")
    bg_rgb = stage_raw(bg_src, "sanctuary_bg_albedo")
    dep_rgb = stage_raw(dep_src, "sanctuary_bg_depth")

    bg_1280 = np.array(Image.fromarray(bg_rgb, "RGB").resize((1280, 720), Image.Resampling.LANCZOS), dtype=np.uint8)
    dep_gray_raw = cv2.cvtColor(dep_rgb, cv2.COLOR_RGB2GRAY)
    dep_1280 = np.array(Image.fromarray(dep_gray_raw, "L").resize((1280, 720), Image.Resampling.LANCZOS), dtype=np.uint8)
    nrm_1280 = synthesize_env_normal(bg_1280, dep_1280)

    Image.fromarray(bg_1280, "RGB").save(OUT_ENV / "sanctuary_bg_albedo.png", "PNG")
    Image.fromarray(dep_1280, "L").save(OUT_ENV / "sanctuary_bg_depth.png", "PNG")
    Image.fromarray(nrm_1280, "RGB").save(OUT_ENV / "sanctuary_bg_normal.png", "PNG")
    print("  [ENV] Saved sanctuary_bg_{albedo,depth,normal}.png (1280x720)")
    for nm, has_a in [("sanctuary_bg_albedo.png", False), ("sanctuary_bg_depth.png", False), ("sanctuary_bg_normal.png", False)]:
        manifest_entries.append({
            "path": f"assets/art/hd2d/env/{nm}",
            "category": "hd2d_environment",
            "ai_generated": True,
            "generator": "Nano Banana 3 (image-generator)",
            "width": 1280,
            "height": 720,
            "has_alpha": has_a,
        })

    # 2. ALL 6 LEGENDS + ALL 6 ENEMIES (Units)
    print("\n=== 2. HD-2D Pixel Art Units (6 Legends + 6 Enemies) ===")
    unit_specs = [
        ("legend_L01", "unit_l01_kazura_raw_v2_*.jpg", "green", 64, 64),
        ("legend_L02", "unit_l02_morrigan_raw_v2_*.jpg", "green", 64, 64),
        ("legend_L03", "unit_l03_qingling_raw_v1_*.jpg", "magenta", 64, 64),
        ("legend_L04", "unit_l04_lingxia_raw_v1_*.jpg", "green", 64, 64),
        ("legend_L05", "unit_l05_rosalyn_raw_v1_*.jpg", "green", 64, 64),
        ("legend_L06", "unit_l06_vespera_raw_v3_*.jpg", "green", 64, 64),
        ("enemy_crawler", "unit_enemy_crawler_raw_v3_*.jpg", "green", 50, 44),
        ("enemy_sprinter", "enemy_sprinter_*.jpg", "green", 54, 54),
        ("enemy_golem", "enemy_golem_raw_*.jpg", "green", 58, 58),
        ("enemy_aegis_weaver", "enemy_aegis_weaver_raw_v3_*.jpg", "magenta", 58, 58),
        ("enemy_rift_stalker", "enemy_rift_stalker_v2_*.jpg", "green", 58, 58),
        ("enemy_anchor_brute", "unit_enemy_anchor_brute_raw_*.jpg", "green", 82, 82),
    ]
    unit_sheet_items: list[tuple[str, Path]] = []
    for key, pat, chroma, tw, th in unit_specs:
        src = find_latest(pat)
        rgb = stage_raw(src, key)
        rgba = key_chroma_rgba(rgb, chroma=chroma, key_interior_holes=True, label=key)
        crop = crop_to_bbox(rgba, thresh=24)
        out = place_sprite_on_canvas(crop, tw, th, bottom_pad=2, side_pad=2, top_pad=2, crisp_pixel_alpha=True)
        nrm = synthesize_sprite_normal(out, relief_strength=1.55, dome_strength=0.48)
        p_alb = OUT_UNITS / f"{key}.png"
        p_nrm = OUT_UNITS / f"{key}_normal.png"
        Image.fromarray(out, "RGBA").save(p_alb, "PNG")
        Image.fromarray(nrm, "RGB").save(p_nrm, "PNG")
        unit_sheet_items.append((key, p_alb))
        manifest_entries.append({
            "path": f"assets/art/hd2d/units/{key}.png",
            "normal_path": f"assets/art/hd2d/units/{key}_normal.png",
            "category": "hd2d_unit_sprite",
            "ai_generated": True,
            "generator": "Nano Banana 3 (image-generator)",
            "width": tw,
            "height": th,
            "has_alpha": True,
        })

    # 3. ALL 5 ISOMETRIC PHYSICAL SLABS
    print("\n=== 3. Isometric Physical Slabs (5 Types) ===")
    slab_specs = [
        ("slab_path_cobble", "slab_sunken_path_cobblestone_v3_*.jpg", 156, 98),
        ("slab_high_pedestal", "slab_high_pedestal_raw_v3_*.jpg", 156, 112),
        ("slab_anchor_pillar", "anchor_keystone_dais_slab_*.jpg", 156, 112),
        ("slab_spawn_breach", "slab_crimson_violet_breach_v2_*.jpg", 156, 102),
        ("slab_core_sanctum", "sanctuary_core_dais_slab_*.jpg", 156, 106),
    ]
    slab_sheet_items: list[tuple[str, Path]] = []
    for key, pat, tw, th in slab_specs:
        src = find_latest(pat)
        rgb = stage_raw(src, key)
        rgba = key_chroma_rgba(rgb, chroma="green", key_interior_holes=False, label=key)
        crop = crop_to_bbox(rgba, thresh=24)
        # Tight edge-to-edge fit so diamond corners land deterministically at (0, mid) .. (w, mid)
        out = resize_rgba_premultiplied(crop, tw, th, bleed=True, crisp_pixel_alpha=True)
        nrm = synthesize_sprite_normal(out, relief_strength=1.40, dome_strength=0.25)
        p_alb = OUT_SLABS / f"{key}.png"
        p_nrm = OUT_SLABS / f"{key}_normal.png"
        Image.fromarray(out, "RGBA").save(p_alb, "PNG")
        Image.fromarray(nrm, "RGB").save(p_nrm, "PNG")
        slab_sheet_items.append((key, p_alb))
        manifest_entries.append({
            "path": f"assets/art/hd2d/slabs/{key}.png",
            "normal_path": f"assets/art/hd2d/slabs/{key}_normal.png",
            "category": "hd2d_slab_tile",
            "ai_generated": True,
            "generator": "Nano Banana 3 (image-generator)",
            "width": tw,
            "height": th,
            "has_alpha": True,
        })

    # 4. LANDMARKS & ARCHITECTURAL PROPS
    print("\n=== 4. Landmarks & Architectural Props ===")
    prop_specs = [
        ("landmark_core", "prop_core_citadel_v2_*.jpg", "green", 68, 72),
        ("landmark_anchor", "prop_anchor_keystone_*.jpg", "green", 62, 68),
        ("prop_brazier", "prop_brazier_raw_*.jpg", "green", 32, 38),
        ("prop_sentinel_obelisk", "prop_sentinel_obelisk_*.jpg", "green", 36, 52),
        ("prop_sakura_tree", "prop_dusk_tree_*.jpg", "green", 56, 72),
        ("prop_pine_tree", "prop_gothic_pine_v2_*.jpg", "magenta", 52, 72),
        ("prop_windsock", "prop_war_banner_*.jpg", "green", 46, 62),
    ]
    prop_sheet_items: list[tuple[str, Path]] = []
    for key, pat, chroma, tw, th in prop_specs:
        src = find_latest(pat)
        rgb = stage_raw(src, key)
        rgba = key_chroma_rgba(rgb, chroma=chroma, key_interior_holes=True, label=key)
        crop = crop_to_bbox(rgba, thresh=24)
        out = place_sprite_on_canvas(crop, tw, th, bottom_pad=2, side_pad=2, top_pad=2, crisp_pixel_alpha=True)
        nrm = synthesize_sprite_normal(out, relief_strength=1.55, dome_strength=0.45)
        p_alb = OUT_PROPS / f"{key}.png"
        p_nrm = OUT_PROPS / f"{key}_normal.png"
        Image.fromarray(out, "RGBA").save(p_alb, "PNG")
        Image.fromarray(nrm, "RGB").save(p_nrm, "PNG")
        prop_sheet_items.append((key, p_alb))
        manifest_entries.append({
            "path": f"assets/art/hd2d/props/{key}.png",
            "normal_path": f"assets/art/hd2d/props/{key}_normal.png",
            "category": "hd2d_prop",
            "ai_generated": True,
            "generator": "Nano Banana 3 (image-generator)",
            "width": tw,
            "height": th,
            "has_alpha": True,
        })

    # 5. COMBAT VFX SPRITES & SCORCH DECAL
    print("\n=== 5. Combat VFX & Decals ===")
    vfx_black_specs = [
        ("vfx_pyro_burst", "vfx_pyro_burst_*.jpg", 96, 96),
        ("vfx_volt_arc", "vfx_volt_arc*.jpg", 96, 96),
        ("vfx_cryo_shard", "vfx_cryo_shard_*.jpg", 96, 96),
        ("vfx_corrode_splash", "vfx_corrode_splash_*.jpg", 96, 96),
        ("vfx_kinetic_slash", "vfx_kinetic_slash*.jpg", 96, 96),
        ("vfx_aether_rift", "vfx_aether_rift_*.jpg", 96, 96),
        ("vfx_overclock_sigil", "vfx_overclock_sigil*.jpg", 128, 128),
    ]
    vfx_sheet_items: list[tuple[str, Path]] = []
    for key, pat, tw, th in vfx_black_specs:
        src = find_latest(pat)
        rgb = stage_raw(src, key)
        out = extract_emissive_from_black(rgb, (tw, th), label=key)
        p_out = OUT_VFX / f"{key}.png"
        Image.fromarray(out, "RGBA").save(p_out, "PNG")
        vfx_sheet_items.append((key, p_out))
        manifest_entries.append({
            "path": f"assets/art/hd2d/vfx/{key}.png",
            "category": "hd2d_vfx",
            "ai_generated": True,
            "generator": "Nano Banana 3 (image-generator)",
            "width": tw,
            "height": th,
            "has_alpha": True,
        })

    # Scorch decal (chroma green -> opaque fractured crater)
    scorch_src = find_latest("vfx_scorch_decal*.jpg")
    scorch_rgb = stage_raw(scorch_src, "vfx_scorch_decal")
    scorch_rgba = key_chroma_rgba(scorch_rgb, chroma="green", key_interior_holes=True, label="vfx_scorch_decal")
    scorch_crop = crop_to_bbox(scorch_rgba, thresh=24)
    scorch_out = place_sprite_on_canvas(scorch_crop, 72, 40, bottom_pad=2, side_pad=2, top_pad=2, crisp_pixel_alpha=False)
    p_scorch = OUT_VFX / "vfx_scorch_decal.png"
    Image.fromarray(scorch_out, "RGBA").save(p_scorch, "PNG")
    vfx_sheet_items.append(("vfx_scorch_decal", p_scorch))
    manifest_entries.append({
        "path": "assets/art/hd2d/vfx/vfx_scorch_decal.png",
        "category": "hd2d_vfx_decal",
        "ai_generated": True,
        "generator": "Nano Banana 3 (image-generator)",
        "width": 72,
        "height": 40,
        "has_alpha": True,
    })

    # 6. LUXURY COLLECTOR BOOSTER PACK FOIL WRAPPER
    print("\n=== 6. Luxury Booster Pack Foil ===")
    bp_src = find_latest("booster_pack_foil_*.jpg")
    bp_rgb = stage_raw(bp_src, "booster_pack_foil")
    bp_rgba = key_chroma_rgba(bp_rgb, chroma="green", key_interior_holes=False, label="booster_pack_foil")
    bp_crop = crop_to_bbox(bp_rgba, thresh=20)
    bp_out = place_sprite_on_canvas(bp_crop, 512, 727, bottom_pad=6, side_pad=10, top_pad=6, crisp_pixel_alpha=False)
    p_bp = OUT_UI / "booster_pack_foil.png"
    Image.fromarray(bp_out, "RGBA").save(p_bp, "PNG")
    prop_sheet_items.append(("booster_pack_foil", p_bp))
    manifest_entries.append({
        "path": "assets/art/ui/booster_pack_foil.png",
        "category": "ui_booster_foil",
        "ai_generated": True,
        "generator": "Nano Banana 3 (image-generator)",
        "width": 512,
        "height": 727,
        "has_alpha": True,
    })

    # 7. CONTACT SHEETS & METADATA
    print("\n=== 7. Contact Sheets ===")
    build_contact_sheet(unit_sheet_items, SHEET_DIR / "sheet_01_units.png", cell_sz=168, cols=4)
    build_contact_sheet(slab_sheet_items, SHEET_DIR / "sheet_02_slabs.png", cell_sz=200, cols=3)
    build_contact_sheet(prop_sheet_items, SHEET_DIR / "sheet_03_props_and_booster.png", cell_sz=180, cols=4)
    build_contact_sheet(vfx_sheet_items, SHEET_DIR / "sheet_04_vfx.png", cell_sz=168, cols=4)

    summary_path = OUT_HD2D / "hd2d_manifest_summary.json"
    summary_path.write_text(json.dumps(manifest_entries, indent=2), encoding="utf-8")
    print(f"\n[DONE] Normalized {len(manifest_entries)} Nano Banana 3 HD-2D assets -> {OUT_HD2D}")


if __name__ == "__main__":
    main()
