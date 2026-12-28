import Foundation

public enum URLActionParser {
    /// `nil` unless `string` is an absolute URL. Custom schemes such as raycast:// are allowed.
    public static func url(from string: String) -> URL? {
        guard let url = URL(string: string.trimmingCharacters(in: .whitespacesAndNewlines)),
              let scheme = url.scheme?.lowercased() else {
            return nil
        }

        if ["http", "https"].contains(scheme), url.host?.isEmpty ?? true {
            return nil
        }

        return url
    }
}
