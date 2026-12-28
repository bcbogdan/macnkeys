import Foundation

public enum ShortcutIDGenerator {
    /// Slugs `name` and appends "-2", "-3", ... until the result is not in `existingIDs`.
    public static func uniqueID(basedOn name: String, existingIDs: some Collection<String>) -> String {
        let slug = name
            .lowercased()
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
            .joined(separator: "-")
        let base = slug.isEmpty ? "shortcut" : slug
        let taken = Set(existingIDs)

        guard taken.contains(base) else {
            return base
        }

        var suffix = 2
        while taken.contains("\(base)-\(suffix)") {
            suffix += 1
        }

        return "\(base)-\(suffix)"
    }
}
