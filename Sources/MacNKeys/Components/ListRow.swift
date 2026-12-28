import AppKit
import SwiftUI

/// The one surface that all rows of a list share.
struct ListSurface<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        VStack(spacing: 0) { content }
            .frame(maxWidth: .infinity)
            .background(Theme.surface)
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.surface, style: .continuous))
    }
}

struct Hairline: View {
    var body: some View {
        Theme.hairline.frame(height: 1)
    }
}

/// A row only holds values and closures: it must never depend on the environment for its data.
struct ListRow<Content: View, Accessory: View>: View {
    private enum Focus {
        case edit
        case delete
    }

    struct Actions {
        let name: String
        let onEdit: () -> Void
        let onDelete: () -> Void
    }

    var isFirst = false
    var isSelected = false
    /// Selected without any other row, so that its buttons are unambiguous.
    var isOnlySelection = false
    /// Its editor is open below it.
    var isOpen = false
    /// Shown while the pointer, a selection of only this row or the keyboard focus is here.
    var actions: Actions?
    var problems: [RowProblem] = []
    /// Where the text starts, which problems and separators line up with.
    var textInset = Theme.Size.rowIcon + Theme.Space.m
    let onClick: (NSEvent.ModifierFlags) -> Void
    var onDoubleClick: () -> Void = {}
    @ViewBuilder var content: Content
    @ViewBuilder var accessory: Accessory

    @State private var isHovered = false
    @FocusState private var focus: Focus?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: Theme.Space.m) {
                HStack(spacing: Theme.Space.m) { content }
                    .frame(maxWidth: .infinity, alignment: .leading)
                if let actions, !isOpen {
                    buttons(actions)
                }
                accessory
            }
            .frame(minHeight: Theme.Size.row)
            if !problems.isEmpty {
                VStack(alignment: .leading, spacing: Theme.Space.xs) {
                    ForEach(problems, id: \.message) { ProblemText(message: $0.message, isError: $0.isError) }
                }
                .padding(.bottom, 10)
                .padding(.leading, textInset)
            }
        }
        .padding(.horizontal, 14)
        .background(background)
        .overlay(alignment: .top) {
            if !isFirst {
                Hairline().padding(.leading, 14 + textInset)
            }
        }
        .overlay(alignment: .leading) {
            if isSelected, !isOpen {
                Theme.accentMark.frame(width: 3)
            }
        }
        .contentShape(Rectangle())
        .onHover { isHovered = $0 }
        .motion(Theme.Motion.quick, value: isHovered)
        .gesture(TapGesture(count: 2).onEnded(onDoubleClick))
        .simultaneousGesture(TapGesture().onEnded {
            // The arrow keys and Delete belong to the text field until it loses the focus.
            NSApp.keyWindow?.makeFirstResponder(nil)
            onClick(NSEvent.modifierFlags)
        })
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func buttons(_ actions: Actions) -> some View {
        let isVisible = isHovered || isOnlySelection || focus != nil
        return HStack(spacing: 0) {
            Button(action: actions.onEdit) { Image(systemName: "square.and.pencil") }
                .buttonStyle(.theme(.ghost, small: true, isVisible: isVisible))
                .focused($focus, equals: .edit)
                .help("Edit")
                .accessibilityLabel("Edit \(actions.name)")
            Button(action: actions.onDelete) { Image(systemName: "trash") }
                .buttonStyle(.theme(.destructive, small: true, isVisible: isVisible))
                .focused($focus, equals: .delete)
                .help("Delete")
                .accessibilityLabel("Delete \(actions.name)")
        }
    }

    private var background: Color {
        if isOpen {
            return Theme.surfaceOpen
        }
        if isSelected {
            return Theme.selection
        }
        return isHovered ? Theme.hover : .clear
    }
}

struct RowProblem: Equatable {
    let message: String
    var isError = false
}

/// The name, then on the same line whatever is special about it.
struct RowTitle: View {
    let title: String
    var note: String?
    var isDimmed = false

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Theme.Space.s) {
            Text(title)
                .font(Typography.body)
                .foregroundColor(isDimmed ? Theme.textDim : Theme.text)
                .layoutPriority(1)
                .help(title)
            if let note {
                Text(note).font(Typography.caption).foregroundColor(Theme.textDim).help(note)
            }
        }
        .lineLimit(1)
    }
}

struct RowSwitch: View {
    let name: String
    let isOn: Bool
    let onToggle: (Bool) -> Void

    var body: some View {
        Toggle("\(name) enabled", isOn: Binding(get: { isOn }, set: onToggle)).toggleStyle(SwitchStyle())
    }
}
