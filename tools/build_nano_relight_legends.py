#!/usr/bin/env python3
"""
SHIFTWARD v0.4 — Unified Nano Banana 3 + BlacksoilShi/banana-relight-card Pipeline (L01–L06).

Every Legend (L01–L06) uses the EXACT same Vespera-standard pipeline:
  1. `--ingest L0X <raw_2x2_sheet> <hi_res_portrait>`:
       - Archives the hi-res 2:3 Nano Banana 3 portrait to `assets/art/legends/refs/L0X_<slug>_ref.png`.
       - Runs official `tools/external/banana-relight-card/scripts/process-gbuffer.mjs`
         (--hi-res-albedo, --size 512, --depth-gamma 1.22) to Edge-NCC align Q2/Q3/Q4 to Q1,
         auto-calibrate OpenGL normals, and smooth anti-tear depth.
       - Saves calibrated 2:3 portrait maps into `assets/art/legends/gbuffer_portrait_bak/L0X_*.png`
         and QC alignment overlay + metadata into `assets/art/legends/gbuffer_qc/L0X_{verify.png,meta.json}`.
  2. `--rebuild-all`:
       - Places all 6 Legends (`L01..L06`) from `gbuffer_portrait_bak/` into the 732x1039 sculpted
         card slab using Vespera's exact framing geometry (`nw, nh, oy` tuned per Legend).
       - Runs official `process-gbuffer.mjs` to emit:
           * Godot runtime maps: `assets/art/legends/gbuffer/L01..L06_{albedo,depth,normal,mask}.png` (512x727)
           * Web <relight-card>: `builds/web/relight/L01..L06/gbuffer_2x2.webp` + `gbuffer_meta.json`
       - Reuses `build_nano_hybrid_frames.py` to generate Layer-2 sculpted Nano Banana 3 frames
         + 4x code-gen typography, Layer-3 break-frame pop-outs, `media/holo_cards/`,
         `builds/web/holo_cards/`, and `media/legends_holo_cards_showcase.png`.
"""
from __future__ import annotations

import argparse
import json
import shutil
import subprocess
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(r"d:\gamstu\shiftward")
sys.path.insert(0, str(ROOT / "tools"))
import build_nano_hybrid_frames as nhf  # noqa: E402

REFS_DIR = ROOT / "assets" / "art" / "legends" / "refs"
PORTRAIT_BAK_DIR = ROOT / "assets" / "art" / "legends" / "gbuffer_portrait_bak"
QC_DIR = ROOT / "assets" / "art" / "legends" / "gbuffer_qc"
WORK_DIR = ROOT / "assets" / "art" / "legends" / "frameless_gbuffer_work"
GODOT_GBUF_DIR = ROOT / "assets" / "art" / "legends" / "gbuffer"
GODOT_FRAME_DIR = ROOT / "assets" / "art" / "legends" / "frames"
WEB_FRAME_DIR = ROOT / "builds" / "web" / "frames"
WEB_RELIGHT_DIR = ROOT / "builds" / "web" / "relight"
WEB_CARDS_DIR = ROOT / "builds" / "web" / "holo_cards"
HOLO_DIR = ROOT / "media" / "holo_cards"
MEDIA_DIR = ROOT / "media"
PROCESS_MJS = ROOT / "tools" / "external" / "banana-relight-card" / "scripts" / "process-gbuffer.mjs"

CW, CH = nhf.CW, nhf.CH  # 732 x 1039

LEGEND_SLUGS = {
    "L01": "kazura",
    "L02": "morrigan",
    "L03": "qingling",
    "L04": "lingxia",
    "L05": "rosalyn",
    "L06": "vespera",
}

