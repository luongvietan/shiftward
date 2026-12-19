#!/usr/bin/env python3
"""
SHIFTWARD v0.4 — Anti-Aliased Area-Downsampled ply2d Voxel Slice Adapter
Solves the 20x Nearest-Neighbor lineart-aliasing pitfall when converting high-res
Nano Banana 3 4-view pixel turnarounds into compact 24x24x24 SHIFTWARD voxel stacks:
  1. Locates the 4 views [TOP, SIDE, FRONT, BACK] via ply2d's own remove_background + find_views.
  2. Downsamples each view cleanly to native voxel scale (~24-26px tall, heroic chibi width)
     using BOX/AREA filtering (eliminates salt-and-pepper black ink lineart speckle!),
     crisp alpha majority thresholding, and clean broad-cluster palette quantization.
  3. Re-assembles a crisp native-pixel 1x4 sheet and runs danielwh2/ply2d views_to_slices.py
     (--slices 0 --dark-thresh 0 --bevel 1) to perform true 3D visual-hull carving!
  4. Packs Material IDs (64 Emissive / 128 Crystal / 192 Metal / 255 Matte) into Normal Alpha,
     exports assets/voxels/legend_<ID>_{albedo,normal}.png (sx,sy in [20..26], sz <= 26),
     updates assets/voxels/voxel_manifest.json, and renders shiftward_preview.png!
"""
import argparse
import json
import math
import os
import subprocess
import sys
import numpy as np
from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PLY2D_DIR = os.path.join(ROOT, "tools", "external", "ply2d", "skills", "sprite-stacking", "scripts")
PLY2D_SCRIPT = os.path.join(PLY2D_DIR, "views_to_slices.py")
VOXEL_DIR = os.path.join(ROOT, "assets", "voxels")
MANIFEST_PATH = os.path.join(VOXEL_DIR, "voxel_manifest.json")

sys.path.insert(0, PLY2D_DIR)
import views_to_slices as ply2d_mod  # noqa: E402

MAT_MATTE = 255
MAT_METAL = 192
MAT_GLASS = 128
MAT_EMISSIVE = 64


def clean_area_downsample_view(view_rgba: np.ndarray, target_w: int, target_h: int) -> np.ndarray:
    """Premultiplied area-box downsample so fine dark ink outlines never become salt-and-pepper noise!"""
    im = Image.fromarray(view_rgba, "RGBA")
    # Downsample RGB and Alpha cleanly with BOX/LANCZOS (smooth color average, crisp binary alpha!)
    rgb_im = Image.fromarray(view_rgba[..., :3], "RGB")
    a_im = Image.fromarray(view_rgba[..., 3], "L")

    # Fill transparent pixels with nearest solid color (simple dilation) so white BG never bleeds into edges!
    solid = view_rgba[..., 3] > 127
    filled = view_rgba[..., :3].copy()
    mask = solid.copy()
    for _ in range(10):
        if mask.all():
            break
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            shifted_m = np.roll(mask, (dy, dx), axis=(0, 1))
            shifted_c = np.roll(filled, (dy, dx), axis=(0, 1))
            fill_now = (~mask) & shifted_m
            if fill_now.any():
                filled[fill_now] = shifted_c[fill_now]
                mask[fill_now] = True
    rgb_im = Image.fromarray(filled, "RGB")

    small_rgb = np.array(rgb_im.resize((target_w, target_h), Image.Resampling.BOX))
    small_a = np.array(a_im.resize((target_w, target_h), Image.Resampling.BOX))
    out = np.zeros((target_h, target_w, 4), dtype=np.uint8)
    # Keep silhouette solid where >= 32% covered (preserves scythe blades, halos, & weapons!)
    keep = small_a >= 82
    out[keep, :3] = small_rgb[keep]
    out[keep, 3] = 255
    return out


