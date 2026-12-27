import MackeysCore
import SwiftUI

struct ShortcutEditorView: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var appState: MackeysAppState
    @EnvironmentObject private var apps: AppDirectory
    let request: ShortcutEditorRequest

    @State private var draft: ShortcutDraft
    @StateObject private var recorder: ShortcutRecorderModel
    @State private var isPickingApp = false

    init(request: ShortcutEditorRequest, appState: MackeysAppState) {
        self.request = request
        _draft = State(initialValue: request.draft)
        _recorder = StateObject(
            wrappedValue: ShortcutRecorderModel(keys: request.draft.keys, suspender: appState)
        )
    }

    var body: some View {
        VStack(spacing: 0) {
            Text(request.replacingID == nil ? "New Shortcut" : "Edit Shortcut")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
                .padding(.top, 16)

            Form {
                actionSection
                keysSection
                scopeSection
            }
            .formStyle(.grouped)
            .scrollContentBackground(.hidden)

            Divider()
            EditorFooter(
                hint: isDirty ? draft.problem?.message : nil,
                errorMessage: appState.editErrorMessage,
                isDirty: isDirty,
                canSave: draft.problem == nil && isDirty && appState.canEditConfig,
                usesKeyboardShortcuts: !recorder.recorder.isRecording,
                onCancel: model.closeSheet,
                onSave: save
            )
        }
        .frame(width: 560, height: 600)
        .onChange(of: recorder.recorder.keys) { draft.keys = $0 }
        .onChange(of: isDirty) { model.isDraftDirty = $0 }
        .sheet(isPresented: $isPickingApp) {
            AppPickerView(title: "Open App", allowsMultiple: false, onCancel: { isPickingApp = false }) { chosen in
                draft.bundleID = chosen.first?.bundleID
                isPickingApp = false
            }
            .environmentObject(apps)
        }
    }

    private var isDirty: Bool {
        draft != request.draft
    }

    private var actionSection: some View {
        Section {
            Picker("Action", selection: $draft.category) {
                Text("Open App").tag(ShortcutCategory.apps)
                Text("Window").tag(ShortcutCategory.windows)
                Text("Spotify").tag(ShortcutCategory.spotify)
                Text("Link").tag(ShortcutCategory.links)
                Text("System").tag(ShortcutCategory.system)
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            actionFields
        }
    }

    @ViewBuilder private var actionFields: some View {
        switch draft.category {
        case .apps:
            LabeledContent("App") {
                HStack {
                    if let bundleID = draft.bundleID {
                        AppLabel(bundleID: bundleID)
                    }
                    Button(draft.bundleID == nil ? "Choose App…" : "Change…") { isPickingApp = true }
                }
            }
            Toggle("Hide the app if it is already in front", isOn: $draft.hideIfFrontmost)
        case .windows:
            WindowActionPicker(selection: $draft.windowAction)
            if !appState.isAccessibilityPermissionGranted {
                permissionNote("Window shortcuts need the Accessibility permission.", kind: .accessibility)
            }
        case .spotify:
            Picker("Command", selection: $draft.spotifyAction) {
                ForEach(SpotifyAction.allCases, id: \.self) { Text($0.displayName).tag($0) }
            }
            Text("Works while Spotify is running. macOS asks for permission the first time.")
                .font(.callout)
                .foregroundStyle(.secondary)
        case .links:
            linkFields
        case .system:
            Picker("Command", selection: $draft.systemAction) {
                ForEach(SystemAction.allCases, id: \.self) { Text($0.displayName).tag($0) }
            }
            if draft.systemAction != .screenshotTool {
                Text("Needs the Screen Recording permission. macOS asks for it the first time.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder private var linkFields: some View {
        TextField("Link", text: $draft.url, prompt: Text(verbatim: "https://… or raycast://…"))
        Toggle("Keep the current app in front", isOn: $draft.opensInBackground)
        Text("To run a Raycast command, select it in Raycast, press ⌘K and choose Copy Deeplink. Then paste it here. Raycast asks you to confirm the first time.")
            .font(.callout)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var keysSection: some View {
        Section {
            KeyRecorderField(model: recorder)
            ForEach(conflicts, id: \.message) { conflict in
                Label(conflict.message, systemImage: conflict.isWarning ? "exclamationmark.triangle.fill" : "info.circle")
                    .foregroundStyle(.primary, conflict.isWarning ? .orange : .secondary)
                    .font(.callout)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var scopeSection: some View {
        Section {
            Picker("Works", selection: $draft.scope) {
                Text("Everywhere").tag(ShortcutDraft.Scope.everywhere)
                Text("Only in chosen apps").tag(ShortcutDraft.Scope.selectedApps)
            }

            LabeledContent(draft.scope == .everywhere ? "Except in" : "Apps") {
                AppChips(
                    bundleIDs: $draft.scopeApps,
                    pickerTitle: draft.scope == .everywhere ? "Turn Off Shortcut In" : "Turn On Shortcut In"
                )
            }

            Toggle("Enabled", isOn: $draft.enabled)
        }
    }

    private func permissionNote(_ message: String, kind: PermissionKind) -> some View {
        HStack {
            Label(message, systemImage: "hand.raised.fill")
                .foregroundStyle(.primary, .orange)
                .font(.callout)
            Spacer()
            Button("Allow…") { Task { await model.permissions.request(kind) } }
        }
    }

    private var conflicts: [ConflictText] {
        let id = request.replacingID ?? "\u{0}draft"
        guard let rule = draft.rule(id: id) else {
            return []
        }

        let text = ShortcutText(appName: apps.name(for:))
        return appState.conflicts(for: rule, replacingID: request.replacingID).map {
            ConflictText($0, candidateID: id, text: text)
        }
    }

    private func save() {
        guard let action = draft.action else {
            return
        }

        let title = ShortcutText(appName: apps.name(for:)).title(for: action)
        let id = request.replacingID ?? appState.uniqueShortcutID(basedOn: title)
        guard let rule = draft.rule(id: id) else {
            return
        }

        let isSaved = appState.attemptEdit {
            try appState.saveShortcut(rule, replacingID: request.replacingID, original: request.original)
        }
        if isSaved {
            model.selectedShortcuts = [id]
            model.sheet = nil
        }
    }
}
