import XCTest
@testable import MacNKeysCore

final class ShortcutDraftTests: XCTestCase {
    func testReportsWhatIsMissingInOrder() throws {
        var draft = ShortcutDraft()
        XCTAssertEqual(draft.problem, .noApp)
        XCTAssertNil(draft.rule(id: "x"))

        draft.bundleID = "com.a"
        XCTAssertEqual(draft.problem, .noKeys)
        draft.keys = try KeyChord("a")
        guard case .unsafeKeys = draft.problem else { return XCTFail("\(String(describing: draft.problem))") }
        draft.keys = try KeyChord("option+a")
        draft.scope = .selectedApps
        XCTAssertEqual(draft.problem, .noApps)
        draft.scopeApps = ["com.b"]

        XCTAssertNil(draft.problem)
        XCTAssertEqual(draft.rule(id: "x")?.scope, .app(apps: ["com.b"]))
    }

    func testRulesSurviveARoundTrip() {
        let rules: [ShortcutRule] = [
            .fixture(enabled: false, action: .openApp(bundleId: "a", hideIfFrontmost: true)),
            .fixture(scope: .global(exceptApps: ["b"]), action: .openURL("raycast://a/b", activates: false)),
            .fixture(scope: .app(apps: ["c"]), action: .window(.firstThird)),
            .fixture(action: .spotify(.next)),
            .fixture(action: .system(.screenshotTool))
        ]

        for rule in rules {
            XCTAssertEqual(ShortcutDraft(rule: rule).rule(id: rule.id), rule)
        }
    }

    func testAnUnchangedBareKeyFromTheConfigCanStillBeSaved() {
        var draft = ShortcutDraft(rule: .fixture(keys: "a"))
        draft.hideIfFrontmost = true

        XCTAssertNil(draft.problem)
    }

    func testLinksNeedAScheme() throws {
        var draft = ShortcutDraft()
        draft.category = .links
        draft.keys = try KeyChord("cmd+1")
        draft.url = "example.com"
        XCTAssertEqual(draft.problem, .invalidURL)

        draft.url = " https://example.com \n"
        XCTAssertEqual(draft.action, .openURL("https://example.com"))
    }

    func testSwitchingScopeKeepsBothLists() {
        var draft = ShortcutDraft()
        draft.scopeApps = ["a"]
        draft.scope = .selectedApps
        draft.scopeApps = ["b"]
        draft.scope = .everywhere

        XCTAssertEqual(draft.scopeApps, ["a"])
        XCTAssertEqual(draft.onlyApps, ["b"])
    }

    func testConflictTextDependsOnWhoWins() {
        let text = ShortcutText { $0 }
        let mine = ShortcutRule.fixture(id: "mine", action: .openApp(bundleId: "Mine"))
        let other = ShortcutRule.fixture(id: "other", action: .openApp(bundleId: "Other"))
        func message(_ rules: [ShortcutRule]) -> ConflictText? {
            ShortcutConflictDetector.conflicts(in: rules).first.map { ConflictText($0, candidateID: "mine", text: text) }
        }

        XCTAssertTrue(message([other, mine])?.message.contains("this shortcut would never run") == true)
        XCTAssertTrue(message([mine, other])?.message.contains("“Open Other” uses the same keys and would stop") == true)

        let scoped = ShortcutRule.fixture(id: "mine", scope: .app(apps: ["x"]))
        XCTAssertEqual(message([other, scoped])?.isWarning, false)
    }
}
