#!/usr/bin/env python3
"""Run Depth-Anything-V2-Small on SHIFTWARD L01..L05 frameless hero art to get true neural 3D depth."""
from pathlib import Path
import numpy as np
import torch
from PIL import Image
from transformers import AutoImageProcessor, AutoModelForDepthEstimation

ROOT = Path(r"d:\gamstu\shiftward")
WORK_DIR = ROOT / "assets" / "art" / "legends" / "frameless_gbuffer_work"
MODEL_ID = "depth-anything/Depth-Anything-V2-Small-hf"


def main() -> None:
    print(f"[LOAD] {MODEL_ID} ...")
    processor = AutoImageProcessor.from_pretrained(MODEL_ID)
    model = AutoModelForDepthEstimation.from_pretrained(MODEL_ID)
    model.eval()

    previews = []
    for lid in ("L01", "L02", "L03", "L04", "L05"):
        img_path = WORK_DIR / lid / "hi_res_art.png"
        im = Image.open(img_path).convert("RGB")
        inputs = processor(images=im, return_tensors="pt")
        with torch.no_grad():
            outputs = model(**inputs)
            pred = outputs.predicted_depth
        pred_up = torch.nn.functional.interpolate(
            pred.unsqueeze(1),
            size=(im.height, im.width),
            mode="bicubic",
            align_corners=False,
        ).squeeze().cpu().numpy()
        p_lo, p_hi = float(np.percentile(pred_up, 2)), float(np.percentile(pred_up, 99.5))
        d_norm = np.clip((pred_up - p_lo) / max(1e-5, p_hi - p_lo), 0.0, 1.0)
        d_u8 = (d_norm * 255.0).astype(np.uint8)
        out_p = WORK_DIR / lid / "neural_depth_raw.png"
        Image.fromarray(d_u8, "L").save(out_p)
        print(f"[OK] {lid}: saved {out_p} (range {p_lo:.2f}..{p_hi:.2f})")
        previews.append(Image.fromarray(d_u8, "L").convert("RGB").resize((240, 340), Image.Resampling.LANCZOS))

    strip = Image.new("RGB", (240 * 5, 340), (10, 10, 14))
    for i, p in enumerate(previews):
        strip.paste(p, (i * 240, 0))
    strip_p = WORK_DIR / "neural_depth_preview.png"
    strip.save(strip_p)
    print(f"[SAVED] {strip_p}")


if __name__ == "__main__":
    main()