# Per-Legend placement of 2:3 portrait (width, height, top_y, bg_fill) inside 732x1039 card slab.
# Tuned per Legend so every heroine's face & eyes sit cleanly below the `ELEMENT • SLOT` pill (y <= 206)
# while foreground weapons/ribbons pop out over the sculpted gold rails!
SLAB_PLACEMENT: dict[str, tuple[int, int, int, tuple[int, int, int]]] = {
    "L01": (672, 1008,  18, (10, 6, 8)),   # Drop +64px so Kazura's face & crimson dragon head clear the PYRO pill!
    "L02": (698, 1047, -46, (6, 8, 18)),   # Perfect Vespera framing
    "L03": (698, 1047, -46, (6, 12, 9)),   # Perfect Vespera framing
    "L04": (698, 1047, -30, (6, 10, 18)),  # Slight +16px drop so Lingxia's azure dragon & horns breathe even cleaner
    "L05": (672, 1008,  20, (10, 7, 10)),  # Drop +66px so Rosalyn's face & golden keyhole crest clear the KINETIC pill!
    "L06": (698, 1047, -46, (10, 8, 16)),  # Untouched Vespera benchmark
}


def ingest_legend(lid: str, raw_2x2: Path, portrait_src: Path, size: int = 512, depth_gamma: float = 1.22) -> None:
    if lid not in LEGEND_SLUGS:
        raise ValueError(f"Unknown legend id: {lid}")
    PORTRAIT_BAK_DIR.mkdir(parents=True, exist_ok=True)
    QC_DIR.mkdir(parents=True, exist_ok=True)
    REFS_DIR.mkdir(parents=True, exist_ok=True)
    (WORK_DIR / lid).mkdir(parents=True, exist_ok=True)

    # Normalize portrait to clean 2:3 PNG in refs & work dir
    im_port = Image.open(portrait_src).convert("RGB")
    ref_out = REFS_DIR / f"{lid}_{LEGEND_SLUGS[lid]}_ref.png"
    im_port.save(ref_out)
    work_port = WORK_DIR / lid / "nano_v3_portrait.png"
    im_port.save(work_port)

    work_2x2 = WORK_DIR / lid / "nano_v3_raw_2x2.png"
    Image.open(raw_2x2).convert("RGB").save(work_2x2)

    tmp_dir = QC_DIR / f"tmp_{lid}"
    if tmp_dir.exists():
        shutil.rmtree(tmp_dir)
    tmp_dir.mkdir(parents=True, exist_ok=True)

    cmd = [
        "node", str(PROCESS_MJS),
        str(work_2x2), str(tmp_dir),
        "--hi-res-albedo", str(work_port),
        "--size", str(size),
        "--dilate", "3",
        "--smooth", "5",
        "--bevel", "4",
        "--mask-boost", "0.14",
        "--detail", "0.12",
        "--depth-gamma", str(depth_gamma),
    ]
    res = subprocess.run(cmd, capture_output=True, text=True)
    if res.stdout:
        print(res.stdout.strip())
    if res.returncode != 0:
        print(res.stderr, file=sys.stderr)
        raise SystemExit(res.returncode)

    shutil.copy2(tmp_dir / "albedo.png", PORTRAIT_BAK_DIR / f"{lid}_albedo.png")
    shutil.copy2(tmp_dir / "depth_smooth.png", PORTRAIT_BAK_DIR / f"{lid}_depth.png")
    shutil.copy2(tmp_dir / "normal.png", PORTRAIT_BAK_DIR / f"{lid}_normal.png")
    shutil.copy2(tmp_dir / "mask.png", PORTRAIT_BAK_DIR / f"{lid}_mask.png")
    shutil.copy2(tmp_dir / "_verify_alignment.png", QC_DIR / f"{lid}_verify.png")
    shutil.copy2(tmp_dir / "gbuffer_meta.json", QC_DIR / f"{lid}_meta.json")
    shutil.rmtree(tmp_dir, ignore_errors=True)

    meta = json.loads((QC_DIR / f"{lid}_meta.json").read_text(encoding="utf-8"))
    nc = meta.get("normalCalibration", {})
    al = meta.get("alignment", {})
    ds = meta.get("depthStats", {})
    print(
        f"[INGEST OK] {lid}: quadrant={meta.get('quadrantSize')} "
        f"corrX={nc.get('corrX')} corrY={nc.get('corrY')} flipY={nc.get('flippedY')} "
        f"p95={ds.get('p95')} align={al}"
    )


