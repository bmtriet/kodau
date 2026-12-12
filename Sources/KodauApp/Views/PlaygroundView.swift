import SwiftUI
import AppKit
import KodauCore

/// Home tab: type without diacritics, get the restored Vietnamese back, and teach individual words.
/// Works entirely inside the app window — no input source or Accessibility permission needed.
public struct PlaygroundView: View {
    @EnvironmentObject private var appState: AppState

    private enum PlaygroundMode: CaseIterable, Identifiable {
        case smart
        case vni
        case telex

        var id: Self { self }

        var label: String {
            switch self {
            case .smart: return "Thông minh"
            case .vni: return "VNI"
            case .telex: return "Telex"
            }
        }

        var placeholder: String {
            switch self {
            case .smart: "hom nay toi hop team ve ke hoach moi"
            case .vni: "ho6m nay to6i ho5p team ve62 ke61 hoa5ch mo71i"
            case .telex: "hoom nay tooi hopj team veef kees hoachj mowis"
            }
        }
    }

    private struct Sample: Identifiable {
        let id = UUID()
        let text: String
    }

    private let samples: [Sample] = [
        Sample(text: "hom nay toi di lam va review code Swift"),
        Sample(text: "meeting luc 3pm nhe, nho gui report cho team"),
        Sample(text: "toi muon xay dung bo go tieng viet khong dau"),
        Sample(text: "ban5 co the gui file design cho minh khong")
    ]

    @State private var playgroundMode: PlaygroundMode = .smart
    @State private var inputText: String = ""
    @State private var result: ConversionResult? = nil
    @State private var isConverting: Bool = false
    @State private var useGeminiIfAvailable: Bool = true

    @State private var selectedWordIndex: Int? = nil
    @State private var customCorrectionInput: String = ""
    @State private var enableVNIInCorrection: Bool = true
    @State private var correctionFeedback: String? = nil

    @FocusState private var editing: Bool
    @State private var hoveredSample: String?

    public init() {}

