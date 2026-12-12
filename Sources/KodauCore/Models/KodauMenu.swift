import Foundation

/// Commands shared by the InputMethodKit menu and Kodau's optional status item.
/// English is already reached through the toggle, which remembers the last mode.
public enum KodauMenu: Equatable, Sendable {
    case settings
    case separator
    case mode(TypingMode)
    case toggle

    public static let commands: [Self] = [
        .settings, .separator, .mode(.vni), .mode(.telex), .mode(.smart), .toggle
    ]

    public func title(for config: AppConfig) -> String {
        switch self {
        case .settings: return "Cài đặt Kodau…"
        case .separator: return ""
        case .mode(.smart): return "Thông minh"
        case .mode(let mode): return mode.shortBadge
        case .toggle: return config.isInputEnabled ? "Tắt bộ gõ" : "Bật bộ gõ"
        }
    }

    public static let settingsArgument = "--kodau-settings"
    public static let settingsRequest = Notification.Name("com.kodau.openSettings")
}
