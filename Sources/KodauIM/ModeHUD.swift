import Cocoa
import SwiftUI

/// Small non-activating, click-through HUD that confirms a keyboard mode change (typing mode, Việt ↔ Anh,
/// automatic ↔ manual diacritics). It never becomes key or steals a click: keystrokes keep going to the
/// app being typed in. Re-showing replaces the current HUD and restarts the 1 s timer.
@MainActor
final class ModeHUDController {

    static let shared = ModeHUDController()

    private var panel: NSPanel?
    private var hideTimer: Timer?
    /// Bumped on every show so a fade that was interrupted by a re-show cannot hide the new HUD.
    private var generation = 0

    private static let displayDuration: TimeInterval = 1.0
    private static let fadeDuration: TimeInterval = 0.22

    private init() {}

    func show(_ title: String, near caretRect: NSRect?) {
        let hosting = NSHostingView(rootView: ModeHUDView(title: title))
        let fitting = hosting.fittingSize
        let size = NSSize(
            width: max(120, min(fitting.width + 10, 420)),
            height: max(32, fitting.height)
        )

        let panel = ensurePanel()
        panel.contentView = hosting
        panel.setContentSize(size)
        position(panel, size: size, near: caretRect)

        hideTimer?.invalidate()
        hideTimer = nil

        // Re-showing replaces the previous HUD: snap back to full opacity and restart the timer.
        generation += 1
        NSAnimationContext.beginGrouping()
        NSAnimationContext.current.duration = 0
        panel.animator().alphaValue = 1
        NSAnimationContext.endGrouping()
        panel.orderFrontRegardless()

        hideTimer = Timer.scheduledTimer(withTimeInterval: Self.displayDuration, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.fadeOut() }
        }
    }

    // MARK: - Private

    private func fadeOut() {
        hideTimer?.invalidate()
        hideTimer = nil
        guard let panel, panel.isVisible else { return }
        let fadingGeneration = generation
        NSAnimationContext.runAnimationGroup { context in
            context.duration = Self.fadeDuration
            panel.animator().alphaValue = 0
        } completionHandler: { [weak self] in
            MainActor.assumeIsolated {
                // A re-show during the fade already brought the HUD back: leave it alone.
                guard let self, self.generation == fadingGeneration else { return }
                panel.orderOut(nil)
                panel.alphaValue = 1
            }
        }
    }

    private func position(_ panel: NSPanel, size: NSSize, near caretRect: NSRect?) {
        guard let visible = screen(for: caretRect)?.visibleFrame else { return }
        guard let rect = caretRect, rect != .zero else {
            panel.setFrameOrigin(NSPoint(x: visible.midX - size.width / 2, y: visible.minY + 96))
            return
        }

        var x = rect.midX - size.width / 2
        var y = rect.maxY + 8
        if y + size.height > visible.maxY {
            y = rect.minY - size.height - 8
        }
        x = min(max(x, visible.minX + 4), visible.maxX - size.width - 4)
        y = min(max(y, visible.minY + 4), visible.maxY - size.height - 4)
        panel.setFrameOrigin(NSPoint(x: x, y: y))
    }

    private func screen(for caretRect: NSRect?) -> NSScreen? {
        if let rect = caretRect, rect != .zero {
            let point = NSPoint(x: rect.midX, y: rect.midY)
            if let match = NSScreen.screens.first(where: { NSMouseInRect(point, $0.frame, false) }) {
                return match
            }
        }
        return NSScreen.main ?? NSScreen.screens.first
    }

    private func ensurePanel() -> NSPanel {
        if let panel { return panel }

        let created = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 220, height: 34),
            styleMask: [.nonactivatingPanel, .borderless],
            backing: .buffered,
            defer: false
        )
        created.level = .statusBar
        created.isOpaque = false
        created.backgroundColor = .clear
        created.hasShadow = true
        created.ignoresMouseEvents = true
        created.hidesOnDeactivate = false
        created.becomesKeyOnlyIfNeeded = true
        created.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        panel = created
        return created
    }
}

private struct ModeHUDView: View {
    let title: String

    var body: some View {
        Text(title)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(.primary)
            .lineLimit(1)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(.ultraThinMaterial, in: Capsule())
            .overlay(
                Capsule().strokeBorder(Color.primary.opacity(0.1), lineWidth: 1)
            )
            .padding(4)
    }
}
