import SwiftUI
import XCTest
@testable import MacNKeys

final class ThemeContrastTests: XCTestCase {
    func testTextIsReadable() {
        let pairs: [(String, Color, Color)] = [
            ("text on panel", Theme.text, Theme.panel),
            ("secondary text on background", Theme.textDim, Theme.background),
            ("secondary text on panel", Theme.textDim, Theme.panel),
            ("secondary text on raised", Theme.textDim, Theme.raised),
            ("text on selected tab", Theme.text, Theme.keycapTop),
            ("primary button", Theme.onAccent, Theme.accent),
            ("warning on panel", Theme.accent, Theme.panel),
            ("selected tile", Theme.accent, Theme.accentTint),
            ("error on panel", Theme.danger, Theme.panel),
            ("error on raised", Theme.danger, Theme.raised)
        ]
        for (name, foreground, background) in pairs {
            XCTAssertGreaterThanOrEqual(contrast(foreground, background), 4.5, name)
        }
    }

    func testDimmedRowsAreReadable() {
        let panel = blend(Theme.panel, over: Theme.background, 0.55)
        XCTAssertGreaterThanOrEqual(contrast(blend(Theme.text, over: panel, 0.55), panel), 4.5)
    }

    private func blend(_ color: Color, over background: Color, _ opacity: Double) -> Color {
        let mixed = zip(components(color), components(background)).map { $0 * opacity + $1 * (1 - opacity) }
        return Color(.sRGB, red: mixed[0], green: mixed[1], blue: mixed[2])
    }

    private func contrast(_ first: Color, _ second: Color) -> Double {
        let values = [luminance(first), luminance(second)].sorted()
        return (values[1] + 0.05) / (values[0] + 0.05)
    }

    private func luminance(_ color: Color) -> Double {
        let linear = components(color).map { $0 <= 0.04045 ? $0 / 12.92 : pow(($0 + 0.055) / 1.055, 2.4) }
        return 0.2126 * linear[0] + 0.7152 * linear[1] + 0.0722 * linear[2]
    }

    private func components(_ color: Color) -> [Double] {
        let color = NSColor(color).usingColorSpace(.sRGB)!
        return [color.redComponent, color.greenComponent, color.blueComponent].map(Double.init)
    }
}
