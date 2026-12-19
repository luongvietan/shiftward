#!/usr/bin/env python3
"""
SHIFTWARD v0.3 — True 3D Voxel-to-2D Pixel Slice Stack Compiler
Inspired directly by @BeyondTheBoxCN (VX-92 Kestrel):
- Compiles articulated multi-part 3D voxel models into pure 2D horizontal cross-section
  pixel slice sheets (zero 3D engine meshes!).
- Computes per-voxel 3D surface normals via 3x3x3 neighborhood density gradients and packs:
  1) <name>_albedo.png : Horizontal strip of Z=0..H-1 slices (RGB = base color, A = solid/emissive)
  2) <name>_normal.png : Matching Z=0..H-1 strip (RGB = encoded 3D normal [0..255], A = material ID)
     Material IDs in Normal Alpha:
       255 = Matte Stone / Foliage (soft Lambertian diffuse)
       192 = Brushed Brass / Steel Metal (sharp warm specular highlight)
       128 = Crystal / Canopy Glass (high specular + crisp rim sheen)
       64  = Self-Lit Emissive Core (bypasses dark shadow, glows vividly)
- Also renders crisp 4x nearest-neighbor isometric preview icons (assets/voxels/icons/*.png)
  for Dual-Cast cards and a verification contact sheet (media/voxel_stacks_contact_sheet.png).
"""
import argparse
import json
import math
import os
import numpy as np
from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_DIR = os.path.join(ROOT, "assets", "voxels")
ICON_DIR = os.path.join(OUT_DIR, "icons")
MEDIA_DIR = os.path.join(ROOT, "media")
os.makedirs(OUT_DIR, exist_ok=True)
os.makedirs(ICON_DIR, exist_ok=True)
os.makedirs(MEDIA_DIR, exist_ok=True)

# Material Alpha Codes
MAT_MATTE = 255
MAT_METAL = 192
MAT_GLASS = 128
MAT_EMISSIVE = 64

# Curated Vivid Daylight-Highland x Ancient Basalt Palette (harmonizes with lush green meadow!)
C_OBS_DARK = (30, 36, 48)
C_OBS_MID = (48, 56, 72)
C_OBS_LIGHT = (74, 86, 108)
C_STONE_MOSS = (62, 86, 68)
C_BRASS_DARK = (146, 104, 38)
C_BRASS_MID = (206, 156, 58)
C_BRASS_BRIGHT = (244, 206, 108)
C_STEEL_DARK = (86, 98, 114)
C_STEEL_MID = (138, 154, 174)
C_STEEL_LIGHT = (196, 210, 226)
C_WOOD_DARK = (86, 56, 38)
C_WOOD_MID = (124, 82, 52)

# Elemental High-Contrast Accents
C_PYRO_CORE = (255, 112, 34)
C_PYRO_HOT = (255, 224, 118)
C_PYRO_DARK = (182, 46, 24)
C_VOLT_CORE = (32, 236, 255)
C_VOLT_HOT = (212, 252, 255)
C_VOLT_DARK = (18, 128, 176)
C_CRYO_CORE = (106, 198, 255)
C_CRYO_HOT = (232, 248, 255)
C_CRYO_DARK = (54, 122, 198)
C_GOLD_CORE = (255, 172, 44)
C_GOLD_HOT = (255, 242, 176)
C_CRIMSON_DARK = (142, 24, 36)
C_CRIMSON_BRIGHT = (238, 56, 72)
C_ORANGE_BRIGHT = (255, 126, 42)

# Living Flora Palette (Cherry Blossom & Highland Pine)
C_SAKURA_DEEP = (206, 118, 152)
C_SAKURA_MID = (242, 166, 194)
C_SAKURA_LIGHT = (255, 224, 236)
C_PINE_DEEP = (26, 68, 52)
C_PINE_MID = (42, 102, 70)
C_PINE_LIGHT = (74, 146, 92)
C_FLAG_RED = (224, 58, 58)
C_FLAG_WHITE = (244, 242, 236)

# Harmonized Twilight Sanctuary Flora & War Banner Palette (matches hero_visual_target.png)
C_EBONY_BARK_DARK = (34, 24, 38)
C_EBONY_BARK_LIT = (52, 38, 56)
C_DUSK_PLUM_SHADOW = (86, 36, 62)
C_DUSK_ROSE_MID = (144, 68, 102)
C_DUSK_BLUSH_HI = (216, 162, 186)

C_CEDAR_BARK = (36, 28, 30)
C_CEDAR_DEEP = (15, 34, 32)
C_CEDAR_MID = (25, 56, 48)
C_CEDAR_LIGHT = (46, 88, 76)

C_BANNER_OBS = (22, 26, 36)
C_BANNER_STEEL = (56, 64, 78)
C_BANNER_BRASS = (158, 120, 52)
C_BANNER_GOLD = (214, 168, 74)
C_BANNER_LANTERN = (255, 206, 108)
C_BANNER_CRIMSON_DARK = (148, 28, 44)
C_BANNER_CRIMSON_LIT = (188, 42, 56)


