import Foundation
import Security
import KodauCore

/// Google continues to use the existing app configuration. Separate services
/// ensure an xAI key can never be read from Groq's item or vice versa.
enum VoiceKeys {
    private static func query(_ provider: VoiceProvider) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: "com.kodau.inputmethod.dictation",
         kSecAttrAccount as String: provider.rawValue]
    }

    static func read(_ provider: VoiceProvider) -> String? {
        guard provider != .google else { return nil }
        var q = query(provider)
        q[kSecReturnData as String] = true
        var item: CFTypeRef?
        guard SecItemCopyMatching(q as CFDictionary, &item) == errSecSuccess, let data = item as? Data else { return nil }
        return String(data:data, encoding:.utf8)
    }

    static func hasKey(_ provider: VoiceProvider) -> Bool {
        guard provider != .google else { return false }
        return SecItemCopyMatching(query(provider) as CFDictionary, nil) == errSecSuccess
    }

    static func save(_ value: String, provider: VoiceProvider) -> Bool {
        guard provider != .google, provider.accepts(value) else { return false }
        var q = query(provider)
        let change = [kSecValueData as String: Data(value.utf8)]
        let status = SecItemUpdate(q as CFDictionary, change as CFDictionary)
        if status != errSecItemNotFound { return status == errSecSuccess }
        q[kSecValueData as String] = Data(value.utf8)
        q[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        return SecItemAdd(q as CFDictionary, nil) == errSecSuccess
    }
}
