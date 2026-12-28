import ApplicationServices
import XCTest
@testable import MacNKeysCore

final class ScreenGeometryTests: XCTestCase {
    private let primary = DisplayGeometry(
        frame: CGRect(x: 0, y: 0, width: 1000, height: 800),
        visibleFrame: CGRect(x: 0, y: 50, width: 1000, height: 720)
    )
    /// Right of the primary display and taller, extending below it.
    private let right = DisplayGeometry(
        frame: CGRect(x: 1000, y: -400, width: 2000, height: 1200),
        visibleFrame: CGRect(x: 1000, y: -400, width: 2000, height: 1175)
    )

    func testConversionOnPrimaryAndSecondaryDisplays() {
        let onPrimary = CGRect(x: 10, y: 30, width: 200, height: 100)
        XCTAssertEqual(
            ScreenGeometry.cocoaRect(fromAccessibility: onPrimary, primaryDisplayHeight: 800),
            CGRect(x: 10, y: 670, width: 200, height: 100)
        )

        XCTAssertEqual(
            ScreenGeometry.accessibilityRect(fromCocoa: right.frame, primaryDisplayHeight: 800),
            CGRect(x: 1000, y: 0, width: 2000, height: 1200)
        )
        let above = CGRect(x: 0, y: 800, width: 500, height: 500)
        let accessibility = ScreenGeometry.accessibilityRect(fromCocoa: above, primaryDisplayHeight: 800)
        XCTAssertEqual(accessibility.minY, -500)
        XCTAssertEqual(ScreenGeometry.cocoaRect(fromAccessibility: accessibility, primaryDisplayHeight: 800), above)
    }

    func testDisplayIsTheOneShowingMostOfTheWindowOrTheNearest() {
        let displays = [primary, right]
        XCTAssertEqual(ScreenGeometry.display(for: CGRect(x: 900, y: 0, width: 500, height: 100), in: displays), right)
        XCTAssertEqual(ScreenGeometry.display(for: CGRect(x: -900, y: 0, width: 100, height: 100), in: displays), primary)
        XCTAssertNil(ScreenGeometry.display(for: .zero, in: []))
    }

    func testNeighbouringDisplaysWrapAround() {
        XCTAssertEqual(ScreenGeometry.display(1, from: primary, in: [primary, right]), right)
        XCTAssertEqual(ScreenGeometry.display(1, from: right, in: [primary, right]), primary)
        XCTAssertEqual(ScreenGeometry.display(-1, from: primary, in: [primary, right]), right)
        XCTAssertNil(ScreenGeometry.display(1, from: primary, in: [primary]))
    }

    func testThirdsTileWithoutGapsOnWidthsNotDivisibleByThree() throws {
        let visible = CGRect(x: 0, y: 0, width: 1000, height: 700)
        let frames = try [WindowAction.firstThird, .centerThird, .lastThird].map {
            try XCTUnwrap(WindowFrameCalculator.frame(for: $0, visibleFrame: visible))
        }

        XCTAssertEqual(frames[0].maxX, frames[1].minX)
        XCTAssertEqual(frames[1].maxX, frames[2].minX)
        XCTAssertEqual(frames[2].maxX, 1000)
        XCTAssertEqual(WindowFrameCalculator.frame(for: .firstTwoThirds, visibleFrame: visible)?.maxX, frames[2].minX)
        XCTAssertEqual(WindowFrameCalculator.frame(for: .lastTwoThirds, visibleFrame: visible)?.minX, frames[1].minX)
    }

    func testQuartersAndAlmostMaximize() {
        let visible = CGRect(x: 100, y: 50, width: 1200, height: 800)
        XCTAssertEqual(WindowFrameCalculator.frame(for: .topLeftQuarter, visibleFrame: visible), CGRect(x: 100, y: 450, width: 600, height: 400))
        XCTAssertEqual(WindowFrameCalculator.frame(for: .topRightQuarter, visibleFrame: visible), CGRect(x: 700, y: 450, width: 600, height: 400))
        XCTAssertEqual(WindowFrameCalculator.frame(for: .bottomLeftQuarter, visibleFrame: visible), CGRect(x: 100, y: 50, width: 600, height: 400))
        XCTAssertEqual(WindowFrameCalculator.frame(for: .bottomRightQuarter, visibleFrame: visible), CGRect(x: 700, y: 50, width: 600, height: 400))
        XCTAssertEqual(WindowFrameCalculator.frame(for: .almostMaximize, visibleFrame: visible), CGRect(x: 160, y: 90, width: 1080, height: 720))
        XCTAssertNil(WindowFrameCalculator.frame(for: .restore, visibleFrame: visible))
    }

