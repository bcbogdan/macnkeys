/// Something that is broken or waiting for the user, and where to deal with it.
public struct AttentionItem: Equatable, Sendable {
    public var message: String
    public var section: SidebarSection

    public init(message: String, section: SidebarSection) {
        self.message = message
        self.section = section
    }
}

public enum SidebarSection: String, CaseIterable, Identifiable, Sendable {
    case shortcuts
    case remaps
    case pausedApps
    case general
    case permissions

    public var id: Self { self }

    public var title: String {
        switch self {
        case .shortcuts: return "Shortcuts"
        case .remaps: return "Key Remaps"
        case .pausedApps: return "Paused Apps"
        case .general: return "General"
        case .permissions: return "Permissions"
        }
    }

    public var symbolName: String {
        switch self {
        case .shortcuts: return "command"
        case .remaps: return "keyboard"
        case .pausedApps: return "pause.circle"
        case .general: return "gearshape"
        case .permissions: return "hand.raised"
        }
    }
}

extension AttentionItem {
    @MainActor
    public static func items(appState: MackeysAppState, remaps controller: RemapController) -> [AttentionItem] {
        var items: [AttentionItem] = []

        func add(_ message: String, _ section: SidebarSection) {
            items.append(AttentionItem(message: message, section: section))
        }

        if appState.configErrorMessage != nil {
            add("The config file could not be loaded", .general)
        }
        if let message = appState.actionErrorMessage {
            add("The last shortcut failed: \(message)", .shortcuts)
        }

        let refused = appState.hotkeyRegistrationFailures.count
        if refused > 0 {
            add(refused == 1 ? "A shortcut is not available" : "\(refused) shortcuts are not available", .shortcuts)
        }

        let hasWindowShortcut = appState.shortcutRules.contains {
            $0.enabled && ShortcutCategory($0.action) == .windows
        }
        if !appState.isAccessibilityPermissionGranted, hasWindowShortcut || controller.comboState == .needsAccessibility {
            add("Accessibility permission is needed", .permissions)
        }

        return items + remapItems(controller, hasRemaps: appState.remaps.contains(where: \.enabled))
    }

    @MainActor
    private static func remapItems(_ controller: RemapController, hasRemaps: Bool) -> [AttentionItem] {
        // A failure to take mappings back matters even when remaps are off.
        var messages = controller.errorMessage.map { [$0] } ?? []

        if hasRemaps, controller.isEnabled {
            if controller.isKarabinerRunning {
                messages.append("Key remaps are waiting for Karabiner-Elements to quit")
            } else if controller.hasBrokenKeyMapping {
                messages.append("This macOS version does not apply key remaps")
            }

            if controller.issues.contains(where: { $0.severity == .error }) {
                messages.append("Some key remaps have a problem")
            }
        }

        if controller.deviceStates.contains(where: { if case .failed = $0.status { return true } else { return false } }) {
            messages.append("A keyboard could not be remapped")
        }
        if case .failed(let reason) = controller.comboState {
            messages.append(reason)
        }

        var items = messages.map { AttentionItem(message: $0, section: .remaps) }
        let needsInputMonitoring = controller.deviceStates.contains {
            if case .needsInputMonitoring = $0.status { return true } else { return false }
        }
        if needsInputMonitoring {
            items.append(AttentionItem(message: "Input Monitoring permission is needed", section: .permissions))
        }
        return items
    }
}
