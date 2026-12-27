import AppKit
import XCTest
@testable import MackeysCore

@MainActor
final class ActiveApplicationMonitorTests: XCTestCase {
    private let center = NotificationCenter()
    private var app: NSRunningApplication!
    /// Stands in for Mackeys, because the test process is not a registered application.
    private var mackeys: NSRunningApplication!

    override func setUp() async throws {
        let applications = NSWorkspace.shared.runningApplications.filter { $0.bundleIdentifier != nil }
        try XCTSkipIf(applications.count < 2, "Needs a graphical session.")
        app = applications[0]
        mackeys = applications[1]
    }

    func testDeliversTheFrontmostAppAtLaunch() {
        let monitor = monitor(frontmost: app)

        XCTAssertEqual(monitor.activeBundleID, app.bundleIdentifier)
        XCTAssertEqual(monitor.lastExternalApplicationInfo?.bundleID, app.bundleIdentifier)
    }

    func testMackeysInFrontDoesNotReplaceTheLastExternalApp() {
        let monitor = monitor(frontmost: app)

        center.post(
            name: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            userInfo: [NSWorkspace.applicationUserInfoKey: mackeys!]
        )

        XCTAssertEqual(monitor.activeApplicationInfo?.isMackeys, true)
        XCTAssertEqual(monitor.lastExternalApplicationInfo?.bundleID, app.bundleIdentifier)
    }

    func testMenuBarOwnerIsTheExternalAppWhenMackeysLaunchesInFront() {
        let monitor = monitor(frontmost: mackeys, menuBarOwner: app)

        XCTAssertEqual(monitor.activeApplicationInfo?.isMackeys, true)
        XCTAssertEqual(monitor.lastExternalApplicationInfo?.bundleID, app.bundleIdentifier)
    }

    private func monitor(
        frontmost: NSRunningApplication,
        menuBarOwner: NSRunningApplication? = nil
    ) -> ActiveApplicationMonitor {
        ActiveApplicationMonitor(
            notificationCenter: center,
            frontmostApplication: frontmost,
            menuBarOwningApplication: menuBarOwner,
            ownProcessID: mackeys.processIdentifier
        )
    }
}
