import CryptoKit
import Foundation

/// Adds the app's version and a signature to an API request.
///
/// The signature is HMAC-SHA256, in lowercase hex, keyed with the API key, over these lines
/// joined by "\n": "GET", the decoded path, then "name=value" (decoded) for every query
/// parameter except `_sig`, sorted by name.
enum RequestSigner {
    struct Client {
        let os: String
        let app: String
        let build: String

        static let current: Client = {
            let os = ProcessInfo.processInfo.operatingSystemVersion
            // Written the way iOS shows it: 18.2, or 18.2.1 when there is a patch number.
            let system = "\(os.majorVersion).\(os.minorVersion)" + (os.patchVersion > 0 ? ".\(os.patchVersion)" : "")
            let info = { (key: String) in Bundle.main.object(forInfoDictionaryKey: key) as? String ?? "" }
            return Client(os: system, app: info("CFBundleShortVersionString"), build: info("CFBundleVersion"))
        }()
    }

    static func sign(_ url: URL, key: String, client: Client = .current, date: Date = .now) -> URL {
        guard var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return url }
        var items = (components.queryItems ?? []) + [
            URLQueryItem(name: "_os", value: client.os),
            URLQueryItem(name: "_app", value: client.app),
            URLQueryItem(name: "_build", value: client.build),
            URLQueryItem(name: "_ts", value: String(Int(date.timeIntervalSince1970))),
        ]
        items.sort { $0.name < $1.name }
        let lines = ["GET", url.path(percentEncoded: false)] + items.map { "\($0.name)=\($0.value ?? "")" }
        let code = HMAC<SHA256>.authenticationCode(
            for: Data(lines.joined(separator: "\n").utf8), using: SymmetricKey(data: Data(key.utf8)))
        items.append(URLQueryItem(name: "_sig", value: code.map { String(format: "%02x", $0) }.joined()))
        components.queryItems = items
        // Servers read a bare "+" as a space, which would change what was signed.
        components.percentEncodedQuery = components.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        return components.url ?? url
    }
}
