import MacNKeysCore
import SwiftUI

/// The pages, in the middle of the toolbar.
struct NavigationBar: View {
    @ObservedObject var model: AppModel
    @ObservedObject var appState: MacNKeysAppState
    @ObservedObject var remapController: RemapController

    var body: some View {
        let pagesNeedingAttention = Set(AttentionItem.items(appState: appState, remaps: remapController).map(\.page))

        Segmented(
            options: AppPage.allCases, selection: $model.page, track: Theme.bar, fillsWidth: false,
            accessibilityLabel: { pagesNeedingAttention.contains($0) ? "\($0.title), needs attention" : $0.title }
        ) { page in
            HStack(spacing: 5) {
                Text(page.title)
                if pagesNeedingAttention.contains(page) {
                    Circle().fill(Theme.accentMark).frame(width: 5, height: 5)
                }
            }
        }
        .fixedSize()
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Pages")
    }
}
