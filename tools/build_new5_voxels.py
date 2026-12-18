#!/usr/bin/env python3
"""
SHIFTWARD v0.4 — Build 5 Iconic Color-Matched 2.5D Voxel Sprite-Stacked Legends (L01–L05)
Matches legend_L06 (20x20x24) scale, Material ID alpha encoding (255 Matte, 192 Metal,
128 Crystal/Glass, 64 Emissive), smooth 3D surface normals, tactical elemental plinth ring,
and updates assets/voxels/voxel_manifest.json + renders a 6-Legend preview sheet & Holo showcase!
"""
from __future__ import annotations

import json
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(r"d:\gamstu\shiftward")
VOXEL_DIR = ROOT / "assets" / "voxels"
MANIFEST_PATH = VOXEL_DIR / "voxel_manifest.json"
HOLO_DIR = ROOT / "media" / "holo_cards"
MEDIA_DIR = ROOT / "media"

sys.path.insert(0, str(ROOT / "tools"))
import ply2d_to_shiftward as p2s  # noqa: E402

MAT_MATTE = 255
MAT_METAL = 192
MAT_GLASS = 128
MAT_EMISSIVE = 64

SX, SY, SZ_BODY = 20, 20, 23  # +1 tactical plinth slice at z=0 -> final 20x20x24!


