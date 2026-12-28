import AppKit
import SwiftUI

/// Titles are in Fredoka, which looks like the logo and comes with the app bundle. Without one, as in tests and
/// `swift run`, the rounded system font takes its place. Text to read is in the regular system font.
enum Typography {
    static let title = display(24)
    static let subtitle = display(15)
    static let heading = Font.system(size: 13, weight: .semibold, design: .rounded)
    static let label = Font.system(size: 12, weight: .medium, design: .rounded)
    static let body = Font.system(size: 13, weight: .medium)
    static let caption = Font.system(size: 12)
    static let code = Font.system(size: 11.5, design: .monospaced)
    static let field = NSFont.systemFont(ofSize: 13)

    static func keycap(_ label: String, height: CGFloat) -> Font {
        .system(size: height * (label.count > 1 ? 0.44 : 0.5), weight: .semibold, design: .rounded)
    }

    /// The letter in the logo.
    static func brandKeycap(height: CGFloat) -> Font {
        display(height * 0.66)
    }

    private static func display(_ size: CGFloat) -> Font {
        NSFont(name: "Fredoka-Medium", size: size).map(Font.init) ?? .system(size: size, weight: .bold, design: .rounded)
    }
}