class VoxelGrid:
    def __init__(self, sx: int, sy: int, sz: int):
        self.sx, self.sy, self.sz = sx, sy, sz
        self.rgb = np.zeros((sz, sy, sx, 3), dtype=np.uint8)
        self.solid = np.zeros((sz, sy, sx), dtype=np.bool_)
        self.mat = np.zeros((sz, sy, sx), dtype=np.uint8)

    def set(self, x: int, y: int, z: int, color, mat: int = MAT_MATTE) -> None:
        if 0 <= x < self.sx and 0 <= y < self.sy and 0 <= z < self.sz:
            self.rgb[z, y, x] = color
            self.solid[z, y, x] = True
            self.mat[z, y, x] = mat

    def clear(self, x: int, y: int, z: int) -> None:
        if 0 <= x < self.sx and 0 <= y < self.sy and 0 <= z < self.sz:
            self.solid[z, y, x] = False
            self.mat[z, y, x] = 0

    def fill_box(self, x0: int, y0: int, z0: int, x1: int, y1: int, z1: int, color, mat: int = MAT_MATTE) -> None:
        for z in range(max(0, z0), min(self.sz, z1 + 1)):
            for y in range(max(0, y0), min(self.sy, y1 + 1)):
                for x in range(max(0, x0), min(self.sx, x1 + 1)):
                    self.set(x, y, z, color, mat)

    def fill_cyl(self, cx: float, cy: float, r: float, z0: int, z1: int, color, mat: int = MAT_MATTE, hollow: bool = False) -> None:
        r2 = r * r
        ri2 = max(0.0, (r - 1.35) ** 2)
        for z in range(max(0, z0), min(self.sz, z1 + 1)):
            for y in range(self.sy):
                for x in range(self.sx):
                    d2 = (x - cx) ** 2 + (y - cy) ** 2
                    if d2 <= r2 and (not hollow or d2 >= ri2):
                        self.set(x, y, z, color, mat)

    def fill_sphere(self, cx: float, cy: float, cz: float, rx: float, ry: float, rz: float, color, mat: int = MAT_MATTE) -> None:
        for z in range(self.sz):
            for y in range(self.sy):
                for x in range(self.sx):
                    val = ((x - cx) / max(0.1, rx)) ** 2 + ((y - cy) / max(0.1, ry)) ** 2 + ((z - cz) / max(0.1, rz)) ** 2
                    if val <= 1.0:
                        self.set(x, y, z, color, mat)

    def fill_octa_plinth(self, cx: float, cy: float, r: float, z0: int, z1: int, col_body, col_rim, mat_rim: int = MAT_METAL) -> None:
        for z in range(max(0, z0), min(self.sz, z1 + 1)):
            rz = r - (0.6 if z == z1 else 0.0)
            for y in range(self.sy):
                for x in range(self.sx):
                    dx, dy = abs(x - cx), abs(y - cy)
                    if max(dx, dy) <= rz and (dx + dy) <= rz * 1.42:
                        is_edge = max(dx, dy) >= rz - 1.15 or (dx + dy) >= rz * 1.42 - 1.25
                        if is_edge and (z == z1 or (int(round(dx)) == int(round(dy)))):
                            self.set(x, y, z, col_rim, mat_rim)
                        else:
                            shade = C_OBS_LIGHT if (z == z1 and not is_edge) else col_body
                            self.set(x, y, z, shade, MAT_MATTE)

    def count_voxels(self) -> int:
        return int(np.sum(self.solid))

    def compute_normals(self) -> np.ndarray:
        """Compute smooth 3D analytical outward normals per voxel from 3x3x3 occupancy gradient."""
        occ = self.solid.astype(np.float32)
        pad = np.pad(occ, 1, mode="constant", constant_values=0.0)
        nx = np.zeros_like(occ)
        ny = np.zeros_like(occ)
        nz = np.zeros_like(occ)
        for dz in (-1, 0, 1):
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1):
                    if dx == 0 and dy == 0 and dz == 0:
                        continue
                    w = 1.0 / math.sqrt(dx * dx + dy * dy + dz * dz)
                    sl = pad[1 + dz:1 + dz + self.sz, 1 + dy:1 + dy + self.sy, 1 + dx:1 + dx + self.sx]
                    # Normal points AWAY from occupied neighbors
                    nx -= sl * dx * w
                    ny -= sl * dy * w
                    nz -= sl * dz * w
        # Slight upward bias for interior flat tops so horizontal roofs catch clean sunlight
        nz += 0.35
        length = np.sqrt(nx * nx + ny * ny + nz * nz)
        length = np.where(length < 1e-5, 1.0, length)
        nx /= length
        ny /= length
        nz /= length
        out = np.zeros((self.sz, self.sy, self.sx, 3), dtype=np.uint8)
        out[:, :, :, 0] = np.clip((nx * 0.5 + 0.5) * 255.0, 0, 255).astype(np.uint8)
        out[:, :, :, 1] = np.clip((ny * 0.5 + 0.5) * 255.0, 0, 255).astype(np.uint8)
        out[:, :, :, 2] = np.clip((nz * 0.5 + 0.5) * 255.0, 0, 255).astype(np.uint8)
        return out

    def export_slice_strips(self, name: str) -> dict:
        """Export horizontal strips (width = sx * sz, height = sy) for pure 2D Sprite Stacking."""
        normals = self.compute_normals()
        strip_w = self.sx * self.sz
        strip_h = self.sy
        alb = np.zeros((strip_h, strip_w, 4), dtype=np.uint8)
        nrm = np.zeros((strip_h, strip_w, 4), dtype=np.uint8)

        for z in range(self.sz):
            x0 = z * self.sx
            alb[:, x0:x0 + self.sx, :3] = self.rgb[z]
            alb[:, x0:x0 + self.sx, 3] = np.where(self.solid[z], 255, 0).astype(np.uint8)
            nrm[:, x0:x0 + self.sx, :3] = normals[z]
            nrm[:, x0:x0 + self.sx, 3] = np.where(self.solid[z], self.mat[z], 0).astype(np.uint8)

        alb_path = os.path.join(OUT_DIR, f"{name}_albedo.png")
        nrm_path = os.path.join(OUT_DIR, f"{name}_normal.png")
        Image.fromarray(alb, "RGBA").save(alb_path, optimize=True)
        Image.fromarray(nrm, "RGBA").save(nrm_path, optimize=True)
        return {
            "name": name,
            "sx": self.sx,
            "sy": self.sy,
            "sz": self.sz,
            "voxels": self.count_voxels(),
            "albedo": f"res://assets/voxels/{name}_albedo.png",
            "normal": f"res://assets/voxels/{name}_normal.png",
        }

    def render_preview(self, yaw_deg: float = 35.0, z_stretch: float = 1.0, scale: int = 3) -> Image.Image:
        """Software reference sprite-stack renderer (verifies normals, specular, & 2.15x layer split!)."""
        normals = self.compute_normals().astype(np.float32) / 255.0 * 2.0 - 1.0
        rad = math.radians(yaw_deg)
        ca, sa = math.cos(rad), math.sin(rad)
        # Sunlight from upper-left-front + cool teal sky fill
        sun = np.array([-0.52, -0.46, 0.72], dtype=np.float32)
        sun /= np.linalg.norm(sun)
        view_dir = np.array([0.0, 0.55, 0.84], dtype=np.float32)
        view_dir /= np.linalg.norm(view_dir)
        half_v = sun + view_dir
        half_v /= np.linalg.norm(half_v)

        cw = int(self.sx * 1.65)
        ch = int(self.sy * 1.15 + self.sz * z_stretch + 12)
        canvas = np.zeros((ch, cw, 4), dtype=np.uint8)
        cx_in, cy_in = (self.sx - 1) * 0.5, (self.sy - 1) * 0.5
        ox = cw * 0.5
        oy = ch - self.sy * 0.55 - 4.0

        for z in range(self.sz):
            zy_off = z * z_stretch
            # Back-to-front painter order in rotated view space
            pts = []
            for y in range(self.sy):
                for x in range(self.sx):
                    if not self.solid[z, y, x]:
                        continue
                    rx = (x - cx_in) * ca - (y - cy_in) * sa
                    ry = (x - cx_in) * sa + (y - cy_in) * ca
                    pts.append((ry, rx, x, y))
            pts.sort(key=lambda t: t[0])
            for ry, rx, x, y in pts:
                px = int(round(ox + rx))
                py = int(round(oy + ry * 0.58 - zy_off))
                if not (0 <= px < cw and 0 <= py < ch):
                    continue
                base = self.rgb[z, y, x].astype(np.float32)
                mat = int(self.mat[z, y, x])
                if mat == MAT_EMISSIVE:
                    col = np.clip(base * 1.12, 0, 255)
                else:
                    n_loc = normals[z, y, x]
                    # Rotate XY normal by yaw
                    n_rot = np.array([
                        n_loc[0] * ca - n_loc[1] * sa,
                        n_loc[0] * sa + n_loc[1] * ca,
                        n_loc[2],
                    ], dtype=np.float32)
                    ndotl = max(0.0, float(np.dot(n_rot, sun)))
                    ndoth = max(0.0, float(np.dot(n_rot, half_v)))
                    ambient = np.array([0.42, 0.46, 0.56], dtype=np.float32)
                    diff = np.array([0.74, 0.70, 0.62], dtype=np.float32) * ndotl
                    spec = 0.0
                    if mat == MAT_METAL:
                        spec = (ndoth ** 18.0) * 1.15
                    elif mat == MAT_GLASS:
                        spec = (ndoth ** 28.0) * 1.55 + (1.0 - max(0.0, float(np.dot(n_rot, view_dir)))) ** 2.2 * 0.45
                    col = base * (ambient + diff) + np.array([255.0, 244.0, 214.0]) * spec
                    col = np.clip(col, 0, 255)
                canvas[py, px, :3] = col.astype(np.uint8)
                canvas[py, px, 3] = 255

        im = Image.fromarray(canvas, "RGBA")
        if scale > 1:
            im = im.resize((cw * scale, ch * scale), Image.Resampling.NEAREST)
        return im


# ==============================================================================
# 15 ARTICULATED VOXEL BLUEPRINTS (TOWERS, ENEMIES, BOSS, LANDMARKS, FLORA)
# ==============================================================================

def build_tower_pyro_base() -> VoxelGrid:
    g = VoxelGrid(22, 22, 8)
    g.fill_octa_plinth(10.5, 10.5, 8.8, 0, 4, C_OBS_DARK, C_BRASS_MID, MAT_METAL)
    g.fill_cyl(10.5, 10.5, 5.5, 5, 6, C_OBS_MID, MAT_MATTE)
    g.fill_cyl(10.5, 10.5, 4.4, 6, 7, C_BRASS_DARK, MAT_METAL, hollow=True)
    # Glowing magma vents at 4 corners
    for dx, dy in [(-6, 0), (6, 0), (0, -6), (0, 6)]:
        g.fill_box(10 + dx, 10 + dy, 2, 11 + dx, 11 + dy, 3, C_PYRO_CORE, MAT_EMISSIVE)
    return g


