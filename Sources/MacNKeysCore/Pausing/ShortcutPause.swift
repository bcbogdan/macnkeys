import Foundation

public enum ShortcutPause: Codable, Equatable, Sendable {
    case indefinite
    case until(Date)

    func isExpired(at date: Date) -> Bool {
        switch self {
        case .indefinite: return false
        case .until(let end): return end <= date
        }
    }
}

@MainActor
public protocol PauseStoring: AnyObject {
    var pause: ShortcutPause? { get set }
}

@MainActor
public final class InMemoryPauseStore: PauseStoring {
    public var pause: ShortcutPause?

    public init(pause: ShortcutPause? = nil) {
        self.pause = pause
    }
}

@MainActor
public final class UserDefaultsPauseStore: PauseStoring {
    nonisolated static let key = "shortcutPause"
    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public var pause: ShortcutPause? {
        get {
            defaults.data(forKey: Self.key).flatMap { try? JSONDecoder().decode(ShortcutPause.self, from: $0) }
        }
        set {
            defaults.set(newValue.flatMap { try? JSONEncoder().encode($0) }, forKey: Self.key)
        }
    }
}
