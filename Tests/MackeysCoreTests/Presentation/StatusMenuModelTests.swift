import XCTest
@testable import MackeysCore

final class StatusMenuModelTests: XCTestCase {
    private let linear = StatusMenuModel.Input.CurrentApp(name: "Linear", bundleID: "com.linear")

    private func commands(_ model: StatusMenuModel) -> [String: StatusMenuModel.Command] {
        func flatten(_ items: [StatusMenuModel.Item]) -> [(String, StatusMenuModel.Command)] {
            items.flatMap { item -> [(String, StatusMenuModel.Command)] in
                switch item {
                case .command(let title, let command, _): return [(title, command)]
                case .submenu(_, let items): return flatten(items)
                case .status, .separator: return []
                }
            }
        }
        return Dictionary(uniqueKeysWithValues: flatten(model.items))
    }

    func testNormalMenu() {
        let model = StatusMenuModel(.init(currentApp: linear))

        XCTAssertEqual(model.icon, .normal)
        XCTAssertEqual(model.items, [
            .status("Mackeys is on"),
            .separator,
            .command("Pause in Linear", .setPaused(true, bundleID: "com.linear")),
            .submenu("Pause All", [
                .command("For 1 Hour", .pauseAll(3600)),
                .command("Until Resumed", .pauseAll(nil))
            ]),
            .separator,
            .command("New Shortcut…", .newShortcut),
            .command("Open Mackeys…", .open),
            .separator,
            .command("Quit Mackeys", .quit)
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
        XCTAssertEqual(commands(model)["Resume All"], .resumeAll)
        XCTAssertNil(commands(model)["For 1 Hour"])
    }

    func testRemapSwitch() {
        XCTAssertEqual(
            commands(StatusMenuModel(.init(hasRemaps: true)))["Disable All Remaps"], .setRemapsEnabled(false)
        )
        XCTAssertEqual(
            commands(StatusMenuModel(.init(hasRemaps: false, areRemapsEnabled: false)))["Enable Remaps"],
            .setRemapsEnabled(true)
        )
    }

    func testAttentionWinsOverPausedAndIsGroupedWhenThereIsMore() {
        let one = AttentionItem(message: "Broken.", section: .general)
        let single = StatusMenuModel(.init(pause: .indefinite, attention: [one]))
        XCTAssertEqual(single.icon, .attention)
        XCTAssertEqual(commands(single)["Broken…"], .showAttention(.general))

        let several = StatusMenuModel(.init(attention: [one, AttentionItem(message: "Other", section: .remaps)]))
        guard case .submenu("2 Things Need Attention", let items) = several.items[1] else {
            return XCTFail("\(several.items)")
        }
        XCTAssertEqual(items.count, 2)
    }

    func testEditingItemsAreDisabledWhileTheConfigIsBroken() {
        let model = StatusMenuModel(.init(currentApp: linear, canEditConfig: false))

        XCTAssertTrue(model.items.contains(.command("New Shortcut…", .newShortcut, isEnabled: false)))
        XCTAssertTrue(model.items.contains(
            .command("Pause in Linear", .setPaused(true, bundleID: "com.linear"), isEnabled: false)
        ))
    }
}
