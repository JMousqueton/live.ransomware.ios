import SwiftUI

/// Asks the user to update when `version.txt` in the public repository names a newer build.
///
/// `version.txt` holds one number, the latest build offered to testers. Raise it only
/// once that build can be installed from TestFlight.
enum UpdateCheck {
    static let versionFile = URL(string: "https://raw.githubusercontent.com/JMousqueton/live.ransomware.ios/main/version.txt")!
    /// Opens this app's page inside the TestFlight app.
    static let testFlightApp = URL(string: "itms-beta://testflight.apple.com/join/Nw6wue3r")!
    /// Used when the TestFlight app is not installed.
    static let testFlightWeb = URL(string: "https://testflight.apple.com/join/Nw6wue3r")!

    static func openTestFlight(with openURL: OpenURLAction) {
        openURL(testFlightApp) { opened in
            if !opened { openURL(testFlightWeb) }
        }
    }

    /// True when a newer build is listed. Any failure (offline, missing or unreadable
    /// file) means false: the check never gets in the way.
    static func isOutdated() async -> Bool {
        let request = URLRequest(url: versionFile, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200,
              let latest = Int(String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)),
              let current = (Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String).flatMap(Int.init)
        else { return false }
        return latest > current
    }
}

/// Checks each time the app comes to the front, and offers to open TestFlight.
struct UpdatePrompt: ViewModifier {
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL
    @State private var outdated = false

    func body(content: Content) -> some View {
        content
            .task(id: scenePhase) {
                guard scenePhase == .active else { return }
                if await UpdateCheck.isOutdated() { outdated = true }
            }
            .alert("Update available", isPresented: $outdated) {
                Button("Open TestFlight") { UpdateCheck.openTestFlight(with: openURL) }
                Button("Later", role: .cancel) {}
            } message: {
                Text("A newer version of the app is available. Please update it in TestFlight.")
            }
    }
}
