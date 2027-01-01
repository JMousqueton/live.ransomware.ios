import SwiftUI
import Charts

private struct Bucket: Identifiable {
    let name: String
    let count: Int
    var id: String { name }
}

/// Totals and six-month counts, all worked out by the server.
private struct Overview {
    let stats: Stats
    let months: [Bucket]
    let groups: [Bucket]
    let sectors: [Bucket]
    let countries: [Bucket]

    static func load(_ client: APIClient) async throws -> Overview {
        let json = try await client.get(["stats", "summary"], query: ["months": "6"])
        let names = Locale(identifier: "en_US_POSIX").calendar.shortMonthSymbols
        let months = json["months"].array.compactMap { item -> Bucket? in
            guard let month = item.first("month"), let number = Int(month.suffix(2)), (1...12).contains(number),
                  let count = item["count"].int else { return nil }
            return Bucket(name: names[number - 1], count: count)
        }
        func ranked(_ key: String) -> [Bucket] {
            json[key].array.compactMap { item in
                guard let name = item.first("name"), let count = item["count"].int else { return nil }
                return Bucket(name: name, count: count)
            }
        }
        return Overview(stats: Stats(json), months: months,
                        groups: ranked("groups"), sectors: ranked("sectors"), countries: ranked("countries"))
    }
}

struct StatsView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        NavigationStack {
            Loader {
                try await Overview.load(model.client)
            } content: { overview in
                List {
                    PageHeading(title: "Statistics", symbol: "chart.bar.fill")
                    SampleBanner()
                    Section {
                        HStack(spacing: 12) {
                            total("Victims", "target", overview.stats.victims)
                            total("Groups", "person.3.fill", overview.stats.groups)
                        }
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                    } header: {
                        Label("All time", systemImage: "infinity")
                    }
                    Section {
                        Chart(overview.months) {
                            BarMark(x: .value("Month", $0.name), y: .value("Claims", $0.count))
                        }
                        .frame(height: 200)
                        .padding(.vertical, 8)
                    } header: {
                        Label("Claims per month", systemImage: "chart.bar.fill")
                    }
                    ranking("Top groups, 6 months", "person.3.fill", overview.groups,
                            field: "group") { _ in
                        IconTile(symbol: "person.fill", size: 34)
                    }
                    ranking("Top sectors, 6 months", "square.grid.2x2.fill", overview.sectors,
                            field: "sector") {
                        IconTile(symbol: SectorIcon.symbol($0), size: 34)
                    }
                    ranking("Top countries, 6 months", "globe", overview.countries, name: Country.name,
                            field: "country") {
                        Text(Country.flag($0)).font(.title).frame(width: 34, height: 34)
                            .accessibilityHidden(true)
                    }
                }
            }
            .navigationTitle("Statistics")
            .navigationBarTitleDisplayMode(.inline)
            .modifier(BrandTitle())
            .modifier(AboutButton())
        }
    }

    private func total(_ title: String, _ symbol: String, _ value: Int?) -> some View {
        VStack(spacing: 8) {
            IconTile(symbol: symbol, size: 44)
            Text(value?.formatted() ?? "–").font(.title.bold()).monospacedDigit()
            Text(title).font(.subheadline).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
        .background(RoundedRectangle(cornerRadius: 20).fill(Color(.secondarySystemGroupedBackground)))
        .accessibilityElement(children: .combine)
    }

    private func ranking<Leading: View>(
        _ title: String, _ symbol: String, _ buckets: [Bucket],
        name: @escaping (String) -> String = { $0 },
        field: String,
        @ViewBuilder leading: @escaping (String) -> Leading
    ) -> some View {
        Section {
            ForEach(buckets) { bucket in
                NavigationLink {
                    BucketView(title: name(bucket.name), query: [field: bucket.name, "months": "6"])
                } label: {
                    HStack(spacing: 12) {
                        leading(bucket.name)
                        VStack(alignment: .leading, spacing: 6) {
                            LabeledContent(name(bucket.name), value: bucket.count.formatted())
                            ProgressView(value: Double(bucket.count), total: Double(buckets.first?.count ?? 1))
                                .accessibilityHidden(true)
                        }
                    }
                }
            }
        } header: {
            Label(title, systemImage: symbol)
        }
    }
}

/// The claims behind one ranking row, fetched when it is opened.
private struct BucketView: View {
    @EnvironmentObject private var model: AppModel
    let title: String
    let query: [String: String]

    var body: some View {
        Loader {
            Victim.list(try await model.client.get(["victims"], query: query))
                .sorted { ($0.discovered ?? .distantPast) > ($1.discovered ?? .distantPast) }
        } content: { victims in
            List {
                Section(victims.count == 1 ? "1 claim in 6 months" : "\(victims.count.formatted()) claims in 6 months") {
                    ForEach(victims) { VictimRow(victim: $0) }
                }
            }
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
}
