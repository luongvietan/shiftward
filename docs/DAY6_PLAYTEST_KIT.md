# SHIFTWARD — Day 6 External Blind Playtest Kit (Gate 1 Validation)

> **Mục tiêu Day 6**: Kiểm chứng tín hiệu gameplay thực tế từ **8–12 người chơi ngoài (blind playtesters)** chưa từng xem tài liệu thiết kế của *SHIFTWARD*.  
> **Nguyên tắc nhận thức luận (Section 26)**: Mọi kết quả định lượng Q1–Q7 & Q9 phải đến từ **người chơi thực tế**, KHÔNG dùng kết quả nội bộ hay bot Monte Carlo để thay thế cho phản hồi người chơi.

---

## 1. Gói Phân Phối Build (Distribution Bundle)

- **WebGL Instant Play (ưu tiên hàng đầu — ma sát thấp nhất)**: Upload `builds/shiftward_v0.1_web_itchio.zip` lên itch.io (chế độ *Unlisted / Restricted* hoặc *Playtest Draft*, tick **"This file will be played in the browser"**, viewport `1280×720`, KHÔNG cần SharedArrayBuffer vì đã export `web_nothreads`!).
- **Windows x64 Native Fallback**: Đính kèm `builds/shiftward_v0.1_win64.zip` (`Shiftward.exe`, ~70 MB) cho tester muốn chạy native 60 FPS không qua trình duyệt.
- **Cold Hook Assets**:
  - `media/shiftward_3s_hook.gif` (3.8s GIF — dùng cho bài post tuyển tester trên Reddit & Discord; không kèm text giải thích luật chơi để test khả năng tự hiểu trong 10 giây!).
  - `media/shiftward_10s_clutch.mp4` (10.0s clip có âm thanh procedural — dùng cho bài tuyển trên Discord / X / YouTube Shorts).

---

## 2. Kịch Bản Tuyển Tester (Copy-Paste Ready)

### A. Reddit (`r/roguelikedev`, `r/TowerDefense`, `r/DestroyMyGame`)
> **Title**: `[Playtest / Feedback] I built a 7-day playable WebGL prototype mixing Roguelike Deckbuilder + Sliding-Slab Tower Defense (SHIFTWARD) — tear it apart!`
>
> **Body**:
> Hey folks! I spent 7 days building a playable prototype of **SHIFTWARD** — a 6×6 sliding-slab roguelike tower defense where **every card is Dual-Cast**: drop it on a raised slab to **Build/Merge a tower**, or drop it on a teal **Rail Handle (◀ ▶)** to **slide the entire row of slabs mid-combat** and snap 3 different tower tags together for a **×3.0 Faultline Overclock**.
>
> - **Play right in browser (5–10 min run, 5 waves + Mini-Boss, no login):** `[INSERT ITCH.IO LINK]`
> - **GIF preview:** `[ATTACH media/shiftward_3s_hook.gif]`
>
> **What I need ruthless feedback on:**
> 1. Did you figure out how to **Shift slabs** without reading a manual?
> 2. Did triggering **Overclock ×3.0** feel satisfying — or confusing/fiddly?
> 3. Would you actually play a second run or wishlist a full Steam release (\$12.99–\$14.99)?
>
> At the end of your run, there is a **"Copy Telemetry JSON"** button on the scorecard (100% anonymous run stats: builds, shifts, overclocks, HP). Paste it with your thoughts if you're willing — brutal honesty appreciated!

### B. Discord (Indie Game Dev / Roguelike Deckbuilder / TD Servers)
> Testing a 7-day playable browser prototype (**SHIFTWARD** — *Into the Breach* tectonic board shifting × *Slay the Spire* dual-cast deckbuilder × TD).
> 5–10 min browser run, zero install: `[ITCH.IO LINK]`
> Looking for 5–8 blind playtesters — drop your honest reaction + 1 thing that annoyed you most!

---

