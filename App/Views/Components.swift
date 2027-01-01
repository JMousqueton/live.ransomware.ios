import SwiftUI

/// Loads a value, showing progress, errors with a retry, and pull to refresh.
struct Loader<Value, Content: View>: View {
    let load: () async throws -> Value
    @ViewBuilder let content: (Value) -> Content

    @State private var value: Value?
    @State private var error: String?
    @State private var loadedAt = Date.distantPast
    @State private var freshness: Freshness?

    var body: some View {
        Group {
            if let value {
                content(value)
                    .refreshable { await APIClient.$forceRefresh.withValue(true) { await reload() } }
                    .safeAreaInset(edge: .bottom) { AgeBar(freshness: freshness, error: error) }
            } else if let error {
                ContentUnavailableView {
                    Label("Couldn't load", systemImage: "exclamationmark.triangle")
                } description: {
                    Text(error)
                } actions: {
                    Button("Try Again") { Task { await reload() } }
                }
            } else {
                ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        // Runs each time the screen appears; the cache makes recent data free.
        .task { if Date().timeIntervalSince(loadedAt) >= APIClient.cacheLifetime { await reload() } }
        .onReceive(NotificationCenter.default.publisher(for: APIClient.cacheCleared)) { _ in
            loadedAt = .distantPast
            Task { await reload() }
        }
    }

    private func reload() async {
        do {
            let report = Freshness()
            let fresh = try await APIClient.$freshness.withValue(report) { try await load() }
            value = fresh
            error = nil
            freshness = report
            loadedAt = report.oldest ?? Date()
        } catch is CancellationError {
        } catch let failure as URLError where failure.code == .cancelled {
        } catch {
            self.error = error.localizedDescription
        }
    }
}

/// "Updated 12 minutes ago", and a warning when the data is a saved copy.
struct AgeBar: View {
    let freshness: Freshness?
    var error: String?

    var body: some View {
        if error != nil || freshness?.oldest != nil {
            TimelineView(.periodic(from: .now, by: 30)) { context in
                VStack(spacing: 2) {
                    if let error { Text(error) }
                    if let date = freshness?.oldest {
                        if freshness?.offline == true {
                            Label("Offline: saved data from \(age(date, at: context.date))", systemImage: "wifi.slash")
                                .foregroundStyle(.orange)
                        } else {
                            Text("Updated \(age(date, at: context.date))")
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .font(.caption)
                .padding(.vertical, 6)
                .frame(maxWidth: .infinity)
                .background(.thinMaterial)
            }
        }
    }

    private func age(_ date: Date, at now: Date) -> String { Self.age(date, at: now) }

    static func age(_ date: Date, at now: Date) -> String {
        if now.timeIntervalSince(date) < 60 { return "just now" }
        let formatter = RelativeDateTimeFormatter()
        formatter.locale = Locale(identifier: "en_US")
        return formatter.localizedString(for: date, relativeTo: now)
    }
}

struct SampleBanner: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        if model.client.isSample {
            Label("Sample data", systemImage: "info.circle")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }
}

struct AboutButton: ViewModifier {
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .toolbar {
                Button { shown = true } label: { Label("About", systemImage: "info.circle") }
            }
            .sheet(isPresented: $shown) { AboutView() }
    }
}

/// The site's name in the middle of a tab's top bar.
struct BrandTitle: ViewModifier {
    func body(content: Content) -> some View {
        // Keeps the page heading close under the bar.
        content.contentMargins(.top, 8, for: .scrollContent).toolbar {
            ToolbarItem(placement: .principal) {
                Text("Ransomware.live")
                    .font(.custom("PermanentMarker-Regular", size: 22))
                    .foregroundStyle(.tint)
                    .accessibilityAddTraits(.isHeader)
            }
        }
    }
}

/// A tab's large heading with its icon, placed as the first section of the list.
struct PageHeading: View {
    let title: String
    /// An SF Symbol, or nil for the people-under-a-roof mark.
    let symbol: String?

    var body: some View {
        Section {
            HStack(spacing: 10) {
                Group {
                    if let symbol { Image(systemName: symbol) } else { PeopleUnderRoof() }
                }
                .font(.title.weight(.semibold))
                .foregroundStyle(.tint)
                .accessibilityHidden(true)
                Text(title).font(.largeTitle.bold())
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)
        }
        .listSectionSpacing(.compact)
    }
}

/// Three people under a roof; SF Symbols has no single symbol for this.
struct PeopleUnderRoof: View {
    var body: some View {
        VStack(spacing: 1) {
            Path { path in
                path.move(to: CGPoint(x: 2, y: 11))
                path.addLine(to: CGPoint(x: 20, y: 2))
                path.addLine(to: CGPoint(x: 38, y: 11))
            }
            .stroke(.tint, style: StrokeStyle(lineWidth: 3.5, lineCap: .round, lineJoin: .round))
            .frame(width: 40, height: 12)
            Image(systemName: "person.3.fill").font(.system(size: 17))
        }
    }
}

/// A search box that sits in the page, under its heading.
struct SearchField: View {
    let prompt: String
    @Binding var text: String
    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary).accessibilityHidden(true)
            TextField(prompt, text: $text)
                .focused($focused)
                .submitLabel(.search)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                }
                .buttonStyle(.borderless)
                .accessibilityLabel("Clear text")
            }
        }
        // The whole row opens the keyboard, not only the text itself.
        .contentShape(Rectangle())
        .onTapGesture { focused = true }
    }
}

