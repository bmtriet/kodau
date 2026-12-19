# Cùng phát triển koDau

Một câu gõ sai có thể trở thành bài kiểm thử ngăn lỗi quay lại. Bạn có thể viết bằng tiếng Việt hoặc tiếng Anh.

## Góp một câu trong hai phút

1. Mở [mẫu báo lỗi gõ tiếng Việt](https://github.com/bmtriet/kodau/issues/new?template=go-sai.yml).
2. Ghi lại chuỗi phím ban đầu, kết quả nhận được và câu bạn muốn viết. Nếu lỗi phụ thuộc ngữ cảnh, giữ lại vài từ hai bên.
3. Nêu cách gõ, phím chốt câu, phiên bản macOS, phiên bản koDau và tên ứng dụng. Thử lại trong TextEdit nếu thuận tiện.

Ví dụ giả lập với chế độ Thông minh, ngoại tuyến

| Phần cần ghi | Ví dụ |
| --- | --- |
| Đã gõ | `minh muon dat ban toi nay`, sau đó nhấn ⌥Space |
| Nhận được | mình muốn đặt bạn tối nay |
| Mong đợi | mình muốn đặt bàn tối nay |

Chỉ dùng câu tự soạn hoặc dữ liệu bạn có quyền chia sẻ. Hãy thay tên thật, địa chỉ và nội dung riêng tư. Không đăng tệp cấu hình, bộ nhớ cá nhân, khóa API, mã máy, mã kích hoạt, biên lai hay bản ghi âm. Vấn đề có thể làm lộ dữ liệu cần được [báo riêng](SECURITY.md).

## Thêm một câu vào bộ kiểm thử

- Dùng [core.jsonl](Tests/Corpus/core.jsonl) cho lỗi thêm dấu hoặc câu Việt–Anh. Dùng [typos.jsonl](Tests/Corpus/typos.jsonl) khi có lỗi đánh máy.
- Mỗi dòng là một đối tượng JSON UTF-8. Giữ số từ ở đầu vào và đáp án bằng nhau. Tránh câu trùng với ví dụ đã có.

```json
{"raw":"hen nhau o ben pha","expected":"hẹn nhau ở bến phà"}
```

Chạy `make bench ARGS="--limit-failures 5"` trước và sau thay đổi. Ghi kết quả trong pull request. Nếu thay đổi bộ câu, nói rõ số câu thêm hoặc sửa. Đừng cập nhật `baseline.json` chỉ để làm mất cảnh báo.

## Gửi mã

1. Fork repo, clone bản fork và tạo nhánh từ `main`.
2. Dùng macOS 14 trở lên và Xcode 16 trở lên. Chạy `make build` và `make test`. Không cần cài bộ gõ để chạy test.
3. Thêm kiểm thử tái hiện lỗi vào [Tests/KodauCoreTests](Tests/KodauCoreTests) nếu có thể. Ví dụ, chạy riêng `swift test --filter VNIEngineTests` khi Xcode đang là bộ công cụ mặc định.
4. Chạy lại các lệnh trên. Khi thay đổi giao diện hoặc tương tác bàn phím, thử [các bước liên quan trên máy thật](docs/TEST_CHECKLIST.md).
5. Mở pull request về `bmtriet/kodau:main`. Mô tả hiện tượng trước và sau, cách thử và giới hạn còn lại. Gửi các thay đổi độc lập thành các pull request riêng.

Các bài kiểm thử cần chạy được mà không truy cập tài khoản thật. Dùng dữ liệu giả và thư mục tạm. Tránh ghi văn bản, âm thanh và thông tin xác thực vào log. Khi đóng góp mã, bạn đồng ý phát hành phần đóng góp theo [GPL-3.0-only](LICENSE).
