#!/usr/bin/env python3
"""
Build the high-resolution 6x2 SHIFTWARD 12-Legend Holo Card Collector Showcase
poster (media/legends_holo_cards_showcase.png) AND the interactive 3D tilt
holographic gallery page (builds/web/holo_gallery.html) served live on :8788.
"""
from __future__ import annotations

import json
import shutil
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(r"d:\gamstu\shiftward")
HOLO_DIR = ROOT / "media" / "holo_cards"
WEB_DIR = ROOT / "builds" / "web"
WEB_CARDS_DIR = WEB_DIR / "holo_cards"

FONT_SERIF = r"C:\Windows\Fonts\pala.ttf"
FONT_SERIF_B = r"C:\Windows\Fonts\palab.ttf"

CARDS = [
    ("L01", "L01_ignisia_holo_card.png",   "IGNISIA",   "Cinder Valkyrie",     "PYRO",    "HIGH", "R",   1, "160", "90",  None, "ROW", "001/012"),
    ("L02", "L02_voltair_holo_card.png",   "VOLTAIR",   "Archon of the Spire", "VOLT",    "HIGH", "R",   1, "120", "80",  None, "ROW", "002/012"),
    ("L03", "L03_glacielle_holo_card.png", "GLACIELLE", "Frostweaver Matron",  "CRYO",    "HIGH", "R",   1, "100", "110", None, "2X2", "003/012"),
    ("L04", "L04_kronos_holo_card.png",    "KRONOS-IX", "The Siege Warden",    "KINETIC", "HIGH", "SR",  2, "310", "180", None, "ROW", "004/012"),
    ("L05", "L05_orrik_holo_card.png",     "ORRIK",     "The Basalt Aegis",    "KINETIC", "PATH", "SR",  1, "140", "320", "2",  "2X2", "005/012"),
    ("L06", "L06_vespera_holo_card.png",   "VESPERA",   "Obsidian Eclipse",    "AETHER",  "HIGH", "SSR", 2, "340", "290", None, "ANY", "006/012"),
    ("L07", "L07_malakor_holo_card.png",   "MALAKOR",   "Blight Alchemist",    "CORRODE", "HIGH", "SR",  1, "130", "100", None, "ROW", "007/012"),
    ("L08", "L08_sylvara_holo_card.png",   "SYLVARA",   "Thorn Sentinel",      "CORRODE", "PATH", "R",   1, "115", "260", "2",  "2X2", "008/012"),
    ("L09", "L09_pyroclast_holo_card.png", "PYROCLAST", "Forge Titan",         "PYRO",    "PATH", "SSR", 2, "240", "340", "3",  "ROW", "009/012"),
    ("L10", "L10_nyxara_holo_card.png",    "NYXARA",    "Tempest Blade",       "VOLT",    "PATH", "SR",  2, "260", "190", "1",  "ROW", "010/012"),
    ("L11", "L11_aurelion_holo_card.png",  "AURELION",  "Prism Cantor",        "AETHER",  "HIGH", "SR",  1, "95",  "140", None, "2X2", "011/012"),
    ("L12", "L12_boreas_holo_card.png",    "BOREAS",    "Glacier Knight",      "CRYO",    "PATH", "SSR", 2, "170", "380", "3",  "2X2", "012/012"),
]

ELEMENT_COLORS = {
    "PYRO": "#FF5A1F",
    "VOLT": "#00F0FF",
    "CRYO": "#6EC1FF",
    "KINETIC": "#F4C430",
    "CORRODE": "#7AE582",
    "AETHER": "#B975FF",
}


