import Foundation

/// Only confirmed phrase pairs cross the persistence boundary. No transcript, model or credentials.
public struct VoiceRule: Codable, Equatable, Identifiable, Sendable {
    public let heard: String
    public let written: String
    public var id: String { Self.key(heard) }

    public init(_ heard: String, _ written: String) {
        self.heard = Self.clean(heard)
        self.written = Self.clean(written)
    }

    static func clean(_ s: String) -> String {
        s.precomposedStringWithCanonicalMapping.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }
    static func key(_ s: String) -> String { clean(s).lowercased() }

    public var valid: Bool {
        guard heard != written else { return false }
        for text in [heard, written] {
            guard text == Self.clean(text), (1...80).contains(text.count),
                  text.split(separator: " ").count <= 8, text.contains(where: \.isLetter),
                  text.unicodeScalars.allSatisfy({ CharacterSet.alphanumerics.contains($0)
                    || CharacterSet.nonBaseCharacters.contains($0) || " .+&’'-#".unicodeScalars.contains($0) }),
                  !Self.sensitive(text) else { return false }
        }
        return heard.first?.isLetter == true || heard.first?.isNumber == true
    }

    private static func sensitive(_ text: String) -> Bool {
        let s = text.lowercased()
        return ["aiza", "sk-", "xai-", "gsk_", "ghp_", "bearer ", "password ", "mật khẩu "].contains(where: s.hasPrefix)
            || text.range(of: #"\d{6,}|[A-Za-z0-9_-]{28,}"#, options: .regularExpression) != nil
    }
}

public struct VoiceMemory: Equatable, Sendable {
    public enum Failure: LocalizedError {
        case invalid, badFile, limit, duplicate
        public var errorDescription: String? {
            switch self {
            case .invalid: "Nhập hai cách viết khác nhau, tối đa 8 từ và 80 ký tự mỗi bên. Không nhập mã bí mật."
            case .badFile: "Tệp không đúng định dạng bộ nhớ giọng nói Kodau phiên bản 1."
            case .limit: "Bộ nhớ hỗ trợ tối đa 5.000 cặp từ và tệp 4 MB."
            case .duplicate: "Cụm này đã có trong bộ nhớ. Hãy chỉnh sửa cặp từ đã lưu."
            }
        }
    }
    private struct Archive: Codable {
        let format: String
        let version: Int
        let rules: [VoiceRule]
    }
    public static let byteLimit = 4 * 1024 * 1024
    public private(set) var rules: [VoiceRule] = []
    public init() {}

    public init(data: Data) throws {
        guard data.count <= Self.byteLimit else { throw Failure.limit }
        guard let file = try? JSONDecoder().decode(Archive.self, from: data),
              file.format == "kodau.voice", file.version == 1 else { throw Failure.badFile }
        guard file.rules.count <= 5000 else { throw Failure.limit }
        guard file.rules.allSatisfy(\.valid) else { throw Failure.invalid }
        guard Set(file.rules.map(\.id)).count == file.rules.count else { throw Failure.duplicate }
        rules = file.rules
    }

    public func encoded() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let result = try encoder.encode(Archive(format: "kodau.voice", version: 1, rules: rules))
        guard result.count <= Self.byteLimit else { throw Failure.limit }
        return result
    }

    public static func read(_ url: URL) throws -> Self {
        let file = try FileHandle(forReadingFrom: url)
        defer { try? file.close() }
        return try Self(data: file.read(upToCount: byteLimit + 1) ?? Data())
    }

    public func write(_ url: URL) throws {
        try encoded().write(to: url, options: .atomic)
    }

    public mutating func save(_ rule: VoiceRule, replacing oldID: String? = nil) throws {
        guard rule.valid else { throw Failure.invalid }
        if rules.contains(where: { $0.id == rule.id && $0.id != oldID }) { throw Failure.duplicate }
        guard rules.count < 5000 || rules.contains(where: { $0.id == oldID }) else { throw Failure.limit }
        rules.removeAll { $0.id == oldID }
        rules.insert(rule, at: 0)
    }

    public mutating func remove(_ id: String) { rules.removeAll { $0.id == id } }

    public func preview(_ incoming: Self) -> (new: Int, conflicts: Int) {
        let byID = Dictionary(uniqueKeysWithValues: rules.map { ($0.id, $0.written) })
        var added = 0, changed = 0
        for rule in incoming.rules {
            if let existing = byID[rule.id] {
                if existing != rule.written { changed += 1 }
            } else { added += 1 }
        }
        return (added, changed)
    }

