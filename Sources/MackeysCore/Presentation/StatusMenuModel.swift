import Foundation

/// The contents of the menu bar menu, independent of AppKit.
public struct StatusMenuModel: Equatable {
    public enum Command: Equatable {
        case setPaused(Bool, bundleID: String)
        case pauseAll(TimeInterval?)
        case resumeAll
        case setRemapsEnabled(Bool)
        case showAttention(SidebarSection)
        case newShortcut
        case open
        case quit
    }

    public enum Item: Equatable {
        case status(String)
        case command(String, Command, isEnabled: Bool = true)
        case submenu(String, [Item])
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

        items = [.status(summary)]
            + Self.attentionItems(input.attention)
            + [.separator]
            + Self.pauseItems(input)
            + Self.remapItems(input)
            + [
                .separator,
                .command("New Shortcut…", .newShortcut, isEnabled: input.canEditConfig),
                .command("Open Mackeys…", .open),
                .separator,
                .command("Quit Mackeys", .quit)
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
                return "Mackeys is on"
            }

            return "Shortcuts are paused in \(app.name)"
        }
    }

    private static func attentionItems(_ attention: [AttentionItem]) -> [Item] {
        switch attention.count {
        case 0: return []
        case 1: return [.command("\(shortened(attention[0].message))…", .showAttention(attention[0].section))]
        default:
            return [.submenu("\(attention.count) Things Need Attention", attention.map {
                .command("\(shortened($0.message))…", .showAttention($0.section))
            })]
        }
    }

    private static func pauseItems(_ input: Input) -> [Item] {
        var items: [Item] = []
        if let app = input.currentApp {
            items.append(.command(
                "\(input.isCurrentAppPaused ? "Resume" : "Pause") in \(app.name)",
                .setPaused(!input.isCurrentAppPaused, bundleID: app.bundleID),
                isEnabled: input.canEditConfig
            ))
        }

        if input.pause == nil {
            items.append(.submenu("Pause All", [
                .command("For 1 Hour", .pauseAll(3600)),
                .command("Until Resumed", .pauseAll(nil))
            ]))
        } else {
            items.append(.command("Resume All", .resumeAll))
        }
        return items
    }

    /// Shown even without remaps while the switch is off, so that it can always be turned back on.
    private static func remapItems(_ input: Input) -> [Item] {
        guard input.hasRemaps || !input.areRemapsEnabled else {
            return []
        }

        return [
            .separator,
            input.areRemapsEnabled
                ? .command("Disable All Remaps", .setRemapsEnabled(false))
                : .command("Enable Remaps", .setRemapsEnabled(true))
        ]
    }

    private static func shortened(_ message: String) -> String {
        let trimmed = message.trimmingCharacters(in: CharacterSet(charactersIn: ".… "))
        return trimmed.count > 60 ? "\(trimmed.prefix(59))" : trimmed
    }
}
