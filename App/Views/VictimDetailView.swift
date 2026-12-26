import SwiftUI

struct VictimDetailView: View {
    let victim: Victim
    @EnvironmentObject private var model: AppModel
    @State private var revealed = false
    @State private var isEmergingGroup = false
    @State private var notices: [Notice] = []

    var body: some View {
        List {
            Section {
                LabeledContent {
                    NavigationLink {
                        GroupDetailView(name: victim.group)
                    } label: {
                        HStack(spacing: 6) {
                            GroupTag(name: victim.group)
                            if isEmergingGroup { EmergingTag() }
                        }
                    }
                } label: {
                    Label("Group", systemImage: "person.3.fill")
                }
                if let code = victim.country {
                    IconRow(symbol: "globe", title: "Country", value: "\(Country.flag(code)) \(Country.name(code))")
                }
                if let sector = victim.sector { IconRow(symbol: SectorIcon.symbol(sector), title: "Sector", value: sector) }
                if let website = victim.website { IconRow(symbol: "link", title: "Website", value: website) }
                if let date = victim.attacked {
                    IconRow(symbol: "calendar", title: "Estimated attack", value: date.formatted(date: .abbreviated, time: .omitted))
                }
                if let date = victim.discovered {
                    IconRow(symbol: "eye.fill", title: "Discovered", value: date.formatted(date: .abbreviated, time: .shortened))
                }
            }
            ForEach(notices) { notice in
                Section {
                    Label {
                        VStack(alignment: .leading, spacing: 4) {
                            ForEach(Array(notice.lines.enumerated()), id: \.offset) { _, line in
                                // Plain text for the same reason as the claim below.
                                Text(verbatim: line)
                                    .font(line.hasPrefix("Notice ·") ? .caption : .body)
                                    .foregroundStyle(line.hasPrefix("Notice ·") ? .secondary : .primary)
                            }
                        }
                        .textSelection(.enabled)
                    } icon: {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(.red)
                    }
                }
            }
            if let summary = victim.summary {
                // Plain text on purpose: leak-site addresses must not become links.
                Section { Text(verbatim: summary).textSelection(.enabled) } header: {
                        Label("Claim", systemImage: "quote.opening")
                    }
            }
            if !victim.infostealer.isEmpty {
                Section {
                    ForEach(victim.infostealer) { IconRow(symbol: "key.fill", title: $0.label, value: $0.value) }
                } header: {
                        Label("Infostealer exposure (Hudson Rock)", systemImage: "ladybug.fill")
                    }
            }
            if let url = victim.screenshot {
                Section {
                    AsyncImage(url: url) { phase in
                        switch phase {
                        case .success(let image):
                            image.resizable().scaledToFit()
                                .blur(radius: revealed ? 0 : 18)
                                .clipped()
                                .overlay {
                                    if !revealed {
                                        Label("Tap to reveal", systemImage: "eye.slash")
                                            .padding(10).background(.thinMaterial, in: Capsule())
                                    }
                                }
                                .onTapGesture { revealed.toggle() }
                        case .failure:
                            Text("Screenshot unavailable").foregroundStyle(.secondary)
                        default:
                            ProgressView()
                        }
                    }
                } header: {
                        Label("Leak site screenshot", systemImage: "photo")
                    }
            }
            if victim.press != nil || victim.permalink != nil {
                Section("Links") {
                    if let url = victim.press, isSafe(url) { Link(destination: url) { Label("Press coverage", systemImage: "newspaper.fill") } }
                    if let url = victim.permalink, isSafe(url) { Link(destination: url) { Label("View on ransomware.live", systemImage: "arrow.up.right.square") } }
                }
            }
        }
        .task(id: victim.id) {
            if let page = victim.permalink { notices = await Notice.load(from: page) }
        }
        .task(id: victim.group) {
            // An extra: the page shows without the tag if the group can't be loaded.
            let detail = try? await model.client.get(["groups", victim.group])
            isEmergingGroup = detail.map { GroupDetail($0).isEmerging } ?? false
        }
        .navigationTitle(victim.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            // Shares the website page, never a leak-site address.
            if let url = victim.permalink, isSafe(url) {
                ShareLink(item: url, subject: Text(victim.name),
                          message: Text("\(victim.name): ransomware claim by \(victim.group)"))
            }
        }
    }

    private func isSafe(_ url: URL) -> Bool {
        url.scheme == "https" && url.host()?.hasSuffix(".onion") == false
    }
}