    public func merging(_ incoming: Self, replaceConflicts: Bool) throws -> Self {
        var result = self
        let ids = Set(rules.map(\.id))
        let other = Set(incoming.rules.map(\.id))
        if replaceConflicts {
            result.rules = incoming.rules + rules.filter { !other.contains($0.id) }
        } else {
            result.rules += incoming.rules.filter { !ids.contains($0.id) }
        }
        guard result.rules.count <= 5000 else { throw Failure.limit }
        return result
    }

    /// Whitespace-delimited phrases. Match full tokens, prefer the longest match and never
    /// run replacements through the matcher again. Skip URLs, mail addresses and identifiers.
    public func applying(to original: String) -> (text: String, count: Int) {
        guard !rules.isEmpty else { return (original, 0) }
        let text = original.precomposedStringWithCanonicalMapping
        let lookup = Dictionary(uniqueKeysWithValues: rules.map { ($0.id, $0.written) })
        let tokens = text.split(whereSeparator: \.isWhitespace)
        var output = "", count = 0, i = 0, cursor = text.startIndex
        while i < tokens.count {
            let token = tokens[i]
            let start = token.drop(while: { "“‘«\"'([{".contains($0) }).startIndex
            guard start < token.endIndex, token.utf8.count <= 340 else { i += 1; continue }
            var found = false
            for j in stride(from: min(i + 7, tokens.count - 1), through: i, by: -1) {
                var end = tokens[j].endIndex
                guard text.utf8.distance(from: start, to: end) <= 340 else { continue }
                if j > i, text[start..<end].contains(where: \.isNewline) { continue }
                while end > start && end > tokens[j].startIndex {
                    if let to = lookup[VoiceRule.key(String(text[start..<end]))] {
                        output += text[cursor..<start] + to
                        if text[start..<end] != to { count += 1 }
                        cursor = end
                        i = j + 1
                        found = true
                        break
                    }
                    let previous = text.index(before: end)
                    guard ".,;:!?…’”»\"')]}".contains(text[previous]) else { break }
                    end = previous
                }
                if found { break }
            }
            if !found { i += 1 }
        }
        output += text[cursor...]
        return (output, count)
    }

    /// If the user corrects an already-applied rule, update its original trigger instead
    /// of adding a second replacement that a single-pass matcher would never execute.
    public func proposal(raw: String, displayed: String, edited: String) -> VoiceRule? {
        guard let change = Self.correction(before: displayed, after: edited) else { return nil }
        if raw != displayed {
            let possible = rules.filter { change.id == VoiceRule.key($0.written) }
            if !possible.isEmpty {
                guard let direct = Self.correction(before: raw, after: edited),
                      possible.contains(where: { $0.id == direct.id }) else { return nil }
                return direct
            }
        }
        return change
    }

    /// Infer one local substitution in a verified pasted span. New text, deletions, broad
    /// rewrites and edits in separate parts of the sentence must never become rules.
    public static func correction(before: String, after: String) -> VoiceRule? {
        guard before != after, before.utf16.count <= 4096, after.utf16.count <= 4192 else { return nil }
        let a = before.split(whereSeparator: \.isWhitespace)
        let b = after.split(whereSeparator: \.isWhitespace)
        var p = 0, s = 0
        while p < min(a.count,b.count), a[p] == b[p] { p += 1 }
        while s < min(a.count,b.count) - p, a[a.count-1-s] == b[b.count-1-s] { s += 1 }
        let left = a.dropFirst(p).dropLast(s), right = b.dropFirst(p).dropLast(s)
        guard (1...5).contains(left.count), (1...5).contains(right.count),
              p+s > 0 || max(a.count,b.count) <= 3 else { return nil }
        let punctuation = CharacterSet(charactersIn: "“‘«\"'([{.,;:!?…’”»)]}")
        func trimmed(_ words: ArraySlice<Substring>) -> String {
            words.joined(separator: " ").trimmingCharacters(in: punctuation)
        }
        let originalPhrase = trimmed(left), editedPhrase = trimmed(right)
        let rule = VoiceRule(originalPhrase, editedPhrase)
        guard rule.valid, rule.heard.count > 1,
              Set(left.map(String.init)).isDisjoint(with: right.map(String.init)),
              !(rule.written.hasPrefix(rule.heard + " ") || rule.heard.hasPrefix(rule.written + " ")) else { return nil }
        return rule
    }
}
