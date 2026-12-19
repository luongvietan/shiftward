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

SX, SY, SZ_BODY = 28, 28, 31  # +1 tactical plinth slice at z=0 -> final 28x28x32 (+145% voxel volume!)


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
                            shade = 0.90 + 0.14 * ((z - cz) / max(rz, 1.0) * 0.5 + 0.5)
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
        steps: int = 32,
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
        cx: float = 13.5,
        cy: float = 14.5,
        z_off: float = 0.0,
    ) -> None:
        # Boots & articulated legs (z=0..6)
        self.ellipsoid(cx - 2.6, cy, 2.3 + z_off, 1.65, 1.85, 2.7, boots, MAT_MATTE)
        self.ellipsoid(cx + 2.6, cy, 2.3 + z_off, 1.65, 1.85, 2.7, boots, MAT_MATTE)
        # Knee cuffs / trim
        self.ellipsoid(cx - 2.6, cy + 0.6, 4.4 + z_off, 1.4, 1.4, 0.9, outfit_trim, MAT_MATTE)
        self.ellipsoid(cx + 2.6, cy + 0.6, 4.4 + z_off, 1.4, 1.4, 0.9, outfit_trim, MAT_MATTE)
        # Layered skirt / lower battle coat (z=4..11)
        self.ellipsoid(cx, cy, 7.2 + z_off, 5.1, 4.3, 4.1, outfit_main, MAT_MATTE)
        self.ellipsoid(cx, cy + 1.4, 6.2 + z_off, 3.6, 2.2, 2.4, outfit_trim, MAT_MATTE)
        # Belt / sash accent separating waist & torso
        self.ellipsoid(cx, cy + 0.2, 10.6 + z_off, 4.2, 3.4, 1.1, outfit_trim, MAT_METAL)
        # Torso & chest emblem (z=10..16)
        self.ellipsoid(cx, cy, 13.0 + z_off, 4.1, 3.4, 3.8, outfit_main, MAT_MATTE)
        self.ellipsoid(cx, cy + 1.9, 13.2 + z_off, 2.8, 1.8, 2.3, outfit_trim, MAT_MATTE)
        # Shoulders & expressive arms
        self.ellipsoid(cx - 4.7, cy + 0.5, 13.2 + z_off, 1.7, 1.7, 2.7, outfit_trim, MAT_MATTE)
        self.ellipsoid(cx + 4.7, cy + 0.5, 13.2 + z_off, 1.7, 1.7, 2.7, outfit_trim, MAT_MATTE)
        # Heroic 2-head chibi head (z=16..26)
        self.ellipsoid(cx, cy + 0.6, 20.6 + z_off, 4.6, 4.2, 4.5, skin, MAT_MATTE)
        # Lush sculpted hair dome & side locks
        self.ellipsoid(cx, cy - 0.7, 22.1 + z_off, 5.2, 4.6, 4.1, hair, MAT_MATTE)
        self.ellipsoid(cx - 4.3, cy + 0.2, 19.6 + z_off, 1.6, 1.8, 3.4, hair, MAT_MATTE)
        self.ellipsoid(cx + 4.3, cy + 0.2, 19.6 + z_off, 1.6, 1.8, 3.4, hair, MAT_MATTE)
        # Layered bangs + bright anime crown highlight
        self.box(int(cx - 4), int(cx + 4), int(cy + 2), int(cy + 4), int(23 + z_off), int(25 + z_off), hair)
        self.box(int(cx - 3), int(cx + 3), int(cy - 1), int(cy + 3), int(25 + z_off), int(26 + z_off), hair_hi)
        # Crisp luminous 2x2 anime eyes + white specular catchlight on front face (+Y)
        ey = int(round(cy + 4.4))
        ez = int(round(19.6 + z_off))
        for side_dx in (-2, 1):
            self.put(int(cx + side_dx), ey, ez, eye, MAT_EMISSIVE)
            self.put(int(cx + side_dx + 1), ey, ez, eye, MAT_EMISSIVE)
            self.put(int(cx + side_dx), ey, ez + 1, eye, MAT_EMISSIVE)
            self.put(int(cx + side_dx + 1), ey, ez + 1, (255, 250, 245), MAT_EMISSIVE)


