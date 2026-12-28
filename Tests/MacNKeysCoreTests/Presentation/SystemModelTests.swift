import Carbon
import XCTest
@testable import MacNKeysCore

@MainActor
final class SystemModelTests: XCTestCase {
    func testPermissionsAreOnlyRequestedOnDemand() async {
        let permissions = FakePermissions()
        let model = PermissionsModel(permissions: permissions)
        var didNotify = false
        model.onRequest = { didNotify = true }

        await model.refresh()
        XCTAssertEqual(permissions.requested, [])
        XCTAssertEqual(model.statuses[.inputMonitoring], .notRequested)

        await model.request(.inputMonitoring)
        XCTAssertEqual(permissions.requested, [.inputMonitoring])
        XCTAssertEqual(model.statuses[.inputMonitoring], .granted)
        XCTAssertTrue(didNotify)
    }

    func testAutomationResults() {
        XCTAssertEqual(LiveSystemPermissions.status(forAutomationResult: noErr), .granted)
        XCTAssertEqual(LiveSystemPermissions.status(forAutomationResult: OSStatus(errAEEventNotPermitted)), .denied)
        XCTAssertEqual(
            LiveSystemPermissions.status(forAutomationResult: OSStatus(errAEEventWouldRequireUserConsent)), .notRequested
        )
        guard case .unknown = LiveSystemPermissions.status(forAutomationResult: OSStatus(procNotFound)) else {
            return XCTFail("Spotify not running must be unknown")
        }
    }

    func testLoginItemIsUnavailableOutsideAnAppBundle() throws {
        let item = MainAppLoginItem(bundle: Bundle(for: Self.self))

        guard case .unavailable = item.status else {
            return XCTFail("\(item.status)")
        }
        XCTAssertNoThrow(try item.setEnabled(true))
    }

    func testLoginItemFailureIsShownAndStatusStaysHonest() {
        let item = FakeLoginItem()
        let model = LoginItemModel(loginItem: item)
        model.setEnabled(true)
        XCTAssertEqual(model.status, .enabled)

        item.error = CocoaError(.featureUnsupported)
        model.setEnabled(false)
        XCTAssertEqual(model.status, .enabled)
        XCTAssertNotNil(model.errorMessage)
    }
}

@MainActor
private final class FakePermissions: SystemPermissions {
    private(set) var requested: [PermissionKind] = []

    func status(of kind: PermissionKind) async -> PermissionStatus {
        requested.contains(kind) ? .granted : .notRequested
    }

    func request(_ kind: PermissionKind) async { requested.append(kind) }
    func openSettings(for kind: PermissionKind) {}
}

@MainActor
private final class FakeLoginItem: LoginItemControlling {
    var status: LoginItemStatus = .disabled
    var error: Error?

    func setEnabled(_ isEnabled: Bool) throws {
        if let error { throw error }
        status = isEnabled ? .enabled : .disabled
    }

    func openSettings() {}
}
