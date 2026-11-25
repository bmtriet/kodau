import Testing
import Foundation
import SQLite3
@testable import KodauCore

/// Regression: the user picked `đăng` in `dang bai thoi .`, but an older Gemini answer `đang bài thôi` (stored
/// under the bare clause) and later Gemini calls kept bringing `đang` back.
@Suite("User-taught choices beat model answers")
final class UserTaughtChoiceTests {
    private let dbURL: URL
    private let store: LearningStore

    init() throws {
        dbURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("kodau-user-taught-\(UUID().uuidString).sqlite")
        store = try LearningStore(databaseURL: dbURL)
    }

    deinit {
        for suffix in ["", "-wal", "-shm"] {
            try? FileManager.default.removeItem(atPath: dbURL.path + suffix)
        }
    }

    private func makeCoordinator(_ config: AppConfig) -> SmartCoordinator {
        SmartCoordinator(store: store, config: config, geminiClient: GeminiClient())
    }

    private func geminiAnswer(_ text: String, _ converted: String) -> ConversionResult {
        ConversionResult(
            originalText: text,
            convertedText: converted,
            confidence: 0.9,
            source: .geminiAPI,
            vietnameseRatio: 1.0,
            alternatives: [],
            latencyMs: 1,
            tokenUsage: TokenUsage(model: "gemini-2.5-flash-lite", promptTokens: 10, outputTokens: 5)
        )
    }

    /// Gemini taught `đang bài thôi`, then the user picked `đăng` once in the punctuated clause.
    private func reproduceUserPick(_ coordinator: SmartCoordinator) {
        store.learnFromText("đang bài thôi", source: "gemini", userVerified: false)
        _ = coordinator.applyUserCorrection(
            rawClause: "dang bai thoi .",
            currentConverted: "đang bài thôi .",
            wordIndex: 0,
            chosenWord: "đăng"
        )
    }

    @Test("One pick wins with or without the trailing punctuation")
    func pickWinsAcrossPunctuation() {
        let coordinator = makeCoordinator(AppConfig(brainStrategy: .offlineOnly))
        reproduceUserPick(coordinator)

        #expect(coordinator.convertSync("dang bai thoi").convertedText == "đăng bài thôi")
        #expect(coordinator.convertSync("dang bai thoi.").convertedText == "đăng bài thôi.")
        #expect(coordinator.convertSync("dang bai thoi .").convertedText == "đăng bài thôi .")
        #expect(coordinator.convertSync("Dang bai thoi").convertedText == "Đăng bài thôi")
    }

    @Test("A model-only phrase never overrides a word the user taught in that context")
    func modelPhraseYieldsToTaughtWord() {
        let coordinator = makeCoordinator(AppConfig(brainStrategy: .offlineOnly))
        _ = coordinator.applyUserCorrection(
            rawClause: "dang bai nhe",
            currentConverted: "đang bài nhé",
            wordIndex: 0,
            chosenWord: "đăng"
        )
        // A later model answer for a longer clause is stored as a (non-user) phrase.
        store.learnFromText("đang bài thôi", source: "gemini", userVerified: false)

        #expect(coordinator.convertSync("dang bai thoi").convertedText.hasPrefix("đăng"))
    }

    @Test("Gemini's answer is corrected by the user's choice before it is shown or learned")
    func geminiAnswerHonorsUserChoice() async {
        var config = AppConfig(brainStrategy: .cloudFirst, geminiAPIKey: "test-key")
        config.minGeminiIntervalSeconds = 0
        let coordinator = makeCoordinator(config)
        reproduceUserPick(coordinator)

        coordinator.geminiRestoreOverride = { text, _, _, _ in
            ConversionResult(
                originalText: text,
                convertedText: "đang bài thôi nhé bạn",
                confidence: 0.9,
                source: .geminiAPI,
                vietnameseRatio: 1.0,
                alternatives: [],
                latencyMs: 1,
                tokenUsage: TokenUsage(model: "gemini-2.5-flash-lite", promptTokens: 10, outputTokens: 5)
            )
        }

        let result = await coordinator.convertSmart("dang bai thoi nhe ban")
        #expect(result.source == .geminiAPI)
        #expect(result.convertedText == "đăng bài thôi nhé bạn")
        // The wrong model surface was not re-learned as the clause's phrase.
        #expect(store.lookupPhrase(rawNoDiacritics: "dang bai thoi nhe ban")?.restored == "đăng bài thôi nhé bạn")
        #expect(coordinator.convertSync("dang bai thoi").convertedText == "đăng bài thôi")
    }

