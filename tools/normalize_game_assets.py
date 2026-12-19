#!/usr/bin/env python3
"""Deterministic Asset Normalization Pipeline for SHIFTWARD.

Transforms staged raw Nano Banana plates in `.godot/art_work/raw/` into
production-ready, zero-halo, engine-ready raster assets:
  1. 6 Luxury Spell & Slab Rune G-Buffers (`assets/art/cards/gbuffer/C05..C10_*.png`)
     at exact 512x727 matching `L01..L06` and existing `C05..C10_frame.png`.
  2. Re-rendered `media/spells_luxury_contact_sheet.png` (3x2 studio composite).
  3. 7 Sculpted Obsidian-and-Gold UI Chrome / Card Back / Title Crest RGBA PNGs
     in `assets/art/ui/` with exterior flood-fill chroma matting, unmixing +
     14px green despill, exact Euclidean Voronoi RGB bleed, and modal 9-slice
     mid-edge straightening.
  4. 8 Sculpted Obsidian-and-Gold Relic Medallion Icons (`R01..R08`) rendered at
     4x supersampling (512x512 -> 128x128 RGBA) using real sampled brushed gold
     and obsidian textures.

Preservation Lock:
  NEVER touches `assets/art/legends/`, `assets/art/cards/frames/`, or `assets/voxels/`.
"""

from __future__ import annotations

import math
import os
import random
from pathlib import Path

os.environ.setdefault("OMP_NUM_THREADS", "1")
os.environ.setdefault("OPENBLAS_NUM_THREADS", "1")

import cv2
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy.ndimage import distance_transform_edt

ROOT = Path(__file__).resolve().parent.parent
RAW_DIR = ROOT / ".godot" / "art_work" / "raw"
SPELL_FRAME_DIR = ROOT / "assets" / "art" / "cards" / "frames"
SPELL_GBUF_DIR = ROOT / "assets" / "art" / "cards" / "gbuffer"
UI_DIR = ROOT / "assets" / "art" / "ui"
RELIC_DIR = UI_DIR / "relics"
MEDIA_DIR = ROOT / "media"

CARD_W, CARD_H = 512, 727
FRAME_W, FRAME_H = 732, 1039

# Tuned per-spell focal framing so hero silhouettes sit squarely inside the
# sculpted frame's open window (y = 21.3% .. 71.4% of card height).
# (zoom, y_center_frac, focal_cx_frac, focal_cy_frac, normal_broad, normal_fine)
SPELL_FRAMING: dict[str, tuple[float, float, float, float, float, float]] = {
    "C05": (1.00, 0.49, 0.52, 0.46, 3.6, 1.45),  # Faultline Spark (magma eruption core)
    "C06": (1.00, 0.46, 0.50, 0.43, 3.4, 1.60),  # Tectonic Surge (armillary + cyan crystal)
    "C07": (1.00, 0.46, 0.50, 0.45, 3.6, 1.50),  # Overdrive Conduit (twin obelisks + crystal)
    "C08": (1.05, 0.49, 0.50, 0.47, 3.3, 1.55),  # Draft Blueprint (codex + holo plans)
    "C09": (1.00, 0.44, 0.50, 0.46, 3.5, 1.50),  # Oil Pour (hanging crucible + burning slab)
    "C10": (1.00, 0.53, 0.50, 0.48, 3.4, 1.55),  # Haste Masonry (clockwork slab + wind ribbons)
}


def smoothstep(edge0: float, edge1: float, x: np.ndarray) -> np.ndarray:
    t = np.clip((x - edge0) / max(edge1 - edge0, 1e-6), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def voronoi_rgb_bleed(rgb_u8: np.ndarray, alpha_u8: np.ndarray, seed_thresh: int = 180) -> np.ndarray:
    """Propagate nearest clean solid foreground RGB outward into all transparent pixels.

    Uses exact Euclidean distance transform so mipmaps and bilinear filtering
    never sample green, black, or white halo colors across alpha boundaries.
    """
    src_mask = alpha_u8 >= seed_thresh
    if not np.any(src_mask):
        src_mask = alpha_u8 >= 16
    if not np.any(src_mask):
        return rgb_u8.copy()
    if np.all(src_mask):
        return rgb_u8.copy()

    _, indices = distance_transform_edt(~src_mask, return_distances=True, return_indices=True)
    bled = rgb_u8[indices[0], indices[1]]
    out = rgb_u8.copy()
    fill_mask = alpha_u8 < 16
    out[fill_mask] = bled[fill_mask]
    return out


def key_chroma_green_with_bleed(rgb_u8: np.ndarray, label: str = "") -> np.ndarray:
    """Exterior flood-fill chroma key with AA alpha, unmixing, 14px despill & Voronoi RGB bleed."""
    h, w, _ = rgb_u8.shape
    rf = rgb_u8[:, :, 0].astype(np.float32)
    gf = rgb_u8[:, :, 1].astype(np.float32)
    bf = rgb_u8[:, :, 2].astype(np.float32)
    g_exc = gf - np.maximum(rf, bf)

    # 1. Exterior flood-fill strictly from image borders (never eats interior colors)
    strong_green = ((g_exc > 42.0) & (gf > 95.0)).astype(np.uint8)
    num_g, g_labels, g_stats, _ = cv2.connectedComponentsWithStats(strong_green, connectivity=8)
    border_labels = set(
        int(v)
        for v in np.concatenate([g_labels[0, :], g_labels[-1, :], g_labels[:, 0], g_labels[:, -1]])
        if v > 0
    )
    exterior_bg = np.isin(g_labels, list(border_labels))

    enclosed_green = 0
    for lbl_id in range(1, num_g):
        if lbl_id not in border_labels and g_stats[lbl_id, cv2.CC_STAT_AREA] >= 3:
            enclosed_green += int(g_stats[lbl_id, cv2.CC_STAT_AREA])

    # 2. Smooth anti-aliased alpha along the 5px dilated silhouette boundary
    k5 = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (11, 11))
    band = (cv2.dilate(exterior_bg.astype(np.uint8), k5) > 0) & (~exterior_bg)

    alpha = np.ones((h, w), dtype=np.float32)
    alpha[exterior_bg] = 0.0
    if np.any(band):
        edge_a = 1.0 - smoothstep(10.0, 92.0, g_exc[band])
        alpha[band] = edge_a

    # 3. Remove stray tiny opaque specks outside main foreground component(s)
    fg_bin = (alpha > 0.12).astype(np.uint8)
    num_f, f_labels, f_stats, _ = cv2.connectedComponentsWithStats(fg_bin, connectivity=8)
    if num_f > 2:
        areas = f_stats[1:, cv2.CC_STAT_AREA]
        max_area = int(areas.max())
        keep_ids = [idx + 1 for idx, ar in enumerate(areas) if ar >= max(24, int(max_area * 0.005))]
        keep_mask = np.isin(f_labels, keep_ids)
        alpha[~keep_mask] = 0.0

    # 4. Unmix pure-green background along semi-transparent AA edge pixels
    out_rgb = rgb_u8.astype(np.float32).copy()
    aa_mask = (alpha > 0.02) & (alpha < 0.98)
    if np.any(aa_mask):
        a_safe = np.maximum(alpha[aa_mask], 0.25)
        out_rgb[aa_mask, 0] = np.clip(out_rgb[aa_mask, 0] / a_safe, 0.0, 255.0)
        out_rgb[aa_mask, 1] = np.clip((out_rgb[aa_mask, 1] - (1.0 - alpha[aa_mask]) * 255.0) / a_safe, 0.0, 255.0)
        out_rgb[aa_mask, 2] = np.clip(out_rgb[aa_mask, 2] / a_safe, 0.0, 255.0)

    # 5. Complete green despill along a 14px border zone around all transparent regions
    k_despill = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (29, 29))  # ~14px radius
    non_opaque = (alpha < 0.98).astype(np.uint8)
    despill_zone = cv2.dilate(non_opaque, k_despill) > 0
    if np.any(despill_zone):
        r_z = out_rgb[despill_zone, 0]
        g_z = out_rgb[despill_zone, 1]
        b_z = out_rgb[despill_zone, 2]
        g_cap = np.maximum(r_z, b_z) * 0.94 + 2.0
        out_rgb[despill_zone, 1] = np.minimum(g_z, g_cap)

    out_rgb_u8 = np.clip(np.rint(out_rgb), 0, 255).astype(np.uint8)
    alpha_u8 = np.clip(np.rint(alpha * 255.0), 0, 255).astype(np.uint8)

    # 6. Exact Euclidean nearest-neighbor Voronoi RGB color bleed into alpha == 0 pixels
    bled_rgb = voronoi_rgb_bleed(out_rgb_u8, alpha_u8, seed_thresh=180)

    # Safety metric: check residual green excess in visible pixels
    vis = alpha_u8 >= 128
    vis_g_exc = bled_rgb[vis, 1].astype(np.int32) - np.maximum(bled_rgb[vis, 0], bled_rgb[vis, 2]).astype(np.int32)
    resid = int((vis_g_exc > 20).sum())
    if label:
        print(f"  [KEY] {label}: size={w}x{h} enclosed_green={enclosed_green}px residual_vis_green(>20)={resid}px")

    return np.dstack([bled_rgb, alpha_u8])


def enforce_zero_green_fringe(rgba: np.ndarray) -> np.ndarray:
    """Post-resize cleanup for chroma-keyed UI plates: removes faint green AA fringe & re-bleeds."""
    out = rgba.copy()
    a = out[:, :, 3]
    a[a < 10] = 0
    edge = (a > 0) & (a < 245)
    if np.any(edge):
        r = out[edge, 0].astype(np.float32)
        g = out[edge, 1].astype(np.float32)
        b = out[edge, 2].astype(np.float32)
        g_cap = np.maximum(r, b) * 0.94 + 2.0
        out[edge, 1] = np.clip(np.rint(np.minimum(g, g_cap)), 0, 255).astype(np.uint8)
    out[:, :, 3] = a
    out[:, :, :3] = voronoi_rgb_bleed(out[:, :, :3], a, seed_thresh=200)
    return out


def crop_to_content_bbox(rgba: np.ndarray, alpha_thresh: int = 16) -> np.ndarray:
    alpha = rgba[:, :, 3]
    ys, xs = np.where(alpha > alpha_thresh)
    if ys.size == 0:
        raise ValueError("Empty alpha mask after chroma keying")
    y0, y1 = int(ys.min()), int(ys.max()) + 1
    x0, x1 = int(xs.min()), int(xs.max()) + 1
    return rgba[y0:y1, x0:x1]


def resize_rgba_premultiplied(rgba: np.ndarray, target_w: int, target_h: int) -> np.ndarray:
    """Premultiplied Lanczos resize so RGB bleed never darkens/tints semi-transparent edges."""
    rgb = rgba[:, :, :3].astype(np.float32)
    a = rgba[:, :, 3:4].astype(np.float32) / 255.0
    pm = np.concatenate([rgb * a, a * 255.0], axis=-1)
    pm_img = Image.fromarray(np.clip(np.rint(pm), 0, 255).astype(np.uint8), "RGBA")
    pm_res = np.array(pm_img.resize((target_w, target_h), Image.Resampling.LANCZOS), dtype=np.float32)
    a_out = pm_res[:, :, 3:4] / 255.0
    rgb_out = np.zeros_like(pm_res[:, :, :3])
    nz = a_out[:, :, 0] > 0.008
    rgb_out[nz] = np.clip(pm_res[nz, :3] / np.maximum(a_out[nz, :], 0.008), 0.0, 255.0)
    out_rgb_u8 = np.clip(np.rint(rgb_out), 0, 255).astype(np.uint8)
    out_a_u8 = np.clip(np.rint(pm_res[:, :, 3]), 0, 255).astype(np.uint8)
    out_rgb_u8 = voronoi_rgb_bleed(out_rgb_u8, out_a_u8, seed_thresh=180)
    return np.dstack([out_rgb_u8, out_a_u8])


