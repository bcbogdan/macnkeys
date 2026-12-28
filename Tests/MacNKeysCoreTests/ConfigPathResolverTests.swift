import XCTest
@testable import MacNKeysCore

final class ConfigPathResolverTests: XCTestCase {
    func testResolveConfigURLCreatesParentDirectory() throws {
        let homeDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        let resolver = ConfigPathResolver(homeDirectory: homeDirectory)

        let configURL = try resolver.resolveConfigURL()

        XCTAssertEqual(configURL.path, homeDirectory.appendingPathComponent(".config/macnkeys/config.json").path)
        XCTAssertTrue(FileManager.default.fileExists(atPath: configURL.deletingLastPathComponent().path))
    }
}
