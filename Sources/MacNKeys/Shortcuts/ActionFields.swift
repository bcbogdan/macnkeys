import MacNKeysCore
import SwiftUI

/// What the chosen type of action needs to know.
struct ActionFields: View {
    @Binding var draft: ShortcutDraft
    @ObservedObject var apps: AppDirectory

    @State private var isChoosingApp = false
    @State private var showsMorePlacements = false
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
        Field(label: "App") {
            if let bundleID = draft.bundleID, !isChoosingApp {
                HStack {
                    AppLabel(name: apps.name(for: bundleID), icon: apps.icon(for: bundleID))
                    Spacer()
                    Button("Change…") { isChoosingApp = true }.buttonStyle(.theme(.secondary, small: true))
                }
                .padding(.horizontal, 12)
                .frame(height: 44)
                .card(Theme.raised, radius: Theme.controlRadius)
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
        }
        SwitchRow(
            title: "Hide the app if it is already in front",
            isOn: $draft.hideIfFrontmost
        )
    }

    private var placement: some View {
        Field(label: "Placement") {
            placements(WindowActionGroup.common, columns: 3)
            if showsMorePlacements || WindowActionGroup.more.contains(draft.windowAction) {
                placements(WindowActionGroup.more, columns: 4)
            } else {
                Button("Quarters, thirds and more…") { showsMorePlacements = true }
                    .buttonStyle(.theme(.ghost, small: true))
            }
        }
    }

    private func placements(_ actions: [WindowAction], columns: Int) -> some View {
        OptionGrid(options: actions, columns: columns, selection: $draft.windowAction, title: \.displayName) {
            PlacementGlyph(action: $0, isSelected: $1)
        }
    }

    private var spotify: some View {
        Field(label: "Command") {
            OptionGrid(options: SpotifyAction.allCases, columns: 4, selection: $draft.spotifyAction, title: \.displayName) { action, _ in
                Image(systemName: action.symbolName).font(.system(size: 16, weight: .medium))
            }
            HelpText("Works while Spotify is running. macOS asks for permission the first time.")
        }
    }

    @ViewBuilder private var link: some View {
        Field(label: "Link") {
            TextField("Link", text: $draft.url, prompt: Text(verbatim: "https://… or raycast://…").foregroundColor(Theme.textDim))
                .textFieldStyle(.plain)
                .labelsHidden()
                .font(.system(size: 13.5))
                .foregroundColor(Theme.text)
                .focused($isLinkFocused)
                .padding(.horizontal, 11)
                .frame(height: 38)
                .card(Theme.raised, border: isLinkFocused ? Theme.accentDim : Theme.border, radius: Theme.controlRadius)
            HelpText("To run a Raycast command, select it in Raycast, press ⌘K and choose Copy Deeplink. Then paste it here. Raycast asks you to confirm the first time.")
        }
        SwitchRow(title: "Keep the current app in front", isOn: $draft.opensInBackground)
    }

    private var screenshot: some View {
        Field(label: "Command") {
            OptionGrid(options: SystemAction.allCases, columns: 4, selection: $draft.systemAction, title: \.displayName) { action, _ in
                Image(systemName: action.symbolName).font(.system(size: 16, weight: .medium))
            }
            if draft.systemAction != .screenshotTool {
                HelpText("Needs the Screen Recording permission. macOS asks for it the first time.")
            }
        }
    }
}

private extension SpotifyAction {
    var symbolName: String {
        switch self {
        case .playPause: return "playpause.fill"
        case .next: return "forward.end.fill"
        case .previous: return "backward.end.fill"
        case .volumeUp: return "speaker.wave.3.fill"
        case .volumeDown: return "speaker.wave.1.fill"
        case .toggleMute: return "speaker.slash.fill"
        case .toggleShuffle: return "shuffle"
        case .toggleRepeat: return "repeat"
        }
    }
}

private extension SystemAction {
    var symbolName: String {
        switch self {
        case .screenshotTool: return "camera.viewfinder"
        case .screenshotArea: return "rectangle.dashed"
        case .screenshotWindow: return "macwindow"
        case .screenshotScreen: return "display"
        }
    }
}
