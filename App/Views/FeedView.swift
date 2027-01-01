import SwiftUI

struct FeedView: View {
    @EnvironmentObject private var model: AppModel
    // Kept on the device, so the feed reopens as it was left.
    // Several choices each, one per line.
    @AppStorage("feedCountry") private var country = ""
    @AppStorage("feedSector") private var sector = ""
    @State private var allSectors: [String] = []

    private var countries: Set<String> { FeedFilter.set(country) }
    private var sectors: Set<String> { FeedFilter.set(sector) }

    var body: some View {
        ListDetail(hint: "Select a victim", symbol: "target") {
            Loader {
                Victim.list(try await model.client.get(["victims", "recent"]))
            } content: { victims in
                list(victims)
            }
            .navigationTitle("Latest Victims")
            .navigationBarTitleDisplayMode(.inline)
            .modifier(BrandTitle())
            .modifier(AboutButton())
        }
    }

    private func list(_ victims: [Victim]) -> some View {
        // Any of the chosen countries, and any of the chosen sectors.
        let countries = countries, sectors = sectors
        let shown = victims.filter {
            (countries.isEmpty || countries.contains(FeedFilter.value($0.country)))
                && (sectors.isEmpty || sectors.contains(FeedFilter.value($0.sector)))
        }
        return List {
            PageHeading(title: "Latest Victims", symbol: "target")
            SampleBanner()
            if !countries.isEmpty || !sectors.isEmpty {
                Section {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack {
                            ForEach(countries.sorted { Country.name($0) < Country.name($1) }, id: \.self) { code in
                                chip(code == FeedFilter.missing ? FeedFilter.noCountry : "\(Country.flag(code)) \(Country.name(code))") {
                                    country = FeedFilter.toggle(code, in: country)
                                }
                            }
                            ForEach(sectors.sorted(), id: \.self) { name in
                                chip(name == FeedFilter.missing ? FeedFilter.noSector : name) { sector = FeedFilter.toggle(name, in: sector) }
                            }
                        }
                    }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                }
            }
            if shown.isEmpty {
                Text("No recent claim matches these filters.").foregroundStyle(.secondary)
            }
            ForEach(days(shown), id: \.title) { day in
                Section("\(day.title) · \(day.victims.count)") {
                    ForEach(day.victims) { VictimRow(victim: $0) }
                }
            }
        }
        .toolbar {
            ToolbarItem(placement: .topBarLeading) { filterMenu(victims) }
        }
        .task {
            // If it can't be loaded, the sectors of the recent claims remain.
            if allSectors.isEmpty, let json = try? await model.client.get(["listsectors"]) {
                allSectors = Sectors.list(json)
            }
        }
    }

    private func days(_ victims: [Victim]) -> [(title: String, victims: [Victim])] {
        let calendar = Calendar.current
        let grouped = Dictionary(grouping: victims) { victim -> Int in
            guard let date = victim.discovered else { return 2 }
            if calendar.isDateInToday(date) { return 0 }
            return calendar.isDateInYesterday(date) ? 1 : 2
        }
        return ["Today", "Yesterday", "Earlier"].enumerated().compactMap { index, title in
            grouped[index].map { (title, $0) }
        }
    }

    /// Two submenus that stay open, so several choices can be ticked in one go.
    /// All countries and sectors are offered, those with recent claims first.
    private func filterMenu(_ victims: [Victim]) -> some View {
        let countryCounts = counts(victims, \.country)
        let sectorCounts = counts(victims, \.sector)
        // A saved choice stays on top even when no recent claim matches it.
        let recent = Set(countryCounts.keys).union(countries).subtracting([FeedFilter.missing])
        let others = Country.all.filter { !recent.contains($0) }
        let sectorNames = Set(allSectors).union(sectorCounts.keys).union(sectors)
            .subtracting(["Not Found", FeedFilter.missing]).sorted()

        return Menu {
            Menu {
                Section("In recent claims") {
                    ForEach(recent.sorted { Country.name($0) < Country.name($1) }, id: \.self) { code in
                        countryChoice(code, count: countryCounts[code])
                    }
                }
                Section("Other countries") {
                    ForEach(others, id: \.self) { countryChoice($0, count: nil) }
                }
                Section {
                    Toggle(title(FeedFilter.noCountry, count: countryCounts[FeedFilter.missing]),
                           isOn: chosen(FeedFilter.missing, in: $country))
                        .menuActionDismissBehavior(.disabled)
                }
            } label: {
                Label("Country", systemImage: "globe")
            }
            .menuActionDismissBehavior(.disabled)
            Menu {
                ForEach(sectorNames, id: \.self) { name in
                    Toggle(isOn: chosen(name, in: $sector)) {
                        Label(title(name, count: sectorCounts[name]), systemImage: SectorIcon.symbol(name))
                    }
                    .menuActionDismissBehavior(.disabled)
                }
                Section {
                    Toggle(isOn: chosen(FeedFilter.missing, in: $sector)) {
                        Label(title(FeedFilter.noSector, count: sectorCounts[FeedFilter.missing]),
                              systemImage: "questionmark.circle")
                    }
                    .menuActionDismissBehavior(.disabled)
                }
            } label: {
                Label("Sector", systemImage: "square.grid.2x2.fill")
            }
            .menuActionDismissBehavior(.disabled)
            if !countries.isEmpty || !sectors.isEmpty {
                Button("Clear filters", systemImage: "xmark.circle", role: .destructive) {
                    country = ""
                    sector = ""
                }
            }
        } label: {
            Label("Filters", systemImage: countries.isEmpty && sectors.isEmpty
                ? "line.3.horizontal.decrease.circle" : "line.3.horizontal.decrease.circle.fill")
        }
    }

    private func countryChoice(_ code: String, count: Int?) -> some View {
        Toggle(title("\(Country.flag(code)) \(Country.name(code))", count: count), isOn: chosen(code, in: $country))
            .menuActionDismissBehavior(.disabled)
    }

    private func title(_ name: String, count: Int?) -> String {
        count.map { "\(name) (\($0.formatted()))" } ?? name
    }

    private func counts(_ victims: [Victim], _ field: KeyPath<Victim, String?>) -> [String: Int] {
        Dictionary(victims.map { (FeedFilter.value($0[keyPath: field]), 1) }, uniquingKeysWith: +)
    }

    private func chosen(_ value: String, in saved: Binding<String>) -> Binding<Bool> {
        Binding(get: { FeedFilter.set(saved.wrappedValue).contains(value) },
                set: { _ in saved.wrappedValue = FeedFilter.toggle(value, in: saved.wrappedValue) })
    }

    private func chip(_ title: String, remove: @escaping () -> Void) -> some View {
        Button(action: remove) {
            HStack(spacing: 6) {
                Text(title)
                Image(systemName: "xmark.circle.fill")
            }
            .font(.subheadline.weight(.medium))
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(Capsule().fill(.tint.opacity(0.12)))
        }
        .buttonStyle(.borderless)
        .accessibilityLabel("Remove filter \(title)")
    }
}

/// The Feed's filters are saved as one choice per line.
enum FeedFilter {
    /// Stands for a claim that has no country or no sector.
    static let missing = "-"
    static let noCountry = "No country defined"
    static let noSector = "No sector found"

    static func value(_ field: String?) -> String {
        field.flatMap { $0.isEmpty ? nil : $0 } ?? missing
    }

    static func set(_ saved: String) -> Set<String> {
        Set(saved.split(separator: "\n").map(String.init))
    }

    static func toggle(_ value: String, in saved: String) -> String {
        set(saved).symmetricDifference([value]).sorted().joined(separator: "\n")
    }
}
