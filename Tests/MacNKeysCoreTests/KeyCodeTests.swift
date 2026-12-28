import Carbon.HIToolbox
import XCTest
@testable import MacNKeysCore

final class KeyCodeTests: XCTestCase {
    func testEveryKeyRoundTripsThroughCodeAndConfigName() throws {
        XCTAssertEqual(KeyCodeTable.keysByCode.count, KeyCodeTable.codesByKey.count)
        for (key, code) in KeyCodeTable.codesByKey {
            XCTAssertEqual(Key(keyCode: code), key)
            XCTAssertEqual(try KeyChord("cmd+\(key.rawValue)").key, key)
        }
    }

    func testEveryNamedPunctuationKeypadAndFunctionKeyHasACode() {
        XCTAssertTrue(PunctuationKey.allCases.allSatisfy { Key.punctuation($0).keyCode != nil })
        XCTAssertTrue(KeypadKey.allCases.allSatisfy { Key.keypad($0).keyCode != nil })
        XCTAssertTrue(Key.functionKeyNumbers.allSatisfy { Key.function($0).keyCode != nil })
    }

    func testShiftedDigitIsRecordedAsThePhysicalKey() {
        let chord = KeyChord(keyCode: UInt16(kVK_ANSI_1), modifierFlags: [.command, .shift])

        XCTAssertEqual(chord?.rawValue, "cmd+shift+1")
    }

    func testUnsupportedKeyCodeIsNil() {
        XCTAssertNil(Key(keyCode: UInt16(kVK_CapsLock)))
        XCTAssertNil(Key.character("é").keyCode)
    }

    @MainActor
    func testLayoutLabelsAreNeverEmpty() {
        for key in KeyCodeTable.codesByKey.keys {
            XCTAssertFalse(KeyboardLayoutLabels.label(for: key).isEmpty, key.rawValue)
        }
        XCTAssertEqual(KeyboardLayoutLabels.parts(for: try! KeyChord("shift+cmd+f5")), ["⇧", "⌘", "F5"])
    }
}

final class KeyChordPolicyTests: XCTestCase {
    func testRequiresCommandOptionOrControl() throws {
        for allowed in ["cmd+a", "option+a", "ctrl+shift+a", "f5", "shift+f13"] {
            XCTAssertNoThrow(try KeyChordPolicy.validateForEditing(KeyChord(allowed)), allowed)
        }
        for rejected in ["a", "shift+a", "return", "keypad1"] {
            XCTAssertThrowsError(try KeyChordPolicy.validateForEditing(KeyChord(rejected)), rejected)
        }
    }

    func testUnsafeChordsInAFileOnlyWarn() throws {
        let config = MacNKeysConfig(version: 1, shortcuts: [.fixture(id: "bare", keys: "a"), .fixture(id: "fine")])

        XCTAssertNoThrow(try ConfigValidator().validate(config))
        XCTAssertEqual(ConfigValidator().warnings(for: config).map(\.shortcutID), ["bare"])
    }
}

final class ShortcutIDGeneratorTests: XCTestCase {
    func testAddsSuffixUntilUnique() {
        XCTAssertEqual(ShortcutIDGenerator.uniqueID(basedOn: "Open Safari", existingIDs: []), "open-safari")
        XCTAssertEqual(
            ShortcutIDGenerator.uniqueID(basedOn: "Open Safari", existingIDs: ["open-safari", "open-safari-2"]),
            "open-safari-3"
        )
        XCTAssertEqual(ShortcutIDGenerator.uniqueID(basedOn: "!!", existingIDs: []), "shortcut")
    }
}
