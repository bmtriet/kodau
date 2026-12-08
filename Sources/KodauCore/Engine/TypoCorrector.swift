import Foundation

struct TypoCorrector {
    let store: LearningStore
    var margin = 0.85

    private static let abbreviations: Set<String> = [
        "ko", "k", "dc", "dk", "j", "vs", "ok", "ny", "ae", "mn", "tks", "thx",
        "ib", "rep", "mk", "mik", "ng", "ntn", "ns", "r", "cx", "hok", "uk", "uhm",
        // Chat spellings and interjections people type on purpose: never "correct" them.
        "oke", "okee", "oki", "okie", "uh", "um", "ak", "ah", "hihi", "hehe", "haha", "huhu", "kaka",
        "bth", "cmn", "vcl", "dm", "dmm", "ui", "bik", "bit", "ik", "lun", "hong", "hum", "iu", "nhaa", "thui"
    ]
    private static let letters = Array("abcdefghijklmnopqrstuvwxyz")
    private static let keyboard = [Array("qwertyuiop"), Array("asdfghjkl"), Array("zxcvbnm")]

    static func base(_ surface: String) -> String {
        VNIEngine.stripDiacritics(surface).lowercased()
    }

    func correction(for typed: String, previous: String?, next: String?, english: Bool,
                    protected: Set<String>) -> (String, TypoFix.Kind)? {
        let lower = typed.lowercased()
        guard (3...14).contains(lower.count), lower.utf8.allSatisfy({ (97...122).contains($0) }),
              typed != typed.uppercased(), typed.dropFirst().allSatisfy({ !$0.isUppercase }),
              !protected.contains(lower), !Self.abbreviations.contains(lower),
              !SeedLexicon.englishWords.contains(lower),
              !VietnamesePhonology.isValidVietnameseSyllable(lower),
              // A word Kodau merely saw once or twice may itself be a past typo ("khogn" got learned from an
              // uncorrected message); only a confirmed or frequently used spelling counts as a real word.
              !store.unigramCandidates(for: lower).contains(where: { $0.userVerified || $0.count >= 3 }),
              // Vietnamese has no z/w/f/j onset: such words are teencode ("zui", "wa") or foreign, not typos.
              let first = lower.first, !"zwfj".contains(first) else { return nil }
        // Only fix toward Vietnamese, and only inside Vietnamese text: an unknown token next to English words
        // ("otp activate", "mint cookie", "1 seat") is far more likely a real foreign word than a typo.
        guard !english else { return nil }
        func isVietnameseNeighbour(_ word: String?) -> Bool {
            guard let word else { return false }
            let neighbourBase = Self.base(word)
            return VietnamesePhonology.isValidVietnameseSyllable(neighbourBase)
                && !SeedLexicon.englishWords.contains(neighbourBase)
        }
        guard isVietnameseNeighbour(previous) || isVietnameseNeighbour(next) else { return nil }
        // Vowel pairs that exist in English but never in Vietnamese or Telex ("seat", "team", "read").
        guard !lower.contains("ea") else { return nil }
        // Three-letter words only get the safest edits; dropping or adding a letter there turns real chat words
        // into other words ("oke" -> "kế").
        let allowsLengthEdits = lower.count >= 4

        let choices = store.typoChoices(for: lower)
        var edits: [String: (TypoFix.Kind, Double)] = [:]
        func add(_ word: String, _ kind: TypoFix.Kind, _ prior: Double) {
            guard word != lower, choices[word] != false, !protected.contains(word),
                  prior > (edits[word]?.1 ?? -.infinity) else { return }
            edits[word] = (kind, prior)
        }

        let chars = Array(lower)
        for index in chars.indices {
            var removed = chars
            removed.remove(at: index)
            let repeated = (index > 0 && chars[index - 1] == chars[index])
                || (index + 1 < chars.count && chars[index + 1] == chars[index])
            if allowsLengthEdits { add(String(removed), .deletion, repeated ? 0.55 : -1.1) }
            if index + 1 < chars.count {
                var swapped = chars
                swapped.swapAt(index, index + 1)
                add(String(swapped), .transposition, 0.9)
            }
            if let row = Self.keyboard.firstIndex(where: { $0.contains(chars[index]) }),
               let column = Self.keyboard[row].firstIndex(of: chars[index]) {
                for nearbyRow in Self.keyboard.indices where abs(row - nearbyRow) <= 1 {
                    for nearbyColumn in Self.keyboard[nearbyRow].indices where abs(column - nearbyColumn) <= 1 {
                        var replaced = chars
                        replaced[index] = Self.keyboard[nearbyRow][nearbyColumn]
                        add(String(replaced), .substitution, -1.6)
                    }
                }
            }
        }

        for index in 0...chars.count where allowsLengthEdits {
            for letter in Self.letters {
                var inserted = chars
                inserted.insert(letter, at: index)
                // A missing `h` in a Vietnamese digraph (kh, nh, th, ch, ph, gh, tr->...) is a very common slip.
                let digraphH = letter == "h" && index > 0 && "kntcpg".contains(chars[index - 1])
                add(String(inserted), .insertion, digraphH ? 0.6 : -1.4)
            }
        }

        var artifact = lower
        for (raw, clean) in [("aa", "a"), ("ee", "e"), ("oo", "o"), ("dd", "d"),
                             ("uow", "uo"), ("aw", "a"), ("ow", "o"), ("uw", "u")] {
            artifact = artifact.replacingOccurrences(of: raw, with: clean)
        }
        if artifact != lower {
            add(artifact, .inputMethod, 1.6)
            if let last = artifact.last, "sfrxjw".contains(last) {
                add(String(artifact.dropLast()), .inputMethod, 1.9)
            }
        } else if let last = lower.last, "sfrxjw".contains(last) {
            add(String(lower.dropLast()), .inputMethod, -0.3)
        }

        let ranked = edits.compactMap { word, edit -> (String, TypoFix.Kind, Double)? in
            let knownEnglish = SeedLexicon.englishWords.contains(word)
            guard english ? knownEnglish : VietnamesePhonology.isValidVietnameseSyllable(word) else { return nil }
            let seed = SeedLexicon.vietnameseUnigrams[word] ?? []
            let learned = store.unigramCandidates(for: word)
            guard !seed.isEmpty || !learned.isEmpty || (english && knownEnglish) else { return nil }
            var score = edit.1 + (seed.map(\.weight).max() ?? (knownEnglish ? 0.8 : 0))
            score += log1p(Double(learned.map(\.count).max() ?? 0))
            let candidateSurfaces = seed.map(\.surface) + learned.map(\.surface)
            if let previous {
                let surfaces = [previous.lowercased()] + (SeedLexicon.vietnameseUnigrams[Self.base(previous)] ?? []).map(\.surface)
                let count = surfaces.map { store.bigramCandidates(prevSurface: $0, baseWord: word).map(\.count).max() ?? 0 }.max() ?? 0
                let seedWeight = surfaces.flatMap { previous in
                    candidateSurfaces.map { SeedLexicon.vietnameseBigrams[previous + " " + $0] ?? 0 }
                }.max() ?? 0
                score += 1.5 * log1p(Double(count)) + 0.55 * log1p(seedWeight)
            }
            if let next {
                let count = store.nextBigramCandidates(baseWord: word, nextBase: Self.base(next)).map(\.count).max() ?? 0
                let nextSurfaces = (SeedLexicon.vietnameseUnigrams[Self.base(next)] ?? []).map(\.surface)
                let seedWeight = candidateSurfaces.flatMap { current in
                    nextSurfaces.map { SeedLexicon.vietnameseBigrams[current + " " + $0] ?? 0 }
                }.max() ?? 0
                score += 1.5 * log1p(Double(count)) + 0.55 * log1p(seedWeight)
            }
            if choices[word] == true { score += 12 }
            return (word, edit.0, score)
        }.sorted { $0.2 == $1.2 ? $0.0 < $1.0 : $0.2 > $1.2 }
        guard let best = ranked.first, best.2 >= 1.1,
              ranked.count == 1 || best.2 - ranked[1].2 >= margin else { return nil }
        return (VietnamesePhonology.preserveCasing(from: typed, to: best.0), best.1)
    }
}
