import AppKit
import MacNKeysCore
import SwiftUI

/// The app a shortcut is about, or a picture of what it does.
struct ShortcutIcon: View {
    enum Source {
        case app(NSImage)
        case placement(WindowAction)
        case symbol(String)
    }

    let source: Source
    var isDimmed = false

    var body: some View {
        picture
            .frame(width: Theme.Size.rowIcon, height: Theme.Size.rowIcon)
            .saturation(isDimmed ? 0 : 1)
            .opacity(isDimmed ? 0.5 : 1)
            .accessibilityHidden(true)
    }

    @ViewBuilder private var picture: some View {
        switch source {
        case .app(let image): Image(nsImage: image).resizable().interpolation(.high)
        case .placement(let action): tile { PlacementGlyph(action: action, size: CGSize(width: 16, height: 13)) }
        case .symbol(let name): tile { Image(systemName: name).font(.system(size: 10.5, weight: .medium)) }
        }
    }

    /// As large as an app icon without its margin.
    private func tile<Glyph: View>(@ViewBuilder _ glyph: () -> Glyph) -> some View {
        glyph()
            .foregroundColor(Theme.text)
            .frame(width: 22, height: 22)
            .tone(Theme.raised, radius: 5)
    }
}

extension ShortcutIcon.Source {
    @MainActor
    init(_ action: ShortcutAction, apps: AppDirectory) {
        switch action {
        case .openApp(let bundleID, _): self = .app(apps.icon(for: bundleID))
        case .openURL(let url, _): self = apps.icon(forLink: url).map(Self.app) ?? .symbol("link")
        case .window(let action): self = .placement(action)
        case .spotify(let action):
            self = apps.isInstalled(spotifyBundleID) ? .app(apps.icon(for: spotifyBundleID)) : .symbol(action.symbolName)
        case .system(let action): self = .symbol(action.symbolName)
        }
    }
}

private let spotifyBundleID = "com.spotify.client"

extension SpotifyAction {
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

extension SystemAction {
    var symbolName: String {
        switch self {
        case .screenshotTool: return "camera.viewfinder"
        case .screenshotArea: return "rectangle.dashed"
        case .screenshotWindow: return "macwindow"
        case .screenshotScreen: return "display"
        }
    }
}
