import AppKit
import Combine
import MackeysCore

@MainActor
final class StatusItemController: NSObject, NSMenuDelegate {
    private let model: AppModel
    private let showWindow: @MainActor () -> Void
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private var cancellable: AnyCancellable?

    init(model: AppModel, showWindow: @escaping @MainActor () -> Void) {
        self.model = model
        self.showWindow = showWindow
        super.init()

        let menu = NSMenu()
        menu.delegate = self
        menu.autoenablesItems = false
        statusItem.menu = menu
        updateButton()

        // These fire before the change is stored, hence the hop to the next turn of the run loop.
        cancellable = model.appState.objectWillChange
            .merge(with: model.remapController.objectWillChange)
            .debounce(for: .milliseconds(50), scheduler: RunLoop.main)
            .sink { [weak self] in self?.updateButton() }
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        // Nothing announces that Karabiner quit, so look again whenever the user does.
        if model.remapController.isBlockedByKarabiner {
            model.remapController.refresh()
        }

        menu.items = menuModel().items.map(menuItem(for:))
    }

    private func updateButton() {
        let menuModel = menuModel()
        let image = NSImage(
            systemSymbolName: menuModel.icon.symbolName,
            accessibilityDescription: "Mackeys: \(menuModel.summary)"
        )
        image?.isTemplate = true
        statusItem.button?.image = image
        statusItem.button?.toolTip = menuModel.summary
    }

    private func menuModel() -> StatusMenuModel {
        let appState = model.appState
        return StatusMenuModel(.init(
            pause: appState.pause,
            currentApp: appState.lastExternalApplication.flatMap { app in
                app.bundleID.map { .init(name: app.name, bundleID: $0) }
            },
            pausedApps: appState.pausedApps,
            canEditConfig: appState.canEditConfig,
            hasRemaps: appState.remaps.contains(where: \.enabled),
            areRemapsEnabled: model.remapController.isEnabled,
            attention: AttentionItem.items(appState: appState, remaps: model.remapController)
        ))
    }

    private func menuItem(for item: StatusMenuModel.Item) -> NSMenuItem {
        switch item {
        case .separator:
            return .separator()
        case .status(let title):
            let menuItem = NSMenuItem(title: title, action: nil, keyEquivalent: "")
            menuItem.isEnabled = false
            return menuItem
        case .command(let title, let command, let isEnabled):
            let menuItem = ActionMenuItem(title) { [weak self] in self?.perform(command) }
            menuItem.isEnabled = isEnabled
            return menuItem
        case .submenu(let title, let items):
            let menu = NSMenu(title: title)
            menu.autoenablesItems = false
            menu.items = items.map(menuItem(for:))
            let menuItem = NSMenuItem(title: title, action: nil, keyEquivalent: "")
            menuItem.submenu = menu
            return menuItem
        }
    }

    private func perform(_ command: StatusMenuModel.Command) {
        switch command {
        case .setPaused(let isPaused, let bundleID):
            model.setPaused(isPaused, inApps: [bundleID])
            // Otherwise the failure would stay hidden until the window is opened.
            if model.appState.editErrorMessage != nil {
                showWindow()
            }
        case .pauseAll(let duration?):
            model.appState.pauseShortcuts(for: duration)
        case .pauseAll(nil):
            model.appState.pauseShortcuts()
        case .resumeAll:
            model.appState.resumeShortcuts()
        case .setRemapsEnabled(true):
            model.remapController.enable()
        case .setRemapsEnabled(false):
            model.remapController.disableAll()
        case .showAttention(let section):
            if model.sheet == nil {
                model.section = section
            }
            showWindow()
        case .newShortcut:
            showWindow()
            model.newShortcut()
        case .open:
            showWindow()
        case .quit:
            NSApp.terminate(nil)
        }
    }
}

private extension StatusMenuModel.Icon {
    var symbolName: String {
        switch self {
        case .normal: return "keyboard"
        case .paused: return "pause.circle"
        case .attention: return "exclamationmark.triangle"
        }
    }
}
