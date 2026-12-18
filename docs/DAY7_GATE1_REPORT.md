# SHIFTWARD — Day 7 Gate 1 Validation Report (Prototype v0.1)

> **Ngày đánh giá kỹ thuật**: `2026-12-18`  
> **Project Path**: `d:\gamstu\shiftward\`  
> **Engine & Target**: Godot `4.7.2` Stable (`GL Compatibility`, Pure Typed GDScript 2.0 `SimCore` + Windows x64 + WebGL `itch.io` no-threads)  
> **Nguyên tắc nhận thức luận (Section 26)**: Báo cáo này **tách bạch tuyệt đối** giữa:
> 1. **Bằng chứng kỹ thuật & mô phỏng định lượng đã chạy kiểm chứng trực tiếp** (`VERIFIED FACT` / `CALCULATED RESULT` — Unit Tests, BFS Latency Benchmark, 300-Run Headless Monte Carlo Balance Sim, Visual Inspection, Windows `.exe` + Live Browser WebGL Tests); và
> 2. **Chỉ số trải nghiệm & nhu cầu mua từ người chơi ngoài (Q1–Q7, Q9)** — hiện ở trạng thái **`PENDING EXTERNAL HUMAN PLAYTEST (n = 0/8–12)`**. Tuyệt đối KHÔNG bịa số liệu người chơi hay dùng bot nội bộ để tự tuyên bố `FULL GO`.

---

## 1. Trạng Thái Hiện Tại & Quyết Định Gate 1

| Hạng mục | Trạng thái | Kết luận |
|---|---|---|
| **Technical & Build Readiness (Q8)** | **PASS (100% VERIFIED)** | Đã hoàn thành đầy đủ playable prototype 5-wave + Mini-Boss + Dual-Cast + Overclock ×3.0 + Export Windows & WebGL + Media Hook trong phạm vi thiết kế 7 ngày. |
| **Core Balance & Anti-Exploit Invariants** | **PASS (300-Run Monte Carlo)** | Static `PURE_BUILD` = **0.0% win**, blind `SHIFT_SPAM` = **2.0% win**, `TACTICAL_OVERCLOCK` = **67.0% win** (`7.1/15` HP trung bình). |
| **External Blind Playtest (Q1–Q7, Q9)** | **PENDING (`0 / 8–12` testers)** | Cần đẩy `builds/shiftward_v0.1_web_itchio.zip` lên itch.io và thu thập dữ liệu từ 8–12 người chơi ngoài theo `docs/DAY6_PLAYTEST_KIT.md`. |
| **Khuyến nghị Gate 1 hiện tại** | **`READY FOR EXTERNAL PLAYTEST (HOLD FULL PRODUCTION GO)`** | Chưa mở khóa full production 4–6 tháng cho đến khi hoàn tất vòng test 8–12 blind testers và chốt đủ ngưỡng Q1–Q7. |

---

## 2. Bằng Chứng Kỹ Thuật & Cân Bằng Đã Kiểm Chứng (`VERIFIED FACT`)

### A. Kiến Trúc & Kiểm Thử Tự Động (`tests/run_core_tests.gd`)
- **Kết quả**: **`35 PASSED | 0 FAILED`** (`CORE_TESTS_EXIT=0`).
- **Phạm vi kiểm chứng**:
  - Bảng 6×6 bất biến (`Spawn (0,2)`, `Anchor (2,2)`, `Goal (5,2)`, 5 hàng trượt tự do `0,1,3,4,5`).
  - **Reverse BFS Anti-Blocking Benchmark (500 lần liên tiếp)**: độ trễ trung bình **`0.0268–0.0336 ms/call`** (nhanh hơn 3× so với trần ngân sách `<0.10 ms/call` trong TDD).
  - Bắt buộc từ chối mọi thao tác Shift làm tắc đường (`PATH_BLOCKED`) hoặc cô lập quái (`ENEMY_TRAPPED`).
  - Hệ thống **Heated Axis** (`Cold 0E -> Heated +1E -> Overheated Locked`) ngăn chặn tuyệt đối infinite-kiting.
  - **Passive Conduits** (`+15% DMG` & tag bonus) và **Faultline Overclock ×3.0–6.0** (Line Triad & L-Triad 3 tag khác nhau, `+45% Armor Pierce`, Seismic Pulse).
  - **6-Phase Damage Pipeline** khớp chính xác toán học (cả nhánh không Shock `= 60` và có Shock+Overclock `= 68`).
  - **Tower Merge Lv1 → Lv2 → Lv3**, **Wave 5 Mini-Boss Anchor Brute** (`<=50%` HP phát cảnh báo 2s rồi khóa cứng 1 hàng 4s), và **Deterministic Seeded Replay Equivalence** (2 lần chạy cùng seed cho kết quả khớp từng đơn vị HP/Gold/Kill).

### B. Kết Quả 300-Run Headless Monte Carlo Balance Simulator (`tests/run_balance_sim.gd`)
Chạy 300 ván đầy đủ (100 seed độc lập × 3 chiến thuật bot) sau 2 vòng tinh chỉnh dữ liệu JSON (`data/towers.json`, `data/enemies.json`, `data/waves.json`):

| Chiến thuật Bot (100 runs mỗi bot) | Win Rate | Wave TB | HP còn lại (khi thắng) | Builds TB | Shifts TB (% tổng hành động) | Overclocks TB | Nhận định thiết kế |
|---|---:|---:|---:|---:|---:|---:|---|
| **`PURE_BUILD`** *(Không bao giờ Shift)* | **0.0%** | `4.85` | `0.0 / 15` | `19.1` | `0.0 (0.0%)` | `0.0` | **ĐẠT**: Qua được W1–W3 nhưng vỡ trận trước Golem giáp dày W4 & Anchor Brute W5 → Shift & Overclock là bắt buộc, không thể spam tháp thụ động! |
| **`SHIFT_SPAM`** *(Spam Shift mù, ít xây tháp)* | **2.0%** | `3.44` | `1.5 / 15` | `3.4` | `12.6 (78.5%)` | `2.4` | **ĐẠT**: Heated Axis + áp lực quái triệt tiêu hoàn toàn exploit kéo dài đường vô tận! |
| **`TACTICAL_OVERCLOCK`** *(Build + Shift + Overclock ×3)* | **67.0%** | `4.97` | **`7.1 / 15`** | `11.8` | `15.0 (55.9%)` | `15.0` | **ĐẠT CHUẨN VÀNG**: Nằm gọn trong vùng ngọt `65%–85%` Win Rate & thắng kịch tính với `~7/15` Core HP! |

### C. Sản Xuất Asset, Steam Zero-AI-Disclosure & Build Export
- **Zero-AI-Disclosure Steam Compliance**: **100% ĐẠT** — toàn bộ hình ảnh là procedural 2.5D isometric vector + 6 GLSL shaders (`conduit_arc`, `slab_heat`, `ghost_path_scroll`, `card_tilt3d`, `hit_flash`, `tactical_vignette`); toàn bộ **18 SFX + 1 BGM loop** (`assets/audio/`) được tổng hợp hoàn toàn bằng DSP toán học (`tools/generate_audio.py`), 0% AI art/audio trong build.
- **Visual & Readability Inspection**: Đã kiểm tra trực quan toàn bộ 7 ảnh `1280×720` (`media/shot_01..07`) và ảnh thu nhỏ Steam Small Capsule `231×87px` (`media/capsule_231x87_test.png`) — đọc rõ tức thì bàn cờ 2.5D, mũi tên đường đi, vòng sóng Overclock ×3.0 và tinh thể Core.
- **Media Marketing Assets**:
  - `media/shiftward_3s_hook.gif`: **`0.92 MB`** (`< 8 MB` chuẩn Reddit/Discord/Steam).
  - `media/shiftward_10s_clutch.mp4`: **`2.83 MB`** (`1280×720` H.264 + AAC âm thanh đồng bộ).
- **Standalone Export Verification**:
  - **Windows x64** (`builds/shiftward_v0.1_win64.zip`, `36.76 MB`): Đã chạy smoke-test trực tiếp `Shiftward.exe` (`ExitCode = 0`, render đủ 7 state PNG không lỗi).
  - **HTML5/WebGL itch.io** (`builds/shiftward_v0.1_web_itchio.zip`, `10.19 MB`, `web_nothreads` không cần SharedArrayBuffer): Đã chạy và tương tác thật trên trình duyệt qua máy chủ HTTP cục bộ (`0` JS/WebGL/Godot runtime errors; phát hiện và đã vá triệt để lỗi font emoji WebGL `[?]` sang ký tự ASCII chuẩn WebGL).

---

## 3. Bảng Điểm 9 Câu Hỏi Validation (`Q1–Q9`) — Chờ Điền Từ 8–12 Blind Playtesters

| # | Câu hỏi Validation (Section 26) | Ngưỡng PASS | Kết quả hiện tại | Trạng thái |
|---|---|---|---|---|
| **Q1** | Người chơi có tự hiểu mechanic Dual-Cast & Shift trong 60s không? | ≥ 75% tự Shift < 90s không cần nhắc | *Chờ dữ liệu blind playtest (`n = 0/8–12`)* | `PENDING` |
| **Q2** | Gameplay có hấp dẫn khi dùng đồ họa geometric tối giản không? | ≥ 70% đánh giá ≥ 4/5 về cảm giác chơi | *Chờ dữ liệu blind playtest (`n = 0/8–12`)* | `PENDING` |
| **Q3** | Người chơi có muốn hoàn thành hết 5 wave lượt đầu không? | ≥ 75% chơi hết lượt 1 (không bỏ giữa W1–W2) | *Chờ dữ liệu blind playtest (`n = 0/8–12`)* | `PENDING` |
| **Q4** | Người chơi có chủ động bấm **Play Again** sau lượt 1 không? | ≥ 50% tự nguyện chơi ≥ 2 lượt | *Chờ dữ liệu blind playtest (`n = 0/8–12`)* | `PENDING` |
| **Q5** | Điểm khác biệt có truyền đạt trong 10 giây không? (Cold GIF test) | ≥ 70% người mới hiểu đúng từ `shiftward_3s_hook.gif` | *Chờ khảo sát cold GIF (`n = 0/10–15`)* | `PENDING` |
| **Q6** | Gameplay có tạo được clip hấp dẫn không? | Có GIF < 8MB + MP4 10s rõ Overclock ×3 | **`0.92 MB` GIF + `2.83 MB` MP4 + Capsule `231×87` đã kiểm chứng** | **PASS (Technical)** / Chờ CTR thực tế |
| **Q7** | Người chơi có quan tâm mức giá dự kiến \$12.99–\$14.99 không? | ≥ 40% chọn mức giá ≥ \$9.99–\$14.99 | *Chờ khảo sát 5 câu (`n = 0/8–12`)* | `PENDING` |
| **Q8** | AI & quy trình kỹ thuật có giúp đạt tốc độ sản xuất đúng ngân sách không? | Hoàn thành prototype playable + export trong ~35h & \$0 cash | **35/35 tests PASS, 300-run balanced, Win + WebGL exported, \$0 cash spent** | **PASS (VERIFIED)** |
| **Q9** | Có thể hoàn thành bản Full Release trong ngân sách 4–6 tháng không? | Khối lượng kỹ thuật kiểm soát tốt + không có rủi ro kiến trúc chặn | *SimCore tách lớp sạch sẽ & data-driven 100%; cần cộng thêm phản hồi UX từ Q1–Q4 để chốt scope cuối* | `CONDITIONAL PASS` |

---

## 4. Các Bước Tiếp Theo Để Mở Khóa Full Production (`GO`)

1. Upload `builds/shiftward_v0.1_web_itchio.zip` lên itch.io (chế độ playable-in-browser `1280×720`).
2. Đăng bài tuyển 8–12 blind testers trên `r/roguelikedev`, `r/TowerDefense` và 2–3 server Discord indie dùng sẵn copy trong `docs/DAY6_PLAYTEST_KIT.md` + đính kèm `media/shiftward_3s_hook.gif`.
3. Quan sát 3–5 phiên screen-share không can thiệp, thu thập chuỗi **Telemetry JSON** từ nút `COPY TELEMETRY JSON` ở màn hình kết thúc.
4. Điền bảng Q1–Q7 & Q9 ở trên:
   - **Nếu ≥ 6/7 tiêu chí Q1–Q7 ĐẠT** → **FULL GO** bước vào Vertical Slice & mở trang Steam Coming Soon.
   - **Nếu Q1 thất bại (tester rối cách kéo Shift)** → dành 2–3 ngày tinh chỉnh UX Rail/Tutorial rồi re-test 5 người mới.
   - **Nếu Q4 < 25% và phản hồi chung là *"thích chơi TD tĩnh hơn, ngại trượt bàn cờ"*** → kích hoạt **KILL / PIVOT CRITERIA**, dừng dự án sớm trước khi đốt 500 giờ sản xuất.
