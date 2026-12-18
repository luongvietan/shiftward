# DAY 1 — CLEAN-ROOM REFERENCE ANALYSIS NOTES (`SHIFTWARD`)

- **Ngày thực hiện**: `2026-12-18`
- **Quy trình tuân thủ**: Dual-Firewall Clean-Room (`04_REA_RESEARCH/RESEARCH_PRIORITY.md`) — 100% quan sát thiết kế ở mức khái niệm/hành vi công khai (Black-Box); **0% trích xuất mã nguồn, hằng số, công thức bí mật hay tài sản bản quyền**.

---

## 1. 3 Bài học UX Cốt lõi Cần Giữ (Abstract Principles)
1. **Dự đoán Đường đi Tức thì (Live Path Preview — từ dòng Mazing TD như *Emberward*)**: Người chơi cần nhìn thấy đường đi mới của quái *trước khi* thả tay đặt/trượt khối để biến quyết định thành chiến thuật thay vì đoán mò.
2. **Phản hồi Xúc giác & Nhịp Leo Cao độ (Tactile Card Juice — từ *Balatro*)**: Lá bài nghiêng nhẹ theo chuột, nhảy khỏi tay dứt khoát, âm thanh combo tăng đều theo thang bán cung (`+1 semitone/step`) và số sát thương phóng to khi kích nhân hệ số giúp trò chơi tối giản animation vẫn cực kỳ "đã tay".
3. **Thông số Minh bạch & Không Tường Chữ (*Into the Breach* / *Slay the Spire*)**: Mọi hiệu ứng trạng thái và cộng hưởng hiển thị ngay trên bàn cờ bằng đường nối hình học + nhãn ngắn ≤12 từ + Nested Keyword Tooltip; người chơi hiểu vòng lặp cốt lõi trong 60 giây đầu mà không cần đọc hộp thoại dài.

## 2. 3 Nỗi đau Lớn của Đối thủ mà `SHIFTWARD` Giải quyết Trực diện
1. **Tắc đường Mê cung / Kẻ địch Phá Mê cung ức chế**: Giải quyết bằng **`BfsPathValidator` `<0.1ms`** kiểm tra 2 bất biến (Cổng thông Lõi + Mọi quái đang sống thông Lõi) trước khi thực thi cú trượt; không bao giờ có quái dịch chuyển bỏ qua mê cung một cách bất công.
2. **70% Thời gian Ngồi Xem Thụ động trong Wave**: Giải quyết bằng **Dual-Cast Cards** (mọi lá bài vừa có thể Xây Tháp, vừa có thể đốt để **Trượt Hàng/Cột hoặc Xoay 2×2 ngay giữa wave** trong chế độ **Tactical Slow-Mo `0.25×`**).
3. **Spam Trượt Câu giờ Vô hạn (Infinite Kiting) & Thiếu Lý do Thay đổi Bố cục**: Giải quyết bằng cặp cơ chế đối trọng: **Heated Axis** (trục vừa trượt nóng lên: lần 2 tốn `+1⚡`, lần 3 khóa `Overheated` trong 6s) kết hợp phần thưởng bùng nổ **Faultline Overclock `×3.0` (4.0s)** khi cú trượt ghép mới ≥3 tháp khác hệ thành đường thẳng hoặc hình chữ L.
