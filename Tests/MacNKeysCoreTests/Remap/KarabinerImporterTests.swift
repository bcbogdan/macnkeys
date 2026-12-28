import XCTest
@testable import MacNKeysCore

final class KarabinerImporterTests: XCTestCase {
    private let remap = RemapFixtures.remap(_:_:device:layer:id:)
    private let mapping = RemapFixtures.mapping

    func testImportsTheSelectedProfile() throws {
        let result = try KarabinerImporter().importRemaps(from: RemapFixtures.karabinerJSON)
        let olderMac = RemapDeviceSelector.device(vendorID: 1452, productID: 834, name: nil)
        let logitech = RemapDeviceSelector.device(vendorID: 1133, productID: 45929, name: nil)

        XCTAssertEqual(result.remaps, [
            remap("capsLock", "escape", .all, .standard, "karabiner-capsLock-to-escape"),
            remap("nonUSBackslash", "graveAccent", .all, .standard, "karabiner-nonUSBackslash-to-graveAccent"),
            remap("rightCommand", "leftControl", .all, .standard, "karabiner-rightCommand-to-leftControl"),
            remap("fn", "leftControl", olderMac, .standard, "karabiner-fn-to-leftControl-1452-834"),
            remap("leftControl", "fn", olderMac, .standard, "karabiner-leftControl-to-fn-1452-834"),
            remap("f7", "previousTrack", logitech, .media, "karabiner-f7-to-previousTrack-1133-45929"),
            remap("fn", "leftControl", .builtIn, .standard, "karabiner-fn-to-leftControl-built-in"),
            remap("cmd+escape", "leftControl", .all, .standard, "karabiner-cmd+escape-to-leftControl"),
            remap("graveAccent", "graveAccent", .all, .standard, "karabiner-graveAccent-to-graveAccent")
        ])
        XCTAssertEqual(result.unsupported, [])
        XCTAssertEqual(result.notes.count, 2)
        XCTAssertEqual(RemapValidator().validate(result.remaps), [])
    }

    func testImportedRulesResolvePerKeyboard() throws {
        let remaps = try KarabinerImporter().importRemaps(from: RemapFixtures.karabinerJSON).remaps
        let resolver = RemapResolver()

        func mappings(_ device: KeyboardDevice) -> Set<KeyMapping> {
            Set(resolver.resolve(remaps, for: device, usesStandardFunctionKeys: false).mappings)
        }

        XCTAssertEqual(mappings(RemapFixtures.builtIn()), [
            mapping("capsLock", "escape"), mapping("rightCommand", "leftControl"),
            mapping("nonUSBackslash", "graveAccent"), mapping("fn", "leftControl")
        ])
        XCTAssertEqual(mappings(RemapFixtures.logitech), [
            mapping("capsLock", "escape"), mapping("rightCommand", "leftControl"),
            mapping("nonUSBackslash", "graveAccent"), mapping("f7", "previousTrack")
        ])
        XCTAssertEqual(mappings(RemapFixtures.olderMac), [
            mapping("capsLock", "escape"), mapping("rightCommand", "leftControl"),
            mapping("nonUSBackslash", "graveAccent"), mapping("fn", "leftControl"), mapping("leftControl", "fn")
        ])
    }

    func testReportsWhatItCannotImport() throws {
        let json = #"""
        {"profiles":[{
          "parameters": {"delay_milliseconds_before_open_device": 1000},
          "simple_modifications":[
            {"from":{"key_code":"a"},"to":[{"key_code":"b"},{"key_code":"c"}]},
            {"from":{"pointing_button":"button4"},"to":[{"key_code":"b"}]},
            {"from":{"key_code":"not_a_key"},"to":[{"key_code":"b"}]}
          ],
          "devices":[
            {"identifiers":{"is_pointing_device":true,"vendor_id":1,"product_id":2}},
            {"identifiers":{"is_keyboard":true,"vendor_id":1,"product_id":2},"ignore":true,"manipulate_caps_lock_led":false}
          ],
          "complex_modifications":{"rules":[{"manipulators":[
            {"type":"basic","from":{"key_code":"escape","modifiers":{"mandatory":["command"]}},
             "to":[{"key_code":"left_control"}],"conditions":[]},
            {"type":"basic","from":{"key_code":"escape","modifiers":{"mandatory":["left_command"]}},
             "to":[{"key_code":"left_control"}]},
            {"type":"basic","from":{"key_code":"escape"},"to":[{"shell_command":"true"}]}
          ]}]}
        }]}
        """#
        let result = try KarabinerImporter().importRemaps(from: Data(json.utf8))

        XCTAssertEqual(result.remaps, [])
        XCTAssertEqual(result.unsupported.map(\.location), [
            "simple_modifications[0]", "simple_modifications[1]", "simple_modifications[2]",
            "devices[0]", "devices[1].ignore",
            "complex_modifications.rules[0].manipulators[0]",
            "complex_modifications.rules[0].manipulators[1]",
            "complex_modifications.rules[0].manipulators[2]",
            "profile.parameters"
        ])
    }

    func testEveryTranslatedNameExists() throws {
        let names = [
            "return_or_enter", "delete_or_backspace", "delete_forward", "spacebar", "non_us_pound", "left_alt",
            "right_gui", "left_option", "keypad_1", "keypad_num_lock", "page_up", "equal_sign", "f20", "up_arrow",
            "volume_increment", "launchpad", "0"
        ]
        let modifications = names.map { #"{"from":{"key_code":"\#($0)"},"to":[{"key_code":"tab"}]}"# }
        let json = #"{"profiles":[{"simple_modifications":[\#(modifications.joined(separator: ","))]}]}"#
        let result = try KarabinerImporter().importRemaps(from: Data(json.utf8))

        XCTAssertEqual(result.unsupported, [])
        XCTAssertTrue(result.remaps.allSatisfy { $0.from.key.definition != nil })
    }

    func testRejectsOtherFiles() {
        XCTAssertThrowsError(try KarabinerImporter().importRemaps(from: Data("nope".utf8)))
        XCTAssertThrowsError(try KarabinerImporter().importRemaps(from: Data(#"{"profiles":[]}"#.utf8)))
    }

    func testDetectorNeedsTheDaemonAndTheUserServerThatMakesItGrab() {
        XCTAssertTrue(KarabinerDetector { ["Karabiner-Core-Service", "Karabiner-Console-User-Server"] }.isRunning)
        XCTAssertTrue(KarabinerDetector { ["karabiner_grabber", "karabiner_console_user_server"] }.isRunning)
        XCTAssertFalse(KarabinerDetector { ["Finder", "Karabiner-Core-Service"] }.isRunning)
        XCTAssertFalse(KarabinerDetector { ["Karabiner-VirtualHIDDevice-Daemon", "Karabiner-Menu"] }.isRunning)
    }
}