class VoxelCanvas:
    def __init__(self, sx: int = SX, sy: int = SY, sz: int = SZ_BODY):
        self.sx, self.sy, self.sz = sx, sy, sz
        self.alb = np.zeros((sz, sy, sx, 4), dtype=np.uint8)
        self.mat = np.zeros((sz, sy, sx), dtype=np.uint8)

    def put(self, x: int, y: int, z: int, rgb: tuple[int, int, int], mat: int = MAT_MATTE) -> None:
        if 0 <= x < self.sx and 0 <= y < self.sy and 0 <= z < self.sz:
            self.alb[z, y, x] = (rgb[0], rgb[1], rgb[2], 255)
            self.mat[z, y, x] = mat

    def ellipsoid(
        self,
        cx: float, cy: float, cz: float,
        rx: float, ry: float, rz: float,
        rgb: tuple[int, int, int],
        mat: int = MAT_MATTE,
        overwrite: bool = True,
    ) -> None:
        for z in range(max(0, int(cz - rz - 1)), min(self.sz, int(cz + rz + 2))):
            for y in range(max(0, int(cy - ry - 1)), min(self.sy, int(cy + ry + 2))):
                for x in range(max(0, int(cx - rx - 1)), min(self.sx, int(cx + rx + 2))):
                    d = ((x - cx) / max(rx, 0.1)) ** 2 + ((y - cy) / max(ry, 0.1)) ** 2 + ((z - cz) / max(rz, 0.1)) ** 2
                    if d <= 1.0:
                        if overwrite or self.alb[z, y, x, 3] == 0:
                            # Subtle vertical shading variation for rich voxel texture
                            shade = 0.92 + 0.12 * ((z - cz) / max(rz, 1.0) * 0.5 + 0.5)
                            c = tuple(int(np.clip(ch * shade, 0, 255)) for ch in rgb)
                            self.put(x, y, z, c, mat)

    def box(
        self,
        x0: int, x1: int, y0: int, y1: int, z0: int, z1: int,
        rgb: tuple[int, int, int],
        mat: int = MAT_MATTE,
        overwrite: bool = True,
    ) -> None:
        for z in range(max(0, z0), min(self.sz, z1 + 1)):
            for y in range(max(0, y0), min(self.sy, y1 + 1)):
                for x in range(max(0, x0), min(self.sx, x1 + 1)):
                    if overwrite or self.alb[z, y, x, 3] == 0:
                        self.put(x, y, z, rgb, mat)

    def segment(
        self,
        p0: tuple[float, float, float],
        p1: tuple[float, float, float],
        rad: float,
        rgb: tuple[int, int, int],
        mat: int = MAT_MATTE,
        steps: int = 24,
    ) -> None:
        for i in range(steps + 1):
            t = i / max(1, steps)
            x = p0[0] + (p1[0] - p0[0]) * t
            y = p0[1] + (p1[1] - p0[1]) * t
            z = p0[2] + (p1[2] - p0[2]) * t
            self.ellipsoid(x, y, z, rad, rad, rad, rgb, mat)

    def chibi_base(
        self,
        skin: tuple[int, int, int],
        hair: tuple[int, int, int],
        hair_hi: tuple[int, int, int],
        eye: tuple[int, int, int],
        outfit_main: tuple[int, int, int],
        outfit_trim: tuple[int, int, int],
        boots: tuple[int, int, int],
        cx: float = 9.5,
        cy: float = 10.5,
    ) -> None:
        # Boots & legs (z=0..4)
        self.ellipsoid(cx - 2.0, cy, 1.8, 1.3, 1.5, 2.2, boots, MAT_MATTE)
        self.ellipsoid(cx + 2.0, cy, 1.8, 1.3, 1.5, 2.2, boots, MAT_MATTE)
        # Skirt / lower robe / armor waist (z=3..8)
        self.ellipsoid(cx, cy, 5.5, 3.8, 3.2, 3.2, outfit_main, MAT_MATTE)
        # Torso & bust (z=7..12)
        self.ellipsoid(cx, cy, 9.6, 3.1, 2.6, 3.0, outfit_main, MAT_MATTE)
        self.ellipsoid(cx, cy + 1.4, 9.6, 2.2, 1.4, 1.8, outfit_trim, MAT_MATTE)
        # Shoulders & arms
        self.ellipsoid(cx - 3.6, cy + 0.3, 9.8, 1.3, 1.3, 2.1, outfit_trim, MAT_MATTE)
        self.ellipsoid(cx + 3.6, cy + 0.3, 9.8, 1.3, 1.3, 2.1, outfit_trim, MAT_MATTE)
        # Heroic 2-head chibi head (z=12..19)
        self.ellipsoid(cx, cy + 0.4, 15.5, 3.5, 3.2, 3.5, skin, MAT_MATTE)
        # Hair cap (top, sides, back)
        self.ellipsoid(cx, cy - 0.5, 16.7, 3.9, 3.5, 3.2, hair, MAT_MATTE)
        # Bangs + crown highlight
        self.box(int(cx - 3), int(cx + 3), int(cy + 2), int(cy + 3), 17, 19, hair)
        self.box(int(cx - 2), int(cx + 2), int(cy - 1), int(cy + 2), 19, 19, hair_hi)
        # Crisp glowing anime eyes on front face (+Y)
        ey = int(round(cy + 3.1))
        self.put(int(cx - 1.5), ey, 15, eye, MAT_EMISSIVE)
        self.put(int(cx - 1.5), ey, 14, eye, MAT_EMISSIVE)
        self.put(int(cx + 1.5), ey, 15, eye, MAT_EMISSIVE)
        self.put(int(cx + 1.5), ey, 14, eye, MAT_EMISSIVE)


