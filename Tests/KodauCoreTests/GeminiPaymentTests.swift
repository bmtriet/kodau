import Foundation
import Testing
@testable import KodauCore

@Suite("Gemini statement total")
struct GeminiPaymentTests {
    @Test func manualTotalRoundTrips() throws {
        for input in ["0", " 123456 ", "999999999999999"] {
            let value = try #require(GeminiPayment(input: input, currency: .vnd))
            #expect(value.minorUnits == Int64(input.trimmingCharacters(in: .whitespaces)))
            #expect(value.editable == String(value.minorUnits))
            let stored = try JSONEncoder().encode(value)
            #expect(try JSONDecoder().decode(GeminiPayment.self, from: stored) == value)
        }
    }

    @Test func centsRemainExact() throws {
        for (input, cents) in [("0.01", 1), ("2,3", 230), ("5", 500), ("29.99", 2999), ("9999999999999.99", 999999999999999)] {
            let value = try #require(GeminiPayment(input: input, currency: .usd))
            #expect(value.minorUnits == Int64(cents))
            #expect(GeminiPayment(input: value.editable, currency: .usd)?.minorUnits == value.minorUnits)
            #expect(value.display.hasSuffix(" USD"))
        }
    }

    @Test func invalidAndAmbiguousAmounts() {
        for input in ["", "-1", "+1", "1e3", "1.000", "2,500", "1,234.56", "12 USD", "1.", "1 2", "99999999999999999"] {
            #expect(GeminiPayment(input: input, currency: .vnd) == nil)
            #expect(GeminiPayment(input: input, currency: .usd) == nil)
        }
        #expect(GeminiPayment(input: "0,01", currency: .vnd) == nil)
    }
}
