import MacNKeysCore
import SwiftUI

struct CategoryIcon: View {
    let category: ShortcutCategory
    var size: CGFloat = 13

    var body: some View {
        glyph
            .foregroundColor(category.color)
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }

    @ViewBuilder private var glyph: some View {
        switch category {
        case .apps: AppGlyph().stroke(style: stroke)
        case .windows: WindowGlyph().stroke(style: stroke)
        case .spotify: symbol("music.note")
        case .links: symbol("link")
        case .system: symbol("camera")
        }
    }

    private var stroke: StrokeStyle {
        StrokeStyle(lineWidth: size / 12, lineCap: .round, lineJoin: .round)
    }

    private func symbol(_ name: String) -> some View {
        Image(systemName: name).font(.system(size: size * 0.85, weight: .semibold))
    }
}

extension ShortcutCategory {
    var color: Color {
        switch self {
        case .apps: return Theme.apps
        case .windows: return Theme.window
        case .spotify: return Theme.spotify
        case .links: return Theme.links
        case .system: return Theme.system
        }
    }
}

/// Drawn on the design's 24-point grid.
private struct AppGlyph: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path(roundedRect: CGRect(x: 4, y: 4, width: 16, height: 16), cornerRadius: 3)
        path.addEllipse(in: CGRect(x: 9.5, y: 9.5, width: 5, height: 5))
        return path.applying(CGAffineTransform(scaleX: rect.width / 24, y: rect.height / 24))
    }
}

private struct WindowGlyph: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path(roundedRect: CGRect(x: 3, y: 4, width: 18, height: 16), cornerRadius: 2)
        path.move(to: CGPoint(x: 3, y: 9))
        path.addLine(to: CGPoint(x: 21, y: 9))
        return path.applying(CGAffineTransform(scaleX: rect.width / 24, y: rect.height / 24))
    }
}
