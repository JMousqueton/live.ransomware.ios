import Foundation

/// The API key every user of a build calls the service with. It lives in `App/Secrets.plist`,
/// which git ignores. A build made without that file shows sample data instead.
enum BuiltInToken {
    static let value: String? = {
        guard let url = Bundle.main.url(forResource: "Secrets", withExtension: "plist"),
              let token = NSDictionary(contentsOf: url)?["APIToken"] as? String,
              !token.isEmpty else { return nil }
        return token
    }()
}
