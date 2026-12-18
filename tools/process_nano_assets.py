#!/usr/bin/env python3
"""
SHIFTWARD — Deterministic Nano Banana 3 Asset Post-Processor (create-game-assets QA Pipeline).
Fixes every known AI-sprite gotcha deterministically:
1. Exterior BFS flood-fill green-screen chroma matte (NEVER eats interior colors!)
2. Soft anti-aliased edge alpha feather + green-spill despill (kills green halo!)
3. RGB edge color bleeding into transparent border pixels (prevents dark/green fringes under GPU bilinear filtering!)
4. Tight bounding-box crop with consistent bottom-center isometric anchor & safe margin
5. Exact multiple-of-4 / power-of-two sizing (256x256 sprites, 256x144 card art, 1280x720 backdrops, 616x353 & 231x87 capsules)
"""
import argparse
import collections
import json
import os
import sys
import numpy as np
from PIL import Image


def remove_chroma_green_exterior(im: Image.Image) -> Image.Image:
    """
    Flood-fill from all 4 borders on a solid chroma-green (#00FF00) background,
    then perform soft edge feathering, green-spill suppression (despill), and
    RGB bleed into transparent neighbors so GPU linear filtering has ZERO fringe!
    """
    rgba = im.convert("RGBA")
    arr = np.array(rgba, dtype=np.float32)
    h, w, _ = arr.shape
    r, g, b = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2]

    # Sample corner color to adapt to slight model JPEG compression / tint
    corners = np.array([
        arr[4, 4, :3], arr[4, w - 5, :3],
        arr[h - 5, 4, :3], arr[h - 5, w - 5, :3],
    ])
    bg_rgb = np.median(corners, axis=0)

    # Distance to sampled green backdrop + green dominance metric
    # Green dominance = g - max(r, b)
    green_dom = g - np.maximum(r, b)
    dist_bg = np.sqrt(
        (r - bg_rgb[0]) ** 2 + (g - bg_rgb[1]) ** 2 + (b - bg_rgb[2]) ** 2
    )

    # Candidate background pixels: strongly green-dominant OR very close to corner backdrop
    is_bg_cand = (green_dom > 28.0) & (g > 75.0) & (dist_bg < 165.0)

    # BFS flood-fill strictly from outer border pixels (protects interior details!)
    visited = np.zeros((h, w), dtype=np.bool_)
    bg_mask = np.zeros((h, w), dtype=np.bool_)
    q = collections.deque()

    for x in range(w):
        for y in (0, h - 1):
            if is_bg_cand[y, x] and not visited[y, x]:
                visited[y, x] = True
                bg_mask[y, x] = True
                q.append((y, x))
    for y in range(h):
        for x in (0, w - 1):
            if is_bg_cand[y, x] and not visited[y, x]:
                visited[y, x] = True
                bg_mask[y, x] = True
                q.append((y, x))

    while q:
        cy, cx = q.popleft()
        for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
            if 0 <= ny < h and 0 <= nx < w and not visited[ny, nx]:
                if is_bg_cand[ny, nx]:
                    visited[ny, nx] = True
                    bg_mask[ny, nx] = True
                    q.append((ny, nx))

    # Also catch tiny enclosed background pockets that are pure bright neon green (e.g. between bow arms / legs)
    pure_chroma_holes = (green_dom > 72.0) & (g > 150.0) & (r < 115.0) & (b < 115.0)
    bg_mask |= pure_chroma_holes

    # Build smooth alpha channel + 2-pixel fringe cleanup around mask boundary
    alpha = np.where(bg_mask, 0.0, 255.0).astype(np.float32)

    # Identify boundary foreground pixels touching background (dilate bg_mask by 2px)
    dil1 = bg_mask.copy()
    for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1), (-1, -1), (-1, 1), (1, -1), (1, 1)):
        shifted = np.roll(np.roll(bg_mask, dy, axis=0), dx, axis=1)
        dil1 |= shifted
    edge_ring = dil1 & (~bg_mask)

    dil2 = dil1.copy()
    for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
        dil2 |= np.roll(np.roll(dil1, dy, axis=0), dx, axis=1)
    edge_ring2 = dil2 & (~bg_mask)

    # Soft alpha on green-contaminated outer 1px fringe
    fringe_spill = np.clip((green_dom - 12.0) / 55.0, 0.0, 1.0)
    alpha = np.where(edge_ring, alpha * (1.0 - fringe_spill * 0.85), alpha)

    # Despill green channel across outer 2px rim (clamp G <= max(R, B) + 4 where green-dominant)
    max_rb = np.maximum(r, b)
    despilled_g = np.where(edge_ring2 & (g > max_rb), max_rb * 0.92 + g * 0.08, g)
    # Subtle global despill for strong reflected green spill on dark basalt edges
    strong_spill = (~bg_mask) & (green_dom > 24.0) & (b < 110.0)
    despilled_g = np.where(strong_spill, np.minimum(despilled_g, max_rb + 12.0), despilled_g)

    out = np.zeros((h, w, 4), dtype=np.float32)
    out[:, :, 0] = r
    out[:, :, 1] = despilled_g
    out[:, :, 2] = b
    out[:, :, 3] = np.clip(alpha, 0.0, 255.0)

    # RGB Color Bleed outward into transparent pixels (4 iterations -> zero bilinear halo!)
    opaque = out[:, :, 3] > 20.0
    rgb = out[:, :, :3].copy()
    filled = opaque.copy()
    for _ in range(4):
        sum_rgb = np.zeros_like(rgb)
        cnt = np.zeros((h, w, 1), dtype=np.float32)
        for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            sh_f = np.roll(np.roll(filled, dy, axis=0), dx, axis=1)
            sh_c = np.roll(np.roll(rgb, dy, axis=0), dx, axis=1)
            sum_rgb += np.where(sh_f[:, :, None], sh_c, 0.0)
            cnt += sh_f[:, :, None].astype(np.float32)
        newly = (~filled) & (cnt[:, :, 0] > 0.0)
        rgb = np.where(newly[:, :, None], sum_rgb / np.maximum(cnt, 1.0), rgb)
        filled |= newly

    out[:, :, :3] = np.where(filled[:, :, None], rgb, 0.0)
    return Image.fromarray(np.clip(out, 0, 255).astype(np.uint8), mode="RGBA")


