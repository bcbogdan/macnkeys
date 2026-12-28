import XCTest
@testable import MacNKeysCore

@MainActor
final class ShortcutListTests: XCTestCase {
    private let names = ["com.linear": "Linear", "com.apple.Terminal": "Terminal", "a": "Alpha", "b": "Beta", "c": "Gamma"]
    private var text: ShortcutText { ShortcutText(appName: appName) }

    private func appName(_ id: String) -> String {
        names[id] ?? id
    }

    private var rules: [ShortcutRule] {
        [
            .fixture(id: "left", keys: "ctrl+option+left", action: .window(.leftHalf)),
            .fixture(id: "linear", keys: "option+l", scope: .global(exceptApps: ["com.apple.Terminal"])),
            .fixture(id: "play", keys: "cmd+shift+p", action: .spotify(.playPause)),
            .fixture(id: "clip", keys: "cmd+shift+v", action: .openURL("raycast://extensions/raycast/clipboard-history/clipboard-history"))
        ]
    }

    private func found(_ query: String, category: ShortcutCategory? = nil) -> [String] {
        ShortcutList(rules: rules, text: text)
            .rows(matching: query, category: category, appName: appName)
            .map(\.id)
    }

    func testKeepsConfigOrderAndCountsCategories() {
        let list = ShortcutList(rules: rules, text: text)

        XCTAssertEqual(found(""), ["left", "linear", "play", "clip"])
        XCTAssertEqual(list.count(in: nil), 4)
        XCTAssertEqual(list.count(in: .system), 0)
        XCTAssertEqual(found("", category: .windows), ["left"])
    }

    func testSearchesTitlesAppNamesAndBundleIDs() {
        XCTAssertEqual(found("LINEAR"), ["linear"])
        XCTAssertEqual(found("com.linear"), ["linear"])
        XCTAssertEqual(found("terminal"), ["linear"])
        XCTAssertEqual(found("clipboard"), ["clip"])
        XCTAssertEqual(found("half left"), ["left"])
        XCTAssertEqual(found("nothing"), [])
    }

    func testSearchesKeysAsSymbolsOrWordsInAnyOrder() {
        XCTAssertEqual(found("⌥L"), ["linear"])
        XCTAssertEqual(found("option+l"), ["linear"])
        XCTAssertEqual(found("alt l"), ["linear"])
        XCTAssertEqual(found("⌥⌃"), ["left"])
        XCTAssertEqual(found("ctrl opt left"), ["left"])
        XCTAssertEqual(found("⌘⇧"), ["play", "clip"])
        XCTAssertEqual(found("shift cmd v"), ["clip"])
    }

    func testNoteOnlyNamesWhatIsSpecial() {
        XCTAssertNil(text.note(for: .fixture()))
        XCTAssertEqual(text.note(for: .fixture(scope: .app(apps: ["a"]), action: .window(.leftHalf))), "Only in Alpha")
        XCTAssertEqual(
            text.note(for: .fixture(
                scope: .global(exceptApps: ["a"]), action: .openApp(bundleId: "com.linear", hideIfFrontmost: true)
            )),
            "Except Alpha · Hides if in front"
        )
        XCTAssertEqual(text.note(for: .fixture(action: .openURL("https://a.b", activates: false))), "In background")
    }

    func testNamesLeaveOutWhatTheIconSays() {
        XCTAssertEqual(text.name(for: .openApp(bundleId: "com.linear")), "Linear")
        XCTAssertEqual(text.name(for: .window(.leftHalf)), "Left half")
        XCTAssertEqual(text.name(for: .openURL("raycast://extensions/raycast/x/clipboard-history")), "Clipboard History")
        XCTAssertEqual(text.name(for: .openURL("https://example.com/a")), "Open example.com/a")
    }

    func testLongKeyNamesBecomeSymbols() throws {
        XCTAssertEqual(KeyboardLayoutLabels.parts(for: try KeyChord("cmd+return")), ["⌘", "↩"])
        XCTAssertEqual(KeyChordText.spoken(try KeyChord("cmd+return")), "Command Return")
    }

