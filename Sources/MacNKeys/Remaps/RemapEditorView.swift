import MacNKeysCore
import SwiftUI

struct RemapEditorView: View {
    @ObservedObject var editor: RemapEditor
    @ObservedObject var model: AppModel
    @ObservedObject var appState: MacNKeysAppState
    @ObservedObject var controller: RemapController

    init(editor: RemapEditor, model: AppModel) {
        self.editor = editor
        self.model = model
        appState = model.appState
        controller = model.remapController
    }

    var body: some View {
        Panel(title: title) {
            RemapKeyField(
                label: editor.draft.isSwap ? "First key" : "Key",
                selection: $editor.draft.from,
                keys: editor.draft.sourceKeys
            )

            if !editor.draft.isSwap {
                Field(label: "Held together with (optional)") {
                    HStack(spacing: 5) {
                        ForEach(KeyModifier.displayOrder, id: \.self, content: modifier)
                    }
                }
            }

            RemapKeyField(label: destinationLabel, selection: $editor.draft.to, keys: editor.draft.destinationKeys)
            if editor.draft.isCombo {
                HelpText("The combo acts as the chosen modifier while you hold it. This needs the Accessibility permission.")
            }

            Field(label: "Keyboard") {
                Menu {
                    Picker("Keyboard", selection: $editor.draft.device) {
                        ForEach(keyboards, id: \.self) { selector in
                            Text(name(of: selector)).tag(selector)
                        }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                } label: {
                    HStack(spacing: 8) {
                        Text(name(of: editor.draft.device))
                        Image(systemName: "chevron.up.chevron.down").font(.system(size: 9, weight: .bold))
                    }
                }
                .menuStyle(.button)
                .menuIndicator(.hidden)
                .buttonStyle(.theme(.secondary, small: true))
                .fixedSize()
                .disabled(editor.draft.isCombo)
            }

            if editor.draft.canUseMediaLayer, !editor.draft.isSwap {
                SwitchRow(title: "Replace what the key does as a media key", isOn: $editor.draft.isMediaLayer)
            }

            ForEach(editor.issues(in: appState.remaps), id: \.message) { issue in
                ProblemText(message: issue.message, isError: issue.blocksSaving)
            }

            PanelActions(
                hint: editor.isDirty && editor.draft.remaps().isEmpty ? "Choose both keys." : nil,
                saveTitle: editor.original == nil ? (editor.isNewSwap ? "Create swap" : "Create remap") : "Save changes",
                canSave: editor.canSave(in: appState.remaps) && appState.canEditConfig,
                onCancel: model.cancelRemapEditor,
                onSave: model.saveRemapEditor
            )
        }
    }

    private var title: String {
        guard editor.original == nil else {
            return "Edit remap"
        }

        return editor.isNewSwap ? "Swap two keys" : "New remap"
    }

    private var destinationLabel: String {
        if editor.draft.isSwap {
            return "Second key"
        }

        return editor.draft.isCombo ? "Acts as, while held" : "Becomes"
    }

    private func modifier(_ modifier: KeyModifier) -> some View {
        let isOn = editor.draft.modifiers.contains(modifier)
        return Button {
            editor.draft.modifiers.formSymmetricDifference([modifier])
        } label: {
            Keycap(label: modifier.symbol, isOn: isOn)
        }
        .buttonStyle(.plain)
        .help(modifier.displayName)
        .accessibilityLabel(modifier.displayName)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private func name(of keyboard: RemapDeviceSelector) -> String {
        keyboard.displayName(among: controller.deviceStates.map(\.device))
    }

    /// All keyboards, connected ones, then others that remaps already use.
    private var keyboards: [RemapDeviceSelector] {
        let known = [.all, .builtIn] + controller.deviceStates.map(\.device.selector)
            + appState.remaps.map(\.device) + [editor.draft.device]
        var seen = Set<RemapDeviceSelector>()
        return known.filter { seen.insert($0).inserted }
    }
}

/// Keys are picked from a list, because Fn, Caps Lock and media keys cannot be recorded reliably.
private struct RemapKeyField: View {
    let label: String
    @Binding var selection: RemapKey?
    let keys: [RemapKeyDefinition]

    @State private var isChoosing = false
    @State private var query = ""

    var body: some View {
        Field(label: label) {
            HStack(spacing: 10) {
                if let selection {
                    Keycap(label: selection.displayName)
                } else {
                    Text("No key chosen yet").font(.system(size: 12.5)).foregroundColor(Theme.textDim)
                }
                Spacer(minLength: 0)
                Button(isChoosing ? "Done" : selection == nil ? "Choose…" : "Change…") { isChoosing.toggle() }
                    .buttonStyle(.theme(.secondary, small: true))
                    .accessibilityLabel("\(isChoosing ? "Close list for" : "Choose") \(label)")
            }
            .padding(.horizontal, 12)
            .frame(height: 44)
            .card(Theme.raised, radius: Theme.controlRadius)

            if isChoosing {
                SearchableList(
                    prompt: "Search keys…",
                    sections: RemapKeySection.sections(of: keys, matching: query).map { section in
                        .init(title: section.category.title, items: section.keys.map {
                            .init(id: $0.key.rawValue, title: $0.displayName)
                        })
                    },
                    query: $query,
                    focusesOnAppear: true,
                    current: selection?.rawValue,
                    onChoose: { name in
                        selection = RemapKey(rawValue: name)
                        close()
                    },
                    onCancel: close
                )
            }
        }
    }

    private func close() {
        isChoosing = false
        query = ""
    }
}