## 3. Quy Trình Quan Sát Blind Screen-Share (3–5 Phiên Live Discord, 15 phút/người)

1. **QUY TẮC VÀNG — IM LẶNG TUYỆT ĐỐI**: KHÔNG giải thích luật chơi, KHÔNG chỉ chỗ bấm, KHÔNG cứu người chơi khi họ lúng túng trong 90 giây đầu. Yêu cầu tester bật chế độ *"Think Aloud"* (nói to suy nghĩ).
2. **Bấm giờ & ghi chú các mốc bắt buộc**:
   - `T_first_build`: Bao lâu sau khi vào game thì tester đặt tháp đầu tiên? (Mục tiêu `< 30s`).
   - `T_first_shift`: Bao lâu sau thì tester tự kéo trượt slab lần đầu? (Mục tiêu `< 90s`).
   - `T_first_overclock`: Tester có tự nhận ra vòng vàng + banner `OVERCLOCK x3.0 READY!` trước khi thả tay không?
   - **Khoảnh khắc khựng (Friction Points)**: Có bị nhầm lẫn mũi tên Rail? Có quên dùng Slow-Mo? Có cố block kín đường và thấy thông báo `PATH BLOCKED!` dễ hiểu không?
   - **Phản ứng cảm xúc thật**: Khi Overclock ×3.0 nổ sóng chấn động + chime tăng bán âm, tester có phản ứng tích cực tự nhiên (*"oh nice!"*, *"whoa"*) không?
3. **Cold 10-Second GIF Comprehension Test (10–15 người mới chưa chơi game)**:
   - Cho xem duy nhất `media/shiftward_3s_hook.gif` (không tiêu đề, không giải thích).
   - Hỏi đúng 1 câu: *"Theo bạn, trò chơi này thuộc thể loại gì và người chơi vừa làm gì trong clip?"*
   - Đạt chuẩn nếu **≥70%** trả lời đúng cả 2 vế: *"Tower Defense / đặt tháp"* + *"Trượt bàn cờ / đẩy hàng để combo/buff tháp"*.

---

## 4. Biểu Mẫu Khảo Sát 5 Câu (Google Form / Typeform)

1. **Trong 60 giây đầu, bạn có tự hiểu cách vừa Xây Tháp vừa Trượt Bàn Cờ bằng cùng 1 lá bài không?**
   - `[ ]` Rất rõ ngay lập tức (`5`)
   - `[ ]` Hiểu sau 1–2 lần thử (`4`)
   - `[ ]` Hơi rối lúc đầu (`3`)
   - `[ ]` Khó hiểu, phải đoán mò (`2`)
   - `[ ]` Không hiểu (`1`)
2. **Khoảnh khắc nào khiến bạn thấy thú vị nhất (nếu có)?** *(Trả lời ngắn)*
3. **Điểm gì làm bạn khó chịu, rối rắm hoặc muốn tắt game nhất?** *(Trả lời ngắn)*
4. **Sau lượt chơi đầu tiên, bạn có tự muốn bấm "Play Again" để thử build/combo khác không?**
   - `[ ]` Có, tôi đã chơi thêm 1+ lượt ngay
   - `[ ]` Có, tôi muốn chơi lại khi có thêm nội dung
   - `[ ]` Trung lập
   - `[ ]` Không
5. **Nếu bản đầy đủ trên Steam có 15+ tháp, 80+ thẻ bài, 3 Act & Boss với đồ họa trau chuốt hơn, mức giá nào khiến bạn cân nhắc Wishlist/mua?**
   - `[ ]` \$14.99+
   - `[ ]` \$9.99–\$12.99
   - `[ ]` \$4.99–\$7.99
   - `[ ]` Chỉ chơi nếu miễn phí / Không quan tâm
6. *(Tùy chọn)* **Dán chuỗi Telemetry JSON từ nút `COPY TELEMETRY JSON` ở màn hình kết thúc:** *(Đoạn văn)*