def build_native_clean_4view_sheet(raw_path: str, target_h: int, width_boost: float, bg_tol: int, order: str, out_path: str, max_xy: int = 28, max_z: int = 31) -> tuple[int, int, int, tuple]:
    """Extract 4 views, area-downsample to clean native chibi voxel grid, and pack on flat white."""
    sheet = np.array(Image.open(raw_path).convert("RGBA"))
    clean = ply2d_mod.remove_background(sheet, tol=bg_tol)
    top, side, front, back = ply2d_mod.find_views(clean, order=order)

    # Compute sturdy heroic chibi proportions capped cleanly inside max_xy x max_xy x max_z!
    raw_h = max(1, side.shape[0])
    L = int(round(target_h * (side.shape[1] / raw_h) * width_boost))
    W = int(round(target_h * (front.shape[1] / max(1, front.shape[0])) * width_boost))
    L = max(14, min(max_xy, L))
    W = max(14, min(max_xy, W))
    H = max(18, min(max_z, target_h))

    v_top = clean_area_downsample_view(top, W, L)
    v_side = clean_area_downsample_view(side, L, H)
    v_front = clean_area_downsample_view(front, W, H)
    v_back = clean_area_downsample_view(back, W, H)

    # Slight saturation & brightness lift so dark-fantasy attire stays crisp on dark obsidian slabs!
    views = []
    for v in (v_top, v_side, v_front, v_back):
        vv = v.copy()
        s = vv[..., 3] > 127
        if s.any():
            rgb = vv[s, :3].astype(np.float32)
            # Gentle gamma lift on shadows (keeps obsidian dark but never pure muddy black!)
            rgb = np.power(np.clip(rgb / 255.0, 0.0, 1.0), 0.88) * 255.0
            # Mild saturation boost (+18%) for vivid pixel-art readability
            mean_c = rgb.mean(axis=-1, keepdims=True)
            rgb = np.clip(mean_c + (rgb - mean_c) * 1.18, 0.0, 255.0)
            vv[s, :3] = rgb.astype(np.uint8)
        views.append(vv)

    pad = 12
    total_w = sum(v.shape[1] for v in views) + pad * (len(views) + 1)
    total_h = max(v.shape[0] for v in views) + pad * 2
    canvas = np.full((total_h, total_w, 4), (255, 255, 255, 255), dtype=np.uint8)
    cx = pad
    for v in views:
        vh, vw = v.shape[:2]
        cy = (total_h - vh) // 2
        m = v[..., 3] > 127
        sub = canvas[cy:cy + vh, cx:cx + vw]
        sub[m] = v[m]
        canvas[cy:cy + vh, cx:cx + vw] = sub
        cx += vw + pad

    Image.fromarray(canvas, "RGBA").save(out_path)
    return W, L, H, (v_top, v_side, v_front, v_back)


TAG_COLORS = {
    "PYRO": (255, 102, 36),
    "VOLT": (32, 238, 255),
    "CRYO": (110, 200, 255),
    "KINETIC": (244, 198, 56),
    "CORRODE": (122, 230, 130),
    "AETHER": (186, 104, 255),
}


def add_tactical_base_ring(alb_vol: np.ndarray, mat_vol: np.ndarray, tag: str, max_sz: int = 34) -> tuple[np.ndarray, np.ndarray]:
    """Add a crisp 1-slice dark-obsidian + glowing elemental tactical plinth ring at z=0
    so dark-fantasy Legends pop unmistakably on basalt slabs and look epic at 2.15x X-Ray!"""
    sz, sy, sx = alb_vol.shape[:3]
    if sz >= max_sz:
        alb_vol = alb_vol[:max_sz - 1]
        mat_vol = mat_vol[:max_sz - 1]
        sz = max_sz - 1
    out_alb = np.zeros((sz + 1, sy, sx, 4), dtype=np.uint8)
    out_mat = np.zeros((sz + 1, sy, sx), dtype=np.uint8)
    out_alb[1:] = alb_vol
    out_mat[1:] = mat_vol

    cx, cy = (sx - 1) * 0.5, (sy - 1) * 0.5
    r_outer = min(sx, sy) * 0.43
    r_inner = r_outer - (1.8 if min(sx, sy) >= 26 else 1.5)
    glow_col = TAG_COLORS.get(tag, (214, 166, 70))
    for y in range(sy):
        for x in range(sx):
            d = math.hypot(x - cx, y - cy)
            if d <= r_outer:
                if d >= r_inner:
                    out_alb[0, y, x] = (glow_col[0], glow_col[1], glow_col[2], 255)
                    out_mat[0, y, x] = MAT_EMISSIVE
                else:
                    out_alb[0, y, x] = (32, 40, 54, 255)
                    out_mat[0, y, x] = MAT_METAL
    return out_alb, out_mat


