import AppIntents
import SwiftUI

/// The countries Siri and Shortcuts can be asked about. The list has to be fixed in the code.
enum CountryChoice: String, AppEnum {
    case ar = "AR", au = "AU", at = "AT", be = "BE", br = "BR", bg = "BG", ca = "CA", cl = "CL", cn = "CN", co = "CO", hr = "HR", cz = "CZ", dk = "DK", eg = "EG", fi = "FI", fr = "FR", de = "DE", gr = "GR", hk = "HK", hu = "HU", `in` = "IN", id = "ID", ie = "IE", il = "IL", it = "IT", jp = "JP", ke = "KE", lu = "LU", my = "MY", mx = "MX", ma = "MA", nl = "NL", nz = "NZ", ng = "NG", no = "NO", pk = "PK", pe = "PE", ph = "PH", pl = "PL", pt = "PT", ro = "RO", sa = "SA", sg = "SG", za = "ZA", kr = "KR", es = "ES", se = "SE", ch = "CH", tw = "TW", th = "TH", tr = "TR", ae = "AE", gb = "GB", us = "US", vn = "VN"

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Country"
    static let caseDisplayRepresentations: [CountryChoice: DisplayRepresentation] = [
        .ar: "Argentina",
        .au: "Australia",
        .at: "Austria",
        .be: "Belgium",
        .br: "Brazil",
        .bg: "Bulgaria",
        .ca: "Canada",
        .cl: "Chile",
        .cn: "China",
        .co: "Colombia",
        .hr: "Croatia",
        .cz: "Czechia",
        .dk: "Denmark",
        .eg: "Egypt",
        .fi: "Finland",
        .fr: "France",
        .de: "Germany",
        .gr: "Greece",
        .hk: "Hong Kong",
        .hu: "Hungary",
        .`in`: "India",
        .id: "Indonesia",
        .ie: "Ireland",
        .il: "Israel",
        .it: "Italy",
        .jp: "Japan",
        .ke: "Kenya",
        .lu: "Luxembourg",
        .my: "Malaysia",
        .mx: "Mexico",
        .ma: "Morocco",
        .nl: "Netherlands",
        .nz: "New Zealand",
        .ng: "Nigeria",
        .no: "Norway",
        .pk: "Pakistan",
        .pe: "Peru",
        .ph: "Philippines",
        .pl: "Poland",
        .pt: "Portugal",
        .ro: "Romania",
        .sa: "Saudi Arabia",
        .sg: "Singapore",
        .za: "South Africa",
        .kr: "South Korea",
        .es: "Spain",
        .se: "Sweden",
        .ch: "Switzerland",
        .tw: "Taiwan",
        .th: "Thailand",
        .tr: "Turkey",
        .ae: "United Arab Emirates",
        .gb: "United Kingdom",
        .us: "United States",
        .vn: "Vietnam",
    ]
}

struct LatestVictimsIntent: AppIntent {
    static let title: LocalizedStringResource = "Latest victims"
    static let description = IntentDescription("The newest claims published by ransomware groups, for one country or all. Claims are not verified.")

    @Parameter(title: "Country")
    var country: CountryChoice?

    static var parameterSummary: some ParameterSummary {
        Summary("Latest victims in \(\.$country)")
    }

    func perform() async throws -> some IntentResult & ReturnsValue<[String]> & ProvidesDialog & ShowsSnippetView {
        let client = APIClient(token: BuiltInToken.value)
        var found: [Victim]
        if let code = country?.rawValue {
            // This month is a small download; look further back only if it has nothing.
            found = Victim.list(try await client.get(["victims"], query: ["country": code, "months": "1"]))
            if found.isEmpty {
                found = Victim.list(try await client.get(["victims"], query: ["country": code, "months": "6"]))
            }
        } else {
            found = Victim.list(try await client.get(["victims", "recent"]))
        }
        let latest = Array(found.sorted { ($0.discovered ?? .distantPast) > ($1.discovered ?? .distantPast) }.prefix(5))
        let place = country.map { " in " + Country.name($0.rawValue) } ?? ""
        let spoken = latest.prefix(3).map { "\($0.name), claimed by \($0.group)" }.joined(separator: "; ")
        let dialog: IntentDialog = latest.isEmpty
            ? "I found no recent claim\(place)."
            : "The latest claims\(place): \(spoken)."
        return .result(value: latest.map(\.name), dialog: dialog, view: LatestVictimsSnippet(victims: latest))
    }
}

struct LatestVictimsSnippet: View {
    let victims: [Victim]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(victims) { victim in
                VStack(alignment: .leading, spacing: 1) {
                    Text(victim.name).font(.subheadline.weight(.semibold)).lineLimit(1)
                    Text([victim.group, victim.country.map { "\(Country.flag($0)) \($0)" },
                          victim.discovered?.formatted(.relative(presentation: .named))]
                        .compactMap { $0 }.joined(separator: " · "))
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
    }
}

struct RansomwareShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: LatestVictimsIntent(),
            phrases: [
                "Latest victims in \(\.$country) on \(.applicationName)",
                "Latest \(.applicationName) victims in \(\.$country)",
                "Latest victims on \(.applicationName)",
                "Latest \(.applicationName) victims",
            ],
            shortTitle: "Latest victims",
            systemImageName: "target")
    }
}