def build_L01_kazura() -> tuple[np.ndarray, np.ndarray]:
    """L01 KAZURA — Crimson Wyrmblade (PYRO | PATH): 28x28x32 warrior + coiled obsidian-crimson dragon & blazing katana."""
    v = VoxelCanvas()
    # Grand coiled obsidian-slate wyrm wrapping around her back & soaring above left shoulder
    wyrm_pts = [
        (4.8, 8.2, 2.5), (3.4, 11.0, 8.0), (5.2, 6.8, 15.0),
        (13.5, 5.6, 20.0), (21.5, 8.0, 17.8), (23.2, 13.0, 10.5), (21.5, 9.6, 4.5),
    ]
    for i in range(len(wyrm_pts) - 1):
        v.segment(wyrm_pts[i], wyrm_pts[i + 1], 2.25, (64, 68, 76), MAT_MATTE)
        p0 = (wyrm_pts[i][0], wyrm_pts[i][1] - 1.1, wyrm_pts[i][2] + 1.5)
        p1 = (wyrm_pts[i + 1][0], wyrm_pts[i + 1][1] - 1.1, wyrm_pts[i + 1][2] + 1.5)
        v.segment(p0, p1, 1.35, (218, 38, 44), MAT_EMISSIVE)
    # Fierce dragon head hovering top-left behind her shoulder with glowing gold eye & crimson antlers
    v.ellipsoid(5.6, 10.2, 22.8, 3.4, 3.0, 2.7, (58, 62, 72), MAT_MATTE)
    v.box(4, 5, 12, 13, 23, 24, (255, 204, 62), MAT_EMISSIVE)
    v.segment((4.2, 9.4, 25.2), (2.2, 8.6, 29.5), 1.0, (230, 44, 36), MAT_EMISSIVE)
    v.segment((7.4, 9.0, 25.2), (6.6, 7.6, 29.5), 1.0, (230, 44, 36), MAT_EMISSIVE)

    v.chibi_base(
        skin=(248, 226, 212),
        hair=(36, 34, 44),
        hair_hi=(82, 76, 96),
        eye=(255, 184, 44),
        outfit_main=(198, 36, 44),
        outfit_trim=(242, 236, 228),
        boots=(46, 44, 56),
        cx=14.0, cy=15.0,
    )
    # Brushed gold shoulder pauldrons & chest clasp
    v.ellipsoid(9.0, 15.4, 14.4, 1.9, 1.9, 1.7, (232, 190, 88), MAT_METAL)
    v.ellipsoid(19.0, 15.4, 14.4, 1.9, 1.9, 1.7, (232, 190, 88), MAT_METAL)
    # High sweeping obsidian ponytail + twin scarlet oni horns
    v.segment((14.0, 12.2, 25.8), (19.6, 8.8, 28.6), 1.85, (38, 36, 48), MAT_MATTE)
    v.segment((11.2, 16.4, 25.2), (9.6, 17.8, 29.2), 0.95, (242, 60, 44), MAT_EMISSIVE)
    v.segment((16.8, 16.4, 25.2), (18.4, 17.8, 29.2), 0.95, (242, 60, 44), MAT_EMISSIVE)
    # Gleaming long steel-ember katana sweeping diagonally forward-right!
    v.segment((18.4, 16.2, 13.0), (24.6, 22.2, 21.8), 1.0, (244, 246, 252), MAT_METAL)
    v.segment((20.0, 17.8, 15.4), (25.2, 22.8, 22.6), 0.72, (255, 114, 42), MAT_EMISSIVE)
    return v.alb, v.mat


