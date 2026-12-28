import MacNKeysCore
import SwiftUI

/// Shows what an import would do. Nothing is saved until the user confirms.
struct RemapImportView: View {
    let remapImport: RemapImport
    @ObservedObject var model: AppModel

    var body: some View {
        Panel(title: "Import from Karabiner-Elements") {
            ScrollArea(fade: Theme.surface) {
                VStack(alignment: .leading, spacing: Theme.Space.l) {
                    HelpText("Reads the profile selected in Karabiner. Karabiner’s own settings are not changed.")

                    switch remapImport {
                    case .failed(let message): ProblemText(message: message, isError: true)
                    case .plan(let plan): preview(plan)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            EditorActions(
                hint: model.remapController.isKarabinerRunning
                    ? "Imported remaps start once Karabiner-Elements has quit." : nil,
                saveTitle: count == 1 ? "Import 1 remap" : "Import \(count) remaps",
                canSave: count > 0 && model.appState.canEditConfig,
                onCancel: model.cancelRemapImport,
                onSave: model.confirmRemapImport
            )
        }
    }

    private var count: Int {
        remapImport.added.count
    }

    @ViewBuilder
    private func preview(_ plan: RemapImportPlan) -> some View {
        if plan.added.isEmpty {
            HelpText("Everything Mac n Keys supports is already here.")
        }
        remaps("Will be added", plan.added)
        remaps("Skipped, because you already remap these keys", plan.conflicting)
        remaps("Already in Mac n Keys", plan.alreadyPresent)

        if !plan.unsupported.isEmpty {
            Field(label: "Not supported", value: String(plan.unsupported.count)) {
                ForEach(Array(plan.unsupported.enumerated()), id: \.offset) { _, item in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.location).font(Typography.code).foregroundColor(Theme.text)
                        HelpText(item.reason)
                    }
                }
            }
        }
        if !plan.notes.isEmpty {
            Field(label: "Notes") {
                ForEach(plan.notes, id: \.self) { HelpText($0) }
            }
        }
    }

    @ViewBuilder
    private func remaps(_ title: String, _ remaps: [KeyRemap]) -> some View {
        if !remaps.isEmpty {
            Field(label: title, value: String(remaps.count)) {
                VStack(spacing: 0) {
                    ForEach(remaps) { remap in
                        HStack {
                            Text(RemapText.sentence(remap)).foregroundColor(Theme.text)
                            Spacer()
                            Text(remap.enabled ? remap.device.displayName : "\(remap.device.displayName), off")
                                .foregroundColor(Theme.textDim)
                        }
                        .font(Typography.caption)
                        .padding(.horizontal, Theme.Space.m)
                        .frame(minHeight: 28)
                    }
                }
                .padding(.vertical, Theme.Space.xs)
                .tone(Theme.well)
            }
        }
    }
}
