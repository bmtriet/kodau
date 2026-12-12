# koDau Premium · Vận hành beta 5

- Free học đến 500 giá trị base_word khác nhau, không tính từ điển có sẵn. Khi đạt ngưỡng, cờ reached được giữ dù xóa dữ liệu học. Không lưu lại từ đã xóa để kiểm soát hạn mức. Bản beta không ngăn việc thay thế cả tệp SQLite hoặc quay về bản cũ.
- Premium mở học từ gốc mới cho từng Mac bằng chữ ký Ed25519. Mã máy KD- được tạo trên máy từ giá trị băm định danh phần cứng. Người dùng chủ động gửi mã. Không gửi nội dung đã gõ hoặc khóa API.
- Giá mở bán 79.000 ₫, nội dung kodau-79. Khoản tài trợ 3.000.000 ₫, nội dung kodau-sponsor. Đối soát thủ công qua minhtrietbui@live.com. Chưa có webhook, cổng tự phục vụ, dùng thử hay chuyển máy tự động.
- Kiểm tra giao dịch đã thực sự ghi có, đúng số tiền và nội dung. Ghi nhận mã giao dịch đã dùng cùng mã máy trong sổ riêng trước khi trả mã. Không lưu dữ liệu khách hàng vào Git. Xác nhận thỏa thuận nhà tài trợ riêng trước khi nhận phí.
- Máy cấp phép giữ khóa riêng trong Keychain cục bộ, mục com.kodau.issuer.ed25519.v1. Giữ tệp thực thi cấp mã ở nơi riêng. Trước khi đổi máy phải có phương án chuyển khóa an toàn hoặc phát hành phiên bản hỗ trợ thêm khóa xác minh. Không tạo lại khóa mới tùy ý.
- Từ thư mục dự án trên máy đã thiết lập, chạy `build/KodauIssuer public` để so khóa công khai với PremiumLicense.issuer, sau đó `build/KodauIssuer issue KD-XXXXXXXXXXXXXXXXXXXXXXXX` với mã máy thật. Chỉ gửi chuỗi KDP1. về đúng email của người mua đã đối soát. Không cần chạy init. Nếu cần dựng lại công cụ, dùng `xcrun swiftc -O scripts/PremiumIssuer.swift -o build/KodauIssuer` và ký lại bằng cùng danh tính cục bộ.
- Người mua vào Từ điển → Kích hoạt Premium → dán mã. Mỗi mã chỉ xác minh được trên máy tương ứng. Giấy phép ngoại tuyến hiện không có cơ chế thu hồi từ xa.

## Ý tưởng giai đoạn sau, chưa phải điều khoản bán hàng