def place_centered_rgba(crop: np.ndarray, canvas_w: int, canvas_h: int, pad: int = 2, preserve_aspect: bool = False) -> np.ndarray:
    ch, cw = crop.shape[:2]
    max_w = canvas_w - 2 * pad
    max_h = canvas_h - 2 * pad
    if preserve_aspect:
        scale = min(max_w / cw, max_h / ch)
        tw = max(1, int(round(cw * scale)))
        th = max(1, int(round(ch * scale)))
    else:
        tw, th = max_w, max_h
    resized = resize_rgba_premultiplied(crop, tw, th)
    canvas = np.zeros((canvas_h, canvas_w, 4), dtype=np.uint8)
    ox = (canvas_w - tw) // 2
    oy = (canvas_h - th) // 2
    canvas[oy : oy + th, ox : ox + tw] = resized
    # Re-bleed RGB outward across the transparent breathing margin
    canvas[:, :, :3] = voronoi_rgb_bleed(canvas[:, :, :3], canvas[:, :, 3], seed_thresh=180)
    return canvas


def splice_modal_straight_rails(rgba: np.ndarray) -> np.ndarray:
    """Replace the 4 centered diamond medallions on `ui_panel_modal_ornate.png`
    with pure straight double-gold rails sampled cleanly between corners & center,
    keeping corner baroque rosettes ([0..70], [186..256]) 100% intact for 9-slice.
    """
    out = rgba.astype(np.float32).copy()
    rail_depth = 38
    s0, s1 = 72, 92      # Pure straight sample window (left/top side)
    r0, r1 = 164, 182    # Matching straight sample window (right/bottom side)
    rep_start, rep_end = 82, 174
    feather = 8

    def _cosine_blend(length: int) -> np.ndarray:
        w = np.ones(length, dtype=np.float32)
        if feather > 0:
            t = np.linspace(0.0, 1.0, feather, dtype=np.float32)
            ramp = 0.5 - 0.5 * np.cos(math.pi * t)
            w[:feather] = ramp
            w[-feather:] = ramp[::-1]
        return w

    w_span = rep_end - rep_start
    wx = _cosine_blend(w_span)  # shape (w_span,)

    # Helper to blend both top/bottom horizontal strips
    for y_slice in (slice(0, rail_depth), slice(256 - rail_depth, 256)):
        strip = out[y_slice, :, :]
        prof_a = np.median(strip[:, s0:s1, :], axis=1)  # (rail_depth, 4)
        prof_b = np.median(strip[:, r0:r1, :], axis=1)  # (rail_depth, 4)
        t_lr = np.linspace(0.0, 1.0, w_span, dtype=np.float32)[None, :, None]
        synth = prof_a[:, None, :] * (1.0 - t_lr) + prof_b[:, None, :] * t_lr
        # Subtle matched obsidian/brass grain so the rail never reads flat-plastic
        m = wx[None, :, None]
        out[y_slice, rep_start:rep_end, :] = strip[:, rep_start:rep_end, :] * (1.0 - m) + synth * m

    # Helper to blend left/right vertical strips
    for x_slice in (slice(0, rail_depth), slice(256 - rail_depth, 256)):
        strip = out[:, x_slice, :]
        prof_a = np.median(strip[s0:s1, :, :], axis=0)  # (rail_depth, 4)
        prof_b = np.median(strip[r0:r1, :, :], axis=0)  # (rail_depth, 4)
        t_tb = np.linspace(0.0, 1.0, w_span, dtype=np.float32)[:, None, None]
        synth = prof_a[None, :, :] * (1.0 - t_tb) + prof_b[None, :, :] * t_tb
        m = wx[:, None, None]
        out[rep_start:rep_end, x_slice, :] = strip[rep_start:rep_end, :, :] * (1.0 - m) + synth * m

    res = np.clip(np.rint(out), 0, 255).astype(np.uint8)
    # Restore clean 2px transparent outer margin & re-bleed RGB outward
    res[:2, :, 3] = 0
    res[-2:, :, 3] = 0
    res[:, :2, 3] = 0
    res[:, -2:, 3] = 0
    res[:, :, :3] = voronoi_rgb_bleed(res[:, :, :3], res[:, :, 3], seed_thresh=180)
    return res


def extract_brushed_gold_texture(raw_btn_gold_rgb: np.ndarray, target_w: int, target_h: int) -> np.ndarray:
    """Sample real satin brushed antique-gold patch from `raw_ui_btn_gold.jpg`."""
    patch = raw_btn_gold_rgb[310:450, 320:1020].astype(np.float32)
    # Flatten very broad lighting tilt while retaining authentic brushed streaks & grain
    broad = cv2.GaussianBlur(patch, (0, 0), sigmaX=45.0, sigmaY=32.0)
    mean_rgb = patch.mean(axis=(0, 1), keepdims=True)
    detail = patch - broad
    # Build tileable-feeling texture by gentle resize + subtle horizontal brushed enhancement
    tex = np.clip(mean_rgb + detail * 1.15, 0.0, 255.0)
    tex_res = cv2.resize(tex, (target_w, target_h), interpolation=cv2.INTER_AREA)
    # Normalize luma variation around 1.0 for clean color-ramp modulation
    luma = 0.299 * tex_res[:, :, 0] + 0.587 * tex_res[:, :, 1] + 0.114 * tex_res[:, :, 2]
    grain = np.clip(luma / max(float(luma.mean()), 1.0), 0.78, 1.24)
    return grain


def build_gold_primary_button(obs_btn_rgba: np.ndarray, raw_btn_gold_rgb: np.ndarray) -> np.ndarray:
    """Forge a clean straight-edged 9-slice brushed antique-gold primary CTA button
    using `ui_btn_obsidian_slate.png`'s exact riveted bevel geometry + alpha mask
    and real brushed gold grain sampled from `raw_ui_btn_gold.jpg`.
    """
    h, w = obs_btn_rgba.shape[:2]
    rgb = obs_btn_rgba[:, :, :3].astype(np.float32)
    alpha = obs_btn_rgba[:, :, 3]
    luma = (0.299 * rgb[:, :, 0] + 0.587 * rgb[:, :, 1] + 0.114 * rgb[:, :, 2]) / 255.0
    warmth = (rgb[:, :, 0] - rgb[:, :, 2]) / 255.0

    # Segment interior dark obsidian slate face vs outer brass riveted frame
    fg = (alpha > 128).astype(np.uint8)
    dist_in = cv2.distanceTransform(fg, cv2.DIST_L2, 5)

    # Pure slate pixels are cool (low warmth) and inside the outer bevel frame
    slate_raw = (1.0 - smoothstep(0.04, 0.16, warmth)) * smoothstep(9.0, 14.0, dist_in)
    # Exclude bright brass highlight studs or rivets inside corner margin
    slate_mask = cv2.GaussianBlur(slate_raw.astype(np.float32), (5, 5), 1.0)
    slate_mask = np.clip(slate_mask, 0.0, 1.0)

    # Distance strictly inside the plaque cavity for inner bronze groove + bevel shading
    plaque_bin = (slate_mask > 0.45).astype(np.uint8)
    dist_plaque = cv2.distanceTransform(plaque_bin, cv2.DIST_L2, 5)

    # Real brushed gold grain from raw_ui_btn_gold.jpg + subtle slate micro-relief from original
    gold_grain = extract_brushed_gold_texture(raw_btn_gold_rgb, w, h)
    slate_med = cv2.GaussianBlur(luma, (0, 0), 5.0)
    slate_relief = np.clip(1.0 + (luma - slate_med) * 0.85, 0.86, 1.14)
    grain = np.clip(gold_grain * 0.82 + slate_relief * 0.18, 0.80, 1.22)

    # Smooth warm metallic vertical/radial sheen (#C68E2E edges -> #ECC76E bright center)
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    nx = (xx / max(w - 1, 1)) * 2.0 - 1.0
    ny = (yy / max(h - 1, 1)) * 2.0 - 1.0
    # Upper-left key light sheen bias so #0E1117 button text pops with strong contrast
    center_sheen = np.exp(-((nx * 0.62) ** 2 + ((ny + 0.10) * 1.18) ** 2) * 0.92)
    vert_grad = np.clip(1.0 - (ny * 0.5 + 0.5), 0.0, 1.0)
    gold_t = np.clip(center_sheen * 0.65 + vert_grad * 0.35, 0.0, 1.0)

    c_dark_gold = np.array([198.0, 142.0, 46.0], dtype=np.float32)   # #C68E2E
    c_mid_gold = np.array([228.0, 184.0, 86.0], dtype=np.float32)    # #E4B856
    c_hi_gold = np.array([242.0, 206.0, 118.0], dtype=np.float32)    # #F2CE76
    c_groove = np.array([58.0, 38.0, 14.0], dtype=np.float32)        # #3A260E deep aged bronze
    c_spec = np.array([255.0, 241.0, 190.0], dtype=np.float32)       # #FFF1BE

    # Interior brushed gold plaque color
    t1 = np.clip(gold_t * 2.0, 0.0, 1.0)[..., None]
    t2 = np.clip((gold_t - 0.5) * 2.0, 0.0, 1.0)[..., None]
    plaque_col = c_dark_gold * (1.0 - t1) + c_mid_gold * t1
    plaque_col = plaque_col * (1.0 - t2) + c_hi_gold * t2
    plaque_col *= grain[..., None]

    # Crisp dark aged-bronze inner groove hugging the plaque perimeter (0..7px)
    groove_band = (1.0 - smoothstep(1.2, 7.2, dist_plaque)) * slate_mask
    plaque_col = plaque_col * (1.0 - groove_band[..., None] * 0.88) + c_groove * (groove_band[..., None] * 0.88)

    # Subtle upper-left specular inner lip inside the plaque
    inner_lip = np.exp(-(((dist_plaque - 8.0) / 2.0) ** 2)) * np.clip(0.60 - ny * 0.45 - nx * 0.18, 0.0, 1.0)
    plaque_col = plaque_col * (1.0 - inner_lip[..., None] * 0.50) + c_spec * (inner_lip[..., None] * 0.50)

    # Outer brass frame & riveted brackets: strong sculptural contrast so rivets & bevels pop
    frame_luma = np.clip((luma - 0.04) * 1.62, 0.0, 1.0)
    f_t1 = np.clip(frame_luma / 0.48, 0.0, 1.0)[..., None]
    f_t2 = np.clip((frame_luma - 0.48) / 0.52, 0.0, 1.0)[..., None]
    f_sh = np.array([52.0, 34.0, 12.0], dtype=np.float32)
    f_md = np.array([172.0, 128.0, 48.0], dtype=np.float32)
    f_hi = np.array([250.0, 224.0, 142.0], dtype=np.float32)
    frame_col = f_sh * (1.0 - f_t1) + f_md * f_t1
    frame_col = frame_col * (1.0 - f_t2) + f_hi * f_t2
    # Add directional upper-left shine across brass frame
    frame_col *= np.clip(0.88 + 0.22 * (0.5 - ny * 0.55 - nx * 0.25), 0.76, 1.18)[..., None]

    # Combine forged gold frame + deep recessed bronze groove seam + brushed gold plaque
    composed = frame_col * (1.0 - slate_mask[..., None]) + plaque_col * slate_mask[..., None]

    # Strong aged-bronze seam right at frame/plaque boundary for crisp tactile depth
    seam = np.exp(-(((slate_mask - 0.48) / 0.19) ** 2)) * 0.78
    composed = composed * (1.0 - seam[..., None]) + c_groove * seam[..., None]

    # Crisp #FFF1BE upper-left specular outer rim highlight
    outer_rim = ((dist_in >= 0.8) & (dist_in <= 3.0)).astype(np.float32)
    ul_bias = np.clip(0.75 - ny * 0.65 - nx * 0.28, 0.0, 1.0)
    rim_amt = cv2.GaussianBlur(outer_rim * ul_bias, (3, 3), 0.6) * 0.62
    composed = composed * (1.0 - rim_amt[..., None]) + c_spec * rim_amt[..., None]

    # Gentle unsharp polish so rivets & bevels feel razor-forged
    blur = cv2.GaussianBlur(composed, (0, 0), 0.9)
    composed = np.clip(composed * 1.16 - blur * 0.16, 0.0, 255.0)

    out_rgb_u8 = np.clip(np.rint(composed), 0, 255).astype(np.uint8)
    out_rgb_u8 = voronoi_rgb_bleed(out_rgb_u8, alpha, seed_thresh=180)
    return np.dstack([out_rgb_u8, alpha])


