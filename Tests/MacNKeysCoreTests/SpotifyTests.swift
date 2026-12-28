import Carbon
import XCTest
@testable import MacNKeysCore

@MainActor
final class SpotifyTests: XCTestCase {
    func testVolumeStepsAreClamped() async throws {
        let remote = FakeSpotifyRemote(volume: 95)
        let runner = SpotifyActionRunner(remote: remote)

        try await runner.perform(.volumeUp)
        XCTAssertEqual(remote.currentVolume, 100)
        try await runner.perform(.volumeDown)
        XCTAssertEqual(remote.currentVolume, 90)
    }

    func testMuteRestoresThePreviousVolume() async throws {
        let remote = FakeSpotifyRemote(volume: 70)
        let runner = SpotifyActionRunner(remote: remote)

        try await runner.perform(.toggleMute)
        XCTAssertEqual(remote.currentVolume, 0)
        try await runner.perform(.toggleMute)
        XCTAssertEqual(remote.currentVolume, 70)
    }

    func testTogglesAndCommands() async throws {
        let remote = FakeSpotifyRemote(volume: 50)
        let runner = SpotifyActionRunner(remote: remote)

        for action in [SpotifyAction.playPause, .next, .previous, .toggleShuffle, .toggleRepeat] {
            try await runner.perform(action)
        }

        XCTAssertEqual(remote.commands, [.playPause, .nextTrack, .previousTrack])
        XCTAssertTrue(remote.shuffling)
        XCTAssertTrue(remote.repeating)
        XCTAssertFalse(remote.wasUsedOnMainThread)
    }

    func testFailuresPropagate() async {
        let remote = FakeSpotifyRemote(volume: 50)
        remote.failure = SpotifyError.notRunning

        await assertThrows({ try await SpotifyActionRunner(remote: remote).perform(.next) }) {
            XCTAssertEqual($0 as? SpotifyError, .notRunning)
        }
    }

    func testAppleEventErrorsAreExplained() {
        XCTAssertEqual(SpotifyError(appleEventStatus: -1743), .permissionDenied)
        XCTAssertEqual(SpotifyError(appleEventStatus: -600), .notRunning)
        XCTAssertEqual(SpotifyError(appleEventStatus: -1712), .noResponse)
        XCTAssertTrue(SpotifyError.permissionDenied.localizedDescription.contains("Automation"))
    }

    func testPropertySpecifierEncodesThePropertyCode() throws {
        let specifier = try XCTUnwrap(SpotifyAppleEvents.specifier(for: .volume))

        XCTAssertEqual(specifier.descriptorType, DescType(typeObjectSpecifier))
        XCTAssertEqual(specifier.forKeyword(AEKeyword(keyAEKeyData))?.typeCodeValue, fourCharCode("pVol"))
    }
}

/// Only touched by the runner's queue while an action is awaited.
private final class FakeSpotifyRemote: SpotifyRemote, @unchecked Sendable {
    var currentVolume: Int
    var shuffling = false
    var repeating = false
    var commands: [SpotifyCommand] = []
    var failure: Error?
    var wasUsedOnMainThread = false

    init(volume: Int) {
        currentVolume = volume
    }

    func send(_ command: SpotifyCommand) throws {
        if let failure { throw failure }
        wasUsedOnMainThread = wasUsedOnMainThread || Thread.isMainThread
        commands.append(command)
    }

    func volume() -> Int { currentVolume }
    func setVolume(_ volume: Int) { currentVolume = volume }
    func isShuffling() -> Bool { shuffling }
    func setShuffling(_ isShuffling: Bool) { shuffling = isShuffling }
    func isRepeating() -> Bool { repeating }
    func setRepeating(_ isRepeating: Bool) { repeating = isRepeating }
}