def build_L02_morrigan() -> tuple[np.ndarray, np.ndarray]:
    """L02 MORRIGAN — Abyssal Sovereign (VOLT | HIGH): 28x28x32 twin-dragon crystal throne, cobalt mantle, ram horns & lightning scepter."""
    v = VoxelCanvas()
    # Floating crystal obsidian spear-throne beneath her feet (z=0..8)
    v.segment((13.5, 14.0, 0.5), (13.5, 14.0, 8.5), 2.1, (62, 86, 236), MAT_GLASS)
    v.ellipsoid(13.5, 14.0, 7.6, 6.6, 3.8, 2.2, (46, 42, 62), MAT_METAL)
    # Twin sculpted dragon heads flanking throne
    v.ellipsoid(6.8, 15.4, 8.2, 2.3, 2.4, 2.0, (56, 48, 78), MAT_MATTE)
    v.ellipsoid(20.2, 15.4, 8.2, 2.3, 2.4, 2.0, (56, 48, 78), MAT_MATTE)
    v.box(5, 6, 17, 17, 8, 9, (192, 108, 255), MAT_EMISSIVE)
    v.box(21, 22, 17, 17, 8, 9, (192, 108, 255), MAT_EMISSIVE)

    # Billowing electric-cobalt & silver-white royal mantle spreading wide
    v.ellipsoid(13.5, 10.4, 12.6, 9.4, 3.2, 5.4, (44, 58, 222), MAT_MATTE)
    v.ellipsoid(13.5, 8.6, 16.0, 8.4, 2.4, 3.2, (230, 226, 246), MAT_MATTE)
    # Spectral amethyst-obsidian dragon jaw looming behind her crown (z=19..29)
    v.segment((6.2, 7.0, 19.2), (13.5, 6.0, 28.0), 2.8, (82, 60, 128), MAT_MATTE)
    v.segment((13.5, 6.0, 28.0), (21.6, 7.5, 26.2), 2.8, (82, 60, 128), MAT_MATTE)
    v.ellipsoid(19.6, 8.6, 24.0, 2.9, 2.1, 2.4, (194, 98, 255), MAT_EMISSIVE)

    v.chibi_base(
        skin=(252, 234, 232),
        hair=(60, 54, 70),
        hair_hi=(122, 110, 140),
        eye=(84, 240, 255),
        outfit_main=(240, 236, 248),
        outfit_trim=(128, 72, 220),
        boots=(46, 42, 60),
        cx=13.5, cy=14.6, z_off=0.8,
    )
    # Iconic large curved dark-ram horns arching left & right from head
    v.segment((10.0, 14.8, 24.8), (6.2, 14.8, 26.4), 1.5, (58, 50, 68), MAT_MATTE)
    v.segment((6.2, 14.8, 26.4), (5.4, 15.8, 22.4), 1.15, (58, 50, 68), MAT_MATTE)
    v.segment((17.0, 14.8, 24.8), (20.8, 14.8, 26.4), 1.5, (58, 50, 68), MAT_MATTE)
    v.segment((20.8, 14.8, 26.4), (21.6, 15.8, 22.4), 1.15, (58, 50, 68), MAT_MATTE)
    # Ornate golden royal scepter held high-left with radiant cyan-violet crown orb
    v.segment((7.2, 16.8, 12.2), (3.8, 18.2, 26.0), 0.9, (234, 198, 108), MAT_METAL)
    v.ellipsoid(3.6, 18.4, 27.2, 2.2, 2.0, 2.3, (118, 242, 255), MAT_EMISSIVE)
    return v.alb, v.mat


