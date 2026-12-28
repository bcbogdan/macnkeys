import Foundation

@MainActor
public final class SpotifyActionRunner: SpotifyControlling {
    private let player: SpotifyPlayer
    /// Serial, so repeated presses apply in order. A queue rather than an actor because sending an
    /// Apple event blocks its thread until Spotify, or the permission prompt, is answered.
    private let queue = DispatchQueue(label: "macnkeys.spotify", qos: .userInitiated)

    public convenience init() {
        self.init(remote: SpotifyAppleEvents())
    }

    init(remote: SpotifyRemote) {
        self.player = SpotifyPlayer(remote: remote)
    }

    public func perform(_ action: SpotifyAction) async throws {
        let player = player
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            queue.async {
                continuation.resume(with: Result { try player.perform(action) })
            }
        }
    }
}

/// Turns actions into remote calls. Only used on the runner's queue, which protects `volumeBeforeMute`.
final class SpotifyPlayer: @unchecked Sendable {
    private static let volumeStep = 10
    private static let fallbackVolume = 50
    private let remote: SpotifyRemote
    private var volumeBeforeMute: Int?

    init(remote: SpotifyRemote) {
        self.remote = remote
    }

    func perform(_ action: SpotifyAction) throws {
        switch action {
        case .playPause:
            try remote.send(.playPause)
        case .next:
            try remote.send(.nextTrack)
        case .previous:
            try remote.send(.previousTrack)
        case .volumeUp:
            try changeVolume(by: Self.volumeStep)
        case .volumeDown:
            try changeVolume(by: -Self.volumeStep)
        case .toggleMute:
            try toggleMute()
        case .toggleShuffle:
            try remote.setShuffling(!remote.isShuffling())
        case .toggleRepeat:
            try remote.setRepeating(!remote.isRepeating())
        }
    }

    private func changeVolume(by step: Int) throws {
        try remote.setVolume(min(max(try remote.volume() + step, 0), 100))
    }

    private func toggleMute() throws {
        let volume = try remote.volume()
        if volume > 0 {
            try remote.setVolume(0)
            volumeBeforeMute = volume
        } else {
            try remote.setVolume(volumeBeforeMute ?? Self.fallbackVolume)
            volumeBeforeMute = nil
        }
    }
}

enum SpotifyCommand {
    case playPause
    case nextTrack
    case previousTrack
}

/// Spotify's scripting interface. Calls block, and throw instead of launching Spotify.
protocol SpotifyRemote: Sendable {
    func send(_ command: SpotifyCommand) throws
    func volume() throws -> Int
    func setVolume(_ volume: Int) throws
    func isShuffling() throws -> Bool
    func setShuffling(_ isShuffling: Bool) throws
    func isRepeating() throws -> Bool
    func setRepeating(_ isRepeating: Bool) throws
}

public enum SpotifyError: LocalizedError, Equatable, Sendable {
    case notRunning
    case permissionDenied
    case noResponse
    case failed(Int)

    init(appleEventStatus status: Int) {
        switch status {
        case Int(errAEEventNotPermitted), Int(errAEEventWouldRequireUserConsent):
            self = .permissionDenied
        case Int(procNotFound), Int(connectionInvalid):
            self = .notRunning
        case Int(errAETimeout):
            self = .noResponse
        default:
            self = .failed(status)
        }
    }

    public var errorDescription: String? {
        switch self {
        case .notRunning:
            return "Spotify is not running."
        case .permissionDenied:
            return "Mac n Keys is not allowed to control Spotify. Turn on Spotify under Mac n Keys in System Settings > Privacy & Security > Automation."
        case .noResponse:
            return "Spotify did not respond."
        case .failed(let status):
            return "Spotify reported an error (\(status))."
        }
    }
}
