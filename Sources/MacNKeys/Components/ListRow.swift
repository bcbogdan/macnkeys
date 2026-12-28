import AppKit
import SwiftUI

/// A card in a list. It only holds values and closures: a row must never depend on the environment for its data.
struct ListRow<Content: View, Actions: View>: View {
    var isSelected = false
    var isDimmed = false
    let onClick: (NSEvent.ModifierFlags) -> Void
    var onDoubleClick: () -> Void = {}
    @ViewBuilder var content: Content
    @ViewBuilder var actions: Actions

    var body: some View {
        HStack(spacing: 14) {
            HStack(spacing: 14) { content }
                .frame(maxWidth: .infinity, alignment: .leading)
                .opacity(isDimmed ? 0.55 : 1)
            HStack(spacing: 2) { actions }
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 14)
        .frame(minHeight: 64)
        .background { background.opacity(isDimmed && !isSelected ? 0.55 : 1) }
        .contentShape(Rectangle())
        .gesture(TapGesture(count: 2).onEnded(onDoubleClick))
        .simultaneousGesture(TapGesture().onEnded {
            // The arrow keys and Delete belong to the text field until it loses the focus.
            NSApp.keyWindow?.makeFirstResponder(nil)
            onClick(NSEvent.modifierFlags)
        })
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var background: some View {
        Color.clear.card(isSelected ? Theme.raised : Theme.panel, border: isSelected ? Theme.accent : Theme.border)
    }
}

/// Title and second line of a row. The second line is brighter while dimmed, or it could not be read.
struct RowText<Icon: View>: View {
    let title: String
    let detail: String
    var isDimmed = false
    var problems: [RowProblem] = []
    @ViewBuilder var icon: Icon

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(Theme.text)
                .lineLimit(1)
                .help(title)
            RowDetail(detail: detail, isDimmed: isDimmed) { icon }
            ForEach(problems, id: \.message) { problem in
                ProblemText(message: problem.message, isError: problem.isError).padding(.top, 2)
            }
        }
    }
}

struct RowProblem: Equatable {
    let message: String
    var isError = false
}

struct RowDetail<Icon: View>: View {
    let detail: String
    let isDimmed: Bool
    @ViewBuilder var icon: Icon

    var body: some View {
        HStack(spacing: 5) {
            icon
            Text(detail).lineLimit(1).help(detail)
        }
        .font(.system(size: 12))
        .foregroundColor(isDimmed ? Theme.text : Theme.textDim)
    }
}

struct RowActions: View {
    let name: String
    let isOn: Bool
    let onEdit: () -> Void
    let onDelete: () -> Void
    let onToggle: (Bool) -> Void

    var body: some View {
        Button(action: onEdit) {
            PencilGlyph()
                .stroke(style: StrokeStyle(lineWidth: 1.25, lineCap: .round, lineJoin: .round))
                .frame(width: 15, height: 15)
        }
        .buttonStyle(.theme(.ghost))
        .help("Edit")
        .accessibilityLabel("Edit \(name)")

        Button(action: onDelete) {
            Image(systemName: "trash").font(.system(size: 13, weight: .medium))
        }
        .buttonStyle(.theme(.danger))
        .help("Delete")
        .accessibilityLabel("Delete \(name)")

        Toggle("\(name) enabled", isOn: Binding(get: { isOn }, set: onToggle))
            .toggleStyle(SwitchStyle())
            .padding(.leading, 4)
    }
}

/// Drawn on the design's 24-point grid, because the pencil symbol looks like a plain line at this size.
private struct PencilGlyph: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: 12, y: 20))
        path.addLine(to: CGPoint(x: 21, y: 20))
        path.move(to: CGPoint(x: 16.5, y: 3.5))
        path.addArc(
            center: CGPoint(x: 18, y: 5), radius: 2.12,
            startAngle: .degrees(225), endAngle: .degrees(45), clockwise: false
        )
        path.addLine(to: CGPoint(x: 7, y: 19))
        path.addLine(to: CGPoint(x: 3, y: 20))
        path.addLine(to: CGPoint(x: 4, y: 16))
        path.closeSubpath()
        return path.applying(CGAffineTransform(scaleX: rect.width / 24, y: rect.height / 24))
    }
}
