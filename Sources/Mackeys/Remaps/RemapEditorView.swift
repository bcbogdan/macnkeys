import MackeysCore
import SwiftUI

struct RemapEditorView: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var appState: MackeysAppState
    @EnvironmentObject private var controller: RemapController
    let request: RemapEditorRequest

    @State private var draft: RemapDraft

    init(request: RemapEditorRequest) {
        self.request = request
        _draft = State(initialValue: request.draft)
    }

    var body: some View {
        let issues = draft.newIssues(in: appState.remaps, replacingID: request.replacingID)

        VStack(spacing: 0) {
            Text(title)
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
                .padding(.top, 16)

            Form {
                keysSection
                optionsSection
                issuesSection(issues)
            }
            .formStyle(.grouped)
            .scrollContentBackground(.hidden)

            Divider()
            EditorFooter(
                hint: isDirty && draft.remaps().isEmpty ? "Choose both keys." : nil,
                errorMessage: appState.editErrorMessage,
                isDirty: isDirty,
                canSave: isDirty && !draft.remaps().isEmpty && !issues.contains(where: \.blocksSaving)
                    && appState.canEditConfig,
                onCancel: model.closeSheet,
                onSave: save
            )
        }
        .frame(width: 520, height: 470)
        .onChange(of: isDirty) { model.isDraftDirty = $0 }
    }

    private var title: String {
        guard request.replacingID == nil else {
            return "Edit Remap"
        }

        return request.draft.isSwap ? "Swap Two Keys" : "New Remap"
    }

    private var isDirty: Bool {
        draft != request.draft
    }

    private var keysSection: some View {
        Section {
            LabeledContent(draft.isSwap ? "First key" : "Key") {
                RemapKeyPicker(selection: $draft.from, keys: draft.sourceKeys, label: "Key")
            }

            if !draft.isSwap {
                LabeledContent("Held together with") {
                    HStack(spacing: 4) {
                        ForEach(KeyModifier.displayOrder, id: \.self, content: modifierToggle)
                    }
                }
            }

            LabeledContent(destinationLabel) {
                RemapKeyPicker(selection: $draft.to, keys: draft.destinationKeys, label: destinationLabel)
            }
        } footer: {
            if draft.isCombo {
                Text("The combo acts as the chosen modifier while you hold it. This needs the Accessibility permission.")
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private var destinationLabel: String {
        if draft.isSwap {
            return "Second key"
        }

        return draft.isCombo ? "Acts as, while held" : "Becomes"
    }

    private func modifierToggle(_ modifier: KeyModifier) -> some View {
        Toggle(modifier.symbol, isOn: Binding(
            get: { draft.modifiers.contains(modifier) },
            set: { isOn in
                if isOn {
                    draft.modifiers.insert(modifier)
                } else {
                    draft.modifiers.remove(modifier)
                }
            }
        ))
        .toggleStyle(.button)
        .help(modifier.displayName)
        .accessibilityLabel(modifier.displayName)
    }

    private var optionsSection: some View {
        Section {
            Picker("Keyboard", selection: $draft.device) {
                ForEach(keyboards, id: \.self) { selector in
                    Text(selector.displayName(among: controller.deviceStates.map(\.device))).tag(selector)
                }
            }
            .disabled(draft.isCombo)

            if draft.canUseMediaLayer, !draft.isSwap {
                Toggle("Replace what the key does as a media key", isOn: $draft.isMediaLayer)
            }
            Toggle("Enabled", isOn: $draft.enabled)
        }
    }

    @ViewBuilder
    private func issuesSection(_ issues: [RemapDraftIssue]) -> some View {
        if !issues.isEmpty {
            Section {
                ForEach(issues, id: \.message) { issue in
                    Label(
                        issue.message,
                        systemImage: issue.blocksSaving ? "xmark.octagon.fill" : "exclamationmark.triangle.fill"
                    )
                    .foregroundStyle(.primary, issue.blocksSaving ? .red : .orange)
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    /// All keyboards, connected ones, then others that remaps already use.
    private var keyboards: [RemapDeviceSelector] {
        let known = [.all, .builtIn] + controller.deviceStates.map(\.device.selector)
            + appState.remaps.map(\.device) + [draft.device]
        var seen = Set<RemapDeviceSelector>()
        return known.filter { seen.insert($0).inserted }
    }

    private func save() {
        let remaps = draft.remaps(id: request.replacingID)
        let isSaved = appState.attemptEdit {
            if let id = request.replacingID, let remap = remaps.first {
                try appState.saveRemap(remap, replacingID: id, original: request.original)
            } else {
                try appState.addRemaps(remaps, undoManager: model.undoManager)
            }
        }

        if isSaved {
            model.sheet = nil
        }
    }
}
