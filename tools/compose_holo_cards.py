#!/usr/bin/env python3
"""
SHIFTWARD v0.4 — AAA Holo TCG Card Compositor (L07, L09–L12)
Extracts the pixel-locked (50,104,781,1142) Nano Banana 3 obsidian-and-gold
filigree TCG frame, element inlays, hexagonal cost gems, and metallic/prism
rarity stamps from the 7 native master cards (L01–L06, L08), then composites
the remaining high-resolution Nano Banana 3 Legend artworks (L07, L09–L12)
with calibrated G-Buffer depth/mask 3D break-frame pop-out, normal-mapped
GGX specular + holographic foil sheen, and 4x supersampled metallic serif
typography.
"""
from __future__ import annotations

import math
import os
import random
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(r"d:\gamstu\shiftward")
HOLO_DIR = ROOT / "media" / "holo_cards"
REFS_DIR = ROOT / "assets" / "art" / "legends" / "refs"
GBUF_DIR = ROOT / "assets" / "art" / "legends" / "gbuffer"

W, H = 832, 1248

FONT_SERIF_REG = r"C:\Windows\Fonts\pala.ttf"
FONT_SERIF_BOLD = r"C:\Windows\Fonts\palab.ttf"
FONT_CONSTAN = r"C:\Windows\Fonts\constan.ttf"
FONT_CONSTAN_B = r"C:\Windows\Fonts\constanb.ttf"

MASTER_CARDS = {
    "L01": HOLO_DIR / "L01_ignisia_holo_card.png",
    "L02": HOLO_DIR / "L02_voltair_holo_card.png",
    "L03": HOLO_DIR / "L03_glacielle_holo_card.png",
    "L04": HOLO_DIR / "L04_kronos_holo_card.png",
    "L05": HOLO_DIR / "L05_orrik_holo_card.png",
    "L06": HOLO_DIR / "L06_vespera_holo_card.png",
    "L08": HOLO_DIR / "L08_sylvara_holo_card.png",
}

ELEMENT_INFO = {
    "PYRO":    {"donor": "L01", "rgb": (255, 90, 31),  "pill_bg": (58, 20, 14),  "target_hue": 0.045},
    "VOLT":    {"donor": "L02", "rgb": (0, 240, 255),  "pill_bg": (12, 46, 56),  "target_hue": 0.515},
    "CRYO":    {"donor": "L03", "rgb": (110, 193, 255),"pill_bg": (16, 40, 66),  "target_hue": 0.575},
    "KINETIC": {"donor": "L04", "rgb": (244, 196, 48), "pill_bg": (54, 42, 16),  "target_hue": 0.125},
    "CORRODE": {"donor": "L08", "rgb": (122, 229, 130),"pill_bg": (16, 52, 30),  "target_hue": 0.365},
    "AETHER":  {"donor": "L06", "rgb": (157, 78, 221), "pill_bg": (42, 20, 64),  "target_hue": 0.775},
}

TARGETS = [
    {
        "id": "L07",
        "filename": "L07_malakor_holo_card.png",
        "ref": "L07_malakor_ref.png",
        "cost": "1",
        "name": "MALAKOR",
        "subtitle": "BLIGHT ALCHEMIST",
        "rarity": "SR",
        "element": "CORRODE",
        "slot": "HIGH",
        "stats": [("ATK", "130"), ("DEF", "100")],
        "shift": "SHIFT: ROW",
        "serial": "007/012",
        # Framing of 832x1248 ref inside card: (scale, dx, dy)
        "scale": 0.90,
        "dx": 22,
        "dy": 55,
        # Break-frame depth threshold & allowed zones
        "bf_depth_thr": 152,
        "bf_left": True,
        "bf_right": True,
        "bf_bottom_bevel": True,
        "seed": 707,
    },
    {
        "id": "L09",
        "filename": "L09_pyroclast_holo_card.png",
        "ref": "L09_pyroclast_ref.png",
        "cost": "2",
        "name": "PYROCLAST",
        "subtitle": "FORGE TITAN",
        "rarity": "SSR",
        "element": "PYRO",
        "slot": "PATH",
        "stats": [("ATK", "240"), ("DEF", "340"), ("BLK", "3")],
        "shift": "SHIFT: ROW",
        "serial": "009/012",
        "scale": 0.91,
        "dx": 8,
        "dy": 85,
        "bf_depth_thr": 170,
        "bf_left": True,
        "bf_right": True,
        "bf_bottom_bevel": True,
        "seed": 909,
    },
    {
        "id": "L10",
        "filename": "L10_nyxara_holo_card.png",
        "ref": "L10_nyxara_ref.png",
        "cost": "2",
        "name": "NYXARA",
        "subtitle": "TEMPEST BLADE",
        "rarity": "SR",
        "element": "VOLT",
        "slot": "PATH",
        "stats": [("ATK", "260"), ("DEF", "190"), ("BLK", "1")],
        "shift": "SHIFT: ROW",
        "serial": "010/012",
        "scale": 0.91,
        "dx": 0,
        "dy": 80,
        "bf_depth_thr": 155,
        "bf_left": True,
        "bf_right": True,
        "bf_bottom_bevel": True,
        "seed": 1010,
    },
    {
        "id": "L11",
        "filename": "L11_aurelion_holo_card.png",
        "ref": "L11_aurelion_ref.png",
        "cost": "1",
        "name": "AURELION",
        "subtitle": "PRISM CANTOR",
        "rarity": "SR",
        "element": "AETHER",
        "slot": "HIGH",
        "stats": [("ATK", "95"), ("DEF", "140")],
        "shift": "SHIFT: 2X2",
        "serial": "011/012",
        "scale": 0.92,
        "dx": -4,
        "dy": 75,
        "bf_depth_thr": 165,
        "bf_left": True,
        "bf_right": True,
        "bf_bottom_bevel": True,
        "seed": 1111,
    },
    {
        "id": "L12",
        "filename": "L12_boreas_holo_card.png",
        "ref": "L12_boreas_ref.png",
        "cost": "2",
        "name": "BOREAS",
        "subtitle": "GLACIER KNIGHT",
        "rarity": "SSR",
        "element": "CRYO",
        "slot": "PATH",
        "stats": [("ATK", "170"), ("DEF", "380"), ("BLK", "3")],
        "shift": "SHIFT: 2X2",
        "serial": "012/012",
        "scale": 0.92,
        "dx": -14,
        "dy": 58,
        "bf_depth_thr": 162,
        "bf_left": True,
        "bf_right": True,
        "bf_bottom_bevel": True,
        "seed": 1212,
    },
]


