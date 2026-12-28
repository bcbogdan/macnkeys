import CoreGraphics

/// The window server as seen by `WindowActionRunner`.
@MainActor
protocol WindowSystem: AnyObject {
    /// The primary display comes first.
    var displays: [DisplayGeometry] { get }
    func focusedWindow() throws -> WindowHandle
}

/// A window with its frame in Accessibility coordinates.
@MainActor
protocol WindowHandle {
    var id: AnyHashable { get }
    var isResizable: Bool { get }
    var isFullscreen: Bool { get }
    func frame() throws -> CGRect
    func setPosition(_ position: CGPoint) throws
    func setSize(_ size: CGSize) throws
    func minimize() throws
    func setFullscreen(_ isFullscreen: Bool) throws
}
