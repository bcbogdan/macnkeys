import AppKit
import SwiftUI

/// `searchable` needs a SwiftUI-managed toolbar, which an `NSHostingView` only gets on macOS 14.
struct SearchField: NSViewRepresentable {
    @Binding var text: String
    let prompt: String
    /// Moves the focus here whenever it increases.
    var focusRequests = 0

    func makeNSView(context: Context) -> NSSearchField {
        let field = NSSearchField()
        field.delegate = context.coordinator
        field.placeholderString = prompt
        field.setAccessibilityLabel(prompt)
        context.coordinator.handledFocusRequests = focusRequests
        return field
    }

    func updateNSView(_ field: NSSearchField, context: Context) {
        context.coordinator.text = $text
        if field.stringValue != text {
            field.stringValue = text
        }

        if context.coordinator.handledFocusRequests != focusRequests {
            context.coordinator.handledFocusRequests = focusRequests
            DispatchQueue.main.async { field.window?.makeFirstResponder(field) }
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(text: $text)
    }

    final class Coordinator: NSObject, NSSearchFieldDelegate {
        var text: Binding<String>
        var handledFocusRequests = 0

        init(text: Binding<String>) {
            self.text = text
        }

        func controlTextDidChange(_ notification: Notification) {
            if let field = notification.object as? NSSearchField {
                text.wrappedValue = field.stringValue
            }
        }
    }
}
