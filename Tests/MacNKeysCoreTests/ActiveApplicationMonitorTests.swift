import AppKit
import XCTest
@testable import MacNKeysCore

@MainActor
final class ActiveApplicationMonitorTests: XCTestCase {
    private let center = NotificationCenter()
    private var app: NSRunningApplication!
    /// Stands in for MacNKeys, because the test process is not a registered application.
    private var macnkeys: NSRunningApplication!

    override func setUp() async throws {
        let applications = NSWorkspace.shared.runningApplications.filter { $0.bundleIdentifier != nil }
        try XCTSkipIf(applications.count < 2, "Needs a graphical session.")
        app = applications[0]
        macnkeys = applications[1]
    }

    func testDeliversTheFrontmostAppAtLaunch() {
        let monitor = monitor(frontmost: app)

        XCTAssertEqual(monitor.activeBundleID, app.bundleIdentifier)
        XCTAssertEqual(monitor.lastExternalApplicationInfo?.bundleID, app.bundleIdentifier)
    }

    func testMacNKeysInFrontDoesNotReplaceTheLastExternalApp() {
        let monitor = monitor(frontmost: app)

        center.post(
            name: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            userInfo: [NSWorkspace.applicationUserInfoKey: macnkeys!]
        )

        XCTAssertEqual(monitor.activeApplicationInfo?.isMacNKeys, true)
        XCTAssertEqual(monitor.lastExternalApplicationInfo?.bundleID, app.bundleIdentifier)
    }

    func testMenuBarOwnerIsTheExternalAppWhenMacNKeysLaunchesInFront() {
        let monitor = monitor(frontmost: macnkeys, menuBarOwner: app)

        XCTAssertEqual(monitor.activeApplicationInfo?.isMacNKeys, true)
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
            ownProcessID: macnkeys.processIdentifier
        )
    }
}
