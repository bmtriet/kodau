import Foundation
import CryptoKit
import Testing
@testable import KodauCore

@Suite("Free and Premium")
struct FreeLearningTests {
    private func url() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathComponent("test.sqlite")
    }
    private func fill(_ store: LearningStore, _ n: Int = 500) {
        let alphabet = Array("abcdefghijklmnopqrstuvwxyz")
        let words: [String] = (0..<n).map { i in
            let suffix = String([alphabet[i/26], alphabet[i%26]])
            return "mẫu" + suffix
        }
        for word in words {
            store.learnWordWithContext(surface: word, prev1: nil, prev2: nil, userVerified: false)
        }
    }

    @Test func cappedImportAndCorrections() throws {
        let s = try LearningStore(databaseURL: URL(fileURLWithPath: ":memory:"), premium: false)
        fill(s, 499)
        #expect(s.fetchStats().uniqueWordsLearned == 499)
        #expect(!s.freeLimitReached)
        _ = s.importCorpus("bạn bán trường học")
        #expect(s.fetchStats().uniqueWordsLearned == 500)
        #expect(s.freeLimitReached)
        #expect(s.canLearn("Bán"))
        #expect(!s.canLearn("trường"))
        #expect(s.lookupPhrase(rawNoDiacritics: "ban ban truong hoc") == nil)
        #expect(s.nextBigramCandidates(baseWord: "ban", nextBase: "truong").isEmpty)
        s.learnWordWithContext(surface: "nắng", prev1: "trời", prev2: nil, userVerified: true)
        s.recordUserCorrection(baseWord:"nang", chosenSurface:"nắng", prev1:"trời", fullRawClause:"troi nang", fullCorrectedClause:"trời nắng")
        #expect(s.unigramCandidates(for:"nang").isEmpty)
        #expect(s.bigramCandidates(prevSurface:"trời", baseWord:"nang").isEmpty)
        #expect(s.explicitSurface(prev2:nil, prev1:"trời", baseWord:"nang", nextBase:nil) == nil)
        #expect(s.lookupPhrase(rawNoDiacritics:"troi nang") == nil)
        s.recordTypoChoice(typed:"nnag", corrected:"nắng", accepted:true)
        #expect(s.typoChoices(for:"nnag").isEmpty)
        s.recordUserCorrection(baseWord:"ban", chosenSurface:"bàn", prev1:"cái")
        #expect(s.unigramCandidates(for:"ban").contains { $0.surface == "bàn" })
        #expect(s.importCorpus("trường học") == 0)
        #expect(s.fetchStats().uniqueWordsLearned == 500)
    }

    @Test func stickyLimitAndUpgrade() throws {
        let path = url()
        defer { try? FileManager.default.removeItem(at: path.deletingLastPathComponent()) }
        let free = try LearningStore(databaseURL:path, premium:false)
        fill(free)
        free.resetAllData()
        let reopened = try LearningStore(databaseURL:path, premium:false)
        #expect(reopened.freeLimitReached)
        #expect(reopened.importCorpus("hôm nay") == 0)
        let paid = try LearningStore(databaseURL:path, premium:true)
        fill(paid, 510)
        #expect(paid.fetchStats().uniqueWordsLearned == 510)
        #expect(!paid.freeLimitReached)
        #expect(reopened.fetchStats().uniqueWordsLearned == 510)
        #expect(reopened.importCorpus("từ mới") == 0)
    }

    @Test func twoWritersOneSlot() throws {
        let path = url()
        defer { try? FileManager.default.removeItem(at: path.deletingLastPathComponent()) }
        let stores = try (0...1).map { _ in try LearningStore(databaseURL:path, premium:false) }
        fill(stores[0],499)
        DispatchQueue.concurrentPerform(iterations:2) { i in
            stores[i].learnWordWithContext(surface:i == 0 ? "mưa" : "nắng", prev1:nil, prev2:nil, userVerified:true)
        }
        #expect(stores[0].fetchStats().uniqueWordsLearned == 500)
        #expect(stores[1].freeLimitReached)
    }

    @Test func signedForOneDevice() throws {
        let key = Curve25519.Signing.PrivateKey()
        let issuer = key.publicKey.rawRepresentation.base64EncodedString()
        let code = "KDP1." + (try key.signature(for: Data("kodau-premium-lifetime-v1|testA".utf8))).base64EncodedString()
        #expect(PremiumLicense.verifies(code, for:"testA", using:issuer))
        #expect(!PremiumLicense.verifies(code, for:"testB", using:issuer))
        #expect(!PremiumLicense.verifies(code, for:"testA", using:PremiumLicense.issuer))
        #expect(!PremiumLicense.verifies("premium", for:"testA", using:issuer))
        #expect(!PremiumLicense.verifies(code, for:nil, using:issuer))
    }
}