/// The green pill the website puts around a group name.
struct GroupTag: View {
    let name: String

    var body: some View {
        Text(name)
            .font(.system(.caption, design: .monospaced, weight: .semibold))
            .lineLimit(1)
            .foregroundStyle(.tint)
            .padding(.horizontal, 9)
            .padding(.vertical, 3)
            .background(Capsule().fill(.tint.opacity(0.1)))
            .overlay(Capsule().strokeBorder(.tint.opacity(0.4)))
    }
}

/// Marks a group whose first claim is recent, so its claims call for caution.
struct EmergingTag: View {
    var body: some View {
        Text("Emerging")
            .font(.caption.weight(.semibold))
            .lineLimit(1)
            .fixedSize()
            .foregroundStyle(.red)
            .padding(.horizontal, 9)
            .padding(.vertical, 3)
            .background(Capsule().fill(.red.opacity(0.1)))
            .overlay(Capsule().strokeBorder(.red.opacity(0.4)))
            .accessibilityLabel("Emerging group")
    }
}

/// A list with its details beside it when the window is wide (iPhone Duo open, iPad).
/// In a narrow window the two collapse into one column that behaves like a stack.
struct ListDetail<Content: View>: View {
    let hint: String
    let symbol: String
    @ViewBuilder let list: () -> Content

    var body: some View {
        NavigationSplitView {
            list()
                // Keeps the cards of a full-width list instead of the sidebar look.
                .listStyle(.insetGrouped)
                .toolbar(removing: .sidebarToggle)
                .navigationSplitViewColumnWidth(min: 320, ideal: 420, max: 520)
        } detail: {
            NavigationStack {
                ContentUnavailableView(hint, systemImage: symbol)
            }
        }
        .navigationSplitViewStyle(.balanced)
    }
}

/// A page shown over the current screen, with a button to close it.
struct SheetPage<Content: View>: View {
    @Environment(\.dismiss) private var dismiss
    @ViewBuilder let content: Content

    var body: some View {
        NavigationStack {
            content.toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Done") { dismiss() } }
            }
        }
    }
}

struct VictimRow: View {
    let victim: Victim
    @State private var showsGroup = false

    var body: some View {
        NavigationLink {
            VictimDetailView(victim: victim).id(victim.id)
        } label: {
            HStack(spacing: 12) {
                CompanyLogo(website: victim.website)
                VStack(alignment: .leading, spacing: 4) {
                    Text(victim.name).font(.headline).lineLimit(2)
                    GroupTag(name: victim.group)
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 8) {
                            if let code = victim.country {
                                Text("\(Country.flag(code)) \(code)")
                                    .accessibilityLabel(Country.name(code))
                            }
                            if let sector = victim.sector {
                                HStack(spacing: 4) {
                                    Image(systemName: SectorIcon.symbol(sector)).foregroundStyle(.tint)
                                    Text(sector).lineLimit(1)
                                }
                            }
                        }
                        if let date = victim.discovered {
                            HStack(spacing: 3) {
                                Image(systemName: "clock")
                                Text(date.formatted(.relative(presentation: .named)))
                            }
                        }
                    }
                    .font(.caption).foregroundStyle(.secondary)
                }
            }
        }
        .contextMenu {
            if let url = victim.permalink, url.isSafeWebLink {
                ShareLink(item: url, subject: Text(victim.name),
                          message: Text("\(victim.name): ransomware claim by \(victim.group)"))
            }
            Button { showsGroup = true } label: { Label("Open group", systemImage: "person.3") }
            if let url = victim.permalink, url.isSafeWebLink {
                Link(destination: url) { Label("Open website", systemImage: "arrow.up.right.square") }
            }
        }
        .sheet(isPresented: $showsGroup) {
            SheetPage { GroupDetailView(name: victim.group) }
        }
    }
}