def classify_materials(albedo_vol: np.ndarray, emissive_vol: np.ndarray, tag: str) -> np.ndarray:
    solid = albedo_vol[..., 3] > 127
    mat = np.zeros(albedo_vol.shape[:3], dtype=np.uint8)
    mat[solid] = MAT_MATTE

    rgb = albedo_vol[..., :3].astype(np.float32)
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    luma = 0.299 * r + 0.587 * g + 0.114 * b
    max_c = np.maximum(np.maximum(r, g), b)
    min_c = np.minimum(np.minimum(r, g), b)
    sat = (max_c - min_c) / np.maximum(max_c, 1.0)

    is_brass = solid & (r > 155) & (g > 115) & (b < 115) & (r - b > 55)
    is_steel = solid & (luma > 140) & (luma < 218) & (sat < 0.14)
    mat[is_brass | is_steel] = MAT_METAL

    if tag in ("CRYO", "AETHER"):
        is_glass = solid & (b > 165) & (luma > 125) & (sat > 0.22)
        mat[is_glass] = MAT_GLASS

    ply_emi = emissive_vol[..., 3] > 127
    vivid_glow = solid & (max_c >= 190) & (sat >= 0.45) & (luma >= 75)
    mat[ply_emi | vivid_glow] = MAT_EMISSIVE
    return mat


