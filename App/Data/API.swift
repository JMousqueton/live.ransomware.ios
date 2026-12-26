import CryptoKit
import Foundation

enum APIError: LocalizedError {
    case invalidToken
    case rateLimited
    case notFound
    case server(Int)
    case untrustedIssuer

    var errorDescription: String? {
        switch self {
        case .invalidToken: "The service refused the app's access. Please update the app or try later."
        case .rateLimited: "Too many requests. Wait a moment, then try again."
        case .notFound: "This entry is no longer available."
        case .server(let code): "The server returned an error (HTTP \(code))."
        case .untrustedIssuer: "The connection was refused: the server's certificate was not issued by the expected authority. A VPN or a proxy that inspects traffic can cause this."
        }
    }
}

/// Records how old the data behind a screen is.
final class Freshness: @unchecked Sendable {
    private(set) var oldest: Date?
    private(set) var offline = false
    // A screen may load several things at once.
    private let lock = NSLock()

    func record(_ date: Date, offline: Bool = false) {
        lock.lock()
        defer { lock.unlock() }
        oldest = min(oldest ?? date, date)
        self.offline = self.offline || offline
    }
}

/// Where responses come from: the live API, or built-in sample data.
struct APIClient {
    let token: String?

    var isSample: Bool { token == nil }

    /// How long a saved response is used before the API is asked again.
    static let cacheLifetime: TimeInterval = 30 * 60
    /// Set while the user pulls to refresh, to skip the saved response.
    @TaskLocal static var forceRefresh = false
    /// Set by a screen that wants to show the age of what it loads.
    @TaskLocal static var freshness: Freshness?

    /// "<iOS version>%<app version>(Build <number>)", for example "18.2%0.1(Build 8)": the part of the `v` parameter that identifies the caller.
    private static let versions: String = {
        let os = ProcessInfo.processInfo.operatingSystemVersion
        // Written the way iOS shows it: 18.2, or 18.2.1 when there is a patch number.
        let system = "\(os.majorVersion).\(os.minorVersion)" + (os.patchVersion > 0 ? ".\(os.patchVersion)" : "")
        let app = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? ""
        return "\(system)%\(app)(Build \(build))"
    }()

    /// Sent as `v` with every API request: SHA-256, in hex, of the versions followed by the API key.
    static func versionHash(salt: String) -> String {
        SHA256.hash(data: Data((versions + salt).utf8)).map { String(format: "%02x", $0) }.joined()
    }

    func get(_ path: [String], query: [String: String] = [:]) async throws -> JSON {
        guard let token else { return try SampleData.response(path, query: query) }

        var url = URL(string: "https://api-pro.ransomware.live")!
        for component in path { url.append(path: component) }
        // The documented route for filtered listings ends with a slash.
        if path == ["victims"] { url = URL(string: url.absoluteString + "/")! }
        if !query.isEmpty {
            url.append(queryItems: query.sorted { $0.key < $1.key }.map { URLQueryItem(name: $0.key, value: $0.value) })
        }

        let cached = Self.cacheFile(url)
        if !Self.forceRefresh,
           let saved = (try? cached.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate,
           Date().timeIntervalSince(saved) < Self.cacheLifetime,
           let data = try? Data(contentsOf: cached), let json = try? JSON(data: data) {
            Self.freshness?.record(saved)
            return json
        }

        let versioned = url.appending(queryItems: [URLQueryItem(name: "v", value: Self.versionHash(salt: token))])
        var request = URLRequest(url: versioned, timeoutInterval: 60)
        request.setValue(token, forHTTPHeaderField: "X-API-KEY")
        let issuer = IssuerCheck()
        do {
            let (data, response) = try await URLSession.shared.data(for: request, delegate: issuer)
            switch (response as? HTTPURLResponse)?.statusCode ?? 0 {
            case 200:
                let json = try JSON(data: data)
                try? data.write(to: Self.cacheFile(url))
                Self.freshness?.record(Date())
                return json
            case 401, 403: throw APIError.invalidToken
            case 404: throw APIError.notFound
            case 429: throw APIError.rateLimited
            case let code: throw APIError.server(code)
            }
        } catch let error as URLError where error.code != .cancelled || issuer.rejected {
            // Offline or refused: fall back to the last response saved for this address.
            if let data = try? Data(contentsOf: cached) {
                let saved = (try? cached.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
                Self.freshness?.record(saved ?? .distantPast, offline: true)
                return try JSON(data: data)
            }
            if issuer.rejected { throw APIError.untrustedIssuer }
            throw error
        }
    }

    /// When each saved response on this device was written.
    static func savedDates() -> [Date] {
        let files = (try? FileManager.default.contentsOfDirectory(
            at: URL.cachesDirectory.appending(path: "api"), includingPropertiesForKeys: [.contentModificationDateKey])) ?? []
        return files.compactMap { (try? $0.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate }
    }

    private static func cacheFile(_ url: URL) -> URL {
        let folder = URL.cachesDirectory.appending(path: "api")
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let name = Data(url.absoluteString.utf8).base64EncodedString().replacingOccurrences(of: "/", with: "_")
        return folder.appending(path: String(name.suffix(200)))
    }
}
