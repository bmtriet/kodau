import Foundation

/// Detects a bare **Control + Shift tap**: both modifiers pressed and released with no other key in between
/// and within `maximumInterval`. Any key-down, or Cmd/Option while the chord is held, cancels the tap so
/// normal `⌃⇧<key>` shortcuts keep working.
public struct ModifierTapTracker {
    /// Longest chord press (seconds) still considered a tap.
    public var maximumInterval: TimeInterval

    /// When the chord became fully held, if it is currently armed.
    private var armedAt: Date?
    /// Whether the chord was held at the previous update (so re-arming waits for a fresh press).
    private var wasHeld = false
    /// Set when the tap was cancelled by a key or another modifier; cleared when the chord is fully released.
    private var cancelled = false

    public init(maximumInterval: TimeInterval = 0.5) {
        self.maximumInterval = maximumInterval
    }

    /// Feeds the current modifier state from a `flagsChanged` event. Returns `true` exactly once per valid tap.
    public mutating func handle(modifiers: ComposerModifiers, at time: Date = Date()) -> Bool {
        let chord = modifiers.contains(.control) && modifiers.contains(.shift)
        let blocked = modifiers.contains(.command) || modifiers.contains(.option)

        if chord && blocked {
            cancel()
            return false
        }

        if chord {
            if !wasHeld {
                wasHeld = true
                armedAt = time
                cancelled = false
            }
            return false
        }

        // The chord is no longer held: this is the end of the press cycle.
        wasHeld = false
        guard !cancelled, let started = armedAt else {
            armedAt = nil
            cancelled = false
            return false
        }
        armedAt = nil
        cancelled = false
        let elapsed = time.timeIntervalSince(started)
        return elapsed >= 0 && elapsed <= maximumInterval
    }

    /// A key-down arrived: a real shortcut/typing, not a bare modifier tap.
    public mutating func keyDown() {
        if wasHeld || armedAt != nil {
            cancel()
        }
    }

    /// Forgets any in-progress tap (e.g. when the shortcuts are disabled at runtime).
    public mutating func reset() {
        armedAt = nil
        wasHeld = false
        cancelled = false
    }

    private mutating func cancel() {
        armedAt = nil
        cancelled = true
    }
}
