import AppIntents
import WidgetKit

/// What "Edit Widget" offers.
struct WidgetSettings: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Latest claims"
    static let description = IntentDescription("Show claims for one country or all.")

    @Parameter(title: "Country")
    var country: WidgetCountry?

    /// Nil for all countries.
    var code: String? {
        guard let id = country?.id, id != WidgetCountry.all.id else { return nil }
        return id
    }
}

struct WidgetCountry: AppEntity {
    /// The two-letter region code; empty for all countries.
    let id: String

    static let all = WidgetCountry(id: "")
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Country"
    static let defaultQuery = WidgetCountryQuery()

    var name: String { id.isEmpty ? "All countries" : Country.name(id) }

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(id.isEmpty ? name : "\(Country.flag(id)) \(name)")")
    }
}

struct WidgetCountryQuery: EnumerableEntityQuery {
    func allEntities() async throws -> [WidgetCountry] {
        [.all] + Country.all.map { WidgetCountry(id: $0) }
    }

    func entities(for identifiers: [String]) async throws -> [WidgetCountry] {
        identifiers.map { WidgetCountry(id: $0) }
    }

    func defaultResult() async -> WidgetCountry? { .all }
}
