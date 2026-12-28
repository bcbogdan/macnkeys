import MacNKeysCore
import SwiftUI

/// Sits in the title bar next to the window buttons, so that the page below looks like the design.
struct NavigationBar: View {
    static let height: CGFloat = 28

    @ObservedObject var model: AppModel
    @ObservedObject var appState: MacNKeysAppState
    @ObservedObject var remapController: RemapController

    var body: some View {
        let pagesNeedingAttention = Set(AttentionItem.items(appState: appState, remaps: remapController).map(\.page))

        HStack(spacing: 2) {
            ForEach(AppPage.allCases) { page in
                item(page, needsAttention: pagesNeedingAttention.contains(page))
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: Self.height)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Pages")
    }

    private func item(_ page: AppPage, needsAttention: Bool) -> some View {
        let isSelected = model.page == page
        return Button {
            model.page = page
        } label: {
            HStack(spacing: 5) {
                Text(page.title)
                if needsAttention {
                    Circle().fill(Theme.accent).frame(width: 5, height: 5)
                }
            }
            .font(.system(size: 12, weight: isSelected ? .semibold : .medium))
            .foregroundColor(isSelected ? Theme.text : Theme.textDim)
            .padding(.horizontal, 10)
            .frame(height: 22)
            .background(isSelected ? Theme.raised : .clear, in: RoundedRectangle(cornerRadius: 6))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(needsAttention ? "\(page.title), needs attention" : page.title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
