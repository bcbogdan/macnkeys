import Foundation

public struct ShortcutResolver: Sendable {
    private let config: MacNKeysConfig

    public init(config: MacNKeysConfig) {
        self.config = config
    }

    public func activeRules(for activeBundleID: String?) -> [ShortcutRule] {
        guard !isPaused(in: activeBundleID) else {
            return []
        }

        return config.shortcuts.filter { rule in
            rule.enabled && rule.scope.matches(activeBundleID: activeBundleID)
        }
    }

    public func isPaused(in bundleID: String?) -> Bool {
        bundleID.map(config.pausedApps.contains) ?? false
    }

    public func activeKeyChords(for activeBundleID: String?) -> Set<KeyChord> {
        Set(activeRules(for: activeBundleID).map(\.keys))
    }

    public func rule(toExecuteFor keyChord: KeyChord, activeBundleID: String?) -> ShortcutRule? {
        activeRules(for: activeBundleID)
            .filter { $0.keys == keyChord }
            .min { lhs, rhs in
                if lhs.scope.priority != rhs.scope.priority {
                    return lhs.scope.priority < rhs.scope.priority
                }

                return configOrderIndex(for: lhs.id) < configOrderIndex(for: rhs.id)
            }
    }

    private func configOrderIndex(for shortcutID: String) -> Int {
        config.shortcuts.firstIndex { $0.id == shortcutID } ?? Int.max
    }
}

private extension ShortcutScope {
    var priority: Int {
        switch self {
        case .app:
            return 0
        case .global:
            return 1
        }
    }

    func matches(activeBundleID: String?) -> Bool {
        switch self {
        case .global(let exceptApps):
            guard let activeBundleID else {
                return true
            }

            return !exceptApps.contains(activeBundleID)
        case .app(let apps):
            guard let activeBundleID else {
                return false
            }

            return apps.contains(activeBundleID)
        }
    }
}
