import XCTest
@testable import MacNKeysCore

final class KeyRemapTests: XCTestCase {
    func testDecodesReadableJSONWithDefaults() throws {
        let json = #"[{"id":"caps","from":"capsLock","to":"escape"},{"id":"combo","enabled":false,"from":"cmd+escape","to":"leftControl","device":{"type":"all"}},{"id":"f7","from":"f7","to":"previousTrack","layer":"media","device":{"type":"device","vendorId":1133,"productId":45929,"name":"MX"}}]"#
        let remaps = try JSONDecoder().decode([KeyRemap].self, from: Data(json.utf8))

        XCTAssertEqual(remaps, [
            KeyRemap(id: "caps", from: RemapTrigger(key: .capsLock), to: .escape),
            KeyRemap(id: "combo", enabled: false, from: RemapTrigger(key: .escape, modifiers: [.cmd]), to: .leftControl),
            KeyRemap(
                id: "f7", from: RemapTrigger(key: .f7), to: .previousTrack,
                device: .device(vendorID: 1133, productID: 45929, name: "MX"), layer: .media
            )
        ])
        XCTAssertEqual(try JSONDecoder().decode([KeyRemap].self, from: JSONEncoder().encode(remaps)), remaps)
    }

    func testUnknownNamesSurviveARoundTrip() throws {
        for name in ["capslok", "hyper+escape", "cmd+", "cmd+cmd+escape"] {
            let trigger = RemapTrigger(rawValue: name)
            XCTAssertEqual(trigger.rawValue, name)
            XCTAssertNil(trigger.key.definition, name)
        }
    }

    func testDeviceNameIsNotPartOfItsIdentity() {
        XCTAssertEqual(
            RemapDeviceSelector.device(vendorID: 1, productID: 2, name: "A"),
            .device(vendorID: 1, productID: 2, name: nil)
        )
        XCTAssertNotEqual(RemapDeviceSelector.builtIn, .all)
    }
}
