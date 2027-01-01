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
    /// How long a saved response is kept at all, to be shown when offline. Older ones are deleted.
    static let offlineLifetime: TimeInterval = 24 * 60 * 60
    /// Set while the user pulls to refresh, to skip the saved response.
    @TaskLocal static var forceRefresh = false
    /// Set by a screen that wants to show the age of what it loads.
    @TaskLocal static var freshness: Freshness?

    func get(_ path: [String], query: [String: String] = [:]) async throws -> JSON {
        guard let token else { return try SampleData.response(path, query: query) }

        var url = URL(string: "https://api-pro.ransomware.live")!
        for component in path { url.append(path: component) }
        // The documented route for filtered listings ends with a slash.
        if path == ["victims"] { url = URL(string: url.absoluteString + "/")! }
        if !query.isEmpty {
            url.append(queryItems: query.sorted { $0.key < $1.key }.map { URLQueryItem(name: $0.key, value: $0.value) })
        }

        Self.removeExpired()
        let cached = Self.cacheFile(url)
        if !Self.forceRefresh,
           let saved = (try? cached.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate,
           Date().timeIntervalSince(saved) < Self.cacheLifetime,
           let data = try? Data(contentsOf: cached), let json = try? JSON(data: data) {
            Self.freshness?.record(saved)
            return json
        }

        var request = URLRequest(url: RequestSigner.sign(url, key: token), timeoutInterval: 60)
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

    /// Deletes the saved responses that are past `offlineLifetime`, and old logos.
    static func removeExpired() {
        LogoStore.removeExpired()
        let key = URLResourceKey.contentModificationDateKey
        let files = (try? FileManager.default.contentsOfDirectory(
            at: URL.cachesDirectory.appending(path: "api"), includingPropertiesForKeys: [key])) ?? []
        for file in files {
            if let saved = (try? file.resourceValues(forKeys: [key]))?.contentModificationDate,
               Date().timeIntervalSince(saved) > offlineLifetime {
                try? FileManager.default.removeItem(at: file)
            }
        }
    }

    private static func cacheFile(_ url: URL) -> URL {
        let folder = URL.cachesDirectory.appending(path: "api")
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let name = Data(url.absoluteString.utf8).base64EncodedString().replacingOccurrences(of: "/", with: "_")
        return folder.appending(path: String(name.suffix(200)))
    }
}
