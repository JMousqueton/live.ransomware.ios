import Foundation

/// Kept apart from the client so that the widget, which has no logos to clear, can share it.
extension APIClient {
    /// Posted after the cache is emptied, so open screens load again.
    static let cacheCleared = Notification.Name("cacheCleared")

    /// Removes every saved response, logo and screenshot from this device.
    static func clearCache() {
        try? FileManager.default.removeItem(at: URL.cachesDirectory.appending(path: "api"))
        URLCache.shared.removeAllCachedResponses()
        LogoStore.clear()
        NotificationCenter.default.post(name: cacheCleared, object: nil)
    }
}
