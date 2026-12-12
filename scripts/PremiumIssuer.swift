// Owner-only macOS tool. Not a SwiftPM target and never bundled in either application.
import Foundation
import CryptoKit
import Security

typealias SigningKey = Curve25519.Signing.PrivateKey
func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data((message + "\n").utf8))
    exit(1)
}
let selector: [String: Any] = [
    kSecClass as String: kSecClassGenericPassword,
    kSecAttrService as String: "com.kodau.issuer.ed25519.v1",
    kSecAttrAccount as String: "premium-lifetime"
]
let args = Array(CommandLine.arguments.dropFirst())
guard args == ["public"] || args == ["init"] || (args.count == 2 && args.first == "issue") else {
    fail("Usage: KodauIssuer init | public | issue DEVICE")
}
var query = selector
query[kSecReturnData as String] = true
var item: CFTypeRef?
let result = SecItemCopyMatching(query as CFDictionary, &item)
let key: SigningKey
if result == errSecItemNotFound && args == ["init"] {
    key = SigningKey()
    var attributes = selector
    attributes[kSecValueData as String] = key.rawRepresentation
    attributes[kSecAttrLabel as String] = "koDau Premium · Khóa cấp phép"
    attributes[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
    let status = SecItemAdd(attributes as CFDictionary, nil)
    guard status == errSecSuccess else { fail("Keychain write failed (\(status))") }
} else if result == errSecSuccess, let bytes = item as? Data, let loaded = try? SigningKey(rawRepresentation: bytes) {
    key = loaded
} else {
    fail("Keychain unavailable (\(result)). Do not replace the signing key.")
}
if args[0] == "issue" {
    let device = args[1].uppercased()
    guard device.range(of: #"^KD-[A-F0-9]{24}$"#, options: .regularExpression) != nil else { fail("Invalid device code") }
    let payload = Data("kodau-premium-lifetime-v1|\(device)".utf8)
    guard let signature = try? key.signature(for: payload) else { fail("Signing failed") }
    print("KDP1." + signature.base64EncodedString())
} else {
    print(key.publicKey.rawRepresentation.base64EncodedString())
}