def normalize_spell_card(cid: str) -> tuple[Image.Image, Image.Image]:
    """Crop, sharpen, vignette, and generate 4 calibrated G-buffer maps for one spell card."""
    raw_path = RAW_DIR / f"raw_spell_{cid}.jpg"
    if not raw_path.is_file():
        raise FileNotFoundError(f"Missing raw spell plate: {raw_path}")

    zoom, y_center_frac, fcx, fcy, n_broad, n_fine = SPELL_FRAMING[cid]
    src = Image.open(raw_path).convert("RGB")
    sw, sh = src.size

    # Scale to cover 512x727 with optional zoom centered on focal window
    scale = max(CARD_W / sw, CARD_H / sh) * zoom
    rw = max(CARD_W, int(round(sw * scale)))
    rh = max(CARD_H, int(round(sh * scale)))
    resized = src.resize((rw, rh), Image.Resampling.LANCZOS)

    x0 = max(0, min(rw - CARD_W, int(round(rw * 0.5 - CARD_W * 0.5))))
    y0 = max(0, min(rh - CARD_H, int(round(rh * y_center_frac - CARD_H * 0.5))))
    cropped = np.array(resized.crop((x0, y0, x0 + CARD_W, y0 + CARD_H)), dtype=np.float32)

    # Subtle unsharp clarity pass so brushwork sparkles at 134x190px hand size
    gauss = cv2.GaussianBlur(cropped, (0, 0), sigmaX=1.05, sigmaY=1.05)
    sharp = cropped + (cropped - gauss) * 0.34

    # Subtle top (y < 14%) and bottom (y > 75%) dark vignette feathering behind frame plaques
    yy, xx = np.mgrid[0:CARD_H, 0:CARD_W].astype(np.float32)
    yn = yy / (CARD_H - 1.0)
    xn = xx / (CARD_W - 1.0)
    top_vig = 1.0 - 0.38 * (1.0 - smoothstep(0.0, 0.16, yn))
    bot_vig = 1.0 - 0.44 * smoothstep(0.73, 0.99, yn)
    side_vig = 1.0 - 0.18 * (smoothstep(0.36, 0.50, np.abs(xn - 0.5)))
    vig = np.clip(top_vig * bot_vig * side_vig, 0.40, 1.0)

    albedo_f = np.clip(sharp * vig[..., None], 0.0, 255.0)
    albedo_u8 = np.clip(np.rint(albedo_f), 0, 255).astype(np.uint8)

    # 2. Calibrated Relief Depth Map (`[12..246]`, edge-preserving anti-tear smooth)
    luma_raw = (0.299 * albedo_f[:, :, 0] + 0.587 * albedo_f[:, :, 1] + 0.114 * albedo_f[:, :, 2]) / 255.0
    luma_bi = cv2.bilateralFilter((luma_raw * 255.0).astype(np.uint8), d=9, sigmaColor=34, sigmaSpace=22).astype(np.float32) / 255.0

    # Saturation / warm emissive salience so flames, crystals, lightning, & brass jump forward
    mx = albedo_f.max(axis=2) / 255.0
    mn = albedo_f.min(axis=2) / 255.0
    sat = (mx - mn) / np.maximum(mx, 0.05)
    salience = np.clip(sat * luma_raw * 1.65, 0.0, 1.0)
    salience_s = cv2.GaussianBlur(salience, (0, 0), 3.0)

    # Central focal distance dome anchored inside open window
    r_f = np.sqrt(((xn - fcx) / 0.40) ** 2 + ((yn - fcy) / 0.29) ** 2)
    focal_dome = np.exp(-(r_f * r_f) * 0.72)

    depth_raw = luma_bi * 0.46 + focal_dome * 0.34 + salience_s * 0.20
    # Damp behind header/bottom plaques so frame planes feel naturally stacked
    depth_raw *= (0.45 + 0.55 * vig)
    depth_smooth = cv2.bilateralFilter(depth_raw.astype(np.float32), d=9, sigmaColor=0.14, sigmaSpace=20)
    depth_smooth = cv2.GaussianBlur(depth_smooth, (0, 0), 1.6)

    p2, p98 = np.percentile(depth_smooth, [2.0, 98.0])
    depth_n_f = np.clip((depth_smooth - p2) / max(p98 - p2, 1e-4), 0.0, 1.0).astype(np.float32)
    depth_u8 = np.clip(np.rint(12.0 + depth_n_f * 234.0), 12, 246).astype(np.uint8)

    # 3. Calibrated OpenGL (+Y up) Tangent-Space Normal Map (float pre-quantization + normalized Sobel!)
    # OpenCV Sobel kernel weight sums: ksize=5 -> 48.0, ksize=3 -> 8.0.
    gx_b = (cv2.Sobel(depth_n_f, cv2.CV_32F, 1, 0, ksize=5) / 48.0) * n_broad
    gy_b = (cv2.Sobel(depth_n_f, cv2.CV_32F, 0, 1, ksize=5) / 48.0) * n_broad

    luma_fine = cv2.bilateralFilter(luma_raw.astype(np.float32), d=5, sigmaColor=0.08, sigmaSpace=8)
    gx_f = (cv2.Sobel(luma_fine, cv2.CV_32F, 1, 0, ksize=3) / 8.0) * n_fine
    gy_f = (cv2.Sobel(luma_fine, cv2.CV_32F, 0, 1, ksize=3) / 8.0) * n_fine

    # OpenGL +Y up: image +Y is downward -> nx = -dh/dx, ny = +dh/dy_img
    nx = -(gx_b + gx_f)
    ny = +(gy_b + gy_f)
    nz = np.ones_like(depth_n_f)
    inv_len = 1.0 / np.sqrt(nx * nx + ny * ny + nz * nz + 1e-6)
    norm_rgb = np.stack(
        [
            (nx * inv_len) * 0.5 + 0.5,
            (ny * inv_len) * 0.5 + 0.5,
            (nz * inv_len) * 0.5 + 0.5,
        ],
        axis=-1,
    )
    normal_u8 = np.clip(np.rint(norm_rgb * 255.0), 0, 255).astype(np.uint8)

    # 4. Clean Focal Foreground Energy / Subject Mask (bright on glowing magic, dark on vignette)
    window_env = smoothstep(0.11, 0.24, yn) * (1.0 - smoothstep(0.68, 0.80, yn))
    window_env *= smoothstep(0.05, 0.16, xn) * (1.0 - smoothstep(0.84, 0.95, xn))
    energy = smoothstep(0.16, 0.72, luma_raw * 0.68 + salience * 0.55 + focal_dome * 0.14)
    mask_f = np.clip(energy * window_env, 0.0, 1.0)
    # Soft feather for clean foil/SAR transitions without hard islands
    mask_f = cv2.GaussianBlur(mask_f.astype(np.float32), (0, 0), 2.4)
    m_p99 = max(float(np.percentile(mask_f, 99.2)), 0.35)
    mask_u8 = np.clip(np.rint((mask_f / m_p99) * 255.0), 0, 255).astype(np.uint8)

    SPELL_GBUF_DIR.mkdir(parents=True, exist_ok=True)
    albedo_img = Image.fromarray(albedo_u8, "RGB")
    albedo_img.save(SPELL_GBUF_DIR / f"{cid}_albedo.png", "PNG", optimize=True)
    Image.fromarray(depth_u8, "L").save(SPELL_GBUF_DIR / f"{cid}_depth.png", "PNG", optimize=True)
    Image.fromarray(normal_u8, "RGB").save(SPELL_GBUF_DIR / f"{cid}_normal.png", "PNG", optimize=True)
    Image.fromarray(mask_u8, "L").save(SPELL_GBUF_DIR / f"{cid}_mask.png", "PNG", optimize=True)

    frame_path = SPELL_FRAME_DIR / f"{cid}_frame.png"
    frame_img = Image.open(frame_path).convert("RGBA")
    print(f"  [SPELL] {cid}: depth=[{depth_u8.min()}..{depth_u8.max()}] mask=[{mask_u8.min()}..{mask_u8.max()}]")
    return albedo_img, frame_img


def build_spell_contact_sheet(pairs: list[tuple[Image.Image, Image.Image]]) -> None:
    tiles = []
    for albedo_img, frame_img in pairs:
        comp = albedo_img.resize((FRAME_W, FRAME_H), Image.Resampling.LANCZOS).convert("RGBA")
        comp = Image.alpha_composite(comp, frame_img)
        tiles.append(comp.resize((280, 397), Image.Resampling.LANCZOS))

    sheet = Image.new("RGB", (280 * 3 + 40, 397 * 2 + 30), (10, 14, 22))
    for i, tile in enumerate(tiles):
        r, c = divmod(i, 3)
        sheet.paste(tile.convert("RGB"), (10 + c * 290, 10 + r * 407))
    MEDIA_DIR.mkdir(parents=True, exist_ok=True)
    out = MEDIA_DIR / "spells_luxury_contact_sheet.png"
    sheet.save(out, "PNG", optimize=True)
    print(f"  [SHEET] {out}")


# ---------------------------------------------------------------------------
# 4x-Supersampled Sculpted Obsidian-and-Gold Relic Medallions (R01..R08)
# ---------------------------------------------------------------------------

def _hex_rgb(hx: str) -> tuple[int, int, int]:
    hx = hx.lstrip("#")
    return (int(hx[0:2], 16), int(hx[2:4], 16), int(hx[4:6], 16))


def _mix_rgb(a: tuple[int, int, int], b: tuple[int, int, int], t: float) -> tuple[int, int, int]:
    t = max(0.0, min(1.0, t))
    return (
        int(round(a[0] + (b[0] - a[0]) * t)),
        int(round(a[1] + (b[1] - a[1]) * t)),
        int(round(a[2] + (b[2] - a[2]) * t)),
    )


