import CoreGraphics
import Foundation

@MainActor
public protocol WindowManaging: AnyObject {
    func perform(_ action: WindowAction) throws
}

@MainActor
public final class WindowActionRunner: WindowManaging {
    private let permissionService: PermissionChecking
    private let windowSystem: WindowSystem
    private var history = WindowFrameHistory()

    public convenience init(permissionService: PermissionChecking) {
        self.init(permissionService: permissionService, windowSystem: AccessibilityWindowSystem())
    }

    init(permissionService: PermissionChecking, windowSystem: WindowSystem) {
        self.permissionService = permissionService
        self.windowSystem = windowSystem
    }

    public func perform(_ action: WindowAction) throws {
        guard permissionService.isAccessibilityGranted else {
            permissionService.requestAccessibilityPermission()
            throw WindowActionError.accessibilityPermissionMissing
        }

        let window = try windowSystem.focusedWindow()

        switch action {
        case .minimize:
            try window.minimize()
        case .toggleFullscreen:
            try window.setFullscreen(!window.isFullscreen)
        default:
            guard !window.isFullscreen else {
                throw WindowActionError.windowIsFullscreen
            }

            try move(window, for: action)
        }
    }

    private func move(_ window: WindowHandle, for action: WindowAction) throws {
        let displays = windowSystem.displays
        guard let primary = displays.first else {
            throw WindowActionError.noAvailableScreen
        }

        let placer = WindowPlacer(window: window, primaryDisplayHeight: primary.frame.height)
        let current = try placer.currentFrame()
        guard let display = ScreenGeometry.display(for: current, in: displays) else {
            throw WindowActionError.noAvailableScreen
        }

        if action == .restore {
            guard let original = history.originalFrame(of: window.id) else {
                throw WindowActionError.nothingToRestore
            }

            let isStillOnScreen = displays.contains { $0.frame.intersects(original) }
            try placer.place(original, keepingInside: isStillOnScreen ? nil : display.visibleFrame)
            history.forget(window.id)
            return
        }

        let target: CGRect
        let bounds: CGRect

        switch action {
        case .nextDisplay, .previousDisplay:
            let offset = action == .nextDisplay ? 1 : -1
            guard let destination = ScreenGeometry.display(offset, from: display, in: displays) else {
                throw WindowActionError.noOtherDisplay
            }

            target = WindowFrameCalculator.relocated(current, from: display.visibleFrame, to: destination.visibleFrame)
            bounds = destination.visibleFrame
        default:
            guard let frame = WindowFrameCalculator.frame(for: action, visibleFrame: display.visibleFrame) else {
                return
            }

            target = frame
            bounds = display.visibleFrame
        }

        let placed = try placer.place(target, keepingInside: bounds)
        history.recordPlacement(of: window.id, from: current, to: placed)
    }
}

/// Moves one window using Cocoa coordinates.
@MainActor
private struct WindowPlacer {
    let window: WindowHandle
    let primaryDisplayHeight: CGFloat

    func currentFrame() throws -> CGRect {
        ScreenGeometry.cocoaRect(fromAccessibility: try window.frame(), primaryDisplayHeight: primaryDisplayHeight)
    }

    /// Returns the frame the window ended up with, which differs when the app limits its size.
    @discardableResult
    func place(_ target: CGRect, keepingInside bounds: CGRect?) throws -> CGRect {
        if window.isResizable {
            // macOS limits a window to the display it is on. Shrinking first lets the move succeed,
            // and sizing again afterwards reaches a size the previous display could not fit.
            try? window.setSize(target.size)
            try setOrigin(of: target)
            try window.setSize(target.size)
        } else {
            try setOrigin(of: WindowFrameCalculator.centered(try currentFrame().size, in: target))
        }

        let actual = try currentFrame()
        guard let bounds else {
            return actual
        }

        let shifted = WindowFrameCalculator.shifted(actual, into: bounds)
        if shifted.origin != actual.origin {
            try setOrigin(of: shifted)
        }

        return shifted
    }

    private func setOrigin(of frame: CGRect) throws {
        let rect = ScreenGeometry.accessibilityRect(fromCocoa: frame, primaryDisplayHeight: primaryDisplayHeight)
        try window.setPosition(rect.origin)
    }
}

public enum WindowActionError: LocalizedError, Equatable, Sendable {
    case accessibilityPermissionMissing
    case noFocusedWindow
    case couldNotReadWindowFrame
    case couldNotSetWindowFrame
    case couldNotMinimizeWindow
    case couldNotToggleFullscreen
    case windowIsFullscreen
    case nothingToRestore
    case noOtherDisplay
    case noAvailableScreen

    public var errorDescription: String? {
        switch self {
        case .accessibilityPermissionMissing:
            return "Accessibility permission is required for window actions."
        case .noFocusedWindow:
            return "No focused window is available for the window action."
        case .couldNotReadWindowFrame:
            return "Could not read the focused window frame."
        case .couldNotSetWindowFrame:
            return "Could not move or resize the focused window."
        case .couldNotMinimizeWindow:
            return "Could not minimize the focused window."
        case .couldNotToggleFullscreen:
            return "The focused window does not support fullscreen."
        case .windowIsFullscreen:
            return "Leave fullscreen before moving or resizing the window."
        case .nothingToRestore:
            return "There is no previous frame to restore for this window."
        case .noOtherDisplay:
            return "Only one display is connected."
        case .noAvailableScreen:
            return "No screen is available for the window action."
        }
    }
}
