/// Explains in the editor what saving a draft would do to other shortcuts with the same keys.
public struct ConflictText: Equatable, Sendable {
    public var message: String
    /// False for an app-specific shortcut taking over from a general one, which is usually intended.
    public var isWarning: Bool

    public init(_ conflict: ShortcutConflict, candidateID: String, text: ShortcutText) {
        isWarning = conflict.kind == .duplicate
        let candidateWins = conflict.winner.id == candidateID
        let other = "“\(text.title(for: (candidateWins ? conflict.shadowed : conflict.winner).action))”"

        switch (conflict.kind, candidateWins) {
        case (.appOverride, true):
            message = "In the chosen apps this runs instead of \(other)."
        case (.appOverride, false):
            message = "\(other) uses the same keys and runs instead in its own apps."
        case (.duplicate, true):
            message = conflict.isFullyShadowed
                ? "\(other) uses the same keys and would stop working."
                : "\(other) uses the same keys and would stop working in some apps."
        case (.duplicate, false):
            message = conflict.isFullyShadowed
                ? "\(other) already uses these keys, so this shortcut would never run."
                : "\(other) already uses these keys and runs instead in some apps."
        }
    }
}
