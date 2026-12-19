![koDau · Bộ gõ tiếng Việt mã nguồn mở cho macOS. Chào bạn, tôi muốn bán cái bàn.](docs/media/kodau-community.svg)

# koDau

**Gõ không dấu, viết xen tiếng Anh hoặc đọc để chép lời trên Mac.** koDau hỗ trợ VNI, Telex và học từ những lần bạn sửa. Mã nguồn Swift của bộ gõ và ứng dụng đều có ở đây.

[![GPLv3](https://img.shields.io/badge/license-GPLv3-8754d2)](LICENSE)
[![macOS 14+](https://img.shields.io/badge/macOS-14%2B-272638)](https://kodau.mttp.com.vn/#tai-ve)
[![Swift](https://github.com/bmtriet/kodau/actions/workflows/swift.yml/badge.svg)](https://github.com/bmtriet/kodau/actions/workflows/swift.yml)

[Thử gõ trên web](https://kodau.mttp.com.vn/#go-thu) · [Tải cho Mac](https://kodau.mttp.com.vn/#tai-ve) · [Xem video 26 giây](https://kodau.mttp.com.vn/assets/koDau.mp4?v=voice) · [Góp một câu thử](CONTRIBUTING.md) · [Báo lỗi](https://github.com/bmtriet/kodau/issues/new/choose)

## Từ một chữ “ban”

Bạn thử gõ `Chao ban, toi muon ban cai ban` trên [bản demo](https://kodau.mttp.com.vn/#go-thu). Trong cùng một câu, chữ `ban` có ba cách đọc. Những từ đứng cạnh giúp koDau chọn **bạn**, **bán** và **bàn**.

Chúng mình muốn koDau hiểu cả những cách nói mà nhóm phát triển chưa từng gặp. Nếu bộ gõ hiểu sai một câu, bạn có thể giúp bằng cách [gửi một ví dụ đã thay thông tin riêng tư](https://github.com/bmtriet/kodau/issues/new?template=go-sai.yml). Bạn có thể tham gia ngay cả khi chưa từng viết Swift.

| Bạn muốn | Cách thử |
| --- | --- |
| Gõ VNI hoặc Telex | Thử `tie6ng1 Vie6t5` hoặc `tieengs Vieetj` để viết “tiếng Việt”. |
| Chỉnh một từ | Chọn gợi ý bằng ⌥1 đến ⌥5. Nhấn ⌥Esc để hoàn tác khi từ vẫn đang soạn. |
| Đọc thay cho gõ | Giữ Control + Option + D để nói, thả phím để chép lời. Để rảnh tay, bấm một lần để bắt đầu và bấm lần nữa để dừng. |
| Dạy koDau một tên riêng | Trong **Giọng nói → Bộ nhớ giọng nói**, thêm `clip bò` → `ClipBo` rồi thử “Mở clip bò”. |

[![Giao diện Gõ thử trong koDau](website/assets/smart.webp)](docs/HUONG_DAN.md)

## Tự dựng từ mã nguồn

Dùng Mac chạy macOS 14 trở lên và Xcode 16 trở lên có Swift Testing. Các lệnh sau chạy tại máy, không cần khóa API, mã Premium hay chứng chỉ phát hành.

```sh
git clone https://github.com/bmtriet/kodau.git
cd kodau
make build
make test
make bench ARGS="--limit-failures 3"
```

Để mở bảng điều khiển, chạy `make app` rồi `open build/Kodau.app`. Để cài nguồn nhập, xem [hướng dẫn cài từ mã nguồn](docs/HUONG_DAN.md). Tránh cài đồng thời bản dành riêng cho tài khoản và bản toàn máy.

**Bản tải sẵn 1.2.0 beta 5** chưa được ký bằng Developer ID Installer và chưa được Apple công chứng. Nếu macOS chặn cài đặt, hãy giữ nguyên thiết lập bảo mật.

## Cộng đồng có thể giúp gì?

- **Người dùng** có thể [báo lỗi gõ](https://github.com/bmtriet/kodau/issues/new?template=go-sai.yml) hoặc thử trên TextEdit, Chrome và ứng dụng chat.
- **Người làm ngôn ngữ** có thể bổ sung câu tiếng Việt, từ địa phương và câu Việt–Anh vào [bộ câu kiểm thử](Tests/Corpus).
- **Lập trình viên** có thể bắt đầu ở [bộ thêm dấu](Sources/KodauCore/Engine), [VNI và Telex](Sources/KodauCore/VNI), [nguồn nhập macOS](Sources/KodauIM) hoặc [giao diện SwiftUI](Sources/KodauApp).

Xem [cách gửi thay đổi](CONTRIBUTING.md), [quy tắc cộng đồng](CODE_OF_CONDUCT.md) và [cách báo lỗi bảo mật riêng tư](SECURITY.md).

## Dữ liệu và dịch vụ AI

VNI, Telex và từ điển cục bộ dùng được ngoại tuyến. Chọn **Dùng 100% Offline trước** nếu bạn chưa muốn kết nối AI. Khi dùng dịch vụ trực tuyến, phần văn bản hoặc âm thanh cần xử lý sẽ được gửi tới nhà cung cấp bạn chọn. Chép lời cần mạng, quyền mic và khóa API riêng. Nhà cung cấp có thể tính phí.

[Thiết lập Gemini](https://kodau.mttp.com.vn/gemini.html) · [Cách koDau học và lưu dữ liệu](docs/HUONG_DAN.md) · [Góc nhìn tác giả và phép thử trên 243 câu](https://kodau.mttp.com.vn/goc-nhin-tac-gia.html)

## Mã nguồn mở và bản phát hành chính thức

Bạn có thể đọc, sửa, tự dựng và phân phối lại mã nguồn koDau theo [GNU GPL phiên bản 3](LICENSE) (`GPL-3.0-only`). Khi phân phối bản đã chỉnh sửa, hãy giữ giấy phép và cung cấp mã nguồn tương ứng theo GPLv3. Phông chữ Be Vietnam Pro có [giấy phép SIL OFL riêng](website/assets/OFL.txt). Hãy ghi rõ tên bản fork để người dùng biết ai phát hành.

Bản chính thức có [Free và Premium](https://kodau.mttp.com.vn/premium.html). Free học tối đa 500 từ gốc cá nhân. Premium mở giới hạn học trên máy được kích hoạt. Mã nguồn ở đây chứa cả hai chế độ. Khóa riêng dùng để ký mã kích hoạt do bên phát hành giữ ngoài Git.

[Nhật ký thay đổi](CHANGELOG.md) · [Tài trợ cho koDau](https://kodau.mttp.com.vn/premium.html#sponsor)
