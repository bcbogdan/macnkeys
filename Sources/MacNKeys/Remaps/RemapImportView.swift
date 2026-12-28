import MacNKeysCore
import SwiftUI

/// Shows what an import would do. Nothing is saved until the user confirms.
struct RemapImportView: View {
    let remapImport: RemapImport
    @ObservedObject var model: AppModel

    var body: some View {
        Panel(title: "Import from Karabiner-Elements") {
            HelpText("Reads the profile selected in Karabiner. Karabiner’s own settings are not changed.")

            switch remapImport {
            case .failed(let message): ProblemText(message: message, isError: true)
            case .plan(let plan): preview(plan)
            }

            PanelActions(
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
            HelpText("Everything MacNKeys supports is already here.")
        }
        remaps("Will be added", plan.added)
        remaps("Skipped, because you already remap these keys", plan.conflicting)
        remaps("Already in MacNKeys", plan.alreadyPresent)

        if !plan.unsupported.isEmpty {
            Field(label: "Not supported (\(plan.unsupported.count))") {
                ForEach(Array(plan.unsupported.enumerated()), id: \.offset) { _, item in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.location).font(.system(size: 11.5, design: .monospaced)).foregroundColor(Theme.text)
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
            Field(label: "\(title) (\(remaps.count))") {
                VStack(spacing: 0) {
                    ForEach(remaps) { remap in
                        HStack {
                            Text(RemapText.sentence(remap)).foregroundColor(Theme.text)
                            Spacer()
                            Text(remap.enabled ? remap.device.displayName : "\(remap.device.displayName), off")
                                .foregroundColor(Theme.textDim)
                        }
                        .font(.system(size: 13))
                        .padding(.horizontal, 12)
                        .frame(minHeight: 32)
                    }
                }
                .padding(.vertical, 4)
                .card(Theme.raised, radius: Theme.controlRadius)
            }
        }
    }
}
