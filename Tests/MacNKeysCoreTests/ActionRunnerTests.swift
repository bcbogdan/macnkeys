import XCTest
@testable import MacNKeysCore

@MainActor
final class ActionRunnerTests: XCTestCase {
    func testRoutesOpenAppActionToAppOpener() async throws {
        let opener = FakeActionAppOpener()
        let runner = ActionRunner(appOpener: opener)

        try await runner.run(.openApp(bundleId: "com.apple.Safari"))

        XCTAssertEqual(opener.openedBundleIDs, ["com.apple.Safari"])
    }

    func testOpenAppFailurePropagates() async {
        let opener = FakeActionAppOpener()
        opener.failure = ActionRunnerError.appNotFound("com.missing.App")
        let runner = ActionRunner(appOpener: opener)

        await assertThrows({ try await runner.run(.openApp(bundleId: "com.missing.App")) }) { error in
            XCTAssertEqual(error as? ActionRunnerError, .appNotFound("com.missing.App"))
        }
    }

    func testRoutesWindowActionToWindowManager() async throws {
        let windowManager = FakeWindowManager()
        let runner = ActionRunner(appOpener: FakeActionAppOpener(), windowManager: windowManager)

        try await runner.run(.window(.maximize))

        XCTAssertEqual(windowManager.performedActions, [.maximize])
    }

    func testWindowActionFailurePropagates() async {
        let windowManager = FakeWindowManager()
        windowManager.failure = WindowActionError.accessibilityPermissionMissing
        let runner = ActionRunner(appOpener: FakeActionAppOpener(), windowManager: windowManager)

        await assertThrows({ try await runner.run(.window(.maximize)) }) { error in
            XCTAssertEqual(error as? WindowActionError, .accessibilityPermissionMissing)
        }
    }

    func testRoutesURLWithActivationChoice() async throws {
        let opener = FakeURLOpener()
        let runner = ActionRunner(appOpener: FakeActionAppOpener(), urlOpener: opener)

        try await runner.run(.openURL("raycast://extensions/a/b", activates: false))

        XCTAssertEqual(opener.opened, ["raycast://extensions/a/b false"])
    }

    func testInvalidURLFails() async {
        let runner = ActionRunner(appOpener: FakeActionAppOpener(), urlOpener: FakeURLOpener())

        await assertThrows({ try await runner.run(.openURL("nope")) }) { error in
            XCTAssertEqual(error as? ActionRunnerError, .invalidURL)
        }
    }

    func testURLParserRequiresAbsoluteURL() {
        for valid in ["https://example.com/a?b=c", "raycast://extensions/x/y", "mailto:a@example.com"] {
            XCTAssertNotNil(URLActionParser.url(from: valid), valid)
        }
        for invalid in ["", "example.com", "https://", "/tmp/file"] {
            XCTAssertNil(URLActionParser.url(from: invalid), invalid)
        }
    }

    func testWindowActionsFailWhenWindowManagerIsMissing() async {
        let runner = ActionRunner(appOpener: FakeActionAppOpener())

        await assertThrows({ try await runner.run(.window(.maximize)) }) { error in
            XCTAssertEqual(
                error as? ActionRunnerError,
                .unsupportedAction("Window actions are not available.")
            )
        }
    }

    func testValidOpenAppActionDecodes() throws {
        let data = Data(#"{"type":"openApp","bundleId":"com.apple.Safari"}"#.utf8)

        let action = try JSONDecoder().decode(ShortcutAction.self, from: data)

        XCTAssertEqual(action, .openApp(bundleId: "com.apple.Safari"))
    }

    func testInvalidOpenAppActionFailsDecoding() {
        let data = Data(#"{"type":"openApp"}"#.utf8)

        XCTAssertThrowsError(try JSONDecoder().decode(ShortcutAction.self, from: data))
    }
}

@MainActor
private final class FakeActionAppOpener: AppOpening {
    var openedBundleIDs: [String] = []
    var failure: Error?

    func openApplication(bundleID: String, hideIfFrontmost: Bool) throws {
        if let failure {
            throw failure
        }

        openedBundleIDs.append(bundleID)
    }
}

@MainActor
private final class FakeWindowManager: WindowManaging {
    var performedActions: [WindowAction] = []
    var failure: Error?

    func perform(_ action: WindowAction) throws {
        if let failure {
            throw failure
        }

        performedActions.append(action)
    }
}

@MainActor
private final class FakeURLOpener: URLOpening {
    var opened: [String] = []

    func open(_ url: URL, activates: Bool) {
        opened.append("\(url.absoluteString) \(activates)")
    }
}