def build_L01_kazura() -> tuple[np.ndarray, np.ndarray]:
    """L01 KAZURA — Crimson Wyrmblade (PYRO | PATH): Charcoal-crimson warrior + coiled crimson dragon & katana."""
    v = VoxelCanvas()
    # Coiled obsidian-slate wyrm curving around back & flanks
    wyrm_pts = [
        (3.5, 6.0, 2.0), (2.5, 8.0, 6.0), (4.0, 5.0, 11.0),
        (9.5, 4.2, 14.5), (15.5, 6.0, 13.0), (16.5, 9.5, 8.0), (15.5, 7.0, 3.5),
    ]
    for i in range(len(wyrm_pts) - 1):
        v.segment(wyrm_pts[i], wyrm_pts[i + 1], 1.7, (68, 72, 78), MAT_MATTE)
        # Crimson dorsal mane running along the dragon's outer spine
        p0 = (wyrm_pts[i][0], wyrm_pts[i][1] - 0.8, wyrm_pts[i][2] + 1.1)
        p1 = (wyrm_pts[i + 1][0], wyrm_pts[i + 1][1] - 0.8, wyrm_pts[i + 1][2] + 1.1)
        v.segment(p0, p1, 1.05, (206, 36, 42), MAT_EMISSIVE)
    # Dragon head hovering top-left behind her shoulder with glowing gold eye
    v.ellipsoid(4.2, 7.2, 16.5, 2.5, 2.2, 2.1, (62, 66, 74), MAT_MATTE)
    v.put(3, 9, 17, (255, 198, 60), MAT_EMISSIVE)
    v.segment((3.2, 6.8, 18.2), (1.8, 6.2, 21.2), 0.75, (218, 42, 36), MAT_EMISSIVE)
    v.segment((5.5, 6.5, 18.2), (5.0, 5.5, 21.2), 0.75, (218, 42, 36), MAT_EMISSIVE)

    # Kazura chibi body
    v.chibi_base(
        skin=(246, 224, 210),
        hair=(36, 34, 42),
        hair_hi=(72, 68, 82),
        eye=(255, 180, 42),
        outfit_main=(194, 38, 44),
        outfit_trim=(238, 232, 224),  # White fur trim
        boots=(46, 44, 54),
        cx=10.0, cy=11.0,
    )
    # Gold shoulder pauldrons & knee armor
    v.ellipsoid(6.5, 11.2, 10.6, 1.4, 1.4, 1.3, (222, 182, 86), MAT_METAL)
    v.ellipsoid(13.5, 11.2, 10.6, 1.4, 1.4, 1.3, (222, 182, 86), MAT_METAL)
    # High sweeping obsidian ponytail + twin scarlet oni horns
    v.segment((10.0, 9.0, 19.2), (13.8, 6.5, 21.0), 1.35, (38, 36, 46), MAT_MATTE)
    v.segment((8.0, 12.0, 18.8), (7.0, 13.0, 21.3), 0.7, (235, 58, 44), MAT_EMISSIVE)
    v.segment((11.8, 12.0, 18.8), (12.8, 13.0, 21.3), 0.7, (235, 58, 44), MAT_EMISSIVE)
    # Gleaming glowing steel-ember katana sweeping forward-right
    v.segment((13.2, 12.0, 9.8), (17.2, 15.8, 15.5), 0.75, (242, 244, 250), MAT_METAL)
    v.segment((14.4, 13.2, 11.5), (17.5, 16.2, 16.0), 0.55, (255, 108, 42), MAT_EMISSIVE)
    return v.alb, v.mat


def build_L02_morrigan() -> tuple[np.ndarray, np.ndarray]:
    """L02 MORRIGAN — Abyssal Sovereign (VOLT | HIGH): Twin-dragon dark throne + cobalt mantle + horned crown + scepter."""
    v = VoxelCanvas()
    # Floating crystal obsidian spear-throne beneath her feet (z=0..6)
    v.segment((9.5, 10.0, 0.5), (9.5, 10.0, 6.5), 1.6, (56, 78, 224), MAT_GLASS)
    v.ellipsoid(9.5, 10.0, 5.8, 4.8, 2.8, 1.7, (44, 40, 58), MAT_METAL)
    # Twin dragon heads flanking throne
    v.ellipsoid(4.8, 11.0, 6.2, 1.7, 1.8, 1.5, (52, 46, 72), MAT_MATTE)
    v.ellipsoid(14.2, 11.0, 6.2, 1.7, 1.8, 1.5, (52, 46, 72), MAT_MATTE)
    v.put(4, 12, 6, (186, 98, 255), MAT_EMISSIVE)
    v.put(15, 12, 6, (186, 98, 255), MAT_EMISSIVE)

    # Billowing electric-cobalt & violet-white royal cape spreading wide
    v.ellipsoid(9.5, 7.6, 9.2, 6.8, 2.4, 4.0, (42, 52, 214), MAT_MATTE)
    v.ellipsoid(9.5, 6.2, 11.8, 6.2, 1.8, 2.5, (226, 222, 240), MAT_MATTE)
    # Spectral amethyst-obsidian dragon jaw looming over her back (z=14..22)
    v.segment((4.5, 5.2, 14.0), (9.5, 4.5, 20.5), 2.1, (76, 56, 118), MAT_MATTE)
    v.segment((9.5, 4.5, 20.5), (15.5, 5.5, 19.2), 2.1, (76, 56, 118), MAT_MATTE)
    v.ellipsoid(14.0, 6.2, 17.5, 2.2, 1.6, 1.9, (188, 92, 255), MAT_EMISSIVE)

    # Morrigan chibi body (elevated slightly on her throne)
    v.chibi_base(
        skin=(250, 232, 230),
        hair=(58, 52, 66),
        hair_hi=(112, 102, 128),
        eye=(82, 236, 255),
        outfit_main=(236, 232, 244),
        outfit_trim=(122, 68, 212),
        boots=(44, 40, 56),
        cx=9.5, cy=10.6,
    )
    # Iconic large curved dark-ram horns arching left & right from head
    v.segment((7.2, 10.6, 17.8), (4.6, 10.6, 19.0), 1.15, (58, 50, 66), MAT_MATTE)
    v.segment((4.6, 10.6, 19.0), (4.0, 11.4, 16.2), 0.9, (58, 50, 66), MAT_MATTE)
    v.segment((11.8, 10.6, 17.8), (14.4, 10.6, 19.0), 1.15, (58, 50, 66), MAT_MATTE)
    v.segment((14.4, 10.6, 19.0), (15.0, 11.4, 16.2), 0.9, (58, 50, 66), MAT_MATTE)
    # Ornate golden royal scepter held high-left with glowing cyan-violet crown gem
    v.segment((5.2, 12.0, 9.0), (3.0, 13.0, 18.8), 0.65, (226, 194, 106), MAT_METAL)
    v.ellipsoid(2.8, 13.2, 19.5, 1.6, 1.5, 1.7, (112, 238, 255), MAT_EMISSIVE)
    return v.alb, v.mat


