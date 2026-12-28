import AppKit
import SwiftUI

/// A search field over a list to pick one item from, with the mouse or the arrow keys and Return.
struct SearchableList: View {
    struct Item: Identifiable, Equatable {
        let id: String
        let title: String
    }

    struct Section: Identifiable {
        var id: String { title }
        let title: String
        let items: [Item]
    }

    let prompt: String
    let sections: [Section]
    @Binding var query: String
    var focusesOnAppear = false
    var current: String?
    var icon: ((String) -> NSImage)?
    let onChoose: (String) -> Void
    let onCancel: () -> Void

    @State private var highlighted: String?

    var body: some View {
        VStack(spacing: 8) {
            SearchBox(
                prompt: prompt, text: $query, fill: Theme.raised, focusesOnAppear: focusesOnAppear,
                onMove: move, onSubmit: { candidate.map(onChoose) }, onCancel: onCancel
            )
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(sections) { section in
                            Text(section.title)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(Theme.textDim)
                                .padding(.horizontal, 10)
                                .padding(.top, 10)
                                .padding(.bottom, 4)
                                .accessibilityAddTraits(.isHeader)
                            ForEach(section.items) { item in
                                row(item)
                            }
                        }
                    }
                    .padding(.horizontal, 4)
                    .padding(.bottom, 6)
                }
                .onChange(of: highlighted) { id in
                    if let id {
                        proxy.scrollTo(id)
                    }
                }
            }
            .frame(height: 210)
            .overlay {
                if items.isEmpty {
                    HelpText("Nothing matches this search.")
                }
            }
            .card(Theme.raised, radius: Theme.controlRadius)
        }
    }

    private func row(_ item: Item) -> some View {
        Button {
            onChoose(item.id)
        } label: {
            HStack(spacing: 9) {
                if let icon {
                    Image(nsImage: icon(item.id)).resizable().frame(width: 18, height: 18)
                }
                Text(item.title).font(.system(size: 13)).foregroundColor(Theme.text).lineLimit(1)
                Spacer(minLength: 0)
                if item.id == current {
                    Image(systemName: "checkmark").font(.system(size: 11, weight: .bold)).foregroundColor(Theme.accent)
                }
            }
            .padding(.horizontal, 10)
            .frame(height: 28)
            .background(item.id == candidate ? Theme.keycapTop : .clear, in: RoundedRectangle(cornerRadius: 6))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(item.id == current ? .isSelected : [])
        .id(item.id)
    }

    private var items: [Item] {
        sections.flatMap(\.items)
    }

    /// What Return picks: the highlighted item, or the best match of a search.
    private var candidate: String? {
        if let highlighted, items.contains(where: { $0.id == highlighted }) {
            return highlighted
        }

        return query.isEmpty ? nil : items.first?.id
    }

    private func move(by offset: Int) {
        guard !items.isEmpty else {
            return
        }

        let index = items.firstIndex { $0.id == candidate }.map { $0 + offset } ?? 0
        highlighted = items[min(max(index, 0), items.count - 1)].id
        items.first { $0.id == highlighted }.map { Announcement.post($0.title) }
    }
}