def build_showcase_poster() -> Path:
    # Crop tightly around the rounded card slab (42, 96, 790, 1152) -> 748 x 1056
    crop_box = (42, 96, 790, 1152)
    cw, ch = 380, 536  # crisp high-res per card
    cols, rows = 6, 2
    gap_x, gap_y = 26, 42
    pad_x, top_h, bot_h = 44, 118, 48
    out_w = pad_x * 2 + cols * cw + (cols - 1) * gap_x
    out_h = top_h + rows * ch + (rows - 1) * gap_y + bot_h

    # Luxury dark obsidian-indigo studio backdrop with soft golden radial vignette
    yy, xx = np.mgrid[0:out_h, 0:out_w].astype(np.float32)
    cx, cy = out_w * 0.5, out_h * 0.45
    r = np.sqrt(((xx - cx) / (out_w * 0.55)) ** 2 + ((yy - cy) / (out_h * 0.65)) ** 2)
    bg = np.zeros((out_h, out_w, 3), dtype=np.float32)
    bg[..., 0] = 10.0 + 14.0 * np.exp(-r * r * 1.4)
    bg[..., 1] = 12.0 + 14.0 * np.exp(-r * r * 1.4)
    bg[..., 2] = 18.0 + 20.0 * np.exp(-r * r * 1.4)
    canvas = Image.fromarray(np.clip(bg, 0, 255).astype(np.uint8), "RGB").convert("RGBA")

    draw = ImageDraw.Draw(canvas)
    f_title = ImageFont.truetype(FONT_SERIF_B, 42)
    f_sub = ImageFont.truetype(FONT_SERIF, 20)
    f_cap = ImageFont.truetype(FONT_SERIF, 16)

    title = "SHIFTWARD  —  LEGENDS OF THE FAULTLINE  (12 HOLO TCG CARDS)"
    sub = "COLLECTOR EDITION  •  CORE 6 (001–006)  &  EXPANSION 6 (007–012)  •  R / SR / SSR PRISM FOIL"
    tw = draw.textlength(title, font=f_title)
    sw = draw.textlength(sub, font=f_sub)
    draw.text(((out_w - tw) / 2, 24), title, font=f_title, fill=(246, 224, 174, 255))
    draw.text(((out_w - sw) / 2, 74), sub, font=f_sub, fill=(168, 178, 198, 220))
    # Subtle antique gold divider line
    draw.line([(pad_x, 104), (out_w - pad_x, 104)], fill=(198, 162, 100, 110), width=1)

    for idx, item in enumerate(CARDS):
        lid, fname, name, subtitle, elem, slot, rarity, cost, atk, df, blk, sh, serial = item
        c = idx % cols
        r_idx = idx // cols
        x = pad_x + c * (cw + gap_x)
        y = top_h + r_idx * (ch + gap_y)

        # Load card, crop cleanly to card slab, build soft rounded alpha for clean drop shadow
        im = Image.open(HOLO_DIR / fname).convert("RGB").crop(crop_box)
        im_r = im.resize((cw, ch), Image.Resampling.LANCZOS).convert("RGBA")

        # Soft studio drop shadow + subtle elemental backlight aura
        el_hex = ELEMENT_COLORS[elem].lstrip("#")
        er, eg, eb = int(el_hex[0:2], 16), int(el_hex[2:4], 16), int(el_hex[4:6], 16)
        aura = Image.new("RGBA", (cw + 40, ch + 40), (0, 0, 0, 0))
        ad = ImageDraw.Draw(aura)
        ad.rounded_rectangle([(18, 18), (cw + 22, ch + 22)], radius=18, fill=(er, eg, eb, 55 if rarity == "SSR" else 34))
        aura = aura.filter(ImageFilter.GaussianBlur(14))
        canvas.alpha_composite(aura, (x - 20, y - 20))

        sh_img = Image.new("RGBA", (cw + 32, ch + 32), (0, 0, 0, 0))
        ImageDraw.Draw(sh_img).rounded_rectangle([(16, 16), (cw + 16, ch + 16)], radius=16, fill=(0, 0, 0, 210))
        sh_img = sh_img.filter(ImageFilter.GaussianBlur(10))
        canvas.alpha_composite(sh_img, (x - 10, y - 4))

        # Round outer black crop margin cleanly so cards float seamlessly on studio velvet
        card_mask = Image.new("L", (cw, ch), 0)
        ImageDraw.Draw(card_mask).rounded_rectangle([(4, 4), (cw - 5, ch - 5)], radius=15, fill=255)
        im_r.putalpha(card_mask)
        canvas.alpha_composite(im_r, (x, y))

        # Subtle caption under each card
        cap = f"{serial}  {name}  [{rarity} · {elem}]"
        cw_txt = draw.textlength(cap, font=f_cap)
        draw.text((x + (cw - cw_txt) / 2, y + ch + 8), cap, font=f_cap, fill=(er, eg, eb, 235))

    out_path = ROOT / "media" / "legends_holo_cards_showcase.png"
    canvas.convert("RGB").save(out_path, optimize=True)
    print(f"Saved Showcase Poster -> {out_path} ({out_w}x{out_h})")
    return out_path


