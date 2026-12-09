import Testing
import Foundation
@testable import KodauCore

/// Keyboard shortcuts that switch Kodau's internal modes: `⌃⇧M`, the bare `⌃⇧` tap, and the config they persist.
@Suite("Mode switch shortcuts")
final class ModeSwitchShortcutTests {
    private let dbURL: URL
    private let store: LearningStore

    init() throws {
        dbURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("kodau-mode-switch-\(UUID().uuidString).sqlite")
        store = try LearningStore(databaseURL: dbURL)
    }

    deinit {
        for suffix in ["", "-wal", "-shm"] {
            try? FileManager.default.removeItem(atPath: dbURL.path + suffix)
        }
    }

    // MARK: - Helpers

    private func makeComposer(
        _ config: AppConfig = AppConfig(brainStrategy: .offlineOnly, triggerMode: .automatic)
    ) -> SmartComposer {
        let coordinator = SmartCoordinator(store: store, config: config, geminiClient: GeminiClient())
        return SmartComposer(coordinator: coordinator)
    }

    private func key(_ ch: Character) -> ComposerKey {
        ComposerKey(keyCode: ch == " " ? 49 : 0, characters: String(ch))
    }

    private func commits(in actions: [ComposerAction]) -> [String] {
        actions.compactMap { action in
            guard case .commit(let text) = action else { return nil }
            return text
        }
    }

    // MARK: - Ctrl+Shift+M

    @Test("Ctrl+Shift+M commits the clause and asks to toggle the trigger mode")
    func ctrlShiftMTogglesTriggerMode() {
        let composer = makeComposer()
        for ch in "hom nay" { _ = composer.handleKey(key(ch)) }
        #expect(composer.hasActiveBuffer)

        let result = composer.handleKey(
            ComposerKey(keyCode: 46, characters: "m", modifiers: [.control, .shift])
        )

        #expect(result.handled == true)
        #expect(result.actions.contains(.toggleTriggerMode))
        #expect(commits(in: result.actions) == ["hôm nay"])
        #expect(composer.hasActiveBuffer == false)
    }

    @Test("Ctrl+Shift+M is passed through when the mode shortcuts are disabled")
    func ctrlShiftMIgnoresDisabledShortcuts() {
        let composer = makeComposer(
            AppConfig(brainStrategy: .offlineOnly, modeSwitchShortcutsEnabled: false)
        )
        for ch in "hom nay" { _ = composer.handleKey(key(ch)) }

        let result = composer.handleKey(
            ComposerKey(keyCode: 46, characters: "m", modifiers: [.control, .shift])
        )

        #expect(result.handled == false)
        #expect(result.actions.contains(.toggleTriggerMode) == false)
        // The pending clause is still committed before the key passes to the app.
        #expect(commits(in: result.actions) == ["hôm nay"])
    }

    @Test("Ctrl+Shift+Space still cycles the typing mode with the shortcuts disabled")
    func ctrlShiftSpaceAlwaysWorks() {
        let composer = makeComposer(
            AppConfig(brainStrategy: .offlineOnly, modeSwitchShortcutsEnabled: false)
        )

        let result = composer.handleKey(
            ComposerKey(keyCode: 49, characters: " ", modifiers: [.control, .shift])
        )

        #expect(result.handled == true)
        #expect(result.actions.contains(.cycleTypingMode))
    }

    // MARK: - Ctrl+Shift Tap

    @Test("The tap action commits the clause before cycling the typing mode")
    func tapCommitsComposition() {
        let composer = makeComposer()
        for ch in "hom nay" { _ = composer.handleKey(key(ch)) }

        let actions = composer.cycleTypingModeFromModifierTap()

        #expect(commits(in: actions) == ["hôm nay"])
        #expect(actions.last == .cycleTypingMode)
        #expect(composer.hasActiveBuffer == false)
    }

    @Test("A bare Ctrl+Shift tap fires once")
    func modifierTapFires() {
        var tracker = ModifierTapTracker()
        let start = Date()

        #expect(tracker.handle(modifiers: [.control], at: start) == false)
        #expect(tracker.handle(modifiers: [.control, .shift], at: start.addingTimeInterval(0.02)) == false)
        #expect(tracker.handle(modifiers: [.shift], at: start.addingTimeInterval(0.12)) == true)
        #expect(tracker.handle(modifiers: [], at: start.addingTimeInterval(0.2)) == false)
    }

