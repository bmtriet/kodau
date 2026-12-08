import Foundation
import Testing
@testable import KodauCore

@Suite("Offline typo correction")
struct TypoCorrectorTests {
    @Test(arguments: [
        ("toi dnag", "đang"), ("toi dnag nhap", "đăng"), ("ban co ranh khogn", "không"),
        ("toi nghe tieengs viet", "tiếng"), ("ban co ranh kong", "không"),
        ("ban lam dduowcj", "được")
    ])
    func correctsInContext(input: String, word: String) throws {
        let store = try LearningStore(databaseURL: URL(fileURLWithPath: ":memory:"))
        let result = LocalDiacriticEngine(store: store).convert(input + "!")
        #expect(result.typoFixes.map(\.corrected) == [word])
        #expect(result.convertedText.hasSuffix("!"))
        #expect(TextSegmenter.wordTokens(from: input).count == TextSegmenter.wordTokens(from: result.convertedText).count)
    }

    @Test(arguments: ["ko", "dc", "iPhone", "API", "foo_bar", "https://x.y", "Orchexa", "the", "build", "deploy"])
    func preservesProtectedAndKnownWords(word: String) throws {
        let store = try LearningStore(databaseURL: URL(fileURLWithPath: ":memory:"))
        let prefix = word == "the" ? "this is " : "toi thay "
        let result = LocalDiacriticEngine(store: store).convert(prefix + word, protectedWords: ["Orchexa"])
        #expect(result.typoFixes.isEmpty)
        #expect(result.convertedText.hasSuffix(" " + word))
    }

    /// False corrections seen when replaying real typing history: chat words, foreign words next to English,
    /// and English vowel pairs must stay as typed.
    @Test(arguments: [
        ("oke nha", "oke"), ("zui ghe", "zui"), ("anh reg thu", "reg"),
        ("trong email co link otp activate", "otp"), ("mint cookie nhe", "mint"), ("gpt business 1 seat gia", "seat")
    ])
    func leavesRealWordsFromHistoryAlone(input: String, word: String) throws {
        let store = try LearningStore(databaseURL: URL(fileURLWithPath: ":memory:"))
        let result = LocalDiacriticEngine(store: store).convert(input)
        #expect(result.typoFixes.isEmpty)
        #expect(TextSegmenter.wordTokens(from: result.convertedText).contains(word))
    }

    @Test("A typo Kodau once learned from an uncorrected message is still fixed")
    func typoLearnedOnceIsStillFixed() throws {
        let store = try LearningStore(databaseURL: URL(fileURLWithPath: ":memory:"))
        store.learnFromText("tôi khogn biết", source: "gemini", userVerified: false)
        #expect(LocalDiacriticEngine(store: store).convert("toi khogn biet").typoFixes.map(\.corrected) == ["không"])
    }

    @Test func rejectionSurvivesReopeningTheStore() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("learning.sqlite")
        do {
            let store = try LearningStore(databaseURL: url)
            #expect(LocalDiacriticEngine(store: store).convert("toi dnag").typoFixes.count == 1)
            store.recordTypoChoice(typed: "dnag", corrected: "đang", accepted: false)
        }
        let reopened = try LearningStore(databaseURL: url)
        #expect(LocalDiacriticEngine(store: reopened).convert("toi dnag").convertedText == "tôi dnag")
    }

    @Test func decodesLegacyConfiguration() throws {
        let decoder = JSONDecoder()
        #expect(try decoder.decode(AppConfig.self, from: Data("{}".utf8)).correctionLevel == .typos)
        #expect(try decoder.decode(AppConfig.self, from: Data(#"{"fixTyposEnabled":true}"#.utf8)).correctionLevel == .aggressive)
        #expect(try decoder.decode(AppConfig.self, from: Data(#"{"fixTyposEnabled":false}"#.utf8)).correctionLevel == .typos)
        let config = AppConfig(correctionLevel: .diacriticsOnly, protectedWords: ["Orchexa"])
        #expect(try decoder.decode(AppConfig.self, from: JSONEncoder().encode(config)) == config)
    }

    @Test func diacriticsOnlyLeavesTyposIntact() throws {
        let store = try LearningStore(databaseURL: URL(fileURLWithPath: ":memory:"))
        let result = LocalDiacriticEngine(store: store).convert("toi dnag", correctionLevel: .diacriticsOnly)
        #expect(result.convertedText == "tôi dnag")
        #expect(result.typoFixes.isEmpty)
    }
}
