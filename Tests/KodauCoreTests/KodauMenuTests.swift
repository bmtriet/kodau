import Testing
import KodauCore

@Suite("Kodau quick menu")
struct KodauMenuTests {
    @Test func onlyFrequentCommands() {
        let config = AppConfig(typingMode: .vni)
        #expect(KodauMenu.commands.map { $0.title(for: config) } ==
            ["Cài đặt Kodau…", "", "VNI", "Telex", "Thông minh", "Tắt bộ gõ"])
    }

    @Test(arguments: [TypingMode.vni, .telex, .smart])
    func toggleRestoresMode(_ mode: TypingMode) {
        var config = AppConfig()
        config.selectTypingMode(mode)
        config.toggleVietnameseEnglish()
        #expect(config.typingMode == .english)
        #expect(KodauMenu.toggle.title(for: config) == "Bật bộ gõ")
        #expect(!KodauMenu.commands.contains(.mode(.english)))
        config.toggleVietnameseEnglish()
        #expect(config.typingMode == mode)
    }
}