def build_L03_qingling() -> tuple[np.ndarray, np.ndarray]:
    """L03 QINGLING — Jadefang Gunner (CORRODE | HIGH): Rose-haired dragon gunner with cyan horns, emerald coat, dual cannons & pink-jade arcs."""
    v = VoxelCanvas()
    # Swirling rose-magenta & jade energy ribbon arcs behind her
    arc_pts = [(3.0, 7.5, 4.0), (2.2, 8.5, 11.0), (5.5, 6.2, 18.0), (12.5, 5.8, 20.5), (17.2, 8.0, 15.0)]
    for i in range(len(arc_pts) - 1):
        v.segment(arc_pts[i], arc_pts[i + 1], 1.15, (238, 112, 164), MAT_EMISSIVE)
    v.segment((13.0, 7.5, 4.5), (17.0, 8.0, 9.5), 1.3, (46, 128, 108), MAT_MATTE)  # Flowing jade tailcoat

    # Qingling chibi body
    v.chibi_base(
        skin=(252, 230, 222),
        hair=(242, 198, 206),
        hair_hi=(255, 226, 232),
        eye=(236, 78, 118),
        outfit_main=(206, 46, 76),   # Crimson corset
        outfit_trim=(38, 116, 98),   # Deep jade shorts/stockings
        boots=(34, 86, 74),
        cx=9.5, cy=10.5,
    )
    # Flowing peach hair waves on sides
    v.ellipsoid(6.2, 9.5, 13.5, 1.5, 1.7, 2.8, (238, 190, 200), MAT_MATTE)
    v.ellipsoid(12.8, 9.5, 13.5, 1.5, 1.7, 2.8, (238, 190, 200), MAT_MATTE)
    # Iconic bright cerulean-jade branching dragon horns
    v.segment((7.4, 11.4, 18.6), (6.4, 12.2, 21.8), 0.78, (54, 178, 214), MAT_EMISSIVE)
    v.segment((11.6, 11.4, 18.6), (12.6, 12.2, 21.8), 0.78, (54, 178, 214), MAT_EMISSIVE)
    # Dual heavy brass-and-emerald rail-pistols held wide left & right!
    v.box(2, 6, 11, 15, 9, 12, (82, 126, 86), MAT_METAL)
    v.box(2, 4, 14, 16, 10, 11, (124, 242, 138), MAT_EMISSIVE)
    v.box(13, 17, 11, 15, 12, 15, (186, 152, 92), MAT_METAL)
    v.box(15, 17, 14, 16, 13, 14, (124, 242, 138), MAT_EMISSIVE)
    return v.alb, v.mat