class _CompositeDraw:
    """Routes every Pillow draw primitive via a scratch RGBA layer + alpha_composite.

    Pillow's ImageDraw.Draw(rgba_img, "RGBA") overwrites destination alpha instead of
    Porter-Duff compositing; this wrapper guarantees true source-over blending.
    """

    def __init__(self, target: Image.Image) -> None:
        self._target = target

    def __getattr__(self, name: str):
        def _draw(*args, **kwargs):
            lay = Image.new("RGBA", self._target.size, (0, 0, 0, 0))
            getattr(ImageDraw.Draw(lay), name)(*args, **kwargs)
            self._target.alpha_composite(lay)
        return _draw


def _add_glow(canvas: Image.Image, draw_fn, blur_r: float = 16.0, strength: float = 1.0) -> None:
    layer = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    d = _CompositeDraw(layer)
    draw_fn(d)
    blurred = layer.filter(ImageFilter.GaussianBlur(blur_r))
    if strength != 1.0:
        arr = np.array(blurred, dtype=np.float32)
        arr[:, :, 3] = np.clip(arr[:, :, 3] * strength, 0.0, 255.0)
        blurred = Image.fromarray(arr.astype(np.uint8), "RGBA")
    canvas.alpha_composite(blurred)


def _sample_obsidian_tile(raw_panel_rgb: np.ndarray, size: int) -> np.ndarray:
    """Sample matte dark obsidian grain from center of `raw_ui_panel_obsidian.jpg`."""
    h, w, _ = raw_panel_rgb.shape
    patch = raw_panel_rgb[h // 4 : 3 * h // 4, w // 4 : 3 * w // 4].astype(np.float32)
    tile = cv2.resize(patch, (size, size), interpolation=cv2.INTER_AREA)
    # Enhance subtle stone grain while keeping interior calm and dark
    med = cv2.GaussianBlur(tile, (0, 0), 28.0)
    grained = np.clip(np.array([15.0, 20.0, 29.0])[None, None, :] + (tile - med) * 1.35, 6.0, 46.0)
    return grained


def _render_medallion_base(
    size: int,
    accent_hex: str,
    raw_btn_gold_rgb: np.ndarray,
    raw_panel_rgb: np.ndarray,
) -> Image.Image:
    """Render shared 512x512 sculpted circular obsidian-and-brushed-gold medallion."""
    yy, xx = np.mgrid[0:size, 0:size].astype(np.float32)
    cx = cy = (size - 1) * 0.5
    dx = xx - cx
    dy = yy - cy
    r = np.sqrt(dx * dx + dy * dy)
    ang = np.arctan2(dy, dx)

    r_outer = 228.0
    r_inner_bezel = 192.0
    r_groove_in = 183.0
    r_inner_ring = 175.0

    # Key light from upper-left (-0.52, -0.46, 0.72) matching Art Direction Brief
    lx, ly, lz = -0.52, -0.46, 0.72
    l_norm = math.sqrt(lx * lx + ly * ly + lz * lz)
    lx, ly, lz = lx / l_norm, ly / l_norm, lz / l_norm

    # Real brushed antique-gold texture grain + dark obsidian stone dish
    gold_grain = extract_brushed_gold_texture(raw_btn_gold_rgb, size, size)
    obsidian_tex = _sample_obsidian_tile(raw_panel_rgb, size)
    acc = np.array(_hex_rgb(accent_hex), dtype=np.float32)

    out_rgb = np.zeros((size, size, 3), dtype=np.float32)
    out_a = np.zeros((size, size), dtype=np.float32)

    # Outer soft alpha edge
    outer_alpha = 1.0 - smoothstep(r_outer - 1.5, r_outer + 1.5, r)
    out_a = np.maximum(out_a, outer_alpha)

    # 1. Outer sculpted torus gold bezel (r = 192..228)
    bezel_mask = (r >= r_inner_bezel) & (r <= r_outer + 1.5)
    t_b = np.clip((r - r_inner_bezel) / (r_outer - r_inner_bezel), 0.0, 1.0)
    # Analytically bevelled torus cross-section
    prof = np.sin(t_b * math.pi)
    slope_r = np.cos(t_b * math.pi) * 0.92
    nx_b = np.cos(ang) * slope_r
    ny_b = np.sin(ang) * slope_r
    nz_b = np.sqrt(np.maximum(0.08, 1.0 - slope_r * slope_r))
    ndl = np.clip(nx_b * lx + ny_b * ly + nz_b * lz, 0.0, 1.0)
    # Specular Blinn-Phong glint
    hx, hy, hz = lx, ly, lz + 1.0
    hn = math.sqrt(hx * hx + hy * hy + hz * hz)
    ndh = np.clip((nx_b * hx + ny_b * hy + nz_b * hz) / hn, 0.0, 1.0)
    spec = np.power(ndh, 16.0) * 0.85

    # Subtle decorative circumferential hairline ridges
    ridge = 1.0 + 0.08 * np.sin(t_b * math.pi * 6.0)
    lit = np.clip(0.24 + 0.84 * ndl + spec * 0.55, 0.14, 1.35) * gold_grain * ridge * (0.78 + 0.22 * prof)

    c_bronze = np.array([82.0, 56.0, 22.0], dtype=np.float32)
    c_gold = np.array([204.0, 158.0, 62.0], dtype=np.float32)
    c_hi = np.array([255.0, 240.0, 186.0], dtype=np.float32)

    u = np.clip(lit, 0.0, 1.0)[..., None]
    v = np.clip((lit - 0.82) / 0.45, 0.0, 1.0)[..., None]
    bez_col = c_bronze * (1.0 - u) + c_gold * u
    bez_col = bez_col * (1.0 - v) + c_hi * v
    # Crisp dark outer contour edge (1.8px) for readability against light or dark slots
    outer_stroke = smoothstep(r_outer - 5.5, r_outer - 0.5, r)
    bez_col = bez_col * (1.0 - outer_stroke[..., None] * 0.78) + np.array([22.0, 16.0, 10.0]) * (outer_stroke[..., None] * 0.78)
    out_rgb[bezel_mask] = bez_col[bezel_mask]

    # 2. Dark aged-bronze recessed groove (r = 183..192)
    groove_mask = (r >= r_groove_in) & (r < r_inner_bezel)
    out_rgb[groove_mask] = np.array([34.0, 24.0, 14.0]) + 18.0 * np.clip(1.0 - np.abs(r[groove_mask] - 187.5) / 5.0, 0.0, 1.0)[..., None]

    # 3. Thin bright inner antique-gold lip ring (r = 175..183)
    ring_mask = (r >= r_inner_ring) & (r < r_groove_in)
    ring_lit = np.clip(0.55 + 0.55 * (np.cos(ang) * lx + np.sin(ang) * ly) * (-1.0), 0.25, 1.2)
    r_col = (c_gold * ring_lit[..., None] + c_hi * np.clip(ring_lit - 0.72, 0.0, 0.5)[..., None] * 1.1) * gold_grain[..., None]
    out_rgb[ring_mask] = np.clip(r_col[ring_mask], 0.0, 255.0)

    # 4. Deep recessed obsidian dish (r < 175) with radial shadow + subtle accent back-glow
    dish_mask = r < r_inner_ring
    rn = r / r_inner_ring
    dish_vig = 1.0 - 0.56 * smoothstep(0.58, 1.0, rn)
    # Subtle off-center upper-left matte sheen inside dish
    ul_dish = np.exp(-((((xx - cx * 0.78) / 140.0) ** 2) + (((yy - cy * 0.74) / 140.0) ** 2))) * 16.0
    aura = np.exp(-(rn * rn) * 3.1) * 0.34
    dish_col = obsidian_tex * dish_vig[..., None] + ul_dish[..., None] + acc[None, None, :] * aura[..., None]
    # Subtle inner recessed bezel rim shadow
    inner_ao = np.exp(-(((r - r_inner_ring) / 11.0) ** 2)) * 0.65
    dish_col *= (1.0 - inner_ao[..., None])
    out_rgb[dish_mask] = np.clip(dish_col[dish_mask], 0.0, 255.0)

    # 5. Subtle 4-cardinal inner engraved compass ticks inside dish
    img = Image.fromarray(
        np.dstack([
            np.clip(np.rint(out_rgb), 0, 255).astype(np.uint8),
            np.clip(np.rint(out_a * 255.0), 0, 255).astype(np.uint8),
        ]),
        "RGBA",
    )
    d = _CompositeDraw(img)
    # Fine concentric inner rune circle (true alpha_composite so dish stays alpha == 255!)
    d.ellipse((cx - 148, cy - 148, cx + 148, cy + 148), outline=(146, 114, 52, 92), width=3)
    d.ellipse((cx - 156, cy - 156, cx + 156, cy + 156), outline=(88, 66, 28, 70), width=2)

    # 4 cardinal sculpted diamond compass studs on the outer gold bezel
    for a_deg in (0, 90, 180, 270):
        ar = math.radians(a_deg)
        sx = cx + math.cos(ar) * 209.0
        sy = cy + math.sin(ar) * 209.0
        s = 16.0
        pts_outer = [(sx, sy - s), (sx + s, sy), (sx, sy + s), (sx - s, sy)]
        pts_inner = [(sx, sy - s * 0.62), (sx + s * 0.62, sy), (sx, sy + s * 0.62), (sx - s * 0.62, sy)]
        d.polygon(pts_outer, fill=(46, 32, 14, 255))
        # Split facets for sharp upper-left metallic bevel
        d.polygon([pts_inner[0], pts_inner[1], (sx, sy)], fill=(255, 240, 182, 255))
        d.polygon([pts_inner[0], (sx, sy), pts_inner[3]], fill=(242, 210, 128, 255))
        d.polygon([pts_inner[1], pts_inner[2], (sx, sy)], fill=(154, 114, 42, 255))
        d.polygon([pts_inner[3], (sx, sy), pts_inner[2]], fill=(104, 74, 26, 255))
        # Jewel pinpoint tinted softly to relic accent
        acc_rgb = _hex_rgb(accent_hex)
        d.ellipse((sx - 4.5, sy - 4.5, sx + 4.5, sy + 4.5), fill=(*acc_rgb, 235), outline=(255, 248, 224, 200), width=1)

    return img


def _draw_r01_grease(canvas: Image.Image) -> None:
    """R01 Tectonic Grease (#2EE6D6): gilded alchemical oil flask + glowing teal liquid + drop."""
    cx, cy = 256, 248
    teal_hi = (196, 255, 248)
    teal = (46, 230, 214)
    teal_dk = (12, 92, 108)
    gold_hi = (255, 236, 174)
    gold = (206, 158, 62)
    gold_dk = (92, 64, 22)

    _add_glow(canvas, lambda d: (
        d.ellipse((cx - 102, cy - 30, cx + 102, cy + 128), fill=(*teal, 140)),
        d.ellipse((cx - 18, cy + 122, cx + 18, cy + 162), fill=(*teal_hi, 190)),
    ), blur_r=26, strength=0.85)

    d = _CompositeDraw(canvas)
    # Shadow underneath flask
    d.ellipse((cx - 74, cy + 114, cx + 74, cy + 144), fill=(6, 10, 14, 150))

    # Gilded filigree cradle arcs flanking bulb
    for side in (-1, 1):
        d.arc((cx - 106, cy - 54, cx + 106, cy + 122), start=22 if side > 0 else 108, end=72 if side > 0 else 158, fill=(*gold_dk, 255), width=16)
        d.arc((cx - 104, cy - 56, cx + 104, cy + 120), start=22 if side > 0 else 108, end=72 if side > 0 else 158, fill=(*gold, 255), width=10)
        d.arc((cx - 102, cy - 58, cx + 102, cy + 118), start=28 if side > 0 else 112, end=66 if side > 0 else 152, fill=(*gold_hi, 230), width=4)

    # Glass bulb silhouette (dark contour + shaded glass)
    bulb = (cx - 82, cy - 32, cx + 82, cy + 118)
    d.ellipse(bulb, fill=(24, 46, 56, 238), outline=(24, 18, 12, 255), width=10)
    # Glass neck & rim
    d.rectangle((cx - 26, cy - 116, cx + 26, cy - 26), fill=(32, 58, 68, 240), outline=(22, 16, 10, 255), width=8)
    # Cork stopper
    d.rounded_rectangle((cx - 20, cy - 140, cx + 20, cy - 108), radius=8, fill=(138, 92, 48, 255), outline=(42, 26, 12, 255), width=6)
    d.rounded_rectangle((cx - 14, cy - 135, cx + 2, cy - 114), radius=4, fill=(188, 134, 72, 220))

    # Glowing swirling liquid inside lower 68% of bulb (masked alpha_composite keeps upper glass intact!)
    liq = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    ld = _CompositeDraw(liq)
    for step in range(44):
        t = step / 43.0
        col = _mix_rgb(teal_dk, teal_hi, t ** 1.15)
        ry = cy + 108 - t * 92
        rx = 70.0 * math.sqrt(max(0.08, 1.0 - ((ry - (cy + 43.0)) / 68.0) ** 2))
        ld.ellipse((cx - rx, ry - 12, cx + rx, ry + 14), fill=(*col, 245))
    # Bright luminous liquid meniscus
    ld.ellipse((cx - 64, cy + 10, cx + 64, cy + 34), fill=(*teal_hi, 235))
    ld.ellipse((cx - 50, cy + 15, cx + 50, cy + 29), fill=(228, 255, 252, 255))
    mask = Image.new("L", canvas.size, 0)
    ImageDraw.Draw(mask).ellipse((cx - 72, cy - 22, cx + 72, cy + 108), fill=255)
    liq_arr = np.array(liq, dtype=np.uint8)
    liq_arr[:, :, 3] = np.minimum(liq_arr[:, :, 3], np.array(mask, dtype=np.uint8))
    canvas.alpha_composite(Image.fromarray(liq_arr, "RGBA"))

    d = _CompositeDraw(canvas)
    # Bubble highlights in liquid
    d.ellipse((cx - 32, cy + 44, cx - 14, cy + 62), fill=(220, 255, 250, 220))
    d.ellipse((cx + 16, cy + 62, cx + 30, cy + 76), fill=(188, 255, 246, 200))
    d.ellipse((cx + 2, cy + 34, cx + 12, cy + 44), fill=(255, 255, 255, 240))

    # Gilded brass collars & center band
    d.rounded_rectangle((cx - 38, cy - 114, cx + 38, cy - 92), radius=9, fill=(*gold, 255), outline=(*gold_dk, 255), width=5)
    d.line((cx - 30, cy - 107, cx + 28, cy - 107), fill=(*gold_hi, 255), width=4)
    d.rounded_rectangle((cx - 40, cy - 42, cx + 40, cy - 22), radius=9, fill=(*gold, 255), outline=(*gold_dk, 255), width=5)
    d.line((cx - 32, cy - 35, cx + 30, cy - 35), fill=(*gold_hi, 255), width=4)

    # Curved white-teal glass specular highlight on upper-left cheek
    d.arc((cx - 66, cy - 16, cx + 20, cy + 92), start=152, end=224, fill=(235, 255, 255, 215), width=10)
    d.ellipse((cx - 56, cy - 4, cx - 42, cy + 16), fill=(255, 255, 255, 235))

    # Falling luminous teal droplet below flask
    drop_pts = [(cx, cy + 120), (cx + 15, cy + 148), (cx, cy + 162), (cx - 15, cy + 148)]
    d.polygon(drop_pts, fill=(*teal, 255), outline=(14, 52, 62, 255), width=4)
    d.ellipse((cx - 14, cy + 138, cx + 14, cy + 164), fill=(*teal, 255))
    d.ellipse((cx - 7, cy + 142, cx + 1, cy + 152), fill=(235, 255, 252, 245))


def _draw_r02_capacitor(canvas: Image.Image) -> None:
    """R02 Amber Capacitor (#FF9E2C): glowing amber glass orb in antique-gold brass coils + arcs."""
    cx, cy = 256, 256
    amb_hi = (255, 238, 174)
    amb = (255, 158, 44)
    gold_hi = (255, 238, 178)
    gold = (206, 158, 62)
    gold_dk = (84, 56, 20)

    _add_glow(canvas, lambda d: d.ellipse((cx - 104, cy - 104, cx + 104, cy + 104), fill=(*amb, 175)), blur_r=28, strength=0.95)
    d = _CompositeDraw(canvas)

    # Rear half brass meridian ring
    d.arc((cx - 122, cy - 52, cx + 122, cy + 52), start=180, end=360, fill=(*gold_dk, 255), width=18)
    d.arc((cx - 120, cy - 52, cx + 120, cy + 52), start=180, end=360, fill=(*gold, 255), width=11)

    # Multi-layer incandescent amber-orange glass core (vivid #FF9E2C -> #FFF4C2, zero muddy brown)
    for step in range(44):
        t = step / 43.0
        rad = 84.0 * (1.0 - t * 0.84)
        if t < 0.35:
            col = _mix_rgb((218, 92, 12), amb, t / 0.35)
        elif t < 0.72:
            col = _mix_rgb(amb, (255, 224, 108), (t - 0.35) / 0.37)
        else:
            col = _mix_rgb((255, 224, 108), (255, 252, 228), (t - 0.72) / 0.28)
        ox = cx - t * 16.0
        oy = cy - t * 16.0
        d.ellipse((ox - rad, oy - rad, ox + rad, oy + rad), fill=(*col, 255))

    # Crisp glass rim outline + warm internal rim scatter
    d.ellipse((cx - 86, cy - 86, cx + 86, cy + 86), outline=(120, 48, 8, 255), width=6)
    d.arc((cx - 80, cy - 80, cx + 80, cy + 80), start=15, end=140, fill=(255, 198, 92, 190), width=5)
    d.arc((cx - 72, cy - 72, cx + 72, cy + 72), start=185, end=258, fill=(255, 250, 226, 225), width=9)

    # Top and bottom sculpted antique-gold coil caps
    for sgn in (-1, 1):
        y0 = cy + sgn * 84
        # Coil flange base
        d.rounded_rectangle((cx - 64, y0 - 14, cx + 64, y0 + 14), radius=10, fill=(*gold, 255), outline=(*gold_dk, 255), width=5)
        d.line((cx - 54, y0 - 6, cx + 52, y0 - 6), fill=(*gold_hi, 250), width=4)
        # Upper/lower stepped terminal
        ty = y0 + sgn * 24
        d.rounded_rectangle((cx - 38, ty - 14, cx + 38, ty + 14), radius=8, fill=(*gold, 255), outline=(*gold_dk, 255), width=5)
        d.line((cx - 28, ty - 6, cx + 28, ty - 6), fill=(*gold_hi, 240), width=3)
        # Final spire knob
        ky = ty + sgn * 20
        d.ellipse((cx - 14, ky - 14, cx + 14, ky + 14), fill=(*gold_hi, 255), outline=(*gold_dk, 255), width=4)

    # Front half brass coil ring + side stud nodes
    d.arc((cx - 122, cy - 52, cx + 122, cy + 52), start=0, end=180, fill=(*gold_dk, 255), width=20)
    d.arc((cx - 120, cy - 52, cx + 120, cy + 52), start=0, end=180, fill=(*gold, 255), width=12)
    d.arc((cx - 118, cy - 52, cx + 118, cy + 50), start=18, end=142, fill=(*gold_hi, 240), width=4)
    for sx in (cx - 120, cx + 120):
        d.ellipse((sx - 15, cy - 15, sx + 15, cy + 15), fill=(*gold, 255), outline=(*gold_dk, 255), width=4)
        d.ellipse((sx - 6, cy - 6, sx + 6, cy + 6), fill=(*amb_hi, 255))

    # Crisp electric amber plasma arcs bridging around the orb
    arcs = [
        [(cx - 94, cy - 12), (cx - 62, cy - 56), (cx - 28, cy - 42), (cx + 12, cy - 82), (cx + 46, cy - 58)],
        [(cx + 92, cy + 8), (cx + 58, cy + 52), (cx + 18, cy + 38), (cx - 24, cy + 78), (cx - 58, cy + 50)],
    ]
    _add_glow(canvas, lambda d: [d.line(a, fill=(*amb, 255), width=12) for a in arcs], blur_r=9, strength=0.95)
    d = _CompositeDraw(canvas)
    for a in arcs:
        d.line(a, fill=(255, 246, 208, 255), width=5)


def _draw_r03_resonance(canvas: Image.Image) -> None:
    """R03 Resonance Stone (#FFD166): faceted golden crystal shard in interlocking brass rings."""
    cx, cy = 256, 256
    c_hi = (255, 250, 214)
    c_mid = (255, 209, 102)
    c_dk = (164, 106, 24)
    gold_hi = (255, 238, 176)
    gold = (196, 148, 56)
    gold_dk = (78, 52, 18)

    _add_glow(canvas, lambda d: d.ellipse((cx - 92, cy - 110, cx + 92, cy + 110), fill=(*c_mid, 165)), blur_r=28, strength=0.92)

    def _draw_tilted_ring(angle_deg: float, rx: float, ry: float, front: bool) -> None:
        lay = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
        ld = ImageDraw.Draw(lay)
        start, end = (0, 180) if front else (180, 360)
        ld.arc((cx - rx, cy - ry, cx + rx, cy + ry), start=start, end=end, fill=(*gold_dk, 255), width=18)
        ld.arc((cx - rx, cy - ry, cx + rx, cy + ry), start=start, end=end, fill=(*gold, 255), width=11)
        if front:
            ld.arc((cx - rx, cy - ry, cx + rx, cy + ry), start=22, end=140, fill=(*gold_hi, 245), width=4)
        rot = lay.rotate(angle_deg, resample=Image.Resampling.BICUBIC, center=(cx, cy))
        canvas.alpha_composite(rot)

    _draw_tilted_ring(-32, 132, 58, front=False)
    _draw_tilted_ring(32, 132, 58, front=False)

    # Faceted radiant golden crystal shard
    d = _CompositeDraw(canvas)
    top = (cx, cy - 122)
    bot = (cx, cy + 122)
    ul = (cx - 58, cy - 38)
    ur = (cx + 58, cy - 38)
    ll = (cx - 50, cy + 44)
    lr = (cx + 50, cy + 44)
    mid_t = (cx - 6, cy - 26)
    mid_b = (cx + 4, cy + 36)

    # Dark outline silhouette
    d.polygon([top, ur, lr, bot, ll, ul], fill=(64, 40, 10, 255), outline=(36, 22, 6, 255), width=10)
    # 8 sculpted crystal facets shaded from upper-left light
    d.polygon([top, mid_t, ul], fill=(255, 252, 222, 255))
    d.polygon([top, ur, mid_t], fill=(255, 222, 124, 255))
    d.polygon([ul, mid_t, mid_b, ll], fill=(255, 232, 146, 255))
    d.polygon([mid_t, ur, lr, mid_b], fill=(228, 168, 52, 255))
    d.polygon([ll, mid_b, bot], fill=(214, 146, 40, 255))
    d.polygon([mid_b, lr, bot], fill=(*c_dk, 255))
    # Crisp bright facet ridge lines
    d.line([top, mid_t, mid_b, bot], fill=c_hi, width=5)
    d.line([ul, mid_t, ur], fill=(255, 246, 200), width=4)
    d.line([ll, mid_b, lr], fill=(255, 226, 144), width=3)

    _draw_tilted_ring(-32, 132, 58, front=True)
    _draw_tilted_ring(32, 132, 58, front=True)

    # Sparkle glint near top facet
    sx, sy = cx - 22, cy - 52
    d.polygon([(sx, sy - 24), (sx + 6, sy - 6), (sx + 24, sy), (sx + 6, sy + 6), (sx, sy + 24), (sx - 6, sy + 6), (sx - 24, sy), (sx - 6, sy - 6)], fill=(255, 255, 240, 255))


def _draw_r04_bastion(canvas: Image.Image) -> None:
    """R04 Vanguard Bastion Crest (#3CE8B5): obsidian & gold kite shield with glowing emerald diamond."""
    cx, cy = 256, 256
    jade_hi = (206, 255, 238)
    jade = (60, 232, 181)
    jade_dk = (14, 112, 86)
    gold_hi = (255, 238, 176)
    gold = (202, 154, 58)
    gold_dk = (74, 50, 18)

    _add_glow(canvas, lambda d: d.polygon([(cx, cy - 72), (cx + 68, cy - 6), (cx, cy + 72), (cx - 68, cy - 6)], fill=(*jade, 150)), blur_r=26, strength=0.88)

    d = _CompositeDraw(canvas)
    # Outer gold kite/tower shield silhouette
    outer = [
        (cx - 108, cy - 110),
        (cx, cy - 126),
        (cx + 108, cy - 110),
        (cx + 102, cy - 6),
        (cx + 64, cy + 76),
        (cx, cy + 132),
        (cx - 64, cy + 76),
        (cx - 102, cy - 6),
    ]
    inner = [
        (cx - 86, cy - 90),
        (cx, cy - 104),
        (cx + 86, cy - 90),
        (cx + 80, cy - 10),
        (cx + 48, cy + 62),
        (cx, cy + 108),
        (cx - 48, cy + 62),
        (cx - 80, cy - 10),
    ]
    d.polygon(outer, fill=(*gold_dk, 255), outline=(28, 18, 8, 255), width=8)
    # Left lit gold bevel / right shadowed gold bevel
    d.polygon([outer[0], outer[1], (cx, cy), outer[5], outer[6], outer[7]], fill=(228, 180, 76, 255))
    d.polygon([outer[1], outer[2], outer[3], outer[4], outer[5], (cx, cy)], fill=(154, 114, 42, 255))
    # Specular upper-left gold edge highlight
    d.line([outer[7], outer[0], outer[1]], fill=gold_hi, width=6)

    # Dark obsidian inset shield plate (split subtle bevel down center!)
    d.polygon(inner, fill=(22, 28, 40, 255), outline=(58, 40, 16, 255), width=6)
    d.polygon([inner[0], inner[1], (cx, cy + 108), inner[6], inner[7]], fill=(32, 42, 56, 255))
    d.polygon([inner[1], inner[2], inner[3], inner[4], inner[5]], fill=(18, 24, 34, 255))

    # Central gold heraldic crossbars behind diamond
    d.line((cx, cy - 98, cx, cy + 100), fill=(*gold, 255), width=10)
    d.line((cx - 76, cy - 12, cx + 76, cy - 12), fill=(*gold, 255), width=10)

    # Rivets along top crest corners
    for rx, ry in [(cx - 76, cy - 94), (cx + 76, cy - 94), (cx, cy - 112), (cx, cy + 118)]:
        d.ellipse((rx - 8, ry - 8, rx + 8, ry + 8), fill=(*gold_hi, 255), outline=(*gold_dk, 255), width=3)

    # Glowing faceted emerald-jade bastion diamond emblem
    dm_out = [(cx, cy - 68), (cx + 56, cy - 12), (cx, cy + 56), (cx - 56, cy - 12)]
    dm_in = [(cx, cy - 54), (cx + 42, cy - 12), (cx, cy + 42), (cx - 42, cy - 12)]
    d.polygon(dm_out, fill=(*gold_dk, 255), outline=(*gold_hi, 255), width=4)
    d.polygon([dm_in[0], (cx, cy - 12), dm_in[3]], fill=jade_hi)
    d.polygon([dm_in[0], dm_in[1], (cx, cy - 12)], fill=(122, 246, 208, 255))
    d.polygon([dm_in[3], (cx, cy - 12), dm_in[2]], fill=jade)
    d.polygon([dm_in[1], dm_in[2], (cx, cy - 12)], fill=jade_dk)
    d.ellipse((cx - 10, cy - 26, cx + 2, cy - 14), fill=(255, 255, 255, 245))


def _draw_r05_prism(canvas: Image.Image) -> None:
    """R05 Prism Catalyst (#C084FC): amethyst-violet prism splitting silver-lavender light rays."""
    cx, cy = 256, 254
    am_hi = (242, 224, 255)
    am = (192, 132, 252)
    am_dk = (92, 34, 152)
    cyan_ray = (168, 232, 255)
    rose_ray = (252, 178, 232)

    # Splitting diagonal refracted light beams clipped cleanly to inner gold lip (r=176)
    ray_layer = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    def _rays(d: ImageDraw.ImageDraw) -> None:
        d.polygon([(cx - 178, cy + 48), (cx - 22, cy - 18), (cx - 22, cy + 8)], fill=(255, 246, 255, 205))
        d.polygon([(cx + 16, cy - 20), (cx + 178, cy - 80), (cx + 178, cy - 42)], fill=(*cyan_ray, 215))
        d.polygon([(cx + 18, cy - 6), (cx + 180, cy - 18), (cx + 180, cy + 16)], fill=(*am_hi, 225))
        d.polygon([(cx + 16, cy + 8), (cx + 176, cy + 44), (cx + 172, cy + 78)], fill=(*rose_ray, 210))

    _add_glow(ray_layer, _rays, blur_r=14, strength=0.92)
    _rays(_CompositeDraw(ray_layer))
    dish_clip = Image.new("L", canvas.size, 0)
    mc = (canvas.size[0] - 1) * 0.5
    ImageDraw.Draw(dish_clip).ellipse((mc - 176, mc - 176, mc + 176, mc + 176), fill=255)
    ray_arr = np.array(ray_layer, dtype=np.uint8)
    clip_arr = np.array(dish_clip, dtype=np.uint8)
    ray_arr[:, :, 3] = np.minimum(ray_arr[:, :, 3], clip_arr)
    canvas.alpha_composite(Image.fromarray(ray_arr, "RGBA"))
    d = _CompositeDraw(canvas)

    # Outer brass arcane ring framing the prism (alpha-composited!)
    d.ellipse((cx - 118, cy - 118, cx + 118, cy + 118), outline=(196, 150, 62, 140), width=4)

    # Multifaceted floating amethyst octahedron prism
    top = (cx, cy - 112)
    bot = (cx, cy + 112)
    left = (cx - 90, cy + 2)
    right = (cx + 90, cy + 2)
    mid_c = (cx - 8, cy + 16)
    mid_u = (cx, cy - 28)

    d.polygon([top, right, bot, left], fill=(42, 16, 72, 255), outline=(255, 232, 174, 255), width=6)
    d.polygon([top, mid_u, left], fill=am_hi)
    d.polygon([top, right, mid_u], fill=(214, 164, 255, 255))
    d.polygon([left, mid_u, mid_c], fill=(196, 134, 252, 255))
    d.polygon([mid_u, right, mid_c], fill=(144, 78, 214, 255))
    d.polygon([left, mid_c, bot], fill=(166, 98, 238, 255))
    d.polygon([mid_c, right, bot], fill=am_dk)

    # Sharp silver-white specular internal edges + central sparkle star
    d.line([top, mid_u, mid_c, bot], fill=(255, 248, 255), width=5)
    d.line([left, mid_u, right], fill=(246, 228, 255), width=4)
    d.line([left, mid_c, right], fill=(224, 186, 255), width=3)
    d.polygon([(cx, cy - 30), (cx + 8, cy - 8), (cx + 30, cy), (cx + 8, cy + 8), (cx, cy + 30), (cx - 8, cy + 8), (cx - 30, cy), (cx - 8, cy - 8)], fill=(255, 255, 255, 250))


def _draw_r06_anvil(canvas: Image.Image) -> None:
    """R06 Obsidian Anvil (#F97316): dark obsidian forge anvil cracked with molten orange veins."""
    cx, cy = 256, 268
    lava_hi = (255, 240, 152)
    lava = (249, 115, 22)
    lava_dk = (168, 42, 8)
    obs_hi = (88, 98, 120)
    obs_mid = (36, 44, 58)
    obs_dk = (16, 20, 28)

    _add_glow(canvas, lambda d: (
        d.ellipse((cx - 102, cy - 52, cx + 102, cy + 88), fill=(*lava, 150)),
    ), blur_r=26, strength=0.85)

    d = _CompositeDraw(canvas)
    # Shadow ground oval
    d.ellipse((cx - 110, cy + 84, cx + 110, cy + 116), fill=(6, 6, 10, 175))

    # Iconic forged anvil body
    anvil_pts = [
        (cx - 134, cy - 52),  # horn tip
        (cx - 72, cy - 72),   # horn shoulder
        (cx + 108, cy - 72),  # heel back top
        (cx + 118, cy - 54),  # heel back corner
        (cx + 100, cy - 30),  # heel underlip
        (cx + 52, cy - 26),   # waist right top
        (cx + 46, cy + 28),   # waist right bottom
        (cx + 92, cy + 62),   # foot right outer
        (cx + 96, cy + 92),   # base right bottom
        (cx - 88, cy + 92),   # base left bottom
        (cx - 84, cy + 62),   # foot left outer
        (cx - 42, cy + 28),   # waist left bottom
        (cx - 48, cy - 22),   # waist left top
        (cx - 82, cy - 32),   # under horn throat
    ]
    d.polygon(anvil_pts, fill=obs_mid, outline=(10, 12, 18, 255), width=8)
    # Dark shaded right flank & lower waist
    d.polygon([(cx + 8, cy - 28), (cx + 52, cy - 26), (cx + 46, cy + 28), (cx + 92, cy + 62), (cx + 96, cy + 92), (cx + 8, cy + 92)], fill=obs_dk)
    # Specular metallic top face + bevel strip
    d.polygon([(cx - 128, cy - 52), (cx - 70, cy - 70), (cx + 106, cy - 70), (cx + 114, cy - 54), (cx - 78, cy - 50)], fill=obs_hi)
    d.line([(cx - 124, cy - 53), (cx - 68, cy - 68), (cx + 104, cy - 68)], fill=(238, 212, 166, 235), width=5)
    # Subtle antique-gold collar rivet band at waist
    d.line([(cx - 46, cy + 2), (cx + 48, cy + 2)], fill=(196, 148, 56, 230), width=7)

    # Molten glowing faultline cracks branching across anvil flank
    cracks = [
        [(cx - 28, cy - 50), (cx - 8, cy - 16), (cx + 14, cy + 12), (cx + 4, cy + 48), (cx - 26, cy + 78)],
        [(cx - 8, cy - 16), (cx - 34, cy + 10), (cx - 58, cy + 22)],
        [(cx + 14, cy + 12), (cx + 46, cy + 4), (cx + 68, cy + 26)],
        [(cx + 4, cy + 48), (cx + 38, cy + 72)],
    ]
    _add_glow(canvas, lambda d: [d.line(c, fill=(*lava, 255), width=13) for c in cracks], blur_r=8, strength=1.0)
    d = _CompositeDraw(canvas)
    for c in cracks:
        d.line(c, fill=lava_dk, width=9)
        d.line(c, fill=lava, width=5)
        d.line(c, fill=lava_hi, width=2)

    # Cleanly spaced tapered diamond/spark embers above anvil (deterministic min separation)
    rng = random.Random(606)
    embers: list[tuple[float, float, float]] = []
    attempts = 0
    while len(embers) < 9 and attempts < 200:
        attempts += 1
        sx = cx + rng.uniform(-98, 98)
        sy = cy + rng.uniform(-134, -84)
        if all(math.hypot(sx - ex, sy - ey) >= 28.0 for ex, ey, _ in embers):
            embers.append((sx, sy, rng.uniform(7.0, 12.5)))

    _add_glow(canvas, lambda d: [
        d.polygon([
            (sx, sy - h * 1.15), (sx + h * 0.45, sy), (sx, sy + h * 0.85), (sx - h * 0.45, sy)
        ], fill=(*lava, 230))
        for sx, sy, h in embers
    ], blur_r=6, strength=0.85)
    d = _CompositeDraw(canvas)
    for idx, (sx, sy, h) in enumerate(embers):
        col = lava_hi if idx % 2 == 0 else lava
        w = h * 0.42
        pts = [(sx, sy - h * 1.15), (sx + w, sy), (sx, sy + h * 0.78), (sx - w, sy)]
        d.polygon(pts, fill=(*col, 255))
        if idx % 2 == 0:
            d.ellipse((sx - w * 0.42, sy - w * 0.42, sx + w * 0.42, sy + w * 0.42), fill=(255, 252, 224, 255))


def _draw_r07_magnet(canvas: Image.Image) -> None:
    """R07 Faultline Magnet (#38BDF8): forged obsidian & brass horseshoe magnet + sky-blue arcs."""
    cx, cy = 256, 260
    sky_hi = (224, 248, 255)
    sky = (56, 189, 248)
    sky_dk = (14, 94, 152)
    gold_hi = (255, 238, 178)
    gold = (204, 156, 60)
    gold_dk = (78, 52, 18)

    # Electric arc plasma aura across magnet pole gap
    _add_glow(canvas, lambda d: d.ellipse((cx - 58, cy - 118, cx + 58, cy - 26), fill=(*sky, 175)), blur_r=24, strength=0.95)

    lay = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(lay)

    # Horseshoe U-body with exact concentric circular geometry around (cx, cy_arch)
    cy_arch = cy + 36
    # Outer obsidian arch (r = 108)
    d.pieslice((cx - 108, cy_arch - 108, cx + 108, cy_arch + 108), start=0, end=180, fill=(38, 48, 66, 255), outline=(14, 16, 24, 255), width=8)
    # Left & right vertical arms meeting arch cleanly at y = cy_arch
    d.rectangle((cx - 108, cy - 68, cx - 50, cy_arch), fill=(50, 62, 84, 255), outline=(14, 16, 24, 255), width=7)
    d.rectangle((cx + 50, cy - 68, cx + 108, cy_arch), fill=(32, 42, 58, 255), outline=(14, 16, 24, 255), width=7)
    # Cleanly blend outer contour across tangent seam
    d.pieslice((cx - 104, cy_arch - 104, cx + 104, cy_arch + 104), start=0, end=180, fill=(38, 48, 66, 255))
    # Exact concentric brass trim arcs tracking the horseshoe U-contour smoothly
    d.arc((cx - 96, cy_arch - 96, cx + 96, cy_arch + 96), start=0, end=180, fill=(*gold_dk, 255), width=7)
    d.arc((cx - 88, cy_arch - 88, cx + 88, cy_arch + 88), start=0, end=180, fill=(*gold, 235), width=5)
    d.line((cx - 96, cy - 56, cx - 96, cy_arch), fill=(*gold_dk, 255), width=7)
    d.line((cx + 96, cy - 56, cx + 96, cy_arch), fill=(*gold_dk, 255), width=7)
    d.line((cx - 88, cy - 56, cx - 88, cy_arch), fill=(*gold, 235), width=5)
    d.line((cx + 88, cy - 56, cx + 88, cy_arch), fill=(*gold, 235), width=5)
    # Carve inner U-hole transparently (overwrite mode intentionally sets alpha=0)
    hole = ImageDraw.Draw(lay)
    hole.pieslice((cx - 50, cy_arch - 50, cx + 50, cy_arch + 50), start=0, end=180, fill=(0, 0, 0, 0))
    hole.rectangle((cx - 50, cy - 72, cx + 50, cy_arch), fill=(0, 0, 0, 0))
    # Crisp concentric inner U-lip rim
    d.arc((cx - 52, cy_arch - 52, cx + 52, cy_arch + 52), start=0, end=180, fill=(*gold_hi, 235), width=6)
    d.line((cx - 52, cy - 56, cx - 52, cy_arch), fill=(*gold_hi, 235), width=6)
    d.line((cx + 52, cy - 56, cx + 52, cy_arch), fill=(*gold_hi, 235), width=6)

    # Brushed antique-gold pole caps
    for px0, px1, is_left in [(cx - 110, cx - 48, True), (cx + 48, cx + 110, False)]:
        d.rounded_rectangle((px0, cy - 108, px1, cy - 56), radius=8, fill=(*gold, 255), outline=(*gold_dk, 255), width=6)
        d.line((px0 + 8, cy - 96, px1 - 8, cy - 96), fill=gold_hi if is_left else (228, 192, 104), width=5)
        # Brass collar rivets
        d.ellipse((px0 + 10, cy - 76, px0 + 20, cy - 66), fill=(*gold_hi, 255))
        d.ellipse((px1 - 20, cy - 76, px1 - 10, cy - 66), fill=(*gold_hi, 255))

    # Tilt horseshoe 12 deg for bold kinetic silhouette
    rot = lay.rotate(12, resample=Image.Resampling.BICUBIC, center=(cx, cy))
    canvas.alpha_composite(rot)

    # Compute exact rotated pole centers (rotate +12 deg CCW in PIL -> (x*c+y*s, -x*s+y*c))
    ang_r = math.radians(12.0)
    ca, sa = math.cos(ang_r), math.sin(ang_r)
    def _rot_pt(lx: float, ly: float) -> tuple[float, float]:
        return (cx + lx * ca + ly * sa, cy - lx * sa + ly * ca)

    p_left = _rot_pt(-52.0, -82.0)
    p_right = _rot_pt(52.0, -82.0)
    # Bright glowing spark nodes at the exact facing pole tips
    _add_glow(canvas, lambda d: (
        d.ellipse((p_left[0] - 26, p_left[1] - 26, p_left[0] + 26, p_left[1] + 26), fill=(*sky, 220)),
        d.ellipse((p_right[0] - 26, p_right[1] - 26, p_right[0] + 26, p_right[1] + 26), fill=(*sky, 220)),
    ), blur_r=14, strength=1.0)

    # Crackling jagged sky-blue lightning arcs anchored squarely between both rotated pole tips
    def _lerp_pt(a, b, t, perp=0.0):
        mx = a[0] + (b[0] - a[0]) * t
        my = a[1] + (b[1] - a[1]) * t
        dx, dy = b[0] - a[0], b[1] - a[1]
        L = max(math.hypot(dx, dy), 1.0)
        return (mx - dy / L * perp, my + dx / L * perp)

    arc1 = [p_left, _lerp_pt(p_left, p_right, 0.25, -24), _lerp_pt(p_left, p_right, 0.50, 18), _lerp_pt(p_left, p_right, 0.76, -20), p_right]
    arc2 = [p_left, _lerp_pt(p_left, p_right, 0.30, 16), _lerp_pt(p_left, p_right, 0.62, -16), p_right]
    _add_glow(canvas, lambda d: (
        d.line(arc1, fill=(*sky, 255), width=20),
        d.line(arc2, fill=(*sky_dk, 255), width=14),
    ), blur_r=10, strength=1.0)
    d = _CompositeDraw(canvas)
    d.line(arc1, fill=(134, 220, 255, 255), width=9)
    d.line(arc1, fill=sky_hi, width=5)
    d.line(arc2, fill=(186, 238, 255, 255), width=5)
    for pt in (p_left, p_right):
        d.ellipse((pt[0] - 8, pt[1] - 8, pt[0] + 8, pt[1] + 8), fill=(255, 255, 255, 255))


def _draw_r08_ledger(canvas: Image.Image) -> None:
    """R08 Gilded Ledger (#FACC15): gold-clasped obsidian codex + bookmark ribbon + gold coins."""
    cx, cy = 256, 254
    gold_hi = (255, 246, 186)
    gold = (250, 204, 21)
    gold_mid = (206, 156, 48)
    gold_dk = (88, 58, 16)
    parch = (228, 208, 162)
    crimson = (168, 36, 52)

    _add_glow(canvas, lambda d: d.ellipse((cx - 98, cy - 84, cx + 98, cy + 98), fill=(*gold, 118)), blur_r=28, strength=0.80)

    d = _CompositeDraw(canvas)
    # Ground shadow
    d.ellipse((cx - 118, cy + 98, cx + 118, cy + 132), fill=(6, 6, 10, 175))

    # Crimson-gold draping bookmark ribbon emerging cleanly from tucked bottom edge
    rib_pts = [(cx - 32, cy + 68), (cx - 10, cy + 68), (cx - 6, cy + 134), (cx - 21, cy + 116), (cx - 38, cy + 136)]
    d.polygon(rib_pts, fill=crimson, outline=(62, 12, 18, 255), width=4)
    d.line([(cx - 26, cy + 72), (cx - 26, cy + 116)], fill=(238, 188, 88, 240), width=4)

    # Clean 3/4 rectangular isometric book geometry with gilded pages tucked inside spine/edges
    c_tl = (cx - 86, cy - 92)
    c_tr = (cx + 56, cy - 114)
    c_br = (cx + 102, cy + 44)
    c_bl = (cx - 56, cy + 78)
    s_tl = (cx - 106, cy - 68)
    s_bl = (cx - 74, cy + 98)
    # Spine back edge
    d.polygon([s_tl, c_tl, c_bl, s_bl], fill=(18, 22, 32, 255), outline=(10, 12, 16, 255), width=6)
    # Gilded page block tucked cleanly between spine bottom & cover bottom-right edge
    p_br = (cx + 84, cy + 64)
    d.polygon([s_bl, c_bl, c_br, p_br], fill=parch, outline=(88, 60, 22, 255), width=5)
    for t_line in (0.34, 0.66):
        lx0 = s_bl[0] * t_line + c_bl[0] * (1.0 - t_line)
        ly0 = s_bl[1] * t_line + c_bl[1] * (1.0 - t_line)
        lx1 = p_br[0] * t_line + c_br[0] * (1.0 - t_line)
        ly1 = p_br[1] * t_line + c_br[1] * (1.0 - t_line)
        d.line([(lx0 + 4, ly0), (lx1 - 4, ly1)], fill=(176, 146, 86, 210), width=2)
    d.polygon([c_tl, c_tr, c_br, c_bl], fill=(28, 34, 48, 255), outline=(14, 16, 22, 255), width=7)

    # Embossed antique-gold frame inlay & corner brackets on cover
    d.polygon([c_tl, c_tr, c_br, c_bl], outline=gold_mid, width=9)
    d.line([c_tl, c_tr], fill=gold_hi, width=5)
    # Corner triangles
    def _corner(p, q, r):
        d.polygon([p, q, r], fill=gold_mid, outline=gold_dk, width=3)
    _corner(c_tl, (cx - 46, cy - 98), (cx - 78, cy - 50))
    _corner(c_tr, (cx + 16, cy - 108), (cx + 68, cy - 72))
    _corner(c_br, (cx + 90, cy + 4), (cx + 58, cy + 54))
    _corner(c_bl, (cx - 16, cy + 69), (cx - 64, cy + 36))

    # Central gold compass emblem stamped on cover
    ec = (cx + 2, cy - 22)
    d.ellipse((ec[0] - 32, ec[1] - 32, ec[0] + 32, ec[1] + 32), outline=gold_hi, width=5)
    d.polygon([
        (ec[0], ec[1] - 28), (ec[0] + 8, ec[1] - 8), (ec[0] + 28, ec[1]), (ec[0] + 8, ec[1] + 8),
        (ec[0], ec[1] + 28), (ec[0] - 8, ec[1] + 8), (ec[0] - 28, ec[1]), (ec[0] - 8, ec[1] - 8),
    ], fill=gold_hi, outline=gold_dk, width=2)

    # Sculpted brass book clasp strap over right edge
    clasp = [(cx + 42, cy - 36), (cx + 98, cy - 28), (cx + 104, cy + 4), (cx + 46, cy - 4)]
    d.polygon(clasp, fill=gold_mid, outline=gold_dk, width=4)
    d.ellipse((cx + 62, cy - 26, cx + 82, cy - 6), fill=gold_hi, outline=gold_dk, width=3)

    # Overlapping gleaming antique-gold coins tucked beside lower-right base
    for gx, gy, rx in [(cx + 54, cy + 88, 34), (cx + 92, cy + 72, 30), (cx + 20, cy + 106, 28)]:
        ry = int(rx * 0.62)
        # Coin edge thickness
        d.ellipse((gx - rx, gy - ry + 10, gx + rx, gy + ry + 10), fill=(122, 84, 18, 255), outline=(56, 36, 8, 255), width=3)
        # Coin bright face
        d.ellipse((gx - rx, gy - ry, gx + rx, gy + ry), fill=gold, outline=gold_hi, width=4)
        d.ellipse((gx - rx + 9, gy - ry + 6, gx + rx - 9, gy + ry - 6), outline=(188, 132, 26, 230), width=3)


RELIC_SPECS = [
    ("R01", "#2EE6D6", _draw_r01_grease),
    ("R02", "#FF9E2C", _draw_r02_capacitor),
    ("R03", "#FFD166", _draw_r03_resonance),
    ("R04", "#3CE8B5", _draw_r04_bastion),
    ("R05", "#C084FC", _draw_r05_prism),
    ("R06", "#F97316", _draw_r06_anvil),
    ("R07", "#38BDF8", _draw_r07_magnet),
    ("R08", "#FACC15", _draw_r08_ledger),
]


def build_relic_icons(raw_btn_gold_rgb: np.ndarray, raw_panel_rgb: np.ndarray) -> None:
    RELIC_DIR.mkdir(parents=True, exist_ok=True)
    yy512, xx512 = np.mgrid[0:512, 0:512].astype(np.float32)
    r512 = np.sqrt((xx512 - 255.5) ** 2 + (yy512 - 255.5) ** 2)
    yy128, xx128 = np.mgrid[0:128, 0:128].astype(np.float32)
    r128 = np.sqrt((xx128 - 63.5) ** 2 + (yy128 - 63.5) ** 2)
    trans_counts: dict[str, int] = {}

    for rid, accent_hex, draw_fn in RELIC_SPECS:
        canvas = _render_medallion_base(512, accent_hex, raw_btn_gold_rgb, raw_panel_rgb)
        draw_fn(canvas)
        hi_arr = np.array(canvas, dtype=np.uint8)
        dish_non_opaque_512 = int((hi_arr[:, :, 3][r512 < 170.0] != 255).sum())
        if dish_non_opaque_512 != 0:
            raise AssertionError(
                f"relic_{rid} has {dish_non_opaque_512} non-opaque interior pixels inside r<170 at 512px!"
            )
        icon_128 = resize_rgba_premultiplied(hi_arr, 128, 128)
        # Enforce clean 3px transparent outer margin + Voronoi bleed
        icon_128[:3, :, 3] = 0
        icon_128[-3:, :, 3] = 0
        icon_128[:, :3, 3] = 0
        icon_128[:, -3:, 3] = 0
        icon_128[:, :, :3] = voronoi_rgb_bleed(icon_128[:, :, :3], icon_128[:, :, 3], seed_thresh=180)
        dish_non_opaque_128 = int((icon_128[:, :, 3][r128 < 42.0] != 255).sum())
        if dish_non_opaque_128 != 0:
            raise AssertionError(
                f"relic_{rid} has {dish_non_opaque_128} non-opaque interior pixels inside r<42 at 128px!"
            )
        trans_counts[rid] = int((icon_128[:, :, 3] == 0).sum())
        out = RELIC_DIR / f"relic_{rid}.png"
        Image.fromarray(icon_128, "RGBA").save(out, "PNG", optimize=True)
        print(f"  [RELIC] {out.name} (128x128 RGBA, transparent_px={trans_counts[rid]}, r<42 opaque=OK)")

    if len(set(trans_counts.values())) != 1:
        raise AssertionError(f"Relic transparent_pixels mismatch across R01..R08: {trans_counts}")


def main() -> int:
    print("[1/4] Normalizing 6 Spell & Slab Rune G-Buffers (512x727)...")
    spell_pairs = []
    for cid in ("C05", "C06", "C07", "C08", "C09", "C10"):
        spell_pairs.append(normalize_spell_card(cid))
    build_spell_contact_sheet(spell_pairs)

    print("[2/4] Chroma-keying Sculpted UI Chrome, Card Back & Title Crest...")
    UI_DIR.mkdir(parents=True, exist_ok=True)

    raw_panel = np.array(Image.open(RAW_DIR / "raw_ui_panel_obsidian.jpg").convert("RGB"))
    raw_modal = np.array(Image.open(RAW_DIR / "raw_ui_modal_ornate.jpg").convert("RGB"))
    raw_btn_obs = np.array(Image.open(RAW_DIR / "raw_ui_btn_obsidian.jpg").convert("RGB"))
    raw_btn_gold = np.array(Image.open(RAW_DIR / "raw_ui_btn_gold.jpg").convert("RGB"))
    raw_card_back = np.array(Image.open(RAW_DIR / "raw_card_back.jpg").convert("RGB"))
    raw_crest = np.array(Image.open(RAW_DIR / "raw_ui_title_crest.jpg").convert("RGB"))

    # 1. ui_panel_obsidian_gold.png (256x256 RGBA, 2px pad)
    panel_crop = crop_to_content_bbox(key_chroma_green_with_bleed(raw_panel, "ui_panel_obsidian_gold"))
    panel_256 = enforce_zero_green_fringe(place_centered_rgba(panel_crop, 256, 256, pad=2, preserve_aspect=False))
    Image.fromarray(panel_256, "RGBA").save(UI_DIR / "ui_panel_obsidian_gold.png", "PNG", optimize=True)

    # 2. ui_panel_modal_ornate.png (256x256 RGBA, 2px pad + straight mid-edge 9-slice splice)
    modal_crop = crop_to_content_bbox(key_chroma_green_with_bleed(raw_modal, "ui_panel_modal_ornate"))
    modal_256 = place_centered_rgba(modal_crop, 256, 256, pad=2, preserve_aspect=False)
    modal_256 = enforce_zero_green_fringe(splice_modal_straight_rails(modal_256))
    Image.fromarray(modal_256, "RGBA").save(UI_DIR / "ui_panel_modal_ornate.png", "PNG", optimize=True)

    # 3. ui_btn_obsidian_slate.png (256x96 RGBA, 2px pad)
    btn_obs_crop = crop_to_content_bbox(key_chroma_green_with_bleed(raw_btn_obs, "ui_btn_obsidian_slate"))
    btn_obs_256 = enforce_zero_green_fringe(place_centered_rgba(btn_obs_crop, 256, 96, pad=2, preserve_aspect=False))
    Image.fromarray(btn_obs_256, "RGBA").save(UI_DIR / "ui_btn_obsidian_slate.png", "PNG", optimize=True)

    # 4. ui_btn_gold_ornate.png (320x112 RGBA, preserve natural aspect ratio)
    btn_gold_crop = crop_to_content_bbox(key_chroma_green_with_bleed(raw_btn_gold, "ui_btn_gold_ornate"))
    btn_gold_ornate = enforce_zero_green_fringe(place_centered_rgba(btn_gold_crop, 320, 112, pad=4, preserve_aspect=True))
    Image.fromarray(btn_gold_ornate, "RGBA").save(UI_DIR / "ui_btn_gold_ornate.png", "PNG", optimize=True)

    # 5. ui_btn_gold_primary.png (256x96 RGBA, forged straight 9-slice gold button)
    btn_gold_primary = enforce_zero_green_fringe(build_gold_primary_button(btn_obs_256, raw_btn_gold))
    Image.fromarray(btn_gold_primary, "RGBA").save(UI_DIR / "ui_btn_gold_primary.png", "PNG", optimize=True)
    print("  [FORGE] ui_btn_gold_primary.png (256x96 RGBA straight 9-slice antique gold)")

    # 6. card_back_obsidian_gold.png (512x727 RGBA, rounded outer transparent corners)
    cb_crop = crop_to_content_bbox(key_chroma_green_with_bleed(raw_card_back, "card_back_obsidian_gold"))
    cb_512 = enforce_zero_green_fringe(resize_rgba_premultiplied(cb_crop, CARD_W, CARD_H))
    Image.fromarray(cb_512, "RGBA").save(UI_DIR / "card_back_obsidian_gold.png", "PNG", optimize=True)

    # 7. ui_title_crest.png (320x64 RGBA, preserve natural aspect ratio)
    crest_crop = crop_to_content_bbox(key_chroma_green_with_bleed(raw_crest, "ui_title_crest"))
    crest_320 = enforce_zero_green_fringe(place_centered_rgba(crest_crop, 320, 64, pad=2, preserve_aspect=True))
    Image.fromarray(crest_320, "RGBA").save(UI_DIR / "ui_title_crest.png", "PNG", optimize=True)

    print("[3/4] Rendering 8 Sculpted Relic Medallion Icons (R01..R08, 4x SS -> 128x128)...")
    build_relic_icons(raw_btn_gold, raw_panel)

    print("[4/4] Normalization complete.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
