import Foundation

/// One user-confirmed cumulative total. No conversion, credentials or transaction history.
public struct GeminiPayment: Codable, Equatable, Sendable {
    public enum Currency: String, Codable, Sendable { case vnd = "VND", usd = "USD" }
    public let currency: Currency
    public let minorUnits: Int64
    public let updatedAt: Date

    public init?(input: String, currency: Currency, now: Date = Date()) {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        // Reject ambiguous grouping and partial parses. Store whole dong or US cents.
        let pattern = currency == .vnd ? #"^[0-9]{1,15}$"# : #"^[0-9]{1,13}([.,][0-9]{1,2})?$"#
        guard text.range(of: pattern, options: .regularExpression) != nil else { return nil }
        let fields = text.split(whereSeparator: { $0 == "," || $0 == "." })
        guard let first = fields.first, let whole = Int64(first) else { return nil }
        let fraction = fields.count == 2 ? String(fields[1]) : ""
        let cents = Int64((fraction + "00").prefix(2)) ?? 0
        minorUnits = currency == .vnd ? whole : whole * 100 + cents
        self.currency = currency
        updatedAt = now
    }

    public var editable: String {
        if currency == .vnd { return String(minorUnits) }
        return "\(minorUnits / 100)." + String(format: "%02lld", minorUnits % 100)
    }

    public var display: String {
        if currency == .vnd {
            return minorUnits.formatted(.number.locale(Locale(identifier: "vi_VN"))) + " ₫"
        }
        return (minorUnits / 100).formatted(.number.locale(Locale(identifier: "en_US")))
            + "." + String(format: "%02lld", minorUnits % 100) + " USD"
    }
}
