import Foundation

/// The API documentation publishes no response schemas, so responses are read
/// field by field and tolerate alternative names and wrapper objects.
struct JSON {
    let raw: Any?

    init(_ raw: Any?) { self.raw = raw is NSNull ? nil : raw }
    init(data: Data) throws {
        self.init(try JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed]))
    }

    subscript(_ key: String) -> JSON { JSON((raw as? [String: Any])?[key]) }

    var object: [String: Any]? { raw as? [String: Any] }
    var array: [JSON] { (raw as? [Any])?.map { JSON($0) } ?? [] }

    var string: String? {
        if let s = raw as? String { return s.isEmpty ? nil : s }
        if let n = raw as? NSNumber { return n.stringValue }
        return nil
    }

    var int: Int? {
        if let n = raw as? NSNumber { return n.intValue }
        return (raw as? String).flatMap { Int($0) }
    }

    func first(_ keys: String...) -> String? {
        keys.lazy.compactMap { self[$0].string }.first
    }

    /// A bare array, or the array held under one of `keys` in a wrapper object.
    func list(_ keys: String...) -> [JSON] {
        if raw is [Any] { return array }
        for key in keys + ["data", "results"] where self[key].raw is [Any] {
            return self[key].array
        }
        return []
    }
}

enum PlainText {
    /// Nil for the placeholders some claims carry instead of a text.
    static func meaningful(_ text: String) -> String? {
        let bare = text.lowercased().trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: ".-_[] ")))
        return ["", "n/a", "na", "none", "null", "no description", "no description available"].contains(bare) ? nil : text
    }

    /// Some descriptions carry HTML line breaks, tags and entities.
    static func from(_ text: String) -> String {
        // Most text has no markup; the replacements below are slow over thousands of claims.
        guard text.contains("<") || text.contains("&") else {
            return text.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        var result = text
            .replacingOccurrences(of: "<br\\s*/?>[ \\t]*", with: "\n", options: [.regularExpression, .caseInsensitive])
            .replacingOccurrences(of: "</?(p|b|i|u|em|strong|a|ul|ol|li|span|div)(\\s[^>]*)?/?>", with: "",
                                  options: [.regularExpression, .caseInsensitive])
        for (entity, character) in [("&quot;", "\""), ("&#39;", "'"), ("&lt;", "<"), ("&gt;", ">"),
                                    ("&nbsp;", " "), ("&amp;", "&")] {
            result = result.replacingOccurrences(of: entity, with: character)
        }
        return result.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

enum APIDate {
    // Creating a formatter is costly, so two are made once and shared.
    private static let dateTime = formatter("yyyy-MM-dd HH:mm:ss")
    private static let dateOnly = formatter("yyyy-MM-dd")

    private static func formatter(_ format: String) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.dateFormat = format
        return formatter
    }

    static func parse(_ text: String?) -> Date? {
        guard let text, text.count >= 10 else { return nil }
        // Fractions of a second and offsets are dropped: the API reports UTC.
        let clean = String(text.prefix(19)).replacingOccurrences(of: "T", with: " ")
        return clean.count >= 19 ? dateTime.date(from: clean) : dateOnly.date(from: String(clean.prefix(10)))
    }
}

struct Victim: Identifiable, Hashable {
    let id: String
    let name: String
    let group: String
    let country: String?
    let sector: String?
    let website: String?
    let summary: String?
    let attacked: Date?
    let discovered: Date?
    let screenshot: URL?
    let press: URL?
    let permalink: URL?
    let infostealer: [Fact]

    init?(_ json: JSON) {
        guard let name = json.first("victim", "post_title") else { return nil }
        self.name = name
        group = json.first("group", "group_name") ?? "unknown"
        id = json.first("id") ?? Data("\(name)@\(group)".utf8).base64EncodedString()
        country = json.first("country")
        let activity = json.first("activity", "sector")
        sector = activity == "Not Found" ? nil : activity
        website = json.first("website", "domain")
        summary = json.first("description").map(PlainText.from).flatMap(PlainText.meaningful)
        attacked = APIDate.parse(json.first("attackdate", "published"))
        discovered = APIDate.parse(json.first("discovered"))
        screenshot = json.first("screenshot").flatMap { URL(string: $0) }
        press = (json["press"].string ?? json["press"].first("link", "url", "source"))
            .flatMap { URL(string: $0) }
        permalink = json.first("permalink", "url").flatMap { URL(string: $0) }
        // Only the headline counts, and only those that found something.
        infostealer = [("employees", "Compromised employees"), ("users", "Compromised users"),
                       ("thirdparties", "Exposed third parties")].compactMap { key, label in
            guard let count = json["infostealer"][key].int, count > 0 else { return nil }
            return Fact(label: label, value: count.formatted())
        }
    }

    static func list(_ json: JSON) -> [Victim] {
        var seen = Set<String>()
        return json.list("victims").compactMap(Victim.init).filter { seen.insert($0.id).inserted }
    }
}

struct Fact: Identifiable, Hashable {
    let label: String
    let value: String
    var id: String { label }
}

struct GroupSummary: Identifiable, Hashable {
    let name: String
    let altName: String?
    let victims: Int?
    var id: String { name }

    static func list(_ json: JSON) -> [GroupSummary] {
        json.list("groups").compactMap { item in
            guard let name = item.first("group", "name") else { return nil }
            return GroupSummary(name: name, altName: item.first("altname"), victims: item["victims"].int)
        }
    }
}

/// Ways a group can be contacted. Only the kind is kept, never the address.
enum ContactChannel: String, CaseIterable, Identifiable {
    case tox, email, session, telegram, simplex

    var id: String { rawValue }
    var label: String { self == .simplex ? "SimpleX" : rawValue.capitalized }
    var symbol: String {
        switch self {
        case .session: "lock.circle.fill"
        case .simplex: "arrow.left.arrow.right.circle.fill"
        case .email: "envelope.fill"
        case .telegram: "paperplane.fill"
        case .tox: "ellipsis.bubble.fill"
        }
    }

    /// Reads the /iocs listing, which names each group's indicator types without their values.
    static func list(_ json: JSON, group: String) -> [ContactChannel] {
        let entry = json.list("groups").first { $0.first("group")?.lowercased() == group.lowercased() }
        let types = Set((entry?["ioc_types"].object?.keys).map { $0.map { $0.lowercased() } } ?? [])
        return allCases.filter { types.contains($0.rawValue) }
    }
}

struct GroupDetail {
    struct Tactic: Identifiable {
        let id: String
        let name: String
        let techniques: [Fact]
    }
    struct Vulnerability: Identifiable {
        let id: String
        let product: String?
        let score: String?
    }

    let summary: String?
    let victims: Int?
    let firstSeen: Date?
    let lastSeen: Date?
    let tactics: [Tactic]
    let vulnerabilities: [Vulnerability]
    let tools: [Fact]

    /// First claim less than 30 days ago, the website's window for a new group.
    var isEmerging: Bool {
        guard let firstSeen else { return false }
        return Date().timeIntervalSince(firstSeen) < 30 * 24 * 60 * 60
    }

    init(_ response: JSON) {
        var json = response["group"].object != nil ? response["group"] : response
        if json.raw is [Any] { json = json.array.first ?? JSON(nil) }
        summary = json.first("description").map(PlainText.from)
        victims = json["victims"].int
        firstSeen = APIDate.parse(json.first("firstseen"))
        lastSeen = APIDate.parse(json.first("lastseen"))
        tactics = json["ttps"].array.enumerated().map { index, tactic in
            Tactic(
                id: tactic.first("tactic_id") ?? "\(index)",
                name: tactic.first("tactic_name") ?? "Tactic",
                techniques: tactic["techniques"].array.compactMap { technique in
                    technique.first("technique_id").map {
                        Fact(label: $0, value: technique.first("technique_name") ?? "")
                    }
                })
        }
        vulnerabilities = json["vulnerabilities"].array.compactMap { item in
            guard let cve = item.first("CVE", "cve", "cve_id", "id") ?? item.string else { return nil }
            let product = [item.first("Vendor", "vendor"), item.first("Product", "product")]
                .compactMap { $0 }.joined(separator: " ")
            return Vulnerability(
                id: cve,
                product: product.isEmpty ? nil : product,
                // One decimal, as CVSS defines it: the raw number can read 9.800000000000001.
                score: item.first("CVSS", "cvss", "cvss_score", "score")
                    .flatMap(Double.init)
                    .map { String(format: "%.1f", $0) })
        }
        // Tools arrive as names, or as {category: [names]} objects.
        let entries = json["tools"].raw is [Any] ? json["tools"].array : [json["tools"]]
        var found: [String: [String]] = [:]
        for entry in entries {
            if let name = entry.string {
                found["Tools", default: []].append(name)
            } else {
                for key in entry.object?.keys.sorted() ?? [] {
                    let names = entry[key].array.compactMap { $0.string }
                    if !names.isEmpty { found[key, default: []] += names }
                }
            }
        }
        tools = found.keys.sorted().map { Fact(label: $0, value: found[$0]!.joined(separator: ", ")) }
    }
}

struct Stats {
    let victims: Int?
    let groups: Int?
    let lastUpdate: Date?

    init(_ json: JSON) {
        let stats = json["stats"].object != nil ? json["stats"] : json
        victims = stats["victims"].int
        groups = stats["groups"].int
        lastUpdate = APIDate.parse(json.first("last_update") ?? stats.first("last_update"))
    }
}

enum Sectors {
    static func list(_ json: JSON) -> [String] {
        let body = json["sectors"].raw != nil ? json["sectors"] : json
        let names = body.raw is [Any]
            ? body.array.compactMap { $0.string ?? $0.first("sector", "name", "activity") }
            : Array(body.object?.keys ?? [:].keys)
        return names.filter { $0 != "Not Found" && $0 != "client" }.sorted()
    }
}

enum Country {
    /// Every country code, ordered by name.
    static let all: [String] = Locale.Region.isoRegions
        .filter { $0.subRegions.isEmpty }
        .map(\.identifier)
        .filter { $0.count == 2 && $0.allSatisfy(\.isLetter) && name($0) != $0 }
        .sorted { name($0) < name($1) }

    static func name(_ code: String) -> String {
        Locale(identifier: "en_US").localizedString(forRegionCode: code) ?? code
    }

    static func flag(_ code: String) -> String {
        let letters = code.uppercased().unicodeScalars
        guard letters.count == 2, letters.allSatisfy({ (65...90).contains($0.value) }) else { return "🏳️" }
        return String(String.UnicodeScalarView(letters.compactMap { UnicodeScalar($0.value + 127397) }))
    }
}

extension Victim {
    /// Opens this claim in the app; the widget's taps use it.
    /// `country` names the listing the claim came from, when it isn't the latest claims.
    func appURL(country: String? = nil) -> URL {
        var parts = URLComponents()
        parts.scheme = "ransomwarelive"
        parts.host = "victim"
        parts.queryItems = [URLQueryItem(name: "id", value: id)]
        if let country { parts.queryItems?.append(URLQueryItem(name: "country", value: country)) }
        return parts.url!
    }

    static func linked(in url: URL) -> (id: String, country: String?)? {
        guard url.scheme == "ransomwarelive", url.host() == "victim",
              let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems,
              let id = items.first(where: { $0.name == "id" })?.value else { return nil }
        return (id, items.first { $0.name == "country" }?.value)
    }
}

extension URL {
    /// A web page that is safe to open or share, never a leak-site address.
    var isSafeWebLink: Bool {
        scheme == "https" && host()?.hasSuffix(".onion") == false
    }
}

extension APIClient {
    /// A country's newest claims and this month's count. Early in a month, when there are too few
    /// to fill the widget, the list reaches back six months.
    func claims(country: String) async throws -> (latest: [Victim], thisMonth: Int) {
        let month = Victim.list(try await get(["victims"], query: ["country": country, "months": "1"]))
        var found = month
        if found.count < 6 {
            found = Victim.list(try await get(["victims"], query: ["country": country, "months": "6"]))
        }
        return (found.sorted { ($0.discovered ?? .distantPast) > ($1.discovered ?? .distantPast) }, month.count)
    }
}
