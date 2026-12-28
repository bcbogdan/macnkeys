import XCTest
@testable import MacNKeysCore

final class StatusMenuModelTests: XCTestCase {
    private let linear = StatusMenuModel.Input.CurrentApp(name: "Linear", bundleID: "com.linear")

    private func commands(_ model: StatusMenuModel) -> [String: StatusMenuModel.Command] {
        Dictionary(uniqueKeysWithValues: model.items.compactMap { item in
            guard case .command(let title, let command, _) = item else { return nil }
            return (title, command)
        })
    }

    func testNormalMenu() {
        let model = StatusMenuModel(.init(currentApp: linear, hasRemaps: true))

        XCTAssertEqual(model.icon, .normal)
        XCTAssertEqual(model.items, [
            .status("Mac n Keys is running", isRunning: true),
            .separator,
            .command("Pause Shortcuts", .pauseAll(nil)),
            .command("Pause for 1 Hour", .pauseAll(3600)),
            .command("Pause in Linear", .setPaused(true, bundleID: "com.linear")),
            .command("Disable Key Remaps", .setRemapsEnabled(false)),
            .separator,
            .command("View Shortcuts…", .viewShortcuts),
            .command("Reload Config", .reloadConfig),
            .command("Reveal Config in Finder", .revealConfig),
            .separator,
            .command("Quit Mac n Keys", .quit)
        ])
    }

    func testPausedInTheCurrentApp() {
        let model = StatusMenuModel(.init(currentApp: linear, pausedApps: ["com.linear"]))

        XCTAssertEqual(model.icon, .paused)
        XCTAssertEqual(model.summary, "Shortcuts are paused in Linear")
        XCTAssertEqual(commands(model)["Resume in Linear"], .setPaused(false, bundleID: "com.linear"))
    }

    func testTimedPauseShowsItsEndAndOffersResume() {
        let model = StatusMenuModel(.init(pause: .until(.distantFuture))) { _ in "15:30" }

        XCTAssertEqual(model.summary, "Shortcuts are paused until 15:30")
        XCTAssertEqual(model.items[0], .status("Shortcuts are paused until 15:30", isRunning: false))
        XCTAssertEqual(commands(model)["Resume Shortcuts"], .resumeAll)
        XCTAssertNil(commands(model)["Pause for 1 Hour"])
    }

    func testRemapSwitch() {
        XCTAssertEqual(
            commands(StatusMenuModel(.init(hasRemaps: true)))["Disable Key Remaps"], .setRemapsEnabled(false)
        )
        XCTAssertEqual(
            commands(StatusMenuModel(.init(hasRemaps: false, areRemapsEnabled: false)))["Enable Key Remaps"],
            .setRemapsEnabled(true)
        )
    }

    func testAttentionWinsOverPausedAndIsCountedWhenThereIsMore() {
        let one = AttentionItem(message: "Broken.", page: .settings)
        let single = StatusMenuModel(.init(pause: .indefinite, attention: [one]))
        XCTAssertEqual(single.icon, .attention)
        XCTAssertEqual(commands(single)["Broken…"], .showAttention(.settings))

        let several = StatusMenuModel(.init(attention: [one, AttentionItem(message: "Other", page: .remaps)]))
        XCTAssertEqual(commands(several)["2 Things Need Attention…"], .showAttention(.settings))
    }

    func testPausingInAnAppIsDisabledWhileTheConfigIsBroken() {
        let model = StatusMenuModel(.init(currentApp: linear, canEditConfig: false))

        XCTAssertTrue(model.items.contains(
            .command("Pause in Linear", .setPaused(true, bundleID: "com.linear"), isEnabled: false)
        ))
    }
}
