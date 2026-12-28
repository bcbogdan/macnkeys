import XCTest
@testable import MacNKeysCore

final class ConfigSchemaTests: XCTestCase {
    func testOldConfigDecodesAndReencodesWithoutNewFields() throws {
        let json = """
        {"shortcuts":[{"action":{"bundleId":"com.linear","type":"openApp"},"enabled":true,"id":"a","keys":"option+l",\
        "scope":{"exceptApps":[],"type":"global"}},{"action":{"name":"screenshot","type":"system"},"enabled":true,\
        "id":"b","keys":"cmd+5","scope":{"apps":["x"],"type":"app"}}],"version":1}
        """

        let config = try JSONDecoder().decode(MacNKeysConfig.self, from: Data(json.utf8))

        XCTAssertEqual(config.pausedApps, [])
        XCTAssertEqual(config.shortcuts.map(\.action), [.openApp(bundleId: "com.linear"), .system(.screenshotTool)])
        XCTAssertEqual(try encoded(config), json)
    }

    func testNewActionsRoundTrip() throws {
        let actions: [ShortcutAction] = [
            .openApp(bundleId: "com.linear", hideIfFrontmost: true),
            .openURL("raycast://extensions/a/b", activates: false),
            .openURL("https://example.com")
        ] + WindowAction.allCases.map(ShortcutAction.window)
            + SpotifyAction.allCases.map(ShortcutAction.spotify)
            + SystemAction.allCases.map(ShortcutAction.system)

        for action in actions {
            XCTAssertEqual(try JSONDecoder().decode(ShortcutAction.self, from: JSONEncoder().encode(action)), action)
        }
        XCTAssertEqual(try encoded(actions[1]), #"{"activates":false,"type":"openURL","url":"raycast://extensions/a/b"}"#)
        XCTAssertEqual(try encoded(actions[2]), #"{"type":"openURL","url":"https://example.com"}"#)
    }

    func testPausedAppsRoundTrip() throws {
        let config = MacNKeysConfig(version: 1, shortcuts: [], pausedApps: ["com.a"])

        XCTAssertEqual(try encoded(config), #"{"pausedApps":["com.a"],"shortcuts":[],"version":1}"#)
        XCTAssertEqual(try JSONDecoder().decode(MacNKeysConfig.self, from: JSONEncoder().encode(config)), config)
    }

    func testInvalidURLFailsValidation() {
        let config = MacNKeysConfig(version: 1, shortcuts: [.fixture(id: "u", action: .openURL("example.com"))])

        XCTAssertThrowsError(try ConfigValidator().validate(config)) {
            XCTAssertEqual($0 as? ConfigError, .invalidURL("u"))
        }
    }

    private func encoded(_ value: some Encodable) throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        return String(decoding: try encoder.encode(value), as: UTF8.self)
    }
}
