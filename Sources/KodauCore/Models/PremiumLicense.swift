import Foundation
import CryptoKit
import IOKit

/// The issuer stays on the owner's Mac. Only its verification key ships.
public enum PremiumLicense {
    public static let freeLimit = 500
    static let issuer = "hjktqAhLKg9Maom7neJH3eR+9V9NnPmDJKRJICM+Rfo="
    public static let deviceCode: String? = {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOPlatformExpertDevice"))
        guard service != 0 else { return nil }
        defer { IOObjectRelease(service) }
        guard let uuid = IORegistryEntryCreateCFProperty(service, "IOPlatformUUID" as CFString, kCFAllocatorDefault, 0)?
            .takeRetainedValue() as? String, !uuid.isEmpty else { return nil }
        let digest = SHA256.hash(data: Data("kodau-device-v1|\(uuid)".utf8))
        return "KD-" + digest.prefix(12).map { String(format: "%02X", $0) }.joined()
    }()

    static var file: URL { AppConfig.appSupportDirectory.appendingPathComponent("premium-v1.license") }

    static func verifies(_ code: String, for device: String?, using issuer: String) -> Bool {
        guard let device, code.hasPrefix("KDP1."), code.utf8.count == 93,
              let signature = Data(base64Encoded: String(code.dropFirst(5))),
              signature.base64EncodedString() == String(code.dropFirst(5)),
              let bytes = Data(base64Encoded: issuer),
              let key = try? Curve25519.Signing.PublicKey(rawRepresentation: bytes) else { return false }
        return key.isValidSignature(signature, for: Data("kodau-premium-lifetime-v1|\(device)".utf8))
    }

    public static var isActive: Bool {
        guard let code = try? String(contentsOf: file, encoding: .utf8) else { return false }
        return verifies(code.trimmingCharacters(in: .whitespacesAndNewlines), for: deviceCode, using: issuer)
    }

    public static func activate(_ input: String) throws -> Bool {
        let code = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard verifies(code, for: deviceCode, using: issuer) else { return false }
        try Data(code.utf8).write(to: file, options: .atomic)
        return true
    }
}