def build_L04_lingxia() -> tuple[np.ndarray, np.ndarray]:
    """L04 LINGXIA — Azure Wyrmsage (CRYO | HIGH): White-robed sage with midnight hair, azure crystal dragon halo, 3 floating ice swords & gold lantern."""
    v = VoxelCanvas()
    # Coiling luminescent Azure Crystal Dragon arching over her back & head!
    dragon_pts = [
        (4.0, 6.2, 2.5), (3.0, 7.0, 8.5), (4.2, 6.2, 16.0),
        (9.5, 5.2, 20.6), (15.0, 6.2, 19.0), (16.2, 7.5, 13.0),
    ]
    for i in range(len(dragon_pts) - 1):
        v.segment(dragon_pts[i], dragon_pts[i + 1], 1.75, (64, 204, 232), MAT_GLASS)
        v.segment(
            (dragon_pts[i][0], dragon_pts[i][1] - 0.7, dragon_pts[i][2] + 0.9),
            (dragon_pts[i + 1][0], dragon_pts[i + 1][1] - 0.7, dragon_pts[i + 1][2] + 0.9),
            0.85, (128, 236, 255), MAT_EMISSIVE,
        )
    # Dragon head top-left
    v.ellipsoid(4.2, 7.8, 17.5, 2.3, 2.2, 1.9, (52, 178, 214), MAT_GLASS)
    v.put(3, 10, 18, (220, 252, 255), MAT_EMISSIVE)

    # Lingxia chibi body
    v.chibi_base(
        skin=(252, 230, 222),
        hair=(32, 46, 78),
        hair_hi=(76, 114, 172),
        eye=(134, 204, 255),
        outfit_main=(236, 240, 246),  # White scholar coat
        outfit_trim=(38, 48, 72),     # Dark ink-blue inner sleeves/boots
        boots=(44, 52, 70),
        cx=9.5, cy=10.8,
    )
    # Flowing midnight-blue silk hair sweeping right
    v.segment((11.5, 9.5, 16.5), (15.2, 8.2, 14.5), 1.4, (32, 46, 78), MAT_MATTE)
    # Small blue dragon horns
    v.segment((7.8, 11.4, 18.8), (7.2, 12.0, 21.2), 0.65, (64, 148, 242), MAT_EMISSIVE)
    v.segment((11.2, 11.4, 18.8), (11.8, 12.0, 21.2), 0.65, (64, 148, 242), MAT_EMISSIVE)
    # Warm glowing golden lantern hanging on her right side!
    v.ellipsoid(14.8, 12.4, 8.0, 1.5, 1.5, 1.9, (255, 216, 74), MAT_EMISSIVE)
    v.box(14, 15, 12, 13, 9, 10, (194, 156, 68), MAT_METAL)
    # Floating crystal-jade swords hovering upright on her right flank
    v.segment((17.0, 11.0, 3.0), (17.0, 11.0, 12.5), 0.65, (148, 228, 255), MAT_GLASS)
    v.segment((15.4, 10.2, 1.5), (15.4, 10.2, 6.2), 0.60, (148, 228, 255), MAT_GLASS)
    return v.alb, v.mat


