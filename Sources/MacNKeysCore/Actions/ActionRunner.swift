import Foundation

@MainActor
public protocol AppOpening: AnyObject {
    func openApplication(bundleID: String, hideIfFrontmost: Bool) async throws
}

@MainActor
public protocol URLOpening: AnyObject {
    func open(_ url: URL, activates: Bool) async throws
}

@MainActor
public protocol SpotifyControlling: AnyObject {
    func perform(_ action: SpotifyAction) async throws
}

@MainActor
public protocol SystemActionPerforming: AnyObject {
    func perform(_ action: SystemAction) async throws
}

@MainActor
public struct ActionRunner {
    private let appOpener: AppOpening
    private let urlOpener: URLOpening?
    private let windowManager: WindowManaging?
    private let spotify: SpotifyControlling?
    private let system: SystemActionPerforming?

    public init(
        appOpener: AppOpening,
        urlOpener: URLOpening? = nil,
        windowManager: WindowManaging? = nil,
        spotify: SpotifyControlling? = nil,
        system: SystemActionPerforming? = nil
    ) {
        self.appOpener = appOpener
        self.urlOpener = urlOpener
        self.windowManager = windowManager
        self.spotify = spotify
        self.system = system
    }

    /// Returns once the action has finished, so failures reported late still reach the caller.
    public func run(_ action: ShortcutAction) async throws {
        switch action {
        case .openApp(let bundleID, let hideIfFrontmost):
            try await appOpener.openApplication(bundleID: bundleID, hideIfFrontmost: hideIfFrontmost)
        case .openURL(let string, let activates):
            guard let url = URLActionParser.url(from: string) else {
                throw ActionRunnerError.invalidURL
            }

            try await available(urlOpener, "URL actions").open(url, activates: activates)
        case .window(let action):
            try available(windowManager, "Window actions").perform(action)
        case .spotify(let action):
            try await available(spotify, "Spotify actions").perform(action)
        case .system(let action):
            try await available(system, "System actions").perform(action)
        }
    }

    private func available<Runner>(_ runner: Runner?, _ name: String) throws -> Runner {
        guard let runner else {
            throw ActionRunnerError.unsupportedAction("\(name) are not available.")
        }

        return runner
    }
}

public enum ActionRunnerError: LocalizedError, Equatable, Sendable {
    case appNotFound(String)
    case couldNotHideApp(String)
    case invalidURL
    case noAppForURL(scheme: String)
    case unsupportedAction(String)

    public var errorDescription: String? {
        switch self {
        case .appNotFound(let bundleID):
            return "App with bundle ID \"\(bundleID)\" was not found."
        case .couldNotHideApp(let name):
            return "\(name) could not be hidden."
        case .invalidURL:
            return "The shortcut's URL is not valid."
        case .noAppForURL(let scheme):
            return "No installed app opens \(scheme): links."
        case .unsupportedAction(let message):
            return message
        }
    }
}