def fit_slice_pair(alb_strip: np.ndarray, emi_strip: np.ndarray, n_slices: int, max_xy: int = 28, max_z: int = 31) -> tuple[np.ndarray, np.ndarray, int, int, int]:
    h, total_w = alb_strip.shape[:2]
    sx = total_w // n_slices
    sy = h
    alb_v = np.zeros((n_slices, sy, sx, 4), dtype=np.uint8)
    emi_v = np.zeros((n_slices, sy, sx, 4), dtype=np.uint8)
    for z in range(n_slices):
        alb_v[z] = alb_strip[:, z * sx:(z + 1) * sx]
        emi_v[z] = emi_strip[:, z * sx:(z + 1) * sx]

    non_empty_z = [z for z in range(n_slices) if (alb_v[z, ..., 3] > 127).any()]
    if non_empty_z:
        alb_v = alb_v[non_empty_z[0]:non_empty_z[-1] + 1]
        emi_v = emi_v[non_empty_z[0]:non_empty_z[-1] + 1]

    if alb_v.shape[0] > max_z:
        idx = np.linspace(0, alb_v.shape[0] - 1, max_z).round().astype(int)
        alb_v = alb_v[idx]
        emi_v = emi_v[idx]

    sz, sy, sx = alb_v.shape[:3]
    out_d = max(20, min(max_xy, ((max(sx, sy) + 1) // 2) * 2))
    if max(sx, sy) > out_d:
        scale = float(out_d) / float(max(sx, sy))
        nsx = max(12, int(round(sx * scale)))
        nsy = max(12, int(round(sy * scale)))
        r_alb = np.zeros((sz, nsy, nsx, 4), dtype=np.uint8)
        r_emi = np.zeros((sz, nsy, nsx, 4), dtype=np.uint8)
        for z in range(sz):
            r_alb[z] = np.array(Image.fromarray(alb_v[z], "RGBA").resize((nsx, nsy), Image.Resampling.NEAREST))
            r_emi[z] = np.array(Image.fromarray(emi_v[z], "RGBA").resize((nsx, nsy), Image.Resampling.NEAREST))
        alb_v, emi_v = r_alb, r_emi
        sz, sy, sx = alb_v.shape[:3]

    out_alb = np.zeros((sz, out_d, out_d, 4), dtype=np.uint8)
    out_emi = np.zeros((sz, out_d, out_d, 4), dtype=np.uint8)
    ox = (out_d - sx) // 2
    oy = (out_d - sy) // 2
    out_alb[:, oy:oy + sy, ox:ox + sx] = alb_v
    out_emi[:, oy:oy + sy, ox:ox + sx] = emi_v
    return out_alb, out_emi, out_d, out_d, sz


def project_4view_surface_colors(vol: np.ndarray, views: tuple, side_nose: str = "left") -> np.ndarray:
    """Crisp orthographic surface texture projection onto ply2d's carved 3D visual hull:
    Projects FRONT onto front-most voxels (+Y), BACK onto back-most voxels (-Y),
    SIDE onto left/right flanks (-X/+X), and preserves TOP on upward roofs (+Z).
    Guarantees anime faces, eyes, glowing weapons, cloaks, and halos stay razor-legible!"""
    v_top, v_side, v_front, v_back = views
    sz, sy, sx = vol.shape[:3]
    out = vol.copy()
    occ = out[..., 3] > 127

    # Fit views cleanly to (sx, sy, sz) if bevel/carve differed by 1px
    f_arr = np.array(Image.fromarray(v_front, "RGBA").resize((sx, sz), Image.Resampling.NEAREST))
    b_arr = np.array(Image.fromarray(v_back[:, ::-1], "RGBA").resize((sx, sz), Image.Resampling.NEAREST))
    s_aligned = v_side[:, ::-1] if side_nose == "left" else v_side
    s_arr = np.array(Image.fromarray(s_aligned, "RGBA").resize((sy, sz), Image.Resampling.NEAREST))
    t_arr = np.array(Image.fromarray(v_top, "RGBA").resize((sx, sy), Image.Resampling.NEAREST))

    for z in range(sz):
        r = sz - 1 - z
        # Side flanks (paint first so front/back features take priority at corners)
        for y in range(sy):
            xs = np.nonzero(occ[z, y])[0]
            if len(xs) > 0 and s_arr[r, y, 3] > 127:
                out[z, y, xs[0], :3] = s_arr[r, y, :3]
                out[z, y, xs[-1], :3] = s_arr[r, y, :3]
        # Back & Front faces (front-most & back-most solid voxel per column!)
        for x in range(sx):
            ys = np.nonzero(occ[z, :, x])[0]
            if len(ys) == 0:
                continue
            if b_arr[r, x, 3] > 127:
                out[z, ys[0], x, :3] = b_arr[r, x, :3]
                if len(ys) > 2:
                    out[z, ys[1], x, :3] = b_arr[r, x, :3]
            if f_arr[r, x, 3] > 127:
                out[z, ys[-1], x, :3] = f_arr[r, x, :3]
                if len(ys) > 2:
                    out[z, ys[-2], x, :3] = f_arr[r, x, :3]

    # Top exposed roof voxels keep crisp TOP hair/hat/shoulder silhouette colors!
    for y in range(sy):
        for x in range(sx):
            zs = np.nonzero(occ[:, y, x])[0]
            if len(zs) > 0 and t_arr[y, x, 3] > 127:
                # Only paint roof if not cutting across the very front face layer
                z_top = zs[-1]
                is_front_face = (y == sy - 1) or (not occ[z_top, min(sy - 1, y + 1), x])
                if not is_front_face or z_top >= sz - 3:
                    out[z_top, y, x, :3] = t_arr[y, x, :3]
    return out


def pack_strip(vol: np.ndarray) -> np.ndarray:
    sz, sy, sx = vol.shape[:3]
    out = np.zeros((sy, sx * sz, 4), dtype=np.uint8)
    for z in range(sz):
        out[:, z * sx:(z + 1) * sx] = vol[z]
    return out


def compute_smooth_normals_from_vol(alb_vol: np.ndarray, mat_vol: np.ndarray) -> np.ndarray:
    sz, sy, sx = alb_vol.shape[:3]
    occ = (alb_vol[..., 3] > 127).astype(np.float32)
    pad = np.pad(occ, 1, mode="constant", constant_values=0.0)
    nx = np.zeros_like(occ)
    ny = np.zeros_like(occ)
    nz = np.zeros_like(occ)
    for dz in (-1, 0, 1):
        for dy in (-1, 0, 1):
            for dx in (-1, 0, 1):
                if dx == 0 and dy == 0 and dz == 0:
                    continue
                w = 1.0 / np.sqrt(dx * dx + dy * dy + dz * dz)
                sl = pad[1 + dz:1 + dz + sz, 1 + dy:1 + dy + sy, 1 + dx:1 + dx + sx]
                nx -= sl * dx * w
                ny -= sl * dy * w
                nz -= sl * dz * w
    nz += 0.42
    length = np.sqrt(nx * nx + ny * ny + nz * nz)
    length = np.where(length < 1e-5, 1.0, length)
    nx /= length
    ny /= length
    nz /= length

    out = np.zeros((sz, sy, sx, 4), dtype=np.uint8)
    solid = alb_vol[..., 3] > 127
    out[solid, 0] = np.clip((nx[solid] * 0.5 + 0.5) * 255.0, 0, 255).astype(np.uint8)
    out[solid, 1] = np.clip((ny[solid] * 0.5 + 0.5) * 255.0, 0, 255).astype(np.uint8)
    out[solid, 2] = np.clip((nz[solid] * 0.5 + 0.5) * 255.0, 0, 255).astype(np.uint8)
    out[solid, 3] = mat_vol[solid]
    return out


def render_shiftward_lit(alb_vol: np.ndarray, nrm_vol: np.ndarray, yaw_deg: float, z_stretch: float = 1.0, scale: int = 4) -> Image.Image:
    sz, sy, sx = alb_vol.shape[:3]
    rad = math.radians(yaw_deg)
    ca, sa = math.cos(rad), math.sin(rad)
    sun = np.array([-0.52, -0.44, 0.73], dtype=np.float32)
    sun /= np.linalg.norm(sun)
    view_d = np.array([0.0, 0.56, 0.83], dtype=np.float32)
    view_d /= np.linalg.norm(view_d)
    half_v = sun + view_d
    half_v /= np.linalg.norm(half_v)

    cw = int(sx * 1.7 + 10)
    ch = int(sy * 1.1 + sz * z_stretch + 12)
    canvas = np.zeros((ch, cw, 4), dtype=np.uint8)
    ox, oy = cw * 0.5, ch - sy * 0.52 - 4.0

    for py in range(ch):
        for px in range(cw):
            for z in range(sz - 1, -1, -1):
                rx = px - ox
                ry = (py - (oy - z * z_stretch)) / 0.56
                lx = rx * ca + ry * sa + sx * 0.5
                ly = -rx * sa + ry * ca + sy * 0.5
                if 0 <= lx < sx and 0 <= ly < sy:
                    ix, iy = int(lx), int(ly)
                    if alb_vol[z, iy, ix, 3] > 127:
                        base = alb_vol[z, iy, ix, :3].astype(np.float32)
                        mat = int(nrm_vol[z, iy, ix, 3])
                        if mat <= 90:
                            col = np.clip(base * 1.18, 0, 255)
                        else:
                            n = nrm_vol[z, iy, ix, :3].astype(np.float32) / 255.0 * 2.0 - 1.0
                            nr = np.array([n[0] * ca - n[1] * sa, n[0] * sa + n[1] * ca, n[2]], dtype=np.float32)
                            nl = np.linalg.norm(nr)
                            if nl > 1e-4:
                                nr /= nl
                            ndotl = max(0.0, float(np.dot(nr, sun)))
                            ndoth = max(0.0, float(np.dot(nr, half_v)))
                            spec = (ndoth ** 16.0) * 1.15 if mat == MAT_METAL else ((ndoth ** 24.0) * 1.45 if mat == MAT_GLASS else 0.0)
                            col = base * (np.array([0.48, 0.52, 0.62]) + np.array([0.82, 0.78, 0.68]) * ndotl) + np.array([255.0, 242.0, 210.0]) * spec
                            col = np.clip(col, 0, 255)
                        canvas[py, px, :3] = col.astype(np.uint8)
                        canvas[py, px, 3] = 255
                        break
    im = Image.fromarray(canvas, "RGBA")
    return im.resize((cw * scale, ch * scale), Image.Resampling.NEAREST)


def build_shiftward_preview_sheet(alb_vol: np.ndarray, nrm_vol: np.ndarray, out_path: str, label: str) -> None:
    views = [
        ("Front 0°", render_shiftward_lit(alb_vol, nrm_vol, 0.0, 1.0, 4)),
        ("3/4 +35°", render_shiftward_lit(alb_vol, nrm_vol, 35.0, 1.0, 4)),
        ("Side 90°", render_shiftward_lit(alb_vol, nrm_vol, 90.0, 1.0, 4)),
        ("Back 180°", render_shiftward_lit(alb_vol, nrm_vol, 180.0, 1.0, 4)),
        ("2.15x X-RAY!", render_shiftward_lit(alb_vol, nrm_vol, 35.0, 2.15, 3)),
    ]
    cell_w, cell_h = 196, 224
    sheet = Image.new("RGB", (cell_w * len(views), cell_h), (28, 42, 34))
    draw = ImageDraw.Draw(sheet)
    for i, (cap, im) in enumerate(views):
        x0 = i * cell_w
        draw.rectangle([x0 + 4, 4, x0 + cell_w - 4, cell_h - 4], fill=(38, 58, 46), outline=(88, 120, 96))
        im_fit = im.copy()
        im_fit.thumbnail((cell_w - 16, cell_h - 34), Image.Resampling.NEAREST)
        sheet.paste(im_fit, (x0 + (cell_w - im_fit.width) // 2, (cell_h - 24 - im_fit.height) // 2), im_fit)
        draw.text((x0 + 10, cell_h - 22), f"{label} {cap}", fill=(250, 236, 196))
    sheet.save(out_path)


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("four_view_sheet", help="Input 4-view orthographic pixel sheet PNG/JPG")
    ap.add_argument("legend_id", help="Legend ID e.g. L06")
    ap.add_argument("--tag", default="AETHER", help="Element tag")
    ap.add_argument("--slices", type=int, default=31, help="Target slice height (<=33)")
    ap.add_argument("--max-xy", type=int, default=28, help="Max XY footprint (<=30)")
    ap.add_argument("--width-boost", type=float, default=1.28, help="Heroic chibi width ratio")
    ap.add_argument("--colours", type=int, default=16, help="Clean broad-cluster palette size")
    ap.add_argument("--bg-tol", type=int, default=32)
    ap.add_argument("--order", default="reading", choices=["auto", "reading"])
    ap.add_argument("--side-nose", default="left", choices=["left", "right"])
    ap.add_argument("--top-nose", default="down", choices=["auto", "down", "up"])
    ap.add_argument("--bevel", type=int, default=1)
    args = ap.parse_args()

    os.makedirs(VOXEL_DIR, exist_ok=True)
    tmp_dir = os.path.join(ROOT, "assets", "art", "legends", "ply2d_work", args.legend_id)
    os.makedirs(tmp_dir, exist_ok=True)

    clean_native_sheet = os.path.join(tmp_dir, "clean_native_4view.png")
    W, L, H, clean_views = build_native_clean_4view_sheet(
        args.four_view_sheet, min(33, args.slices), args.width_boost, args.bg_tol, args.order, clean_native_sheet,
        max_xy=args.max_xy, max_z=min(33, args.slices),
    )
    print(f"[PRE-FILTER] Native clean 4-view sheet: W={W}, L={L}, H={H} -> {clean_native_sheet}")

    raw_slices = os.path.join(tmp_dir, "raw_slices.png")
    raw_normals = os.path.join(tmp_dir, "raw_normals.png")
    raw_emissive = os.path.join(tmp_dir, "raw_emissive.png")
    check_png = os.path.join(tmp_dir, "ply2d_check.png")
    sw_preview = os.path.join(tmp_dir, "shiftward_preview.png")

    cmd = [
        sys.executable, PLY2D_SCRIPT,
        clean_native_sheet, raw_slices,
        "--slices", str(H),
        "--order", "reading",
        "--side-nose", args.side_nose,
        "--top-nose", args.top_nose,
        "--round",
        "--colours", str(args.colours),
        "--shade", "0.0",
        "--bg-tol", "16",
        "--dark-thresh", "0",
        "--bevel", str(args.bevel),
        "--normals", raw_normals,
        "--emissive", raw_emissive,
        "--preview", check_png,
    ]
    res = subprocess.run(cmd, capture_output=True, text=True)
    if res.stdout:
        print(res.stdout.strip())
    if res.returncode != 0:
        print(res.stderr, file=sys.stderr)
        return res.returncode

    alb_img = np.array(Image.open(raw_slices).convert("RGBA"))
    emi_img = np.array(Image.open(raw_emissive).convert("RGBA"))
    n_slices = H
    if alb_img.shape[1] % n_slices != 0:
        for cand in range(34, 8, -1):
            if alb_img.shape[1] % cand == 0:
                n_slices = cand
                break

    # Project crisp 4-face orthographic colors directly onto ply2d's carved hull BEFORE padding!
    h_raw, w_raw_tot = alb_img.shape[:2]
    sx_raw = w_raw_tot // n_slices
    raw_vol = np.zeros((n_slices, h_raw, sx_raw, 4), dtype=np.uint8)
    for z in range(n_slices):
        raw_vol[z] = alb_img[:, z * sx_raw:(z + 1) * sx_raw]
    raw_vol = project_4view_surface_colors(raw_vol, clean_views, args.side_nose)
    alb_img = pack_strip(raw_vol)

    alb_vol, emi_vol, sx, sy, sz = fit_slice_pair(alb_img, emi_img, n_slices, max_xy=args.max_xy, max_z=min(33, args.slices))
    mat_vol = classify_materials(alb_vol, emi_vol, args.tag)
    alb_vol, mat_vol = add_tactical_base_ring(alb_vol, mat_vol, args.tag, max_sz=34)
    sz = alb_vol.shape[0]
    nrm_vol = compute_smooth_normals_from_vol(alb_vol, mat_vol)

    model_key = f"legend_{args.legend_id}"
    out_alb = os.path.join(VOXEL_DIR, f"{model_key}_albedo.png")
    out_nrm = os.path.join(VOXEL_DIR, f"{model_key}_normal.png")
    Image.fromarray(pack_strip(alb_vol), "RGBA").save(out_alb, optimize=True)
    Image.fromarray(pack_strip(nrm_vol), "RGBA").save(out_nrm, optimize=True)

    build_shiftward_preview_sheet(alb_vol, nrm_vol, sw_preview, args.legend_id)

    manifest = {}
    if os.path.exists(MANIFEST_PATH):
        with open(MANIFEST_PATH, "r", encoding="utf-8") as f:
            manifest = json.load(f)
    voxels_count = int(np.sum(alb_vol[..., 3] > 127))
    manifest[model_key] = {
        "name": model_key,
        "sx": int(sx),
        "sy": int(sy),
        "sz": int(sz),
        "voxels": voxels_count,
        "albedo": f"res://assets/voxels/{model_key}_albedo.png",
        "normal": f"res://assets/voxels/{model_key}_normal.png",
    }
    with open(MANIFEST_PATH, "w", encoding="utf-8") as f:
        json.dump(manifest, f, indent=2)

    print(f"[SHIFTWARD VOXEL] {model_key} -> {sx}x{sy}x{sz} ({voxels_count} voxels) -> {sw_preview}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
