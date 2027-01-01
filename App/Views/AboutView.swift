import SwiftUI

struct AboutView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var outdated = false
    @State private var cleared = false
    @State private var confirming = false

    var body: some View {
        NavigationStack {
            Form {
                PageHeading(title: "About", symbol: "info.circle.fill")
                Link("Data from ransomware.live", destination: URL(string: "https://www.ransomware.live")!)
                Section {
                    Text("Ransomware.live indexes information that ransomware groups publish on their publicly reachable leak sites, along with open sources. We do not download, host or redistribute stolen data, and we take steps to redact sensitive content from screenshots, which stay blurred in this app until you tap them.")
                    Text("Listings reflect claims made by criminal groups and have not been verified by Ransomware.live. Inclusion does not mean an organisation was breached or acted wrongly. Affected organisations can [request a review or takedown](https://www.ransomware.live/support).")
                    Text("This app supports public awareness, research, law enforcement and cyber-resilience. The information shown here must not be used to prospect, solicit or advertise to the listed organisations: Ransomware.live never does so, and such use is prohibited by our [Terms & Conditions](https://www.ransomware.live/t&c).")
                } header: {
                    Label("Legal disclaimer", systemImage: "building.columns.fill")
                }
                .font(.footnote)
                Section {
                    Link(destination: URL(string: "https://www.ransomware.live/privacy-ios")!) {
                        Label("Privacy policy", systemImage: "hand.raised.fill")
                    }
                }
                Section {
                    LabeledContent("Data kept for", value: "\(Int(APIClient.cacheLifetime / 60)) minutes")
                    // Re-read often, so it follows a reset and the reload after it.
                    TimelineView(.periodic(from: .now, by: 2)) { context in
                        let newest = APIClient.savedDates().max()
                        LabeledContent("Last update", value: newest.map { AgeBar.age($0, at: context.date) } ?? "none")
                    }
                    Button(role: .destructive) {
                        confirming = true
                    } label: {
                        Label(cleared ? "Cache cleared" : "Reset cache", systemImage: cleared ? "checkmark" : "trash")
                            .foregroundStyle(cleared ? Color.secondary : Color.red)
                    }
                    .disabled(cleared)
                    .alert("Reset the cache?", isPresented: $confirming) {
                        Button("Reset", role: .destructive) {
                            APIClient.clearCache()
                            cleared = true
                        }
                        Button("Cancel", role: .cancel) {}
                    } message: {
                        Text("Saved data, logos and recent searches are removed from this device. Data is downloaded again. If you are offline, nothing can be shown until you reconnect.")
                    }
                } header: {
                    Label("Local cache", systemImage: "internaldrive.fill")
                } footer: {
                    Text("Data is saved on this device and reused for \(Int(APIClient.cacheLifetime / 60)) minutes. Pull down on a list to refresh sooner. When you are offline, saved copies up to \(Int(APIClient.offlineLifetime / 3600)) hours old are shown. Older ones are deleted, and resetting removes them all.")
                }
                Section {
                    VStack(spacing: 6) {
                        Text(Self.version)
                            .foregroundStyle(.secondary)
                        if outdated {
                            Button {
                                UpdateCheck.openTestFlight(with: openURL)
                            } label: {
                                HStack(spacing: 5) {
                                    Image(systemName: "arrow.down.circle.fill")
                                    Text("An update is available")
                                }
                            }
                            .buttonStyle(.borderless)
                        }
                    }
                    .font(.footnote)
                    .frame(maxWidth: .infinity)
                    .listRowBackground(Color.clear)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { dismiss() } }
            .task { outdated = await UpdateCheck.isOutdated() }
        }
    }

    private static var version: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return "Version \(version) (build \(build))"
    }
}
