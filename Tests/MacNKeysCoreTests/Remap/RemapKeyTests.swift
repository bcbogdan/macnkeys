import IOKit.hid
import XCTest
@testable import MacNKeysCore

final class RemapKeyTests: XCTestCase {
    func testUsagesMatchTheSDKHeaders() {
        let keyboard: [(String, Int)] = [
            ("a", kHIDUsage_KeyboardA), ("m", kHIDUsage_KeyboardM), ("z", kHIDUsage_KeyboardZ),
            ("1", kHIDUsage_Keyboard1), ("9", kHIDUsage_Keyboard9), ("0", kHIDUsage_Keyboard0),
            ("returnKey", kHIDUsage_KeyboardReturnOrEnter), ("escape", kHIDUsage_KeyboardEscape),
            ("delete", kHIDUsage_KeyboardDeleteOrBackspace), ("tab", kHIDUsage_KeyboardTab),
            ("space", kHIDUsage_KeyboardSpacebar), ("hyphen", kHIDUsage_KeyboardHyphen),
            ("equalSign", kHIDUsage_KeyboardEqualSign), ("openBracket", kHIDUsage_KeyboardOpenBracket),
            ("closeBracket", kHIDUsage_KeyboardCloseBracket), ("backslash", kHIDUsage_KeyboardBackslash),
            ("nonUSPound", kHIDUsage_KeyboardNonUSPound), ("semicolon", kHIDUsage_KeyboardSemicolon),
            ("quote", kHIDUsage_KeyboardQuote), ("graveAccent", kHIDUsage_KeyboardGraveAccentAndTilde),
            ("comma", kHIDUsage_KeyboardComma), ("period", kHIDUsage_KeyboardPeriod),
            ("slash", kHIDUsage_KeyboardSlash), ("capsLock", kHIDUsage_KeyboardCapsLock),
            ("nonUSBackslash", kHIDUsage_KeyboardNonUSBackslash),
            ("f1", kHIDUsage_KeyboardF1), ("f7", kHIDUsage_KeyboardF7), ("f12", kHIDUsage_KeyboardF12),
            ("f13", kHIDUsage_KeyboardF13), ("f20", kHIDUsage_KeyboardF20),
            ("printScreen", kHIDUsage_KeyboardPrintScreen), ("scrollLock", kHIDUsage_KeyboardScrollLock),
            ("pause", kHIDUsage_KeyboardPause), ("insert", kHIDUsage_KeyboardInsert),
            ("home", kHIDUsage_KeyboardHome), ("pageUp", kHIDUsage_KeyboardPageUp),
            ("forwardDelete", kHIDUsage_KeyboardDeleteForward), ("end", kHIDUsage_KeyboardEnd),
            ("pageDown", kHIDUsage_KeyboardPageDown), ("rightArrow", kHIDUsage_KeyboardRightArrow),
            ("leftArrow", kHIDUsage_KeyboardLeftArrow), ("downArrow", kHIDUsage_KeyboardDownArrow),
            ("upArrow", kHIDUsage_KeyboardUpArrow), ("keypadNumLock", kHIDUsage_KeypadNumLock),
            ("keypadSlash", kHIDUsage_KeypadSlash), ("keypadAsterisk", kHIDUsage_KeypadAsterisk),
            ("keypadHyphen", kHIDUsage_KeypadHyphen), ("keypadPlus", kHIDUsage_KeypadPlus),
            ("keypadEnter", kHIDUsage_KeypadEnter), ("keypad1", kHIDUsage_Keypad1),
            ("keypad0", kHIDUsage_Keypad0), ("keypadPeriod", kHIDUsage_KeypadPeriod),
            ("keypadEqualSign", kHIDUsage_KeypadEqualSign),
            ("leftControl", kHIDUsage_KeyboardLeftControl), ("leftShift", kHIDUsage_KeyboardLeftShift),
            ("leftOption", kHIDUsage_KeyboardLeftAlt), ("leftCommand", kHIDUsage_KeyboardLeftGUI),
            ("rightControl", kHIDUsage_KeyboardRightControl), ("rightShift", kHIDUsage_KeyboardRightShift),
            ("rightOption", kHIDUsage_KeyboardRightAlt), ("rightCommand", kHIDUsage_KeyboardRightGUI)
        ]
        let consumer: [(String, Int)] = [
            ("previousTrack", kHIDUsage_Csmr_ScanPreviousTrack), ("nextTrack", kHIDUsage_Csmr_ScanNextTrack),
            ("rewind", kHIDUsage_Csmr_Rewind), ("fastForward", kHIDUsage_Csmr_FastForward),
            ("playPause", kHIDUsage_Csmr_PlayOrPause), ("stop", kHIDUsage_Csmr_Stop),
            ("eject", kHIDUsage_Csmr_Eject), ("mute", kHIDUsage_Csmr_Mute),
            ("volumeUp", kHIDUsage_Csmr_VolumeIncrement), ("volumeDown", kHIDUsage_Csmr_VolumeDecrement),
            ("brightnessUp", kHIDUsage_Csmr_DisplayBrightnessIncrement),
            ("brightnessDown", kHIDUsage_Csmr_DisplayBrightnessDecrement),
            ("dictation", kHIDUsage_Csmr_VoiceCommand)
        ]

        for (page, keys) in [(kHIDPage_KeyboardOrKeypad, keyboard), (kHIDPage_Consumer, consumer)] {
            for (name, usage) in keys {
                XCTAssertEqual(
                    RemapKey(rawValue: name).usage,
                    HIDUsage(page: UInt32(page), usage: UInt32(usage)),
                    name
                )
            }
        }
    }

    func testMappingValueCombinesPageAndUsage() {
        XCTAssertEqual(RemapKey.capsLock.usage?.mappingValue, 0x7_0000_0039)
        XCTAssertEqual(RemapKey.fn.usage?.mappingValue, 0xFF_0000_0003)
        XCTAssertEqual(HIDUsage(mappingValue: 0xFF01_0000_0010), HIDUsage(page: 0xFF01, usage: 0x10))
    }

    func testEveryKeyHasItsOwnUsage() {
        XCTAssertEqual(Set(RemapKeyTable.all.map(\.usage)).count, RemapKeyTable.all.count)
    }
}
