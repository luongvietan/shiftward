# SHIFTWARD v0.2 — Báo Cáo Nâng Cấp UI/UX & Tạo Hình Game (Awesome GameDev Agent Skills + Nano Banana 3)

> **Ngày cập nhật**: `2026-12-18`  
> **Nguồn Skills áp dụng**: [`gamedev-skills/awesome-gamedev-agent-skills`](https://github.com/gamedev-skills/awesome-gamedev-agent-skills) kết hợp **Nano Banana 3 (`image-generator`)**.

---

## 1. Các Skills Từ `awesome-gamedev-agent-skills` Đã Áp Dụng Trực Tiếp

| Skill từ Repo | Phạm vi áp dụng vào SHIFTWARD v0.2 | Tệp triển khai / Kiểm chứng |
|---|---|---|
| **`disciplines/create-game-assets`** | Khóa Style Bible thống nhất (Obsidian–Antique Brass–Amber–Teal), tạo 16 asset bằng Nano Banana 3, xử lý chroma-key BFS flood-fill + despill + 4-pass RGB edge bleed + bottom-center anchor, chạy chính thức `asset_report.py --require-alpha` (10/10 PASS) & tạo contact sheet kiểm tra trực quan (`build_preview_sheet.py`), lưu `assets/asset-manifest.json` ghi rõ provenance cho Steam AI Disclosure. | `tools/process_nano_assets.py`, `tools/asset_report.py`, `tools/build_preview_sheet.py`, `assets/asset-manifest.json`, `media/contact_sheet_sprites.png`, `media/contact_sheet_cards.png` |
| **`disciplines/game-visuals`** | Tạo hậu cảnh chiến trường có tâm tĩnh tối (`bg_citadel_arena.png`) giúp bàn cờ 6×6 và hiệu ứng Overclock nổi bật tối đa (figure-ground separation), giữ ánh sáng top-left đồng nhất trên cả 10 sprite và 4 tranh lá bài. | `assets/art/bg/bg_citadel_arena.png`, `assets/art/bg/key_art_title.png`, `src/view/board_diorama.gd` |
| **`disciplines/game-ui-ux`** | Xây dựng **Screen Stack** chuẩn (`Title Screen` → `Gameplay` → `Pause/Settings` / `How-To-Play` / `Draft` / `Relic` / `Victory/Defeat`), cài **Modal Focus Trap** chuẩn Godot 4.7 (`focus_behavior_recursive` + `mouse_behavior_recursive`), tự động `grab_focus()` khi mở mọi màn hình, giữ tương phản chữ ≥4.5:1 và bổ sung chấm trạng thái tách biệt màu + chữ. | `src/ui/overlays_ui.gd`, `src/view/main_game.gd` |
| **`godot/godot-ui-control`** | Chuyển toàn bộ HUD từ tọa độ cứng sang **Anchor & Container responsive** (`PRESET_TOP_WIDE`, `PRESET_LEFT_WIDE`, `PRESET_RIGHT_WIDE`, `PRESET_BOTTOM_WIDE`) dưới `CanvasLayer`, gom style vào 1 `Theme` tập trung (`ShiftwardTheme`) với viền focus Teal tách biệt viền hover Amber, và chạy **Headless Multi-Resolution UI Layout & Focus Audit** tại `1280×720`, `1280×800` (Steam Deck) & `1536×720` (Ultrawide). | `src/ui/shiftward_theme.gd`, `tests/test_ui_layout.gd` (**0 failures across 3 resolutions**) |
| **`godot/godot-shaders`** | Gắn trực tiếp `card_tilt3d.gdshader` lên lá bài Dual-Cast cho hiệu ứng ánh kim foil theo chuột và chạy **Headless Shader Compile Gate** kiểm tra 6/6 `.gdshader`. | `src/ui/card_widget.gd`, `tests/compile_shaders.gd` (**6/6 PASS**) |
| **`disciplines/game-feel` & `genres/card-game`** | Xòe bài hình cánh quạt cong (*arced card fan*), nhấc cao + duỗi thẳng + phóng `1.10×` khi di chuột, **mũi tên nhắm mục tiêu cong Bézier** (*Slay the Spire*-style) đổi màu Amber (Build) ↔ Teal (Shift), bóng mờ hologram của tháp trước khi thả xuống ô, squash-and-stretch khi thả tháp & giật lùi khi bắn, thanh máu Mini-Boss *Anchor Brute* và thanh tiến độ Wave. | `src/view/board_diorama.gd`, `src/ui/card_widget.gd`, `src/view/main_game.gd` |

---

## 2. Danh Sách 16 Asset Tạo Hình Bằng Nano Banana 3 (Đã Qua QA)

- **Hero & Environment (2)**: `bg_citadel_arena.png` (`1280×720`), `key_art_title.png` (`1280×720`, cũng dùng để cắt `media/capsule_616x353_keyart.png` và `media/capsule_231x87_test.png`).
- **4 Sculpted Isometric Towers (`256×256` RGBA)**: `tower_pyro_ballista.png`, `tower_volt_pylon.png`, `tower_cryo_spire.png`, `tower_kinetic_trebuchet.png`.
- **4 Sculpted Isometric Enemies & Mini-Boss (`256×256` RGBA)**: `enemy_crawler.png`, `enemy_sprinter.png`, `enemy_golem.png`, `enemy_boss_anchor_brute.png`.
- **2 Iconic Landmarks (`256×256` RGBA)**: `landmark_core_citadel.png`, `landmark_anchor_pillar.png`.
- **4 Hand-Painted Spell & Rune Card Illustrations (`256×144` RGB)**: `card_magma_sweep.png`, `card_tectonic_surge.png`, `card_overclock_rune.png`, `card_cryo_flux.png`.

---

## 3. Lưu Ý Công Khai AI Trên Steam (Steam Content Survey)

Khác với v0.1 (chỉ dùng hình học vector 0% AI), **v0.2 tích hợp 16 asset hình ảnh tạo bằng Nano Banana 3** đã xử lý hậu kỳ. Khi phát hành trên Steam:
- Tick mục **Pre-Generated AI Content** trong Steamworks Content Survey (hoàn toàn hợp lệ trên Steam) và khai báo minh bạch *"Key art, 2D isometric tower/enemy sprites, and card illustrations were pre-generated using Nano Banana 3 and manually/deterministically post-processed into transparent game assets; gameplay simulation, shaders, and procedural DSP audio contain zero generative AI."*
- Toàn bộ lịch sử nguồn gốc từng tệp đã được ghi đầy đủ trong `assets/asset-manifest.json`.
