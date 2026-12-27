import SwiftUI

/// Cancel and Save for an editor sheet, asking before unsaved changes are thrown away.
struct EditorFooter: View {
    var hint: String?
    var errorMessage: String?
    let isDirty: Bool
    let canSave: Bool
    /// Off while a key recorder needs Return and Escape.
    var usesKeyboardShortcuts = true
    let onCancel: () -> Void
    let onSave: () -> Void

    @State private var isConfirmingDiscard = false

    var body: some View {
        HStack(spacing: 12) {
            if let errorMessage {
                Label(errorMessage, systemImage: "xmark.octagon.fill")
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            } else if let hint {
                Text(hint)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 0)

            Button("Cancel") {
                if isDirty {
                    isConfirmingDiscard = true
                } else {
                    onCancel()
                }
            }
            .keyboardShortcut(usesKeyboardShortcuts ? .cancelAction : nil)

            Button("Save", action: onSave)
                .keyboardShortcut(usesKeyboardShortcuts ? .defaultAction : nil)
                .disabled(!canSave)
        }
        .font(.callout)
        .padding(16)
        .confirmationDialog("Discard your changes?", isPresented: $isConfirmingDiscard) {
            Button("Discard Changes", role: .destructive, action: onCancel)
            Button("Keep Editing", role: .cancel) {}
        }
    }
}
