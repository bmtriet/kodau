import Testing
import Foundation
@testable import KodauCore

@Suite("Personal corrections")
struct PersonalCorrectionsTests {
    private func brain(_ mode: TypingMode = .smart) throws -> SmartCoordinator {
        try SmartCoordinator(store: LearningStore(databaseURL: URL(fileURLWithPath: ":memory:")),
                             config: AppConfig(typingMode: mode, brainStrategy: .offlineOnly))
    }

    @Test func mixedCorrectionPaths() throws {
        let engine = try brain()
        let raw = "toi thich doc sach vao buoi toi"
        _ = engine.applyUserCorrection(rawClause: raw, currentConverted: "tôi thích đọc sạch vào buổi tôi",
                                       wordIndex: 3, chosenWord: "sách")
        engine.store.recordUserCorrection(baseWord: "toi", chosenSurface: "tối", prev1: "buổi", prev2: "vào")
        let result = engine.convertSync(raw)
        #expect(result.convertedText == "tôi thích đọc sách vào buổi tối")
        #expect(engine.convertSync("Toi thich doc sach vao buoi toi.").convertedText == "Tôi thích đọc sách vào buổi tối.")
        #expect(engine.convertSync("toi muon").convertedText.hasPrefix("tôi"))
        #expect(engine.convertSync("toi thich doc sach vao buoi tôi").convertedText.hasSuffix("tôi"))
    }

    @Test func mostRecentDirectChoiceWinsOnlyInContext() throws {
        let engine = try brain()
        for _ in 0..<6 {
            engine.store.recordUserCorrection(baseWord: "ban", chosenSurface: "bán", prev1: "gặp", next1: "tôi")
        }
        engine.store.recordUserCorrection(baseWord: "ban", chosenSurface: "bạn", prev1: "gặp", next1: "tôi")
        for _ in 0..<20 { engine.learnFromVNIWord("bán", precedingContext: "gặp") }
        #expect(engine.store.enforceUserVerifiedChoices(in: "gặp bán tôi", precedingContext: "").text == "gặp bạn tôi")
        #expect(engine.store.explicitSurface(prev2: nil, prev1: "gặp", baseWord: "ban", nextBase: "hang") == nil)
        engine.store.deleteEntry(baseWord: "ban", surfaceForm: "bạn")
        #expect(engine.store.explicitSurface(prev2: nil, prev1: "gặp", baseWord: "ban", nextBase: "toi") == nil)
    }

    @Test func repeatedMistakeDoesNotBecomeAWord() throws {
        let engine = try brain()
        for _ in 0..<10 { engine.learnFromVNIWord("khogn", precedingContext: "tôi") }
        #expect(!engine.store.bigramCandidates(prevSurface: "tôi", baseWord: "khogn").contains { $0.userVerified })
        #expect(engine.convertSync("toi khogn muon").convertedText == "tôi không muốn")
        engine.store.recordTypoChoice(typed: "khogn", corrected: "không", accepted: false)
        #expect(engine.convertSync("toi khogn muon").convertedText.contains("khogn"))
    }

    private func type(_ text: String, _ composer: SmartComposer) -> [ComposerAction] {
        var last: [ComposerAction] = []
        for ch in text {
            last = composer.handleKey(ComposerKey(keyCode: ch == " " ? 49 : 0, characters: String(ch))).actions
        }
        return last
    }

