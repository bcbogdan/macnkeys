import XCTest
@testable import MacNKeysCore

@MainActor
final class ConfigSafetyTests: XCTestCase {
    func testInvalidConfigAtLaunchBlocksEverySaveAndKeepsTheFile() throws {
        let url = try makeScratchDirectory().appendingPathComponent("config.json")
        try write("{ broken", to: url)
        let state = MacNKeysAppState(configStore: ConfigFileStore(configURL: url))

        XCTAssertFalse(state.canEditConfig)
        XCTAssertThrowsError(try state.saveShortcut(.fixture())) { error in
            guard case ConfigError.savingBlocked = error else {
                return XCTFail("\(error)")
            }
        }
        XCTAssertThrowsError(try state.setPaused(true, inApp: "com.a"))
        XCTAssertEqual(try read(url), "{ broken")
    }

    func testSavingWorksAgainAfterAValidReload() throws {
        let url = try makeScratchDirectory().appendingPathComponent("config.json")
        let state = MacNKeysAppState(configStore: ConfigFileStore(configURL: url))
        try write("nope", to: url)
        state.reloadConfig()
        XCTAssertThrowsError(try state.saveShortcut(.fixture()))
        XCTAssertEqual(try read(url), "nope")

        try write(#"{"version":1,"shortcuts":[]}"#, to: url)
        state.reloadConfig()

        XCTAssertTrue(state.canEditConfig)
        XCTAssertNoThrow(try state.saveShortcut(.fixture()))
    }

    func testExternalEditIsReloadedInsteadOfOverwritten() throws {
        let url = try makeScratchDirectory().appendingPathComponent("config.json")
        let store = ConfigFileStore(configURL: url)
        let state = MacNKeysAppState(configStore: store)
        try store.save(MacNKeysConfig(version: 1, shortcuts: [.fixture(id: "external")]))

        XCTAssertThrowsError(try state.saveShortcut(.fixture(id: "mine"))) {
            XCTAssertEqual($0 as? ConfigError, .changedOnDisk)
        }
        XCTAssertEqual(state.shortcutRules.map(\.id), ["external"])

        try state.saveShortcut(.fixture(id: "mine"))
        XCTAssertEqual(try store.load().shortcuts.map(\.id), ["external", "mine"])
    }

    func testFileDeletedWhileRunningIsNotRecreatedEmpty() throws {
        let url = try makeScratchDirectory().appendingPathComponent("config.json")
        let store = ConfigFileStore(configURL: url)
        try store.save(MacNKeysConfig(version: 1, shortcuts: [.fixture()]))
        let state = MacNKeysAppState(configStore: store)
        try FileManager.default.removeItem(at: url)

        state.reloadConfig()

        XCTAssertFalse(FileManager.default.fileExists(atPath: url.path))
        XCTAssertEqual(state.shortcutRules.count, 1)
        XCTAssertFalse(state.canEditConfig)
    }

    func testStoreCreationFailureIsShownAndBlocksSaving() {
        let failure = CocoaError(.fileWriteNoPermission)
        let state = MacNKeysAppState(configStore: nil, configStoreError: failure)

        XCTAssertEqual(state.configErrorMessage, failure.localizedDescription)
        XCTAssertThrowsError(try state.saveShortcut(.fixture()))
    }

    func testSaveKeepsSymlinkedFileASymlink() throws {
        let directory = try makeScratchDirectory()
        let target = directory.appendingPathComponent("dotfiles.json")
        let link = directory.appendingPathComponent("config.json")
        try write(#"{"version":1,"shortcuts":[]}"#, to: target)
        try FileManager.default.createSymbolicLink(atPath: link.path, withDestinationPath: "dotfiles.json")
        let state = MacNKeysAppState(configStore: ConfigFileStore(configURL: link))

        try state.saveShortcut(.fixture(id: "saved"))

        XCTAssertEqual(try FileManager.default.destinationOfSymbolicLink(atPath: link.path), "dotfiles.json")
        XCTAssertTrue(try read(target).contains("\"saved\""))
    }

    func testDanglingSymlinkIsReportedAndLeftAlone() throws {
        let link = try makeScratchDirectory().appendingPathComponent("config.json")
        try FileManager.default.createSymbolicLink(atPath: link.path, withDestinationPath: "missing.json")

        XCTAssertThrowsError(try ConfigFileStore(configURL: link).load()) {
            XCTAssertEqual($0 as? ConfigError, .brokenSymlink(link.path))
        }
        XCTAssertEqual(try FileManager.default.destinationOfSymbolicLink(atPath: link.path), "missing.json")
    }

    func testResolvedPathFollowsChainsAndDetectsLoops() throws {
        let directory = try makeScratchDirectory()
        let real = directory.appendingPathComponent("real", isDirectory: true)
        try FileManager.default.createDirectory(at: real, withIntermediateDirectories: true)
        try write("{}", to: real.appendingPathComponent("target.json"))
        let manager = FileManager.default
        try manager.createSymbolicLink(atPath: directory.path + "/alias", withDestinationPath: "real")
        try manager.createSymbolicLink(atPath: real.path + "/config.json", withDestinationPath: "../real/target.json")
        try manager.createSymbolicLink(atPath: directory.path + "/loop", withDestinationPath: "loop")

        let resolved = try ResolvedConfigPath(directory.appendingPathComponent("alias/config.json"))

        XCTAssertEqual(resolved.target.path, real.path + "/target.json")
        XCTAssertEqual(resolved.decidingDirectories, [directory.path, real.path])
        XCTAssertThrowsError(try ResolvedConfigPath(directory.appendingPathComponent("loop")))
    }

    private func write(_ text: String, to url: URL) throws {
        try Data(text.utf8).write(to: url)
    }

    private func read(_ url: URL) throws -> String {
        try String(contentsOf: url, encoding: .utf8)
    }

    func testSavingKeepsFieldsMacNKeysDoesNotKnow() throws {
        let url = try makeScratchDirectory().appendingPathComponent("config.json")
        try write("""
        {"version":1,"$schema":"x","remap":[{"id":"typo"}],"shortcuts":[
          {"id":"a","note":"mine","enabled":true,"keys":"option+a","scope":{"type":"global"},
           "action":{"type":"openApp","bundleId":"com.a","hideIfFrontmost":true,"later":1}},
          {"id":"b","note":"gone","enabled":true,"keys":"option+b","scope":{"type":"global"},
           "action":{"type":"openApp","bundleId":"com.b"}}
        ]}
        """, to: url)
        let state = MacNKeysAppState(configStore: ConfigFileStore(configURL: url))
        var edited = try XCTUnwrap(state.shortcutRules.first)
        edited.action = .openApp(bundleId: "com.a", hideIfFrontmost: false)

        try state.deleteShortcuts(ids: ["b"])
        try state.saveShortcut(edited, replacingID: "a")

        let root = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        XCTAssertEqual(root["$schema"] as? String, "x")
        XCTAssertEqual((root["remap"] as? [[String: String]])?.first, ["id": "typo"])
        let shortcuts = try XCTUnwrap(root["shortcuts"] as? [[String: Any]])
        XCTAssertEqual(shortcuts.map { $0["note"] as? String }, ["mine"])
        let action = try XCTUnwrap(shortcuts[0]["action"] as? [String: Any])
        XCTAssertEqual(action["later"] as? Int, 1)
        XCTAssertNil(action["hideIfFrontmost"])
        XCTAssertEqual(try ConfigFileStore(configURL: url).load().shortcuts, [edited])
    }

    func testAKeptFieldNeverChangesWhatWasSaved() throws {
        let url = try makeScratchDirectory().appendingPathComponent("config.json")
        try write("""
        {"version":1,"shortcuts":[{"id":"a","enabled":true,"keys":"option+a","scope":{"type":"global"},
          "action":{"type":"window","name":"center","activates":false}}]}
        """, to: url)
        let state = MacNKeysAppState(configStore: ConfigFileStore(configURL: url))
        let edited = ShortcutRule.fixture(id: "a", action: .openURL("https://a.example", activates: true))

        try state.saveShortcut(edited, replacingID: "a")

        XCTAssertEqual(try ConfigFileStore(configURL: url).load().shortcuts, [edited])
    }

    func testSaveKeepsFilePermissions() throws {
        let url = try makeScratchDirectory().appendingPathComponent("config.json")
        try write(#"{"version":1,"shortcuts":[]}"#, to: url)
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)

        try MacNKeysAppState(configStore: ConfigFileStore(configURL: url)).saveShortcut(.fixture())

        let attributes = try FileManager.default.attributesOfItem(atPath: url.path)
        XCTAssertEqual(attributes[.posixPermissions] as? Int, 0o600)
    }
}