    @Test("Gemini still learns new words the user never taught")
    func geminiStillTeachesUntaughtWords() async {
        var config = AppConfig(brainStrategy: .cloudFirst, geminiAPIKey: "test-key")
        config.minGeminiIntervalSeconds = 0
        let coordinator = makeCoordinator(config)
        coordinator.geminiRestoreOverride = { text, _, _, _ in
            ConversionResult(
                originalText: text,
                convertedText: "nhớ mang theo thuốc chống muỗi",
                confidence: 0.9,
                source: .geminiAPI,
                vietnameseRatio: 1.0,
                alternatives: [],
                latencyMs: 1,
                tokenUsage: TokenUsage(model: "gemini-2.5-flash-lite", promptTokens: 10, outputTokens: 5)
            )
        }

        let result = await coordinator.convertSmart("nho mang theo thuoc chong muoi")
        #expect(result.convertedText == "nhớ mang theo thuốc chống muỗi")
        // Offline brain now recalls it without the API.
        let offline = SmartCoordinator(store: store, config: AppConfig(brainStrategy: .offlineOnly), geminiClient: GeminiClient())
        #expect(offline.convertSync("nho mang theo thuoc chong muoi").convertedText == "nhớ mang theo thuốc chống muỗi")
        #expect(offline.convertSync("nho mang theo thuoc chong muoi.").convertedText == "nhớ mang theo thuốc chống muỗi.")
    }

    @Test("Idle conversion in the punctuation/pause mode uses the picked word")
    func idleConversionUsesPick() {
        let config = AppConfig(brainStrategy: .offlineOnly, triggerMode: .punctuationOrPause)
        let coordinator = makeCoordinator(config)
        reproduceUserPick(coordinator)
        let composer = SmartComposer(coordinator: coordinator)

        var last: [ComposerAction] = []
        for ch in "dang bai thoi" {
            last = composer.handleKey(ComposerKey(keyCode: ch == " " ? 49 : 0, characters: String(ch))).actions
        }
        var version: UInt64?
        for action in last {
            if case .scheduleIdleConversion(let v, _) = action { version = v }
        }
        let idle = composer.handleIdle(version: try! #require(version))
        let marked = idle.compactMap { action -> String? in
            if case .setMarked(let text) = action { return text }
            return nil
        }
        #expect(marked.last == "đăng bài thôi")
    }

    @Test("Inline VNI logs and teaches only the finished word")
    func inlineVNILogsFinishedWordOnly() {
        let config = AppConfig(brainStrategy: .offlineOnly, triggerMode: .automatic)
        let composer = SmartComposer(coordinator: makeCoordinator(config))

        var actions: [ComposerAction] = []
        for ch in "toi so7m1 " {
            actions += composer.handleKey(ComposerKey(keyCode: ch == " " ? 49 : 0, characters: String(ch))).actions
        }
        let events = actions.compactMap { action -> CorrectionEvent? in
            if case .recordCorrection(let event) = action, event.action == .inlineVNI { return event }
            return nil
        }
        #expect(events.count == 1)
        #expect(events.first?.rightSurface == "sớm")
        // The intermediate `sơ` was never taught as a user-verified choice.
        #expect(!store.bigramCandidates(prevSurface: "tôi", baseWord: "so").contains { $0.userVerified && $0.surface == "sơ" })
        #expect(store.bigramCandidates(prevSurface: "tôi", baseWord: "som").contains { $0.userVerified && $0.surface == "sớm" })
    }

    @Test("Old phrase keys that kept punctuation are re-keyed on open")
    func migratesOldPunctuatedKeys() throws {
        var db: OpaquePointer?
        #expect(sqlite3_open(dbURL.path, &db) == SQLITE_OK)
        let now = Date().timeIntervalSince1970
        let sql = """
            INSERT INTO phrases (raw_norm, restored, source, user_corrected, use_count, updated_at) VALUES
              ('dang bai thoi', 'đang bài thôi', 'gemini', 0, 1, \(now - 10)),
              ('dang bai thoi .', 'đăng bài thôi .', 'user_correction', 1, 1, \(now));
            DELETE FROM stats WHERE key = 'phrase_keys_v2';
            """
        #expect(sqlite3_exec(db, sql, nil, nil, nil) == SQLITE_OK)
        sqlite3_close(db)

        let reopened = try LearningStore(databaseURL: dbURL)
        let found = reopened.lookupPhrase(rawNoDiacritics: "dang bai thoi")
        #expect(found?.userCorrected == true)
        #expect(found?.restored == "đăng bài thôi .")
    }
}
