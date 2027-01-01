import Charts
import SwiftUI

/// What one group claimed over the last six months: per month, by country and by sector.
struct GroupTrends: View {
    let name: String
    let victims: [Victim]

    private struct Bucket: Identifiable {
        let key: String
        let count: Int
        var id: String { key }
    }

    var body: some View {
        if !victims.isEmpty {
            Section {
                Chart(months) {
                    BarMark(x: .value("Month", $0.key), y: .value("Claims", $0.count))
                }
                .frame(height: 180)
                .padding(.vertical, 8)
            } header: {
                Label("Claims per month", systemImage: "chart.bar.fill")
            }
            ranking("Top countries, 6 months", "globe", by: \.country, title: Country.name) {
                Text(Country.flag($0)).font(.title2).frame(width: 30, height: 30)
                    .accessibilityHidden(true)
            }
            ranking("Top sectors, 6 months", "square.grid.2x2.fill", by: \.sector, title: { $0 }) {
                IconTile(symbol: SectorIcon.symbol($0), size: 30)
            }
        }
    }

    /// The current month and the five before it, in UTC as the service counts them.
    private var months: [Bucket] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let names = Locale(identifier: "en_US_POSIX").calendar.shortMonthSymbols
        let counts = Dictionary(victims.compactMap { victim in
            victim.discovered.map { (calendar.dateComponents([.year, .month], from: $0), 1) }
        }, uniquingKeysWith: +)
        return (0..<6).reversed().compactMap { back in
            calendar.date(byAdding: .month, value: -back, to: Date()).map { date in
                let month = calendar.dateComponents([.year, .month], from: date)
                return Bucket(key: names[month.month! - 1], count: counts[month] ?? 0)
            }
        }
    }

    @ViewBuilder
    private func ranking<Leading: View>(
        _ header: String, _ symbol: String, by field: KeyPath<Victim, String?>,
        title: @escaping (String) -> String,
        @ViewBuilder leading: @escaping (String) -> Leading
    ) -> some View {
        let buckets = Dictionary(victims.compactMap { $0[keyPath: field] }.map { ($0, 1) }, uniquingKeysWith: +)
            .map { Bucket(key: $0.key, count: $0.value) }
            .sorted { ($0.count, $1.key) > ($1.count, $0.key) }
            .prefix(5)
        if let top = buckets.first?.count {
            Section {
                ForEach(buckets) { bucket in
                    NavigationLink {
                        List {
                            Section(bucket.count == 1 ? "1 claim in 6 months" : "\(bucket.count.formatted()) claims in 6 months") {
                                ForEach(victims.filter { $0[keyPath: field] == bucket.key }) { VictimRow(victim: $0) }
                            }
                        }
                        .navigationTitle("\(name) · \(title(bucket.key))")
                        .navigationBarTitleDisplayMode(.inline)
                    } label: {
                        HStack(spacing: 12) {
                            leading(bucket.key)
                            VStack(alignment: .leading, spacing: 6) {
                                LabeledContent(title(bucket.key), value: bucket.count.formatted())
                                ProgressView(value: Double(bucket.count), total: Double(top))
                                    .accessibilityHidden(true)
                            }
                        }
                    }
                }
            } header: {
                Label(header, systemImage: symbol)
            }
        }
    }
}
