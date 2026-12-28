import AppKit
import MacNKeysCore
import SwiftUI

/// The search box beside the categories, or above them when the window is too narrow for both.
struct ShortcutFilters: View {
    @ObservedObject var model: AppModel
    let list: ShortcutList

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Theme.Space.s) {
                search.frame(minWidth: 180, idealWidth: 180, maxWidth: .infinity)
                categories.fixedSize()
            }
            VStack(alignment: .leading, spacing: Theme.Space.s) {
                search
                categories
            }
        }
    }

    private var search: some View {
        SearchBox(
            prompt: "Search shortcuts…",
            text: $model.searchText,
            focusRequests: model.searchRequests,
            onMove: { if $0 > 0 { focusList() } },
            onSubmit: focusList,
            onCancel: { NSApp.keyWindow?.makeFirstResponder(nil) }
        )
    }

    private func focusList() {
        NSApp.keyWindow?.makeFirstResponder(nil)
        model.moveFocusToList()
    }

    @ViewBuilder private var categories: some View {
        let used = ShortcutCategory.allCases.filter { list.count(in: $0) > 0 || $0 == model.category }

        if used.count > 1 || model.category != nil {
            Segmented(
                options: [nil] + used, selection: $model.category, track: Theme.bar, fillsWidth: false,
                accessibilityLabel: { "\(title(of: $0)), \(list.count(in: $0))" }
            ) { category in
                HStack(spacing: 5) {
                    Text(title(of: category))
                    Text(String(list.count(in: category))).foregroundColor(Theme.textDim).monospacedDigit()
                }
            }
        }
    }

    private func title(of category: ShortcutCategory?) -> String {
        category?.title ?? "All"
    }
}
