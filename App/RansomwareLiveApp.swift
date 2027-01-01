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
    /// The claim tapped in the widget.
    @State private var linked: LinkedClaim?

    var body: some View {
        TabView {
            FeedView().tabItem { Label("Feed", systemImage: "list.bullet.rectangle") }
            SearchView().tabItem { Label("Search", systemImage: "magnifyingglass") }
            GroupsView().tabItem { Label("Groups", systemImage: "person.3") }
            StatsView().tabItem { Label("Stats", systemImage: "chart.bar") }
        }
        .onOpenURL { url in
            if let claim = Victim.linked(in: url) { linked = LinkedClaim(id: claim.id, country: claim.country) }
        }
        .sheet(item: $linked) { claim in
            SheetPage { LinkedVictimView(claim: claim) }.id(claim.id)
        }
    }
}

struct LinkedClaim: Identifiable {
    let id: String
    var country: String?
}

/// Finds a claim in the listing the widget showed and opens its page.
struct LinkedVictimView: View {
    @EnvironmentObject private var model: AppModel
    let claim: LinkedClaim

    @State private var victim: Victim?
    @State private var problem: String?

    var body: some View {
        if let victim {
            VictimDetailView(victim: victim)
        } else if let problem {
            ContentUnavailableView("Couldn't open this claim", systemImage: "exclamationmark.triangle",
                                   description: Text(problem))
        } else {
            ProgressView().task { await find() }
        }
    }

    private func find() async {
        do {
            victim = try await latest()
            // The widget may have newer claims than the app's saved copy.
            if victim == nil {
                victim = try await APIClient.$forceRefresh.withValue(true) { try await latest() }
            }
            if victim == nil { problem = "It is no longer among the latest claims." }
        } catch {
            problem = error.localizedDescription
        }
    }

    private func latest() async throws -> Victim? {
        let listed = if let country = claim.country {
            try await model.client.claims(country: country).latest
        } else {
            Victim.list(try await model.client.get(["victims", "recent"]))
        }
        return listed.first { $0.id == claim.id }
    }
}
