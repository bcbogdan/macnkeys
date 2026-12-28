import Foundation

/// Two enabled rules with the same chord that both apply in at least one app.
public struct ShortcutConflict: Equatable, Sendable {
    public enum Kind: Equatable, Sendable {
        /// An app-specific rule taking over from a global one, which is usually intended.
        case appOverride
        /// Two rules of equal priority, where config order decides.
        case duplicate
    }

    public var winner: ShortcutRule
    public var shadowed: ShortcutRule
    public var kind: Kind
    /// True when the shadowed rule never runs because of the winner.
    public var isFullyShadowed: Bool
}

public enum ShortcutConflictDetector {
    public static func conflicts(in rules: [ShortcutRule]) -> [ShortcutConflict] {
        rules.indices.flatMap { first in
            rules.indices.dropFirst(first + 1).compactMap { second in
                conflict(between: rules[first], and: rules[second])
            }
        }
    }

    /// Conflicts `candidate` would have if saved, in place of `replacingID` or at the end.
    public static func conflicts(
        for candidate: ShortcutRule,
        in rules: [ShortcutRule],
        replacingID: String? = nil
    ) -> [ShortcutConflict] {
        let index = rules.firstIndex { $0.id == replacingID } ?? rules.endIndex
        let before = rules.prefix(index).compactMap { conflict(between: $0, and: candidate) }
        let after = rules.dropFirst(index + 1).compactMap { conflict(between: candidate, and: $0) }
        return before + after
    }

    private static func conflict(between earlier: ShortcutRule, and later: ShortcutRule) -> ShortcutConflict? {
        guard earlier.enabled, later.enabled, earlier.keys == later.keys else {
            return nil
        }

        switch (earlier.scope, later.scope) {
        case (.global(let earlierExceptions), .global(let laterExceptions)):
            return ShortcutConflict(
                winner: earlier,
                shadowed: later,
                kind: .duplicate,
                isFullyShadowed: Set(earlierExceptions).isSubset(of: laterExceptions)
            )
        case (.app(let earlierApps), .app(let laterApps)):
            guard !Set(earlierApps).isDisjoint(with: laterApps) else {
                return nil
            }

            return ShortcutConflict(
                winner: earlier,
                shadowed: later,
                kind: .duplicate,
                isFullyShadowed: Set(laterApps).isSubset(of: earlierApps)
            )
        case (.app(let apps), .global(let exceptions)):
            return appOverride(winner: earlier, apps: apps, shadowed: later, exceptions: exceptions)
        case (.global(let exceptions), .app(let apps)):
            return appOverride(winner: later, apps: apps, shadowed: earlier, exceptions: exceptions)
        }
    }

    private static func appOverride(
        winner: ShortcutRule,
        apps: [String],
        shadowed: ShortcutRule,
        exceptions: [String]
    ) -> ShortcutConflict? {
        guard !Set(apps).isSubset(of: exceptions) else {
            return nil
        }

        return ShortcutConflict(winner: winner, shadowed: shadowed, kind: .appOverride, isFullyShadowed: false)
    }
}
