import MackeysCore
import SwiftUI
import UniformTypeIdentifiers

struct AppPickerView: View {
    @EnvironmentObject private var apps: AppDirectory
    let title: String
    var excluded: Set<String> = []
    var allowsMultiple = true
    let onCancel: () -> Void
    let onChoose: ([InstalledApp]) -> Void

    @State private var query = ""
    @State private var selection: Set<String> = []
    @State private var running: [InstalledApp] = []

    var body: some View {
        let list = AppPickerList(installed: apps.installed, running: running, excluded: excluded, query: query)

        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            SearchField(text: $query, prompt: "Search apps")
            appList(list)

            HStack {
                Button("Choose Other…", action: chooseOther)
                Spacer()
                Button("Cancel", action: onCancel)
                    .keyboardShortcut(.cancelAction)
                Button("Choose") { choose(selection) }
                    .keyboardShortcut(.defaultAction)
                    .disabled(selection.isEmpty)
            }
        }
        .padding(20)
        .frame(width: 420, height: 480)
        .onAppear { running = apps.runningApps() }
    }

    private func appList(_ list: AppPickerList) -> some View {
        List(selection: listSelection) {
            section("Running", list.running)
            section("All Apps", list.others)
        }
        .listStyle(.bordered)
        .contextMenu(forSelectionType: String.self) { _ in } primaryAction: { choose($0) }
        .overlay {
            if list.isEmpty {
                EmptyState(symbolName: "magnifyingglass", title: "No Apps Found", message: "Try another name, or choose the app in Finder.") {
                    EmptyView()
                }
            }
        }
    }

    @ViewBuilder
    private func section(_ title: String, _ sectionApps: [InstalledApp]) -> some View {
        if !sectionApps.isEmpty {
            Section(title) {
                ForEach(sectionApps) { app in
                    AppLabel(bundleID: app.bundleID, name: app.name)
                }
            }
        }
    }

    private var listSelection: Binding<Set<String>> {
        Binding(
            get: { selection },
            set: { proposed in
                let added = proposed.subtracting(selection)
                selection = allowsMultiple || added.isEmpty ? proposed : Set(added.prefix(1))
            }
        )
    }

    private func choose(_ bundleIDs: Set<String>) {
        let known = running + apps.installed
        let chosen = bundleIDs.sorted().compactMap { id in known.first { $0.bundleID == id } }
        if !chosen.isEmpty {
            onChoose(chosen)
        }
    }

    private func chooseOther() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.application]
        panel.allowsMultipleSelection = allowsMultiple
        panel.directoryURL = URL(filePath: "/Applications")
        panel.prompt = "Choose"
        guard panel.runModal() == .OK else {
            return
        }

        let chosen = panel.urls.compactMap(apps.app(at:))
        if !chosen.isEmpty {
            onChoose(chosen)
        }
    }
}

struct AppLabel: View {
    @EnvironmentObject private var apps: AppDirectory
    let bundleID: String
    var name: String?

    var body: some View {
        Label {
            Text(name ?? apps.name(for: bundleID)).lineLimit(1)
        } icon: {
            Image(nsImage: apps.icon(for: bundleID))
                .resizable()
                .frame(width: 18, height: 18)
        }
    }
}
