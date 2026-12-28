import XCTest
@testable import MacNKeysCore

final class ConfigFileWatcherRealFileTests: XCTestCase {
    private var directory: URL!
    private var config: URL!

    override func setUpWithError() throws {
        directory = try makeScratchDirectory()
        config = directory.appendingPathComponent("config.json")
        try Data("0".utf8).write(to: config)
    }

    func testInPlaceWrite() throws {
        try expectChange { try overwriteInPlace(config, "1") }
    }

    func testRepeatedReplacementsAndInPlaceWritesAfterThem() throws {
        try expectChanges([
            { try self.replace(self.config, "1") },
            { try self.overwriteInPlace(self.config, "2") },
            { try self.replace(self.config, "3") },
            { try self.overwriteInPlace(self.config, "4") }
        ])
    }

    func testChangesBehindAFileSymlink() throws {
        let target = try makeScratchDirectory().appendingPathComponent("target.json")
        try Data("0".utf8).write(to: target)
        try FileManager.default.removeItem(at: config)
        try FileManager.default.createSymbolicLink(at: config, withDestinationURL: target)

        try expectChanges([
            { try self.overwriteInPlace(target, "1") },
            { try self.replace(target, "2") },
            { try self.overwriteInPlace(target, "3") }
        ])
    }

    func testRetargetedDirectorySymlink() throws {
        let first = try makeScratchDirectory()
        let second = try makeScratchDirectory()
        try Data("first".utf8).write(to: first.appendingPathComponent("config.json"))
        try Data("second".utf8).write(to: second.appendingPathComponent("config.json"))
        let link = directory.appendingPathComponent("macnkeys")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: first)
        config = link.appendingPathComponent("config.json")

        try expectChanges([
            {
                try FileManager.default.removeItem(at: link)
                try FileManager.default.createSymbolicLink(at: link, withDestinationURL: second)
            },
            { try self.overwriteInPlace(second.appendingPathComponent("config.json"), "third") }
        ])
    }

    func testDeletionAndRecreation() throws {
        try expectChanges([
            { try FileManager.default.removeItem(at: self.config) },
            { try Data("1".utf8).write(to: self.config) }
        ])
    }

    func testUnrelatedFilesInTheDirectoryAreIgnored() throws {
        let unexpected = expectation(description: "no callback")
        unexpected.isInverted = true
        let watcher = ConfigFileWatcher(configURL: config, debounceInterval: 0.02)
        watcher.start { unexpected.fulfill() }

        try Data("x".utf8).write(to: directory.appendingPathComponent("other"))

        wait(for: [unexpected], timeout: 0.3)
        watcher.stop()
    }

    func testRestartingDoesNotLeakDescriptorsOrLoseEvents() throws {
        let before = openDescriptorCount()
        let changed = expectation(description: "callback")
        var watcher: ConfigFileWatcher? = ConfigFileWatcher(configURL: config, debounceInterval: 0.02)

        for _ in 0..<200 {
            watcher?.start { XCTFail("A replaced callback ran.") }
        }
        watcher?.start { changed.fulfill() }
        try overwriteInPlace(config, "1")
        wait(for: [changed], timeout: 2)

        watcher?.stop()
        watcher = nil
        let closed = expectation(for: NSPredicate { _, _ in self.openDescriptorCount() <= before }, evaluatedWith: nil)
        wait(for: [closed], timeout: 3)
    }

    private func expectChange(_ change: () throws -> Void) throws {
        try withoutActuallyEscaping(change) { try expectChanges([$0]) }
    }

    private func expectChanges(_ changes: [() throws -> Void]) throws {
        var current: XCTestExpectation?
        let watcher = ConfigFileWatcher(configURL: config, debounceInterval: 0.02)
        watcher.start { current?.fulfill() }

        for (index, change) in changes.enumerated() {
            let changed = expectation(description: "change \(index)")
            changed.assertForOverFulfill = false
            current = changed
            try change()
            wait(for: [changed], timeout: 2)
        }

        watcher.stop()
    }

    private func overwriteInPlace(_ url: URL, _ text: String) throws {
        let handle = try FileHandle(forWritingTo: url)
        try handle.truncate(atOffset: 0)
        try handle.write(contentsOf: Data(text.utf8))
        try handle.close()
    }

    private func replace(_ url: URL, _ text: String) throws {
        try Data(text.utf8).write(to: url, options: .atomic)
    }

    private func openDescriptorCount() -> Int {
        (0..<getdtablesize()).filter { fcntl($0, F_GETFD) != -1 }.count
    }
}