    private func idleVersion(_ actions: [ComposerAction]) throws -> UInt64 {
        try #require(actions.compactMap { action -> UInt64? in
            if case .scheduleIdleConversion(let version, _) = action { return version }
            return nil
        }.last)
    }

    @Test(arguments: [TypingMode.vni, .telex])
    func manualSuggestionAndUndo(mode: TypingMode) throws {
        let engine = try brain(mode)
        let composer = SmartComposer(coordinator: engine)
        let version = try idleVersion(type("toi khogn", composer))
        let proposals = composer.handleIdle(version: version)
        #expect(proposals.contains { if case .showCandidates(let view) = $0 { return view.manualSuggestion?.replacement == "không" }; return false })
        #expect(composer.markedText == "khogn")
        #expect(composer.selectCandidate("unrelated").isEmpty)
        let pick = composer.handleKey(ComposerKey(keyCode: 18, modifiers: [.option]))
        #expect(pick.handled)
        #expect(composer.markedText == "không")
        #expect(composer.handleIdle(version: version).isEmpty)
        let undo = composer.handleKey(ComposerKey(keyCode: 53, modifiers: [.option]))
        #expect(undo.handled)
        #expect(composer.markedText == "khogn")
        #expect(type(" ", composer).contains(.commit("khogn ")))
        #expect(engine.store.typoChoices(for: "khogn").isEmpty)
    }

    @Test(arguments: [TypingMode.vni, .telex])
    func manualClickLearnsOnlyOnCommit(mode: TypingMode) throws {
        let engine = try brain(mode)
        let composer = SmartComposer(coordinator: engine)
        let version = try idleVersion(type("toi khogn", composer))
        _ = composer.handleIdle(version: version)
        #expect(composer.selectCandidate("không").contains(.setMarked("không")))
        #expect(engine.store.typoChoices(for: "khogn").isEmpty)
        let commit = type(" ", composer)
        #expect(commit.contains(.commit("không ")))
        #expect(engine.store.typoChoices(for: "khogn")["khong"] == true)
        #expect(composer.selectCandidate("không").isEmpty)
    }

    @Test func idleSuggestionDoesNotStealInput() throws {
        let engine = try brain(.vni)
        let c = SmartComposer(coordinator: engine)
        let v = try idleVersion(type("toi khogn", c))
        _ = type("x", c)
        #expect(c.handleIdle(version: v).isEmpty)
        #expect(c.markedText == "khognx")
        #expect(!c.handleKey(ComposerKey(keyCode: 36)).handled)
        #expect(engine.manualSuggestion(for: "không", context: "tôi") == nil)
        #expect(engine.manualSuggestion(for: "API", context: "tôi") == nil)
        #expect(engine.manualSuggestion(for: "khogn", context: "build") == nil)
        engine.config.protectedWords = ["khogn"]
        #expect(engine.manualSuggestion(for: "khogn", context: "tôi") == nil)
        engine.config.protectedWords = []
        engine.config.manualSuggestionsEnabled = false
        #expect(engine.manualSuggestion(for: "khogn", context: "tôi") == nil)
    }

    @Test func accentSuggestionIsContextualAndReversible() throws {
        let engine = try brain(.vni)
        engine.store.recordUserCorrection(baseWord: "toi", chosenSurface: "tối", prev1: "buổi")
        #expect(engine.manualSuggestion(for: "toi", context: "buổi")?.replacement == "tối")
        #expect(engine.manualSuggestion(for: "toi", context: "với") == nil)
        engine.store.resetAllData()
        #expect(engine.manualSuggestion(for: "toi", context: "buổi") == nil)
    }

    @Test func autoLearningRequiresDirectEvidence() throws {
        let a = WordAtCursor(word: "bán", prevWords: ["chào"])
        let b = WordAtCursor(word: "bạn", prevWords: ["chào"])
        #expect(EditCorrectionDetector.canLearnAutomatically(original: a, edited: b))
        #expect(!EditCorrectionDetector.canLearnAutomatically(original: nil, edited: b))
        #expect(!EditCorrectionDetector.canLearnAutomatically(original: a, edited: WordAtCursor(word: "bạn", prevWords: ["gặp"])))
        #expect(!EditCorrectionDetector.canLearnAutomatically(original: a, edited: WordAtCursor(word: "tôi", prevWords: ["chào"])))
        let config = try JSONDecoder().decode(AppConfig.self, from: Data("{}".utf8))
        #expect(!config.autoLearnEdits && config.manualSuggestionsEnabled)
    }
}
