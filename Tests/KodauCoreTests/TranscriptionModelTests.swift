import Foundation
import Testing
@testable import KodauCore

@Suite struct TranscriptionModelTests {
    let audio = Data(repeating: 42, count: 32000)
    let google = "example-google-token"
    let groq = "gsk_example-not-real-token"
    let xai = "xai-example-not-real-token"

    @Test func providerIsolation() throws {
        for model in TranscriptionModel.allCases {
            let key = model.provider == .google ? google : (model.provider == .xai ? xai : groq)
            let req = try model.request(audio: audio, key: key)
            #expect(req.httpMethod == "POST")
            #expect(req.url?.scheme == "https")
            #expect(req.url?.query == nil)
            let bytes = try #require(req.httpBody)
            #expect(bytes.range(of: Data(key.utf8)) == nil)
            #expect(bytes.range(of: Data(model.rawValue.utf8)) != nil)
            if model.provider == .google {
                #expect(req.url?.host == "generativelanguage.googleapis.com")
                #expect(req.value(forHTTPHeaderField:"x-goog-api-key") == key)
                let obj = try #require(try JSONSerialization.jsonObject(with:bytes) as? [String:Any])
                #expect(obj["store"] as? Bool == false)
            } else {
                #expect(req.url?.host == (model.provider == .groq ? "api.groq.com" : "api.x.ai"))
                #expect(req.value(forHTTPHeaderField:"Authorization") == "Bearer " + key)
                #expect(bytes.range(of:audio) != nil)
                #expect(req.value(forHTTPHeaderField:"x-goog-api-key") == nil)
            }
            for wrong in [google,groq,xai,""] where wrong != key {
                #expect(throws:GeminiTranscription.Failure.self) { try model.request(audio:audio,key:wrong) }
            }
        }
    }

    @Test func jsonAndSilence() throws {
        for model in [TranscriptionModel.turbo,.whisper,.grok] {
            let text = try model.parse(Data(#"{"text":" Chào Kodau! "}"#.utf8), status:200)
            #expect(text == "Chào Kodau!")
            #expect(throws:GeminiTranscription.Failure.self) { try model.parse(Data(),status:429) }
            #expect(throws:GeminiTranscription.Failure.self) { try model.parse(Data("{}".utf8),status:200) }
        }
        #expect(throws:GeminiTranscription.Failure.self) {
            try TranscriptionModel.lite.parse(Data(#"{"output_text":"[SILENCE]"}"#.utf8),status:200)
        }
    }
}
