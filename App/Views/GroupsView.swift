import SwiftUI

struct GroupsView: View {
    @EnvironmentObject private var model: AppModel
    @State private var filter = ""
    @State private var byName = false

    var body: some View {
        NavigationStack {
            Loader {
                GroupSummary.list(try await model.client.get(["groups"]))
            } content: { groups in
                let shown = groups
                    .filter { filter.isEmpty || "\($0.name) \($0.altName ?? "")".localizedCaseInsensitiveContains(filter) }
                    .sorted { byName ? $0.name < $1.name : ($0.victims ?? 0, $1.name) > ($1.victims ?? 0, $0.name) }
                List {
                    PageHeading(title: "Groups", symbol: nil)
                    SampleBanner()
                    Section { SearchField(prompt: "Filter groups", text: $filter) }
                        .listSectionSpacing(.compact)
                    Picker("Sort", selection: $byName) {
                        Text("Most victims").tag(false)
                        Text("Name").tag(true)
                    }
                    .pickerStyle(.segmented)
                    Section("\(shown.count) groups") {
                        ForEach(shown) { group in
                            NavigationLink {
                                GroupDetailView(name: group.name)
                            } label: {
                                HStack(spacing: 12) {
                                    IconTile(symbol: "person.3.fill", size: 34)
                                    Text(group.name)
                                    Spacer()
                                    if let count = group.victims {
                                        Text(count.formatted())
                                            .font(.subheadline).monospacedDigit().foregroundStyle(.secondary)
                                    }
                                }
                            }
                        }
                    }
                }
                .scrollDismissesKeyboard(.immediately)
            }
            .navigationTitle("Groups")
            .navigationBarTitleDisplayMode(.inline)
            .modifier(BrandTitle())
            .modifier(AboutButton())
        }
    }
}

struct GroupDetailView: View {
    @EnvironmentObject private var model: AppModel
    let name: String

    var body: some View {
        Loader {
            let group = GroupDetail(try await model.client.get(["groups", name]))
            // The logos are an extra: the page still shows if this listing fails.
            let iocs = try? await model.client.get(["iocs"])
            return (group: group, contacts: iocs.map { ContactChannel.list($0, group: name) } ?? [])
        } content: { group, contacts in
            List {
                Section {
                    if let count = group.victims { IconRow(symbol: "target", title: "Victims", value: "\(count)") }
                    if let date = group.firstSeen {
                        IconRow(symbol: "calendar", title: "First seen", value: date.formatted(date: .abbreviated, time: .omitted))
                    }
                    if let date = group.lastSeen {
                        IconRow(symbol: "clock.fill", title: "Last seen", value: date.formatted(date: .abbreviated, time: .omitted))
                    }
                    NavigationLink {
                        GroupVictimsView(name: name)
                    } label: {
                        Label("Claimed victims", systemImage: "list.bullet.rectangle")
                    }
                } header: {
                        Label("Activity", systemImage: "waveform.path.ecg")
                    }
                if !contacts.isEmpty {
                    // Logo and name only: no address and nothing to tap.
                    Section {
                        ForEach(contacts) { channel in
                            Label(channel.label, systemImage: channel.symbol)
                        }
                    } header: {
                        Label("IoC · Contact by", systemImage: "bubble.left.and.bubble.right.fill")
                    }
                }
                if let summary = group.summary {
                    Section { Text(verbatim: summary).textSelection(.enabled) } header: {
                        Label("Profile", systemImage: "doc.text.fill")
                    }
                }
                if !group.tactics.isEmpty {
                    Section {
                        ForEach(group.tactics) { tactic in
                            DisclosureGroup(tactic.name) {
                                ForEach(tactic.techniques) { LabeledContent($0.label, value: $0.value) }
                            }
                        }
                    } header: {
                        Label("MITRE ATT&CK", systemImage: "shield.lefthalf.filled")
                    }
                }
                if !group.vulnerabilities.isEmpty {
                    Section {
                        ForEach(group.vulnerabilities) { item in
                            LabeledContent {
                                Text(item.score.map { "CVSS \($0)" } ?? "")
                            } label: {
                                Text(item.id)
                                if let product = item.product { Text(product) }
                            }
                        }
                    } header: {
                        Label("Exploited vulnerabilities", systemImage: "exclamationmark.shield.fill")
                    }
                }
                if !group.tools.isEmpty {
                    Section {
                        ForEach(group.tools) { tool in
                            VStack(alignment: .leading) {
                                Text(tool.label).font(.caption).foregroundStyle(.secondary)
                                Text(tool.value)
                            }
                        }
                    } header: {
                        Label("Tools", systemImage: "wrench.and.screwdriver.fill")
                    }
                }
            }
        }
        .navigationTitle(name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ShareLink(item: URL(string: "https://www.ransomware.live/group")!.appending(path: name),
                      subject: Text(name), message: Text("Ransomware group profile: \(name)"))
        }

    }
}

struct GroupVictimsView: View {
    @EnvironmentObject private var model: AppModel
    let name: String

    var body: some View {
        Loader {
            Victim.list(try await model.client.get(["victims"], query: ["group": name]))
                .sorted { ($0.discovered ?? .distantPast) > ($1.discovered ?? .distantPast) }
        } content: { victims in
            List(victims) { VictimRow(victim: $0) }
        }
        .navigationTitle("\(name) victims")
        .navigationBarTitleDisplayMode(.inline)
    }
}
