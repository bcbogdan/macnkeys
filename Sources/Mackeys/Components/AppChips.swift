import SwiftUI

/// An editable set of apps, shown as removable chips.
struct AppChips: View {
    @EnvironmentObject private var apps: AppDirectory
    @Binding var bundleIDs: [String]
    let pickerTitle: String

    @State private var isPicking = false

    var body: some View {
        FlowLayout {
            ForEach(bundleIDs, id: \.self) { bundleID in
                chip(bundleID)
            }

            Button("Add App…") { isPicking = true }
                .controlSize(.small)
        }
        .sheet(isPresented: $isPicking) {
            AppPickerView(
                title: pickerTitle,
                excluded: Set(bundleIDs),
                onCancel: { isPicking = false }
            ) { chosen in
                bundleIDs += chosen.map(\.bundleID)
                isPicking = false
            }
            .environmentObject(apps)
        }
    }

    private func chip(_ bundleID: String) -> some View {
        HStack(spacing: 4) {
            AppLabel(bundleID: bundleID)
            Button {
                bundleIDs.removeAll { $0 == bundleID }
            } label: {
                Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Remove \(apps.name(for: bundleID))")
        }
        .padding(.leading, 6)
        .padding(.trailing, 5)
        .padding(.vertical, 2)
        .background(.quaternary, in: Capsule())
    }
}