def build_tower_pyro_turret() -> VoxelGrid:
    """Articulated rotating Ember Ballista head (aims along +X axis in local space!)."""
    g = VoxelGrid(24, 24, 14)
    # Central iron-brass carriage stock pointing +X
    g.fill_box(5, 9, 1, 18, 14, 5, C_OBS_MID, MAT_MATTE)
    g.fill_box(6, 10, 5, 17, 13, 6, C_BRASS_MID, MAT_METAL)
    # Rear counterweight gears
    g.fill_box(4, 8, 2, 7, 15, 7, C_BRASS_DARK, MAT_METAL)
    g.fill_box(5, 9, 7, 6, 14, 8, C_BRASS_BRIGHT, MAT_METAL)
    # Twin curved ballista bow arms sweeping back from front (x=16)
    for k in range(1, 9):
        bx = 17 - int(k * 0.55)
        g.fill_box(bx, 11 - k, 3, bx + 1, 12 - k, 5, C_STEEL_DARK if k % 2 == 0 else C_BRASS_MID, MAT_METAL)
        g.fill_box(bx, 11 + k, 3, bx + 1, 12 + k, 5, C_STEEL_DARK if k % 2 == 0 else C_BRASS_MID, MAT_METAL)
    # Taut bowstring
    for y in range(4, 20):
        sx = 8 + int(abs(y - 11.5) * 0.45)
        g.set(sx, y, 4, C_BRASS_BRIGHT, MAT_METAL)
    # Blazing molten amber-orange fire lance bolt loaded in groove!
    g.fill_box(8, 11, 6, 21, 12, 7, C_PYRO_CORE, MAT_EMISSIVE)
    g.fill_box(19, 11, 6, 23, 12, 7, C_PYRO_HOT, MAT_EMISSIVE)
    g.fill_box(20, 10, 6, 21, 13, 7, C_PYRO_CORE, MAT_EMISSIVE)
    return g


def build_tower_volt_base() -> VoxelGrid:
    g = VoxelGrid(22, 22, 8)
    g.fill_octa_plinth(10.5, 10.5, 8.6, 0, 4, C_OBS_DARK, C_STEEL_MID, MAT_METAL)
    g.fill_cyl(10.5, 10.5, 5.2, 5, 7, C_OBS_MID, MAT_MATTE)
    for dx, dy in [(-5, -5), (5, -5), (-5, 5), (5, 5)]:
        g.set(10 + dx, 10 + dy, 4, C_VOLT_CORE, MAT_EMISSIVE)
        g.set(10 + dx, 10 + dy, 5, C_VOLT_CORE, MAT_EMISSIVE)
    return g


def build_tower_volt_turret() -> VoxelGrid:
    """Twin-coil Tesla obelisk with brass conduction rings + crackling cyan crown orb."""
    g = VoxelGrid(22, 22, 20)
    # Twin tall basalt obelisk spires at y=8 and y=13
    for cy in (7, 14):
        g.fill_box(9, cy - 1, 0, 12, cy + 1, 12, C_OBS_DARK, MAT_MATTE)
        g.fill_box(10, cy, 1, 11, cy, 14, C_OBS_LIGHT, MAT_MATTE)
        # 3 brass Tesla conduction rings
        for rz in (3, 7, 11):
            g.fill_box(8, cy - 2, rz, 13, cy + 2, rz + 1, C_BRASS_MID, MAT_METAL)
            g.set(13, cy, rz, C_BRASS_BRIGHT, MAT_METAL)
    # Floating luminous cyan plasma sphere crowning the twin spires
    g.fill_sphere(10.5, 10.5, 16.5, 3.2, 3.2, 3.2, C_VOLT_CORE, MAT_EMISSIVE)
    g.fill_sphere(10.5, 10.5, 16.5, 1.8, 1.8, 1.8, C_VOLT_HOT, MAT_EMISSIVE)
    # Crisp crackling arc pixels bridging coils -> orb
    for z in (13, 14, 15):
        g.set(10, 8 + (z - 13), z, C_VOLT_HOT, MAT_EMISSIVE)
        g.set(11, 13 - (z - 13), z, C_VOLT_HOT, MAT_EMISSIVE)
    return g


def build_tower_cryo_base() -> VoxelGrid:
    g = VoxelGrid(22, 22, 9)
    g.fill_octa_plinth(10.5, 10.5, 8.6, 0, 5, C_OBS_DARK, C_BRASS_MID, MAT_METAL)
    g.fill_cyl(10.5, 10.5, 5.6, 5, 7, C_OBS_MID, MAT_MATTE)
    # Frost rune ring carved into top well
    g.fill_cyl(10.5, 10.5, 4.2, 7, 8, C_CRYO_CORE, MAT_EMISSIVE, hollow=True)
    return g


def build_tower_cryo_turret() -> VoxelGrid:
    """Floating faceted glacier-blue crystal spire + 3 orbiting frost diamond shards."""
    g = VoxelGrid(22, 22, 20)
    # Faceted double-pyramid ice obelisk (glass/crystal material for gleaming specular!)
    for z in range(2, 18):
        if z <= 9:
            r = 1.0 + (z - 2) * 0.52
        else:
            r = max(0.6, 4.6 - (z - 9) * 0.52)
        for y in range(22):
            for x in range(22):
                d = abs(x - 10.5) + abs(y - 10.5)
                if d <= r * 1.35:
                    col = C_CRYO_HOT if (x < 10 and z > 10) else (C_CRYO_CORE if d > r * 0.55 else C_CRYO_DARK)
                    mat = MAT_EMISSIVE if d <= r * 0.45 else MAT_GLASS
                    g.set(x, y, z, col, mat)
    # 3 orbiting crystal diamond shards
    for ang_deg, zc in [(20, 9), (140, 12), (260, 7)]:
        ox = int(round(10.5 + math.cos(math.radians(ang_deg)) * 7.8))
        oy = int(round(10.5 + math.sin(math.radians(ang_deg)) * 7.8))
        g.fill_box(ox, oy, zc - 1, ox + 1, oy + 1, zc + 1, C_CRYO_CORE, MAT_GLASS)
        g.set(ox, oy, zc + 2, C_CRYO_HOT, MAT_EMISSIVE)
    return g


def build_tower_kinetic_base() -> VoxelGrid:
    g = VoxelGrid(24, 24, 8)
    g.fill_box(2, 2, 0, 21, 21, 5, C_OBS_DARK, MAT_MATTE)
    g.fill_box(3, 3, 5, 20, 20, 6, C_OBS_MID, MAT_MATTE)
    # Corner brass bastions & battlements
    for bx in (2, 18):
        for by in (2, 18):
            g.fill_box(bx, by, 5, bx + 3, by + 3, 7, C_BRASS_MID, MAT_METAL)
            g.fill_box(bx + 1, by + 1, 7, bx + 2, by + 2, 7, C_BRASS_BRIGHT, MAT_METAL)
    return g


