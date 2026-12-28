import Foundation

/// The contents of the menu bar menu, independent of AppKit.
public struct StatusMenuModel: Equatable {
    public enum Command: Equatable {
        case setPaused(Bool, bundleID: String)
        case pauseAll(TimeInterval?)
        case resumeAll
        case setRemapsEnabled(Bool)
        case showAttention(AppPage)
        case viewShortcuts
        case reloadConfig
        case revealConfig
        case quit
    }

    public enum Item: Equatable {
        case status(String, isRunning: Bool)
        case command(String, Command, isEnabled: Bool = true)
        case separator
    }

    public enum Icon: Equatable {
        case normal
        case paused
        case attention
    }

    public struct Input {
        public struct CurrentApp {
            public var name: String
            public var bundleID: String

            public init(name: String, bundleID: String) {
                self.name = name
                self.bundleID = bundleID
            }
        }

        public var pause: ShortcutPause?
        public var currentApp: CurrentApp?
        public var pausedApps: [String]
        public var canEditConfig: Bool
        public var hasRemaps: Bool
        public var areRemapsEnabled: Bool
        public var attention: [AttentionItem]

        public init(
            pause: ShortcutPause? = nil,
            currentApp: CurrentApp? = nil,
            pausedApps: [String] = [],
            canEditConfig: Bool = true,
            hasRemaps: Bool = false,
            areRemapsEnabled: Bool = true,
            attention: [AttentionItem] = []
        ) {
            self.pause = pause
            self.currentApp = currentApp
            self.pausedApps = pausedApps
            self.canEditConfig = canEditConfig
            self.hasRemaps = hasRemaps
            self.areRemapsEnabled = areRemapsEnabled
            self.attention = attention
        }

        fileprivate var isCurrentAppPaused: Bool {
            currentApp.map { pausedApps.contains($0.bundleID) } ?? false
        }
    }

    public let items: [Item]
    public let icon: Icon
    /// Spoken by VoiceOver and shown as the tooltip.
    public let summary: String

    public init(_ input: Input, formatTime: (Date) -> String = { $0.formatted(date: .omitted, time: .shortened) }) {
        summary = Self.summary(input, formatTime: formatTime)

        if !input.attention.isEmpty {
            icon = .attention
        } else if input.pause != nil || input.isCurrentAppPaused {
            icon = .paused
        } else {
            icon = .normal
        }

        items = [.status(summary, isRunning: input.pause == nil && !input.isCurrentAppPaused)]
            + Self.attentionItems(input.attention)
            + [.separator]
            + Self.pauseItems(input)
            + Self.remapItems(input)
            + [
                .separator,
                .command("View Shortcuts…", .viewShortcuts),
                .command("Reload Config", .reloadConfig),
                .command("Reveal Config in Finder", .revealConfig),
                .separator,
                .command("Quit Mac n Keys", .quit)
            ]
    }

    private static func summary(_ input: Input, formatTime: (Date) -> String) -> String {
        switch input.pause {
        case .indefinite:
            return "Shortcuts are paused"
        case .until(let end):
            return "Shortcuts are paused until \(formatTime(end))"
        case nil:
            guard input.isCurrentAppPaused, let app = input.currentApp else {
                return "Mac n Keys is running"
            }

            return "Shortcuts are paused in \(app.name)"
        }
    }

    private static func attentionItems(_ attention: [AttentionItem]) -> [Item] {
        guard let first = attention.first else {
            return []
        }

        let title = attention.count == 1 ? shortened(first.message) : "\(attention.count) Things Need Attention"
        return [.command("\(title)…", .showAttention(first.page))]
    }

    private static func pauseItems(_ input: Input) -> [Item] {
        var items: [Item] = input.pause == nil
            ? [.command("Pause Shortcuts", .pauseAll(nil)), .command("Pause for 1 Hour", .pauseAll(3600))]
            : [.command("Resume Shortcuts", .resumeAll)]

        if let app = input.currentApp {
            items.append(.command(
                "\(input.isCurrentAppPaused ? "Resume" : "Pause") in \(app.name)",
                .setPaused(!input.isCurrentAppPaused, bundleID: app.bundleID),
                isEnabled: input.canEditConfig
            ))
        }
        return items
    }

    /// Shown even without remaps while the switch is off, so that it can always be turned back on.
    private static func remapItems(_ input: Input) -> [Item] {
        guard input.hasRemaps || !input.areRemapsEnabled else {
            return []
        }

        return [
            input.areRemapsEnabled
                ? .command("Disable Key Remaps", .setRemapsEnabled(false))
                : .command("Enable Key Remaps", .setRemapsEnabled(true))
        ]
    }

    private static func shortened(_ message: String) -> String {
        let trimmed = message.trimmingCharacters(in: CharacterSet(charactersIn: ".… "))
        return trimmed.count > 60 ? "\(trimmed.prefix(59))" : trimmed
    }
}
