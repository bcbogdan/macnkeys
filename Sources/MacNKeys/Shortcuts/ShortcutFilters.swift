import AppKit
import MacNKeysCore
import SwiftUI

/// The search box beside the category tabs, or above them when the window is too narrow for both.
struct ShortcutFilters: View {
    @ObservedObject var model: AppModel
    let list: ShortcutList

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) {
                search.frame(minWidth: 180, idealWidth: 180, maxWidth: .infinity)
                tabs.fixedSize()
            }
            VStack(alignment: .leading, spacing: 10) {
                search
                tabs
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

    private var tabs: some View {
        HStack(spacing: 4) {
            tab("All", nil)
            ForEach(ShortcutCategory.allCases) { category in
                tab(category.title, category)
            }
        }
        .padding(4)
        .frame(height: 40)
        .card(radius: Theme.controlRadius)
    }

    private func tab(_ title: String, _ category: ShortcutCategory?) -> some View {
        let isSelected = model.category == category
        return Button {
            model.category = category
        } label: {
            Text("\(title) (\(list.count(in: category)))")
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundColor(isSelected ? Theme.text : Theme.textDim)
                .fixedSize()
                .padding(.horizontal, 10)
                .frame(height: 30)
                .background(isSelected ? Theme.keycapTop : .clear, in: RoundedRectangle(cornerRadius: 6))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
