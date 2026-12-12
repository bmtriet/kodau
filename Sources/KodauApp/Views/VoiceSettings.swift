import SwiftUI
import AVFoundation
import KodauCore

struct VoiceSettings: View {
    @EnvironmentObject private var appState: AppState
    @ObservedObject var voice: VoiceDictation
    @State private var showMemory = false
    @State private var trusted = SecureInputMonitor.isAccessibilityTrusted(prompt: false)
    @State private var mic = AVCaptureDevice.authorizationStatus(for: .audio)
    @State private var editing: TranscriptionModel?
    @State private var key = ""
    @State private var error = ""
    @State private var pendingGoogle: TranscriptionModel?
    @State private var groq = VoiceKeys.hasKey(.groq)
    @State private var xai = VoiceKeys.hasKey(.xai)

    var body: some View {
        if showMemory {
            VoiceMemoryView(library: voice.library) { showMemory = false }
        } else {
            voicePage
        }
    }

    private var voicePage: some View {
        PageScaffold("Giọng nói", subtitle: "Đọc tiếng Việt và tiếng Anh trong mọi ứng dụng.") {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    recorder
                    VoiceMemoryLink(library: voice.library) { showMemory = true }
                    models
                    safety
                }.padding(.horizontal, Space.lg).padding(.bottom, 24)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            trusted = SecureInputMonitor.isAccessibilityTrusted(prompt: false)
            mic = AVCaptureDevice.authorizationStatus(for: .audio)
        }
        .onChange(of: appState.showAPIKeyDialog) { _, open in
            if !open, let choice = pendingGoogle {
                if appState.config.hasAPIKey { voice.select(choice) }
                pendingGoogle = nil
            }
        }
        .sheet(item: $editing, onDismiss: { key = ""; error = "" }) { choice in
            VStack(alignment: .leading, spacing: 16) {
                Label("Kết nối \(choice.provider.rawValue)", systemImage: "key.fill").font(Typography.section)
                Text("Khóa sẽ được lưu trong Keychain trên máy này. Khi bạn chép lời bằng \(choice.title), Kodau gửi bản ghi tới \(choice.provider.rawValue).")
                    .foregroundStyle(Aura.muted).fixedSize(horizontal: false, vertical: true)
                SecureField(choice.provider == .groq ? "Khóa Groq · gsk_…" : "Khóa xAI · xai-…", text: $key)
                    .textFieldStyle(.roundedBorder).controlSize(.large)
                if !error.isEmpty { Text(error).foregroundStyle(.orange) }
                HStack {
                    Link("Lấy khóa API ↗", destination: URL(string: choice.provider == .groq ? "https://console.groq.com/keys" : "https://console.x.ai/")!)
                    Spacer()
                    Button("Hủy") { editing = nil }.keyboardShortcut(.cancelAction)
                    Button("Lưu và chọn") { save(choice) }.buttonStyle(AuraButton(compact: true)).disabled(key.isEmpty)
                }
            }.padding(24).frame(width: 450).auraSheet()
        }
    }

    private var recorder: some View {
        VStack(alignment: .leading, spacing: 15) {
            HStack {
                Label("Chép lời toàn hệ thống", systemImage: "waveform").font(Typography.section)
                Spacer()
                ForEach(["⌃ Control","⌥ Option","D"], id: \.self) { name in
                    Text(name).font(Typography.captionMedium).foregroundStyle(Aura.muted)
                        .padding(.horizontal, 8).padding(.vertical, 4).background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 6))
                }
                Toggle("Bật chép lời", isOn: $voice.enabled).toggleStyle(.switch).labelsHidden()
            }
            if voice.enabled {
                Divider()
                HStack {
                    AuraSegments(items: DictationMode.allCases, selection: $voice.mode) {
                        switch $0 {
                        case .automatic: return "Tự động"
                        case .hold: return "Giữ để nói"
                        case .toggle: return "Bấm để bật/tắt"
                        }
                    }
                    Spacer()
                    Button { voice.preview() } label: { Label("Xem thử và kéo", systemImage: "play.fill") }
                        .buttonStyle(AuraButton(compact: true)).disabled(voice.testing)
                    Button { voice.preview(reset: true) } label: {
                        Image(systemName: "arrow.up.right.square").font(.system(size: 15))
                    }.buttonStyle(AuraButton(primary: false, compact: true)).help("Đặt lại khung ở góc trên bên phải")
                }
                Group {
                    switch voice.mode {
                    case .automatic: Text("Bấm nhanh để bật/tắt. Giữ từ 0,35 giây rồi thả để dừng.")
                    case .hold: Text("Giữ ⌃⌥D khi nói. Thả phím để dừng và chép lời.")
                    case .toggle: Text("Bấm ⌃⌥D để bắt đầu. Bấm lần nữa để dừng và chép lời.")
                    }
                }.foregroundStyle(Aura.muted)
                if voice.conflict { Text("Phím tắt đang được ứng dụng khác sử dụng.").foregroundStyle(.orange) }
                if appState.config.brainStrategy == .offlineOnly {
                    Text("Chép lời tạm dừng trong chế độ 100% offline.").foregroundStyle(.orange)
                }
                if mic == .denied || mic == .restricted {
                    Button("Mở quyền micrô trong Cài đặt hệ thống…") {
                        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone") {
                            NSWorkspace.shared.open(url)
                        }
                    }
                }
            }
        }.padding(18).auraPanel(20, highlight: true)
    }

    private func configured(_ model: TranscriptionModel) -> Bool {
        switch model.provider {
        case .google: return appState.config.hasAPIKey
        case .groq: return groq
        case .xai: return xai
        }
    }

    private func configure(_ model: TranscriptionModel) {
        if model.provider == .google {
            pendingGoogle = model
            appState.showAPIKeyDialog = true
        } else {
            key = ""
            error = ""
            editing = model
        }
    }

    private func save(_ model: TranscriptionModel) {
        let clean = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard model.provider.accepts(clean) else { error = "Khóa không đúng định dạng của \(model.provider.rawValue)."; return }
        guard VoiceKeys.save(clean, provider: model.provider) else { error = "Không lưu được khóa vào Keychain."; return }
        if model.provider == .groq { groq = true } else { xai = true }
        voice.select(model)
        editing = nil
    }

    private var models: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Model chép lời").font(Typography.section)
                Spacer()
                Text("Giá tham khảo · Gói trả phí").foregroundStyle(Aura.dim).font(Typography.caption)
            }
            ForEach(TranscriptionModel.allCases) { item in modelRow(item) }
            Text("Mỗi lượt chỉ gửi âm thanh đến dịch vụ bạn chọn. Google tính theo token. Groq tính ít nhất 10 giây mỗi lượt. Phí chép lời chưa nằm trong thống kê thêm dấu.")
                .font(Typography.caption).foregroundStyle(Aura.muted).fixedSize(horizontal: false, vertical: true)
        }
    }

    private func modelRow(_ item: TranscriptionModel) -> some View {
        let selected = item == voice.model
        let ready = configured(item)
        return HStack(alignment: .top, spacing: 13) {
            Button {
                if ready { voice.select(item) } else { configure(item) }
            } label: {
                HStack(alignment: .top, spacing: 13) {
                    Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(selected ? Aura.ice : Aura.dim).font(.system(size: 18))
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 8) {
                            Text(item.title).font(.system(size: 14,weight:.semibold))
                            Text(item.provider.rawValue).font(Typography.caption).foregroundStyle(Aura.muted)
                            if item == .gemini {
                                Text("Đề xuất").foregroundStyle(Aura.ice).font(.system(size:11, weight:.medium))
                                    .padding(.horizontal, 7).padding(.vertical, 2).background(Aura.ice.opacity(0.12), in: Capsule())
                            }
                        }
                        Text(item.guidance).font(.system(size: 12.5)).lineSpacing(2)
                            .foregroundStyle(Aura.muted).fixedSize(horizontal: false, vertical: true)
                    }.frame(maxWidth:.infinity,alignment:.leading)
                }.contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityAddTraits(selected ? .isSelected : [])
            VStack(alignment:.trailing,spacing:9) {
                Link(destination:item.link) {
                    HStack(spacing:4) {
                        Text(item.price).font(Typography.captionMedium).multilineTextAlignment(.trailing)
                            .fixedSize(horizontal:false,vertical:true)
                        Image(systemName:"arrow.up.right").font(.system(size:10))
                    }.foregroundStyle(selected ? Aura.ice : Aura.iris)
                }.frame(maxWidth:154,alignment:.trailing)
                if selected || !ready {
                    Button(ready ? "Đổi khóa" : "Nhập khóa") { configure(item) }
                        .buttonStyle(.plain).font(Typography.captionMedium).foregroundStyle(ready ? Aura.muted : Aura.ice)
                }
            }
        }
        .padding(15)
        .background(selected ? Aura.ice.opacity(0.065) : Color.clear, in: RoundedRectangle(cornerRadius: 15))
        .auraPanel(15, highlight:selected)
    }

    private var safety: some View {
        VStack(alignment:.leading, spacing:14) {
            Toggle("Tự dán vào ô đang soạn", isOn:$voice.autoPaste).toggleStyle(.switch)
            Text("Kết quả được sao chép vào bảng nhớ tạm. Bạn có thể dán bằng ⌘V. Kodau không tự gửi tin nhắn.")
                .font(Typography.caption).foregroundStyle(Aura.muted)
            if voice.autoPaste && !trusted {
                Button("Mở quyền Trợ năng để tự dán…") { appState.openAccessibilitySettings() }
            }
            Divider()
            HStack {
                Button(voice.testing ? "Dừng kiểm tra" : "Thử bảo vệ ô mật khẩu") { voice.testProtection() }
                    .buttonStyle(AuraButton(primary: false, compact: true))
                Text(voice.testing ? voice.testResult : "90 giây · Không bật mic")
                    .font(.caption).foregroundStyle(Aura.muted)
            }
        }.kodauCard()
    }
}
