import Foundation

/// Independent of the diacritic model, its prompt, cache and learning store.
public enum GeminiTranscription {
    public struct Failure: LocalizedError {
        let message: String
        public var errorDescription: String? { message }
        init(_ message: String) { self.message = message }
    }

    final class NoRedirect: NSObject, URLSessionTaskDelegate {
        func urlSession(_ session: URLSession, task: URLSessionTask,
                        willPerformHTTPRedirection response: HTTPURLResponse,
                        newRequest request: URLRequest,
                        completionHandler: @escaping (URLRequest?) -> Void) {
            completionHandler(nil)
        }
    }

    static func request(audio: Data, key: String) throws -> URLRequest {
        guard !key.isEmpty else { throw Failure("Hãy nhập khóa Gemini trong Kodau.") }
        guard audio.count > 6000, audio.count <= 10_000_000 else {
            throw Failure("Đoạn ghi âm quá ngắn hoặc vượt quá 5 phút.")
        }
        let transcription = [
            "language_codes": ["vi-VN", "en-US"],
            "custom_vocabulary": ["Kodau", "T3 Code", "ChatGPT", "macOS", "GitHub", "Codex", "Gemini", "TypeScript", "API"]
        ]
        let body: [String: Any] = [
            "model": "gemini-transcribe-1", "store": false,
            "input": [["type": "audio", "mime_type": "audio/wav", "data": audio.base64EncodedString()]],
            "generation_config": ["transcription_config": transcription]
        ]
        let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/interactions")!
        var request = URLRequest(url: url, timeoutInterval: 65)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(key, forHTTPHeaderField: "x-goog-api-key")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        return request
    }

    static func parse(_ data: Data, status: Int) throws -> String {
        guard status == 200 else {
            switch status {
            case 400, 401, 403: throw Failure("Kiểm tra khóa và quyền Gemini API (\(status)).")
            case 404: throw Failure("Chưa truy cập được Gemini Transcribe 1.")
            case 429: throw Failure("Đã chạm hạn mức của Gemini. Hãy thử lại sau.")
            default: throw Failure("Lỗi Gemini (\(status)). Hãy thử lại sau.")
            }
        }
        let obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
        var parts = [String]()
        for step in (obj["steps"] ?? obj["outputs"]) as? [[String: Any]] ?? [] {
            if (step["type"] as? String ?? "").contains("thought") { continue }
            for block in step["content"] as? [[String: Any]] ?? [step] {
                if let s = block["text"] as? String { parts.append(s) }
            }
        }
        let text = ((obj["output_text"] as? String) ?? parts.joined(separator: " "))
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { throw Failure("Không nhận được lời nói. Kiểm tra mic.") }
        return text
    }

}
