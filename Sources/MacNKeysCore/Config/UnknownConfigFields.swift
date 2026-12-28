import Foundation

/// Keeps fields that MacNKeys would otherwise drop when it rewrites the config, such as a misspelled
/// name or one written by a newer version. List items are matched by their `id`.
enum UnknownConfigFields {
    /// - Parameter known: `original` after decoding and encoding it, so what is missing here is unknown.
    /// - Returns: `nil` if there is nothing to keep.
    static func carried(from original: Data, known: Data, into updated: Data) -> Data? {
        guard
            let original = try? JSONSerialization.jsonObject(with: original) as? NSDictionary,
            let known = try? JSONSerialization.jsonObject(with: known) as? NSDictionary,
            let updated = try? JSONSerialization.jsonObject(with: updated) as? NSDictionary
        else {
            return nil
        }

        let merged = merge(original, known: known, into: updated) as? NSDictionary
        guard let merged, merged != updated else {
            return nil
        }

        return try? JSONSerialization.data(
            withJSONObject: merged,
            options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        )
    }

    private static func merge(_ original: Any, known: Any, into updated: Any) -> Any {
        if let original = original as? [String: Any],
           let known = known as? [String: Any],
           let updated = updated as? [String: Any] {
            return original.reduce(into: updated) { result, field in
                if let knownValue = known[field.key] {
                    result[field.key] = updated[field.key].map { merge(field.value, known: knownValue, into: $0) }
                } else if updated[field.key] == nil {
                    result[field.key] = field.value
                }
            }
        }

        if let original = original as? [[String: Any]],
           let known = known as? [[String: Any]],
           let updated = updated as? [[String: Any]] {
            return updated.map { item -> Any in
                guard let id = item["id"] as? String,
                      let originalItem = original.first(where: { $0["id"] as? String == id }),
                      let knownItem = known.first(where: { $0["id"] as? String == id }) else {
                    return item
                }

                return merge(originalItem, known: knownItem, into: item)
            }
        }

        return updated
    }
}
