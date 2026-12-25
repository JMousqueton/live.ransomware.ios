import UIKit

enum LogoStore {
    private static let memory = NSCache<NSString, UIImage>()

    static func clear() { memory.removeAllObjects() }

    static func logo(for website: String?) async -> UIImage? {
        guard let website,
              let host = URL(string: website.contains("://") ? website : "https://\(website)")?.host()
        else { return nil }
        if let image = memory.object(forKey: host as NSString) { return image }

        let url = URL(string: "https://www.ransomware.live/logo/")!.appending(path: "\(host).png")
        var request = URLRequest(url: url)
        request.timeoutInterval = 15
        // The website only serves logos to requests that come from its own pages.
        request.setValue("https://www.ransomware.live/", forHTTPHeaderField: "Referer")
        // A redirect leads to the site's own logo, meaning there is none for this company.
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200,
              response.url?.path() == url.path(),
              let image = UIImage(data: data) else { return nil }
        memory.setObject(image, forKey: host as NSString)
        return image
    }
}
