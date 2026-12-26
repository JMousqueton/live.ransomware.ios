import SwiftUI

final class AppModel: ObservableObject {
    /// Every user calls the API with the built-in token.
    /// `-sampleData YES` at launch shows invented data, for screenshots and demos.
    let client = APIClient(token: UserDefaults.standard.bool(forKey: "sampleData") ? nil : BuiltInToken.value)
}

@main
struct RansomwareLiveApp: App {
    @StateObject private var model = AppModel()

    init() {
        // Clears out old copies even before anything is loaded.
        APIClient.removeExpired()
        // Tells Siri which countries its phrases can name.
        RansomwareShortcuts.updateAppShortcutParameters()
        // The font of the Feed title (Permanent Marker, Apache 2.0).
        if let font = Bundle.main.url(forResource: "PermanentMarker-Regular", withExtension: "ttf") {
            CTFontManagerRegisterFontsForURL(font as CFURL, .process, nil)
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(model)
                .modifier(UpdatePrompt())
        }
    }
}

struct RootView: View {
    var body: some View {
        TabView {
            FeedView().tabItem { Label("Feed", systemImage: "list.bullet.rectangle") }
            SearchView().tabItem { Label("Search", systemImage: "magnifyingglass") }
            GroupsView().tabItem { Label("Groups", systemImage: "person.3") }
            StatsView().tabItem { Label("Stats", systemImage: "chart.bar") }
        }
    }
}
