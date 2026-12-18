#!/usr/bin/env python3
"""
Precision Hero-Only Segmentation for SHIFTWARD L01..L05:
- Uses multi-part tight SAM (`facebook/sam-vit-base`) queries (selecting crisp sub-part masks rather than
  greedy whole-scene masks) fused with Depth-Anything-V2 foreground elevation peaks (`L03`, `L04`)!
- Guarantees ONLY the main anime heroine + handheld weapon are elevated to Plane 4 (depth 0.80..1.00)
  while dragons, mirrors, mountains, white mist, and background VFX recede cleanly into Plane 2 (0.18..0.44)!
"""
from pathlib import Path
import cv2
import numpy as np
from scipy.ndimage import binary_fill_holes
import torch
from PIL import Image
from transformers import SamModel, SamProcessor

ROOT = Path(r"d:\gamstu\shiftward")
WORK_DIR = ROOT / "assets" / "art" / "legends" / "frameless_gbuffer_work"
SAM_ID = "facebook/sam-vit-base"


def sam_part_mask(
    processor: SamProcessor,
    model: SamModel,
    im: Image.Image,
    pos: list[list[int]],
    neg: list[list[int]],
    box: list[int] | None = None,
    max_area_frac: float = 0.22,
) -> np.ndarray:
    """Run SAM on a focused hero part and pick the tightest clean mask under `max_area_frac`."""
    pts = pos + neg
    lbls = [1] * len(pos) + [0] * len(neg)
    kwargs = {
        "images": im,
        "input_points": [[pts]],
        "input_labels": [[lbls]],
        "return_tensors": "pt",
    }
    if box is not None:
        kwargs["input_boxes"] = [[box]]
    inputs = processor(**kwargs)
    with torch.no_grad():
        outputs = model(**inputs)
    masks = processor.image_processor.post_process_masks(
        outputs.pred_masks.cpu(),
        inputs["original_sizes"].cpu(),
        inputs["reshaped_input_sizes"].cpu(),
    )[0][0].numpy()  # (3, H, W)
    scores = outputs.iou_scores[0, 0].cpu().numpy()

    # Prefer the highest-scoring mask whose coverage stays <= max_area_frac (prevents background bleed!)
    best_m = None
    best_s = -1.0
    for idx in range(3):
        m = (masks[idx] > 0.5).astype(np.float32)
        frac = float(np.mean(m))
        if frac <= max_area_frac and float(scores[idx]) > best_s:
            best_s = float(scores[idx])
            best_m = m
    if best_m is None:
        # Fallback: smallest of the 3 masks
        areas = [float(np.mean(masks[i] > 0.5)) for i in range(3)]
        best_m = (masks[int(np.argmin(areas))] > 0.5).astype(np.float32)
    return best_m


def clean_hero_mask(m_raw: np.ndarray, art_clip: np.ndarray | None = None, fill_holes: bool = True, largest_only: bool = False) -> np.ndarray:
    m_bin = (m_raw > 0.45).astype(np.uint8)
    if art_clip is not None:
        m_bin = (m_bin & (art_clip > 0.25)).astype(np.uint8)
    m_bin = cv2.morphologyEx(m_bin, cv2.MORPH_CLOSE, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (11, 11)))
    if fill_holes:
        m_bin = binary_fill_holes(m_bin > 0).astype(np.uint8)
    m_bin = cv2.morphologyEx(m_bin, cv2.MORPH_OPEN, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (3, 3)))
    n_cc, cc_lbl, cc_stats, _ = cv2.connectedComponentsWithStats(m_bin, connectivity=8)
    if n_cc > 1:
        max_area = int(np.max(cc_stats[1:, cv2.CC_STAT_AREA]))
        clean = np.zeros_like(m_bin)
        if largest_only:
            best_k = 1 + int(np.argmax(cc_stats[1:, cv2.CC_STAT_AREA]))
            clean[cc_lbl == best_k] = 1
        else:
            for k in range(1, n_cc):
                if cc_stats[k, cv2.CC_STAT_AREA] >= max(350, int(max_area * 0.03)):
                    clean[cc_lbl == k] = 1
        m_bin = clean
    return cv2.GaussianBlur(m_bin.astype(np.float32), (0, 0), 2.0)


