#!/usr/bin/env python3
"""
SHIFTWARD v0.4 — Clean Static-Frame Isolation Pass for ALL 6 Legends (L01–L06).

Ensures the metallic obsidian-and-gold TCG card frame (outer filigree border, Cost gem,
header plate + title/subtitle + SR/SSR stamp, ELEMENT • SLOT pill, bottom ATK/DEF/SHIFT
panel) keeps its 100% pristine untouched visual (ZERO holo foil wash, ZERO GGX glare/darkening,
ZERO POM warping, ZERO 24K gold tint smearing the text!), while the entire art window AND
3D break-frame character/dragon/weapon/key protrusions keep 100% full 3D POM + GGX + 5-tier Holo!

Packs 3 lossless RGB channels into mask.png (Godot) & Q4 of gbuffer_2x2.webp (Web <relight-card>):
  R = subject_mask  (0 on static frame & sky, 1 on hero/dragon/break-frame)
  G = art_gate      (0 on pure static TCG frame -> pure flat2D, 1 on art window + break-frame)
  B = pom_guard     (art_gate smoothly eroded inward along static frame edge -> zero POM bleed!)
"""
from __future__ import annotations

from pathlib import Path
import cv2
import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(r"d:\gamstu\shiftward")
GODOT_GBUF_DIR = ROOT / "assets" / "art" / "legends" / "gbuffer"
WORK_DIR = ROOT / "assets" / "art" / "legends" / "card_gbuffer_work"
WEB_RELIGHT_DIR = ROOT / "builds" / "web" / "relight"
MEDIA_DIR = ROOT / "media"

CROP_X0, CROP_Y0, CROP_X1, CROP_Y1 = 50, 104, 782, 1143
CW, CH = CROP_X1 - CROP_X0, CROP_Y1 - CROP_Y0  # 732 x 1039

IDS = ["L01", "L02", "L03", "L04", "L05", "L06"]


def make_poly_slab(poly_full: list[tuple[float, float]], tw: int, th: int, scale: int = 4) -> np.ndarray:
    im = Image.new("L", (tw * scale, th * scale), 0)
    d = ImageDraw.Draw(im)
    sx, sy = (tw * scale) / float(CW), (th * scale) / float(CH)
    pts = [((x - CROP_X0) * sx, (y - CROP_Y0) * sy) for x, y in poly_full]
    d.polygon(pts, fill=255)
    im = im.resize((tw, th), Image.Resampling.LANCZOS)
    return np.array(im, dtype=np.float32) / 255.0


def build_frame_regions(tw: int, th: int) -> dict[str, np.ndarray]:
    # Exact static TCG card frame geometry matching the 732x1039 slab
    # Slightly inset inner_art by 1px so even the innermost thin gold trim line stays 100% locked!
    inner_art = make_poly_slab([(97, 165), (735, 165), (735, 1097), (97, 1097)], tw, th)
    header_box = make_poly_slab([(189, 163), (709, 163), (739, 210), (709, 256), (189, 256)], tw, th)
    bottom_box = make_poly_slab([(123, 992), (709, 992), (740, 1044), (705, 1100), (127, 1100), (92, 1044)], tw, th)
    hex_gem = make_poly_slab([(149, 145), (202, 176), (202, 241), (149, 272), (96, 241), (96, 176)], tw, th)
    sub_pill = make_poly_slab([(194, 255), (432, 255), (444, 275), (432, 295), (194, 295), (182, 275)], tw, th)

    static_frame = np.clip((1.0 - inner_art) + header_box + bottom_box + hex_gem + sub_pill, 0.0, 1.0)

    # Regions where 3D Break-Frame character/dragon/weapon art is allowed to pop over the side/bottom bezel
    # (NEVER over the Cost gem, header text bar, or sub_pill!)
    bf_allow = np.zeros((th, tw), dtype=np.float32)
    y0_b = int(round((285 - CROP_Y0) / float(CH) * th))
    y1_b = int(round((1012 - CROP_Y0) / float(CH) * th))
    x_l = int(round((112 - CROP_X0) / float(CW) * tw))
    x_r = int(round((720 - CROP_X0) / float(CW) * tw))
    bf_allow[y0_b:y1_b, 0:x_l] = 1.0
    bf_allow[y0_b:y1_b, x_r:tw] = 1.0
    # Slight overlap along very top rim of bottom stat bezel (y: 980..1008) where dragon tail/spear kisses frame
    y_bot0 = int(round((980 - CROP_Y0) / float(CH) * th))
    y_bot1 = int(round((1010 - CROP_Y0) / float(CH) * th))
    bf_allow[y_bot0:y_bot1, x_l:x_r] = 1.0
    # Exclude protected UI chrome strictly
    bf_allow *= (1.0 - np.clip(header_box + hex_gem + sub_pill, 0.0, 1.0))

    return {
        "inner_art": inner_art,
        "static_frame": static_frame,
        "bf_allow": bf_allow,
    }


