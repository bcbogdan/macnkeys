import AppKit
import MacNKeysCore
import SwiftUI
import UniformTypeIdentifiers

/// The installed apps to choose one from.
struct AppPicker: View {
    @ObservedObject var apps: AppDirectory
    var excluded: Set<String> = []
    var focusesOnAppear = false
    let onChoose: (String) -> Void
    /// `nil` when there is nothing to go back to.
    var onCancel: (() -> Void)?

    @State private var query = ""
    @State private var running: [InstalledApp] = []

    var body: some View {
        let list = AppPickerList(installed: apps.installed, running: running, excluded: excluded, query: query)

        VStack(alignment: .leading, spacing: 6) {
            SearchableList(
                prompt: "Search installed apps…",
                sections: [("Running", list.running), ("All apps", list.others)]
                    .filter { !$0.1.isEmpty }
                    .map { title, apps in .init(title: title, items: apps.map { .init(id: $0.bundleID, title: $0.name) }) },
                query: $query,
                focusesOnAppear: focusesOnAppear,
                icon: apps.icon(for:),
                onChoose: onChoose,
                onCancel: { onCancel?() }
            )
            HStack(spacing: 6) {
                Button("Choose another app…", action: chooseFile)
                Spacer()
                if let onCancel {
                    Button("Done", action: onCancel)
                }
            }
            .buttonStyle(.theme(.ghost, small: true))
        }
        .onAppear { running = apps.runningApps() }
    }

    private func chooseFile() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.application]
        panel.directoryURL = URL(filePath: "/Applications")
        panel.prompt = "Choose"
        if panel.runModal() == .OK, let app = panel.url.flatMap(apps.app(at:)) {
            onChoose(app.bundleID)
        }
    }
}

struct AppLabel: View {
    let name: String
    let icon: NSImage

    var body: some View {
        HStack(spacing: 7) {
            Image(nsImage: icon).resizable().frame(width: 18, height: 18).accessibilityHidden(true)
            Text(name).font(.system(size: 13, weight: .medium)).foregroundColor(Theme.text).lineLimit(1)
        }
    }
}

/// An editable set of apps, shown as removable chips.
struct AppChips: View {
    @ObservedObject var apps: AppDirectory
    @Binding var bundleIDs: [String]

    @State private var isPicking = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            FlowLayout {
                ForEach(bundleIDs, id: \.self) { bundleID in
                    chip(bundleID)
                }
                if !isPicking {
                    Button("Add app…") { isPicking = true }.buttonStyle(.theme(.secondary, small: true))
                }
            }
            if isPicking {
                AppPicker(
                    apps: apps, excluded: Set(bundleIDs), focusesOnAppear: true,
                    onChoose: { bundleID in
                        if !bundleIDs.contains(bundleID) {
                            bundleIDs.append(bundleID)
                        }
                    },
                    onCancel: { isPicking = false }
                )
            }
        }
    }

    private func chip(_ bundleID: String) -> some View {
        HStack(spacing: 6) {
            AppLabel(name: apps.name(for: bundleID), icon: apps.icon(for: bundleID))
            Button {
                bundleIDs.removeAll { $0 == bundleID }
            } label: {
                Image(systemName: "xmark").font(.system(size: 9, weight: .bold)).foregroundColor(Theme.textDim)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Remove \(apps.name(for: bundleID))")
        }
        .padding(.horizontal, 8)
        .frame(height: 26)
        .card(Theme.raised, radius: Theme.controlRadius)
    }
}