    public var body: some View {
        PageScaffold("Gõ thử", subtitle: "Gõ không dấu hoặc thử kiểu gõ VNI và Telex.") {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.md) {
                    editorCard
                    if let result {
                        resultCard(result)
                        if let idx = selectedWordIndex, idx < words(of: result.convertedText).count {
                            correctionPanel(result, wordIndex: idx)
                        }
                    }
                    sampleRow
                }
                .padding(.horizontal, Space.lg)
                .padding(.bottom, Space.lg)
            }
        }
    }

    // MARK: - Editor

    private var editorCard: some View {
        VStack(alignment: .leading, spacing: Space.sm) {
            HStack(spacing: Space.sm) {
                AuraSegments(items: PlaygroundMode.allCases, selection: $playgroundMode) { $0.label }
                .onChange(of: playgroundMode) { _, _ in
                    selectedWordIndex = nil
                    if !trimmedInput.isEmpty {
                        runConversion(allowCloud: false)
                    }
                }

                Spacer(minLength: Space.xs)

                if playgroundMode == .smart {
                    Toggle("Dùng Gemini khi cần", isOn: $useGeminiIfAvailable)
                        .toggleStyle(.switch)
                        .controlSize(.small)
                        .font(Typography.caption)
                        .disabled(!appState.config.hasAPIKey || appState.config.brainStrategy == .offlineOnly)
                        .help("Chỉ gọi Gemini khi bộ nhớ offline chưa đủ chắc.")
                }
            }

            ZStack(alignment: .topLeading) {
                TextEditor(text: $inputText)
                    .font(.system(size: 18))
                    .scrollContentBackground(.hidden)
                    .padding(Space.xs)
                    .frame(height: 147)
                    .focused($editing)
                    .onChange(of: inputText) { oldVal, newVal in
                        if newVal.count > oldVal.count, let last = newVal.last, last == " " || last == "\n" {
                            runConversion(allowCloud: false)
                        }
                    }

                if inputText.isEmpty {
                    Text(playgroundMode.placeholder)
                        .font(.system(size: 18))
                        .foregroundStyle(Aura.dim)
                        .padding(.horizontal, Space.sm + 2)
                        .padding(.vertical, Space.sm + 2)
                        .allowsHitTesting(false)
                }
            }
            .background(
                Aura.well,
                in: RoundedRectangle(cornerRadius: Radius.field, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Radius.field, style: .continuous)
                    .strokeBorder(Aura.spectrum.opacity(editing ? 0.86 : 0.27), lineWidth: 1)
            )

            HStack(spacing: Space.sm) {
                Button {
                    runConversion(allowCloud: useGeminiIfAvailable)
                } label: {
                    HStack(spacing: Space.xxs + 2) {
                        if isConverting {
                            ProgressView()
                                .controlSize(.small)
                        } else {
                            Image(systemName: "sparkles")
                        }
                        Text(isConverting ? "Đang xử lý…" : "Thêm dấu")
                    }
                    .frame(minWidth: 96)
                }
                .buttonStyle(AuraButton())
                .keyboardShortcut(.return, modifiers: .command)
                .disabled(isConverting || trimmedInput.isEmpty)

                Button("Chỉ chạy offline") {
                    runConversion(allowCloud: false)
                }
                .buttonStyle(AuraButton(primary: false))
                .disabled(isConverting || trimmedInput.isEmpty)
                .help("Không gọi Gemini, dùng bộ nhớ cục bộ (<1ms).")

                Spacer(minLength: Space.xs)

                Text("\(inputText.count) ký tự")
                    .font(Typography.caption).monospacedDigit().foregroundStyle(Aura.dim)
                if !inputText.isEmpty {
                    Button("Xóa") {
                        inputText = ""
                        result = nil
                        selectedWordIndex = nil
                        correctionFeedback = nil
                    }
                    .buttonStyle(.borderless)
                    .foregroundStyle(.secondary)
                } else if !appState.config.hasAPIKey && appState.config.brainStrategy != .offlineOnly {
                    Button("Thêm Gemini API Key") {
                        appState.selectedTab = .settings
                    }
                    .buttonStyle(.borderless)
                    .foregroundStyle(.secondary)
                }
            }

        }
        .padding(19).auraPanel(21, highlight: true)
    }

    private var sampleRow: some View {
        let symbols = ["chevron.left.forwardslash.chevron.right", "calendar", "keyboard", "paperplane"]
        let colors = [Aura.ice, Aura.lilac, Aura.mint, Aura.rose]
        return VStack(alignment: .leading, spacing: 12) {
            Text("Câu mẫu").font(Typography.section)
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible())], spacing: 12) {
                ForEach(Array(samples.enumerated()), id: \.element.text) { index, sample in
                    let glow = colors[index]
                    let active = hoveredSample == sample.text
                    Button {
                        playgroundMode = .smart
                        inputText = sample.text
                        selectedWordIndex = nil
                        correctionFeedback = nil
                        runConversion(allowCloud: useGeminiIfAvailable)
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: symbols[index]).font(.system(size: 15, weight: .medium))
                                .foregroundStyle(glow).frame(width: 34, height: 34)
                                .background(glow.opacity(0.11), in: RoundedRectangle(cornerRadius: 11))
                            Text(sample.text)
                                .font(.system(size: 13.5)).foregroundStyle(Color(hex:0xD3DBEF)).lineSpacing(2)
                                .multilineTextAlignment(.leading)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Image(systemName: "arrow.up.left").font(.system(size: 11, weight: .medium))
                                .foregroundStyle(active ? glow : Aura.dim)
                        }.padding(.horizontal, 14).frame(minHeight: 73)
                            .background(glow.opacity(active ? 0.09 : 0),in: RoundedRectangle(cornerRadius: 15))
                            .auraPanel(15,highlight:active)
                    }
                    .buttonStyle(.plain)
                    .onHover { hoveredSample = $0 ? sample.text : nil }
                    .help("Dùng câu mẫu này")
                }
            }
        }.padding(.top,5)
    }

    // MARK: - Result

    private func resultCard(_ res: ConversionResult) -> some View {
        let words = words(of: res.convertedText)
        let changed = changedWordIndices(res)
        let altMap = Dictionary(uniqueKeysWithValues: res.alternatives.map { ($0.wordIndex, $0) })

        return VStack(alignment: .leading, spacing: Space.sm) {
            HStack(spacing: Space.xs) {
                Label("Kết quả", systemImage: "text.badge.checkmark").foregroundStyle(Aura.ice)
                    .font(Typography.section)

                Text(res.source.label)
                    .font(Typography.caption)
                    .foregroundStyle(.secondary)

                Text("·")
                    .font(Typography.caption)
                    .foregroundStyle(Aura.dim)

                Text(latencyLabel(res.latencyMs))
                    .font(Typography.caption)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)

                Text("·")
                    .font(Typography.caption)
                    .foregroundStyle(Aura.dim)

                Text("\(Int((res.confidence * 100).rounded()))% tin cậy")
                    .font(Typography.caption)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)

                Spacer(minLength: Space.xs)

                if let feedback = correctionFeedback {
                    Text(feedback)
                        .font(Typography.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Button {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(res.convertedText, forType: .string)
                } label: {
                    Label("Sao chép", systemImage: "doc.on.doc")
                        .font(Typography.caption)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }

            FlowLayout(spacing: Space.xxs + 2) {
                ForEach(Array(words.enumerated()), id: \.offset) { idx, word in
                    wordChip(
                        word,
                        isChanged: changed.contains(idx),
                        hasAlternatives: (altMap[idx]?.candidates.count ?? 0) > 1,
                        isSelected: selectedWordIndex == idx
                    ) {
                        if selectedWordIndex == idx {
                            selectedWordIndex = nil
                        } else {
                            selectedWordIndex = idx
                            customCorrectionInput = word
                            correctionFeedback = nil
                        }
                    }
                }
            }
            .padding(.vertical, Space.xxs)

            Text("Bấm vào một từ để sửa dấu và dạy Kodau ghi nhớ.")
                .font(Typography.caption)
                .foregroundStyle(Aura.dim)
        }
        .kodauCard()
    }

    private func wordChip(
        _ word: String,
        isChanged: Bool,
        hasAlternatives: Bool,
        isSelected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 3) {
                Text(word)
                    .font(.system(size: 16, weight: isChanged ? .medium : .regular))
                if hasAlternatives && !isSelected {
                    Circle()
                        .fill(Color.secondary.opacity(0.5))
                        .frame(width: 4, height: 4)
                }
            }
            .foregroundStyle(isSelected ? Color.white : Color.primary)
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .background(
                chipBackground(isChanged: isChanged, isSelected: isSelected),
                in: RoundedRectangle(cornerRadius: Radius.chip, style: .continuous)
            )
        }
        .buttonStyle(.plain)
        .help(hasAlternatives ? "Có gợi ý khác cho từ này" : "Sửa dấu cho từ này")
    }

    private func chipBackground(isChanged: Bool, isSelected: Bool) -> AnyShapeStyle {
        if isSelected { return AnyShapeStyle(Color.accentColor) }
        if isChanged { return AnyShapeStyle(Aura.ice.opacity(0.15)) }
        return AnyShapeStyle(Color.clear)
    }

    // MARK: - Inline word correction

    private func correctionPanel(_ res: ConversionResult, wordIndex idx: Int) -> some View {
        let outWords = words(of: res.convertedText)
        let currentWord = outWords[idx]
        let alt = res.alternatives.first { $0.wordIndex == idx }
        let rawWords = words(of: res.originalText)
        let rawWord = idx < rawWords.count ? rawWords[idx] : VNIEngine.stripDiacritics(currentWord)
        let quickCandidates = buildQuickCandidates(rawWord: rawWord, currentWord: currentWord, alt: alt)

        return VStack(alignment: .leading, spacing: Space.sm) {
            HStack(spacing: Space.xs) {
                Text("Sửa từ “\(currentWord)”")
                    .font(Typography.section)

                Text("gốc: \(rawWord)")
                    .font(Typography.caption)
                    .foregroundStyle(.secondary)

                Spacer(minLength: Space.xs)

                Button("Đóng") {
                    selectedWordIndex = nil
                }
                .buttonStyle(.borderless)
                .font(Typography.caption)
                .foregroundStyle(.secondary)
            }

            if !quickCandidates.isEmpty {
                FlowLayout(spacing: Space.xs) {
                    Text("Gợi ý")
                        .font(Typography.caption)
                        .foregroundStyle(.secondary)

                    ForEach(quickCandidates, id: \.self) { candidate in
                        Button(candidate) {
                            applyWordCorrection(wordIndex: idx, chosenWord: candidate)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                }
            }

            HStack(spacing: Space.xs) {
                TextField("Nhập từ đúng (hỗ trợ VNI, vd: ba5n)", text: $customCorrectionInput)
                    .textFieldStyle(.roundedBorder)
                    .font(Typography.body)
                    .onChange(of: customCorrectionInput) { oldVal, newVal in
                        guard enableVNIInCorrection, newVal.count == oldVal.count + 1,
                              let lastChar = newVal.last, lastChar.isNumber else { return }
                        let prefix = String(newVal.dropLast())
                        let vniRes = appState.coordinator.vniEngine.processKey(
                            currentWord: prefix,
                            key: lastChar
                        )
                        if vniRes.didTransform {
                            customCorrectionInput = vniRes.newWord
                        }
                    }
                    .onSubmit {
                        teachWord(at: idx)
                    }

                Toggle("VNI", isOn: $enableVNIInCorrection)
                    .toggleStyle(.checkbox)
                    .font(Typography.caption)

                Button {
                    teachWord(at: idx)
                } label: {
                    Text("Dạy Kodau")
                }
                .buttonStyle(.borderedProminent)
                .disabled(customCorrectionInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .kodauCard()
    }

    // MARK: - Helpers

    private var trimmedInput: String {
        inputText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func words(of text: String) -> [String] {
        text.split(whereSeparator: { $0.isWhitespace }).map(String.init)
    }

    /// Indices whose surface form differs from what the user typed (case-insensitive, ignoring punctuation).
    private func changedWordIndices(_ res: ConversionResult) -> Set<Int> {
        let rawWords = words(of: res.originalText)
        let outWords = words(of: res.convertedText)
        var indices = Set<Int>()
        for idx in outWords.indices {
            guard idx < rawWords.count else {
                indices.insert(idx)
                continue
            }
            if rawWords[idx].lowercased() != outWords[idx].lowercased() {
                indices.insert(idx)
            }
        }
        return indices
    }

    private func latencyLabel(_ ms: Double) -> String {
        ms < 1.0 ? "<1ms" : String(format: "%.0fms", ms)
    }

    private func buildQuickCandidates(rawWord: String, currentWord: String, alt: WordAlternative?) -> [String] {
        var list: [String] = []
        if let alt {
            for cand in alt.candidates where !list.contains(cand) {
                list.append(cand)
            }
        }
        if !list.contains(rawWord) {
            list.append(rawWord)
        }
        return list.filter { $0 != currentWord }
    }

    private func teachWord(at idx: Int) {
        let trimmed = customCorrectionInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        applyWordCorrection(wordIndex: idx, chosenWord: trimmed)
    }

    // MARK: - Logic

    private func runConversion(allowCloud: Bool) {
        let trimmed = trimmedInput
        guard !trimmed.isEmpty else {
            result = nil
            return
        }

        if playgroundMode != .smart {
            let start = Date()
            let tokens = trimmed.split(separator: " ", omittingEmptySubsequences: false).map(String.init)
            var convertedTokens: [String] = []
            var context = ""
            let engine = appState.coordinator.vniEngine
            for token in tokens {
                let (conv, _) = playgroundMode == .telex ? engine.convertTelexWord(token) : engine.convertWord(token)
                convertedTokens.append(conv)
                if !conv.isEmpty {
                    appState.coordinator.learnFromVNIWord(conv, precedingContext: context)
                    context = (context.isEmpty ? conv : context + " " + conv)
                }
            }
            let elapsed = Date().timeIntervalSince(start) * 1000.0
            let result = ConversionResult(
                originalText: trimmed,
                convertedText: convertedTokens.joined(separator: " "),
                confidence: 1.0,
                source: playgroundMode == .telex ? .telexOverride : .vniOverride,
                vietnameseRatio: 1.0,
                alternatives: [],
                latencyMs: elapsed
            )
            self.result = result
            appState.lastConversion = result
            appState.refreshStats()
            return
        }

        // Smart Mode
        if !allowCloud || appState.config.brainStrategy == .offlineOnly || !appState.config.hasAPIKey {
            let local = appState.coordinator.convertSync(trimmed, precedingContext: "", forceSmartEngine: true)
            result = local
            appState.lastConversion = local
            appState.refreshStats()
            return
        }

        isConverting = true
        Task {
            let smart = await appState.coordinator.convertSmart(trimmed, precedingContext: "", forceSmartEngine: true)
            await MainActor.run {
                result = smart
                isConverting = false
                appState.lastConversion = smart
                appState.refreshStats()
            }
        }
    }

    private func applyWordCorrection(wordIndex: Int, chosenWord: String) {
        guard let currentResult = result else { return }
        let updatedText = appState.coordinator.applyUserCorrection(
            rawClause: currentResult.originalText,
            currentConverted: currentResult.convertedText,
            wordIndex: wordIndex,
            chosenWord: chosenWord
        )

        let updatedResult = ConversionResult(
            originalText: currentResult.originalText,
            convertedText: updatedText,
            confidence: 1.0,
            source: .localExact,
            vietnameseRatio: currentResult.vietnameseRatio,
            alternatives: currentResult.alternatives,
            latencyMs: 0.2
        )

        result = updatedResult
        appState.lastConversion = updatedResult
        selectedWordIndex = nil
        correctionFeedback = appState.store.canLearn(chosenWord)
            ? "Đã sửa “\(chosenWord)”"
            : "Đã sửa. Kích hoạt Premium trong Từ điển để học thêm từ mới."
        appState.refreshStats()
    }
}