def build_L03_qingling() -> tuple[np.ndarray, np.ndarray]:
    """L03 QINGLING — Jadefang Gunner (CORRODE | HIGH): 28x28x32 rose-haired dragon gunner with cyan horns, jade tailcoat & dual railguns."""
    v = VoxelCanvas()
    # Sweeping rose-magenta & emerald energy arc framing her silhouette
    arc_pts = [(4.0, 10.2, 5.5), (3.0, 11.6, 15.2), (7.5, 8.4, 25.0), (17.5, 8.0, 28.4), (24.2, 11.2, 20.6)]
    for i in range(len(arc_pts) - 1):
        v.segment(arc_pts[i], arc_pts[i + 1], 1.55, (242, 118, 170), MAT_EMISSIVE)
    # Flowing emerald-jade tailcoat flaring right
    v.segment((17.8, 10.4, 6.2), (23.8, 11.0, 13.2), 1.8, (46, 134, 112), MAT_MATTE)

    v.chibi_base(
        skin=(252, 232, 224),
        hair=(244, 198, 208),
        hair_hi=(255, 228, 234),
        eye=(240, 82, 124),
        outfit_main=(210, 46, 78),
        outfit_trim=(38, 122, 102),
        boots=(34, 90, 76),
        cx=13.5, cy=14.6,
    )
    # Full flowing rose-peach hair waves cascading past shoulders
    v.ellipsoid(8.5, 13.2, 18.4, 2.1, 2.3, 3.8, (240, 192, 204), MAT_MATTE)
    v.ellipsoid(18.5, 13.2, 18.4, 2.1, 2.3, 3.8, (240, 192, 204), MAT_MATTE)
    # Iconic branching cerulean-jade dragon antlers
    v.segment((10.4, 15.8, 25.2), (8.8, 17.0, 29.8), 1.05, (56, 186, 224), MAT_EMISSIVE)
    v.segment((16.6, 15.8, 25.2), (18.2, 17.0, 29.8), 1.05, (56, 186, 224), MAT_EMISSIVE)
    # Dual heavy brass-and-emerald rail-pistols held wide left & right with glowing emerald cores!
    v.box(2, 8, 15, 21, 12, 16, (82, 132, 88), MAT_METAL)
    v.box(2, 5, 19, 23, 13, 15, (128, 248, 144), MAT_EMISSIVE)
    v.box(19, 25, 15, 21, 15, 19, (198, 160, 96), MAT_METAL)
    v.box(22, 25, 19, 23, 16, 18, (128, 248, 144), MAT_EMISSIVE)
    return v.alb, v.mat


def build_L04_lingxia() -> tuple[np.ndarray, np.ndarray]:
    """L04 LINGXIA — Azure Wyrmsage (CRYO | HIGH): 28x28x32 white-robed sage, azure crystal dragon halo, 3 ice swords & golden lantern."""
    v = VoxelCanvas()
    # Coiling luminescent Azure Crystal Dragon arching majestically over her back & head
    dragon_pts = [
        (5.5, 8.6, 3.5), (4.2, 9.6, 11.8), (5.8, 8.6, 22.0),
        (13.5, 7.2, 28.6), (21.2, 8.6, 26.2), (22.8, 10.6, 18.0),
    ]
    for i in range(len(dragon_pts) - 1):
        v.segment(dragon_pts[i], dragon_pts[i + 1], 2.35, (66, 210, 238), MAT_GLASS)
        v.segment(
            (dragon_pts[i][0], dragon_pts[i][1] - 0.9, dragon_pts[i][2] + 1.2),
            (dragon_pts[i + 1][0], dragon_pts[i + 1][1] - 0.9, dragon_pts[i + 1][2] + 1.2),
            1.15, (138, 242, 255), MAT_EMISSIVE,
        )
    # Sculpted crystal dragon head top-left
    v.ellipsoid(5.8, 10.8, 24.0, 3.1, 2.9, 2.5, (54, 184, 220), MAT_GLASS)
    v.box(4, 5, 13, 14, 24, 25, (226, 254, 255), MAT_EMISSIVE)

    v.chibi_base(
        skin=(252, 232, 224),
        hair=(32, 48, 82),
        hair_hi=(82, 122, 184),
        eye=(140, 212, 255),
        outfit_main=(240, 244, 250),
        outfit_trim=(38, 50, 76),
        boots=(44, 54, 74),
        cx=13.5, cy=15.0,
    )
    # Flowing midnight-blue silk hair sweeping gracefully right
    v.segment((16.0, 13.0, 22.6), (21.4, 11.2, 19.8), 1.9, (32, 48, 82), MAT_MATTE)
    # Twin sapphire dragon horns
    v.segment((10.8, 15.8, 25.4), (9.8, 16.8, 29.0), 0.9, (68, 156, 248), MAT_EMISSIVE)
    v.segment((16.2, 15.8, 25.4), (17.2, 16.8, 29.0), 0.9, (68, 156, 248), MAT_EMISSIVE)
    # Warm glowing golden lantern suspended at her right hip!
    v.ellipsoid(20.6, 17.2, 10.8, 2.0, 2.0, 2.5, (255, 218, 76), MAT_EMISSIVE)
    v.box(19, 22, 16, 18, 13, 14, (206, 164, 70), MAT_METAL)
    # Three distinct floating crystal-ice swords hovering upright on her right flank
    v.segment((24.2, 15.2, 4.2), (24.2, 15.2, 17.5), 0.88, (152, 232, 255), MAT_GLASS)
    v.segment((22.0, 14.0, 2.0), (22.0, 14.0, 9.5), 0.82, (152, 232, 255), MAT_GLASS)
    v.segment((24.8, 12.6, 10.0), (24.8, 12.6, 21.0), 0.75, (192, 246, 255), MAT_EMISSIVE)
    return v.alb, v.mat


