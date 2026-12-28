import Foundation

@MainActor
public protocol RemapPreferenceStoring: AnyObject {
    var isRemappingOff: Bool { get set }
}

@MainActor
public final class InMemoryRemapPreferenceStore: RemapPreferenceStoring {
    public var isRemappingOff: Bool

    public init(isRemappingOff: Bool = false) {
        self.isRemappingOff = isRemappingOff
    }
}

@MainActor
public final class UserDefaultsRemapPreferenceStore: RemapPreferenceStoring {
    nonisolated static let key = "isRemappingOff"
    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public var isRemappingOff: Bool {
        get { defaults.bool(forKey: Self.key) }
        set { defaults.set(newValue, forKey: Self.key) }
    }
}
