import AppIntents
import SwiftUI
import WidgetKit

struct ClaimsEntry: TimelineEntry {
    let date: Date
    let monthCount: Int?
    let claims: [Victim]
    /// Nil for all countries.
    var country: String? = nil
    /// Keyed by claim id. A widget can't load images while drawing, so they arrive with the entry.
    var logos: [String: UIImage] = [:]
}

struct ClaimsProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> ClaimsEntry {
        let sample = (try? SampleData.response(["victims", "recent"], query: [:])).map(Victim.list) ?? []
        return ClaimsEntry(date: Date(), monthCount: 1234, claims: sample)
    }

    func snapshot(for configuration: WidgetSettings, in context: Context) async -> ClaimsEntry {
        context.isPreview ? placeholder(in: context) : await load(configuration.code)
    }

    func timeline(for configuration: WidgetSettings, in context: Context) async -> Timeline<ClaimsEntry> {
        let entry = await load(configuration.code)
        // iOS decides the exact moment; the client reuses responses for 30 minutes anyway.
        return Timeline(entries: [entry], policy: .after(Date().addingTimeInterval(APIClient.cacheLifetime)))
    }

    private func load(_ country: String?) async -> ClaimsEntry {
        let client = APIClient(token: BuiltInToken.value)
        let claims: [Victim]
        let monthCount: Int?
        if let country {
            let found = try? await client.claims(country: country)
            claims = found?.latest ?? []
            monthCount = found?.thisMonth
        } else {
            let recent = try? await client.get(["victims", "recent"])
            let summary = try? await client.get(["stats", "summary"], query: ["months": "1"])
            claims = recent.map(Victim.list)?
                .sorted { ($0.discovered ?? .distantPast) > ($1.discovered ?? .distantPast) } ?? []
            monthCount = summary?["months"].array.last?["count"].int
        }
        return ClaimsEntry(
            date: Date(),
            monthCount: monthCount,
            claims: claims,
            country: country,
            logos: await logos(for: Array(claims.prefix(6))))
    }

    private func logos(for claims: [Victim]) async -> [String: UIImage] {
        await withTaskGroup(of: (String, UIImage?).self) { tasks in
            for claim in claims {
                tasks.addTask { (claim.id, await LogoStore.logo(for: claim.website).map(Self.thumbnail)) }
            }
            var logos: [String: UIImage] = [:]
            for await (id, logo) in tasks { logos[id] = logo }
            return logos
        }
    }

    /// Widgets have a tight memory budget, so full-size logos are scaled down first.
    private static func thumbnail(_ image: UIImage) -> UIImage {
        let scale = min(1, 96 / max(image.size.width, image.size.height, 1))
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
    }
}

struct ClaimsWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: ClaimsEntry

    private var shown: Int { family == .systemLarge ? 6 : 3 }

    /// Follows "this month" when the widget is set to a country.
    private var place: String { entry.country.map { " \(Country.flag($0))" } ?? "" }

    var body: some View {
        Group {
            if entry.monthCount == nil && entry.claims.isEmpty {
                Text("No data yet. Open Ransomware.live.")
                    .font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
            } else if family == .systemSmall {
                VStack(alignment: .leading, spacing: 2) {
                    brand
                    Spacer(minLength: 0)
                    count.font(.system(size: 30, weight: .bold))
                    Text("claims this month\(place)").font(.caption).foregroundStyle(.secondary)
                    if let latest = entry.claims.first {
                        HStack(spacing: 5) {
                            logo(latest, size: 20)
                            Text(latest.name).font(.caption2.weight(.semibold)).lineLimit(1)
                        }
                        .padding(.top, 4)
                        tag(latest.group)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                // The small size has a single tap target.
                .widgetURL(entry.claims.first?.appURL(country: entry.country))
            } else {
                VStack(alignment: .leading, spacing: family == .systemLarge ? 10 : 6) {
                    HStack(alignment: .firstTextBaseline) {
                        brand
                        Spacer()
                        count.font(.headline)
                        Text("this month\(place)").font(.caption).foregroundStyle(.secondary)
                    }
                    ForEach(entry.claims.prefix(shown)) { claim in
                        Link(destination: claim.appURL(country: entry.country)) {
                            Group {
                                if family == .systemLarge {
                                    largeRow(claim)
                                } else {
                                    mediumRow(claim)
                                }
                            }
                            .foregroundStyle(Color.primary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    Spacer(minLength: 0)
                }
            }
        }
        .containerBackground(.background, for: .widget)
    }

    private func largeRow(_ claim: Victim) -> some View {
        HStack(spacing: 8) {
            logo(claim, size: 34)
            VStack(alignment: .leading, spacing: 2) {
                Text(claim.name).font(.subheadline.weight(.semibold)).lineLimit(1)
                HStack(spacing: 5) {
                    tag(claim.group)
                    if let code = claim.country { Text("\(Country.flag(code)) \(code)") }
                    if let seen = claim.discovered {
                        Text(seen, format: .relative(presentation: .named))
                    }
                }
                .font(.caption2).foregroundStyle(.secondary).lineLimit(1)
            }
        }
    }

    /// The medium size only has room for one line per claim.
    private func mediumRow(_ claim: Victim) -> some View {
        HStack(spacing: 7) {
            logo(claim, size: 26)
            Text(claim.name).font(.caption.weight(.semibold)).lineLimit(1)
            Spacer(minLength: 4)
            tag(claim.group).layoutPriority(1)
        }
    }

    @ViewBuilder
    private func logo(_ claim: Victim, size: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: size * 0.27)
        if let image = entry.logos[claim.id] {
            fullColor(Image(uiImage: image).resizable())
                .scaledToFit()
                .padding(2)
                .frame(width: size, height: size)
                .background(.white, in: shape)
                .overlay(shape.strokeBorder(.quaternary))
        } else {
            Image(systemName: "building.2.fill")
                .font(.system(size: size * 0.45))
                .foregroundStyle(Color("AccentColor"))
                .frame(width: size, height: size)
                .background(Color("AccentColor").opacity(0.12), in: shape)
        }
    }

    /// Keeps logos readable when the Home Screen is tinted.
    private func fullColor(_ image: Image) -> some View {
        if #available(iOS 18.0, *) {
            return AnyView(image.widgetAccentedRenderingMode(.fullColor))
        }
        return AnyView(image)
    }

    /// The same green capsule as the group tag in the app.
    private func tag(_ group: String) -> some View {
        Text(group)
            .font(.system(.caption2, design: .monospaced, weight: .semibold))
            .lineLimit(1)
            .foregroundStyle(Color("AccentColor"))
            .padding(.horizontal, 7)
            .padding(.vertical, 1)
            .background(Capsule().fill(Color("AccentColor").opacity(0.1)))
            .overlay(Capsule().strokeBorder(Color("AccentColor").opacity(0.4)))
    }

    private var brand: some View {
        Text("Ransomware.live")
            .font(.caption.weight(.bold))
            .foregroundStyle(Color("AccentColor"))
    }

    private var count: some View {
        Text(entry.monthCount?.formatted() ?? "–").monospacedDigit().minimumScaleFactor(0.6)
    }
}

@main
struct RansomwareWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "latest-claims", intent: WidgetSettings.self, provider: ClaimsProvider()) { entry in
            ClaimsWidgetView(entry: entry)
        }
        .configurationDisplayName("Latest claims")
        .description("This month's count and the newest claims. Claims are not verified.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}