def build_L05_rosalyn() -> tuple[np.ndarray, np.ndarray]:
    """L05 ROSALYN — Mirror Keymaster (KINETIC | PATH): 28x28x32 crimson keymaster, gothic mirror portal & giant silver keys."""
    v = VoxelCanvas()
    # Tall gothic silver-framed mirror monolith standing behind her (z=2..27)
    v.box(5, 22, 7, 9, 2, 27, (132, 140, 154), MAT_METAL)
    v.box(7, 20, 9, 10, 4, 25, (192, 214, 236), MAT_GLASS)
    # Shimmering rose-gold prism reflection slash across mirror face
    v.segment((8.2, 10.2, 7.0), (18.6, 10.2, 23.0), 0.95, (255, 168, 202), MAT_EMISSIVE)
    # Giant ornate metallic silver skeleton keys flanking left & right
    v.segment((3.0, 14.2, 2.8), (3.0, 14.2, 21.8), 1.15, (190, 194, 204), MAT_METAL)
    v.ellipsoid(3.0, 14.2, 5.4, 2.2, 1.8, 2.4, (206, 210, 218), MAT_METAL)
    v.segment((24.4, 14.2, 2.8), (24.4, 14.2, 21.8), 1.15, (190, 194, 204), MAT_METAL)
    v.ellipsoid(24.4, 14.2, 5.4, 2.2, 1.8, 2.4, (206, 210, 218), MAT_METAL)

    v.chibi_base(
        skin=(252, 234, 234),
        hair=(212, 36, 68),
        hair_hi=(254, 98, 126),
        eye=(255, 124, 170),
        outfit_main=(34, 34, 44),
        outfit_trim=(236, 238, 246),
        boots=(42, 38, 50),
        cx=13.6, cy=15.8,
    )
    # Blazing crimson windswept hair plume streaming up-right
    v.segment((15.2, 14.2, 24.0), (22.0, 12.2, 28.6), 2.4, (212, 36, 68), MAT_MATTE)
    # Tall glowing golden keyhole crown hovering above her forehead!
    v.segment((13.6, 15.8, 25.8), (13.6, 15.8, 30.2), 1.15, (248, 204, 76), MAT_METAL)
    v.box(13, 14, 16, 17, 28, 29, (255, 228, 118), MAT_EMISSIVE)
    # Glowing rose-gold arcane key burst in her outstretched left hand
    v.ellipsoid(7.4, 18.6, 15.6, 1.8, 1.8, 1.8, (255, 180, 214), MAT_EMISSIVE)
    return v.alb, v.mat