def main() -> None:
    diag_tiles = []

    for lid in IDS:
        alb_path = GODOT_GBUF_DIR / f"{lid}_albedo.png"
        dep_path = GODOT_GBUF_DIR / f"{lid}_depth.png"
        nrm_path = GODOT_GBUF_DIR / f"{lid}_normal.png"
        msk_path = GODOT_GBUF_DIR / f"{lid}_mask.png"
        raw_sheet_path = WORK_DIR / lid / "raw_2x2.png"

        alb_im = Image.open(alb_path).convert("RGB")
        dep_im = Image.open(dep_path).convert("L")
        nrm_im = Image.open(nrm_path).convert("RGB")
        msk_im = Image.open(msk_path).convert("RGB")

        tw, th = alb_im.size  # 512 x 727
        regions = build_frame_regions(tw, th)
        static_frame = regions["static_frame"]
        bf_allow = regions["bf_allow"]

        # Recover exact Plane-3 Break-Frame character pixels from raw_2x2.png Q2 (Depth > 0.865 inside bf_allow)!
        raw_sheet = Image.open(raw_sheet_path).convert("RGB")
        rw, rh = raw_sheet.size[0] // 2, raw_sheet.size[1] // 2
        raw_q2 = raw_sheet.crop((rw, 0, rw * 2, rh)).convert("L").resize((tw, th), Image.Resampling.BILINEAR)
        raw_depth_01 = np.array(raw_q2, dtype=np.float32) / 255.0

        # Plane 2 static frame depth was <= 0.85; Plane 3 break-frame depth was 0.88..0.98!
        bf_mask = np.clip((raw_depth_01 - 0.858) / 0.032, 0.0, 1.0) * bf_allow
        # Clean tiny speckles & smooth edge anti-aliasing
        bf_u8 = (bf_mask > 0.35).astype(np.uint8)
        n_cc, cc_lbl, cc_stats, _ = cv2.connectedComponentsWithStats(bf_u8, connectivity=8)
        for cid in range(1, n_cc):
            if cc_stats[cid, cv2.CC_STAT_AREA] < 24:
                bf_mask[cc_lbl == cid] = 0.0
        bf_mask = cv2.GaussianBlur(bf_mask, (3, 3), 0.75)

        # G channel: art_gate (0.0 = pure static card frame -> ZERO effects, 1.0 = art window + break-frame!)
        art_gate = np.clip((1.0 - static_frame) + bf_mask, 0.0, 1.0)
        # Keep pure static frame strictly 0.0
        art_gate = np.where(art_gate < 0.04, 0.0, art_gate)

        # B channel: pom_guard (eroded inward from static frame boundary so POM depth smoothly hits 0 at gold border!)
        gate_bin = (art_gate > 0.5).astype(np.uint8)
        dist_from_frame = cv2.distanceTransform(gate_bin, cv2.DIST_L2, 5)
        # Ramp smoothly from 0 at frame edge to 1 at 14px inside art window (and suppress POM on thin break-frame tips)
        pom_guard = np.clip(dist_from_frame / 14.0, 0.0, 1.0) * art_gate
        pom_guard = cv2.GaussianBlur(pom_guard, (5, 5), 1.4) * art_gate

        # R channel: calibrated subject foil mask strictly zeroed on static frame!
        raw_r = np.array(msk_im, dtype=np.float32)[..., 0] / 255.0
        subj_r = np.clip(raw_r * art_gate, 0.0, 1.0)
        # Make break-frame character parts strong subject_mask too
        subj_r = np.maximum(subj_r, bf_mask * 0.92)

        # Pack RGB 3-channel mask: R=subject_mask, G=art_gate, B=pom_guard
        mask_rgb = np.stack([
            np.clip(subj_r * 255.0, 0, 255),
            np.clip(art_gate * 255.0, 0, 255),
            np.clip(pom_guard * 255.0, 0, 255),
        ], axis=-1).astype(np.uint8)
        new_msk_im = Image.fromarray(mask_rgb, "RGB")

        # Clean Depth & Normal strictly on pure static frame so relief shadows & bevels NEVER bleed off the frame!
        dep_f = np.array(dep_im, dtype=np.float32) / 255.0
        # On pure static frame, place depth gently at neutral 0.44 (never casts shadow onto recessed sky!)
        dep_clean = dep_f * art_gate + 0.44 * (1.0 - art_gate)
        new_dep_im = Image.fromarray(np.clip(dep_clean * 255.0, 0, 255).astype(np.uint8), "L")

        nrm_f = np.array(nrm_im, dtype=np.float32)
        neutral_n = np.array([128.0, 128.0, 255.0], dtype=np.float32)
        nrm_clean = nrm_f * art_gate[..., None] + neutral_n[None, None, :] * (1.0 - art_gate[..., None])
        new_nrm_im = Image.fromarray(np.clip(nrm_clean, 0, 255).astype(np.uint8), "RGB")

        # Save Godot calibrated maps
        new_dep_im.save(dep_path)
        new_nrm_im.save(nrm_path)
        new_msk_im.save(msk_path)

        # Assemble exact 2x2 sheet for Web <relight-card> (LOSSLESS WebP so G & B channels have 0 chroma bleed!)
        sheet_web = Image.new("RGB", (tw * 2, th * 2))
        sheet_web.paste(alb_im, (0, 0))
        sheet_web.paste(new_dep_im.convert("RGB"), (tw, 0))
        sheet_web.paste(new_nrm_im, (0, th))
        sheet_web.paste(new_msk_im, (tw, th))
        web_out = WEB_RELIGHT_DIR / lid / "gbuffer_2x2.webp"
        web_out.parent.mkdir(parents=True, exist_ok=True)
        sheet_web.save(web_out, "WEBP", lossless=True, quality=90, method=4)

        # Diagnostic tile: highlight locked static frame (art_gate==0) in crisp cyan tint vs active holo art in normal color!
        alb_np = np.array(alb_im, dtype=np.float32)
        locked = 1.0 - art_gate
        diag = alb_np * (1.0 - locked[..., None] * 0.55) + np.array([25.0, 145.0, 220.0]) * (locked[..., None] * 0.55)
        # Draw subtle bright magenta line on break-frame active overlap
        diag = np.where((bf_mask > 0.5)[..., None], diag * 0.65 + np.array([255.0, 60.0, 180.0]) * 0.35, diag)
        diag_tiles.append(Image.fromarray(np.clip(diag, 0, 255).astype(np.uint8), "RGB").resize((256, 364), Image.Resampling.LANCZOS))

        locked_pct = float((art_gate < 0.05).mean()) * 100.0
        bf_pct = float((bf_mask > 0.5).mean()) * 100.0
        print(f"[OK] {lid}: locked_frame={locked_pct:.1f}% | breakframe_art={bf_pct:.1f}% | web_webp={web_out.stat().st_size // 1024} KB")

    # Save 6-card diagnostic proof sheet
    out_diag = Image.new("RGB", (256 * 6, 364), (10, 12, 18))
    for i, t in enumerate(diag_tiles):
        out_diag.paste(t, (i * 256, 0))
    diag_path = MEDIA_DIR / "clean_frame_mask_verify.png"
    out_diag.save(diag_path)
    print(f"[SAVED] Diagnostic frame-lock proof -> {diag_path}")


if __name__ == "__main__":
    main()
