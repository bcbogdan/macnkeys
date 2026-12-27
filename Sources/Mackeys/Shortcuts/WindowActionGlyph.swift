import MackeysCore
import SwiftUI

/// A small screen showing where the window ends up, or a symbol for actions without a fixed place.
struct WindowActionGlyph: View {
    private static let screen = CGRect(x: 0, y: 0, width: 200, height: 140)
    let action: WindowAction

    var body: some View {
        if let frame = WindowFrameCalculator.frame(for: action, visibleFrame: Self.screen) {
            GeometryReader { geometry in
                let area = geometry.size
                RoundedRectangle(cornerRadius: 1)
                    .fill(.tint)
                    .frame(
                        width: area.width * frame.width / Self.screen.width,
                        height: area.height * frame.height / Self.screen.height
                    )
                    .offset(
                        x: area.width * frame.minX / Self.screen.width,
                        y: area.height * (Self.screen.height - frame.maxY) / Self.screen.height
                    )
            }
            .padding(2)
            .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(.secondary))
            .aspectRatio(Self.screen.width / Self.screen.height, contentMode: .fit)
        } else {
            Image(systemName: symbolName).foregroundStyle(.secondary)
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
