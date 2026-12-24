import SwiftUI

/// An SF Symbol on a soft rounded square, used to lead list rows.
struct IconTile: View {
    let symbol: String
    var size: CGFloat = 40

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.45, weight: .semibold))
            .foregroundStyle(.tint)
            .frame(width: size, height: size)
            .background(RoundedRectangle(cornerRadius: size * 0.28).fill(.tint.opacity(0.12)))
            .accessibilityHidden(true)
    }
}

/// A title with its value, led by an icon.
struct IconRow: View {
    let symbol: String
    let title: String
    let value: String

    var body: some View {
        LabeledContent {
            Text(value)
        } label: {
            Label(title, systemImage: symbol)
        }
    }
}

enum SectorIcon {
    /// Matched on a keyword, so renamed or new sectors still get a sensible icon.
    static func symbol(_ sector: String?) -> String {
        let name = sector?.lowercased() ?? ""
        let icons: [(String, String)] = [
            ("health", "cross.case.fill"), ("education", "graduationcap.fill"),
            ("financ", "banknote.fill"), ("government", "building.columns.fill"),
            ("manufactur", "gearshape.2.fill"), ("tech", "desktopcomputer"),
            ("energy", "bolt.fill"), ("agricultur", "leaf.fill"),
            ("construction", "hammer.fill"), ("transport", "truck.box.fill"),
            ("hospitality", "fork.knife"), ("retail", "cart.fill"),
            ("service", "briefcase.fill"),
        ]
        return icons.first { name.contains($0.0) }?.1 ?? "building.2.fill"
    }
}