    func testAccessibilityWindowIdentityIsStableAcrossLookups() {
        let first = AXUIElementCreateApplication(1) as CFTypeRef as! NSObject
        let second = AXUIElementCreateApplication(1) as CFTypeRef as! NSObject

        XCTAssertEqual(AnyHashable(first), AnyHashable(second))
        XCTAssertNotEqual(AnyHashable(first), AnyHashable(AXUIElementCreateApplication(2) as CFTypeRef as! NSObject))
    }
}

@MainActor
final class WindowActionRunnerTests: XCTestCase {
    private let system = FakeWindowSystem()
    private var window: FakeWindow { system.window }
    private lazy var runner = WindowActionRunner(permissionService: GrantedPermission(), windowSystem: system)

    func testTopHalfIsAtTheTopInAccessibilityCoordinates() throws {
        try runner.perform(.topHalf)

        XCTAssertEqual(window.current, CGRect(x: 0, y: 30, width: 1000, height: 360))
        XCTAssertEqual(window.calls, ["size", "position", "size"])
    }

    func testMinimumSizeIsShiftedBackOnScreen() throws {
        window.minimumSize = CGSize(width: 700, height: 500)

        try runner.perform(.bottomRightQuarter)

        XCTAssertEqual(window.current, CGRect(x: 300, y: 250, width: 700, height: 500))
    }

    func testFixedSizeWindowIsCenteredInTheTarget() throws {
        window.isResizable = false
        window.current.size = CGSize(width: 200, height: 120)

        try runner.perform(.leftHalf)

        XCTAssertEqual(window.current, CGRect(x: 150, y: 330, width: 200, height: 120))
    }

    func testRestoreReturnsToTheFrameBeforeARunOfActions() throws {
        let original = window.current
        try runner.perform(.leftHalf)
        try runner.perform(.maximize)

        try runner.perform(.restore)

        XCTAssertEqual(window.current, original)
        XCTAssertThrowsError(try runner.perform(.restore)) {
            XCTAssertEqual($0 as? WindowActionError, .nothingToRestore)
        }
    }

    func testMovingTheWindowByHandSetsANewRestorePoint() throws {
        try runner.perform(.leftHalf)
        let moved = CGRect(x: 300, y: 200, width: 300, height: 300)
        window.current = moved
        try runner.perform(.maximize)

        try runner.perform(.restore)

        XCTAssertEqual(window.current, moved)
    }

    func testNextDisplayKeepsRelativePlacement() throws {
        try runner.perform(.leftHalf)
        XCTAssertThrowsError(try runner.perform(.nextDisplay)) {
            XCTAssertEqual($0 as? WindowActionError, .noOtherDisplay)
        }
        let frame = CGRect(x: 1000, y: 0, width: 2000, height: 800)
        system.displays.append(DisplayGeometry(frame: frame, visibleFrame: frame))

        try runner.perform(.nextDisplay)
        XCTAssertEqual(window.current, CGRect(x: 1000, y: 0, width: 1000, height: 800))

        try runner.perform(.previousDisplay)
        XCTAssertEqual(window.current, CGRect(x: 0, y: 30, width: 500, height: 720))
    }

    func testFullscreenTogglesAndBlocksPlacement() throws {
        try runner.perform(.toggleFullscreen)
        XCTAssertTrue(window.isFullscreen)
        XCTAssertThrowsError(try runner.perform(.maximize)) {
            XCTAssertEqual($0 as? WindowActionError, .windowIsFullscreen)
        }
        try runner.perform(.toggleFullscreen)
        XCTAssertFalse(window.isFullscreen)
    }
}

@MainActor
private final class FakeWindowSystem: WindowSystem {
    let window = FakeWindow()
    var displays = [DisplayGeometry(
        frame: CGRect(x: 0, y: 0, width: 1000, height: 800),
        visibleFrame: CGRect(x: 0, y: 50, width: 1000, height: 720)
    )]

    func focusedWindow() -> WindowHandle { window }
}

@MainActor
private final class FakeWindow: WindowHandle {
    let id: AnyHashable = 1
    var isResizable = true
    var isFullscreen = false
    var minimumSize = CGSize.zero
    var current = CGRect(x: 100, y: 100, width: 400, height: 300)
    var calls: [String] = []

    func frame() -> CGRect { current }

    func setPosition(_ position: CGPoint) {
        calls.append("position")
        current.origin = position
    }

    func setSize(_ size: CGSize) {
        calls.append("size")
        current.size = CGSize(width: max(size.width, minimumSize.width), height: max(size.height, minimumSize.height))
    }

    func minimize() {}

    func setFullscreen(_ isFullscreen: Bool) {
        self.isFullscreen = isFullscreen
    }
}

@MainActor
private final class GrantedPermission: PermissionChecking {
    let isAccessibilityGranted = true
    func requestAccessibilityPermission() {}
}
