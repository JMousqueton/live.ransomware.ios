import Foundation

/// Invented organisations and groups, shown with `-sampleData YES`.
/// No real company or threat actor is named.
enum SampleData {
    static func response(_ path: [String], query: [String: String]) throws -> JSON {
        switch path.first {
        case "victims" where path.last == "recent":
            return JSON(["victims": victims])
        case "victims":
            var list = victims
            if let q = query["q"]?.lowercased() {
                list = list.filter { "\($0["victim"]!) \($0["website"]!)".lowercased().contains(q) }
            }
            for (parameter, field) in [("group", "group"), ("sector", "activity"), ("country", "country")] {
                if let value = query[parameter] {
                    list = list.filter { "\($0[field]!)".caseInsensitiveCompare(value) == .orderedSame }
                }
            }
            if let year = query["year"], let month = query["month"] {
                list = list.filter { "\($0["discovered"]!)".hasPrefix("\(year)-\(month)") }
            }
            return JSON(["victims": list])
        case "victim":
            guard let match = victims.first(where: { $0["id"] as? String == path.last }) else { throw APIError.notFound }
            return JSON(match)
        case "listsectors":
            return JSON(["sectors": sectors])
        case "groups" where path.count == 1:
            return JSON(["groups": groups.map { name in
                ["group": name, "victims": victims.filter { $0["group"] as? String == name }.count] as [String: Any]
            }])
        case "groups":
            let mine = victims.filter { $0["group"] as? String == path.last }
            return JSON([
                "description": "Sample profile. This group is invented to demonstrate the app.",
                "victims": mine.count,
                "firstseen": mine.last?["discovered"] ?? "",
                "lastseen": mine.first?["discovered"] ?? "",
                "ttps": [["tactic_id": "TA0001", "tactic_name": "Initial Access", "techniques": [
                    ["technique_id": "T1566", "technique_name": "Phishing"],
                    ["technique_id": "T1133", "technique_name": "External Remote Services"],
                ]]],
                "vulnerabilities": [["CVE": "CVE-0000-00000", "Vendor": "Example", "Product": "Gateway", "CVSS": 9.8]],
                "tools": [["Exfiltration": ["ExampleSync"], "Discovery": ["ExampleScan"]]],
            ] as [String: Any])
        case "iocs":
            return JSON(["groups": groups.map {
                ["group": $0, "ioc_types": ["email": 1, "telegram": 1, "tox": 1]] as [String: Any]
            }])
        case "stats" where path.last == "summary":
            // All sample claims fall within the last six months.
            func top(_ field: String) -> [[String: Any]] {
                Dictionary(victims.map { ("\($0[field]!)", 1) }, uniquingKeysWith: +)
                    .sorted { ($0.value, $1.key) > ($1.value, $0.key) }
                    .prefix(8)
                    .map { ["name": $0.key, "count": $0.value] }
            }
            let months = Dictionary(victims.map { (String("\($0["discovered"]!)".prefix(7)), 1) }, uniquingKeysWith: +)
            return JSON([
                "stats": ["victims": victims.count, "groups": groups.count],
                "months": months.sorted { $0.key < $1.key }.map { ["month": $0.key, "count": $0.value] },
                "groups": top("group"), "sectors": top("activity"), "countries": top("country"),
            ] as [String: Any])
        case "stats":
            return JSON([
                "stats": ["victims": victims.count, "groups": groups.count],
                "last_update": victims.first?["discovered"] ?? "",
            ] as [String: Any])
        default:
            throw APIError.notFound
        }
    }

    private static let groups = ["amber-sample", "cobalt-sample", "juniper-sample", "slate-sample"]
    private static let sectors = ["Construction", "Education", "Healthcare", "Manufacturing", "Technology"]
    private static let countries = ["US", "FR", "DE", "GB", "IT", "CA"]
    private static let names = ["Northwind", "Bluefield", "Harborview", "Kestrel", "Larkspur", "Meridian", "Oakridge",
                                "Pinecrest", "Quillon", "Riverstone", "Summit", "Tidewater", "Verdant", "Willowmere"]

    /// Spread over the last six months, newest first.
    private static let victims: [[String: Any]] = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return (0..<120).map { i in
            let sector = sectors[(i * 3 + i / 7) % sectors.count]
            let name = "\(names[i % names.count]) \(sector) \(i + 1)"
            let group = groups[(i * i + i / 3) % groups.count]
            let seen = Date().addingTimeInterval(-Double(i) * 1.5 * 86_400 - 3_600)
            return [
                "id": Data("\(name)@\(group)".utf8).base64EncodedString(),
                "victim": name,
                "group": group,
                "activity": sector,
                "country": countries[(i * 5 + i / 4) % countries.count],
                "website": "\(names[i % names.count].lowercased()).example",
                "description": "Sample entry. \(name) is a fictional organisation.",
                "discovered": formatter.string(from: seen),
                "attackdate": formatter.string(from: seen.addingTimeInterval(-86_400)),
                "infostealer": i % 4 == 0 ? ["employees": 3, "users": 12] : [String: Int](),
            ]
        }
    }()
}