def build_L05_rosalyn() -> tuple[np.ndarray, np.ndarray]:
    """L05 ROSALYN — Mirror Keymaster (KINETIC | PATH): Crimson-haired keymaster framed by a crystal mirror portal & giant silver keys."""
    v = VoxelCanvas()
    # Rectangular gothic silver-framed mirror monolith standing behind her (z=2..19)
    v.box(4, 15, 5, 6, 2, 19, (124, 132, 144), MAT_METAL)
    v.box(5, 14, 6, 7, 3, 18, (186, 208, 228), MAT_GLASS)
    # Mirror prism sparkle diagonal
    v.segment((6.0, 7.2, 5.0), (13.0, 7.2, 16.5), 0.7, (255, 164, 196), MAT_EMISSIVE)
    # Giant ornate metallic silver skeleton keys flanking left & right (break-frame silhouettes!)
    v.segment((2.2, 10.2, 2.0), (2.2, 10.2, 15.5), 0.85, (182, 186, 194), MAT_METAL)
    v.ellipsoid(2.2, 10.2, 4.0, 1.6, 1.3, 1.8, (196, 200, 208), MAT_METAL)
    v.segment((17.2, 10.2, 2.0), (17.2, 10.2, 15.5), 0.85, (182, 186, 194), MAT_METAL)
    v.ellipsoid(17.2, 10.2, 4.0, 1.6, 1.3, 1.8, (196, 200, 208), MAT_METAL)

    # Rosalyn chibi body
    v.chibi_base(
        skin=(252, 232, 232),
        hair=(206, 36, 68),
        hair_hi=(252, 92, 120),
        eye=(255, 118, 164),
        outfit_main=(34, 34, 42),    # Dark gothic coat
        outfit_trim=(232, 234, 240), # Crisp white pleated dress
        boots=(42, 38, 48),
        cx=9.6, cy=11.4,
    )
    # Blazing crimson windswept hair plume streaming up-right
    v.segment((10.8, 10.2, 17.5), (15.5, 9.0, 20.8), 1.8, (206, 36, 68), MAT_MATTE)
    # Golden keyhole crown hovering directly above her forehead!
    v.segment((9.6, 11.4, 19.0), (9.6, 11.4, 22.2), 0.85, (244, 198, 72), MAT_METAL)
    v.put(9, 12, 21, (255, 224, 110), MAT_EMISSIVE)
    v.put(10, 12, 21, (255, 224, 110), MAT_EMISSIVE)
    # Glowing rose-gold arcane key burst in her outstretched left hand
    v.ellipsoid(5.5, 13.5, 11.5, 1.3, 1.3, 1.3, (255, 174, 208), MAT_EMISSIVE)
    return v.alb, v.mat


SPECS = [
    ("legend_L01", "PYRO",    "L01 KAZURA",   build_L01_kazura),
    ("legend_L02", "VOLT",    "L02 MORRIGAN", build_L02_morrigan),
    ("legend_L03", "CORRODE", "L03 QINGLING", build_L03_qingling),
    ("legend_L04", "CRYO",    "L04 LINGXIA",  build_L04_lingxia),
    ("legend_L05", "KINETIC", "L05 ROSALYN",  build_L05_rosalyn),
]


def load_vol_from_strip(model_key: str, manifest: dict) -> tuple[np.ndarray, np.ndarray]:
    meta = manifest[model_key]
    sx, sy, sz = int(meta["sx"]), int(meta["sy"]), int(meta["sz"])
    alb_s = np.array(Image.open(VOXEL_DIR / f"{model_key}_albedo.png").convert("RGBA"))
    nrm_s = np.array(Image.open(VOXEL_DIR / f"{model_key}_normal.png").convert("RGBA"))
    alb_v = np.zeros((sz, sy, sx, 4), dtype=np.uint8)
    nrm_v = np.zeros((sz, sy, sx, 4), dtype=np.uint8)
    for z in range(sz):
        alb_v[z] = alb_s[:, z * sx:(z + 1) * sx]
        nrm_v[z] = nrm_s[:, z * sx:(z + 1) * sx]
    return alb_v, nrm_v


