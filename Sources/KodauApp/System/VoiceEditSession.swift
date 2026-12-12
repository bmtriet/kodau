import AppKit
import SwiftUI
import KodauCore

/// Ephemeral, bounded comparison of the exact span pasted by Kodau. Never request AXValue
/// (the whole document), inspect the clipboard, or persist an unconfirmed edit.
@MainActor
final class VoiceEditSession {
    private let field: AXUIElement
    private let offset: Int
    private let outsideLength: Int
    private var raw: String
    private var baseline: String
    private let current: () -> Bool
    private let library: VoiceLibrary
    private var timer: Timer?
    private var panel: NSPanel?
    private var verified = false
    private var previous = ""
    private var shown: VoiceRule?
    private var ignored: VoiceRule?
    private var started = ProcessInfo.processInfo.systemUptime
    private var lastEdit = 0.0

    init?(field: AXUIElement, raw: String, pasted: String, library: VoiceLibrary, current: @escaping () -> Bool) {
        guard library.enabled, library.suggest, (2...4096).contains(pasted.utf16.count), current(),
              Self.readable(field), let selected = Self.selection(field), let size = Self.length(field),
              selected.location >= 0, selected.length >= 0, selected.location <= size,
              selected.length <= size - selected.location else { return nil }
        self.field = field
        self.current = current
        self.library = library
        self.raw = raw
        self.baseline = pasted
        offset = selected.location
        outsideLength = size - selected.length
    }

    func start() {
        started = ProcessInfo.processInfo.systemUptime
        let clock = Timer(timeInterval: 0.55, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.check() }
        }
        timer = clock
        RunLoop.main.add(clock, forMode: .common)
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        panel?.orderOut(nil)
        panel = nil
        raw = ""
        baseline = ""
        previous = ""
        shown = nil
        ignored = nil
    }

    private static func attribute(_ field: AXUIElement, _ key: String) -> CFTypeRef? {
        var result: CFTypeRef?
        guard AXUIElementCopyAttributeValue(field, key as CFString, &result) == .success else { return nil }
        return result
    }

    private static func readable(_ field: AXUIElement) -> Bool {
        guard let role = attribute(field, kAXRoleAttribute) as? String,
              ["AXTextField", "AXTextArea", "AXComboBox"].contains(role) else { return false }
        return (attribute(field, kAXSubroleAttribute) as? String) != "AXSecureTextField"
    }

    private static func length(_ field: AXUIElement) -> Int? {
        (attribute(field, kAXNumberOfCharactersAttribute) as? NSNumber)?.intValue
    }

    private static func selection(_ field: AXUIElement) -> CFRange? {
        guard let value = attribute(field, kAXSelectedTextRangeAttribute),
              CFGetTypeID(value) == AXValueGetTypeID() else { return nil }
        var range = CFRange()
        return AXValueGetValue(value as! AXValue, .cfRange, &range) ? range : nil
    }

    private func readSpan() -> String? {
        guard library.suggest, library.enabled, current(), Self.readable(field),
              let size = Self.length(field), let selected = Self.selection(field) else { return nil }
        let count = size - outsideLength
        if !verified && count != baseline.utf16.count { return nil }
        guard count > 0, count <= 4192, abs(count - baseline.utf16.count) <= 96,
              selected.location >= offset, selected.location <= offset + count, selected.length >= 0,
              selected.length <= offset + count - selected.location else { return nil }
        var span = CFRange(location: offset, length: count)
        guard let param = AXValueCreate(.cfRange, &span) else { return nil }
        var result: CFTypeRef?
        guard AXUIElementCopyParameterizedAttributeValue(field, kAXStringForRangeParameterizedAttribute as CFString,
                                                          param, &result) == .success,
              let text = result as? String, text.utf16.count == count else { return nil }
        return text
    }

    private func check() {
        let now = ProcessInfo.processInfo.systemUptime
        guard now - started < 60 else { stop(); return }
        guard let text = readSpan() else {
            if !verified, now - started < 2, current() { return }
            stop()
            return
        }
        if !verified {
            if text == baseline { verified = true; previous = text }
            else if now - started > 2 { stop() }
            return
        }
        if text != previous {
            previous = text
            lastEdit = now
            shown = nil
            panel?.orderOut(nil)
            return
        }
        guard shown == nil, now - lastEdit >= 1.1, text != baseline, lastEdit > 0 else { return }
        lastEdit = 0
        guard let rule = library.memory.proposal(raw: raw, displayed: baseline, edited: text),
              rule != ignored else { return }
        shown = rule
        show(rule)
    }

    private func show(_ rule: VoiceRule) {
        let existing = library.memory.rules.first { $0.id == rule.id }
        let view = VoiceEditPrompt(rule: rule, replacing: existing != nil, save: { [weak self] in
            guard let self, self.shown == rule, self.readSpan() == self.previous else {
                self?.stop()
                return
            }
            if self.library.save(rule, replacing: existing?.id) {
                self.baseline = self.previous
                self.raw = self.previous
                self.ignored = nil
                self.shown = nil
                self.panel?.orderOut(nil)
            } else {
                self.stop()
            }
        }, dismiss: { [weak self] in
            self?.ignored = rule
            self?.shown = nil
            self?.panel?.orderOut(nil)
        })
        let hosting = NSHostingView(rootView: view)
        let size = hosting.fittingSize
        let window = panel ?? NSPanel(contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.nonactivatingPanel, .borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.hidesOnDeactivate = false
        window.becomesKeyOnlyIfNeeded = true
        window.isOpaque = false
        window.backgroundColor = .clear
        window.level = .floating
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        window.contentView = hosting
        window.setContentSize(size)
        if let area = NSScreen.main?.visibleFrame {
            window.setFrameOrigin(NSPoint(x: area.maxX - size.width - 18, y: area.maxY - size.height - 18))
        }
        panel = window
        window.orderFrontRegardless()
    }
}

private struct VoiceEditPrompt: View {
    let rule: VoiceRule
    let replacing: Bool
    let save: () -> Void
    let dismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            Label(replacing ? "Cập nhật cách viết đã nhớ?" : "Nhớ cho lần nói sau?", systemImage: "waveform").font(.headline).foregroundStyle(Aura.ice)
            HStack {
                Text(rule.heard).foregroundStyle(Aura.muted)
                Image(systemName: "arrow.right").foregroundStyle(Aura.dim)
                Text(rule.written).bold()
            }.fixedSize(horizontal: false, vertical: true)
            HStack {
                Text("Mọi lần chép lời").font(.caption).foregroundStyle(Aura.dim)
                Spacer()
                Button("Bỏ qua", action: dismiss).buttonStyle(.plain)
                Button(replacing ? "Cập nhật" : "Ghi nhớ", action: save).buttonStyle(AuraButton(compact: true))
            }
        }.padding(15).frame(width: 340, alignment: .leading)
            .background(Aura.base, in: RoundedRectangle(cornerRadius: 19))
            .auraPanel(19, highlight: true).padding(5).preferredColorScheme(.dark)
    }
}