def rgb_to_hsv_np(rgb: np.ndarray) -> np.ndarray:
    """rgb in [0,1], shape (..., 3) -> hsv in [0,1]."""
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    maxc = np.maximum(np.maximum(r, g), b)
    minc = np.minimum(np.minimum(r, g), b)
    v = maxc
    deltac = maxc - minc
    s = np.where(maxc > 1e-6, deltac / np.maximum(maxc, 1e-6), 0.0)
    h = np.zeros_like(maxc)
    mask = deltac > 1e-6
    rc = np.where(mask, (maxc - r) / np.maximum(deltac, 1e-6), 0.0)
    gc = np.where(mask, (maxc - g) / np.maximum(deltac, 1e-6), 0.0)
    bc = np.where(mask, (maxc - b) / np.maximum(deltac, 1e-6), 0.0)
    h = np.where(r == maxc, bc - gc, np.where(g == maxc, 2.0 + rc - bc, 4.0 + gc - rc))
    h = (h / 6.0) % 1.0
    h = np.where(mask, h, 0.0)
    return np.stack([h, s, v], axis=-1)


def hsv_to_rgb_np(hsv: np.ndarray) -> np.ndarray:
    h, s, v = hsv[..., 0], hsv[..., 1], hsv[..., 2]
    i = np.floor(h * 6.0).astype(np.int32)
    f = (h * 6.0) - i
    p = v * (1.0 - s)
    q = v * (1.0 - s * f)
    t = v * (1.0 - s * (1.0 - f))
    i = i % 6
    out = np.zeros(hsv.shape, dtype=np.float32)
    out = np.where((i == 0)[..., None], np.stack([v, t, p], axis=-1), out)
    out = np.where((i == 1)[..., None], np.stack([q, v, p], axis=-1), out)
    out = np.where((i == 2)[..., None], np.stack([p, v, t], axis=-1), out)
    out = np.where((i == 3)[..., None], np.stack([p, q, v], axis=-1), out)
    out = np.where((i == 4)[..., None], np.stack([t, p, v], axis=-1), out)
    out = np.where((i == 5)[..., None], np.stack([v, p, q], axis=-1), out)
    return out


def make_poly_mask(poly: list[tuple[float, float]], scale: int = 4) -> np.ndarray:
    """Anti-aliased float32 [0,1] mask of polygon at WxH."""
    im = Image.new("L", (W * scale, H * scale), 0)
    d = ImageDraw.Draw(im)
    d.polygon([(x * scale, y * scale) for x, y in poly], fill=255)
    im = im.resize((W, H), Image.Resampling.LANCZOS)
    return np.array(im, dtype=np.float32) / 255.0


