import Foundation

/// An editorial "Notice" of a victim's page on ransomware.live. The API doesn't give them,
/// so they are read from the page.
struct Notice: Identifiable, Hashable {
    let id: Int
    let lines: [String]

    static func load(from page: URL) async -> [Notice] {
        guard page.scheme == "https", page.host() == "www.ransomware.live",
              let (data, response) = try? await URLSession.shared.data(from: page),
              (response as? HTTPURLResponse)?.statusCode == 200 else { return [] }
        return list(in: String(decoding: data, as: UTF8.self))
    }

    static func list(in html: String) -> [Notice] {
        html.components(separatedBy: "<div class=\"v2-notice ").dropFirst().enumerated().compactMap { index, part in
            guard let end = part.firstIndex(of: ">") else { return nil }
            let lines = text(of: box(String(part[part.index(after: end)...])))
            // The page's other boxes (takedown, emerging group, duplicate) are left out.
            return lines.first?.hasPrefix("Notice ·") == true ? Notice(id: index, lines: lines) : nil
        }
    }

    /// Everything up to the `</div>` that closes the box.
    private static func box(_ html: String) -> String {
        var depth = 1
        var position = html.startIndex
        while let tag = html.range(of: "</?div\\b", options: .regularExpression, range: position..<html.endIndex) {
            depth += html[tag].hasPrefix("</") ? -1 : 1
            if depth == 0 { return String(html[..<tag.lowerBound]) }
            position = tag.upperBound
        }
        return ""
    }

    private static func text(of html: String) -> [String] {
        let plain = html
            // Links lead around the website; only the wording matters here.
            .replacingOccurrences(of: "(?s)<a\\b.*?</a>", with: "", options: .regularExpression)
            .replacingOccurrences(of: "</div>", with: "\n")
            .replacingOccurrences(of: "</span>", with: " ")
            .replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
            .replacingOccurrences(of: "&#34;", with: "\"")
        return PlainText.from(plain)
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }
}
