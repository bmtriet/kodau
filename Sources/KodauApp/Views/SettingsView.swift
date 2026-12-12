import SwiftUI
import KodauCore

/// Native macOS settings screen: grouped `Form` with short footers and tooltips instead of
/// long help paragraphs.
public struct SettingsView: View {
    @EnvironmentObject private var appState: AppState

    private enum GroupName: String, CaseIterable {
        case typing = "Bộ gõ", keys = "Phím tắt", brain = "AI và offline", system = "Hệ thống", advanced = "Nâng cao"
    }
    @State private var category: GroupName = .typing
    @State private var protectedWordsInput = ""
    @State private var newBundleID: String = ""
    @State private var showResetConfirm: Bool = false
    @State private var customGeminiModelInput: String = ""
    @State private var isUsingCustomModel: Bool = false
    @State private var menuBarTitleInput = ""

    private var defaultGeminiModel: String {
        AppConfig.availableGeminiModels.first ?? "gemini-3.5-flash-lite"
    }

    private let quickExcludePresets: [(name: String, bundleID: String)] = [
        ("Terminal", "com.apple.Terminal"),
        ("iTerm2", "com.googlecode.iterm2"),
        ("VS Code", "com.microsoft.VSCode"),
        ("Xcode", "com.apple.dt.Xcode")
    ]

    public init() {}

    public var body: some View {
        PageScaffold("Cài đặt", subtitle: "Tùy chỉnh bộ gõ và cách Kodau xử lý văn bản.") {
            AuraSegments(items: GroupName.allCases, selection: $category) { $0.rawValue }
                .padding(.horizontal, Space.lg)
            Form {
                if category == .typing {
                    Section { LearningPlanView() }
                    typingSection
                    Section {
                        Button { appState.selectedTab = .voice } label: {
                            HStack {
                                Label("Nhập bằng giọng nói", systemImage: "waveform").foregroundStyle(Aura.ice)
                                Spacer()
                                Text(appState.voice.model.title).foregroundStyle(Aura.muted)
                                Image(systemName: "chevron.right").foregroundStyle(Aura.dim)
                            }.contentShape(Rectangle())
                        }.buttonStyle(.plain)
                    }
                } else if category == .keys {
                    shortcutsSection
                } else if category == .brain {
                    brainSection
                } else if category == .system {
                    inputSourceSection
                } else {
                    advancedSection
                    dataSection
                }
            }
            .id(category)
            .formStyle(.grouped)
            .scrollContentBackground(.hidden)
        }
        .alert("Xóa toàn bộ bộ nhớ đã học?", isPresented: $showResetConfirm) {
            Button("Hủy", role: .cancel) {}
            Button("Xóa toàn bộ", role: .destructive) {
                appState.store.resetAllData()
                appState.refreshStats()
            }
        } message: {
            Text("Từ vựng, cụm từ và số lượt chuyển đổi sẽ bị xóa vĩnh viễn. Khóa API và trạng thái đã chạm giới hạn Free được giữ nguyên.")
        }
    }

    // MARK: - Gõ phím

