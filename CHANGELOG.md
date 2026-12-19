# Lịch sử thay đổi của Kodau

## Mở mã nguồn · 19/12/2026

- Công bố mã nguồn koDau theo GPL-3.0-only. Bổ sung hướng dẫn đóng góp, mẫu báo lỗi tiếng Việt và kênh báo lỗi bảo mật riêng.
- Thêm quy trình build, kiểm thử và đo độ chính xác ngoại tuyến trên macOS cho các thay đổi vào nhánh main.
- Giữ nguyên bộ cài 1.2.0 beta 5 và các gói Free, Premium.

## 1.2.0 beta 5 — 12/12/2026

- Free học tối đa 500 từ gốc cá nhân. Biến thể dấu và chữ hoa không tốn thêm chỗ. Từ đã học, dữ liệu cũ vượt ngưỡng và khả năng gõ, sửa, xuất vẫn được giữ.
- Dùng chung hạn mức giữa app, bộ gõ và nạp văn bản. Sau khi đạt ngưỡng, xóa từ hay đặt lại không mở thêm lượt học. Bộ nhớ giọng nói riêng không bị xóa.
- Xem tiến độ ở thanh bên, Từ điển, Thống kê hoặc Cài đặt. Premium cho phép học tiếp bằng mã ký riêng cho Mac, kiểm tra ngoại tuyến.
- Giá mở bán 79.000 ₫. Đối soát và cấp mã thủ công qua email. Bộ cài beta chưa ký bằng Developer ID và chưa được Apple công chứng.

## 1.2.0 beta 4 — 12/12/2026

- Thống kê hiển thị riêng chi phí thêm dấu ước tính từ lần đặt lại gần nhất và tổng thực trả từ sao kê Google. Có thể nhập, sửa hoặc xóa số lũy kế bằng VND hoặc USD trên máy. Đặt lại token vẫn giữ số thực trả.
- Thêm liên kết hướng dẫn tạo khóa Gemini từ hộp nhập API Key và nhắc về phí. Chi phí ước tính chưa bao gồm chép lời.
- Bộ cài beta chưa ký bằng Developer ID và chưa được Apple công chứng.

## 1.2.0 beta 3 — 12/12/2026

- Thêm bộ cài Universal cho Intel và Apple Silicon, hỗ trợ macOS 14 trở lên. Bộ cài thử nghiệm chưa có chữ ký Developer ID và chưa được Apple công chứng.
- Thêm mục Giới thiệu koDau và nhà tài trợ trong menu ứng dụng. Chỉ dùng logo đóng gói sẵn.
- Hướng dẫn nhận lại nguồn nhập sau khi đăng nhập lại.

- Bộ nhớ giọng nói dùng chung cho mọi model. Khi bạn sửa một cụm vừa chép lời trong ô hỗ trợ, Kodau hỏi trước khi ghi nhớ. Có thể thêm, sửa, tìm, xóa, hoàn tác và thử cặp từ trên máy.
- Xuất hoặc nhập bộ nhớ bằng JSON, xem trước xung đột và tùy chọn tự cập nhật bản sao trong thư mục riêng.

## 1.1.0 — 12/12/2026

Bản dựng 2 dành cho Kodau và bộ gõ KodauIM trên macOS.

### Tính năng mới

- Nhấn **⌃⌥D** để nhập bằng giọng nói trong các ô soạn thảo được hỗ trợ. Có thể giữ để nói, bấm để bật/tắt hoặc dùng chế độ tự động. Khung thu âm có thể kéo và nhớ vị trí.
- Chọn mô hình chép lời của Google, Groq hoặc xAI trong **Giọng nói**. Mỗi lựa chọn có gợi ý sử dụng và giá tham khảo. Âm thanh được gửi đến nhà cung cấp đã chọn. Chế độ 100% offline tạm dừng chép lời.
- Khi dùng VNI hoặc Telex, dừng một chút trước khi chốt từ để xem gợi ý sửa trên máy. Nhấp vào gợi ý hoặc nhấn **⌥1** để chọn. Nhấn **⌥Esc** để hoàn tác trước khi chốt từ.
- Trong **Cài đặt → Nâng cao**, có thể bật tự ghi nhớ khi sửa dấu trong cùng ngữ cảnh. Mặc định Kodau hỏi trước khi học. Người dùng có 5 giây để hủy việc ghi nhớ.

### Giao diện và thao tác

- Bảng điều khiển và thanh gợi ý dùng giao diện Aura. Cài đặt được chia theo nhóm, có trang riêng cho giọng nói.
- Menu nguồn nhập của Kodau còn năm lệnh gồm Cài đặt, VNI, Telex, Thông minh và bật/tắt bộ gõ.
- Mở Cài đặt bằng **⌘,** trong Kodau hoặc nhấp đúp vào biểu tượng riêng của ứng dụng khi đã bật biểu tượng này.

### Sửa lỗi

- Ưu tiên lựa chọn vừa xác nhận trong đúng ngữ cảnh khi khôi phục câu cũ. Sửa từ thứ hai bằng cách gõ lại không còn làm mất lần sửa trước.
- Tách tần suất gõ VNI và Telex khỏi lựa chọn đã xác nhận. Bộ sửa không còn bỏ qua một lỗi chỉ vì người dùng đã gõ sai ba lần.

### Lưu ý

- Trong Chrome và ứng dụng dùng Electron, thay đổi khi nhấp chuột chọn gợi ý có thể hiện ở lần nhấn phím tiếp theo.