def build_tower_kinetic_turret() -> VoxelGrid:
    """Fortified brass counterweight Trebuchet + glowing golden-amber runed siege boulder."""
    g = VoxelGrid(24, 24, 18)
    # Heavy A-frame timber & brass uprights
    for y in (7, 16):
        for z in range(0, 11):
            w = max(1, 4 - z // 3)
            g.fill_box(11 - w, y - 1, z, 12 + w, y + 1, z, C_WOOD_MID if z % 2 == 0 else C_BRASS_DARK, MAT_METAL if z % 2 == 1 else MAT_MATTE)
    # Crossbar axle
    g.fill_box(11, 6, 9, 12, 17, 10, C_BRASS_BRIGHT, MAT_METAL)
    # Counterweight brass box on -X side
    g.fill_box(4, 9, 2, 8, 14, 7, C_BRASS_DARK, MAT_METAL)
    g.fill_box(5, 10, 3, 7, 13, 6, C_BRASS_MID, MAT_METAL)
    # Diagonal throwing arm rising toward +X
    for k in range(14):
        ax = 6 + k
        az = 6 + int(k * 0.72)
        g.fill_box(ax, 11, az, ax + 1, 12, az + 1, C_BRASS_MID, MAT_METAL)
    # Glowing runed siege boulder cradled at arm tip!
    g.fill_sphere(19.5, 11.5, 14.5, 3.0, 3.0, 2.8, C_GOLD_CORE, MAT_EMISSIVE)
    g.fill_sphere(19.0, 11.0, 15.2, 1.6, 1.6, 1.5, C_GOLD_HOT, MAT_EMISSIVE)
    return g


def build_enemy_crawler() -> VoxelGrid:
    """Armored Volcanic Basalt Beetle with glowing crimson magma shell seams."""
    g = VoxelGrid(18, 18, 11)
    # Domed basalt carapace
    g.fill_sphere(8.5, 8.5, 4.5, 6.2, 5.2, 4.2, C_OBS_DARK, MAT_MATTE)
    g.fill_sphere(8.5, 8.5, 5.2, 5.0, 4.2, 3.6, C_OBS_MID, MAT_MATTE)
    # Glowing crimson lava cracks along carapace ridge!
    for x in range(4, 14):
        g.set(x, 8, 8, C_CRIMSON_BRIGHT, MAT_EMISSIVE)
        g.set(x, 9, 8, C_CRIMSON_BRIGHT, MAT_EMISSIVE)
    for y in range(5, 13):
        g.set(8, y, 7, C_PYRO_CORE, MAT_EMISSIVE)
        g.set(11, y, 7, C_CRIMSON_BRIGHT, MAT_EMISSIVE)
    # 6 sturdy legs + twin front pincers facing +X
    for lx in (5, 8, 11):
        g.fill_box(lx, 2, 0, lx + 1, 4, 3, C_OBS_DARK, MAT_MATTE)
        g.fill_box(lx, 13, 0, lx + 1, 15, 3, C_OBS_DARK, MAT_MATTE)
    g.fill_box(14, 6, 1, 17, 7, 3, C_BRASS_DARK, MAT_METAL)
    g.fill_box(14, 10, 1, 17, 11, 3, C_BRASS_DARK, MAT_METAL)
    g.set(14, 7, 4, C_CRIMSON_BRIGHT, MAT_EMISSIVE)
    g.set(14, 10, 4, C_CRIMSON_BRIGHT, MAT_EMISSIVE)
    return g


def build_enemy_sprinter() -> VoxelGrid:
    """Sleek forward-leaning fiery-orange spiked hound/dart construct."""
    g = VoxelGrid(18, 16, 12)
    # Narrow predatory body lunging +X
    g.fill_box(3, 6, 3, 14, 9, 6, C_OBS_DARK, MAT_MATTE)
    g.fill_box(12, 6, 5, 16, 9, 8, C_OBS_MID, MAT_MATTE)
    # Blazing cinder-orange dorsal flame crest!
    for i, fx in enumerate(range(4, 15, 2)):
        h = 3 + (i % 2) * 2
        g.fill_box(fx, 7, 6, fx + 1, 8, 6 + h, C_ORANGE_BRIGHT, MAT_EMISSIVE)
        g.set(fx, 7, 6 + h, C_PYRO_HOT, MAT_EMISSIVE)
    # Sharp blade legs
    g.fill_box(4, 4, 0, 6, 5, 4, C_STEEL_MID, MAT_METAL)
    g.fill_box(4, 10, 0, 6, 11, 4, C_STEEL_MID, MAT_METAL)
    g.fill_box(11, 4, 0, 13, 5, 4, C_STEEL_MID, MAT_METAL)
    g.fill_box(11, 10, 0, 13, 11, 4, C_STEEL_MID, MAT_METAL)
    # Tail spike
    g.fill_box(1, 7, 4, 3, 8, 5, C_ORANGE_BRIGHT, MAT_EMISSIVE)
    return g


def build_enemy_golem() -> VoxelGrid:
    """Heavy Riveted Steel & Basalt Shield Juggernaut."""
    g = VoxelGrid(22, 22, 18)
    # Heavy boots & legs
    g.fill_box(8, 5, 0, 12, 9, 6, C_OBS_DARK, MAT_MATTE)
    g.fill_box(8, 12, 0, 12, 16, 6, C_OBS_DARK, MAT_MATTE)
    # Broad steel armored torso + brass pauldrons
    g.fill_box(7, 5, 6, 14, 16, 13, C_STEEL_MID, MAT_METAL)
    g.fill_box(8, 6, 7, 13, 15, 12, C_STEEL_LIGHT, MAT_METAL)
    g.fill_box(6, 3, 10, 15, 6, 14, C_BRASS_MID, MAT_METAL)
    g.fill_box(6, 15, 10, 15, 18, 14, C_BRASS_MID, MAT_METAL)
    # Massive twin tower-shield gauntlets on front/sides
    g.fill_box(13, 2, 3, 17, 5, 12, C_STEEL_DARK, MAT_METAL)
    g.fill_box(14, 2, 4, 16, 5, 11, C_STEEL_LIGHT, MAT_METAL)
    g.fill_box(13, 16, 3, 17, 19, 12, C_STEEL_DARK, MAT_METAL)
    g.fill_box(14, 16, 4, 16, 19, 11, C_STEEL_LIGHT, MAT_METAL)
    # Armored helmet & glowing amber visor slit
    g.fill_box(8, 8, 13, 13, 13, 17, C_STEEL_MID, MAT_METAL)
    g.fill_box(13, 9, 14, 14, 12, 15, C_GOLD_HOT, MAT_EMISSIVE)
    return g


def build_enemy_boss_anchor_brute() -> VoxelGrid:
    """Colossal Crowned Volcanic Obsidian Mini-Boss wielding a brass seismic siege hammer!"""
    g = VoxelGrid(28, 28, 26)
    # Massive volcanic pillar legs
    g.fill_box(10, 6, 0, 16, 11, 8, C_OBS_DARK, MAT_MATTE)
    g.fill_box(10, 16, 0, 16, 21, 8, C_OBS_DARK, MAT_MATTE)
    g.fill_box(11, 7, 1, 15, 10, 3, C_BRASS_MID, MAT_METAL)
    g.fill_box(11, 17, 1, 15, 20, 3, C_BRASS_MID, MAT_METAL)
    # Titan obsidian torso with blazing crimson magma furnace core!
    g.fill_box(8, 6, 8, 18, 21, 18, C_OBS_DARK, MAT_MATTE)
    g.fill_box(9, 7, 9, 17, 20, 17, C_OBS_MID, MAT_MATTE)
    g.fill_box(16, 10, 10, 19, 17, 16, C_CRIMSON_BRIGHT, MAT_EMISSIVE)
    g.fill_box(17, 12, 12, 19, 15, 14, C_PYRO_HOT, MAT_EMISSIVE)
    # Heavy bronze shoulder anchor-chains & spiked plates
    g.fill_box(7, 3, 14, 19, 7, 19, C_BRASS_DARK, MAT_METAL)
    g.fill_box(7, 20, 14, 19, 24, 19, C_BRASS_DARK, MAT_METAL)
    g.fill_box(9, 4, 19, 17, 6, 20, C_BRASS_BRIGHT, MAT_METAL)
    g.fill_box(9, 21, 19, 17, 23, 20, C_BRASS_BRIGHT, MAT_METAL)
    # Head + Jagged Antique-Brass Boss Crown!
    g.fill_box(10, 10, 18, 16, 17, 22, C_OBS_DARK, MAT_MATTE)
    g.fill_box(16, 11, 19, 17, 16, 20, C_CRIMSON_BRIGHT, MAT_EMISSIVE)
    g.fill_box(10, 10, 22, 16, 17, 23, C_BRASS_MID, MAT_METAL)
    for cx, cy in [(10, 10), (16, 10), (10, 17), (16, 17), (13, 13)]:
        g.fill_box(cx, cy, 23, cx + 1, cy + 1, 25, C_BRASS_BRIGHT, MAT_METAL)
    # Raised Right Arm + Colossal Brass & Magma Tectonic Siege Hammer!
    g.fill_box(12, 22, 14, 16, 25, 21, C_OBS_MID, MAT_MATTE)
    g.fill_box(13, 23, 18, 15, 24, 24, C_BRASS_MID, MAT_METAL)
    g.fill_box(9, 20, 21, 21, 26, 25, C_BRASS_DARK, MAT_METAL)
    g.fill_box(10, 21, 22, 20, 25, 24, C_BRASS_BRIGHT, MAT_METAL)
    g.fill_box(19, 22, 22, 21, 24, 24, C_CRIMSON_BRIGHT, MAT_EMISSIVE)
    return g


def build_landmark_core() -> VoxelGrid:
    """Floating Radiant Golden-Amber Bastion Core Crystal above ornate brass reliquary."""
    g = VoxelGrid(24, 24, 24)
    g.fill_cyl(11.5, 11.5, 9.5, 0, 3, C_OBS_DARK, MAT_MATTE)
    g.fill_cyl(11.5, 11.5, 8.2, 3, 5, C_BRASS_MID, MAT_METAL)
    g.fill_cyl(11.5, 11.5, 6.2, 5, 6, C_VOLT_CORE, MAT_EMISSIVE, hollow=True)
    # Floating multifaceted golden amber crystal (z=8..23)
    for z in range(8, 24):
        if z <= 15:
            r = 1.0 + (z - 8) * 0.68
        else:
            r = max(0.6, 5.7 - (z - 15) * 0.68)
        for y in range(24):
            for x in range(24):
                d = abs(x - 11.5) + abs(y - 11.5)
                if d <= r * 1.25:
                    is_core = d <= r * 0.55
                    col = C_GOLD_HOT if (is_core or (x < 11 and z > 15)) else C_GOLD_CORE
                    g.set(x, y, z, col, MAT_EMISSIVE if is_core else MAT_GLASS)
    return g


def build_landmark_anchor() -> VoxelGrid:
    """Immovable Octagonal Basalt Keystone bolted with Antique Brass Gear Seal."""
    g = VoxelGrid(22, 22, 14)
    g.fill_octa_plinth(10.5, 10.5, 9.2, 0, 10, C_OBS_MID, C_BRASS_MID, MAT_METAL)
    # Ornate antique brass gear wheel bolted to top cap
    g.fill_cyl(10.5, 10.5, 5.8, 11, 12, C_BRASS_MID, MAT_METAL)
    g.fill_cyl(10.5, 10.5, 3.2, 11, 13, C_OBS_DARK, MAT_MATTE)
    g.fill_cyl(10.5, 10.5, 1.8, 11, 13, C_GOLD_CORE, MAT_EMISSIVE)
    for k in range(8):
        a = k * math.pi / 4.0
        gx = int(round(10.5 + math.cos(a) * 6.4))
        gy = int(round(10.5 + math.sin(a) * 6.4))
        g.fill_box(gx, gy, 11, gx + 1, gy + 1, 12, C_BRASS_BRIGHT, MAT_METAL)
    return g


def _stamp_branch_segment(g: VoxelGrid, p0, p1, r0: float, r1: float, col_dark, col_lit) -> None:
    steps = max(4, int(math.ceil(max(abs(p1[0] - p0[0]), abs(p1[1] - p0[1]), abs(p1[2] - p0[2])) * 2.5)))
    for i in range(steps + 1):
        t = i / float(steps)
        cx = p0[0] + (p1[0] - p0[0]) * t
        cy = p0[1] + (p1[1] - p0[1]) * t
        cz = p0[2] + (p1[2] - p0[2]) * t
        r = r0 + (r1 - r0) * t
        ir = max(0, int(math.ceil(r)))
        for dz in range(-ir, ir + 1):
            for dy in range(-ir, ir + 1):
                for dx in range(-ir, ir + 1):
                    if dx * dx + dy * dy + dz * dz <= r * r + 0.12:
                        vx, vy, vz = int(round(cx + dx)), int(round(cy + dy)), int(round(cz + dz))
                        col = col_lit if (dx < 0 or dy < 0) else col_dark
                        g.set(vx, vy, vz, col, MAT_MATTE)


def build_prop_sakura_tree() -> VoxelGrid:
    """Sculpted Twilight Dusk-Blossom Sakura Tree with gnarled ebony-plum trunk & 4 windswept canopy tiers."""
    g = VoxelGrid(24, 24, 24)
    rng = np.random.default_rng(2026)

    # Flared twisted roots anchoring base to meadow
    root_tips = [
        ((10.5, 11.5, 2.0), (6.5, 10.0, 0.2)),
        ((12.0, 11.5, 2.0), (15.5, 10.5, 0.2)),
        ((11.0, 12.5, 2.0), (9.0, 16.0, 0.2)),
        ((12.0, 12.0, 2.0), (15.0, 15.0, 0.2)),
    ]
    for p0, p1 in root_tips:
        _stamp_branch_segment(g, p0, p1, 1.35, 0.72, C_EBONY_BARK_DARK, C_EBONY_BARK_LIT)

    # Sweeping gnarled S-curve trunk rising from (11.2, 12.0) to (12.0, 11.0)
    trunk_pts = [
        (11.2, 12.0, 0.5, 2.05),
        (10.0, 11.4, 3.5, 1.75),
        (11.4, 10.6, 6.8, 1.50),
        (12.2, 11.0, 9.8, 1.25),
    ]
    for i in range(len(trunk_pts) - 1):
        a, b = trunk_pts[i], trunk_pts[i + 1]
        _stamp_branch_segment(g, a[:3], b[:3], a[3], b[3], C_EBONY_BARK_DARK, C_EBONY_BARK_LIT)

    # 4 gnarled outward-reaching primary boughs supporting stratified dusk-blossom canopies
    boughs = [
        ((11.4, 10.8, 8.8), (7.6, 8.6, 14.8), (6.2, 7.6, 16.6), 1.05, 0.62),   # NW high bough
        ((12.2, 11.0, 9.2), (15.8, 9.2, 13.8), (17.2, 8.8, 15.2), 1.00, 0.60),  # NE mid-high bough
        ((10.6, 11.2, 7.6), (6.6, 14.2, 11.4), (5.5, 15.2, 12.4), 0.96, 0.56),  # SW low sweeping bough
        ((12.2, 11.2, 8.4), (16.4, 14.4, 11.2), (17.6, 15.4, 12.4), 0.96, 0.56), # SE windswept bough
        ((12.0, 10.8, 9.8), (11.5, 10.6, 15.8), (11.4, 10.6, 18.8), 0.92, 0.55), # Crown stem
    ]
    for p0, p_mid, p1, r0, r1 in boughs:
        _stamp_branch_segment(g, p0, p_mid, r0, (r0 + r1) * 0.52, C_EBONY_BARK_DARK, C_EBONY_BARK_LIT)
        _stamp_branch_segment(g, p_mid, p1, (r0 + r1) * 0.52, r1, C_EBONY_BARK_DARK, C_EBONY_BARK_LIT)

    # 4 primary stratified horizontal-tiered dusk-blossom pads + slender upper crown tuft
    pads = [
        (7.2, 8.2, 16.8, 5.4, 4.8, 2.35, 0.4),    # NW tier
        (16.6, 9.2, 15.4, 5.2, 4.6, 2.25, 1.7),   # NE tier
        (6.4, 14.8, 12.8, 4.9, 4.3, 2.15, 2.9),   # SW lower tier
        (17.0, 15.0, 12.6, 5.0, 4.4, 2.15, 4.1),  # SE lower tier
        (11.6, 10.8, 20.2, 5.2, 4.6, 2.20, 0.9),  # Windswept crown tier
    ]
    for cx, cy, cz, rx, ry, rz, phase in pads:
        for z in range(max(9, int(cz - rz - 1)), min(24, int(cz + rz + 2))):
            for y in range(24):
                for x in range(24):
                    dx = x - cx
                    dy = y - cy
                    dz = z - cz
                    ang = math.atan2(dy, dx)
                    # Gentle scalloped edge so pads feel wind-layered rather than hard ellipses
                    scallop = 1.0 + 0.14 * math.sin(ang * 4.0 + phase) + 0.08 * math.cos(ang * 7.0 - phase * 0.7)
                    # Flatten underside for classic Japanese/dark-fantasy dusk-sakura strata
                    rz_eff = rz * (0.72 if dz < 0 else 1.08)
                    val = (dx / (rx * scallop)) ** 2 + (dy / (ry * scallop)) ** 2 + (dz / rz_eff) ** 2
                    if val <= 1.0:
                        if val > 0.78 and rng.random() < 0.24:
                            continue
                        # Upper-left moonlit blush highlights, twilight rose body, deep plum underside
                        lit_score = (dz / max(0.5, rz)) * 0.95 - (dx / rx) * 0.42 - (dy / ry) * 0.36
                        if lit_score > 0.36:
                            col = C_DUSK_BLUSH_HI if (val < 0.88 or rng.random() > 0.25) else C_DUSK_ROSE_MID
                        elif dz < -0.15 or lit_score < -0.28:
                            col = C_DUSK_PLUM_SHADOW
                        else:
                            col = C_DUSK_ROSE_MID
                        g.set(x, y, z, col, MAT_MATTE)
    return g


def build_prop_pine_tree() -> VoxelGrid:
    """Sculpted Ancient Highland Twilight Cedar with notched serrated drooping conifer boughs."""
    g = VoxelGrid(20, 20, 24)
    # Dark gnarled cedar trunk + subtle root buttresses
    g.fill_cyl(9.5, 9.5, 1.85, 0, 6, C_CEDAR_BARK, MAT_MATTE)
    g.fill_cyl(9.5, 9.5, 1.30, 6, 17, C_CEDAR_BARK, MAT_MATTE)
    g.fill_cyl(9.5, 9.5, 0.85, 17, 21, C_CEDAR_BARK, MAT_MATTE)
    for dx, dy in [(-2, 0), (2, 0), (0, -2), (0, 2)]:
        g.fill_box(9 + dx, 9 + dy, 0, 10 + dx, 10 + dy, 1, C_CEDAR_BARK, MAT_MATTE)

    # 5 notched serrated conifer bough tiers with slight downward frond droop
    tiers = [
        (5, 9, 8.2, 7, 0.0),
        (8, 13, 6.9, 6, 0.58),
        (12, 17, 5.5, 6, 1.12),
        (16, 20, 4.0, 5, 1.65),
        (19, 23, 2.3, 4, 2.15),
    ]
    for z0, z1, r0, lobes, twist in tiers:
        span = max(1, z1 - z0)
        for y in range(20):
            for x in range(20):
                dx = x - 9.5
                dy = y - 9.5
                d = math.hypot(dx, dy)
                ang = math.atan2(dy, dx)
                # Notched serrated star outline with crisp gaps between cedar fronds
                lobe = 0.72 + 0.30 * abs(math.cos(ang * (lobes * 0.5) + twist))
                notch = 0.90 + 0.12 * math.sin(ang * lobes * 2.0 - twist)
                max_r_base = r0 * lobe * notch
                for z in range(z0, z1 + 1):
                    t = (z - z0) / float(span)
                    r_here = max(0.65, max_r_base * (1.0 - t * 0.76))
                    if d <= r_here:
                        # Subtle frond droop at outer tips gives authentic twilight cedar silhouette
                        frac_r = d / max(0.5, max_r_base)
                        dz_drop = 1 if (frac_r > 0.68 and z > z0 and z <= z0 + 2) else 0
                        tz = max(2, z - dz_drop)
                        is_upper_left = (dx < 2.2 and dy < 2.2 and (t > 0.16 or frac_r > 0.54))
                        if tz <= z0 or frac_r < 0.34:
                            col = C_CEDAR_DEEP
                        elif is_upper_left and frac_r > 0.44:
                            col = C_CEDAR_LIGHT
                        else:
                            col = C_CEDAR_MID
                        g.set(x, y, tz, col, MAT_MATTE)
    return g


def build_prop_windsock() -> VoxelGrid:
    """Obsidian & Antique-Gold Sanctuary War Banner Standard with glowing lantern finial & crimson pennant."""
    g = VoxelGrid(18, 12, 22)

    # Carved dark-obsidian & brushed-brass pedestal anchored at x=3..4, y=5..6
    g.fill_box(1, 3, 0, 6, 8, 0, C_BANNER_OBS, MAT_MATTE)
    g.fill_box(2, 4, 1, 5, 7, 1, C_BANNER_OBS, MAT_MATTE)
    for bx, by in [(1, 3), (6, 3), (1, 8), (6, 8)]:
        g.set(bx, by, 0, C_BANNER_BRASS, MAT_METAL)
    g.fill_box(2, 4, 2, 5, 7, 2, C_BANNER_BRASS, MAT_METAL)
    g.fill_box(3, 5, 2, 4, 6, 3, C_BANNER_GOLD, MAT_METAL)

    # Dark steel mast with brushed antique-gold collar rings
    g.fill_box(3, 5, 3, 4, 6, 16, C_BANNER_STEEL, MAT_METAL)
    for rz in (7, 11, 16):
        g.fill_box(3, 5, rz, 4, 6, rz, C_BANNER_GOLD, MAT_METAL)
    # Short gold mounting bracket extending +X toward pennant sleeve
    g.fill_box(4, 5, 16, 5, 6, 16, C_BANNER_GOLD, MAT_METAL)

    # Unobstructed glowing antique-gold spirit lantern finial crowning the standard (z=17..21)
    g.fill_box(2, 4, 17, 5, 7, 17, C_BANNER_BRASS, MAT_METAL)
    g.fill_box(3, 5, 18, 4, 6, 19, C_BANNER_LANTERN, MAT_EMISSIVE)
    g.fill_box(2, 4, 20, 5, 7, 20, C_BANNER_BRASS, MAT_METAL)
    g.fill_box(3, 5, 21, 4, 6, 21, C_BANNER_GOLD, MAT_METAL)

    # Sleek bifurcated/tapered royal crimson silk war-pennant streaming cleanly along +X
    for k in range(12):
        x = 5 + k
        wave_y = math.sin(k * 0.52) * 0.48
        y_main = 5 if wave_y <= 0.12 else 6
        z_top = 16 if k < 4 else (15 if k < 10 else 15)
        z_bot = 9 if k < 3 else (10 if k < 8 else (11 if k < 11 else 10))
        for z in range(z_bot, z_top + 1):
            # Clean bifurcated swallowtail notch at the trailing tip
            if k >= 9 and z in (12, 13):
                continue
            if k == 10 and z == 14:
                continue
            if k == 11 and z in (11, 14):
                continue
            # Sleek antique-gold trim strictly on mast sleeve & top/lower hems (plenty of bold crimson!)
            is_trim = (k == 0) or (z == z_top and k <= 9) or (z == z_bot and k <= 6)
            is_lit_fold = (z >= z_top - 2) and (k % 4 in (1, 2) or k >= 9)
            if is_trim:
                col = C_BANNER_GOLD
                mat = MAT_METAL
            elif is_lit_fold:
                col = C_BANNER_CRIMSON_LIT
                mat = MAT_MATTE
            else:
                col = C_BANNER_CRIMSON_DARK
                mat = MAT_MATTE
            g.set(x, y_main, z, col, mat)
            if k <= 7:
                g.set(x, 6 if y_main == 5 else 5, z, col if is_trim else C_BANNER_CRIMSON_DARK, mat)
    return g


def build_composite_icon(base: VoxelGrid, turret: VoxelGrid, yaw_deg: float = 32.0) -> Image.Image:
    """Merge base + turret into a crisp 128x128 centered nearest-neighbor card icon."""
    sx = max(base.sx, turret.sx)
    sy = max(base.sy, turret.sy)
    sz = base.sz + turret.sz
    comp = VoxelGrid(sx, sy, sz)
    bx0, by0 = (sx - base.sx) // 2, (sy - base.sy) // 2
    tx0, ty0 = (sx - turret.sx) // 2, (sy - turret.sy) // 2
    for z in range(base.sz):
        for y in range(base.sy):
            for x in range(base.sx):
                if base.solid[z, y, x]:
                    comp.set(bx0 + x, by0 + y, z, base.rgb[z, y, x], int(base.mat[z, y, x]))
    for z in range(turret.sz):
        for y in range(turret.sy):
            for x in range(turret.sx):
                if turret.solid[z, y, x]:
                    comp.set(tx0 + x, ty0 + y, base.sz - 1 + z, turret.rgb[z, y, x], int(turret.mat[z, y, x]))
    raw = comp.render_preview(yaw_deg=yaw_deg, z_stretch=1.0, scale=1)
    bbox = raw.getbbox()
    if bbox:
        raw = raw.crop(bbox)
    # Integer nearest-neighbor zoom to fill a crisp 128x128 square!
    zoom = max(1, min(116 // max(1, raw.width), 116 // max(1, raw.height)))
    scaled = raw.resize((raw.width * zoom, raw.height * zoom), Image.Resampling.NEAREST)
    out = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
    out.paste(scaled, ((128 - scaled.width) // 2, (128 - scaled.height) // 2), scaled)
    return out


def build_bayer_spell_card(kind: str) -> Image.Image:
    """Render a crisp 64x36 pixel-art spell vignette using world-locked 4x4 Bayer dithering
    and @BeyondTheBoxCN's V = m/(1 + 0.68*m) warm honey-gold firelight compression, scaled 4x nearest."""
    w, h = 64, 36
    bayer4 = np.array([
        [0, 8, 2, 10],
        [12, 4, 14, 6],
        [3, 11, 1, 9],
        [15, 7, 13, 5],
    ], dtype=np.float32) / 16.0

    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    b_val = bayer4[yy.astype(np.int32) % 4, xx.astype(np.int32) % 4]
    cx, cy = w * 0.5, h * 0.52
    img = np.zeros((h, w, 3), dtype=np.float32)

    if kind == "magma":
        # Highland emerald meadow lit by sweeping honey-gold magma fissure (exact V=m/(1+0.68m)!)
        grass_dark = np.array([26.0, 62.0, 44.0])
        grass_mid = np.array([58.0, 118.0, 62.0])
        honey_gold = np.array([255.0, 214.0, 96.0])
        magma_core = np.array([255.0, 96.0, 28.0])
        hot_white = np.array([255.0, 244.0, 178.0])
        # Diagonal fiery fissure across center
        dist = np.abs((yy - cy) - (xx - cx) * 0.28 + np.sin(xx * 0.25) * 2.2)
        m = np.clip(9.0 / (dist + 1.2), 0.0, 6.0)
        v = m / (1.0 + 0.68 * m)
        dither = (v > b_val * 0.95).astype(np.float32)
        cluster = ((np.floor(xx / 3.0) + np.floor(yy / 2.0)) % 2 == 0).astype(np.float32)
        base = grass_dark * (1.0 - cluster[:, :, None]) + grass_mid * cluster[:, :, None]
        img = base * (1.0 - dither[:, :, None] * 0.85) + honey_gold * (dither[:, :, None] * 0.92)
        core_mask = dist < 3.4
        hot_mask = dist < 1.6
        img[core_mask] = magma_core
        img[hot_mask] = hot_white
        # Flying pixel sparks
        for sx, sy in [(14, 9), (24, 26), (42, 8), (50, 24), (32, 6), (18, 22), (46, 13)]:
            img[sy:sy + 2, sx:sx + 2] = hot_white
    elif kind == "surge":
        # Mountain stream & brass sliding tectonic rail chevron with Kajiya-Kay cyan ripples!
        deep = np.array([18.0, 44.0, 62.0])
        teal = np.array([38.0, 188.0, 198.0])
        cyan = np.array([156.0, 246.0, 255.0])
        brass = np.array([214.0, 162.0, 62.0])
        brass_hi = np.array([250.0, 222.0, 130.0])
        d_rad = np.hypot((xx - cx) * 0.65, (yy - cy) * 1.15)
        wave = 0.5 + 0.5 * np.sin(d_rad * 0.9 - 0.8)
        band = (wave * np.exp(-d_rad * 0.045) > b_val * 0.62).astype(np.float32)
        img = deep * (1.0 - band[:, :, None]) + teal * band[:, :, None]
        # Twin sliding brass tectonic rail arrows pointing <->
        for y in range(12, 24):
            for x in range(8, 56):
                dy = abs(y - 17.5)
                if (x < 24 and (x - 8) >= dy * 1.6 and (x - 8) <= dy * 1.6 + 5) or \
                   (x > 40 and (55 - x) >= dy * 1.6 and (55 - x) <= dy * 1.6 + 5) or \
                   (dy <= 2.2 and 16 <= x <= 48):
                    img[y, x] = brass_hi if y < 17 else brass
        # Central energy diamond
        d_dia = np.abs(xx - cx) + np.abs(yy - cy)
        img[d_dia < 6.5] = teal
        img[d_dia < 3.5] = cyan
    elif kind == "overclock":
        # Golden Faultline Triad x3.0 Resonance (3 elemental nodes snapped in triangle + golden Bayer halo!)
        bg = np.array([22.0, 28.0, 40.0])
        gold = np.array([255.0, 182.0, 46.0])
        gold_hot = np.array([255.0, 246.0, 186.0])
        r = np.hypot(xx - cx, yy - cy)
        m = np.clip(14.0 / (r + 1.5), 0.0, 6.0)
        v = m / (1.0 + 0.68 * m)
        halo = (v > b_val * 0.92).astype(np.float32)
        img = bg * (1.0 - halo[:, :, None]) + gold * halo[:, :, None]
        # Triangle arcs between 3 distinct elemental vertices (Pyro, Volt, Cryo)
        nodes = [(cx, 7.0, C_PYRO_CORE), (16.0, 28.0, C_VOLT_CORE), (48.0, 28.0, C_CRYO_CORE)]
        for i in range(3):
            x0, y0, _ = nodes[i]
            x1, y1, _ = nodes[(i + 1) % 3]
            for s in range(40):
                t = s / 39.0
                px = int(round(x0 + (x1 - x0) * t))
                py = int(round(y0 + (y1 - y0) * t + math.sin(t * math.pi * 4.0) * 1.1))
                if 1 <= px < w - 1 and 1 <= py < h - 1:
                    img[py - 1:py + 2, px - 1:px + 2] = gold_hot
        for nx, ny, ncol in nodes:
            dn = np.hypot(xx - nx, yy - ny)
            img[dn < 5.0] = np.array(ncol, dtype=np.float32)
            img[dn < 2.2] = gold_hot
        img[r < 4.2] = gold_hot
    else:
        # Cryo glacial mountain frost burst with stepped concentric ice crystal facets
        bg = np.array([18.0, 34.0, 56.0])
        ice_mid = np.array([92.0, 188.0, 255.0])
        ice_hi = np.array([228.0, 248.0, 255.0])
        r = np.hypot((xx - cx) * 0.85, yy - cy)
        ang = np.arctan2(yy - cy, xx - cx)
        star = np.abs(np.cos(ang * 3.0)) * 5.0
        val = np.clip((18.0 + star - r) / 16.0, 0.0, 1.0)
        lit = (val > b_val * 0.88).astype(np.float32)
        img = bg * (1.0 - lit[:, :, None]) + ice_mid * lit[:, :, None]
        core = (np.abs(xx - cx) + np.abs(yy - cy)) < 7.5
        img[core] = ice_hi
        # Crisp 6-spoke frost rays
        for k in range(6):
            a = k * math.pi / 3.0
            for rad in range(3, 16):
                px = int(round(cx + math.cos(a) * rad))
                py = int(round(cy + math.sin(a) * rad * 0.85))
                if 0 <= px < w and 0 <= py < h:
                    img[py, px] = ice_hi

    im = Image.fromarray(np.clip(img, 0, 255).astype(np.uint8), "RGB")
    return im.resize((w * 4, h * 4), Image.Resampling.NEAREST)


def main() -> None:
    parser = argparse.ArgumentParser(description="SHIFTWARD voxel slice-stack compiler")
    parser.add_argument(
        "--props-only",
        action="store_true",
        help="Rebuild and update ONLY prop_sakura_tree, prop_pine_tree, and prop_windsock.",
    )
    args = parser.parse_args()

    prop_builders = {
        "prop_sakura_tree": build_prop_sakura_tree,
        "prop_pine_tree": build_prop_pine_tree,
        "prop_windsock": build_prop_windsock,
    }

    if args.props_only:
        manifest_path = os.path.join(OUT_DIR, "voxel_manifest.json")
        with open(manifest_path, "r", encoding="utf-8") as f:
            manifest = json.load(f)
        total_voxels = 0
        for name, fn in prop_builders.items():
            g = fn()
            meta = g.export_slice_strips(name)
            manifest[name] = meta
            total_voxels += meta["voxels"]
            print(f"  [VOXEL] {name:<22} | {meta['sx']}x{meta['sy']}x{meta['sz']} | {meta['voxels']:5d} voxels")
        with open(manifest_path, "w", encoding="utf-8") as f:
            json.dump(manifest, f, indent=2)
        print(f"[DONE] Rebuilt {len(prop_builders)} perimeter prop models ({total_voxels:,} voxels total) -> {manifest_path}")
        return

    builders = {
        "tower_T01_base": build_tower_pyro_base,
        "tower_T01_turret": build_tower_pyro_turret,
        "tower_T04_base": build_tower_volt_base,
        "tower_T04_turret": build_tower_volt_turret,
        "tower_T07_base": build_tower_cryo_base,
        "tower_T07_turret": build_tower_cryo_turret,
        "tower_T10_base": build_tower_kinetic_base,
        "tower_T10_turret": build_tower_kinetic_turret,
        "enemy_crawler": build_enemy_crawler,
        "enemy_sprinter": build_enemy_sprinter,
        "enemy_golem": build_enemy_golem,
        "enemy_anchor_brute": build_enemy_boss_anchor_brute,
        "landmark_core": build_landmark_core,
        "landmark_anchor": build_landmark_anchor,
        **prop_builders,
    }

    grids = {}
    manifest = {}
    total_voxels = 0
    for name, fn in builders.items():
        g = fn()
        grids[name] = g
        meta = g.export_slice_strips(name)
        manifest[name] = meta
        total_voxels += meta["voxels"]
        print(f"  [VOXEL] {name:<22} | {meta['sx']}x{meta['sy']}x{meta['sz']} | {meta['voxels']:5d} voxels")

    with open(os.path.join(OUT_DIR, "voxel_manifest.json"), "w", encoding="utf-8") as f:
        json.dump(manifest, f, indent=2)

    # Save crisp voxel-rendered tower icons + Bayer-dithered pixel spell cards (100% cohesive pixel art!)
    tower_icons = [
        ("icon_T01.png", build_composite_icon(grids["tower_T01_base"], grids["tower_T01_turret"], 35.0)),
        ("icon_T04.png", build_composite_icon(grids["tower_T04_base"], grids["tower_T04_turret"], 25.0)),
        ("icon_T07.png", build_composite_icon(grids["tower_T07_base"], grids["tower_T07_turret"], 30.0)),
        ("icon_T10.png", build_composite_icon(grids["tower_T10_base"], grids["tower_T10_turret"], 35.0)),
        ("card_magma.png", build_bayer_spell_card("magma")),
        ("card_surge.png", build_bayer_spell_card("surge")),
        ("card_overclock.png", build_bayer_spell_card("overclock")),
        ("card_cryo.png", build_bayer_spell_card("cryo")),
    ]
    for fn, im in tower_icons:
        im.save(os.path.join(ICON_DIR, fn))

    # Build a crisp Contact Sheet showing all models + 2.15x Vertical Layer Explode + Bayer Spell Cards!
    previews = [
        ("T01 Ember Ballista", build_composite_icon(grids["tower_T01_base"], grids["tower_T01_turret"], 35.0)),
        ("T04 Arc Pylon", build_composite_icon(grids["tower_T04_base"], grids["tower_T04_turret"], 25.0)),
        ("T07 Frost Spire", build_composite_icon(grids["tower_T07_base"], grids["tower_T07_turret"], 30.0)),
        ("T10 Stone Trebuchet", build_composite_icon(grids["tower_T10_base"], grids["tower_T10_turret"], 35.0)),
        ("T01 2.15x SLICES!", grids["tower_T01_turret"].render_preview(35.0, z_stretch=2.15, scale=3)),
        ("Crawler", grids["enemy_crawler"].render_preview(35.0, 1.0, 3)),
        ("Sprinter", grids["enemy_sprinter"].render_preview(35.0, 1.0, 3)),
        ("Ironclad Golem", grids["enemy_golem"].render_preview(35.0, 1.0, 3)),
        ("BOSS Anchor Brute", grids["enemy_anchor_brute"].render_preview(35.0, 1.0, 2)),
        ("BOSS 2.15x SLICES!", grids["enemy_anchor_brute"].render_preview(35.0, z_stretch=2.15, scale=2)),
        ("Core Citadel", grids["landmark_core"].render_preview(25.0, 1.0, 3)),
        ("Anchor Pillar", grids["landmark_anchor"].render_preview(25.0, 1.0, 3)),
        ("Sakura Tree", grids["prop_sakura_tree"].render_preview(20.0, 1.0, 3)),
        ("Highland Pine", grids["prop_pine_tree"].render_preview(20.0, 1.0, 3)),
        ("Windsock", grids["prop_windsock"].render_preview(15.0, 1.0, 3)),
        ("Card: Magma Bayer", build_bayer_spell_card("magma").convert("RGBA")),
        ("Card: Surge Ripple", build_bayer_spell_card("surge").convert("RGBA")),
        ("Card: Overclock x3", build_bayer_spell_card("overclock").convert("RGBA")),
        ("Card: Cryo Frost", build_bayer_spell_card("cryo").convert("RGBA")),
        ("Core 2.15x SLICES!", grids["landmark_core"].render_preview(25.0, z_stretch=2.15, scale=2)),
    ]

    cols, cell_w, cell_h = 5, 196, 196
    rows = math.ceil(len(previews) / cols)
    sheet = Image.new("RGB", (cols * cell_w, rows * cell_h), (24, 34, 30))
    draw = ImageDraw.Draw(sheet)
    for idx, (label, im) in enumerate(previews):
        r, c = divmod(idx, cols)
        x0, y0 = c * cell_w, r * cell_h
        # Checkerboard dark meadow cell
        draw.rectangle([x0 + 4, y0 + 4, x0 + cell_w - 4, y0 + cell_h - 4], fill=(32, 46, 38), outline=(72, 96, 78))
        im_fit = im.copy()
        im_fit.thumbnail((cell_w - 20, cell_h - 36), Image.Resampling.NEAREST)
        px = x0 + (cell_w - im_fit.width) // 2
        py = y0 + (cell_h - 24 - im_fit.height) // 2
        sheet.paste(im_fit, (px, py), im_fit)
        draw.text((x0 + 12, y0 + cell_h - 22), label, fill=(244, 232, 192))

    sheet_path = os.path.join(MEDIA_DIR, "voxel_stacks_contact_sheet.png")
    sheet.save(sheet_path)
    print(f"[DONE] Compiled {len(builders)} articulated voxel models ({total_voxels:,} voxels total) -> {sheet_path}")


if __name__ == "__main__":
    main()