    private var typingSection: some View {
        Section("Gõ phím") {
            Toggle("Bật bộ gõ Kodau", isOn: Binding(
                get: { appState.config.isInputEnabled },
                set: { enabled in
                    if enabled != appState.config.isInputEnabled { appState.toggleInputEnabled() }
                }
            ))
            .help("Bật lại để tiếp tục dùng chế độ tiếng Việt gần nhất.")

            Picker("Chế độ gõ", selection: Binding(
                get: { appState.config.typingMode },
                set: { appState.setMode($0) }
            )) {
                ForEach(TypingMode.allCases) { mode in
                    Text(mode.displayName).tag(mode)
                }
            }
            .help("⌃⇧Space để chuyển nhanh giữa Thông minh, VNI, Telex và Tiếng Anh.")

            Picker("Thêm dấu", selection: Binding(
                get: { appState.config.triggerMode },
                set: { appState.setTriggerMode($0) }
            )) {
                ForEach(ConversionTriggerMode.allCases) { mode in
                    Text(mode.displayName).tag(mode)
                }
            }
            .help("⌥Space luôn thêm dấu ngay cho dòng đang gõ.")

            if appState.config.triggerMode == .punctuationOrPause {
                sliderRow(
                    title: "Thời gian dừng để thêm dấu",
                    valueText: String(format: "%.2f giây", Double(appState.config.idleConversionMilliseconds) / 1000.0),
                    help: "Sau khoảng thời gian này không gõ, Kodau tự thêm dấu cho đoạn đang viết."
                ) {
                    Slider(
                        value: Binding(
                            get: { Double(appState.config.idleConversionMilliseconds) },
                            set: {
                                appState.config.idleConversionMilliseconds = Int($0.rounded())
                                appState.saveConfig()
                            }
                        ),
                        in: 500...3000,
                        step: 250
                    )
                }
            }

            Toggle("Hiện thanh gợi ý sửa từ", isOn: Binding(
                get: { appState.config.showCandidateHUD },
                set: {
                    appState.config.showCandidateHUD = $0
                    appState.saveConfig()
                }
            ))
            .help("Hiện các lựa chọn khi gõ Thông minh và gợi ý sửa nhanh khi dùng VNI hoặc Telex.")

            if appState.config.showCandidateHUD {
                Toggle(isOn: Binding(
                    get: { appState.config.manualSuggestionsEnabled },
                    set: { appState.config.manualSuggestionsEnabled = $0; appState.saveConfig() }
                )) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Gợi ý sửa nhanh trong VNI và Telex")
                        Text("Dừng gõ để xem. Nhấn ⌥1 để chọn, ⌥Esc để hoàn tác trước khi chốt từ.")
                            .font(Typography.caption).foregroundStyle(Aura.muted)
                    }
                }
                .help("Xử lý trên máy. Gõ tiếp hoặc nhấn dấu cách để giữ nguyên từ đang gõ.")
            }

            Toggle("Cho phép gõ số VNI trong chế độ Thông minh", isOn: Binding(
                get: { appState.config.inlineVNIOverrideEnabled },
                set: {
                    appState.config.inlineVNIOverrideEnabled = $0
                    appState.saveConfig()
                }
            ))
            .help("Ví dụ ban5 → bạn, ngay khi đang ở chế độ Thông minh.")

