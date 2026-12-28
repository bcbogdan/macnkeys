import AppKit
import Combine
import MacNKeysCore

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
        statusItem.button?.image = menuModel.icon.image(accessibilityDescription: "Mac n Keys: \(menuModel.summary)")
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
        case .status(let title, let isRunning):
            let menuItem = NSMenuItem(title: title, action: nil, keyEquivalent: "")
            menuItem.attributedTitle = Self.statusTitle(title, isRunning: isRunning)
            menuItem.isEnabled = false
            menuItem.setAccessibilityLabel(title)
            return menuItem
        case .command(let title, let command, let isEnabled):
            let menuItem = ActionMenuItem(title) { [weak self] in self?.perform(command) }
            menuItem.isEnabled = isEnabled
            return menuItem
        }
    }

    /// A colored dot in the title keeps its color, while the image of a disabled item is drawn faded.
    private static func statusTitle(_ title: String, isRunning: Bool) -> NSAttributedString {
        let font = NSFont.menuFont(ofSize: 0)
        let result = NSMutableAttributedString(string: "●  ", attributes: [
            .font: font, .foregroundColor: isRunning ? NSColor.systemGreen : NSColor.systemOrange
        ])
        result.append(NSAttributedString(string: title, attributes: [.font: font, .foregroundColor: NSColor.labelColor]))
        return result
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
        case .showAttention(let page):
            model.page = page
            showWindow()
        case .viewShortcuts:
            model.page = .shortcuts
            showWindow()
        case .reloadConfig:
            model.appState.reloadConfig()
        case .revealConfig:
            model.revealConfig()
        case .quit:
            NSApp.terminate(nil)
        }
    }
}

extension StatusMenuModel.Icon {
    func image(accessibilityDescription: String) -> NSImage? {
        switch self {
        case .normal: return MenuBarMark.image(accessibilityDescription: accessibilityDescription)
        case .paused: return Self.symbol("pause.circle", accessibilityDescription)
        case .attention: return Self.symbol("exclamationmark.triangle", accessibilityDescription)
        }
    }

    private static func symbol(_ name: String, _ accessibilityDescription: String) -> NSImage? {
        let image = NSImage(systemSymbolName: name, accessibilityDescription: accessibilityDescription)
        image?.isTemplate = true
        return image
    }
}
