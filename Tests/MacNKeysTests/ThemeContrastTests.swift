import SwiftUI
import XCTest
@testable import MacNKeys

final class ThemeContrastTests: XCTestCase {
    func testTextIsReadableInBothAppearances() throws {
        for name in [NSAppearance.Name.aqua, .darkAqua] {
            try XCTUnwrap(NSAppearance(named: name)).performAsCurrentDrawingAppearance { checkText(in: name.rawValue) }
        }
    }

    private func checkText(in appearance: String) {
        let surfaces: [(String, Color)] = [
            ("background", Theme.background), ("surface", Theme.surface), ("open surface", Theme.surfaceOpen),
            ("selection", Theme.selection), ("well", Theme.well), ("raised", Theme.raised),
            ("track", Theme.bar), ("warning", Theme.warningTint), ("error", Theme.dangerTint), ("segment", Theme.segment)
        ]
        for (name, surface) in surfaces {
            XCTAssertGreaterThanOrEqual(contrast(Theme.text, surface), 4.5, "\(appearance): text on \(name)")
            XCTAssertGreaterThanOrEqual(contrast(Theme.textDim, surface), 4.5, "\(appearance): secondary text on \(name)")
        }

        let pairs: [(String, Color, Color)] = [
            ("primary button", Theme.onAccent, Theme.accent),
            ("selected tile", Theme.accentText, Theme.accentTint),
            ("keycap", Theme.Key.legend, Theme.Key.face[1]),
            ("large keycap", Theme.Key.brandLegend, Theme.Key.face[1]),
            ("pressed keycap", Theme.Key.legend, Theme.Key.pressedFace[1]),
            ("off keycap", Theme.textDim, Theme.raised),
            ("warning in a list", Theme.warning, Theme.surface),
            ("warning in a selected row", Theme.warning, Theme.selection),
            ("warning in an editor", Theme.warning, Theme.surfaceOpen),
            ("error in a list", Theme.danger, Theme.surface),
            ("error in a selected row", Theme.danger, Theme.selection),
            ("error in an editor", Theme.danger, Theme.surfaceOpen),
            ("delete button", Theme.danger, Theme.dangerTint)
        ]
        for (name, foreground, background) in pairs {
            XCTAssertGreaterThanOrEqual(contrast(foreground, background), 4.5, "\(appearance): \(name)")
        }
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