def build_frame_masks() -> dict[str, np.ndarray]:
    """Exact polygon masks matching the pixel-locked (50,104,781,1142) master cards."""
    # Inner artwork window (behind header, bottom stat bar, inside outer gold borders)
    inner_rect = make_poly_mask([(95, 163), (737, 163), (737, 1098), (95, 1098)])

    # Header glass interior (inside the gold beveled header bar, right of hex gem)
    header_glass = make_poly_mask([
        (194, 173), (703, 173), (727, 210), (703, 248), (194, 248)
    ])
    header_outer = make_poly_mask([
        (190, 164), (708, 164), (738, 210), (708, 255), (190, 255)
    ])
    header_bevel = np.clip(header_outer - header_glass, 0.0, 1.0)

    # Bottom stat plate interior (inside the gold beveled bottom trapezoid)
    bottom_glass = make_poly_mask([
        (129, 1003), (703, 1003), (729, 1044), (699, 1090), (133, 1090), (103, 1044)
    ])
    bottom_outer = make_poly_mask([
        (124, 993), (708, 993), (739, 1044), (704, 1099), (128, 1099), (93, 1044)
    ])
    bottom_bevel = np.clip(bottom_outer - bottom_glass, 0.0, 1.0)

    # Hexagonal Cost Gem polygon (outer gold bevel around x=149, y=208)
    hex_gem = make_poly_mask([
        (149, 146), (201, 177), (201, 240), (149, 271), (97, 240), (97, 177)
    ])
    # Inner crystal area of hex gem (for hue-remapping only the crystal facets, NOT gold rim!)
    hex_crystal = make_poly_mask([
        (149, 162), (188, 185), (188, 232), (149, 255), (110, 232), (110, 185)
    ])

    # Outer frame mask (everything outside inner_rect, PLUS header_bevel, bottom_bevel, hex_gem)
    outer_frame = np.clip(1.0 - inner_rect, 0.0, 1.0)

    # Glowing elemental inlay zones on the outer frame
    inlay_mask = np.zeros((H, W), dtype=np.float32)
    # Top glowing horizontal bar + top center diamond
    inlay_mask[115:155, 195:640] = 1.0
    # Left glowing vertical channel + left center diamond
    inlay_mask[270:980, 68:95] = 1.0
    # Right glowing vertical channel + right center diamond
    inlay_mask[270:980, 736:764] = 1.0
    # Soft feather
    inlay_mask = np.array(
        Image.fromarray((inlay_mask * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(2.5)),
        dtype=np.float32,
    ) / 255.0

    return {
        "inner_rect": inner_rect,
        "header_glass": header_glass,
        "header_bevel": header_bevel,
        "bottom_glass": bottom_glass,
        "bottom_bevel": bottom_bevel,
        "hex_gem": hex_gem,
        "hex_crystal": hex_crystal,
        "outer_frame": outer_frame,
        "inlay_mask": inlay_mask,
    }


def extract_clean_element_frame(
    masters: dict[str, np.ndarray],
    median_frame: np.ndarray,
    element: str,
    masks: dict[str, np.ndarray],
) -> np.ndarray:
    """Build a spotless 832x1248 frame tinted with the exact element's glowing inlays."""
    donor_id = ELEMENT_INFO[element]["donor"]
    donor = masters[donor_id].astype(np.float32)
    med = median_frame.astype(np.float32)

    # Start from the spotless median metal/filigree/rainbow-bezel frame
    out = med.copy()

    # On the glowing inlay channels, recolor high-brightness/chroma pixels to match the donor element!
    # We also guard against donor break-frame intrusions by comparing donor vs median brightness:
    # only accept donor pixels whose luminance is close to the median inlay channel or use target hue.
    el_rgb = np.array(ELEMENT_INFO[element]["rgb"], dtype=np.float32) / 255.0
    med_hsv = rgb_to_hsv_np(med / 255.0)
    don_hsv = rgb_to_hsv_np(donor / 255.0)

    # Identify glowing inlay pixels in median: inside inlay_mask, bright & cool/neutral highlight (not gold!)
    # In the median of 7 cards (red/cyan/blue/gold/gold/violet/green), the glowing inlay bars average
    # to desaturated bright silver-cyan (low saturation, high value V > 0.42), whereas antique gold filigree
    # stays warm yellow-orange (hue ~ 0.08..0.14, sat > 0.25).
    is_gold = (med_hsv[..., 0] >= 0.06) & (med_hsv[..., 0] <= 0.16) & (med_hsv[..., 1] > 0.28)
    inlay_glow = masks["inlay_mask"] * np.clip((med_hsv[..., 2] - 0.36) / 0.42, 0.0, 1.0) * (~is_gold).astype(np.float32)

    # Boost element glow cleanly along those channels while keeping bright white hot cores!
    target_hsv = med_hsv.copy()
    target_hsv[..., 0] = ELEMENT_INFO[element]["target_hue"]
    # Hot core stays bright near-white; mid-glow saturates richly in element hue
    core_whiteness = np.clip((med_hsv[..., 2] - 0.78) / 0.22, 0.0, 1.0)
    target_hsv[..., 1] = np.clip(0.82 * (1.0 - 0.55 * core_whiteness), 0.18, 0.92)
    target_hsv[..., 2] = np.clip(med_hsv[..., 2] * 1.12, 0.0, 1.0)
    tinted = hsv_to_rgb_np(target_hsv) * 255.0

    # Also add subtle ambient element bloom around the diamond gems and inlay bars
    out = out * (1.0 - inlay_glow[..., None]) + tinted * inlay_glow[..., None]

    # Blend clean top bar (y < 163) directly from donor where donor has no overlap (L01,L02,L03,L06,L08 are spotless at y<163!)
    top_blend = np.zeros((H, W), dtype=np.float32)
    top_blend[112:163, 190:645] = 1.0
    top_blend = np.array(
        Image.fromarray((top_blend * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(2.0)),
        dtype=np.float32,
    ) / 255.0
    out = out * (1.0 - top_blend[..., None]) + donor * top_blend[..., None]

    return np.clip(out, 0, 255).astype(np.uint8)


def extract_cost_gem(
    masters: dict[str, np.ndarray],
    cost: str,
    element: str,
    masks: dict[str, np.ndarray],
) -> tuple[np.ndarray, np.ndarray]:
    """Return (gem_rgb, gem_alpha) for the exact hexagonal cost gem."""
    # Exact untouched donors where both cost & element already exist!
    exact_map = {
        ("1", "PYRO"): "L01",
        ("1", "VOLT"): "L02",
        ("1", "CRYO"): "L03",
        ("1", "KINETIC"): "L05",
        ("1", "CORRODE"): "L08",
        ("2", "KINETIC"): "L04",
        ("2", "AETHER"): "L06",
    }
    if (cost, element) in exact_map:
        src = masters[exact_map[(cost, element)]].copy()
        return src, masks["hex_gem"]

    # Otherwise take the cleanest crystal gem with matching numeral and recolor ALL crystal facets cleanly!
    # Use L04 KRONOS-IX for "2" (zero purple cast!) and L03 GLACIELLE for "1"
    donor_id = "L04" if cost == "2" else "L03"
    src = masters[donor_id].astype(np.float32)
    hsv = rgb_to_hsv_np(src / 255.0)

    in_crys = masks["hex_crystal"]
    # Build exact inner crystal facet mask by excluding ONLY the bright metallic numeral ("1"/"2") in the center
    # Create a tight center oval around the numeral (center x=149, y=208) where bright low-sat metallic glyph sits
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    num_dist = ((xx - 149.0) / 24.0) ** 2 + ((yy - 207.0) / 31.0) ** 2
    in_num_zone = np.clip(1.0 - np.clip((num_dist - 0.85) / 0.45, 0.0, 1.0), 0.0, 1.0)
    # Bright metallic numeral pixels have high brightness & low saturation
    is_numeral = in_num_zone * np.clip((hsv[..., 2] - 0.62) / 0.20, 0.0, 1.0) * np.clip((0.38 - hsv[..., 1]) / 0.22, 0.0, 1.0)
    # Also preserve thin dark drop-shadow directly behind numeral edge for crisp contrast
    shift_w = np.clip(in_crys * (1.0 - is_numeral), 0.0, 1.0)
    shift_w = np.array(
        Image.fromarray((shift_w * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.0)),
        dtype=np.float32,
    ) / 255.0 * in_crys

    new_hsv = hsv.copy()
    target_h = ELEMENT_INFO[element]["target_hue"]
    base_h = 0.11 if donor_id == "L04" else 0.57
    delta_h = (hsv[..., 0] - base_h + 0.5) % 1.0 - 0.5
    new_hsv[..., 0] = (target_h + delta_h * 0.35) % 1.0
    if element == "PYRO":
        new_hsv[..., 1] = np.clip(hsv[..., 1] * 1.25 + 0.15, 0.0, 0.98)
        new_hsv[..., 2] = np.clip(hsv[..., 2] * 0.96, 0.0, 1.0)
    elif element == "VOLT":
        new_hsv[..., 1] = np.clip(hsv[..., 1] * 1.18 + 0.12, 0.0, 0.95)
        new_hsv[..., 2] = np.clip(hsv[..., 2] * 1.04, 0.0, 1.0)
    elif element == "CRYO":
        new_hsv[..., 1] = np.clip(hsv[..., 1] * 1.10 + 0.10, 0.0, 0.92)
        new_hsv[..., 2] = np.clip(hsv[..., 2] * 1.04, 0.0, 1.0)
    else:
        new_hsv[..., 1] = np.clip(hsv[..., 1] * 1.15 + 0.08, 0.0, 0.95)
    recolored = hsv_to_rgb_np(new_hsv) * 255.0

    out = src * (1.0 - shift_w[..., None]) + recolored * shift_w[..., None]
    return np.clip(out, 0, 255).astype(np.uint8), masks["hex_gem"]


def extract_rarity_stamp(masters: dict[str, np.ndarray], rarity: str) -> tuple[np.ndarray, np.ndarray, tuple[int, int]]:
    """Extract real metallic/prism R / SR / SSR stamp from donor with clean background-lifted alpha."""
    if rarity == "SSR":
        donor = masters["L06"]
        x0, y0, x1, y1 = 602, 180, 706, 240
    elif rarity == "SR":
        donor = masters["L04"]
        x0, y0, x1, y1 = 632, 180, 706, 240
    else:
        donor = masters["L01"]
        x0, y0, x1, y1 = 656, 180, 706, 240

    patch = donor[y0:y1, x0:x1].astype(np.float32)
    # Background around stamp inside dark header is very dark slate (~28..48 luminance)
    # Estimate smooth local background from top/bottom border rows of patch
    bg = np.median(np.concatenate([patch[:5, :, :], patch[-5:, :, :]], axis=0), axis=(0, 1))
    diff = np.linalg.norm(patch - bg[None, None, :], axis=2)
    # Clean crisp alpha for bright metallic glyph + subtle outer glow
    alpha = np.clip((diff - 26.0) / 42.0, 0.0, 1.0)
    # Suppress tiny specks far from letter core
    alpha_im = Image.fromarray((alpha * 255).astype(np.uint8))
    alpha_clean = np.array(alpha_im.filter(ImageFilter.GaussianBlur(0.5)), dtype=np.float32) / 255.0
    alpha = np.clip(np.where(alpha > 0.12, alpha, alpha_clean * 0.5), 0.0, 1.0)
    return patch.astype(np.uint8), alpha, (x0, y0)


def render_metallic_text(
    text: str,
    font_path: str,
    font_size: int,
    top_rgb=(255, 248, 228),
    mid_rgb=(238, 212, 162),
    bot_rgb=(190, 152, 92),
    tracking: float = 0.0,
    scale: int = 4,
) -> Image.Image:
    """Render 4x supersampled metallic gold-ivory serif text with crisp dark drop shadow."""
    font = ImageFont.truetype(font_path, font_size * scale)
    # Measure with custom tracking
    advances = []
    bboxes = []
    for ch in text:
        bb = font.getbbox(ch)
        w_ch = font.getlength(ch)
        advances.append(w_ch + tracking * scale)
        bboxes.append(bb)

    total_w = int(math.ceil(sum(advances))) + 24 * scale
    ascent, descent = font.getmetrics()
    total_h = (ascent + descent) + 16 * scale

    mask = Image.new("L", (total_w, total_h), 0)
    d = ImageDraw.Draw(mask)
    cx = 10 * scale
    cy = 6 * scale
    for ch, adv in zip(text, advances):
        d.text((cx, cy), ch, font=font, fill=255)
        cx += adv

    # Tight vertical bounds of actual glyph ink so metallic gradient maps accurately to cap height
    m_arr = np.array(mask, dtype=np.float32) / 255.0
    ys, xs = np.where(m_arr > 0.05)
    if len(ys) == 0:
        return Image.new("RGBA", (10, 10), (0, 0, 0, 0))
    y_min, y_max = int(ys.min()), int(ys.max())
    x_min, x_max = int(xs.min()), int(xs.max())

    # Build metallic vertical gradient across glyph height
    grad = np.zeros((total_h, total_w, 3), dtype=np.float32)
    t = np.clip((np.arange(total_h, dtype=np.float32) - y_min) / max(1.0, float(y_max - y_min)), 0.0, 1.0)
    top_c = np.array(top_rgb, dtype=np.float32)
    mid_c = np.array(mid_rgb, dtype=np.float32)
    bot_c = np.array(bot_rgb, dtype=np.float32)
    c_row = np.where(
        t[:, None] < 0.55,
        top_c[None, :] * (1.0 - t[:, None] / 0.55) + mid_c[None, :] * (t[:, None] / 0.55),
        mid_c[None, :] * (1.0 - (t[:, None] - 0.55) / 0.45) + bot_c[None, :] * ((t[:, None] - 0.55) / 0.45),
    )
    grad[:, :, :] = c_row[:, None, :]

    # Crisp dark embossed drop shadow offset by (+1.5, +2.0) px
    sh_mask = Image.new("L", (total_w, total_h), 0)
    sh_mask.paste(mask, (int(1.6 * scale), int(2.2 * scale)))
    sh_mask = sh_mask.filter(ImageFilter.GaussianBlur(1.4 * scale))
    sh_arr = (np.array(sh_mask, dtype=np.float32) / 255.0) * 0.85

    # Composite text over shadow in RGBA at 4x
    out_a = np.clip(m_arr + sh_arr * (1.0 - m_arr), 0.0, 1.0)
    out_rgb = np.where(
        out_a[..., None] > 1e-5,
        (grad * m_arr[..., None] + 6.0 * sh_arr[..., None] * (1.0 - m_arr[..., None])) / np.maximum(out_a[..., None], 1e-5),
        0.0,
    )
    rgba_hi = np.dstack([np.clip(out_rgb, 0, 255), np.clip(out_a * 255.0, 0, 255)]).astype(np.uint8)
    pad = 4 * scale
    crop = Image.fromarray(rgba_hi, "RGBA").crop((
        max(0, x_min - pad),
        max(0, y_min - pad),
        min(total_w, x_max + pad + int(3 * scale)),
        min(total_h, y_max + pad + int(3 * scale)),
    ))
    return crop.resize((max(1, crop.width // scale), max(1, crop.height // scale)), Image.Resampling.LANCZOS)


def draw_sub_pill(canvas: Image.Image, label: str, element: str) -> None:
    """Draw the exact chamfered obsidian-and-gold sub-pill badge below the top header."""
    scale = 4
    el = ELEMENT_INFO[element]
    txt_img = render_metallic_text(
        label,
        FONT_SERIF_REG,
        font_size=19,
        top_rgb=(252, 248, 238),
        mid_rgb=(234, 224, 202),
        bot_rgb=(205, 190, 160),
        tracking=0.8,
    )
    pill_w = max(186, txt_img.width + 44)
    pill_h = 35
    x0, y0 = 197, 257

    layer = Image.new("RGBA", (pill_w * scale + 24, pill_h * scale + 24), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    ox, oy = 12, 12
    ch = 11 * scale
    pw, ph = pill_w * scale, pill_h * scale

    outer_poly = [
        (ox + ch, oy), (ox + pw - ch, oy),
        (ox + pw, oy + ph // 2),
        (ox + pw - ch, oy + ph), (ox + ch, oy + ph),
        (ox, oy + ph // 2),
    ]
    # Soft drop shadow
    sh_layer = Image.new("RGBA", layer.size, (0, 0, 0, 0))
    ImageDraw.Draw(sh_layer).polygon([(x, y + 6) for x, y in outer_poly], fill=(0, 0, 0, 180))
    sh_layer = sh_layer.filter(ImageFilter.GaussianBlur(8))

    # Outer antique gold border
    d.polygon(outer_poly, fill=(178, 146, 94, 245))
    # Inner dark obsidian-element fill
    ins = 2.6 * scale
    inner_poly = [
        (ox + ch + ins * 0.5, oy + ins), (ox + pw - ch - ins * 0.5, oy + ins),
        (ox + pw - ins * 1.2, oy + ph // 2),
        (ox + pw - ch - ins * 0.5, oy + ph - ins), (ox + ch + ins * 0.5, oy + ph - ins),
        (ox + ins * 1.2, oy + ph // 2),
    ]
    bg = el["pill_bg"]
    d.polygon(inner_poly, fill=(bg[0], bg[1], bg[2], 232))
    # Subtle glowing elemental rim inside
    er = el["rgb"]
    d.line(inner_poly + [inner_poly[0]], fill=(er[0], er[1], er[2], 145), width=int(1.4 * scale))

    pill_full = Image.alpha_composite(sh_layer, layer)
    pill_1x = pill_full.resize((pill_full.width // scale, pill_full.height // scale), Image.Resampling.LANCZOS)
    canvas.alpha_composite(pill_1x, (x0 - 3, y0 - 3))
    # Center text inside pill
    tx = x0 + (pill_w - txt_img.width) // 2
    ty = y0 + (pill_h - txt_img.height) // 2
    canvas.alpha_composite(txt_img, (tx, ty))


def apply_physical_holo_foil(
    art_rgb: np.ndarray,
    normal_rgb: np.ndarray,
    mask_l: np.ndarray,
    element: str,
    rarity: str,
    seed: int,
) -> np.ndarray:
    """Apply subtle normal-mapped GGX specular + diagonal iridescent foil + cosmos bokeh."""
    h, w, _ = art_rgb.shape
    out = art_rgb.astype(np.float32)

    # Normalize normal map to [-1, 1]
    n = (normal_rgb.astype(np.float32) / 255.0) * 2.0 - 1.0
    n_len = np.linalg.norm(n, axis=2, keepdims=True)
    n = n / np.maximum(n_len, 1e-5)
    m = mask_l.astype(np.float32) / 255.0

    # Key directional spotlight from upper-right + rim light from lower-left
    l_key = np.array([0.42, -0.52, 0.74], dtype=np.float32)
    l_key /= np.linalg.norm(l_key)
    v_dir = np.array([0.0, 0.0, 1.0], dtype=np.float32)
    h_vec = l_key + v_dir
    h_vec /= np.linalg.norm(h_vec)

    ndoth = np.clip(np.sum(n * h_vec[None, None, :], axis=2), 0.0, 1.0)
    spec = (ndoth ** 24.0) * m

    # Diagonal iridescent rainbow prism wave (subtle, classy collector foil — NOT washed out!)
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    u = xx / w
    v = yy / h
    diag = (u * 0.78 + v * 0.62)
    # Rainbow interference phase shifted by normal X/Y so specular ridges refract rainbow!
    phase = (diag * 2.4 + n[..., 0] * 0.45 + n[..., 1] * 0.35) % 1.0
    rainbow = hsv_to_rgb_np(np.stack([phase, np.full_like(phase, 0.78), np.ones_like(phase)], axis=-1)) * 255.0

    el_col = np.array(ELEMENT_INFO[element]["rgb"], dtype=np.float32)
    # Specular glint on sculpted metallic ridges
    spec_strength = 48.0 if rarity == "SSR" else 34.0
    foil_tint = rainbow * 0.60 + el_col[None, None, :] * 0.40
    out += (spec[..., None] * spec_strength) * (0.55 + 0.45 * (foil_tint / 255.0))

    # Subtle diagonal holographic light sheen ribbon across card
    band = np.exp(-((diag - 0.58) ** 2) / 0.018) * (0.055 if rarity == "SSR" else 0.035)
    out += rainbow * band[..., None] * (0.4 + 0.6 * m[..., None])

    # Cosmos starlight bokeh sparkles (SR & SSR) — mostly in dark backdrop & framing accents!
    rng = random.Random(seed)
    star_layer = np.zeros((h, w, 3), dtype=np.float32)
    num_stars = 46 if rarity == "SSR" else 34
    for _ in range(num_stars):
        sx = rng.randint(105, 725)
        sy = rng.randint(275, 985)
        # Prefer dark background or edges so stars never clutter the hero's face
        if 300 < sx < 530 and 330 < sy < 560:
            continue
        rad = rng.uniform(1.5, 4.2)
        bright = rng.uniform(0.45, 1.0)
        # Mix warm champagne-white, element color, and prism accent
        c_pick = rng.random()
        if c_pick < 0.55:
            col = np.array([255.0, 245.0, 220.0])
        elif c_pick < 0.85:
            col = el_col * 0.75 + 64.0
        else:
            col = np.array([210.0, 175.0, 255.0])
        # Render soft 4-point star sparkle
        r_int = int(math.ceil(rad * 4))
        x0, x1 = max(0, sx - r_int), min(w, sx + r_int + 1)
        y0, y1 = max(0, sy - r_int), min(h, sy + r_int + 1)
        gy, gx = np.mgrid[y0:y1, x0:x1].astype(np.float32)
        dx_s = gx - sx
        dy_s = gy - sy
        dist = np.sqrt(dx_s * dx_s + dy_s * dy_s)
        core = np.exp(-(dist * dist) / (rad * rad * 0.85))
        cross = np.exp(-(np.abs(dx_s) / 0.9 + np.abs(dy_s) / (rad * 3.2))) + \
                np.exp(-(np.abs(dy_s) / 0.9 + np.abs(dx_s) / (rad * 3.2)))
        glow = np.clip(core + 0.55 * cross, 0.0, 1.3) * bright * 0.75
        star_layer[y0:y1, x0:x1] += glow[..., None] * col[None, None, :]

    out += star_layer
    return np.clip(out, 0, 255).astype(np.uint8)


def compose_card(
    cfg: dict,
    masters: dict[str, np.ndarray],
    median_frame: np.ndarray,
    masks: dict[str, np.ndarray],
) -> Path:
    lid = cfg["id"]
    element = cfg["element"]
    rarity = cfg["rarity"]

    # 1. Load 832x1248 ref artwork + calibrated G-Buffer (upscaled cleanly to 832x1248)
    ref_im = Image.open(REFS_DIR / cfg["ref"]).convert("RGB")
    depth_im = Image.open(GBUF_DIR / f"{lid}_depth.png").convert("L").resize((W, H), Image.Resampling.LANCZOS)
    mask_im = Image.open(GBUF_DIR / f"{lid}_mask.png").convert("L").resize((W, H), Image.Resampling.LANCZOS)
    norm_im = Image.open(GBUF_DIR / f"{lid}_normal.png").convert("RGB").resize((W, H), Image.Resampling.LANCZOS)

    # 2. Place artwork onto full 832x1248 canvas with per-Legend scale & offset
    sc = cfg["scale"]
    nw, nh = int(round(W * sc)), int(round(H * sc))
    ox = (W - nw) // 2 + cfg["dx"]
    oy = (H - nh) // 2 + cfg["dy"]

    def place_layer(im: Image.Image, fill) -> np.ndarray:
        scaled = im.resize((nw, nh), Image.Resampling.LANCZOS)
        # Edge-extend dark background so no hard seam appears near top/bottom inside frame
        canvas = Image.new(im.mode, (W, H), fill)
        canvas.paste(scaled, (ox, oy))
        arr = np.array(canvas)
        # If top/bottom/side edges show empty fill inside inner_rect, reflect/clamp edge pixels softly
        if oy > 0 and im.mode == "RGB":
            arr[:oy, :] = arr[oy:oy + 1, :]
        if oy + nh < H and im.mode == "RGB":
            arr[oy + nh:, :] = arr[oy + nh - 1:oy + nh, :]
        if ox > 0 and im.mode == "RGB":
            arr[:, :ox] = arr[:, ox:ox + 1]
        if ox + nw < W and im.mode == "RGB":
            arr[:, ox + nw:] = arr[:, ox + nw - 1:ox + nw]
        return arr

    art_placed = place_layer(ref_im, (8, 10, 14))
    depth_placed = place_layer(depth_im, 0)
    mask_placed = place_layer(mask_im, 0)
    norm_placed = place_layer(norm_im, (128, 128, 255))

    # 3. Apply physical GGX specular + iridescent holo foil + cosmos bokeh to artwork
    art_lit = apply_physical_holo_foil(art_placed, norm_placed, mask_placed, element, rarity, cfg["seed"])

    # 4. Extract spotless element-matched obsidian-and-gold frame
    elem_frame = extract_clean_element_frame(masters, median_frame, element, masks)

    # For SSR cards, enhance outer bezel iridescent rainbow prism sheen strictly INSIDE the rounded card silhouette!
    if rarity == "SSR":
        card_sil = (median_frame.max(axis=2) > 20).astype(np.float32)
        bezel_band = np.zeros((H, W), dtype=np.float32)
        bezel_band[104:1143, 50:781] = 1.0
        bezel_band[116:1131, 64:767] = 0.0
        bezel_band *= card_sil
        yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
        ph = ((xx / W) * 1.45 + (yy / H) * 0.95) % 1.0
        rb = hsv_to_rgb_np(np.stack([ph, np.full_like(ph, 0.82), np.ones_like(ph)], axis=-1)) * 255.0
        ef = elem_frame.astype(np.float32)
        ef += rb * bezel_band[..., None] * 0.16
        elem_frame = np.clip(ef, 0, 255).astype(np.uint8)

    # 5. Composite artwork inside inner window, darkened smoked-obsidian glass inside header & bottom stat plate
    comp = art_lit.astype(np.float32)

    # Smoked obsidian glass tint + diagonal glossy light reflection inside header & bottom stat plate
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    glass_diag = np.exp(-((((xx / W) * 0.85 + (yy / H) * 0.35) - 0.56) ** 2) / 0.008) * 32.0
    glass_diag2 = np.exp(-((((xx / W) * 0.85 + (yy / H) * 0.35) - 0.72) ** 2) / 0.006) * 26.0

    for g_mask_key in ("header_glass", "bottom_glass"):
        gm = masks[g_mask_key][..., None]
        dark_glass = comp * 0.24 + np.array([12.0, 15.0, 22.0])[None, None, :] * 0.76
        # Diagonal glossy sheen across smoked glass
        sheen = (glass_diag if g_mask_key == "header_glass" else glass_diag2)[..., None]
        dark_glass = np.clip(dark_glass + sheen, 0, 255)
        comp = comp * (1.0 - gm) + dark_glass * gm

    # Subtle inner vignette along art window edges so the gold inner frame pops sharply
    inner_edge = np.array(
        Image.fromarray((masks["inner_rect"] * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(10)),
        dtype=np.float32,
    ) / 255.0
    vign = 0.76 + 0.24 * inner_edge
    comp = comp * (1.0 - masks["inner_rect"][..., None]) + (comp * vign[..., None]) * masks["inner_rect"][..., None]

    # 6. Composite spotless outer obsidian-and-gold filigree frame + header bevel + bottom plate bevel
    frame_alpha = np.clip(masks["outer_frame"] + masks["header_bevel"] + masks["bottom_bevel"], 0.0, 1.0)[..., None]
    comp = comp * (1.0 - frame_alpha) + elem_frame.astype(np.float32) * frame_alpha

    # 7. TRUE 3D BREAK-FRAME DEPTH POP-OUT!
    # Allow high-depth foreground weapon/shield/acid/blade to burst OVER the left/right borders
    # (y in 295..995, x in 46..106 or 726..786) and top bevel of bottom stat plate (y in 970..1014, x in 96..736),
    # while NEVER covering text, header bar, cost gem, or stat numbers!
    bf_zone = np.zeros((H, W), dtype=np.float32)
    if cfg["bf_left"]:
        bf_zone[298:1006, 46:110] = 1.0
    if cfg["bf_right"]:
        bf_zone[298:1006, 722:786] = 1.0
    if cfg["bf_bottom_bevel"]:
        bf_zone[976:1011, 95:737] = 1.0
    # Smoothly feather the zone transitions at the outer card edge (never bleed past x=42 or x=790)
    bf_zone = np.array(
        Image.fromarray((bf_zone * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(4.0)),
        dtype=np.float32,
    ) / 255.0

    # Combine calibrated subject mask + depth threshold (+ bright emissive weapon/energy glow near border!)
    d_norm = np.clip((depth_placed.astype(np.float32) - (cfg["bf_depth_thr"] - 26)) / 36.0, 0.0, 1.0)
    m_norm = np.clip((mask_placed.astype(np.float32) - 96.0) / 80.0, 0.0, 1.0)
    # Also capture bright glowing elemental energy strokes (acid/lava/lightning/ice) near the border
    art_lum = art_lit.astype(np.float32).max(axis=2) / 255.0
    art_sat = rgb_to_hsv_np(art_lit.astype(np.float32) / 255.0)[..., 1]
    glow_energy = np.clip((art_lum - 0.55) / 0.30, 0.0, 1.0) * np.clip((art_sat - 0.35) / 0.35, 0.0, 1.0)

    bf_alpha = np.clip(np.maximum(d_norm * m_norm, glow_energy * 0.85 * m_norm), 0.0, 1.0) * bf_zone
    # Keep crisp anti-aliased edge
    bf_alpha = np.array(
        Image.fromarray((bf_alpha * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(0.8)),
        dtype=np.float32,
    ) / 255.0

    # Cast grounded soft drop shadow from protruding 3D foreground onto the gold frame behind it!
    sh_im = Image.new("L", (W, H), 0)
    sh_im.paste(Image.fromarray((bf_alpha * 255).astype(np.uint8)), (5, 7))
    sh_im = sh_im.filter(ImageFilter.GaussianBlur(5.0))
    sh_arr = (np.array(sh_im, dtype=np.float32) / 255.0) * frame_alpha[..., 0] * 0.65
    comp = comp * (1.0 - sh_arr[..., None])
    # Composite 3D foreground weapon/shield IN FRONT of the frame!
    comp = comp * (1.0 - bf_alpha[..., None]) + art_lit.astype(np.float32) * bf_alpha[..., None]

    # 8. Transplant exact real Hexagonal Cost Gem ("1" or "2")
    gem_rgb, gem_a = extract_cost_gem(masters, cfg["cost"], element, masks)
    comp = comp * (1.0 - gem_a[..., None]) + gem_rgb.astype(np.float32) * gem_a[..., None]

    # 9. Transplant exact real Metallic/Holographic Rarity Stamp ("SR" or "SSR")
    st_rgb, st_a, (sx0, sy0) = extract_rarity_stamp(masters, rarity)
    sh_h, sh_w = st_a.shape
    roi = comp[sy0:sy0 + sh_h, sx0:sx0 + sh_w]
    comp[sy0:sy0 + sh_h, sx0:sx0 + sh_w] = roi * (1.0 - st_a[..., None]) + st_rgb.astype(np.float32) * st_a[..., None]

    # Convert to PIL RGBA for razor-sharp 4x supersampled typography + sub-pill
    canvas = Image.fromarray(np.clip(comp, 0, 255).astype(np.uint8), "RGB").convert("RGBA")

    # 10. Header Title & Subtitle
    title_img = render_metallic_text(
        cfg["name"], FONT_SERIF_REG, font_size=39,
        top_rgb=(255, 248, 228), mid_rgb=(238, 213, 165), bot_rgb=(192, 155, 96),
        tracking=1.4,
    )
    sub_img = render_metallic_text(
        cfg["subtitle"], FONT_SERIF_REG, font_size=18,
        top_rgb=(245, 232, 200), mid_rgb=(218, 194, 146), bot_rgb=(176, 146, 98),
        tracking=1.1,
    )
    canvas.alpha_composite(title_img, (220, 182))
    canvas.alpha_composite(sub_img, (221, 222))

    # 11. Sub-pill badge (e.g. "CORRODE • HIGH", "PYRO • PATH")
    draw_sub_pill(canvas, f"{element} • {cfg['slot']}", element)

    # 12. Bottom Stat Plate Main Row ("ATK 130 | DEF 100" or "ATK 240 | DEF 340 | BLK 3")
    stats = cfg["stats"]
    is_three = len(stats) == 3
    lbl_size = 33 if is_three else 36
    val_size = 44 if is_three else 48
    parts = []
    for idx, (k, v) in enumerate(stats):
        if idx > 0:
            pipe_img = render_metallic_text(
                "|", FONT_SERIF_REG, font_size=lbl_size + 4,
                top_rgb=(215, 186, 130), mid_rgb=(176, 146, 94), bot_rgb=(130, 104, 62),
            )
            parts.append(("pipe", pipe_img))
        k_img = render_metallic_text(
            k, FONT_SERIF_REG, font_size=lbl_size,
            top_rgb=(252, 242, 216), mid_rgb=(228, 202, 150), bot_rgb=(182, 146, 88),
            tracking=0.6,
        )
        v_img = render_metallic_text(
            v, FONT_SERIF_BOLD, font_size=val_size,
            top_rgb=(255, 250, 234), mid_rgb=(242, 218, 168), bot_rgb=(194, 156, 96),
            tracking=0.5,
        )
        parts.append(("key", k_img))
        parts.append(("val", v_img))

    # Measure total stat row width and center at x = 416
    gap_kv = 10 if is_three else 13
    gap_pipe = 18 if is_three else 24
    total_w = 0
    for i, (kind, im_p) in enumerate(parts):
        total_w += im_p.width
        if i < len(parts) - 1:
            next_kind = parts[i + 1][0]
            if kind == "key" and next_kind == "val":
                total_w += gap_kv
            else:
                total_w += gap_pipe

    cur_x = 416 - total_w // 2
    base_y = 1049  # common visual baseline
    for i, (kind, im_p) in enumerate(parts):
        if kind == "pipe":
            py = base_y - im_p.height + 4
        elif kind == "key":
            py = base_y - im_p.height + 1
        else:
            py = base_y - im_p.height + 3
        canvas.alpha_composite(im_p, (cur_x, py))
        cur_x += im_p.width
        if i < len(parts) - 1:
            next_kind = parts[i + 1][0]
            cur_x += gap_kv if (kind == "key" and next_kind == "val") else gap_pipe

    # 13. Subtle horizontal hairline above bottom shift/serial footer (matches master cards)
    d_line = ImageDraw.Draw(canvas)
    d_line.line([(125, 1060), (707, 1060)], fill=(156, 132, 92, 90), width=1)

    # 14. Bottom-left SHIFT & Bottom-right Serial
    shift_img = render_metallic_text(
        cfg["shift"], FONT_SERIF_REG, font_size=17,
        top_rgb=(245, 236, 214), mid_rgb=(220, 202, 164), bot_rgb=(180, 156, 114),
        tracking=0.6,
    )
    serial_img = render_metallic_text(
        cfg["serial"], FONT_SERIF_REG, font_size=18,
        top_rgb=(245, 236, 214), mid_rgb=(220, 202, 164), bot_rgb=(180, 156, 114),
        tracking=0.5,
    )
    canvas.alpha_composite(shift_img, (139, 1067))
    canvas.alpha_composite(serial_img, (693 - serial_img.width, 1066))

    out_path = HOLO_DIR / cfg["filename"]
    canvas.convert("RGB").save(out_path, optimize=True)
    return out_path


def main() -> None:
    masters = {k: np.array(Image.open(p).convert("RGB")) for k, p in MASTER_CARDS.items()}
    median_frame = np.median(np.stack(list(masters.values()), axis=0), axis=0).astype(np.uint8)
    masks = build_frame_masks()

    for cfg in TARGETS:
        p = compose_card(cfg, masters, median_frame, masks)
        print(f"Composed {cfg['id']} -> {p}")


if __name__ == "__main__":
    main()
