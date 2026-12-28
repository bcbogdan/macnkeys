import AppKit
import SwiftUI

struct SearchBox: View {
    let prompt: String
    @Binding var text: String
    var fill = Theme.surface
    var outlinesFocus = true
    var focusesOnAppear = false
    /// Moves the focus here whenever it increases.
    var focusRequests = 0
    /// Up and Down, as -1 and 1.
    var onMove: (Int) -> Void = { _ in }
    var onSubmit: () -> Void = {}
    /// Escape while the field is already empty.
    var onCancel: () -> Void = {}

    @State private var isFocused = false

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(Theme.textDim)
                .accessibilityHidden(true)
            QueryField(
                prompt: prompt, text: $text, isFocused: $isFocused, focusesOnAppear: focusesOnAppear,
                focusRequests: focusRequests, onMove: onMove, onSubmit: onSubmit, onCancel: onCancel
            )
            if !text.isEmpty {
                Button { text = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundColor(Theme.textDim)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.horizontal, 10)
        .frame(height: Theme.Size.control)
        .tone(fill)
        .focusOutline(isFocused && outlinesFocus)
    }
}

extension View {
    func focusOutline(_ isFocused: Bool) -> some View {
        overlay {
            RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous)
                .strokeBorder(Theme.accentMark.opacity(isFocused ? 0.7 : 0))
        }
        .motion(Theme.Motion.quick, value: isFocused)
    }
}

/// An AppKit text field, because SwiftUI offers no hook for the arrow keys and Escape on macOS 13.
private struct QueryField: NSViewRepresentable {
    let prompt: String
    @Binding var text: String
    @Binding var isFocused: Bool
    let focusesOnAppear: Bool
    let focusRequests: Int
    let onMove: (Int) -> Void
    let onSubmit: () -> Void
    let onCancel: () -> Void

    func makeNSView(context: Context) -> QueryTextField {
        let field = QueryTextField()
        field.delegate = context.coordinator
        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.usesSingleLineMode = true
        field.cell?.isScrollable = true
        field.font = Typography.field
        field.textColor = NSColor(Theme.text)
        field.placeholderAttributedString = NSAttributedString(string: prompt, attributes: [
            .font: Typography.field, .foregroundColor: NSColor(Theme.textDim)
        ])
        field.setAccessibilityLabel(prompt)
        field.focusesOnAppear = focusesOnAppear
        field.setContentHuggingPriority(.defaultLow, for: .horizontal)
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        context.coordinator.handledFocusRequests = focusRequests
        return field
    }

    func updateNSView(_ field: QueryTextField, context: Context) {
        context.coordinator.parent = self
        field.onFocus = { [coordinator = context.coordinator] in coordinator.parent.isFocused = true }
        if field.stringValue != text {
            field.stringValue = text
        }

        if context.coordinator.handledFocusRequests != focusRequests {
            context.coordinator.handledFocusRequests = focusRequests
            DispatchQueue.main.async { field.window?.makeFirstResponder(field) }
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    final class Coordinator: NSObject, NSTextFieldDelegate {
        var parent: QueryField
        var handledFocusRequests = 0

        init(parent: QueryField) {
            self.parent = parent
        }

        func controlTextDidChange(_ notification: Notification) {
            if let field = notification.object as? NSTextField {
                parent.text = field.stringValue
            }
        }

        func controlTextDidEndEditing(_ notification: Notification) {
            parent.isFocused = false
        }

        func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
            switch selector {
            case #selector(NSResponder.moveDown(_:)): parent.onMove(1)
            case #selector(NSResponder.moveUp(_:)): parent.onMove(-1)
            case #selector(NSResponder.insertNewline(_:)): parent.onSubmit()
            case #selector(NSResponder.cancelOperation(_:)):
                if parent.text.isEmpty {
                    parent.onCancel()
                } else {
                    parent.text = ""
                }
            default: return false
            }
            return true
        }
    }
}

/// Handles Return, Escape and the arrow keys itself, which `MainWindow` recognizes by this type.
final class QueryTextField: NSTextField {
    var focusesOnAppear = false
    var onFocus: () -> Void = {}

    override func becomeFirstResponder() -> Bool {
        let isFirstResponder = super.becomeFirstResponder()
        if isFirstResponder {
            // SwiftUI may be updating views right now, when state must not change.
            DispatchQueue.main.async { [weak self] in
                if self?.currentEditor() != nil {
                    self?.onFocus()
                }
            }
        }
        return isFirstResponder
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if focusesOnAppear, window != nil {
            DispatchQueue.main.async { [weak self] in self?.window?.makeFirstResponder(self) }
        }
    }
}
