import Foundation

/// Proposed edits never change the marked word on their own. Persist only when the user commits.
public struct ManualSuggestion: Equatable, Sendable {
    public let typed: String
    public let replacement: String
    public internal(set) var accepted = false

    static func isEligible(_ word: String) -> Bool {
        (3...14).contains(word.utf8.count) && word.utf8.allSatisfy { (97...122).contains($0) }
    }

    var presentation: CandidatePresentation {
        let current = accepted ? replacement : typed
        var view = CandidatePresentation(
            alternative: WordAlternative(wordIndex: 0, baseWord: typed, selected: current,
                                         candidates: [replacement], originalTyped: typed),
            focusedRange: NSRange(location: 0, length: current.utf16.count),
            showsImmediately: true
        )
        view.manualSuggestion = self
        return view
    }
}

extension SmartCoordinator {
    func manualSuggestion(for typed: String, context: String) -> ManualSuggestion? {
        let cfg = config
        guard cfg.typingMode.isManualVietnamese, cfg.manualSuggestionsEnabled, cfg.showCandidateHUD,
              ManualSuggestion.isEligible(typed), !SeedLexicon.englishWords.contains(typed),
              !cfg.protectedWords.contains(where: { TypoCorrector.base($0) == typed }) else { return nil }
        let words = context.split(separator: " ").map(String.init)
        guard let previous = words.last, previous.allSatisfy(\.isLetter) else { return nil }

        // A known, directly taught accent is stronger than a frequency-based guess.
        if let exact = store.explicitSurface(prev2: words.dropLast().last, prev1: previous,
                                              baseWord: typed, nextBase: nil) {
            return exact == typed ? nil : ManualSuggestion(typed: typed, replacement: exact)
        }
        guard cfg.correctionLevel != .diacriticsOnly,
              !VietnamesePhonology.isValidVietnameseSyllable(typed) else { return nil }
        let result = localEngine.convert(typed, precedingContext: context, correctionLevel: .typos,
                                         protectedWords: cfg.protectedWords, typoMargin: 1.1)
        guard let fix = result.typoFixes.first, fix.typed == typed, fix.corrected != typed,
              fix.corrected.allSatisfy(\.isLetter) else { return nil }
        return ManualSuggestion(typed: typed, replacement: fix.corrected)
    }
}
