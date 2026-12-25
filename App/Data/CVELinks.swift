import CommonCrypto
import CryptoKit
import Foundation

/// The website addresses a CVE page by a Fernet token of the CVE id, built here the way the site
/// builds it: fixed timestamp and an IV derived from the id, so a CVE always has the same address.
/// The passphrase is `CVEPassphrase` in `App/Secrets.plist`, which git ignores.
enum CVELinks {
    private static let passphrase: String? = {
        guard let url = Bundle.main.url(forResource: "Secrets", withExtension: "plist"),
              let value = NSDictionary(contentsOf: url)?["CVEPassphrase"] as? String,
              !value.isEmpty else { return nil }
        return value
    }()

    /// The CVE's page, or the group's page in a build without the passphrase.
    static func url(for cve: String, group: String) -> URL {
        if let passphrase, let token = token(for: cve, passphrase: passphrase),
           let url = URL(string: "https://www.ransomware.live/CVERecord?id=\(token)") {
            return url
        }
        return URL(string: "https://www.ransomware.live/group/")!.appending(path: group)
    }

    /// The token, percent-encoded for use in a query.
    static func token(for cve: String, passphrase: String) -> String? {
        let id = Data(cve.trimmingCharacters(in: .whitespacesAndNewlines).uppercased().utf8)
        // Fernet's key is two halves: the first signs, the second encrypts.
        let key = Data(SHA256.hash(data: Data(passphrase.utf8)))
        // The site derives the IV with the key in its base64 form.
        let urlSafeKey = urlSafe(key)
        let iv = Data(HMAC<SHA256>.authenticationCode(
            for: Data("cve-iv:".utf8) + id,
            using: SymmetricKey(data: Data(urlSafeKey.utf8))).prefix(16))
        guard let encrypted = encrypt(id, key: key.suffix(16), iv: iv) else { return nil }

        // Version 0x80, then an eight-byte timestamp left at zero.
        var token = Data([0x80] + [UInt8](repeating: 0, count: 8)) + iv + encrypted
        token += Data(HMAC<SHA256>.authenticationCode(for: token, using: SymmetricKey(data: key.prefix(16))))
        return urlSafe(token).replacingOccurrences(of: "=", with: "%3D")
    }

    private static func urlSafe(_ data: Data) -> String {
        data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
    }

    /// AES-128 in CBC mode with PKCS#7 padding, which CryptoKit doesn't offer.
    private static func encrypt(_ data: Data, key: Data, iv: Data) -> Data? {
        let key = [UInt8](key), iv = [UInt8](iv), input = [UInt8](data)
        var output = [UInt8](repeating: 0, count: input.count + kCCBlockSizeAES128)
        var length = 0
        let status = CCCrypt(
            CCOperation(kCCEncrypt), CCAlgorithm(kCCAlgorithmAES), CCOptions(kCCOptionPKCS7Padding),
            key, key.count, iv, input, input.count, &output, output.count, &length)
        return status == kCCSuccess ? Data(output.prefix(length)) : nil
    }
}
