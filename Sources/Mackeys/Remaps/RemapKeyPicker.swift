import MackeysCore
import SwiftUI

/// Keys are picked from a list, because Fn, Caps Lock and media keys cannot be recorded reliably.
struct RemapKeyPicker: View {
    @Binding var selection: RemapKey?
    let keys: [RemapKeyDefinition]
    let label: String

    @State private var isOpen = false

    var body: some View {
        Button {
            isOpen = true
        } label: {
            HStack {
                Text(selection?.displayName ?? "Choose Key…")
                Image(systemName: "chevron.up.chevron.down")
                    .imageScale(.small)
                    .foregroundStyle(.secondary)
            }
        }
        .accessibilityLabel(label)
        .accessibilityValue(selection?.displayName ?? "None")
        .popover(isPresented: $isOpen, arrowEdge: .bottom) {
            RemapKeyList(keys: keys, current: selection) { key in
                selection = key
                isOpen = false
            }
        }
    }
}

struct RemapKeyList: View {
    let keys: [RemapKeyDefinition]
    let current: RemapKey?
    let onChoose: (RemapKey) -> Void

    @State private var query = ""
    @FocusState private var isSearchFocused: Bool

    var body: some View {
        let sections = RemapKeySection.sections(of: keys, matching: query)

        VStack(spacing: 8) {
            TextField("Search keys", text: $query)
                .textFieldStyle(.roundedBorder)
                .focused($isSearchFocused)
                .onSubmit { sections.first?.keys.first.map { onChoose($0.key) } }

            List {
                ForEach(sections) { section in
                    Section(section.category.title) {
                        ForEach(section.keys, id: \.key) { key in
                            row(key)
                        }
                    }
                }
            }
            .overlay {
                if sections.isEmpty {
                    Text("No key matches").foregroundStyle(.secondary)
                }
            }
        }
        .padding(10)
        .frame(width: 260, height: 340)
        .onAppear { isSearchFocused = true }
    }

    private func row(_ definition: RemapKeyDefinition) -> some View {
        let isCurrent = definition.key == current
        return Button {
            onChoose(definition.key)
        } label: {
            HStack {
                Text(definition.displayName)
                Spacer()
                if isCurrent {
                    Image(systemName: "checkmark").foregroundStyle(.tint)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isCurrent ? .isSelected : [])
    }
}
