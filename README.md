# Kodau — Bộ gõ Tiếng Việt Không Dấu + Tiếng Anh Tự Học (macOS)

**Kodau** là ứng dụng bộ gõ macOS giúp bạn gõ **tiếng Việt không dấu** và **tiếng Anh xen kẽ (code-switching)** một cách tự nhiên mà không cần chuyển đổi ngôn ngữ, hỗ trợ **VNI và Telex**, tạm dừng khi nhận diện ô mật khẩu, và tự học văn phong cá nhân theo lộ trình để đạt **100% Offline không cần gọi API**.

[Lịch sử thay đổi](CHANGELOG.md) · [Bộ cài cho Mac](https://kodau.mttp.com.vn/#tai-ve) · [Hướng dẫn Gemini](https://kodau.mttp.com.vn/gemini.html)

## 1.2.0 beta 5

- [Free và Premium](https://kodau.mttp.com.vn/premium.html) dùng chung bộ cài. Free học 500 từ gốc, sau đó giữ dữ liệu và dừng học từ gốc mới. Premium kích hoạt theo máy. Không bao gồm phí API.
- Thông tin đối soát và công cụ cấp mã nằm trong [hướng dẫn nội bộ](docs/PREMIUM.md).

### Các tính năng từ beta 4

- Trong **Thống kê**, chi phí ước tính dựa trên token thêm dấu, chưa gồm chép lời. Dùng **Nhập tổng đã trả** để ghi riêng tổng lũy kế từ sao kê Google bằng VND hoặc USD. Dữ liệu lưu trên máy.
- **Giọng nói** cho phép sửa, kiểm tra, xuất và nhập bộ nhớ dùng chung cho các mô hình chép lời.
- Trang tĩnh trong `website/` phục vụ tại `https://kodau.mttp.com.vn/`. Khi phát hành, sao chép nội dung thư mục này sang vùng chuẩn bị. Chỉ đưa bộ cài .pkg hiện hành và tệp .pkg.sha256 tương ứng từ `build/packages/` vào `assets/`. Đối chiếu SHA-256 và kiểm tra nút tải trước khi phát hành. Sau khi chuyển phiên bản, gỡ các bộ cài cũ cùng mã băm khỏi các thư mục phát hành trên VPS. Kiểm tra URL cũ trả 404 hoặc 410 và URL mới tải được đúng tệp. Chỉ công khai vùng chuẩn bị, giữ riêng mã nguồn Swift và tài liệu nội bộ.

## Video giới thiệu

[![Xem video giới thiệu Kodau](docs/media/kodau-promo-poster.jpg)](docs/media/kodau-promo.mp4)

*Bấm vào ảnh để xem video (46 giây): gõ không dấu → dấu tự hiện, tiếng Anh giữ nguyên, chọn từ khác bằng ⌥1…⌥5, và bảng điều khiển Kodau.*

## Ảnh chụp màn hình

| Gõ thử | Từ điển |
|---|---|
| ![Gõ thử](docs/media/screenshots/go-thu.png) | ![Từ điển](docs/media/screenshots/tu-dien.png) |
| **Thống kê** | **Cài đặt** |
| ![Thống kê](docs/media/screenshots/thong-ke.png) | ![Cài đặt](docs/media/screenshots/cai-dat.png) |

## Tính năng nổi bật

1. **Chế độ Thông minh (Smart Mode — Không dấu + Tự nhận diện Anh/Việt)**
   - Gõ không dấu tiếng Việt (`hom nay toi di lam va review PR cho team`) → tự phục hồi thành `hôm nay tôi đi làm và review PR cho team`.
   - Gõ tiếng Anh hoàn chỉnh (`I want to ship this macOS app today`) → tự nhận diện tiếng Anh và giữ nguyên 100%.
   - **VNI ghi đè tức thì (Inline VNI Override)**: Ngay trong chế độ Không dấu, nếu gặp từ khó bạn vẫn có thể gõ VNI (`tie6ng1`, `ban5`, `d9uoc75`) → chuyển dấu ngay và dạy lại não cục bộ với độ ưu tiên cao nhất.
2. **Chế độ VNI và Telex**
   - Đầy đủ dấu thanh (`1` sắc, `2` huyền, `3` hỏi, `4` ngã, `5` nặng, `0` xóa dấu), mũ/móc/trăng/đ (`6`, `7` tự ghép `uo7`→`ươ`, `8`, `9`), nhấn đúp để hoàn tác (`a11`→`a1`), đặt dấu kiểu mới/cũ (`hòa`/`hoà`).
   - Telex dùng `s/f/r/x/j` cho dấu thanh, `aa/ee/oo/aw/ow/uw/dd` cho chữ có dấu và `z` để bỏ dấu thanh. Ví dụ `tieengs Vieetj` → `tiếng Việt`.
   - Kodau có thể học từ vựng khi bạn gõ bằng VNI hoặc Telex để dùng trong chế độ Thông minh.
3. **Lộ trình tự học hướng tới 100% Offline**
   - Sử dụng **Gemini (`gemini-3.5-flash-lite` mặc định**, hỗ trợ chọn `gemini-2.5-flash-lite`, `gemini-2.5-flash`, `gemini-2.0-flash`, `gemini-1.5-flash` hoặc tên model tùy chỉnh) làm bộ não hỗ trợ giai đoạn đầu.
   - Tự động lưu Unigram, Bigram, Trigram, Cụm câu (Phrase Memory) và mọi lần bạn chỉnh sửa vào SQLite cục bộ (`~/Library/Application Support/Kodau/kodau_brain.sqlite`).
   - Hỗ trợ **dán bài viết Facebook / ghi chú / email** để học nhanh văn phong cá nhân (tự động lọc bỏ link, hashtag và dòng UI rác).
   - Hỗ trợ xuất dataset định dạng **JSONL** để fine-tune mô hình cục bộ về sau.
4. **An toàn tuyệt đối cho ô nhập mật khẩu trên macOS**
   - Tự động phát hiện **Secure Event Input** (`Carbon.IsSecureEventInputEnabled()`) và **AXSecureTextField** (Accessibility API).
   - Khi bạn focus vào ô mật khẩu: bộ nhớ đệm bị xóa sạch, toàn bộ phím đi thẳng vào ô mật khẩu không qua xử lý, **không lưu log, không gửi API**, biểu tượng thanh menu chuyển sang `🔒`, và tự phục hồi trơn tru ngay khi rời ô mật khẩu (không bao giờ bị treo hay khóa bộ gõ).

## Cách Kodau học (theo ngữ cảnh, không phải "thay thế")

Kodau không lưu luật kiểu "`ban` luôn là `bạn`". Mỗi lần học, nó ghi nhận **từ đó trong ngữ cảnh nào**:

| Ngữ cảnh | Ví dụ được ghi nhớ |
|---|---|
| Từ bên trái (bigram) | `chào` → `ban` = **bạn** |
| 2 từ bên trái (trigram) | `tôi muốn` → `ban` = **bán** |
| Từ bên phải (`next_bigrams`) | `ban` + `hàng` = **bán**, `ban` + `ơi` = **bạn** |
| Đầu câu (`<s>`) | `<s>` → `mo` = **Mô** |
| Cả cụm câu (phrase memory) | `chao ban nhe` → **chào bạn nhé** |

- **Lời sửa của bạn** (⌥1..5, gõ VNI xen kẽ, ⌥Esc, toast "Học từ này") được cộng điểm mạnh và gắn cờ *user-verified* trên các mục ngữ cảnh ở trên.
- **Unigram** (từ đứng một mình) chỉ là xác suất nền yếu, không bao giờ mang cờ ghi đè. Vì thế sửa `bàn` trong "cái bàn gỗ" không làm "chào bạn" thành "chào bàn".
- **Gemini**: mọi câu Gemini khôi phục được chưng cất vào đúng các bảng ngữ cảnh này, nên càng dùng thì càng ít phải gọi API.

## Chép lời trên toàn hệ thống

Mở Kodau.app rồi đặt con trỏ trong ô nhập ở ứng dụng bất kỳ. Ở chế độ **Tự động**, bấm nhanh **Control + Option + D** để bắt đầu và bấm lần nữa để dừng. Hoặc giữ từ 0,35 giây và thả để chép lời. Có thể chọn riêng **Giữ để nói** hoặc **Bấm để bật/tắt** trong Cài đặt. Bấm **×** hoặc chuyển ứng dụng khi đang ghi để bỏ bản ghi. Kodau tự dừng sau khoảng 5 phút.

Khung giọng nói nằm ở góc trên bên phải. Kéo khung để lưu vị trí. **Xem thử và kéo** phát hiệu ứng minh họa trong 25 giây, không bật mic. **Về góc phải** đặt lại vị trí. Sóng khi ghi phản hồi theo âm lượng, khi xử lý hiển thị chuyển động chờ.

Chọn **Giọng nói** trên thanh bên để đổi cách ghi, xem thử khung và chọn model. Bấm **Thử bảo vệ ô mật khẩu** rồi chọn ô cần kiểm tra. Trong 90 giây, Kodau chỉ kiểm tra chế độ nhập bảo mật, vai trò ô qua Trợ năng và danh sách ứng dụng ngoại lệ. Không nhập mật khẩu thật. Một số ô tùy biến có thể không báo trạng thái bảo mật.

Khi có quyền Trợ năng, tính năng tự dán chỉ áp dụng nếu vẫn ở ô soạn ban đầu. Kết quả thay thế nội dung clipboard và có thể dán bằng ⌘V. Kodau không nhấn Enter. Hãy để Kodau.app chạy sau khi đóng cửa sổ.

### Bộ nhớ giọng nói

Mở **Giọng nói → Bộ nhớ giọng nói** để quản lý những cụm hay bị nghe nhầm. Ví dụ, thêm `clip bò` → `ClipBo` rồi thử câu `Mở clip bò` ngay trong bảng này. Mỗi cặp áp dụng một lần trên kết quả của mọi model, trước khi sao chép hoặc dán. Kodau ưu tiên cụm dài nhất, khớp nguyên từ, phân biệt dấu tiếng Việt nhưng không phân biệt chữ hoa và chữ thường. Chọn một cụm đủ rõ nghĩa vì lựa chọn áp dụng trong mọi ứng dụng.

Khi **Tự dán** và **Hỏi khi nhận ra từ vừa sửa** đang bật, Kodau dùng quyền Trợ năng để kiểm tra vùng vừa dán trong tối đa 60 giây. Sửa một từ hoặc cụm ngắn, dừng một chút và chọn **Ghi nhớ** khi thấy yêu cầu xác nhận. Đổi ứng dụng hoặc bắt đầu lượt nói khác sẽ kết thúc phiên kiểm tra. Nếu ứng dụng không cung cấp vùng văn bản qua Trợ năng, đoạn chép lời quá dài hoặc chỉ sao chép vào clipboard, hãy tự thêm cặp từ trong Kodau.

**Chuyển sang Mac mới.** Chọn **Xuất JSON** để lưu một lần hoặc **Chọn thư mục sao lưu** để tự cập nhật tệp khi bộ nhớ thay đổi. Có thể chọn iCloud Drive nếu muốn tệp có mặt trên thiết bị khác. Trên Mac mới, chọn **Nhập** và kiểm tra những cặp được thêm hoặc có cách viết khác. Mặc định giữ lựa chọn trên máy hiện tại. Có thể hoàn tác thao tác gần nhất trong phiên đang chạy. Đây là sao lưu một chiều, mỗi máy tạo một tệp riêng.

Tệp JSON chứa các cặp từ đã xác nhận dưới dạng văn bản không mã hóa. Nên lưu tệp ở nơi riêng tư. Âm thanh, toàn bộ bản chép lời, khóa API và dữ liệu học gõ phím không nằm trong tệp. Bộ nhớ cục bộ nằm ở `~/Library/Application Support/Kodau/voice-memory.json`.

### Chọn model chép lời

| Model | Khi nào dùng | Khóa |
|---|---|---|
| [Gemini Transcribe 1](https://aistudio.google.com/docs/models/gemini-transcribe-1) | Mặc định cho câu Việt–Anh và thuật ngữ | Google AI Studio |
| [Gemini 3.5 Flash-Lite](https://aistudio.google.com/docs/models/gemini-3.5-flash-lite) | Thử với ghi chú ngắn. Đọc lại vì model đa năng có thể diễn đạt lại câu | Google AI Studio |
| [Whisper Large V3 Turbo](https://console.groq.com/docs/speech-to-text) | Ưu tiên tốc độ và chi phí | Groq |
| [Whisper Large V3](https://console.groq.com/docs/speech-to-text) | Khi muốn thử bản đầy đủ để so độ chính xác với Turbo | Groq |
| [Grok Voice Transcribe 2.0](https://docs.x.ai/developers/pricing) | Thử cho hội thoại, khi nói lẫn nhiều ngôn ngữ | xAI |

Hai model Gemini dùng khóa Google hiện có. Khóa Groq và xAI được lưu riêng trong Keychain. Chọn dịch vụ khác sẽ thay nơi nhận âm thanh. Kodau lưu lựa chọn trên máy và không tự chuyển sang nhà cung cấp khác khi gặp lỗi. Giá trong giao diện là giá tham khảo cho gói trả phí. Phí chép lời chưa nằm trong thống kê thêm dấu. Chế độ 100% offline chặn chép lời. Kodau xóa bản ghi tạm sau khi dừng hoặc hủy.

## Sửa nhanh trong VNI và Telex

Khi dùng nguồn nhập Kodau của macOS, hãy thử gõ `to6i khogn` bằng VNI và dừng khoảng 0,4 giây trước dấu cách cuối. Khi có gợi ý, nhấp vào **không** hoặc nhấn **⌥1**. Nhấn **⌥Esc** trước khi chốt từ để hoàn tác cả lựa chọn và việc học. Gõ tiếp để bỏ qua gợi ý. Thanh gợi ý ưu tiên hiện cạnh con trỏ, dùng vị trí dưới màn hình khi ứng dụng không cung cấp được tọa độ. Trong Chrome và Electron, khi chọn bằng chuột chữ có thể cập nhật ở lần nhấn phím tiếp theo.

- **Cài đặt → Bộ gõ → Gợi ý sửa nhanh trong VNI và Telex** bật sẵn. Gợi ý chạy trên máy cho từ viết thường chưa có dấu, có từ đứng trước, khi Kodau nhận ra lỗi gõ hoặc đã học cách đặt dấu trong cụm đó. Chế độ **Chỉ thêm dấu** bỏ qua sửa lỗi chính tả.
- Khi học từ VNI và Telex được bật, Kodau ghi nhận lựa chọn sau khi chốt từ. Tần suất gõ thông thường không được coi là xác nhận. Một sửa đổi rõ ràng được ưu tiên trong cùng ngữ cảnh, kể cả khi Kodau đã nhớ cả câu trước đó.
- **Cài đặt → Nâng cao → Tự nhớ khi chỉ sửa dấu trong cùng ngữ cảnh** mặc định tắt. Bình thường, chọn **Học từ này** hoặc **⌥↩** sau khi gõ lại một từ đã chốt. Bật tùy chọn để bỏ qua bước xác nhận khi Kodau thấy rõ từ trước và sau khi sửa cùng các từ lân cận không đổi. **Hoàn tác** trong 5 giây hủy việc ghi nhớ, giữ nguyên chữ trong tài liệu.

## Phím tắt toàn hệ thống

- `Ctrl + Shift + Space` đổi chế độ theo vòng `Thông minh (KD) → VNI → Telex → Tiếng Anh (EN)`.
- `Option + 1 ... 5`: Chọn nhanh phương án dấu khác trên thanh gợi ý (Candidate HUD) và dạy cho AI
- `Option + Esc`: Hoàn tác lần chuyển dấu gần nhất (giữ nguyên chữ gốc/tiếng Anh và dạy cho AI)

Trong menu nguồn nhập, chọn **Cài đặt Kodau…** để mở thẳng phần cấu hình. Chọn **VNI**, **Telex** hoặc **Thông minh** để đổi kiểu gõ. **Tắt bộ gõ** chuyển sang tiếng Anh và **Bật bộ gõ** khôi phục kiểu gõ tiếng Việt gần nhất.

Khi Kodau đang ở phía trước, nhấn **⌘,** để mở Cài đặt. Nếu muốn mở từ thanh menu bằng một cú nhấp đúp, bật **Cài đặt → Hệ thống → Hiện biểu tượng riêng của Kodau**. Trên biểu tượng riêng, nhấp một lần để xem menu nhanh hoặc nhấp chuột phải để xem ngay. Biểu tượng nguồn nhập do macOS quản lý vẫn hoạt động như cũ.

## Build & Chạy ứng dụng

```bash
make signing   # 1 lần duy nhất: tạo chứng chỉ ký cục bộ để macOS giữ quyền Trợ năng qua các lần build
make test      # chạy unit test (tự dùng Xcode nếu có — CommandLineTools thiếu module Testing)
make install   # build + cài bộ gõ KodauIM vào ~/Library/Input Methods và đóng gói build/Kodau.app
open build/Kodau.app
```

Checklist chạy thử trên máy thật: [docs/TEST_CHECKLIST.md](docs/TEST_CHECKLIST.md).

## Bật bộ gõ Kodau (đường gõ chính)

1. `make install` để cài bộ gõ **KodauIM** vào `~/Library/Input Methods`.
2. **System Settings → Keyboard → Input Sources → Edit… → + → Tiếng Việt → "Kodau" → Add**.
3. Chọn Kodau trên menu nguồn nhập liệu (hoặc bấm **"Chọn Kodau ngay"** trên Dashboard).
   Không cần quyền Trợ năng; macOS tự tắt bộ gõ trong ô mật khẩu.
4. Lần đầu mở `Kodau.app`, chọn **Dùng 100% Offline trước** hoặc dán khóa Google AI Studio của bạn, bấm **Kiểm tra kết nối** rồi lưu. Có thể mở lại bằng ⌘K. Google có thể tính phí.

**Chế độ cũ (tuỳ chọn):** Cài đặt → *Đường gõ* → "Chế độ cũ: chặn phím toàn hệ thống". Chế độ này cần quyền Trợ năng và
sửa chữ bằng phím Backspace giả lập — chỉ dùng cho app mà bộ gõ không hoạt động tốt.

## Đóng gói cho macOS

Trên Mac có Xcode, dùng `make package-beta` để tạo bộ cài thử nghiệm trong `build/packages/` và mã SHA-256. Lệnh này không cài app, không dừng bộ gõ và không đăng ký nguồn nhập trên máy dựng. Bản beta dùng chữ ký ad hoc cho hai tệp thực thi. Tệp .pkg chưa được ký bằng Developer ID Installer và chưa được công chứng. macOS có thể chặn bộ cài tải từ Internet.

Bản phân phối cần chứng chỉ Developer ID Application và Developer ID Installer cùng hồ sơ Keychain của notarytool. Đặt biến `KODAU_APP_ID`, `KODAU_PKG_ID` bằng tên đầy đủ của từng chứng chỉ và `KODAU_NOTARY_PROFILE` bằng tên hồ sơ. `make package-release` ký, gửi gói tới Apple, đính kèm vé công chứng và kiểm tra Gatekeeper. Không lưu mật khẩu trong kho mã.

Bộ cài ghi `/Applications/Kodau.app` và `/Library/Input Methods/KodauIM.app` cho toàn máy, cần tài khoản quản trị. Không dùng song song với bản cài riêng trong `~/Library/Input Methods`. Lưu công việc rồi thoát Kodau trước khi cài. Sau khi đăng nhập lại, thêm Kodau trong Cài đặt hệ thống → Bàn phím → Nguồn nhập → Sửa → + → Tiếng Việt. Mở Kodau để kiểm tra chế độ gõ. Có thể chọn “Dùng 100% Offline trước” mà không nhập khóa.

Nếu có nhà tài trợ, đặt logo PNG đã được duyệt trong `Sponsors/`, dùng tên thương hiệu làm tên tệp. Phát hành lại để cập nhật mục Giới thiệu. Bản cũ giữ logo gắn trong ứng dụng. Không có yêu cầu mạng từ bộ gõ để tải logo.