    @Test("A tap where Ctrl is released before Shift also fires")
    func modifierTapFiresOnEitherReleaseOrder() {
        var tracker = ModifierTapTracker()
        let start = Date()

        _ = tracker.handle(modifiers: [.control, .shift], at: start)
        #expect(tracker.handle(modifiers: [.control], at: start.addingTimeInterval(0.1)) == true)
    }

    @Test("A key pressed in between cancels the tap, and a later tap still works")
    func modifierTapCancelledByKey() {
        var tracker = ModifierTapTracker()
        let start = Date()

        _ = tracker.handle(modifiers: [.control, .shift], at: start)
        tracker.keyDown()
        #expect(tracker.handle(modifiers: [.control], at: start.addingTimeInterval(0.1)) == false)
        #expect(tracker.handle(modifiers: [], at: start.addingTimeInterval(0.2)) == false)

        // A fresh chord afterwards is a valid tap again.
        _ = tracker.handle(modifiers: [.control, .shift], at: start.addingTimeInterval(1.0))
        #expect(tracker.handle(modifiers: [], at: start.addingTimeInterval(1.1)) == true)
    }

    @Test("Holding Cmd while the chord is pressed does not fire")
    func modifierTapCancelledByCommand() {
        var tracker = ModifierTapTracker()
        let start = Date()

        _ = tracker.handle(modifiers: [.control, .shift], at: start)
        _ = tracker.handle(modifiers: [.control, .shift, .command], at: start.addingTimeInterval(0.05))
        _ = tracker.handle(modifiers: [.control, .shift], at: start.addingTimeInterval(0.1))
        #expect(tracker.handle(modifiers: [], at: start.addingTimeInterval(0.2)) == false)
    }

    @Test("A chord pressed while Cmd is already held does not fire")
    func modifierTapWithPreHeldCommand() {
        var tracker = ModifierTapTracker()
        let start = Date()

        _ = tracker.handle(modifiers: [.command], at: start)
        _ = tracker.handle(modifiers: [.command, .control, .shift], at: start.addingTimeInterval(0.05))
        _ = tracker.handle(modifiers: [.command], at: start.addingTimeInterval(0.1))
        #expect(tracker.handle(modifiers: [], at: start.addingTimeInterval(0.2)) == false)
    }

    @Test("A chord held longer than the tap window does not fire")
    func modifierTapTooSlow() {
        var tracker = ModifierTapTracker()
        let start = Date()

        _ = tracker.handle(modifiers: [.control, .shift], at: start)
        #expect(tracker.handle(modifiers: [], at: start.addingTimeInterval(0.9)) == false)
    }

    // MARK: - Config Persistence

    @Test("Telex participates in the mode cycle and resumes after switching off")
    func telexModeCycleAndToggle() throws {
        #expect(TypingMode.vni.next == .telex)
        #expect(TypingMode.telex.next == .english)
        var config = AppConfig()
        config.selectTypingMode(.telex)
        config.toggleVietnameseEnglish()
        #expect(!config.isInputEnabled)
        config = try JSONDecoder().decode(AppConfig.self, from: JSONEncoder().encode(config))
        config.toggleVietnameseEnglish()
        #expect(config.isInputEnabled)
        #expect(config.typingMode == .telex)
    }

