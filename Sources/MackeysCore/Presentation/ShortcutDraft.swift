import Foundation

/// A shortcut being edited. Values for every kind of action are kept, so switching back loses nothing.
public struct ShortcutDraft: Equatable, Sendable {
    public enum Scope: CaseIterable, Sendable {
        case everywhere
        case selectedApps
    }

    public var enabled = true
    public var category: ShortcutCategory = .apps
    public var bundleID: String?
    public var hideIfFrontmost = false
    public var windowAction: WindowAction = .maximize
    public var spotifyAction: SpotifyAction = .playPause
    public var url = ""
    public var opensInBackground = false
    public var systemAction: SystemAction = .screenshotArea
    public var keys: KeyChord?
    public var scope: Scope = .everywhere
    public var exceptApps: [String] = []
    public var onlyApps: [String] = []

    private var originalKeys: KeyChord?

    public init() {}

    public init(rule: ShortcutRule) {
        enabled = rule.enabled
        category = ShortcutCategory(rule.action)
        keys = rule.keys
        originalKeys = rule.keys

        switch rule.action {
        case .openApp(let bundleID, let hideIfFrontmost):
            self.bundleID = bundleID
            self.hideIfFrontmost = hideIfFrontmost
        case .openURL(let url, let activates):
            self.url = url
            opensInBackground = !activates
        case .window(let action):
            windowAction = action
        case .spotify(let action):
            spotifyAction = action
        case .system(let action):
            systemAction = action
        }

        switch rule.scope {
        case .global(let apps):
            exceptApps = apps
        case .app(let apps):
            scope = .selectedApps
            onlyApps = apps
        }
    }

    /// The apps of the current scope choice.
    public var scopeApps: [String] {
        get { scope == .everywhere ? exceptApps : onlyApps }
        set {
            switch scope {
            case .everywhere: exceptApps = newValue
            case .selectedApps: onlyApps = newValue
            }
        }
    }

    /// What still has to be filled in, in the order the editor shows it.
    public var problem: ShortcutDraftProblem? {
        if let problem = actionProblem {
            return problem
        }

        guard let keys else {
            return .noKeys
        }

        if keys != originalKeys, let error = Self.policyError(for: keys) {
            return .unsafeKeys(error)
        }

        return scope == .selectedApps && onlyApps.isEmpty ? .noApps : nil
    }

    /// `nil` while `problem` is set.
    public func rule(id: String) -> ShortcutRule? {
        guard problem == nil, let keys, let action else {
            return nil
        }

        return ShortcutRule(
            id: id,
            enabled: enabled,
            keys: keys,
            scope: scope == .everywhere ? .global(exceptApps: exceptApps) : .app(apps: onlyApps),
            action: action
        )
    }

    public var action: ShortcutAction? {
        guard actionProblem == nil else {
            return nil
        }

        switch category {
        case .apps: return bundleID.map { .openApp(bundleId: $0, hideIfFrontmost: hideIfFrontmost) }
        case .windows: return .window(windowAction)
        case .spotify: return .spotify(spotifyAction)
        case .links:
            return .openURL(url.trimmingCharacters(in: .whitespacesAndNewlines), activates: !opensInBackground)
        case .system: return .system(systemAction)
        }
    }

    private var actionProblem: ShortcutDraftProblem? {
        switch category {
        case .apps: return bundleID == nil ? .noApp : nil
        case .links: return URLActionParser.url(from: url) == nil ? .invalidURL : nil
        case .windows, .spotify, .system: return nil
        }
    }

    private static func policyError(for keys: KeyChord) -> String? {
        do {
            try KeyChordPolicy.validateForEditing(keys)
            return nil
        } catch {
            return error.localizedDescription
        }
    }
}

public enum ShortcutDraftProblem: Equatable, Sendable {
    case noApp
    case invalidURL
    case noKeys
    case unsafeKeys(String)
    case noApps

    public var message: String {
        switch self {
        case .noApp: return "Choose an app to open."
        case .invalidURL: return "Enter a full link, such as https://example.com or raycast://…"
        case .noKeys: return "Record a shortcut."
        case .unsafeKeys(let reason): return reason
        case .noApps: return "Add at least one app, or choose Everywhere."
        }
    }
}