1. Trong bảng điều khiển, khi người dùng chủ động chọn một tiện ích Premium, hiển thị ví dụ đúng ngữ cảnh. Có ba đường ra gồm thử 14 ngày, đã mua và tiếp tục Free. Không mở hộp thoại từ bộ gõ, khi đang gõ hoặc thu âm.
2. Thử không cần thẻ. Bắt đầu khi người dùng xác nhận, dùng ngày hết hạn đã lưu. Hết thử vẫn xem và xuất dữ liệu. Không tự gia hạn. Với MVP chấp nhận rủi ro cài lại để thử thêm.
3. Mua từ app mở trang HTTPS có mã đơn ngẫu nhiên gắn với yêu cầu của máy. Người mua nhập email nhận quyền, kiểm tra giá, hai máy, phí API, chính sách đổi máy và hoàn tiền trước khi tạo VietQR. Mua từ web dùng cùng luồng, có thể kích hoạt sau trên Mac khác.
4. Chỉ sau khi máy chủ xác minh thông báo thanh toán và đối chiếu đúng đơn, số tiền, tiền tệ cùng mã giao dịch, mới chuyển đơn sang đã trả và cấp một giấy phép. Lưu giao dịch, giấy phép và việc gửi email trong cùng giao dịch cơ sở dữ liệu. Sự kiện lặp trả lại kết quả cũ. Không xác nhận dựa trên trang quay về, ảnh chuyển khoản hoặc nút “Tôi đã chuyển”.
5. Với đơn khởi tạo trong app, người dùng xác nhận email bằng mã ngắn hạn, app nhận quyền trên đúng máy khi đơn đã trả. Với đơn mua ngoài web, vào Cài đặt → Premium → Đã mua, nhập email và mã một lần. Không gửi mã bản quyền vĩnh viễn trong URL. Có nút gửi lại và giới hạn số lần thử. Không cần mật khẩu mới.
6. Lưu chứng nhận quyền có chữ ký của máy chủ vào Keychain. App kiểm tra cục bộ bằng khóa công khai, gắn với cặp khóa riêng của bản cài. Không lưu khóa ký của máy chủ trong app. Bộ gõ không gọi mạng để kiểm tra từng phím. Tách hoàn toàn quyền Premium khỏi khóa Gemini và bộ nhớ người dùng.
7. Sau khi kích hoạt, Lifetime dùng ngoại tuyến không hết hạn. Khi đổi máy, đăng nhập bằng mã gửi email, chọn máy muốn gỡ nếu đã đủ hai chỗ, xác nhận chuyển, cấp lại cho máy mới. Dùng định danh ngẫu nhiên và tên máy do người dùng đặt. Cấp lại trên cùng thiết bị không tiêu thêm chỗ. Chuyển bản quyền và nhập bản sao bộ nhớ là hai thao tác riêng.

## Các tình huống cần kiểm thử

| Tình huống | Kết quả mong đợi |
|---|---|
| Chuyển khoản đúng nhưng chậm | Giữ trạng thái chờ, hiển thị mã đơn và cách hỗ trợ, không thúc trả lần hai. |
| Sai số tiền, sai nội dung hoặc thanh toán muộn | Đưa vào hàng đối soát, không tự cấp nhầm. |
| Thông báo lặp hoặc hai máy tranh chỗ cuối | Ràng buộc duy nhất theo giao dịch và đơn, cấp chỗ trong giao dịch có khóa. |
| Email chậm hoặc sai | Gửi lại mã, cho hỗ trợ tra đơn có xác minh, không yêu cầu khóa Gemini. |
| Máy mất hoặc bán | Cho gỡ từ máy mới sau khi xác minh. Máy cũ ngoại tuyến có thể giữ quyền tới khi kết nối lại. |
| Hoàn tiền | Ghi nhận trạng thái thu hồi, ngừng cấp mới, cập nhật máy đã kích hoạt khi liên lạc lại. Không xóa dữ liệu. |
| Dịch vụ cấp phép lỗi | Máy đã kích hoạt giữ quyền. Máy chưa nhận quyền vẫn gõ Free, có thể thử nhận lại. |
| Ngừng vận hành dịch vụ | Trước khi ngừng, phát hành cách chuyển quyền ngoại tuyến cho người đã mua. |

## Thứ tự triển khai

- Giai đoạn thử nội bộ dùng đơn và sự kiện giả, kiểm thử gửi lặp, đổi máy, mất mạng, khôi phục và hoàn tiền. Không thêm kiểm tra quyền vào đường xử lý phím.
- Trước khi bán, hoàn tất ký Developer ID, công chứng Apple, chọn nhà cung cấp đối soát và email, công bố điều khoản Lifetime, hỗ trợ và hoàn tiền. Chạy kiểm thử môi trường thử nghiệm rồi mới bật thanh toán thật.
- Đánh giá tỷ lệ đơn đã trả kích hoạt thành công, thời gian từ khi thanh toán đến lúc dùng được, số yêu cầu trợ giúp và hoàn tiền. Không ghi văn bản, âm thanh, từ điển, khóa API hoặc mã xác minh vào log.