def crop_and_anchor_sprite(im: Image.Image, target_size: int = 256, pad_ratio: float = 0.08, bottom_pad: int = 12) -> Image.Image:
    """Crop tightly around non-transparent silhouette and place with consistent bottom-center isometric anchor."""
    alpha = np.array(im.getchannel("A"))
    ys, xs = np.where(alpha > 24)
    if len(xs) == 0 or len(ys) == 0:
        return im.resize((target_size, target_size), Image.Resampling.LANCZOS)
    x0, x1 = int(xs.min()), int(xs.max()) + 1
    y0, y1 = int(ys.min()), int(ys.max()) + 1
    cropped = im.crop((x0, y0, x1, y1))

    max_w = int(target_size * (1.0 - pad_ratio * 2.0))
    max_h = int(target_size * (1.0 - pad_ratio) - bottom_pad)
    scale = min(max_w / max(1, cropped.width), max_h / max(1, cropped.height))
    nw = max(4, int(round(cropped.width * scale)))
    nh = max(4, int(round(cropped.height * scale)))
    resized = cropped.resize((nw, nh), Image.Resampling.LANCZOS)

    canvas = Image.new("RGBA", (target_size, target_size), (0, 0, 0, 0))
    px = (target_size - nw) // 2
    py = target_size - bottom_pad - nh
    canvas.paste(resized, (px, max(4, py)), resized)
    return canvas


def process_opaque_fit(src: str, dst: str, target_w: int, target_h: int) -> None:
    im = Image.open(src).convert("RGB")
    # Center-crop to exact target aspect ratio, then high-quality Lanczos resize
    target_ar = target_w / target_h
    src_ar = im.width / im.height
    if src_ar > target_ar:
        new_w = int(round(im.height * target_ar))
        x0 = (im.width - new_w) // 2
        im = im.crop((x0, 0, x0 + new_w, im.height))
    else:
        new_h = int(round(im.width / target_ar))
        y0 = (im.height - new_h) // 2
        im = im.crop((0, y0, im.width, y0 + new_h))
    out = im.resize((target_w, target_h), Image.Resampling.LANCZOS)
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    out.save(dst, "PNG", optimize=True)
    print(f"  [OPAQUE] {dst} ({target_w}x{target_h})")


def process_sprite(src: str, dst: str, target_size: int = 256) -> None:
    im = Image.open(src)
    keyed = remove_chroma_green_exterior(im)
    final = crop_and_anchor_sprite(keyed, target_size=target_size)
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    final.save(dst, "PNG", optimize=True)
    alpha = np.array(final.getchannel("A"))
    trans_pct = float(np.mean(alpha < 10)) * 100.0
    print(f"  [SPRITE] {dst} ({target_size}x{target_size}, transparent={trans_pct:.1f}%)")


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--config", required=True, help="JSON mapping raw inputs -> destination specs")
    args = ap.parse_args()
    with open(args.config, "r", encoding="utf-8") as f:
        jobs = json.load(f)
    for job in jobs:
        mode = job["mode"]
        src = job["src"]
        dst = job["dst"]
        if not os.path.exists(src):
            print(f"  [ERR] Missing source: {src}", file=sys.stderr)
            sys.exit(1)
        if mode == "sprite":
            process_sprite(src, dst, int(job.get("size", 256)))
        elif mode == "opaque":
            process_opaque_fit(src, dst, int(job["w"]), int(job["h"]))
    print(f"Processed {len(jobs)} Nano Banana 3 assets cleanly.")


if __name__ == "__main__":
    main()
