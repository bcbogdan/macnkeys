import Foundation

/// Carries over the pause and the remap off switch, once, so that neither comes back on by itself after the rename.
public struct LegacyPreferencesMigration {
    private static let doneKey = "didMigrateLegacyPreferences"
    private static let keys = [UserDefaultsPauseStore.key, UserDefaultsRemapPreferenceStore.key]

    private let defaults: UserDefaults
    private let legacyDomain: String

    public init(defaults: UserDefaults = .standard, legacyDomain: String = LegacyApp.bundleID) {
        self.defaults = defaults
        self.legacyDomain = legacyDomain
    }

    public func run() {
        guard !defaults.bool(forKey: Self.doneKey) else {
            return
        }

        let legacy = defaults.persistentDomain(forName: legacyDomain) ?? [:]
        for key in Self.keys where defaults.object(forKey: key) == nil {
            defaults.set(legacy[key], forKey: key)
        }
        defaults.set(true, forKey: Self.doneKey)
    }
}
