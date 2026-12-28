import MacNKeysCore
import SwiftUI

/// A small screen showing where the window ends up, or a symbol for actions without a fixed place.
/// Drawn in the current foreground color.
struct PlacementGlyph: View {
    private static let inset: CGFloat = 2.5
    let action: WindowAction
    var size = CGSize(width: 27, height: 20)

    var body: some View {
        if let frame = WindowFrameCalculator.frame(for: action, visibleFrame: screen) {
            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .strokeBorder(lineWidth: 1)
                .opacity(0.6)
                .overlay(alignment: .topLeading) {
                    RoundedRectangle(cornerRadius: 1)
                        .frame(width: frame.width, height: frame.height)
                        .offset(x: Self.inset + frame.minX, y: Self.inset + screen.height - frame.maxY)
                }
                .frame(width: size.width, height: size.height)
        } else {
            Image(systemName: symbolName).font(.system(size: size.height * 0.65, weight: .medium))
        }
    }

    private var screen: CGRect {
        CGRect(x: 0, y: 0, width: size.width - 2 * Self.inset, height: size.height - 2 * Self.inset)
    }

    private var symbolName: String {
        switch action {
        case .minimize: return "minus"
        case .toggleFullscreen: return "arrow.up.left.and.arrow.down.right"
        case .nextDisplay: return "arrow.right.to.line"
        case .previousDisplay: return "arrow.left.to.line"
        default: return "arrow.uturn.backward"
        }
    }
}
