import MacNKeysCore
import SwiftUI

/// Both keys side by side, then the details. Keys are picked from a list, because Fn, Caps Lock and media keys cannot be
/// recorded reliably.
struct RemapEditorView: View {
    private enum Side {
        case from
        case to
    }

    @ObservedObject var editor: RemapEditor
    @ObservedObject var model: AppModel
    @ObservedObject var appState: MacNKeysAppState
    @ObservedObject var controller: RemapController
    let isBelowRow: Bool

    @State private var choosing: Side?
    @State private var query = ""

    init(editor: RemapEditor, model: AppModel, isBelowRow: Bool) {
        self.editor = editor
        self.model = model
        self.isBelowRow = isBelowRow
        appState = model.appState
        controller = model.remapController
    }

    var body: some View {
        EditorDrawer(title: title, showsTitle: !isBelowRow) {
            HStack(spacing: Theme.Space.m) {
                RemapKeyWell(
                    label: editor.draft.isSwap ? "First key" : "Key",
                    modifiers: KeyModifier.displayOrder.filter(editor.draft.modifiers.contains).map(\.symbol),
                    key: editor.draft.from,
                    isChoosing: choosing == .from
                ) { toggle(.from) }
                Image(systemName: editor.draft.isSwap ? "arrow.left.arrow.right" : "arrow.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(Theme.textDim)
                    .accessibilityHidden(true)
                RemapKeyWell(label: destinationLabel, key: editor.draft.to, isChoosing: choosing == .to) { toggle(.to) }
            }

            if let choosing {
                keyList(for: choosing)
            }

            VStack(spacing: Theme.Space.s) {
                if !editor.draft.isSwap {
                    option("Held together with") {
                        HStack(spacing: Theme.Space.xs) {
                            ForEach(KeyModifier.displayOrder, id: \.self, content: modifier)
                        }
                    }
                }
                option("Keyboard") { keyboardMenu }
                if editor.draft.canUseMediaLayer, !editor.draft.isSwap {
                    SwitchRow(title: "Replace what the key does as a media key", isOn: $editor.draft.isMediaLayer)
                }
            }

            if editor.draft.isCombo {
                HelpText("The combo acts as the chosen modifier while you hold it. This needs the Accessibility permission.")
            }
            ForEach(editor.issues(in: appState.remaps), id: \.message) { issue in
                ProblemText(message: issue.message, isError: issue.blocksSaving)
            }
        } actions: {
            EditorActions(
                hint: editor.isDirty && editor.draft.remaps().isEmpty ? "Choose both keys." : nil,
                saveTitle: editor.original == nil ? (editor.isNewSwap ? "Create swap" : "Create remap") : "Save changes",
                canSave: editor.canSave(in: appState.remaps) && appState.canEditConfig,
                onDelete: editor.original.map { original in { model.deleteRemaps(ids: [original.id]) } },
                canDelete: appState.canEditConfig,
                onCancel: model.cancelRemapEditor,
                onSave: model.saveRemapEditor
            )
        }
    }

    private func option<Control: View>(_ label: String, @ViewBuilder control: () -> Control) -> some View {
        HStack {
            Text(label).font(Typography.body).foregroundColor(Theme.text)
            Spacer(minLength: Theme.Space.s)
            control()
        }
        .frame(minHeight: Theme.Size.smallControl)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(label)
    }

    private var keyboardMenu: some View {
        Menu {
            Picker("Keyboard", selection: $editor.draft.device) {
                ForEach(keyboards, id: \.self) { selector in
                    Text(name(of: selector)).tag(selector)
                }
            }
            .pickerStyle(.inline)
            .labelsHidden()
        } label: {
            HStack(spacing: Theme.Space.s) {
                Text(name(of: editor.draft.device))
                Image(systemName: "chevron.up.chevron.down").font(.system(size: 8, weight: .bold))
            }
        }
        .menuStyle(.button)
        .menuIndicator(.hidden)
        .buttonStyle(.theme(.secondary, small: true))
        .fixedSize()
        .disabled(editor.draft.isCombo)
    }

    private func toggle(_ side: Side) {
        query = ""
        choosing = choosing == side ? nil : side
    }

    private func keyList(for side: Side) -> some View {
        let keys = side == .from ? editor.draft.sourceKeys : editor.draft.destinationKeys
        return SearchableList(
            prompt: "Search keys…",
            sections: RemapKeySection.sections(of: keys, matching: query).map { section in
                .init(title: section.category.title, items: section.keys.map {
                    .init(id: $0.key.rawValue, title: $0.displayName)
                })
            },
            query: $query,
            focusesOnAppear: true,
            current: (side == .from ? editor.draft.from : editor.draft.to)?.rawValue,
            onChoose: { name in
                switch side {
                case .from: editor.draft.from = RemapKey(rawValue: name)
                case .to: editor.draft.to = RemapKey(rawValue: name)
                }
                choosing = nil
            },
            onCancel: { choosing = nil }
        )
        .id(side)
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
            Keycap(label: modifier.symbol, look: isOn ? .pressed : .normal)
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

private struct RemapKeyWell: View {
    let label: String
    var modifiers: [String] = []
    let key: RemapKey?
    let isChoosing: Bool
    let onClick: () -> Void

    var body: some View {
        Button(action: onClick) {
            VStack(spacing: 10) {
                Text(label).font(Typography.label).foregroundColor(Theme.text)
                Keycaps(
                    parts: modifiers + [key?.displayName ?? " "], height: Theme.Size.largeKeycap, look: key == nil ? .empty : .normal
                )
                Text(key == nil ? "Click to choose" : "Click to change")
                    .font(Typography.caption)
                    .foregroundColor(Theme.textDim)
            }
            .frame(maxWidth: .infinity)
            .frame(height: Theme.Size.keyWell)
            .tone(Theme.well)
            .focusOutline(isChoosing)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(isChoosing ? "Close list for" : "Choose") \(label)")
        .accessibilityValue(key?.displayName ?? "No key chosen yet")
    }
}
