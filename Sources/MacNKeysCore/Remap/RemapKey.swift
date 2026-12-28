import Foundation

public struct HIDUsage: Hashable, Comparable, Sendable {
    public var page: UInt32
    public var usage: UInt32

    public init(page: UInt32, usage: UInt32) {
        self.page = page
        self.usage = usage
    }

    /// `UserKeyMapping` packs the usage page into the high 32 bits (TN2450).
    public init(mappingValue: UInt64) {
        page = UInt32(truncatingIfNeeded: mappingValue >> 32)
        usage = UInt32(truncatingIfNeeded: mappingValue)
    }

    public var mappingValue: UInt64 {
        UInt64(page) << 32 | UInt64(usage)
    }

    public static func < (lhs: HIDUsage, rhs: HIDUsage) -> Bool {
        lhs.mappingValue < rhs.mappingValue
    }
}

/// A key name from the config. Unknown names survive decoding so that one typo is reported by
/// `RemapValidator` instead of making the whole config unreadable.
///
/// As a source, a key is a physical HID position. As a destination, it is what the key types:
/// on external ISO keyboards macOS swaps the two usages behind `graveAccent` and `nonUSBackslash`, and
/// `RemapResolver` undoes that.
public struct RemapKey: RawRepresentable, Hashable, Sendable {
    public var rawValue: String

    public init(rawValue: String) {
        self.rawValue = rawValue
    }

    public var definition: RemapKeyDefinition? {
        RemapKeyTable.definition(named: rawValue)
    }

    public var usage: HIDUsage? {
        definition?.usage
    }

    public var displayName: String {
        definition?.displayName ?? rawValue
    }

    public static let capsLock = RemapKey(rawValue: "capsLock")
    public static let escape = RemapKey(rawValue: "escape")
    public static let graveAccent = RemapKey(rawValue: "graveAccent")
    public static let nonUSBackslash = RemapKey(rawValue: "nonUSBackslash")
    public static let leftControl = RemapKey(rawValue: "leftControl")
    public static let rightCommand = RemapKey(rawValue: "rightCommand")
    public static let fn = RemapKey(rawValue: "fn")
    public static let f7 = RemapKey(rawValue: "f7")
    public static let previousTrack = RemapKey(rawValue: "previousTrack")
}

extension RemapKey: Codable {
    public init(from decoder: Decoder) throws {
        rawValue = try decoder.singleValueContainer().decode(String.self)
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }
}

public enum RemapKeyCategory: String, CaseIterable, Sendable {
    case letter
    case digit
    case punctuation
    case editing
    case modifier
    case function
    case navigation
    case keypad
    case media
}

public struct RemapKeyDefinition: Equatable, Sendable {
    public var key: RemapKey
    public var displayName: String
    public var category: RemapKeyCategory
    public var usage: HIDUsage
}

public enum RemapKeyTable {
    public static let all: [RemapKeyDefinition] = letters + digits + punctuation + editing + modifiers
        + functionKeys + navigation + keypad + media

    public static func definition(named name: String) -> RemapKeyDefinition? {
        byName[name]
    }

    private static let byName = Dictionary(uniqueKeysWithValues: all.map { ($0.key.rawValue, $0) })

    private static let keyboardPage: UInt32 = 0x07
    private static let consumerPage: UInt32 = 0x0C
    private static let genericDesktopPage: UInt32 = 0x01
    private static let appleTopCasePage: UInt32 = 0xFF
    private static let appleKeyboardPage: UInt32 = 0xFF01

    private static let letters = "abcdefghijklmnopqrstuvwxyz".enumerated().map { index, letter in
        key(String(letter), String(letter).uppercased(), .letter, 0x04 + UInt32(index))
    }

    private static let digits = "1234567890".enumerated().map { index, digit in
        key(String(digit), String(digit), .digit, 0x1E + UInt32(index))
    }

    private static let punctuation = [
        key("hyphen", "- _", .punctuation, 0x2D),
        key("equalSign", "= +", .punctuation, 0x2E),
        key("openBracket", "[ {", .punctuation, 0x2F),
        key("closeBracket", "] }", .punctuation, 0x30),
        key("backslash", "\\ |", .punctuation, 0x31),
        key("nonUSPound", "Non-US #", .punctuation, 0x32),
        key("semicolon", "; :", .punctuation, 0x33),
        key("quote", "' \"", .punctuation, 0x34),
        key("graveAccent", "` ~", .punctuation, 0x35),
        key("comma", ", <", .punctuation, 0x36),
        key("period", ". >", .punctuation, 0x37),
        key("slash", "/ ?", .punctuation, 0x38),
        key("nonUSBackslash", "ISO key (§ ±)", .punctuation, 0x64)
    ]

    private static let editing = [
        key("returnKey", "Return", .editing, 0x28),
        key("escape", "Escape", .editing, 0x29),
        key("delete", "Delete", .editing, 0x2A),
        key("tab", "Tab", .editing, 0x2B),
        key("space", "Space", .editing, 0x2C)
    ]

