#!/usr/bin/env python3
"""
SHIFTWARD v0.4 — Wrapper around BlacksoilShi/banana-relight-card/scripts/process-gbuffer.mjs
Slices, Edge-NCC aligns, anti-tear smooths, normal-calibrates (with --hi-res-albedo),
and exports clean 4-map G-Buffers into assets/art/legends/gbuffer/<id>_{albedo,depth,normal,mask}.png
plus QC sheets into assets/art/legends/gbuffer_qc/<id>_{verify.png,meta.json}.
"""
import argparse
import json
import os
import shutil
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
NODE_SCRIPT = os.path.join(ROOT, "tools", "external", "banana-relight-card", "scripts", "process-gbuffer.mjs")
OUT_GBUFFER = os.path.join(ROOT, "assets", "art", "legends", "gbuffer")
OUT_QC = os.path.join(ROOT, "assets", "art", "legends", "gbuffer_qc")


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("raw_2x2", help="Path to Nano Banana 3 raw 2x2 G-Buffer sheet")
    ap.add_argument("ref_albedo", help="Path to hi-res original 2:3 Legend ref PNG/JPG")
    ap.add_argument("legend_id", help="Legend ID e.g. L06")
    ap.add_argument("--size", type=int, default=480, help="Target quadrant width (default 480 -> 480x720)")
    ap.add_argument("--depth-gamma", type=float, default=1.22)
    args = ap.parse_args()

    os.makedirs(OUT_GBUFFER, exist_ok=True)
    os.makedirs(OUT_QC, exist_ok=True)
    tmp_dir = os.path.join(OUT_QC, f"tmp_{args.legend_id}")
    os.makedirs(tmp_dir, exist_ok=True)

    cmd = [
        "node", NODE_SCRIPT,
        args.raw_2x2, tmp_dir,
        "--hi-res-albedo", args.ref_albedo,
        "--size", str(args.size),
        "--depth-gamma", str(args.depth_gamma),
    ]
    print(f"[GBUFFER] Running process-gbuffer.mjs for {args.legend_id}...")
    res = subprocess.run(cmd, capture_output=True, text=True)
    if res.stdout:
        print(res.stdout.strip())
    if res.returncode != 0:
        print(res.stderr, file=sys.stderr)
        return res.returncode

    mapping = {
        "albedo.png": os.path.join(OUT_GBUFFER, f"{args.legend_id}_albedo.png"),
        "depth_smooth.png": os.path.join(OUT_GBUFFER, f"{args.legend_id}_depth.png"),
        "normal.png": os.path.join(OUT_GBUFFER, f"{args.legend_id}_normal.png"),
        "mask.png": os.path.join(OUT_GBUFFER, f"{args.legend_id}_mask.png"),
        "_verify_alignment.png": os.path.join(OUT_QC, f"{args.legend_id}_verify.png"),
        "gbuffer_meta.json": os.path.join(OUT_QC, f"{args.legend_id}_meta.json"),
    }
    for src_name, dst_path in mapping.items():
        shutil.copy2(os.path.join(tmp_dir, src_name), dst_path)
    shutil.rmtree(tmp_dir, ignore_errors=True)

    with open(mapping["gbuffer_meta.json"], "r", encoding="utf-8") as f:
        meta = json.load(f)
    nc = meta.get("normalCalibration", {})
    al = meta.get("alignment", {})
    print(f"[DONE] {args.legend_id} G-Buffer exported -> {OUT_GBUFFER}")
    print(f"       quadrant={meta.get('quadrantSize')} corrX={nc.get('corrX')} corrY={nc.get('corrY')} flipY={nc.get('flippedY')} align={al}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
