import SwiftUI
import KodauCore

struct GeminiTotalsView: View {
    let estimateVND: String
    let estimateUSD: String
    @AppStorage("gemini.statementTotal.v1") private var stored = Data()
    @State private var editing = false

    private var payment: GeminiPayment? {
        try? JSONDecoder().decode(GeminiPayment.self, from: stored)
    }

    var body: some View {
        let total = payment
        VStack(alignment: .leading, spacing: Space.sm) {
            HStack {
                Label("Tổng chi phí Gemini", systemImage: "creditcard")
                    .font(Typography.section).foregroundStyle(Aura.iris)
                Spacer()
                Button(total == nil ? "Nhập tổng đã trả" : "Cập nhật tổng") { editing = true }
                    .controlSize(.small)
            }
            HStack(alignment: .top, spacing: Space.md) {
                metric("Thêm dấu · Ước tính", estimateVND, estimateUSD + " · từ lần đặt lại gần nhất")
                Divider().frame(height: 58)
                metric("Đã trả cho Gemini", total?.display ?? "Chưa nhập",
                       total.map { "Nhập tay · " + $0.updatedAt.formatted(.dateTime.day().month().year().locale(Locale(identifier: "vi_VN"))) }
                       ?? "Theo sao kê Google")
            }
            Text("Tổng lũy kế không đổi theo bộ lọc bên dưới. Ước tính chưa gồm chép lời. Khoản thực trả do bạn nhập và chỉ lưu trên máy.")
                .font(Typography.caption).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .kodauCard()
        .sheet(isPresented: $editing) {
            PaymentEditor(existing: total, stored: $stored)
        }
    }

    private func metric(_ title: String, _ value: String, _ note: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(Typography.captionMedium).foregroundStyle(.secondary)
            Text(value).font(Typography.metric).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
            Text(note).font(Typography.caption).foregroundStyle(Aura.dim)
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct PaymentEditor: View {
    @Environment(\.dismiss) private var dismiss
    let existing: GeminiPayment?
    @Binding var stored: Data
    @State private var amount = ""
    @State private var currency = GeminiPayment.Currency.vnd
    @State private var confirmRemoval = false
    @State private var saveFailed = false

    var body: some View {
        let parsed = GeminiPayment(input: amount, currency: currency)
        VStack(alignment: .leading, spacing: Space.md) {
            Text("Tổng đã trả cho Gemini").font(Typography.pageTitle)
            Text("Nhập tổng lũy kế sau hoàn tiền. Mỗi lần lưu sẽ thay tổng cũ. Nếu dùng chung tài khoản Google Cloud, chỉ tính các khoản xác định được của Gemini.")
                .fixedSize(horizontal: false, vertical: true)
            Link("Mở Google Cloud Billing → Transactions ↗", destination: URL(string: "https://console.cloud.google.com/billing")!)
            HStack {
                TextField(currency == .vnd ? "Ví dụ 125000" : "Ví dụ 5,25", text: $amount)
                    .accessibilityLabel("Số tiền đã trả")
                Picker("Tiền tệ", selection: $currency) {
                    Text("VND").tag(GeminiPayment.Currency.vnd)
                    Text("USD").tag(GeminiPayment.Currency.usd)
                }.pickerStyle(.segmented).labelsHidden().frame(width: 126)
            }
            if saveFailed {
                Text("Chưa lưu được số tiền. Hãy thử lại.").foregroundStyle(.red)
            } else if let parsed {
                Text("Tổng mới  \(parsed.display)").monospacedDigit()
            } else {
                Text(currency == .vnd ? "Nhập số đồng nguyên, không có dấu phân cách." : "Nhập USD với tối đa hai số lẻ, không tách hàng nghìn.")
                    .font(Typography.caption).foregroundStyle(.secondary)
            }
            HStack {
                if existing != nil {
                    Button("Xóa số đã nhập", role: .destructive) { confirmRemoval = true }
                }
                Spacer()
                Button("Hủy") { dismiss() }.keyboardShortcut(.cancelAction)
                Button("Lưu tổng") {
                    guard let parsed, let data = try? JSONEncoder().encode(parsed) else {
                        saveFailed = true
                        return
                    }
                    stored = data
                    dismiss()
                }.disabled(parsed == nil).keyboardShortcut(.defaultAction)
            }
        }
        .frame(width: 434).padding(24)
        .onAppear {
            amount = existing?.editable ?? ""
            currency = existing?.currency ?? .vnd
        }
        .alert("Xóa tổng thực trả đã nhập trên máy?", isPresented: $confirmRemoval) {
            Button("Hủy", role: .cancel) {}
            Button("Xóa", role: .destructive) { stored = Data(); dismiss() }
        }
    }
}