def build_web_gallery() -> Path:
    WEB_CARDS_DIR.mkdir(parents=True, exist_ok=True)
    card_records = []
    # Tightly crop outer pitch-black studio padding so the physical card fills the 3D CSS holo slab edge-to-edge!
    crop_box = (50, 104, 782, 1143)
    for lid, fname, name, subtitle, elem, slot, rarity, cost, atk, df, blk, sh, serial in CARDS:
        im = Image.open(HOLO_DIR / fname).convert("RGB").crop(crop_box)
        # Save crisp optimized WebP (and PNG fallback) for instant browser load
        webp_name = f"{lid.lower()}_holo.webp"
        im.save(WEB_CARDS_DIR / webp_name, "WEBP", quality=92, method=5)
        card_records.append({
            "id": lid,
            "img": f"holo_cards/{webp_name}",
            "name": name,
            "subtitle": subtitle,
            "element": elem,
            "color": ELEMENT_COLORS[elem],
            "slot": slot,
            "rarity": rarity,
            "cost": cost,
            "atk": atk,
            "def": df,
            "blk": blk,
            "shift": sh,
            "serial": serial,
        })

    cards_json = json.dumps(card_records, ensure_ascii=False)
    html = f"""<!DOCTYPE html>
<html lang="vi">
<head>
<meta charset="UTF-8" />
<meta name="viewport" content="width=device-width, initial-scale=1.0" />
<title>SHIFTWARD — Bộ Sưu Tập 12 Thẻ Bài Holo 3D</title>
<style>
  :root {{
    --bg: #080a10;
    --panel: rgba(18, 22, 34, 0.88);
    --gold: #e6c687;
    --text: #eef1f7;
    --muted: #98a2b8;
  }}
  * {{ box-sizing: border-box; margin: 0; padding: 0; }}
  body {{
    min-height: 100vh;
    background: radial-gradient(circle at 50% 10%, #171c2e 0%, #090b12 58%, #05060a 100%);
    color: var(--text);
    font-family: 'Segoe UI', system-ui, -apple-system, sans-serif;
    padding: 24px 28px 64px;
    overflow-x: hidden;
  }}
  header {{
    max-width: 1480px;
    margin: 0 auto 22px;
    display: flex;
    flex-wrap: wrap;
    align-items: center;
    justify-content: space-between;
    gap: 16px;
    border-bottom: 1px solid rgba(230, 198, 135, 0.22);
    padding-bottom: 16px;
  }}
  .brand h1 {{
    font-family: Georgia, 'Palatino Linotype', serif;
    font-size: 26px;
    letter-spacing: 1.8px;
    background: linear-gradient(180deg, #fff7e2 0%, #e6c687 55%, #b58c4b 100%);
    -webkit-background-clip: text;
    -webkit-text-fill-color: transparent;
  }}
  .brand p {{ color: var(--muted); font-size: 13px; margin-top: 4px; }}
  .controls {{ display: flex; flex-wrap: wrap; gap: 8px; align-items: center; }}
  .btn {{
    background: rgba(255,255,255,0.05);
    border: 1px solid rgba(230, 198, 135, 0.28);
    color: var(--text);
    padding: 7px 13px;
    border-radius: 8px;
    font-size: 12px;
    font-weight: 600;
    letter-spacing: 0.5px;
    cursor: pointer;
    transition: all .18s ease;
    text-decoration: none;
  }}
  .btn:hover, .btn.active {{
    background: rgba(230, 198, 135, 0.18);
    border-color: var(--gold);
    color: #fff6dc;
  }}
  .btn-play {{
    background: linear-gradient(135deg, #d89b32, #f4c430);
    color: #120d05;
    border: none;
    font-weight: 800;
  }}
  .btn-play:hover {{ filter: brightness(1.1); color: #000; }}

  .grid {{
    max-width: 1480px;
    margin: 0 auto;
    display: grid;
    grid-template-columns: repeat(auto-fill, minmax(220px, 1fr));
    gap: 26px;
    perspective: 1400px;
  }}

  .card-wrap {{
    position: relative;
    aspect-ratio: 732 / 1039;
    cursor: pointer;
    transform-style: preserve-3d;
  }}

  .holo-card {{
    position: relative;
    width: 100%;
    height: 100%;
    border-radius: 14px;
    overflow: hidden;
    transform-style: preserve-3d;
    transition: transform 0.14s ease-out, box-shadow 0.2s ease;
    box-shadow: 0 18px 40px rgba(0,0,0,0.72), 0 0 0 1px rgba(255,255,255,0.08);
    --mx: 50%;
    --my: 50%;
    --angle: 125deg;
    --op: 0.35;
  }}
  .holo-card:hover {{
    box-shadow: 0 26px 55px rgba(0,0,0,0.85), 0 0 28px var(--glow, rgba(230,198,135,0.45));
    --op: 0.92;
  }}
  .holo-card img {{
    width: 100%;
    height: 100%;
    object-fit: cover;
    display: block;
    user-select: none;
    -webkit-user-drag: none;
  }}

  /* Iridescent holographic prism foil sweep */
  .holo-foil {{
    position: absolute;
    inset: 0;
    pointer-events: none;
    mix-blend-mode: color-dodge;
    opacity: calc(var(--op) * 0.52);
    background:
      linear-gradient(var(--angle),
        transparent 18%,
        rgba(255, 80, 180, 0.45) 36%,
        rgba(0, 245, 255, 0.55) 48%,
        rgba(255, 230, 120, 0.50) 58%,
        rgba(155, 90, 255, 0.45) 68%,
        transparent 84%
      );
    transition: opacity 0.22s ease;
  }}
  .holo-card[data-rarity="SSR"] .holo-foil {{
    opacity: calc(var(--op) * 0.72);
  }}
  /* Physical GGX spotlight glare following cursor */
  .holo-glare {{
    position: absolute;
    inset: 0;
    pointer-events: none;
    mix-blend-mode: overlay;
    opacity: var(--op);
    background: radial-gradient(circle at var(--mx) var(--my),
      rgba(255, 255, 248, 0.72) 0%,
      rgba(255, 240, 210, 0.22) 26%,
      rgba(0, 0, 0, 0.28) 72%
    );
  }}
  /* Micro-etch diagonal foil lines */
  .holo-etch {{
    position: absolute;
    inset: 0;
    pointer-events: none;
    opacity: calc(var(--op) * 0.22);
    mix-blend-mode: soft-light;
    background-image: repeating-linear-gradient(
      -42deg,
      rgba(255,255,255,0.45) 0px,
      rgba(255,255,255,0.45) 1px,
      transparent 1px,
      transparent 4px
    );
  }}

  /* Fullscreen 360° Collector Lightbox */
  .modal {{
    position: fixed;
    inset: 0;
    background: rgba(4, 6, 12, 0.90);
    backdrop-filter: blur(12px);
    display: none;
    align-items: center;
    justify-content: center;
    gap: 42px;
    padding: 32px;
    z-index: 100;
  }}
  .modal.open {{ display: flex; flex-wrap: wrap; }}
  .modal-stage {{
    width: min(420px, 84vw);
    aspect-ratio: 732 / 1039;
    perspective: 1200px;
  }}
  .modal-info {{
    max-width: 360px;
    background: var(--panel);
    border: 1px solid rgba(230, 198, 135, 0.3);
    border-radius: 16px;
    padding: 24px;
  }}
  .modal-info h2 {{
    font-family: Georgia, serif;
    font-size: 28px;
    color: #fff4d6;
  }}
  .modal-info .sub {{ color: var(--gold); font-size: 13px; letter-spacing: 1px; margin-bottom: 14px; }}
  .meta-row {{
    display: flex;
    justify-content: space-between;
    padding: 8px 0;
    border-bottom: 1px solid rgba(255,255,255,0.08);
    font-size: 14px;
  }}
  .meta-row span:first-child {{ color: var(--muted); }}
  .finish-bar {{ display: flex; flex-wrap: wrap; gap: 8px; margin-top: 16px; }}
  .modal-close {{
    position: fixed;
    top: 20px;
    right: 26px;
    font-size: 14px;
  }}
</style>
</head>
<body>
  <header>
    <div class="brand">
      <h1>SHIFTWARD — 12 HOLO TCG LEGENDS</h1>
      <p>Di chuột lên từng thẻ để xem hiệu ứng nghiêng 3D & phản quang Holographic Foil • Nhấn vào thẻ để phóng to soi chi tiết</p>
    </div>
    <div class="controls" id="filters">
      <button class="btn active" data-filter="ALL">Tất cả (12)</button>
      <button class="btn" data-filter="SSR">SSR (3)</button>
      <button class="btn" data-filter="SR">SR (5)</button>
      <button class="btn" data-filter="R">R (4)</button>
      <button class="btn" data-filter="HIGH">[HIGH] Cao</button>
      <button class="btn" data-filter="PATH">[PATH] Tiền Phong</button>
      <a class="btn btn-play" href="/">▶ Chơi SHIFTWARD v0.4</a>
    </div>
  </header>

  <main class="grid" id="grid"></main>

  <div class="modal" id="modal">
    <button class="btn modal-close" id="closeModal">✕ Đóng (ESC)</button>
    <div class="modal-stage" id="modalStage"></div>
    <div class="modal-info" id="modalInfo"></div>
  </div>

<script>
const CARDS = {cards_json};
const grid = document.getElementById('grid');
const modal = document.getElementById('modal');
const modalStage = document.getElementById('modalStage');
const modalInfo = document.getElementById('modalInfo');

function bindTilt(cardEl, maxTilt = 16) {{
  cardEl.addEventListener('mousemove', (e) => {{
    const r = cardEl.getBoundingClientRect();
    const px = (e.clientX - r.left) / r.width;
    const py = (e.clientY - r.top) / r.height;
    const rx = (0.5 - py) * maxTilt * 2;
    const ry = (px - 0.5) * maxTilt * 2;
    const angle = Math.round(90 + (px - 0.5) * 90 + (py - 0.5) * 40);
    cardEl.style.transform = `rotateX(${{rx.toFixed(2)}}deg) rotateY(${{ry.toFixed(2)}}deg) scale(1.03)`;
    cardEl.style.setProperty('--mx', `${{(px * 100).toFixed(1)}}%`);
    cardEl.style.setProperty('--my', `${{(py * 100).toFixed(1)}}%`);
    cardEl.style.setProperty('--angle', `${{angle}}deg`);
  }});
  cardEl.addEventListener('mouseleave', () => {{
    cardEl.style.transform = 'rotateX(0deg) rotateY(0deg) scale(1)';
    cardEl.style.setProperty('--mx', '50%');
    cardEl.style.setProperty('--my', '50%');
  }});
}}

function createCardNode(c, isModal = false) {{
  const wrap = document.createElement('div');
  wrap.className = 'card-wrap';
  wrap.innerHTML = `
    <div class="holo-card" data-rarity="${{c.rarity}}" style="--glow: ${{c.color}}88;">
      <img src="${{c.img}}" alt="${{c.name}} Holo Card" loading="lazy" />
      <div class="holo-foil"></div>
      <div class="holo-etch"></div>
      <div class="holo-glare"></div>
    </div>
  `;
  const el = wrap.querySelector('.holo-card');
  bindTilt(el, isModal ? 22 : 15);
  if (!isModal) {{
    wrap.addEventListener('click', () => openModal(c));
  }}
  return wrap;
}}

function openModal(c) {{
  modalStage.innerHTML = '';
  modalStage.appendChild(createCardNode(c, true));
  modalInfo.innerHTML = `
    <h2>${{c.name}}</h2>
    <div class="sub">${{c.subtitle}} • ${{c.serial}}</div>
    <div class="meta-row"><span>Độ Hiếm</span><strong style="color:${{c.color}}">${{c.rarity}} HOLO</strong></div>
    <div class="meta-row"><span>Hệ & Vị Trí</span><strong>${{c.element}} • [${{c.slot}}]</strong></div>
    <div class="meta-row"><span>Năng Lượng</span><strong>${{c.cost}} Energy</strong></div>
    <div class="meta-row"><span>Chỉ Số</span><strong>ATK ${{c.atk}} / DEF ${{c.def}}${{c.blk ? ' / BLK ' + c.blk : ''}}</strong></div>
    <div class="meta-row"><span>Hướng Trượt</span><strong>SHIFT: ${{c.shift}}</strong></div>
    <div class="finish-bar">
      <button class="btn active" onclick="setFinish('normal', this)">Holo Chuẩn</button>
      <button class="btn" onclick="setFinish('prism', this)">SSR Prism</button>
      <button class="btn" onclick="setFinish('gold', this)">24K Gold</button>
    </div>
  `;
  modal.classList.add('open');
}}

window.setFinish = function(mode, btn) {{
  modalInfo.querySelectorAll('.finish-bar .btn').forEach(b => b.classList.remove('active'));
  btn.classList.add('active');
  const card = modalStage.querySelector('.holo-card');
  const img = card.querySelector('img');
  if (mode === 'gold') {{
    img.style.filter = 'sepia(0.52) saturate(1.85) hue-rotate(-8deg) contrast(1.08)';
  }} else if (mode === 'prism') {{
    img.style.filter = 'saturate(1.22) contrast(1.06)';
    card.style.setProperty('--op', '1.0');
  }} else {{
    img.style.filter = 'none';
  }}
}};

function render(filter = 'ALL') {{
  grid.innerHTML = '';
  CARDS.filter(c => {{
    if (filter === 'ALL') return true;
    if (['R', 'SR', 'SSR'].includes(filter)) return c.rarity === filter;
    return c.slot === filter;
  }}).forEach(c => grid.appendChild(createCardNode(c)));
}}

document.querySelectorAll('#filters .btn[data-filter]').forEach(btn => {{
  btn.addEventListener('click', () => {{
    document.querySelectorAll('#filters .btn[data-filter]').forEach(b => b.classList.remove('active'));
    btn.classList.add('active');
    render(btn.dataset.filter);
  }});
}});

document.getElementById('closeModal').addEventListener('click', () => modal.classList.remove('open'));
modal.addEventListener('click', (e) => {{ if (e.target === modal) modal.classList.remove('open'); }});
window.addEventListener('keydown', (e) => {{ if (e.key === 'Escape') modal.classList.remove('open'); }});

render('ALL');
</script>
</body>
</html>
"""
    out_html = WEB_DIR / "holo_gallery.html"
    out_html.write_text(html, encoding="utf-8")
    print(f"Saved Interactive 3D Holo Web Gallery -> {out_html} (12 WebP cards)")
    return out_html


if __name__ == "__main__":
    build_showcase_poster()
    build_web_gallery()