    @Test("Telex composes text and turning it off commits the current word before passing through")
    func telexCompositionAndPassThrough() {
        var config = AppConfig(typingMode: .telex, brainStrategy: .offlineOnly)
        let coordinator = SmartCoordinator(store: store, config: config, geminiClient: GeminiClient())
        let composer = SmartComposer(coordinator: coordinator)

        for ch in "Tieengs" { #expect(composer.handleKey(key(ch)).handled) }
        #expect(composer.markedText == "Tiếng")
        #expect(commits(in: composer.handleKey(key(" ")).actions) == ["Tiếng "])
        for ch in "Vieetj" { _ = composer.handleKey(key(ch)) }
        let backspace = composer.handleKey(ComposerKey(keyCode: 51, characters: nil))
        #expect(backspace.handled)
        #expect(composer.markedText == "Việ")
        _ = composer.handleKey(key("t"))

        config.toggleVietnameseEnglish()
        coordinator.updateConfig(config)
        let passthrough = composer.handleKey(key("s"))
        #expect(!passthrough.handled)
        #expect(commits(in: passthrough.actions) == ["Việt"])
        #expect(!composer.hasActiveBuffer)
        #expect(!composer.handleKey(ComposerKey(keyCode: 49, characters: " ", modifiers: [.option])).handled)
        #expect(coordinator.convertSync("tieengs").convertedText == "tieengs")

        config.toggleVietnameseEnglish()
        coordinator.updateConfig(config)
        #expect(coordinator.convertSync("Tieengs Vieetj!").convertedText == "Tiếng Việt!")
        for ch in "chaof" { _ = composer.handleKey(key(ch)) }
        #expect(composer.markedText == "chào")
    }

    @Test("A mode change preserves displayed Smart text instead of converting it with the new mode")
    func modeChangeFinalizesVisibleSmartText() {
        var config = AppConfig(brainStrategy: .offlineOnly, triggerMode: .manual)
        let coordinator = SmartCoordinator(store: store, config: config, geminiClient: GeminiClient())
        let composer = SmartComposer(coordinator: coordinator)
        for ch in "tôi đi" { _ = composer.handleKey(key(ch)) }

        config.selectTypingMode(.telex)
        coordinator.updateConfig(config)
        let result = composer.handleKey(key("c"))
        #expect(commits(in: result.actions) == ["tôi đi"])
        #expect(composer.markedText == "c")
    }

    @Test("Toggling to English remembers the Vietnamese mode and restores it")
    func toggleRemembersVietnameseMode() {
        var config = AppConfig(typingMode: .vni, brainStrategy: .offlineOnly)

        config.toggleVietnameseEnglish()
        #expect(config.typingMode == .english)
        #expect(config.lastVietnameseTypingMode == .vni)

        config.toggleVietnameseEnglish()
        #expect(config.typingMode == .vni)
        #expect(config.lastVietnameseTypingMode == .vni)
    }

    @Test("Toggling back from English on a fresh config returns to Smart")
    func toggleDefaultsToSmart() {
        var config = AppConfig(typingMode: .english)

        config.toggleVietnameseEnglish()

        #expect(config.typingMode == .smart)
    }

    @Test("An old config.json without the new fields decodes with defaults")
    func oldConfigDecodes() throws {
        let json = """
        {
          "typingMode": "vni",
          "brainStrategy": "offline_only",
          "geminiAPIKey": "",
          "geminiModel": "gemini-3.5-flash-lite"
        }
        """

        let decoded = try JSONDecoder().decode(AppConfig.self, from: Data(json.utf8))

        #expect(decoded.typingMode == .vni)
        #expect(decoded.lastVietnameseTypingMode == .smart)
        #expect(decoded.modeSwitchShortcutsEnabled == true)
        #expect(decoded.menuBarTitle.isEmpty)
    }

    @Test("The new config fields round-trip through JSON")
    func newFieldsRoundTrip() throws {
        var config = AppConfig(typingMode: .english, menuBarTitle: "  KĐ\n🇻🇳123456  ")
        config.lastVietnameseTypingMode = .vni
        config.modeSwitchShortcutsEnabled = false

        let data = try JSONEncoder().encode(config)
        let decoded = try JSONDecoder().decode(AppConfig.self, from: data)

        #expect(decoded == config)
        #expect(decoded.lastVietnameseTypingMode == .vni)
        #expect(decoded.modeSwitchShortcutsEnabled == false)
        #expect(decoded.menuBarTitle == "KĐ 🇻🇳1234")
    }

    @Test("Ctrl+Shift+M cycles automatic → punctuationOrPause → manual → automatic")
    func triggerModeCycles() {
        #expect(ConversionTriggerMode.automatic.next == .punctuationOrPause)
        #expect(ConversionTriggerMode.punctuationOrPause.next == .manual)
        #expect(ConversionTriggerMode.manual.next == .automatic)
        #expect(ConversionTriggerMode.allCases.count == 3)
    }

    @Test("The default trigger mode is punctuationOrPause")
    func defaultTriggerMode() {
        #expect(AppConfig().triggerMode == .punctuationOrPause)
        #expect(AppConfig().idleConversionMilliseconds == 1000)
    }

    @Test("An old config without idleConversionMilliseconds decodes with 1000")
    func oldConfigIdleDefault() throws {
        let json = """
        {
          "triggerMode": "manual",
          "brainStrategy": "offline_only"
        }
        """
        let decoded = try JSONDecoder().decode(AppConfig.self, from: Data(json.utf8))
        #expect(decoded.triggerMode == .manual)
        #expect(decoded.idleConversionMilliseconds == 1000)
    }
}
