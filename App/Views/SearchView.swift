import SwiftUI

struct SearchView: View {
    @EnvironmentObject private var model: AppModel
    @State private var text = ""
    @State private var country = ""
    @State private var sector = ""
    @State private var sectors: [String] = []
    @State private var results: [Victim]?
    @State private var error: String?
    @State private var loading = false
    @State private var freshness: Freshness?
    @AppStorage(RecentSearches.key) private var recent = ""

    private var query: [String: String] {
        var query: [String: String] = [:]
        let keyword = text.trimmingCharacters(in: .whitespaces)
        if !keyword.isEmpty { query["q"] = keyword }
        if !country.isEmpty { query["country"] = country }
        if !sector.isEmpty { query["sector"] = sector }
        return query
    }

    var body: some View {
        ListDetail(hint: "Select a victim", symbol: "magnifyingglass") {
            List {
                PageHeading(title: "Search", symbol: "magnifyingglass")
                SampleBanner()
                Section { SearchField(prompt: "Company or domain", text: $text) }
                    .listSectionSpacing(.compact)
                Section {
                    Picker(selection: $country) {
                        Text("All").tag("")
                        ForEach(Self.countries, id: \.self) { Text(Country.name($0)).tag($0) }
                    } label: {
                            Label("Country", systemImage: "globe")
                        }
                    Picker(selection: $sector) {
                        Text("All").tag("")
                        ForEach(sectors, id: \.self) { Text($0).tag($0) }
                    } label: {
                            Label("Sector", systemImage: "square.grid.2x2.fill")
                        }
                }
                if loading {
                    ProgressView().frame(maxWidth: .infinity)
                } else if let error {
                    Text(error).foregroundStyle(.secondary)
                } else if let results {
                    Section(results.count == 1 ? "1 result" : "\(results.count.formatted()) results") {
                        ForEach(results) { VictimRow(victim: $0) }
                    }
                } else {
                    if !recent.isEmpty && query.isEmpty {
                        Section {
                            ForEach(RecentSearches.list(recent), id: \.self) { keyword in
                                Button {
                                    text = keyword
                                } label: {
                                    Label(keyword, systemImage: "clock.arrow.circlepath")
                                        .foregroundStyle(.primary)
                                }
                            }
                        } header: {
                            HStack {
                                Text("Recent searches")
                                Spacer()
                                Button("Clear") { recent = "" }.font(.subheadline)
                            }
                        }
                    }
                    // No row background: a white pill here reads as a second search box.
                    Text("Enter a company or domain, or pick a filter.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                        .listRowBackground(Color.clear)
                }
            }
            .refreshable { await APIClient.$forceRefresh.withValue(true) { await search(query, pause: false) } }
            .safeAreaInset(edge: .bottom) {
                if results != nil { AgeBar(freshness: freshness) }
            }
            .navigationTitle("Search")
            .navigationBarTitleDisplayMode(.inline)
            .scrollDismissesKeyboard(.immediately)
            .modifier(BrandTitle())
            .modifier(AboutButton())
            .task {
                if sectors.isEmpty, let json = try? await model.client.get(["listsectors"]) {
                    sectors = Sectors.list(json)
                }
            }
            .task(id: query) {
                await search(query)
                // Remembered only once it has stayed on screen, so half-typed words are not kept.
                guard let keyword = query["q"], results?.isEmpty == false,
                      (try? await Task.sleep(for: .seconds(2))) != nil else { return }
                recent = RecentSearches.adding(keyword, to: recent)
            }
        }
    }

    private func search(_ query: [String: String], pause: Bool = true) async {
        error = nil
        guard !query.isEmpty else { results = nil; loading = false; return }
        do {
            // Wait for typing to pause; a newer query cancels this task.
            if pause {
                try await Task.sleep(for: .milliseconds(400))
                loading = true
            }
            let path = query["q"] == nil ? ["victims"] : ["victims", "search"]
            let report = Freshness()
            let found = Victim.list(try await APIClient.$freshness.withValue(report) {
                try await model.client.get(path, query: query)
            })
            try Task.checkCancellation()
            results = found
            freshness = report
        } catch {
            if Task.isCancelled { return }
            results = nil
            self.error = error.localizedDescription
        }
        loading = false
    }

    private static let countries = Locale.Region.isoRegions
        .map(\.identifier)
        .filter { $0.count == 2 && $0.allSatisfy(\.isLetter) }
        .sorted { Country.name($0) < Country.name($1) }
}