    func testTitlesAndScopes() {
        XCTAssertEqual(text.title(for: .window(.leftHalf)), "Left half window")
        XCTAssertEqual(text.title(for: .openApp(bundleId: "com.linear", hideIfFrontmost: true)), "Open Linear")
        XCTAssertEqual(text.title(for: .openURL("https://example.com/a")), "Open example.com/a")
        XCTAssertEqual(text.title(for: .openURL("raycast://extensions/raycast/x/clipboard-history")), "Raycast: Clipboard History")
        XCTAssertEqual(text.scope(.global(exceptApps: [])), "Everywhere")
        XCTAssertEqual(text.scope(.global(exceptApps: ["a", "b", "c"])), "Except Alpha, Beta + 1")
        XCTAssertEqual(text.scope(.app(apps: ["a"])), "Only in Alpha")
    }

    func testKeysUseAppleOrder() {
        let row = ShortcutList(rules: [.fixture(keys: "cmd+shift+option+ctrl+l")], text: text).rows[0]

        XCTAssertEqual(row.keyParts.dropLast(), ["⌃", "⌥", "⇧", "⌘"])
        XCTAssertTrue(row.spokenKeys.hasPrefix("Control Option Shift Command"))
    }

    func testWarningsAreAttachedToTheAffectedRow() throws {
        let rules = [
            ShortcutRule.fixture(id: "wins", keys: "option+l"),
            .fixture(id: "loses", keys: "option+l", action: .openApp(bundleId: "gone")),
            .fixture(id: "refused", keys: "cmd+1", action: .window(.center)),
            .fixture(id: "bare", keys: "a", action: .spotify(.next))
        ]
        let list = ShortcutList(
            rules: rules,
            text: text,
            registrationFailures: [HotkeyRegistrationFailure(keyChord: try KeyChord("cmd+1"), message: "-9878")],
            configWarnings: [ConfigWarning(shortcutID: "bare", message: "blocks typing")],
            isAppMissing: { $0 == "gone" }
        )

        XCTAssertEqual(list.rows.map(\.warnings.count), [0, 2, 1, 1])
        XCTAssertTrue(list.rows[1].warnings[0].contains("Never runs"))
        XCTAssertFalse(list.rows[2].warnings.joined().contains("-9878"))
        XCTAssertEqual(list.rows[3].warnings, ["blocks typing"])
    }

    func testAppSpecificOverrideIsNotAWarning() {
        let list = ShortcutList(rules: [.fixture(id: "1"), .fixture(id: "2", scope: .app(apps: ["a"]))], text: text)

        XCTAssertTrue(list.rows.allSatisfy(\.warnings.isEmpty))
    }

    func testEveryWindowActionIsOfferedOnce() {
        XCTAssertEqual(WindowAction.pickerOrder.count, WindowAction.allCases.count)
        XCTAssertEqual(Set(WindowAction.pickerOrder), Set(WindowAction.allCases))
        XCTAssertEqual(WindowAction.allCases.count % WindowAction.pickerColumns, 0, "The last row has a gap")
    }

    func testAppPickerListsRunningAppsOnceAndSearchesBoth() {
        let apps = [("Alpha", "a"), ("Beta", "b"), ("Gamma", "c")].map { InstalledApp(name: $0.0, bundleID: $0.1) }
        let helper = InstalledApp(name: "Helper", bundleID: "h")

        let list = AppPickerList(installed: apps, running: [helper, apps[1]], excluded: ["c"])
        XCTAssertEqual(list.running.map(\.name), ["Beta", "Helper"])
        XCTAssertEqual(list.others.map(\.name), ["Alpha"])

        XCTAssertEqual(AppPickerList(installed: apps, running: [helper], query: "LPH").others.map(\.name), ["Alpha"])
        XCTAssertTrue(AppPickerList(installed: apps, running: [helper], query: "zzz").isEmpty)
    }
}
