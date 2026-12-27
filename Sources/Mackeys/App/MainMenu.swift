import AppKit
import MackeysCore

/// Without a main menu, standard shortcuts such as Copy, Paste and Undo do nothing.
@MainActor
enum MainMenu {
    static func make(model: AppModel, showWindow: @escaping @MainActor () -> Void) -> NSMenu {
        func show(_ section: SidebarSection) {
            model.section = section
            showWindow()
        }

        let windowMenu = submenu("Window", [
            item("Minimize", #selector(NSWindow.performMiniaturize(_:)), "m"),
            item("Zoom", #selector(NSWindow.performZoom(_:)))
        ])
        NSApp.windowsMenu = windowMenu.submenu

        let mainMenu = NSMenu()
        mainMenu.items = [
            submenu("Mackeys", [
                item("About Mackeys", #selector(NSApplication.orderFrontStandardAboutPanel(_:))),
                .separator(),
                ActionMenuItem("Settings…", key: ",") { show(.general) },
                .separator(),
                item("Hide Mackeys", #selector(NSApplication.hide(_:)), "h"),
                item("Hide Others", #selector(NSApplication.hideOtherApplications(_:)), "h", [.command, .option]),
                item("Show All", #selector(NSApplication.unhideAllApplications(_:))),
                .separator(),
                item("Quit Mackeys", #selector(NSApplication.terminate(_:)), "q")
            ]),
            submenu("File", [
                ActionMenuItem(
                    "New Shortcut…",
                    key: "n",
                    isAvailable: { model.sheet == nil && model.appState.canEditConfig },
                    handler: {
                        showWindow()
                        model.newShortcut()
                    }
                ),
                .separator(),
                item("Close", #selector(NSWindow.performClose(_:)), "w")
            ]),
            submenu("Edit", [
                item("Undo", Selector(("undo:")), "z"),
                item("Redo", Selector(("redo:")), "z", [.command, .shift]),
                .separator(),
                item("Cut", #selector(NSText.cut(_:)), "x"),
                item("Copy", #selector(NSText.copy(_:)), "c"),
                item("Paste", #selector(NSText.paste(_:)), "v"),
                item("Delete", #selector(NSText.delete(_:))),
                item("Select All", #selector(NSText.selectAll(_:)), "a"),
                .separator(),
                ActionMenuItem("Find Shortcut", key: "f", isAvailable: { model.sheet == nil }) {
                    showWindow()
                    model.focusSearch()
                }
            ]),
            submenu("View", SidebarSection.allCases.enumerated().map { index, section in
                ActionMenuItem(section.title, key: "\(index + 1)", isAvailable: { model.sheet == nil }) {
                    show(section)
                }
            }),
            windowMenu
        ]
        return mainMenu
    }

    private static func item(
        _ title: String,
        _ action: Selector,
        _ key: String = "",
        _ modifiers: NSEvent.ModifierFlags = .command
    ) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.keyEquivalentModifierMask = modifiers
        return item
    }

    private static func submenu(_ title: String, _ items: [NSMenuItem]) -> NSMenuItem {
        let menu = NSMenu(title: title)
        menu.items = items
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.submenu = menu
        return item
    }
}
