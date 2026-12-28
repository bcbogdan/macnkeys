import AppKit

/// Read from the bundle itself. What macOS hands out for an app can be a cached icon of an earlier version.
@MainActor
enum AppIcon {
    static let image = load(from: .main) ?? NSApp.applicationIconImage ?? NSImage()

    /// `nil` without an app bundle, as in tests and `swift run`.
    static func load(from bundle: Bundle) -> NSImage? {
        guard let name = bundle.object(forInfoDictionaryKey: "CFBundleIconFile") as? String,
              let url = bundle.url(forResource: name, withExtension: "icns") else {
            return nil
        }

        return NSImage(contentsOf: url)
    }

    /// For the Dock, alerts and the About panel.
    static func apply() {
        NSApp.applicationIconImage = image
    }
}
