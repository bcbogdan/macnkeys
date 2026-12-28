import AppKit
import SwiftUI

/// Every color, size and duration of the window. Surfaces are told apart by tone; lines only separate items inside one.
/// Colors follow the appearance of the system. Keycaps are cream in both, a little softer in the dark.
enum Theme {
    static let background = Color(light: 0xF7F3ED, dark: 0x161616)
    static let surface = Color(light: 0xFFFDFA, dark: 0x222225)
    /// A row and the editor open below it.
    static let surfaceOpen = Color(light: 0xFFFBF4, dark: 0x29292B)
    /// Sunken areas inside a surface: fields, lists and segment tracks.
    static let well = Color(light: 0xF2EADD, dark: 0x19191A)
    /// The track of segments that lie directly on the background.
    static let bar = Color(light: 0xECE4D8, dark: 0x222225)
    static let segment = Color(light: 0xFFFDFA, dark: 0x3D3C3D)
    static let raised = Color(light: 0xF2EADD, dark: 0x323234)
    static let raisedHover = Color(light: 0xE9DECC, dark: 0x3C3B3D)
    static let selection = Color(light: 0xFDF0D0, dark: 0x352F25)
    static let hairline = Color(light: 0x2D2D31, dark: 0xF4E8D5, lightOpacity: 0.08, darkOpacity: 0.07)
    static let hover = Color(light: 0x2D2D31, dark: 0xF4E8D5, lightOpacity: 0.03, darkOpacity: 0.035)
    static let button = Color(light: 0x2D2D31, dark: 0xF4E8D5, lightOpacity: 0.07, darkOpacity: 0.09)
    static let buttonHover = Color(light: 0x2D2D31, dark: 0xF4E8D5, lightOpacity: 0.12, darkOpacity: 0.14)
    static let shadow = Color(light: 0x5A3A10, dark: 0x000000, lightOpacity: 0.22, darkOpacity: 0.4)

    static let text = Color(light: 0x2D2D31, dark: 0xF4E8D5)
    static let textDim = Color(light: 0x686057, dark: 0xB5AA9A)
    /// Only for shapes, because it is too close to the surfaces to read.
    static let faint = Color(light: 0xFFFDFA, dark: 0x8A8175)

    /// Kept for the primary action and the selection. Too light to read or to draw thin lines with on cream.
    static let accent = Color(light: 0xF6B61A, dark: 0xFFC83D)
    static let accentLight = Color(light: 0xFFC93F, dark: 0xFFD666)
    static let accentMark = Color(light: 0xE26F12, dark: 0xFFC83D)
    static let accentText = Color(light: 0x8F4406, dark: 0xFFC83D)
    static let accentTint = Color(light: 0xFCE5AE, dark: 0x43371A)
    static let onAccent = Color(light: 0x2D2D31, dark: 0x2D2410)
    static let warning = Color(light: 0xA24705, dark: 0xFFA340)
    static let warningTint = Color(light: 0xFCEBD0, dark: 0x31271A)
    static let danger = Color(light: 0xB3261E, dark: 0xFF8172)
    static let dangerTint = Color(light: 0xFBE3DD, dark: 0x3A201D)
    static let ok = Color(light: 0x2F8A55, dark: 0x6CC98F)
    static let switchOn = Color(light: 0x8C8073, dark: 0x6E665B)
    static let switchOff = Color(light: 0xDDD4C6, dark: 0x38373A)
    static let switchKnob = Color(light: 0xFFFDFA, dark: 0xF4E8D5)

    /// Light from above on raised things.
    static let highlight = LinearGradient(
        colors: [.white.opacity(0.35), .white.opacity(0.05)], startPoint: .top, endPoint: .bottom
    )

    enum Key {
        static let face = [Color(light: 0xFFF6E3, dark: 0xFBEED6), Color(light: 0xF8E8C8, dark: 0xEFDDBA)]
        static let side = [Color(hex: 0xEBD3A6), Color(hex: 0xC2965A)]
        static let pressedFace = [Color(hex: 0xFFC83D), Color(hex: 0xF6B61A)]
        static let pressedSide = [Color(hex: 0xE59A1C), Color(hex: 0xC4700F)]
        static let legend = Color(hex: 0x2D2D31)
        /// The orange of the logo, darkened until it can be read on cream.
        static let brandLegend = Color(hex: 0x9E4105)
    }

    enum Pasta {
        static let body = [Color(hex: 0xFFD157), Color(hex: 0xF39A14)]
        static let rim = Color(hex: 0xFFDC7D)
        static let hole = Color(hex: 0xB4560C)
    }

    enum Space {
        static let xs: CGFloat = 4
        static let s: CGFloat = 8
        static let m: CGFloat = 12
        static let l: CGFloat = 16
        static let xl: CGFloat = 24
    }

    enum Radius {
        static let small: CGFloat = 8
        static let control: CGFloat = 10
        static let surface: CGFloat = 16
    }

    enum Size {
        static let content: CGFloat = 760
        static let row: CGFloat = 42
        static let rowIcon: CGFloat = 26
        static let control: CGFloat = 32
        static let smallControl: CGFloat = 26
        static let keycap: CGFloat = 24
        /// From here on a keycap is looked at rather than scanned, and gets a colored legend.
        static let largeKeycap: CGFloat = 36
        static let heroKeycap: CGFloat = 52
        static let appIcon: CGFloat = 48
        static let keyWell: CGFloat = 132
        static let editorSidebar: CGFloat = 236
        static let picker: CGFloat = 190
        static let pickerMinimum: CGFloat = 110
        static let pageMargin: CGFloat = 20
        /// Enough for an open editor to be usable.
        static let listMinimum: CGFloat = 200
        static let noticeMinimum: CGFloat = 60
        static let editorBar: CGFloat = 56
        static let scrollFade: CGFloat = 12
    }

    enum Motion {
        /// Hover, press and switches.
        static let quick = Animation.easeOut(duration: 0.12)
        /// A key going down.
        static let press = Animation.spring(response: 0.22, dampingFraction: 0.6)
        /// Things that appear, leave or move.
        static let standard = Animation.timingCurve(0.23, 1, 0.32, 1, duration: standardDuration)
        static let standardDuration = 0.22
    }
}

extension Color {
    fileprivate init(light: UInt32, dark: UInt32, lightOpacity: Double = 1, darkOpacity: Double = 1) {
        let light = NSColor(Color(hex: light).opacity(lightOpacity))
        let dark = NSColor(Color(hex: dark).opacity(darkOpacity))
        self.init(nsColor: NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
        })
    }

    fileprivate init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double(hex >> 16 & 0xFF) / 255,
            green: Double(hex >> 8 & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}

extension View {
    func tone(_ color: Color, radius: CGFloat = Theme.Radius.control) -> some View {
        background(color, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
    }

    /// Animates changes of `value`, unless the user asked for less motion.
    func motion<Value: Equatable>(_ animation: Animation, value: Value) -> some View {
        modifier(MotionModifier(animation: animation, value: value))
    }
}

private struct MotionModifier<Value: Equatable>: ViewModifier {
    let animation: Animation
    let value: Value
    @Environment(\.accessibilityReduceMotion) private var reducesMotion

    func body(content: Content) -> some View {
        content.animation(reducesMotion ? nil : animation, value: value)
    }
}