            Toggle("Đặt dấu kiểu mới (hòa, khỏe, thủy)", isOn: Binding(
                get: { appState.config.modernTonePlacement },
                set: {
                    appState.config.modernTonePlacement = $0
                    appState.saveConfig()
                }
            ))
            .help("Tắt để dùng kiểu cũ: hoà, khoẻ, thuỷ.")
        }
    }

    // MARK: - Phím tắt

    private let shortcutRows: [ShortcutRow] = [
        ShortcutRow(keys: "⌃⇧Space", action: "Đổi chế độ gõ (Thông minh → VNI → Telex → Tiếng Anh)"),
        ShortcutRow(keys: "⌃⇧ (nhấn-thả)", action: "Đổi chế độ gõ (Thông minh → VNI → Telex → Tiếng Anh)"),
        ShortcutRow(keys: "⌃⇧M", action: "Xoay kiểu thêm dấu: Tự động → Theo dấu câu → Thủ công"),
        ShortcutRow(keys: "⌥Space", action: "Thêm dấu ngay cho dòng đang gõ"),
        ShortcutRow(keys: "⌥1…5", action: "Chọn từ gợi ý trong popup"),
        ShortcutRow(keys: "⌥← / ⌥→", action: "Chuyển từ đang chọn trong câu"),
        ShortcutRow(keys: "⌥6", action: "Xem thêm dấu của từ đang chọn"),
        ShortcutRow(keys: "⌥← / ⌥→ rồi gõ", action: "Gõ đè lên từ đang chọn (Space/↩ xác nhận, Esc huỷ)"),
        ShortcutRow(keys: "⌥E", action: "Gõ lại riêng từ đang chọn"),
        ShortcutRow(keys: "⌥Esc", action: "Hoàn tác dấu / giữ nguyên chữ gốc")
    ]

    private var shortcutsSection: some View {
        Section {
            ForEach(shortcutRows) { row in
                HStack(alignment: .firstTextBaseline, spacing: Space.sm) {
                    Text(row.keys)
                        .font(.system(size: 12, weight: .semibold, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .frame(minWidth: 104, alignment: .leading)
                    Text(row.action)
                        .font(Typography.body)
                    Spacer(minLength: 0)
                }
            }

            Toggle("Cho phép nhấn-thả ⌃⇧ và ⌃⇧M", isOn: Binding(
                get: { appState.config.modeSwitchShortcutsEnabled },
                set: {
                    appState.config.modeSwitchShortcutsEnabled = $0
                    appState.saveConfig()
                }
            ))
            .help("Tắt để nhường ⌃⇧M và nhấn-thả ⌃⇧ cho ứng dụng khác. ⌃⇧Space vẫn luôn hoạt động.")
        } header: {
            Text("Phím tắt")
        } footer: {
            Text("Phím tắt hoạt động trong mọi ứng dụng khi KodauIM đang là nguồn nhập.")
        }
    }

    // MARK: - AI & Offline

    private var brainSection: some View {
        Section {
            Picker("Chiến lược", selection: Binding(
                get: { appState.config.brainStrategy },
                set: { appState.setStrategy($0) }
            )) {
                ForEach(BrainStrategy.allCases) { strategy in
                    Text(strategy.displayName).tag(strategy)
                }
            }

            HStack {
                VStack(alignment: .leading, spacing: 1) {
                    Text(appState.config.hasAPIKey ? "Đã có API Key" : "Chưa có API Key")
                        .font(Typography.body)
                    Text(appState.maskedAPIKeyDisplay)
                        .font(Typography.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("Nhập / Kiểm tra") {
                    appState.showAPIKeyDialog = true
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }

            Picker("Model Gemini", selection: Binding(
                get: {
                    if isUsingCustomModel || !AppConfig.availableGeminiModels.contains(appState.config.geminiModel) {
                        return "__custom__"
                    }
                    return appState.config.geminiModel
                },
                set: { newValue in
                    if newValue == "__custom__" {
                        isUsingCustomModel = true
                        if customGeminiModelInput.isEmpty {
                            customGeminiModelInput = appState.config.geminiModel
                        }
                    } else {
                        isUsingCustomModel = false
                        appState.config.geminiModel = newValue
                        appState.saveConfig()
                    }
                }
            )) {
                ForEach(AppConfig.availableGeminiModels, id: \.self) { model in
                    Text(model == defaultGeminiModel ? "\(model) (mặc định)" : model).tag(model)
                }
                Divider()
                Text("Tùy chỉnh…").tag("__custom__")
            }

            if isUsingCustomModel || !AppConfig.availableGeminiModels.contains(appState.config.geminiModel) {
                HStack(spacing: Space.xs) {
                    TextField("Tên model", text: $customGeminiModelInput)
                        .textFieldStyle(.roundedBorder)
                    Button("Áp dụng") {
                        let trimmed = customGeminiModelInput.trimmingCharacters(in: .whitespacesAndNewlines)
                        appState.config.geminiModel = trimmed.isEmpty ? defaultGeminiModel : trimmed
                        appState.saveConfig()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            }

            LabeledContent("Hạn mức mỗi ngày") {
                HStack(spacing: Space.xxs + 2) {
                    TextField("0", value: Binding(
                        get: { appState.config.dailyGeminiCallLimit },
                        set: {
                            appState.config.dailyGeminiCallLimit = max(0, $0)
                            appState.saveConfig()
                        }
                    ), format: .number)
                    .textFieldStyle(.roundedBorder)
                    .multilineTextAlignment(.trailing)
                    .frame(width: 60)
                    Text("lượt")
                        .font(Typography.caption)
                        .foregroundStyle(.secondary)

                    TextField("0", value: Binding(
                        get: { Int(appState.config.dailyGeminiBudgetVND.rounded()) },
                        set: {
                            appState.config.dailyGeminiBudgetVND = Double(max(0, $0))
                            appState.saveConfig()
                        }
                    ), format: .number)
                    .textFieldStyle(.roundedBorder)
                    .multilineTextAlignment(.trailing)
                    .frame(width: 70)
                    Text("₫")
                        .font(Typography.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .help("Đặt 0 để không giới hạn. Chạm hạn mức, Kodau tự chạy offline đến hết ngày.")

            Picker("Kodau được sửa tới đâu", selection: Binding(
                get: { appState.config.correctionLevel },
                set: {
                    appState.config.correctionLevel = $0
                    appState.saveConfig()
                }
            )) {
                ForEach(CorrectionLevel.allCases) { level in
                    Text(level.displayName).tag(level)
                }
            }

            TextField("Từ riêng (không bao giờ sửa)", text: $protectedWordsInput,
                      prompt: Text("Cách nhau bằng dấu cách"))
                .onAppear { protectedWordsInput = appState.config.protectedWords.joined(separator: " ") }
                .onChange(of: protectedWordsInput) { _, value in
                    let words = value.split(whereSeparator: \.isWhitespace).map(String.init)
                    guard words != appState.config.protectedWords else { return }
                    appState.config.protectedWords = words
                    appState.saveConfig()
                }

            Picker("Thời điểm gọi Gemini", selection: Binding(
                get: { appState.config.geminiTiming },
                set: {
                    appState.config.geminiTiming = $0
                    appState.saveConfig()
                }
            )) {
                ForEach(GeminiTiming.allCases) { timing in
                    Text(timing.displayName).tag(timing)
                }
            }
            .help(appState.config.geminiTiming.subtitle)

            sliderRow(
                title: "Ngưỡng tự tin offline",
                valueText: "\(Int((appState.config.localConfidenceThreshold * 100).rounded()))%",
                help: "Thấp hơn = xử lý offline nhiều hơn. Cao hơn = nhờ Gemini kiểm tra kỹ hơn."
            ) {
                Slider(
                    value: Binding(
                        get: { appState.config.localConfidenceThreshold },
                        set: {
                            appState.config.localConfidenceThreshold = $0
                            appState.saveConfig()
                        }
                    ),
                    in: 0.50...0.98,
                    step: 0.02
                )
            }

            if appState.config.geminiTiming == .perSentence {
                sliderRow(
                    title: "Chờ ngừng gõ trước khi gửi câu",
                    valueText: String(format: "%.1f giây", Double(appState.config.sentencePauseMilliseconds) / 1000.0),
                    help: "Áp dụng khi bạn dừng gõ giữa câu."
                ) {
                    Slider(
                        value: Binding(
                            get: { Double(appState.config.sentencePauseMilliseconds) },
                            set: {
                                appState.config.sentencePauseMilliseconds = Int($0.rounded())
                                appState.saveConfig()
                            }
                        ),
                        in: 800...4000,
                        step: 100
                    )
                }
            }

            sliderRow(
                title: "Giãn cách giữa 2 lần gọi",
                valueText: appState.config.minGeminiIntervalSeconds <= 0
                    ? "Không giới hạn"
                    : String(format: "%.1f giây", appState.config.minGeminiIntervalSeconds),
                help: "0 = không giới hạn."
            ) {
                Slider(
                    value: Binding(
                        get: { appState.config.minGeminiIntervalSeconds },
                        set: {
                            appState.config.minGeminiIntervalSeconds = $0
                            appState.saveConfig()
                        }
                    ),
                    in: 0...5,
                    step: 0.5
                )
            }

            sliderRow(
                title: "Độ trễ chờ ngừng gõ (thời gian thực)",
                valueText: "\(appState.config.debounceMilliseconds) ms",
                help: "Chỉ dùng khi chọn Thời gian thực."
            ) {
                Slider(
                    value: Binding(
                        get: { Double(appState.config.debounceMilliseconds) },
                        set: {
                            appState.config.debounceMilliseconds = Int($0.rounded())
                            appState.saveConfig()
                        }
                    ),
                    in: 150...1200,
                    step: 50
                )
            }

            Toggle("Tự động gợi ý 100% Offline khi đạt Giai đoạn 4", isOn: Binding(
                get: { appState.config.autoSuggestOfflineMode },
                set: {
                    appState.config.autoSuggestOfflineMode = $0
                    appState.saveConfig()
                }
            ))
            .help("Hiện nút chuyển offline một lần khi bộ nhớ đã đủ mạnh.")
        } header: {
            Text("AI & Offline")
        } footer: {
            Text("Hạn mức trên áp dụng cho thêm dấu. Chép lời có chi phí riêng và tạm dừng khi chọn 100% offline.")
        }
    }

    // MARK: - Bộ gõ hệ thống

    private var inputSourceSection: some View {
        Section {
            HStack(spacing: Space.xs) {
                Image(systemName: statusIcon)
                    .foregroundStyle(statusColor)
                Text(kodauIMStatusTitle)
                    .font(Typography.body)
                Spacer()
                switch appState.kodauIMStatus {
                case .installedNotEnabled:
                    Button("Mở Input Sources") {
                        appState.openInputSourcesSettings()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                case .enabledNotSelected:
                    Button("Chọn Kodau") {
                        appState.selectKodauIM()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                case .notInstalled:
                    EmptyView()
                case .active:
                    EmptyView()
                }
            }
            .help(kodauIMStatusCaption)

            Toggle(isOn: Binding(
                get: { appState.config.alwaysShowMenuBarIcon },
                set: {
                    appState.config.alwaysShowMenuBarIcon = $0
                    appState.saveConfig()
                }
            )) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Hiện biểu tượng riêng của Kodau")
                    Text("Nhấp đúp để mở Cài đặt. Nhấp chuột phải để mở menu ngay.")
                        .font(Typography.caption)
                        .foregroundStyle(Aura.muted)
                }
            }
            .help("Biểu tượng này nằm trên thanh menu, độc lập với nguồn nhập của macOS.")

            LabeledContent("Chữ trên thanh menu") {
                TextField("Tự động", text: $menuBarTitleInput)
                    .accessibilityLabel("Chữ trên thanh menu")
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 110)
                    .onSubmit(saveMenuBarTitle)
                Button("Lưu", action: saveMenuBarTitle)
                    .disabled(menuBarTitleInput == appState.config.menuBarTitle)
            }
            .help("Tối đa \(AppConfig.menuBarTitleLimit) ký tự. Để trống để dùng ký hiệu chế độ gõ.")
            .onAppear { menuBarTitleInput = appState.config.menuBarTitle }
            .onChange(of: appState.config.menuBarTitle) { _, title in menuBarTitleInput = title }

            Toggle("Chế độ cũ: chặn phím toàn hệ thống", isOn: Binding(
                get: { appState.config.legacyEventTapEnabled },
                set: {
                    appState.config.legacyEventTapEnabled = $0
                    appState.saveConfig()
                }
            ))
            .help("Cần quyền Trợ năng. Chỉ dùng khi KodauIM không hoạt động trong một ứng dụng cụ thể.")

            if appState.config.legacyEventTapEnabled && !appState.accessibilityGranted {
                HStack(spacing: Space.xs) {
                    Text("Chế độ cũ cần quyền Trợ năng để hoạt động.")
                        .font(Typography.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("Cấp quyền") {
                        appState.openAccessibilitySettings()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            }

            LabeledContent("Bảo vệ mật khẩu") {
                Label(
                    appState.isSecureInputActive ? "Đang tạm dừng" : "Bật",
                    systemImage: appState.isSecureInputActive ? "lock.fill" : "lock.shield"
                )
                .font(Typography.caption)
                .foregroundStyle(.secondary)
            }
            .help("macOS tự tắt bộ gõ trong ô mật khẩu, khoá và hộp thoại bảo mật.")
        } header: {
            Text("Bộ gõ hệ thống")
        } footer: {
            Text(kodauIMStatusCaption)
        }
    }

    private func saveMenuBarTitle() {
        let title = AppConfig.normalizedMenuBarTitle(menuBarTitleInput)
        menuBarTitleInput = title
        guard appState.config.menuBarTitle != title else { return }
        appState.config.menuBarTitle = title
        if !title.isEmpty {
            appState.config.alwaysShowMenuBarIcon = true
        }
        appState.saveConfig()
    }

    // MARK: - Nâng cao

    private var advancedSection: some View {
        Section {
            Toggle("Học khi bạn sửa lại chữ đã có dấu", isOn: Binding(
                get: { appState.config.learnFromEditsEnabled },
                set: {
                    appState.config.learnFromEditsEnabled = $0
                    appState.saveConfig()
                }
            ))
            .help("Chọn Học từ này hoặc nhấn ⌥↩ để xác nhận.")

            if appState.config.learnFromEditsEnabled {
                Toggle(isOn: Binding(
                    get: { appState.config.autoLearnEdits },
                    set: { appState.config.autoLearnEdits = $0; appState.saveConfig() }
                )) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Tự nhớ khi chỉ sửa dấu trong cùng ngữ cảnh")
                        Text("Có 5 giây để hoàn tác. Kodau vẫn hỏi khi thiếu ngữ cảnh.")
                            .font(Typography.caption).foregroundStyle(Aura.muted)
                    }
                }
            }

            settingRow(
                title: "Ghi nhật ký lỗi thêm dấu (chỉ trên máy)",
                caption: "Xem lại từ hay bị sai và xuất bộ kiểm thử cho `make bench`.",
                help: "Lưu những lần bạn sửa dấu vào tab Lỗi hay gặp. Chỉ lưu trên máy này."
            ) {
                Toggle("", isOn: Binding(
                    get: { appState.config.correctionLogEnabled },
                    set: {
                        appState.config.correctionLogEnabled = $0
                        appState.saveConfig()
                    }
                ))
                .labelsHidden()
            }

            settingRow(
                title: "Log chi tiết để debug",
                caption: "Mặc định nội dung gõ được ẩn; bật để thấy rõ trong log.",
                help: "Ghi nội dung bạn gõ ra log hệ thống. Chỉ nên bật khi cần gỡ lỗi."
            ) {
                Toggle("", isOn: Binding(
                    get: { appState.config.debugLogging },
                    set: {
                        appState.config.debugLogging = $0
                        appState.saveConfig()
                    }
                ))
                .labelsHidden()
            }

            VStack(alignment: .leading, spacing: Space.xxs) {
                Text("Xem log trong Terminal")
                    .font(Typography.body)
                Text(KodauLog.streamCommand)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.vertical, 2)

            Toggle("Học từ vựng khi gõ VNI hoặc Telex", isOn: Binding(
                get: { appState.config.learnFromVNIMode },
                set: {
                    appState.config.learnFromVNIMode = $0
                    appState.saveConfig()
                }
            ))

            HStack(spacing: Space.xs) {
                TextField("Bundle ID, vd: com.apple.Terminal", text: $newBundleID)
                    .textFieldStyle(.roundedBorder)
                Button("Thêm") {
                    addExcludedBundleID(newBundleID)
                    newBundleID = ""
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(newBundleID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }

            HStack(spacing: Space.xxs) {
                ForEach(quickExcludePresets, id: \.bundleID) { preset in
                    let alreadyAdded = appState.config.excludedBundleIDs.contains(preset.bundleID)
                    Button(preset.name) {
                        addExcludedBundleID(preset.bundleID)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .disabled(alreadyAdded)
                }
            }

            if !appState.config.excludedBundleIDs.isEmpty {
                ForEach(appState.config.excludedBundleIDs, id: \.self) { bundleID in
                    HStack {
                        Text(bundleID)
                            .font(Typography.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button {
                            appState.config.excludedBundleIDs.removeAll { $0 == bundleID }
                            appState.saveConfig()
                        } label: {
                            Image(systemName: "minus.circle")
                                .font(Typography.caption)
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                        .help("Bỏ khỏi danh sách ngoại lệ")
                    }
                }
            }
        } header: {
            Text("Nâng cao")
        } footer: {
            Text("Ứng dụng ngoại lệ luôn nhận phím gốc, không thêm dấu.")
        }
    }

    // MARK: - Dữ liệu

    private var dataSection: some View {
        Section {
            HStack {
                VStack(alignment: .leading, spacing: 1) {
                    Text("Xóa bộ nhớ đã học")
                        .font(Typography.body)
                    Text("Đưa từ điển và thống kê về trạng thái ban đầu.")
                        .font(Typography.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("Xóa dữ liệu") {
                    showResetConfirm = true
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
        } header: {
            Text("Dữ liệu")
        }
    }

    // MARK: - Helpers

    /// Label + one-line caption on the left, control on the right (matches the rest of the form).
    private func settingRow<Control: View>(
        title: String,
        caption: String,
        help: String,
        @ViewBuilder control: () -> Control
    ) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Space.sm) {
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(Typography.body)
                Text(caption)
                    .font(Typography.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: Space.xs)
            control()
        }
        .help(help)
    }

    private func sliderRow<Content: View>(
        title: String,
        valueText: String,
        help: String,
        @ViewBuilder slider: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: Space.xxs) {
            HStack {
                Text(title)
                    .font(Typography.body)
                Spacer()
                Text(valueText)
                    .font(Typography.caption)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            slider()
        }
        .help(help)
    }

    private var statusIcon: String {
        switch appState.kodauIMStatus {
        case .active: return "checkmark.circle.fill"
        case .notInstalled: return "exclamationmark.circle"
        default: return "circle.dashed"
        }
    }

    private var statusColor: Color {
        switch appState.kodauIMStatus {
        case .active: return .green
        case .notInstalled: return .orange
        default: return .secondary
        }
    }

    private var kodauIMStatusTitle: String {
        switch appState.kodauIMStatus {
        case .active: return "Nguồn nhập Kodau đã được chọn"
        case .enabledNotSelected: return "KodauIM đã bật, chưa được chọn"
        case .installedNotEnabled: return "KodauIM chưa có trong Input Sources"
        case .notInstalled: return "KodauIM chưa cài"
        }
    }

    private var kodauIMStatusCaption: String {
        switch appState.kodauIMStatus {
        case .active:
            return "Bộ gõ Kodau đang là nguồn nhập hiện tại."
        case .enabledNotSelected:
            return "Dùng tổ hợp chuyển nguồn nhập của macOS để chọn Kodau."
        case .installedNotEnabled:
            return "Cài đặt Hệ thống → Bàn phím → Nguồn nhập → + → Kodau."
        case .notInstalled:
            return "Cài gói koDau rồi đăng xuất và đăng nhập lại để macOS nhận bộ gõ."
        }
    }

    private func addExcludedBundleID(_ raw: String) {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if !appState.config.excludedBundleIDs.contains(trimmed) {
            appState.config.excludedBundleIDs.append(trimmed)
            appState.saveConfig()
        }
    }
}

private struct ShortcutRow: Identifiable {
    let keys: String
    let action: String

    var id: String { keys }
}
