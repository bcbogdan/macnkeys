import XCTest
@testable import MacNKeysCore

final class RemapValidatorTests: XCTestCase {
    private let validator = RemapValidator()
    private let remap = RemapFixtures.remap(_:_:device:layer:id:)

    func testReportsRuleErrors() {
        let cases: [(KeyRemap, RemapIssue.Kind)] = [
            (remap("a", "f13", .all, .standard, " "), .emptyID),
            (remap("nope", "a", .all, .standard, nil), .unknownKey("nope")),
            (remap("a", "nope", .all, .standard, nil), .unknownKey("nope")),
            (remap("a", "a", .all, .standard, nil), .mapsToItself),
            (remap("a", "mute", .all, .media, nil), .mediaLayerNeedsFunctionKey),
            (remap("cmd+a", "leftControl", .all, .standard, nil), .unsupportedComboKey),
            (remap("cmd+escape", "a", .all, .standard, nil), .comboTargetMustBeModifier),
            (remap("cmd+escape", "leftControl", .builtIn, .standard, nil), .comboMustApplyToAllKeyboards)
        ]

        for (rule, kind) in cases {
            XCTAssertEqual(
                validator.validate([rule]),
                [RemapIssue(remapID: rule.id, severity: .error, kind: kind)]
            )
            XCTAssertEqual(validator.usableRemaps([rule]), [])
        }
    }

    func testDuplicateSourceIsPerDeviceAndLayer() {
        let first = remap("f7", "mute", .all, .standard, "first")
        let duplicate = remap("f7", "playPause", .all, .standard, "second")
        let otherDevice = remap("f7", "playPause", .builtIn, .standard, "third")
        let otherLayer = remap("f7", "playPause", .all, .media, "fourth")

        XCTAssertEqual(
            validator.validate([first, duplicate, otherDevice, otherLayer]),
            [RemapIssue(remapID: "second", severity: .error, kind: .duplicateSource(otherID: "first"))]
        )
        XCTAssertEqual(
            validator.usableRemaps([first, duplicate, otherDevice, otherLayer]).map(\.id),
            ["first", "third", "fourth"]
        )
    }

    func testDuplicateIDKeepsTheFirstRule() {
        let rules = [remap("f13", "mute", .all, .standard, "x"), remap("f14", "mute", .all, .standard, "x")]
        XCTAssertEqual(validator.validate(rules).map(\.kind), [.duplicateID])
        XCTAssertEqual(validator.usableRemaps(rules), [rules[0]])
    }

    func testDisabledRulesDoNotConflict() {
        var disabled = remap("capsLock", "tab", .all, .standard, "off")
        disabled.enabled = false
        XCTAssertEqual(validator.validate([disabled, remap("capsLock", "escape", .all, .standard, "on")]), [])
    }

    func testLosingAVitalKeyIsAnErrorAndTheRuleIsDropped() {
        let rules = [remap("a", "f13", .all, .standard, "lost"), remap("capsLock", "escape", .all, .standard, "caps")]
        XCTAssertEqual(
            validator.validate(rules),
            [RemapIssue(remapID: "lost", severity: .error, kind: .losesKey(RemapKey(rawValue: "a"), device: .all))]
        )
        XCTAssertEqual(validator.usableRemaps(rules).map(\.id), ["caps"])
    }

    func testLosingAModifierOrPunctuationIsOnlyAWarning() {
        let issues = validator.validate([
            remap("leftControl", "fn", .all, .standard, "control"),
            remap("graveAccent", "escape", .all, .standard, "grave")
        ])
        XCTAssertEqual(issues.map(\.severity), [.warning, .warning])
        XCTAssertEqual(Set(issues.map(\.remapID)), ["control", "grave"])
    }

    func testSwapsAndReplacementsLoseNothing() {
        XCTAssertEqual(validator.validate([
            remap("a", "b", .all, .standard, nil),
            remap("b", "a", .all, .standard, nil),
            remap("leftCommand", "rightCommand", .all, .standard, nil)
        ]), [])
    }

    func testKeyLostOnlyOnOneDeviceNamesThatDevice() {
        let issues = validator.validate([
            remap("a", "b", .all, .standard, "ab"),
            remap("b", "a", .all, .standard, "ba"),
            remap("b", "f13", .builtIn, .standard, "local")
        ])
        XCTAssertEqual(issues.first?.kind, .losesKey(RemapKey(rawValue: "a"), device: .builtIn))
    }

    func testHalfOfASwapIsNotKeptWhenTheOtherHalfIsDropped() {
        let sharedID = [remap("a", "b", .all, .standard, "x"), remap("b", "a", .all, .standard, "x")]
        XCTAssertEqual(validator.usableRemaps(sharedID), [])

        let chain = [remap("a", "b", .all, .standard, "ab"), remap("b", "f13", .all, .standard, "b")]
        XCTAssertEqual(validator.usableRemaps(chain), [])
        XCTAssertEqual(validator.validate(chain).map(\.remapID), ["ab", "b"])
    }
}