def build_L06_vespera() -> tuple[np.ndarray, np.ndarray]:
    """L06 VESPERA — Obsidian Eclipse (AETHER | HIGH): 28x28x32 pale gothic sovereign, glowing violet-crimson eclipse halo, ivory-obsidian mantle & giant crescent scythe."""
    v = VoxelCanvas()
    # Iconic hollow dark-eclipse ring with radiant violet-crimson corona floating behind her head (z=14..30)
    cx_h, cy_h, cz_h = 13.5, 7.6, 22.0
    for deg in range(0, 360, 8):
        rad = math.radians(deg)
        hx = cx_h + math.cos(rad) * 8.4
        hz = cz_h + math.sin(rad) * 7.6
        # Outer luminous violet-crimson corona
        v.ellipsoid(hx, cy_h - 0.6, hz, 1.25, 0.95, 1.25, (196, 72, 245) if (deg % 24 != 0) else (244, 72, 118), MAT_EMISSIVE)
        # Inner obsidian eclipse core rim
        ix = cx_h + math.cos(rad) * 6.8
        iz = cz_h + math.sin(rad) * 6.0
        v.ellipsoid(ix, cy_h + 0.3, iz, 1.05, 0.9, 1.05, (28, 22, 40), MAT_METAL)

    # Flowing dramatic obsidian-and-crimson royal cloak sweeping behind legs (z=2..15)
    v.ellipsoid(13.5, 10.6, 8.8, 7.2, 2.6, 6.2, (34, 28, 46), MAT_MATTE)
    v.ellipsoid(13.5, 9.6, 6.2, 6.2, 2.0, 3.8, (158, 28, 56), MAT_MATTE)

    # Vespera pale gothic chibi body — crisp ivory-white & obsidian ornate sovereign mantle
    v.chibi_base(
        skin=(252, 238, 240),
        hair=(188, 28, 54),
        hair_hi=(246, 82, 114),
        eye=(232, 92, 255),
        outfit_main=(238, 236, 244),  # Crisp ivory-white mantle
        outfit_trim=(42, 32, 58),     # Deep obsidian corset/trim
        boots=(34, 26, 44),
        cx=13.5, cy=14.6,
    )
    # Long flowing crimson twin-tail / back hair plumes cascading down both sides
    v.segment((9.2, 12.6, 21.8), (6.4, 10.8, 12.2), 1.9, (186, 26, 52), MAT_MATTE)
    v.segment((17.8, 12.6, 21.8), (20.6, 10.8, 12.2), 1.9, (186, 26, 52), MAT_MATTE)
    # Ornate antique-gold shoulder clasps & gothic tiara
    v.ellipsoid(8.8, 15.0, 14.4, 1.7, 1.7, 1.5, (232, 194, 96), MAT_METAL)
    v.ellipsoid(18.2, 15.0, 14.4, 1.7, 1.7, 1.5, (232, 194, 96), MAT_METAL)
    v.box(11, 16, 17, 18, 25, 26, (238, 198, 96), MAT_METAL)
    v.box(13, 14, 18, 18, 26, 27, (224, 108, 255), MAT_EMISSIVE)

    # Signature oversized curved Obsidian-Crimson Crescent Scythe held boldly diagonally across right flank!
    v.segment((19.5, 16.5, 3.0), (22.6, 19.6, 25.2), 0.9, (52, 44, 68), MAT_METAL)
    # Dramatic curved crescent scythe blade sweeping across upper-right to front-center!
    blade_pts = [
        (22.6, 19.8, 25.0), (24.4, 21.8, 26.2), (22.0, 23.8, 24.4),
        (17.5, 24.4, 20.6), (13.0, 23.6, 16.4),
    ]
    for i in range(len(blade_pts) - 1):
        v.segment(blade_pts[i], blade_pts[i + 1], 1.15, (44, 34, 62), MAT_METAL)
        # Razor glowing crimson-violet edge along inner crescent curve
        e0 = (blade_pts[i][0], blade_pts[i][1] + 0.6, blade_pts[i][2] - 0.9)
        e1 = (blade_pts[i + 1][0], blade_pts[i + 1][1] + 0.6, blade_pts[i + 1][2] - 0.9)
        v.segment(e0, e1, 0.72, (242, 74, 146), MAT_EMISSIVE)
    return v.alb, v.mat


SPECS = [
    ("legend_L01", "PYRO",    "L01 KAZURA",   build_L01_kazura),
    ("legend_L02", "VOLT",    "L02 MORRIGAN", build_L02_morrigan),
    ("legend_L03", "CORRODE", "L03 QINGLING", build_L03_qingling),
    ("legend_L04", "CRYO",    "L04 LINGXIA",  build_L04_lingxia),
    ("legend_L05", "KINETIC", "L05 ROSALYN",  build_L05_rosalyn),
    ("legend_L06", "AETHER",  "L06 VESPERA",  build_L06_vespera),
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
