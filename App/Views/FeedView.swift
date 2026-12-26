import SwiftUI

struct FeedView: View {
    @EnvironmentObject private var model: AppModel
    // Kept on the device, so the feed reopens as it was left.
    @AppStorage("feedCountry") private var country = ""
    @AppStorage("feedSector") private var sector = ""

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
        let shown = victims.filter {
            (country.isEmpty || $0.country == country) && (sector.isEmpty || $0.sector == sector)
        }
        return List {
            PageHeading(title: "Latest Victims", symbol: "target")
            SampleBanner()
            if !country.isEmpty || !sector.isEmpty {
                Section {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack {
                            if !country.isEmpty {
                                chip("\(Country.flag(country)) \(Country.name(country))") { country = "" }
                            }
                            if !sector.isEmpty { chip(sector) { sector = "" } }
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

    private func filterMenu(_ victims: [Victim]) -> some View {
        // A saved choice stays listed even when no recent claim matches it.
        let countries = Set(victims.compactMap(\.country) + [country]).subtracting([""])
            .sorted { Country.name($0) < Country.name($1) }
        let sectors = Set(victims.compactMap(\.sector) + [sector]).subtracting([""]).sorted()
        return Menu {
            Picker(selection: $country) {
                Text("All countries").tag("")
                ForEach(countries, id: \.self) { Text("\(Country.flag($0)) \(Country.name($0))").tag($0) }
            } label: {
                Label("Country", systemImage: "globe")
            }
            .pickerStyle(.menu)
            Picker(selection: $sector) {
                Text("All sectors").tag("")
                ForEach(sectors, id: \.self) { Label($0, systemImage: SectorIcon.symbol($0)).tag($0) }
            } label: {
                Label("Sector", systemImage: "square.grid.2x2.fill")
            }
            .pickerStyle(.menu)
            if !country.isEmpty || !sector.isEmpty {
                Button("Clear filters", systemImage: "xmark.circle", role: .destructive) {
                    country = ""
                    sector = ""
                }
            }
        } label: {
            Label("Filters", systemImage: country.isEmpty && sector.isEmpty
                ? "line.3.horizontal.decrease.circle" : "line.3.horizontal.decrease.circle.fill")
        }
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
