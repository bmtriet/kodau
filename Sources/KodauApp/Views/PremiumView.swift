import SwiftUI
import KodauCore

struct LearningPlanView: View {
    @EnvironmentObject private var app: AppState
    @State private var showActivation = false
    private var limit: Int { PremiumLicense.freeLimit }

    var body: some View {
        let words = app.stats.uniqueWordsLearned
        let premium = app.store.isPremium
        let full = app.store.freeLimitReached
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Label(premium ? "Premium · Trọn đời" : "Free · \(limit) từ gốc",
                      systemImage: premium ? "checkmark.seal.fill" : "book.fill")
                    .font(Typography.section).foregroundStyle(Aura.iris)
                Spacer()
                if !premium {
                    Button("Kích hoạt Premium") { showActivation = true }
                        .buttonStyle(AuraButton(compact: true))
                }
            }
            if !premium {
                ProgressView(value: full ? 1 : min(1, Double(words) / Double(limit)))
                    .tint(full ? Color.orange : Aura.iris)
            }
            Text(premium ? "Đã học \(words) từ gốc · Không giới hạn từ mới trên Mac này."
                 : full ? "Đã đạt giới hạn Free. Bạn vẫn gõ và dùng \(words) từ đã lưu. Kích hoạt Premium để học thêm từ mới."
                 : "Đã học \(words)/\(limit) từ gốc. “Bạn” và “bán” tính chung một từ. Từ điển có sẵn không tính vào hạn mức.")
                .font(Typography.caption).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .sheet(isPresented: $showActivation) { PremiumActivation().environmentObject(app) }
    }
}

private struct PremiumActivation: View {
    @EnvironmentObject var app: AppState
    @Environment(\.dismiss) private var dismiss
    @State private var code = ""
    @State private var copied = false
    @State private var error: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            Label("koDau Premium", systemImage: "sparkles").font(Typography.pageTitle)
            Text("Học thêm từ mới không giới hạn. Từ đã học được giữ nguyên. Phí API của Gemini tính riêng.")
            if let device = PremiumLicense.deviceCode {
                Text("Mã máy của bạn").font(Typography.captionMedium)
                HStack {
                    Text(device).font(.system(.body, design: .monospaced)).textSelection(.enabled)
                    Spacer()
                    Button(copied ? "Đã sao chép" : "Sao chép") {
                        NSPasteboard.general.clearContents()
                        copied = NSPasteboard.general.setString(device, forType: .string)
                    }
                }
                Link("Xem giá và mã QR thanh toán ↗", destination: URL(string: "https://kodau.mttp.com.vn/premium.html")!)
                Text("Sau khi thanh toán, gửi mã máy và mã giao dịch đến minhtrietbui@live.com để nhận mã kích hoạt sau khi đối soát. Không gửi khóa Gemini.")
                    .font(Typography.caption).foregroundStyle(.secondary).textSelection(.enabled)
                SecureField("Dán mã Premium bắt đầu bằng KDP1.", text: $code)
                    .textFieldStyle(.roundedBorder).onChange(of: code) { _, _ in error = nil }
            } else {
                Text("Không đọc được mã máy. Vui lòng liên hệ hỗ trợ trước khi thanh toán.")
            }
            if let error { Text(error).font(Typography.caption).foregroundStyle(.orange) }
            HStack {
                Button("Tiếp tục Free") { dismiss() }.keyboardShortcut(.cancelAction)
                Spacer()
                Button("Kích hoạt") {
                    do {
                        guard try PremiumLicense.activate(code) else {
                            error = "Mã không hợp lệ hoặc được cấp cho Mac khác."
                            return
                        }
                        app.store.reloadLicense()
                        guard app.store.isPremium else { error = "Chưa xác minh được quyền trên máy."; return }
                        DistributedNotificationCenter.default().postNotificationName(
                            .init("com.kodau.configDidChange"), object: nil, userInfo: nil, deliverImmediately: true)
                        app.refreshStats()
                        dismiss()
                    } catch { self.error = "Không lưu được mã. Kiểm tra quyền ghi thư mục koDau." }
                }
                .buttonStyle(AuraButton()).keyboardShortcut(.defaultAction)
                .disabled(code.isEmpty || PremiumLicense.deviceCode == nil)
            }
        }
        .fixedSize(horizontal: false, vertical: true).padding(26).frame(width: 492).auraSheet()
    }
}
