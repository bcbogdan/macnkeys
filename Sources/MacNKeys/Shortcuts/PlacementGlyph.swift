import MacNKeysCore
import SwiftUI

/// A small screen showing where the window ends up, or a symbol for actions without a fixed place.
struct PlacementGlyph: View {
    private static let size = CGSize(width: 31, height: 26)
    private static let screen = CGRect(x: 0, y: 0, width: 26, height: 21)
    let action: WindowAction
    let isSelected: Bool

    var body: some View {
        if let frame = WindowFrameCalculator.frame(for: action, visibleFrame: Self.screen) {
            RoundedRectangle(cornerRadius: 2.5)
                .strokeBorder(Theme.keycapTop, lineWidth: 1.5)
                .overlay(alignment: .topLeading) {
                    RoundedRectangle(cornerRadius: 1.3)
                        .fill(isSelected ? Theme.accent : Theme.faint)
                        .frame(width: frame.width, height: frame.height)
                        .offset(x: 2.5 + frame.minX, y: 2.5 + Self.screen.height - frame.maxY)
                }
                .frame(width: Self.size.width, height: Self.size.height)
        } else {
            Image(systemName: symbolName).font(.system(size: 15, weight: .medium))
        }
    }

    private var symbolName: String {
        switch action {
        case .minimize: return "minus.square"
        case .toggleFullscreen: return "arrow.up.left.and.arrow.down.right"
        case .nextDisplay: return "arrow.right.square"
        case .previousDisplay: return "arrow.left.square"
        default: return "arrow.uturn.backward"
        }
    }
}