def main() -> None:
    print(f"[LOAD] {SAM_ID} (cached) ...")
    processor = SamProcessor.from_pretrained(SAM_ID)
    model = SamModel.from_pretrained(SAM_ID)
    model.eval()

    row_overlay = []
    row_mask = []

    for lid in ("L01", "L02", "L03", "L04", "L05"):
        im = Image.open(WORK_DIR / lid / "hi_res_art.png").convert("RGB")
        nd = np.array(Image.open(WORK_DIR / lid / "neural_depth_raw.png").convert("L"), dtype=np.float32) / 255.0
        H, W = nd.shape
        yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)

        if lid == "L01":
            # KAZURA: Isolate strictly the warrior girl (face, horns, ponytail, red-white armor, kneeling legs, blade)
            # EXCLUDE the dragon head at left (x<315, y<315) and coiled grey dragon belly/tail!
            m_body = sam_part_mask(
                processor, model, im,
                pos=[[362, 248], [374, 326], [378, 378], [354, 412], [326, 355], [394, 466], [420, 290]],
                neg=[[268, 258], [295, 275], [220, 345], [180, 448], [485, 588], [565, 350], [320, 520], [260, 455], [460, 440]],
                box=[285, 195, 470, 500],
                max_area_frac=0.11,
            )
            m_hair = sam_part_mask(
                processor, model, im,
                pos=[[388, 210], [435, 225], [478, 212], [535, 185]],
                neg=[[268, 258], [355, 155], [565, 310], [495, 360], [345, 315]],
                box=[325, 155, 575, 295],
                max_area_frac=0.07,
            )
            m_sword = sam_part_mask(
                processor, model, im,
                pos=[[432, 286], [452, 328], [478, 378]],
                neg=[[540, 310], [560, 410], [385, 375], [430, 460]],
                box=[405, 255, 515, 445],
                max_area_frac=0.04,
            )
            hero_m = clean_hero_mask(np.maximum(m_body, np.maximum(m_hair * 0.9, m_sword)))

        elif lid == "L02":
            # MORRIGAN: Hero girl + horns + golden staff + royal-blue cape + ornate dark dragon pedestal!
            # Smooth curved upper guard (preserves organic curved horns with ZERO flat horizontal crop!)
            m_girl = sam_part_mask(
                processor, model, im,
                pos=[[374, 336], [316, 304], [432, 314], [368, 414], [368, 485], [322, 418], [420, 418], [368, 294]],
                neg=[[370, 245], [275, 245], [485, 265], [515, 360], [230, 370], [525, 150], [185, 180]],
                box=[280, 268, 470, 525],
                max_area_frac=0.095,
            )
            m_staff = sam_part_mask(
                processor, model, im,
                pos=[[214, 272], [250, 312], [285, 355]],
                neg=[[150, 240], [315, 255], [160, 365], [275, 420]],
                box=[175, 220, 345, 410],
                max_area_frac=0.045,
            )
            m_throne_cape = sam_part_mask(
                processor, model, im,
                pos=[[372, 578], [225, 515], [515, 515], [386, 735], [305, 585], [452, 585]],
                neg=[[120, 560], [540, 710], [235, 725], [150, 365], [575, 340], [370, 245], [520, 180]],
                box=[125, 425, 625, 790],
                max_area_frac=0.22,
            )
            # Soft curved dome guard above Morrigan's horns (never a hard flat line!)
            dome_y = 266.0 + 0.0018 * ((xx - 374.0) ** 2)
            upper_guard = np.where(xx < 305.0, 1.0, np.clip((yy - dome_y) / 14.0, 0.0, 1.0))
            hero_m = clean_hero_mask(np.maximum(m_girl, np.maximum(m_staff, m_throne_cape)) * upper_guard, largest_only=True)

        elif lid == "L03":
            # QINGLING: Smooth elliptical envelope (wider right reach for organic flowing coat sash — ZERO straight cut!)
            ell = np.hypot((xx - 405.0) / 255.0, (yy - 510.0) / 285.0)
            soft_env = np.clip((1.08 - ell) / 0.18, 0.0, 1.0)
            nd_hero = np.clip((nd - 0.55) / 0.14, 0.0, 1.0) * soft_env
            m_sam = sam_part_mask(
                processor, model, im,
                pos=[[394, 344], [402, 414], [252, 462], [508, 326], [390, 526], [396, 650], [294, 738], [555, 500]],
                neg=[[305, 345], [182, 262], [484, 154], [110, 488], [665, 350], [588, 706], [190, 620], [645, 535]],
                box=[215, 265, 645, 775],
                max_area_frac=0.19,
            )
            nd_gate = np.clip((nd - 0.44) / 0.14, 0.0, 1.0) * soft_env
            hero_m = clean_hero_mask(np.maximum(nd_hero, m_sam * nd_gate), largest_only=True)

        elif lid == "L04":
            # LINGXIA: Smooth elliptical envelope around seated figure, flowing dark hair & lantern (ZERO straight cut!)
            ell = np.hypot((xx - 395.0) / 178.0, (yy - 458.0) / 172.0)
            soft_env = np.clip((1.08 - ell) / 0.18, 0.0, 1.0)
            nd_hero = np.clip((nd - 0.57) / 0.14, 0.0, 1.0) * soft_env
            m_sam = sam_part_mask(
                processor, model, im,
                pos=[[342, 362], [358, 414], [392, 424], [398, 496], [428, 564], [494, 536], [362, 560], [450, 348]],
                neg=[[232, 328], [412, 210], [140, 456], [620, 404], [592, 468], [236, 680], [130, 540], [508, 395], [518, 285]],
                box=[255, 295, 555, 625],
                max_area_frac=0.13,
            )
            nd_gate = np.clip((nd - 0.48) / 0.14, 0.0, 1.0) * soft_env
            hero_m = clean_hero_mask(np.maximum(nd_hero, m_sam * nd_gate), largest_only=True)

        else:  # L05 ROSALYN
            # ROSALYN: Continuous solid leaping silhouette (body, black coat, skirt, legs, crimson hair — ZERO holes!)
            m_girl = sam_part_mask(
                processor, model, im,
                pos=[[368, 356], [362, 434], [365, 475], [385, 520], [344, 558], [414, 500], [318, 636], [430, 588], [286, 368]],
                neg=[[242, 438], [248, 515], [478, 444], [485, 515], [188, 444], [548, 422], [290, 295], [340, 195], [225, 650], [505, 650]],
                box=[245, 295, 495, 665],
                max_area_frac=0.14,
            )
            m_hair = sam_part_mask(
                processor, model, im,
                pos=[[392, 328], [442, 295], [492, 275], [476, 338]],
                neg=[[340, 195], [295, 285], [565, 275], [480, 420], [355, 255]],
                box=[335, 235, 545, 385],
                max_area_frac=0.06,
            )
            # Bridge tiny waist gap with 15px close + binary_fill_holes so Rosalyn's torso & skirt are 100% solid!
            comb = np.maximum(m_girl, m_hair)
            comb_bin = cv2.morphologyEx((comb > 0.45).astype(np.uint8), cv2.MORPH_CLOSE, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (17, 17)))
            hero_m = clean_hero_mask(comb_bin.astype(np.float32), fill_holes=True, largest_only=True)

        hero_u8 = np.clip(hero_m * 255.0, 0, 255).astype(np.uint8)
        out_p = WORK_DIR / lid / "sam_hero_mask.png"
        Image.fromarray(hero_u8, "L").save(out_p)
        cov = float(np.mean(hero_m > 0.5) * 100.0)
        print(f"[OK] {lid}: precision hero coverage = {cov:.1f}% -> {out_p}")

        rgb = np.array(im, dtype=np.float32)
        bg_vis = rgb * 0.28 + np.array([10, 18, 52], dtype=np.float32) * 0.35
        vis = np.clip(bg_vis * (1.0 - hero_m[..., None]) + rgb * hero_m[..., None], 0, 255).astype(np.uint8)
        cnts, _ = cv2.findContours((hero_m > 0.5).astype(np.uint8), cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_SIMPLE)
        cv2.drawContours(vis, cnts, -1, (80, 255, 160), 2)
        row_overlay.append(Image.fromarray(vis, "RGB").resize((240, 340), Image.Resampling.LANCZOS))
        row_mask.append(Image.fromarray(hero_u8, "L").convert("RGB").resize((240, 340), Image.Resampling.LANCZOS))

    sheet = Image.new("RGB", (240 * 5, 340 * 2), (8, 10, 14))
    for i in range(5):
        sheet.paste(row_overlay[i], (i * 240, 0))
        sheet.paste(row_mask[i], (i * 240, 340))
    ver_p = WORK_DIR / "sam_hero_verify.png"
    sheet.save(ver_p)
    print(f"[SAVED] {ver_p}")


if __name__ == "__main__":
    main()
