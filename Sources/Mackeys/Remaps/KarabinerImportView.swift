import MackeysCore
import SwiftUI

/// Shows what an import would do. Nothing is saved until the user confirms.
struct KarabinerImportView: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var appState: MackeysAppState
    @EnvironmentObject private var controller: RemapController

    @State private var plan: RemapImportPlan?
    @State private var errorMessage: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            PaneHeader(
                title: "Import from Karabiner-Elements",
                subtitle: "Reads Karabiner’s selected profile. Karabiner’s own settings are not changed."
            ) { EmptyView() }
                .padding([.horizontal, .top], 20)

            if let errorMessage {
                EmptyState(
                    symbolName: "doc.questionmark",
                    title: "Nothing to Import",
                    message: errorMessage
                ) { EmptyView() }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let plan {
                preview(plan)
            } else {
                Spacer()
            }

            Divider()
            footer
        }
        .frame(width: 580, height: 560)
        .onAppear(perform: load)
    }

    private func preview(_ plan: RemapImportPlan) -> some View {
        Form {
            section("Will Be Added", plan.added, emptyText: "Everything Mackeys supports is already here.")
            if !plan.conflicting.isEmpty {
                section("Skipped, Because You Already Remap These Keys", plan.conflicting)
            }
            if !plan.alreadyPresent.isEmpty {
                section("Already in Mackeys", plan.alreadyPresent)
            }
            if !plan.unsupported.isEmpty {
                Section("Not Supported") {
                    ForEach(Array(plan.unsupported.enumerated()), id: \.offset) { _, item in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.location).font(.callout.monospaced())
                            Text(item.reason).foregroundStyle(.secondary)
                        }
                    }
                }
            }
            if !plan.notes.isEmpty {
                Section("Notes") {
                    ForEach(plan.notes, id: \.self) { note in
                        Text(note).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
    }

    private func section(_ title: String, _ remaps: [KeyRemap], emptyText: String = "") -> some View {
        Section("\(title) (\(remaps.count))") {
            if remaps.isEmpty {
                Text(emptyText).foregroundStyle(.secondary)
            }
            ForEach(remaps) { remap in
                LabeledContent(RemapText.sentence(remap)) {
                    Text(remap.enabled ? remap.device.displayName : "\(remap.device.displayName), off")
                }
            }
        }
    }

    private var footer: some View {
        HStack {
            if let message = appState.editErrorMessage {
                Label(message, systemImage: "xmark.octagon.fill").foregroundStyle(.red)
            } else if controller.isKarabinerRunning {
                Text("Imported remaps start once Karabiner-Elements has quit.").foregroundStyle(.secondary)
            }
            Spacer()
            Button("Cancel", action: model.closeSheet)
                .keyboardShortcut(.cancelAction)
            Button(importTitle, action: importRemaps)
                .keyboardShortcut(.defaultAction)
                .disabled(plan?.added.isEmpty != false || !appState.canEditConfig)
        }
        .font(.callout)
        .padding(16)
    }

    private var importTitle: String {
        let count = plan?.added.count ?? 0
        return count == 1 ? "Import 1 Remap" : "Import \(count) Remaps"
    }

    private func load() {
        do {
            plan = RemapImportPlan(
                result: try KarabinerImporter().importRemaps(from: model.readKarabinerConfig()),
                existing: appState.remaps,
                devices: controller.deviceStates.map(\.device)
            )
        } catch let error as KarabinerImportError {
            errorMessage = error.localizedDescription
        } catch {
            errorMessage = "No readable Karabiner-Elements configuration was found. \(error.localizedDescription)"
        }
    }

    private func importRemaps() {
        guard let plan else {
            return
        }

        if appState.attemptEdit({ try appState.addRemaps(plan.added, undoManager: model.undoManager) }) {
            model.sheet = nil
        } else {
            // The config was probably reloaded, so what counts as new may have changed.
            load()
        }
    }
}
