import Foundation
import Testing
@testable import KodauCore

@Suite struct GeminiTranscriptionTests {
    @Test func requestKeepsAudioSeparateFromTyping() throws {
        let bytes = Data(repeating: 0, count: 32_000)
        let req = try GeminiTranscription.request(audio: bytes, key: "local-test")
        #expect(req.url?.absoluteString == "https://generativelanguage.googleapis.com/v1beta/interactions")
        #expect(req.value(forHTTPHeaderField: "x-goog-api-key") == "local-test")
        let data = try #require(req.httpBody)
        let body = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(body["store"] as? Bool == false)
        #expect(body["model"] as? String == "gemini-transcribe-1")
        let inputs = try #require(body["input"] as? [[String: String]])
        #expect(inputs == [["type":"audio", "mime_type":"audio/wav", "data":bytes.base64EncodedString()]])
        #expect(!String(decoding: data, as: UTF8.self).contains("local-test"))
    }

    @Test func parsesBilingualTranscript() throws {
        let json = #"{"steps":[{"type":"thought","content":[{"text":"ignored"}]},{"content":[{"text":"Xin chào,"},{"text":"T3 Code."}]}]}"#
        #expect(try GeminiTranscription.parse(Data(json.utf8), status: 200) == "Xin chào, T3 Code.")
    }

    @Test func rejectsEmptyAndErrorResponses() {
        for code in [200, 400, 401, 403, 404, 429, 500] {
            #expect(throws: GeminiTranscription.Failure.self) {
                try GeminiTranscription.parse(Data("{}".utf8), status: code)
            }
        }
        #expect(throws: GeminiTranscription.Failure.self) {
            try GeminiTranscription.request(audio: Data(), key: "unused")
        }
    }
}
