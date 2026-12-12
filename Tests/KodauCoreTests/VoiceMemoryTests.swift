import Foundation
import Testing
@testable import KodauCore

@Suite("Personal voice memory")
struct VoiceMemoryTests {
    private func memory(_ pairs: [(String, String)]) throws -> VoiceMemory {
        var m = VoiceMemory()
        for (a,b) in pairs { try m.save(VoiceRule(a,b)) }
        return m
    }

    @Test func multiwordNamesAndPunctuation() throws {
        let m = try memory([("clip bò","ClipBo"),("smart shot","SmartShot"),("tê ba code","T3 Code")])
        let r = m.applying(to: "Mở “Clip Bò”, SMART SHOT và tê ba code!")
        #expect(r.text == "Mở “ClipBo”, SmartShot và T3 Code!")
        #expect(r.count == 3)
        #expect(m.applying(to: "clip bo, clip   bò, CLIP BÒ.").text == "clip bo, ClipBo, ClipBo.")
        #expect(m.applying(to: "clip\nbò").text == "clip\nbò")
        #expect(m.applying(to: "clip bò".decomposedStringWithCanonicalMapping).text == "ClipBo")
    }

    @Test func wholeWordsNoRecursion() throws {
        let m = try memory([("code","Code"),("tê ba code","T3 Code"),("ClipBo","ClipBoard"),("clip bò","ClipBo")])
        #expect(m.applying(to: "code decode x_code code.vn code@domain.io https://t.co/code").text ==
                "Code decode x_code code.vn code@domain.io https://t.co/code")
        #expect(m.applying(to: "tê ba code clip bò").text == "T3 Code ClipBo")
        #expect(m.applying(to: "Code").count == 0)
    }

    @Test func reteachingUsesOriginalTrigger() throws {
        var m = try memory([("kô đâu","KôĐâu")])
        let proposed = try #require(m.proposal(raw: "Mở kô đâu", displayed: "Mở KôĐâu", edited: "Mở Kodau"))
        #expect(proposed == VoiceRule("kô đâu","Kodau"))
        try m.save(proposed, replacing: proposed.id)
        #expect(m.applying(to: "Mở kô đâu").text == "Mở Kodau")
        #expect(m.rules.count == 1)
        #expect(m.applying(to: "“ kô đâu ”").text == "“ Kodau ”")
    }

    @Test func substitutionDetection() {
        #expect(VoiceMemory.correction(before: "Mở clip bò nhé.", after: "Mở ClipBo nhé.") == VoiceRule("clip bò","ClipBo"))
        #expect(VoiceMemory.correction(before: "Thử smart shot.", after: "Thử SmartShot.") == VoiceRule("smart shot","SmartShot"))
        #expect(VoiceMemory.correction(before: "Tôi ở hà nội", after: "Tôi ở Hà Nội") == VoiceRule("hà nội","Hà Nội"))
        #expect(VoiceMemory.correction(before: "clip bò", after: "ClipBo") == VoiceRule("clip bò","ClipBo"))
        #expect(VoiceMemory.correction(before: "Tôi muốn A", after: "Tôi muốn A và B") == nil)
        #expect(VoiceMemory.correction(before: "tôi nhờ anh", after: "tôi anh") == nil)
        #expect(VoiceMemory.correction(before: "Xin chào", after: "Xin chào!") == nil)
        #expect(VoiceMemory.correction(before: "sai rồi sai", after: "đúng rồi đúng") == nil)
        #expect(VoiceMemory.correction(before: "tôi nhờ bạn", after: "tôi nhờ 123456") == nil)
    }

    @Test func transferToNewMachine() throws {
        let m = try memory([("clip bò","ClipBo"),("smart shot","SmartShot")])
        let path = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".json")
        defer { try? FileManager.default.removeItem(at: path) }
        try m.write(path)
        let restored = try VoiceMemory.read(path)
        #expect(restored == m)
        let json = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: path)) as? [String:Any])
        #expect(Set(json.keys) == ["version","format","rules"])
        let pairs = try #require(json["rules"] as? [[String:String]])
        #expect(pairs.allSatisfy { Set($0.keys) == ["heard","written"] })
        let new = try VoiceMemory().merging(restored, replaceConflicts: false)
        #expect(new.applying(to:"Mở clip bò!").text == "Mở ClipBo!")
    }

    @Test func conflictPolicyAndUndoBySnapshot() throws {
        let local = try memory([("clip bò","ClipBo"),("tê ba","T3")])
        let other = try memory([("CLIP BÒ","Clipbo"),("smart shot","SmartShot")])
        let p = local.preview(other)
        #expect(p.new == 1 && p.conflicts == 1)
        var m = try local.merging(other, replaceConflicts: false)
        #expect(m.applying(to: "clip bò tê ba smart shot").text == "ClipBo T3 SmartShot")
        m = try local.merging(other, replaceConflicts: true)
        #expect(m.applying(to: "clip bò tê ba smart shot").text == "Clipbo T3 SmartShot")
        #expect(try m.merging(other, replaceConflicts: true) == m)
        m.remove("clip bò")
        #expect(m.applying(to:"clip bò").text == "clip bò")
        #expect(local.applying(to:"clip bò").text == "ClipBo")
    }

    @Test func validation() throws {
        var m = try memory([("clip bò","ClipBo")])
        #expect(throws: VoiceMemory.Failure.self) { try m.save(VoiceRule("Clip bò","clipbo")) }
        try m.save(VoiceRule("clip bò","Clipbo"), replacing: "clip bò")
        #expect(m.rules.count == 1)
        #expect(!VoiceRule("key", "sk-example").valid)
        #expect(!VoiceRule("test", "user@example.com").valid)
        #expect(!VoiceRule("hi", "hi").valid)
        #expect(!VoiceRule("", "hi").valid)
        #expect(!VoiceRule("á","abc\u{202E}def").valid)
        for file in ["{}", "not json", #"{"format":"kodau.voice","version":2,"rules":[]}"#,
                     #"{"format":"kodau.voice","version":1,"rules":[{"heard":"x","written":"y"},{"heard":"X","written":"z"}]}"#] {
            #expect(throws: VoiceMemory.Failure.self) { _ = try VoiceMemory(data: Data(file.utf8)) }
        }
        #expect(throws: VoiceMemory.Failure.self) { _ = try VoiceMemory(data: Data(count: VoiceMemory.byteLimit + 1)) }
    }
}