    private static let modifiers = [
        key("capsLock", "Caps Lock", .modifier, 0x39),
        key("leftControl", "Left Control", .modifier, 0xE0),
        key("leftShift", "Left Shift", .modifier, 0xE1),
        key("leftOption", "Left Option", .modifier, 0xE2),
        key("leftCommand", "Left Command", .modifier, 0xE3),
        key("rightControl", "Right Control", .modifier, 0xE4),
        key("rightShift", "Right Shift", .modifier, 0xE5),
        key("rightOption", "Right Option", .modifier, 0xE6),
        key("rightCommand", "Right Command", .modifier, 0xE7),
        key("fn", "Fn / Globe", .modifier, 0x03, page: appleTopCasePage)
    ]

    private static let functionKeys = (1...20).map { (number: UInt32) -> RemapKeyDefinition in
        let base: UInt32 = number <= 12 ? 0x39 : 0x5B
        return key("f\(number)", "F\(number)", .function, base + number)
    }

    private static let navigation = [
        key("printScreen", "Print Screen", .navigation, 0x46),
        key("scrollLock", "Scroll Lock", .navigation, 0x47),
        key("pause", "Pause", .navigation, 0x48),
        key("insert", "Insert", .navigation, 0x49),
        key("home", "Home", .navigation, 0x4A),
        key("pageUp", "Page Up", .navigation, 0x4B),
        key("forwardDelete", "Forward Delete", .navigation, 0x4C),
        key("end", "End", .navigation, 0x4D),
        key("pageDown", "Page Down", .navigation, 0x4E),
        key("rightArrow", "Right Arrow", .navigation, 0x4F),
        key("leftArrow", "Left Arrow", .navigation, 0x50),
        key("downArrow", "Down Arrow", .navigation, 0x51),
        key("upArrow", "Up Arrow", .navigation, 0x52)
    ]

    private static let keypad = [
        key("keypadNumLock", "Keypad Clear", .keypad, 0x53),
        key("keypadSlash", "Keypad /", .keypad, 0x54),
        key("keypadAsterisk", "Keypad *", .keypad, 0x55),
        key("keypadHyphen", "Keypad -", .keypad, 0x56),
        key("keypadPlus", "Keypad +", .keypad, 0x57),
        key("keypadEnter", "Keypad Enter", .keypad, 0x58),
        key("keypadPeriod", "Keypad .", .keypad, 0x63),
        key("keypadEqualSign", "Keypad =", .keypad, 0x67)
    ] + keypadDigits

    private static let keypadDigits = "1234567890".enumerated().map { index, digit in
        key("keypad\(digit)", "Keypad \(digit)", .keypad, 0x59 + UInt32(index))
    }

    private static let media = [
        key("previousTrack", "Previous Track", .media, 0xB6, page: consumerPage),
        key("nextTrack", "Next Track", .media, 0xB5, page: consumerPage),
        key("rewind", "Rewind", .media, 0xB4, page: consumerPage),
        key("fastForward", "Fast Forward", .media, 0xB3, page: consumerPage),
        key("playPause", "Play / Pause", .media, 0xCD, page: consumerPage),
        key("stop", "Stop", .media, 0xB7, page: consumerPage),
        key("eject", "Eject", .media, 0xB8, page: consumerPage),
        key("mute", "Mute", .media, 0xE2, page: consumerPage),
        key("volumeUp", "Volume Up", .media, 0xE9, page: consumerPage),
        key("volumeDown", "Volume Down", .media, 0xEA, page: consumerPage),
        key("brightnessUp", "Brightness Up", .media, 0x6F, page: consumerPage),
        key("brightnessDown", "Brightness Down", .media, 0x70, page: consumerPage),
        key("dictation", "Dictation", .media, 0xCF, page: consumerPage),
        key("missionControl", "Mission Control", .media, 0x10, page: appleKeyboardPage),
        key("spotlight", "Spotlight", .media, 0x01, page: appleKeyboardPage),
        key("launchpad", "Launchpad", .media, 0x04, page: appleKeyboardPage),
        key("keyboardBrightnessUp", "Keyboard Brightness Up", .media, 0x08, page: appleTopCasePage),
        key("keyboardBrightnessDown", "Keyboard Brightness Down", .media, 0x09, page: appleTopCasePage),
        key("doNotDisturb", "Do Not Disturb", .media, 0x9B, page: genericDesktopPage)
    ]

    private static func key(
        _ name: String,
        _ displayName: String,
        _ category: RemapKeyCategory,
        _ usage: UInt32,
        page: UInt32 = keyboardPage
    ) -> RemapKeyDefinition {
        RemapKeyDefinition(
            key: RemapKey(rawValue: name),
            displayName: displayName,
            category: category,
            usage: HIDUsage(page: page, usage: usage)
        )
    }
}
