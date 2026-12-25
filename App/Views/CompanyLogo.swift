import SwiftUI

/// The company logo the website shows, or a building icon when it has none.
struct CompanyLogo: View {
    let website: String?
    @State private var image: UIImage?

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .padding(3)
                    .frame(width: 40, height: 40)
                    .background(.white, in: RoundedRectangle(cornerRadius: 11))
                    .overlay(RoundedRectangle(cornerRadius: 11).strokeBorder(.quaternary))
                    .accessibilityHidden(true)
            } else {
                IconTile(symbol: "building.2.fill")
            }
        }
        .task(id: website) { image = await LogoStore.logo(for: website) }
    }
}
