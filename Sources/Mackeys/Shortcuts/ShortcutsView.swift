import MackeysCore
import SwiftUI

struct ShortcutsView: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var appState: MackeysAppState
    @EnvironmentObject private var apps: AppDirectory

    var body: some View {
        let list = ShortcutList(
            rules: appState.shortcutRules,
            text: ShortcutText(appName: apps.name(for:)),
            registrationFailures: appState.hotkeyRegistrationFailures,
            configWarnings: appState.configWarnings,
            isAccessibilityGranted: appState.isAccessibilityPermissionGranted,
            isAppMissing: apps.isMissing
        )
        let sections = list.sections(matching: model.searchText, category: model.category, appName: apps.name(for:))

        VStack(alignment: .leading, spacing: 12) {
            PaneHeader(title: SidebarSection.shortcuts.title) {
                Button(action: model.newShortcut) {
                    Label("New Shortcut", systemImage: "plus")
                }
                .disabled(!appState.canEditConfig)
            }

            if let message = appState.actionErrorMessage {
                Banner(kind: .error, title: "The last shortcut failed", message: message) {
                    Button("Dismiss") { appState.clearActionError() }
                }
            }
            pauseBanner
            filters(list)

            ShortcutTable(sections: sections)
                .overlay { emptyState(hasShortcuts: !list.rows.isEmpty, hasMatches: !sections.isEmpty) }

            warnings(sections.flatMap(\.rows))
        }
        .padding(16)
        // Delete acts on the selection, so it must not include shortcuts that the filter hides.
        .onChange(of: sections.flatMap(\.rows).map(\.id)) { model.selectedShortcuts.formIntersection($0) }
    }

    @ViewBuilder private var pauseBanner: some View {
        if let pause = appState.pause {
            Banner(kind: .info, title: pauseTitle(pause)) {
                Button("Resume") { appState.resumeShortcuts() }
            }
        }
    }

    private func pauseTitle(_ pause: ShortcutPause) -> String {
        switch pause {
        case .indefinite: return "Shortcuts are paused"
        case .until(let end): return "Shortcuts are paused until \(end.formatted(date: .omitted, time: .shortened))"
        }
    }

    private func filters(_ list: ShortcutList) -> some View {
        HStack {
            Picker("Show", selection: $model.category) {
                Text("All (\(list.count(in: nil)))").tag(ShortcutCategory?.none)
                Divider()
                ForEach(ShortcutCategory.allCases) { category in
                    Text("\(category.title) (\(list.count(in: category)))").tag(ShortcutCategory?.some(category))
                }
            }
            .fixedSize()

            SearchField(
                text: $model.searchText,
                prompt: "Search by name, app or keys",
                focusRequests: model.searchFocusRequests
            )
        }
    }

    @ViewBuilder
    private func emptyState(hasShortcuts: Bool, hasMatches: Bool) -> some View {
        if appState.loadedConfig == nil {
            EmptyView()
        } else if !hasShortcuts {
            EmptyState(
                symbolName: "command",
                title: "No Shortcuts Yet",
                message: "Open apps, arrange windows, control Spotify or run Raycast commands from any app."
            ) {
                Button("New Shortcut…", action: model.newShortcut)
                    .disabled(!appState.canEditConfig)
            }
        } else if !hasMatches {
            EmptyState(
                symbolName: "magnifyingglass",
                title: "No Matches",
                message: "No shortcut matches this search and filter."
            ) {
                Button("Show All") {
                    model.searchText = ""
                    model.category = nil
                }
            }
        }
    }

    @ViewBuilder
    private func warnings(_ rows: [ShortcutRow]) -> some View {
        let selected = rows.filter { model.selectedShortcuts.contains($0.id) && !$0.warnings.isEmpty }
        ForEach(selected) { row in
            Banner(kind: .warning, title: row.title, message: row.warnings.joined(separator: "\n"))
        }
    }
}