def build_unified_frameless_art(lid: str) -> tuple[Image.Image, np.ndarray]:
    """Place a Legend's calibrated Nano Banana 3 portrait G-Buffer cleanly into the 732x1039 card slab."""
    alb_src = Image.open(PORTRAIT_BAK_DIR / f"{lid}_albedo.png").convert("RGB")
    dep_src = Image.open(PORTRAIT_BAK_DIR / f"{lid}_depth.png").convert("L")
    nrm_src = Image.open(PORTRAIT_BAK_DIR / f"{lid}_normal.png").convert("RGB")
    msk_src = Image.open(PORTRAIT_BAK_DIR / f"{lid}_mask.png").convert("L")

    nw, nh, oy, bg_fill = SLAB_PLACEMENT[lid]

    def place_in_slab(im: Image.Image, fill) -> Image.Image:
        r = im.resize((nw, nh), Image.Resampling.LANCZOS)
        canvas = Image.new(im.mode, (CW, CH), fill)
        canvas.paste(r, ((CW - nw) // 2, oy))
        return canvas

    slab_im = place_in_slab(alb_src, bg_fill)
    dep_u8 = np.array(place_in_slab(dep_src, 14), dtype=np.uint8)
    nrm_u8 = np.array(place_in_slab(nrm_src, (128, 128, 255)), dtype=np.uint8)
    msk_u8 = np.array(place_in_slab(msk_src, 0), dtype=np.uint8)
    nhf.run_process_gbuffer(lid, slab_im, dep_u8, nrm_u8, msk_u8)
    return slab_im, msk_u8.astype(np.float32) / 255.0


def rebuild_all(ids: list[str] | None = None) -> None:
    GODOT_FRAME_DIR.mkdir(parents=True, exist_ok=True)
    GODOT_GBUF_DIR.mkdir(parents=True, exist_ok=True)
    WEB_FRAME_DIR.mkdir(parents=True, exist_ok=True)
    WEB_CARDS_DIR.mkdir(parents=True, exist_ok=True)
    HOLO_DIR.mkdir(parents=True, exist_ok=True)
    WORK_DIR.mkdir(parents=True, exist_ok=True)

    master_copy = WORK_DIR / "nano_master_frame_raw.jpg"
    base_rgb, base_alpha, _ = nhf.prepare_keyed_nano_master(master_copy)
    break_zone, frame_solid = nhf.build_frame_break_zone(base_alpha)
    zone_rgb = np.dstack([
        np.clip(break_zone * 255.0, 0, 255).astype(np.uint8),
        np.clip(frame_solid * 255.0, 0, 255).astype(np.uint8),
        np.zeros((CH, CW), dtype=np.uint8),
    ])
    Image.fromarray(zone_rgb, "RGB").save(GODOT_FRAME_DIR / "frame_break_zone.png")

    target_set = set(ids) if ids else set(LEGEND_SLUGS.keys())
    showcase_cards = []

    for meta in nhf.ALL_6_META:
        lid = meta["id"]
        if lid in target_set:
            if not (PORTRAIT_BAK_DIR / f"{lid}_albedo.png").exists():
                raise FileNotFoundError(f"Missing portrait G-Buffer in {PORTRAIT_BAK_DIR} for {lid}")
            art_im, subj_mask = build_unified_frameless_art(lid)
        else:
            art_im = Image.open(WORK_DIR / lid / "hi_res_art.png").convert("RGB")
            subj_mask = np.array(
                Image.open(GODOT_GBUF_DIR / f"{lid}_mask.png").convert("L").resize((CW, CH), Image.Resampling.LANCZOS),
                dtype=np.float32,
            ) / 255.0

        elem_frame = nhf.tint_sculpted_frame_for_element(base_rgb, base_alpha, meta["element"])
        final_frame = nhf.stamp_4x_typography(elem_frame, meta)
        final_frame.save(GODOT_FRAME_DIR / f"{lid}_frame.png")
        final_frame.save(WEB_FRAME_DIR / f"{lid}_frame.png")

        popout_im = nhf.build_popout_rgba(art_im, subj_mask, break_zone, frame_solid)
        popout_im.save(WEB_FRAME_DIR / f"{lid}_popout.png")
        pop_pct = float(np.mean(np.array(popout_im)[..., 3] > 64) * 100.0)

        comp_rgb = nhf.composite_card_with_popout(art_im, final_frame, popout_im, frame_solid)
        comp_rgb.save(WEB_CARDS_DIR / f"{lid.lower()}_holo.webp", "WEBP", quality=94, method=5)
        studio = Image.new("RGB", (832, 1248), (6, 8, 14))
        studio.paste(comp_rgb, (50, 104))
        studio.save(HOLO_DIR / meta["filename"])
        showcase_cards.append(comp_rgb)
        print(f"[OK] {lid} {meta['name']}: unified Nano Banana 3 relight card built (popout={pop_pct:.2f}%)")

    # Copy official relight-card.js into builds/web/relight
    relight_js = ROOT / "tools" / "external" / "banana-relight-card" / "src" / "relight-card.js"
    if relight_js.exists():
        WEB_RELIGHT_DIR.mkdir(parents=True, exist_ok=True)
        shutil.copy2(relight_js, WEB_RELIGHT_DIR / "relight-card.js")

    # Build 3x2 Showcase Poster
    cw_p, ch_p, pad = 366, 520, 24
    pw = 3 * cw_p + 4 * pad
    ph = 2 * ch_p + 3 * pad + 62
    poster = Image.new("RGB", (pw, ph), (8, 10, 16))
    pd = ImageDraw.Draw(poster)
    f_hdr = ImageFont.truetype(nhf.FONT_BOLD, 21)
    hdr = "SHIFTWARD v0.4 — 6 HOLOGRAPHIC LEGENDS (NANO BANANA 3 + BANANA-RELIGHT-CARD)"
    tw = pd.textlength(hdr, font=f_hdr)
    pd.text(((pw - tw) * 0.5, 18), hdr, fill=(242, 218, 152), font=f_hdr)
    for idx, cim in enumerate(showcase_cards):
        c, r = idx % 3, idx // 3
        poster.paste(cim.resize((cw_p, ch_p), Image.Resampling.LANCZOS), (pad + c * (cw_p + pad), 62 + pad + r * (ch_p + pad)))
    poster.save(MEDIA_DIR / "legends_holo_cards_showcase.png")
    print(f"[SAVED] {MEDIA_DIR / 'legends_holo_cards_showcase.png'}")


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--ingest", nargs=3, metavar=("LID", "RAW_2X2", "PORTRAIT"), help="Ingest one Legend's Nano Banana 3 2x2 G-Buffer + hi-res portrait")
    ap.add_argument("--rebuild-all", action="store_true", help="Rebuild all 6 Legends through unified Vespera pipeline")
    ap.add_argument("--ids", nargs="*", help="Optional subset of Legend IDs to rebuild G-buffers for (e.g. L01 L02)")
    args = ap.parse_args()

    if args.ingest:
        lid, raw_2x2, portrait = args.ingest
        ingest_legend(lid.upper(), Path(raw_2x2), Path(portrait))
    if args.rebuild_all:
        rebuild_all([x.upper() for x in args.ids] if args.ids else None)
    if not args.ingest and not args.rebuild_all:
        ap.print_help()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
