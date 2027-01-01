import UIKit

enum LogoStore {
    private static let memory = NSCache<NSString, UIImage>()

    /// How long a saved logo is used, and how long "this company has none" is remembered.
    private static let lifetime: TimeInterval = 7 * 24 * 60 * 60
    private static let missingLifetime: TimeInterval = 24 * 60 * 60
    private static let folder = URL.cachesDirectory.appending(path: "logos")

    /// Deletes the saved logos, and the notes of missing ones, that are past their lifetime.
    static func removeExpired() {
        let keys: Set<URLResourceKey> = [.contentModificationDateKey, .fileSizeKey]
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: Array(keys))) ?? []
        for file in files {
            if let values = try? file.resourceValues(forKeys: keys), let saved = values.contentModificationDate,
               Date().timeIntervalSince(saved) > (values.fileSize == 0 ? missingLifetime : lifetime) {
                try? FileManager.default.removeItem(at: file)
            }
        }
    }

    static func clear() {
        memory.removeAllObjects()
        try? FileManager.default.removeItem(at: folder)
    }

    static func logo(for website: String?) async -> UIImage? {
        guard let website,
              let host = URL(string: website.contains("://") ? website : "https://\(website)")?.host()
        else { return nil }
        if let image = memory.object(forKey: host as NSString) { return image }

        // An empty file records that there is no logo, so it isn't asked for again at once.
        let file = folder.appending(path: "\(host).png")
        if let values = try? file.resourceValues(forKeys: [.contentModificationDateKey, .fileSizeKey]),
           let saved = values.contentModificationDate {
            let missing = values.fileSize == 0
            if Date().timeIntervalSince(saved) < (missing ? missingLifetime : lifetime) {
                if missing { return nil }
                if let data = try? Data(contentsOf: file), let image = UIImage(data: data) {
                    memory.setObject(image, forKey: host as NSString)
                    return image
                }
            }
        }

        let url = URL(string: "https://www.ransomware.live/logo/")!.appending(path: "\(host).png")
        var request = URLRequest(url: url)
        request.timeoutInterval = 15
        // The website only serves logos to requests that come from its own pages.
        request.setValue("https://www.ransomware.live/", forHTTPHeaderField: "Referer")
        // Being offline, or a server error, says nothing about the logo: try again next time.
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              let status = (response as? HTTPURLResponse)?.statusCode,
              status == 200 || status == 404 else { return nil }
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        // A redirect leads to the site's own logo, meaning there is none for this company.
        guard status == 200, response.url?.path() == url.path(), let image = UIImage(data: data) else {
            try? Data().write(to: file)
            return nil
        }
        try? data.write(to: file)
        memory.setObject(image, forKey: host as NSString)
        return image
    }
}
