import XCTest
@testable import MacNKeysCore

@MainActor
final class LegacyMigrationTests: XCTestCase {
    private let files = FileManager.default
    private var home: URL!
    private var oldDirectory: URL { home.appendingPathComponent(".config/mackeys") }
    private var newURL: URL { home.appendingPathComponent(".config/macnkeys/config.json") }

    override func setUpWithError() throws {
        home = try makeScratchDirectory()
    }

    private func write(_ contents: String, to url: URL) throws {
        try files.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(contents.utf8).write(to: url)
    }

    private func resolve() throws -> ConfigFileStore {
        try ConfigFileStore(pathResolver: ConfigPathResolver(homeDirectory: home))
    }

    func testCopiesTheOldConfigAndLeavesItAlone() throws {
        let oldURL = oldDirectory.appendingPathComponent("config.json")
        try write(#"{"version":1,"shortcuts":[],"pausedApps":["a"],"mine":true}"#, to: oldURL)
        let original = try Data(contentsOf: oldURL)

        let store = try resolve()
        XCTAssertEqual(store.configURL.path, newURL.path)
        XCTAssertEqual(try Data(contentsOf: newURL), original)

        try store.save(.defaultConfig)
        XCTAssertEqual(try Data(contentsOf: oldURL), original)
    }

    func testAnExistingNewConfigWins() throws {
        try write("old", to: oldDirectory.appendingPathComponent("config.json"))
        try write("new", to: newURL)

        _ = try resolve()

        XCTAssertEqual(try String(contentsOf: newURL), "new")
    }

    func testABrokenNewSymlinkIsNotReplaced() throws {
        try write("old", to: oldDirectory.appendingPathComponent("config.json"))
        try files.createDirectory(at: newURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try files.createSymbolicLink(atPath: newURL.path, withDestinationPath: "/nowhere")

        _ = try resolve()

        XCTAssertEqual(try files.destinationOfSymbolicLink(atPath: newURL.path), "/nowhere")
    }

    func testStartsEmptyWithoutAnOldConfig() throws {
        XCTAssertEqual(try resolve().load(), .defaultConfig)
        XCTAssertFalse(files.fileExists(atPath: oldDirectory.path))
    }

    func testAnUnreadableOldConfigIsBroughtOverRatherThanReplacedByAnEmptyOne() throws {
        try write("{ broken", to: oldDirectory.appendingPathComponent("config.json"))

        XCTAssertThrowsError(try resolve().load())
        XCTAssertEqual(try String(contentsOf: newURL), "{ broken")
    }

    func testASymlinkedOldFolderKeepsItsTarget() throws {
        let target = home.appendingPathComponent("dotfiles/mackeys/config.json")
        try write("{}", to: target)
        try files.createDirectory(at: home.appendingPathComponent(".config"), withIntermediateDirectories: true)
        try files.createSymbolicLink(atPath: oldDirectory.path, withDestinationPath: "../dotfiles/mackeys")

        try resolve().save(.defaultConfig)

        XCTAssertEqual(try files.destinationOfSymbolicLink(atPath: newURL.path), target.path)
        XCTAssertEqual(try ConfigFileStore(configURL: target).load(), .defaultConfig)
        XCTAssertEqual(try files.destinationOfSymbolicLink(atPath: oldDirectory.path), "../dotfiles/mackeys")
    }

    func testASymlinkedOldFileKeepsItsTarget() throws {
        let target = home.appendingPathComponent("dotfiles/config.json")
        try write("{}", to: target)
        try files.createDirectory(at: oldDirectory, withIntermediateDirectories: true)
        try files.createSymbolicLink(
            atPath: oldDirectory.appendingPathComponent("config.json").path,
            withDestinationPath: "../../dotfiles/config.json"
        )

        _ = try resolve()

        XCTAssertEqual(try files.destinationOfSymbolicLink(atPath: newURL.path), target.path)
    }

    func testABrokenOldSymlinkIsReportedInsteadOfStartingEmpty() throws {
        try files.createDirectory(at: oldDirectory, withIntermediateDirectories: true)
        try files.createSymbolicLink(
            atPath: oldDirectory.appendingPathComponent("config.json").path, withDestinationPath: "/nowhere/config.json"
        )

        XCTAssertThrowsError(try resolve().load()) { error in
            guard case ConfigError.brokenSymlink = error else { return XCTFail("\(error)") }
        }
    }

    func testPreferencesComeOverOnce() throws {
        let suite = "macnkeys-tests-\(UUID().uuidString)"
        let legacySuite = "\(suite)-legacy"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        let legacy = try XCTUnwrap(UserDefaults(suiteName: legacySuite))
        defer {
            defaults.removePersistentDomain(forName: suite)
            legacy.removePersistentDomain(forName: legacySuite)
        }
        UserDefaultsPauseStore(defaults: legacy).pause = .indefinite
        UserDefaultsRemapPreferenceStore(defaults: legacy).isRemappingOff = true
        let migration = LegacyPreferencesMigration(defaults: defaults, legacyDomain: legacySuite)

        migration.run()
        XCTAssertEqual(UserDefaultsPauseStore(defaults: defaults).pause, .indefinite)
        XCTAssertTrue(UserDefaultsRemapPreferenceStore(defaults: defaults).isRemappingOff)

        UserDefaultsPauseStore(defaults: defaults).pause = nil
        migration.run()
        XCTAssertNil(UserDefaultsPauseStore(defaults: defaults).pause)
        XCTAssertEqual(UserDefaultsPauseStore(defaults: legacy).pause, .indefinite)
    }

    func testASnapshotLeftByACrashOfTheOldAppIsRestoredOnce() throws {
        let legacyURL = home.appendingPathComponent("Mackeys/remap-snapshot.json")
        let url = home.appendingPathComponent("MacNKeys/remap-snapshot.json")
        let backend = FakeKeyMappingBackend()
        backend.devices = [RemapFixtures.logitech]
        let registryID = RemapFixtures.logitech.registryID
        let mapping = RemapFixtures.mapping("capsLock", "escape")
        let crashed = KeyMappingSession(
            backend: backend, store: FileKeyMappingSnapshotStore(url: legacyURL), bootSessionID: "boot"
        )
        _ = try crashed.apply([mapping], to: registryID, canRemapCharacters: true)
        XCTAssertEqual(try backend.mapping(for: registryID), [mapping])

        let store = FileKeyMappingSnapshotStore(url: url, legacyURL: legacyURL)
        try KeyMappingSession(backend: backend, store: store, bootSessionID: "boot").recover(canRemapCharacters: true)

        XCTAssertEqual(try backend.mapping(for: registryID), [])
        XCTAssertNil(try store.load())
        XCTAssertFalse(files.fileExists(atPath: legacyURL.path))
    }
}
