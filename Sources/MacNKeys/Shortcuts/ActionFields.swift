import MacNKeysCore
import SwiftUI

/// What the chosen type of action needs to know.
struct ActionFields: View {
    @Binding var draft: ShortcutDraft
    @ObservedObject var apps: AppDirectory

    @State private var isChoosingApp = false
    @State private var hoveredPlacement: WindowAction?
    @FocusState private var isLinkFocused: Bool

    var body: some View {
        switch draft.category {
        case .apps: app
        case .windows: placement
        case .spotify: spotify
        case .links: link
        case .system: screenshot
        }
    }

    @ViewBuilder private var app: some View {
        if let bundleID = draft.bundleID, !isChoosingApp {
            Button { isChoosingApp = true } label: {
                HStack(spacing: Theme.Space.s) {
                    Image(nsImage: apps.icon(for: bundleID)).resizable()
                        .frame(width: Theme.Size.rowIcon, height: Theme.Size.rowIcon)
                    Text(apps.name(for: bundleID)).font(Typography.body).foregroundColor(Theme.text).lineLimit(1)
                    Spacer(minLength: 0)
                    Text("Change").font(Typography.label).foregroundColor(Theme.textDim)
                }
                .padding(.horizontal, 10)
                .frame(height: Theme.Size.row)
                .tone(Theme.well)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("App")
            .accessibilityValue(apps.name(for: bundleID))
            .accessibilityHint("Chooses another app")
        } else {
            AppPicker(
                apps: apps,
                focusesOnAppear: isChoosingApp,
                onChoose: { bundleID in
                    draft.bundleID = bundleID
                    isChoosingApp = false
                },
                onCancel: isChoosingApp ? { isChoosingApp = false } : nil
            )
        }
        SwitchRow(title: "Hide the app if it is already in front", isOn: $draft.hideIfFrontmost)
    }

    private var placement: some View {
        Field(label: "Placement", value: (hoveredPlacement ?? draft.windowAction).displayName) {
            OptionGrid(
                options: WindowAction.pickerOrder, columns: WindowAction.pickerColumns, showsTitles: false,
                selection: $draft.windowAction, hovered: $hoveredPlacement, title: \.displayName
            ) { PlacementGlyph(action: $0) }
        }
    }

    @ViewBuilder private var spotify: some View {
        OptionGrid(options: SpotifyAction.allCases, columns: 2, selection: $draft.spotifyAction, title: \.displayName) {
            symbol($0.symbolName)
        }
        HelpText("Works while Spotify is running. macOS asks for permission the first time.")
    }

    @ViewBuilder private var link: some View {
        TextField("Link", text: $draft.url, prompt: Text(verbatim: "https://… or raycast://…").foregroundColor(Theme.textDim))
            .textFieldStyle(.plain)
            .labelsHidden()
            .font(Typography.body)
            .foregroundColor(Theme.text)
            .focused($isLinkFocused)
            .padding(.horizontal, 10)
            .frame(height: Theme.Size.control)
            .tone(Theme.well)
            .focusOutline(isLinkFocused)
        HelpText("To run a Raycast command, select it in Raycast, press ⌘K and choose Copy Deeplink. Then paste it here. Raycast asks you to confirm the first time.")
        SwitchRow(title: "Keep the current app in front", isOn: $draft.opensInBackground)
    }

    @ViewBuilder private var screenshot: some View {
        OptionGrid(options: SystemAction.allCases, columns: 2, selection: $draft.systemAction, title: \.displayName) {
            symbol($0.symbolName)
        }
        if draft.systemAction != .screenshotTool {
            HelpText("Needs the Screen Recording permission. macOS asks for it the first time.")
        }
    }

    private func symbol(_ name: String) -> some View {
        Image(systemName: name).font(.system(size: 13, weight: .medium))
    }
}
