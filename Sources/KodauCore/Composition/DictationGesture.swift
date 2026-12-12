import Foundation
import CoreGraphics

public enum DictationMode: String, CaseIterable {
    case automatic, hold, toggle
}

/// One shortcut can latch on a tap or end when the initial chord is released.
/// Use Carbon event timestamps rather than callback time, since mic setup can block.
public struct DictationGesture {
    public enum Action { case begin, finish, none }
    public static let threshold: TimeInterval = 0.35
    private var downAt: TimeInterval?
    private var mode: DictationMode = .automatic
    private var latched = false
    private var stopping = false

    public init() {}

    public mutating func press(at time: TimeInterval, mode: DictationMode) -> Action {
        guard downAt == nil else { return .none }
        downAt = time
        self.mode = mode
        if latched {
            latched = false
            stopping = true
            return .finish
        }
        return .begin
    }

    public mutating func release(at time: TimeInterval) -> Action {
        guard let start = downAt else { return .none }
        downAt = nil
        if stopping {
            stopping = false
            return .none
        }
        if mode == .hold || (mode == .automatic && time - start >= Self.threshold) {
            return .finish
        }
        latched = true
        return .none
    }

    public func endsOnRelease(at time: TimeInterval) -> Bool {
        guard let start = downAt else { return false }
        return mode == .hold || (mode == .automatic && time - start >= Self.threshold)
    }
}

/// Relative to the available area for a panel's origin, not the full display.
/// Negative coordinates are legitimate on secondary displays.
public enum DictationPlacement {
    public static func fractions(_ point: CGPoint, size: CGSize, in rect: CGRect) -> CGPoint {
        CGPoint(x: pin((point.x - rect.minX) / max(1, rect.width - size.width)),
                y: pin((point.y - rect.minY) / max(1, rect.height - size.height)))
    }
    public static func origin(_ saved: CGPoint?, size: CGSize, in rect: CGRect) -> CGPoint {
        let width = max(0, rect.width - size.width)
        let height = max(0, rect.height - size.height)
        let x = saved.map { pin($0.x) * width } ?? max(0, width - 12)
        let y = saved.map { pin($0.y) * height } ?? max(0, height - 12)
        return CGPoint(x: (rect.minX + x).rounded(), y: (rect.minY + y).rounded())
    }
    private static func pin(_ n: CGFloat) -> CGFloat { min(1, max(0, n)) }
}
