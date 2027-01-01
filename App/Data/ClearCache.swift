import Foundation

/// The last keywords that found something, newest first. Kept on the device only.
enum RecentSearches {
    static let key = "recentSearches"
    private static let limit = 8

    static func list(_ stored: String) -> [String] {
        stored.split(separator: "\n").map(String.init)
    }

    static func adding(_ keyword: String, to stored: String) -> String {
        let others = list(stored).filter { $0.caseInsensitiveCompare(keyword) != .orderedSame }
        return ([keyword] + others).prefix(limit).joined(separator: "\n")
    }
}

/// Kept apart from the client so that the widget, which has no logos to clear, can share it.
extension APIClient {
    /// Posted after the cache is emptied, so open screens load again.
    static let cacheCleared = Notification.Name("cacheCleared")

    /// Removes every saved response, logo and screenshot from this device.
    static func clearCache() {
        try? FileManager.default.removeItem(at: URL.cachesDirectory.appending(path: "api"))
        URLCache.shared.removeAllCachedResponses()
        LogoStore.clear()
        UserDefaults.standard.removeObject(forKey: RecentSearches.key)
        NotificationCenter.default.post(name: cacheCleared, object: nil)
    }
}
