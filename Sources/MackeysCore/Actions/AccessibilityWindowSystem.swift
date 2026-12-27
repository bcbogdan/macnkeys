import AppKit
import ApplicationServices

@MainActor
final class AccessibilityWindowSystem: WindowSystem {
    /// Keeps an unresponsive app from blocking the main thread for the six second default.
    private static let messagingTimeout: Float = 1

    var displays: [DisplayGeometry] {
        NSScreen.screens.map { DisplayGeometry(frame: $0.frame, visibleFrame: $0.visibleFrame) }
    }

    func focusedWindow() throws -> WindowHandle {
        guard let app = NSWorkspace.shared.frontmostApplication else {
            throw WindowActionError.noFocusedWindow
        }

        let appElement = AXUIElementCreateApplication(app.processIdentifier)
        AXUIElementSetMessagingTimeout(appElement, Self.messagingTimeout)

        for attribute in [kAXFocusedWindowAttribute, kAXMainWindowAttribute] {
            if let value = appElement.value(of: attribute), CFGetTypeID(value) == AXUIElementGetTypeID() {
                let window = value as! AXUIElement
                AXUIElementSetMessagingTimeout(window, Self.messagingTimeout)
                return AccessibilityWindow(element: window)
            }
        }

        throw WindowActionError.noFocusedWindow
    }
}

@MainActor
private struct AccessibilityWindow: WindowHandle {
    private static let fullscreenAttribute = "AXFullScreen"
    let element: AXUIElement

    /// Each lookup returns a new AXUIElement. NSObject equality compares the window it refers to.
    var id: AnyHashable {
        AnyHashable(element as CFTypeRef as! NSObject)
    }

    var isResizable: Bool {
        var isSettable: DarwinBoolean = false
        return AXUIElementIsAttributeSettable(element, kAXSizeAttribute as CFString, &isSettable) == .success
            && isSettable.boolValue
    }

    var isFullscreen: Bool {
        element.value(of: Self.fullscreenAttribute) as? Bool ?? false
    }

    func frame() throws -> CGRect {
        var position = CGPoint.zero
        var size = CGSize.zero
        guard let positionValue = axValue(of: kAXPositionAttribute),
              let sizeValue = axValue(of: kAXSizeAttribute),
              AXValueGetValue(positionValue, .cgPoint, &position),
              AXValueGetValue(sizeValue, .cgSize, &size) else {
            throw WindowActionError.couldNotReadWindowFrame
        }

        return CGRect(origin: position, size: size)
    }

    func setPosition(_ position: CGPoint) throws {
        var position = position
        try set(kAXPositionAttribute, to: AXValueCreate(.cgPoint, &position), orThrow: .couldNotSetWindowFrame)
    }

    func setSize(_ size: CGSize) throws {
        var size = size
        try set(kAXSizeAttribute, to: AXValueCreate(.cgSize, &size), orThrow: .couldNotSetWindowFrame)
    }

    func minimize() throws {
        try set(kAXMinimizedAttribute, to: kCFBooleanTrue, orThrow: .couldNotMinimizeWindow)
    }

    func setFullscreen(_ isFullscreen: Bool) throws {
        try set(Self.fullscreenAttribute, to: isFullscreen as CFBoolean, orThrow: .couldNotToggleFullscreen)
    }

    private func axValue(of attribute: String) -> AXValue? {
        guard let value = element.value(of: attribute), CFGetTypeID(value) == AXValueGetTypeID() else {
            return nil
        }

        return (value as! AXValue)
    }

    private func set(_ attribute: String, to value: CFTypeRef?, orThrow error: WindowActionError) throws {
        guard let value, AXUIElementSetAttributeValue(element, attribute as CFString, value) == .success else {
            throw error
        }
    }
}

private extension AXUIElement {
    func value(of attribute: String) -> CFTypeRef? {
        var value: CFTypeRef?
        return AXUIElementCopyAttributeValue(self, attribute as CFString, &value) == .success ? value : nil
    }
}
