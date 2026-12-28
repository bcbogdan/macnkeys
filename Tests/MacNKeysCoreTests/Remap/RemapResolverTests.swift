import XCTest
@testable import MacNKeysCore

final class RemapResolverTests: XCTestCase {
    private let remap = RemapFixtures.remap(_:_:device:layer:id:)
    private let mapping = RemapFixtures.mapping

    private func resolve(
        _ remaps: [KeyRemap],
        _ device: KeyboardDevice,
        standardFunctionKeys: Bool = false
    ) -> ResolvedDeviceMapping {
        RemapResolver().resolve(remaps, for: device, usesStandardFunctionKeys: standardFunctionKeys)
    }

    func testMoreSpecificRuleWinsRegardlessOfOrder() {
        let rules = [
            remap("capsLock", "tab", .device(vendorID: 1452, productID: 834, name: nil), .standard, nil),
            remap("capsLock", "leftControl", .builtIn, .standard, nil),
            remap("capsLock", "escape", .all, .standard, nil)
        ]

        for ordered in [rules, rules.reversed()] {
            XCTAssertEqual(resolve(ordered, RemapFixtures.olderMac).mappings, [mapping("capsLock", "tab")])
            XCTAssertEqual(resolve(ordered, RemapFixtures.builtIn()).mappings, [mapping("capsLock", "leftControl")])
            XCTAssertEqual(resolve(ordered, RemapFixtures.logitech).mappings, [mapping("capsLock", "escape")])
        }
    }

    func testDeviceRuleCanOptOutOfAGeneralRule() {
        let rules = [remap("capsLock", "escape", .all, .standard, nil), remap("capsLock", "capsLock", .builtIn, .standard, nil)]
        XCTAssertEqual(resolve(rules, RemapFixtures.builtIn()).mappings, [])
    }

    func testDisabledAndComboRulesAreIgnored() {
        var disabled = remap("capsLock", "escape", .all, .standard, nil)
        disabled.enabled = false
        let rules = [disabled, remap("cmd+escape", "leftControl", .all, .standard, nil)]
        XCTAssertEqual(resolve(rules, RemapFixtures.logitech).mappings, [])
    }

    func testGraveAccentIsCorrectedOnlyForExternalISOKeyboards() {
        let rules = [
            remap("nonUSBackslash", "graveAccent", .all, .standard, nil),
            remap("graveAccent", "graveAccent", .all, .standard, nil)
        ]
        var externalISO = RemapFixtures.logitech
        externalISO.layout = .iso
        XCTAssertEqual(resolve(rules, externalISO).mappings, [mapping("graveAccent", "nonUSBackslash")])

        for keyboard in [RemapFixtures.builtIn(layout: .iso), RemapFixtures.builtIn(layout: .ansi), RemapFixtures.logitech] {
            XCTAssertEqual(resolve(rules, keyboard).mappings, [mapping("nonUSBackslash", "graveAccent")])
        }
    }

    func testMediaLayerTargetsTheTranslatedKeyWhenTheDriverTranslates() {
        let rules = [remap("f7", "previousTrack", .all, .media, "f7")]

        for standardFunctionKeys in [false, true] {
            XCTAssertEqual(
                resolve(rules, RemapFixtures.builtIn(), standardFunctionKeys: standardFunctionKeys).mappings,
                [mapping("rewind", "previousTrack")]
            )
        }
    }

    func testMediaLayerUsesTheRawKeyOnOtherKeyboards() {
        let rules = [remap("f7", "previousTrack", .all, .media, "f7")]
        XCTAssertEqual(resolve(rules, RemapFixtures.logitech).mappings, [mapping("f7", "previousTrack")])

        let standard = resolve(rules, RemapFixtures.logitech, standardFunctionKeys: true)
        XCTAssertEqual(standard.mappings, [])
        XCTAssertEqual(standard.inapplicableRemapIDs, ["f7"])
    }

    func testParsesTheDriverFunctionKeyMap() {
        XCTAssertEqual(
            KeyboardDevice.parseFunctionKeyMap("0x0007003a,0x00ff0005,0x0007003c,0xff010010,0x00070040"),
            [
                HIDUsage(page: 0x07, usage: 0x3A): HIDUsage(page: 0xFF, usage: 0x05),
                HIDUsage(page: 0x07, usage: 0x3C): HIDUsage(page: 0xFF01, usage: 0x10)
            ]
        )
        XCTAssertEqual(KeyboardDevice.parseFunctionKeyMap(""), [:])
    }
}