def build_holo_showcase() -> None:
    """Build crisp 3x2 Collector Showcase Poster for all 6 active SHIFTWARD Legends (L01–L06)."""
    cards = [
        ("L01_kazura_holo_card.png",   "L01 KAZURA · PYRO [PATH]"),
        ("L02_morrigan_holo_card.png", "L02 MORRIGAN · VOLT [HIGH]"),
        ("L03_qingling_holo_card.png", "L03 QINGLING · CORRODE [HIGH]"),
        ("L04_lingxia_holo_card.png",  "L04 LINGXIA · CRYO [HIGH]"),
        ("L05_rosalyn_holo_card.png",  "L05 ROSALYN · KINETIC [PATH]"),
        ("L06_vespera_holo_card.png",  "L06 VESPERA · AETHER [HIGH]"),
    ]
    cw, ch = 416, 624
    pad = 24
    cols, rows = 3, 2
    W = cols * cw + (cols + 1) * pad
    H = rows * ch + (rows + 1) * pad + 64
    canvas = Image.new("RGB", (W, H), (8, 10, 16))
    draw = ImageDraw.Draw(canvas)
    try:
        font = ImageFont.truetype(r"C:\Windows\Fonts\palab.ttf", 22)
    except Exception:
        font = ImageFont.load_default()
    title = "SHIFTWARD v0.4 — 6 HOLOGRAPHIC LEGENDS (BANANA-RELIGHT-CARD 4-PLANE G-BUFFER)"
    tw = draw.textlength(title, font=font)
    draw.text(((W - tw) * 0.5, 18), title, fill=(240, 216, 150), font=font)

    for idx, (fname, _) in enumerate(cards):
        im = Image.open(HOLO_DIR / fname).convert("RGB").resize((cw, ch), Image.Resampling.LANCZOS)
        c = idx % cols
        r = idx // cols
        x = pad + c * (cw + pad)
        y = 64 + pad + r * (ch + pad)
        canvas.paste(im, (x, y))
    out = MEDIA_DIR / "legends_holo_cards_showcase.png"
    canvas.save(out)
    print(f"[OK] Saved 6-Legend Holo Showcase: {out}")


def main() -> None:
    manifest = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
    for key, tag, label, fn in SPECS:
        alb_body, mat_body = fn()
        alb_vol, mat_vol = p2s.add_tactical_base_ring(alb_body, mat_body, tag)
        nrm_vol = p2s.compute_smooth_normals_from_vol(alb_vol, mat_vol)
        sz, sy, sx = alb_vol.shape[:3]
        vox_cnt = int((alb_vol[..., 3] > 127).sum())
        Image.fromarray(p2s.pack_strip(alb_vol), "RGBA").save(VOXEL_DIR / f"{key}_albedo.png")
        Image.fromarray(p2s.pack_strip(nrm_vol), "RGBA").save(VOXEL_DIR / f"{key}_normal.png")
        manifest[key] = {
            "name": key,
            "sx": sx,
            "sy": sy,
            "sz": sz,
            "voxels": vox_cnt,
            "albedo": f"res://assets/voxels/{key}_albedo.png",
            "normal": f"res://assets/voxels/{key}_normal.png",
        }
        print(f"[OK] {key} ({label}): {sx}x{sy}x{sz}, {vox_cnt} voxels")

    MANIFEST_PATH.write_text(json.dumps(manifest, indent=2), encoding="utf-8")

    # Render 6-Legend 2.5D Voxel Preview (Normal + 2.15x X-Ray)
    all_keys = ["legend_L01", "legend_L02", "legend_L03", "legend_L04", "legend_L05", "legend_L06"]
    cell_w, cell_h = 220, 310
    sheet = Image.new("RGB", (cell_w * 6, cell_h * 2 + 44), (16, 20, 30))
    draw = ImageDraw.Draw(sheet)
    for i, key in enumerate(all_keys):
        alb_v, nrm_v = load_vol_from_strip(key, manifest)
        r_norm = p2s.render_shiftward_lit(alb_v, nrm_v, yaw_deg=28.0, z_stretch=1.0, scale=4)
        r_xray = p2s.render_shiftward_lit(alb_v, nrm_v, yaw_deg=-24.0, z_stretch=2.15, scale=3)
        x0 = i * cell_w
        sheet.paste(r_norm, (x0 + (cell_w - r_norm.width) // 2, 44 + (cell_h - r_norm.height) // 2), r_norm)
        sheet.paste(r_xray, (x0 + (cell_w - r_xray.width) // 2, 44 + cell_h + (cell_h - r_xray.height) // 2), r_xray)
        draw.text((x0 + 18, 14), key.upper(), fill=(242, 224, 168))
    prev_out = MEDIA_DIR / "new6_voxels_preview.png"
    sheet.save(prev_out)
    print(f"[OK] Saved 6-Legend Voxel Preview: {prev_out}")

    build_holo_showcase()


if __name__ == "__main__":
    main()
