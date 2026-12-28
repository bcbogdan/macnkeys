import AppKit
import Carbon.HIToolbox
import SwiftUI

/// The window with the pages in its toolbar. It also routes the keys of the focused list, because `onKeyPress` needs
/// macOS 14.
final class MainWindow: NSWindow, NSToolbarDelegate {
    static let defaultSize = NSSize(width: 880, height: 760)
    static let minimumSize = NSSize(width: 680, height: 560)
    private static let pagesItem = NSToolbarItem.Identifier("Pages")

    private let model: AppModel

    init(model: AppModel, delegate: NSWindowDelegate) {
        self.model = model
        super.init(
            contentRect: NSRect(origin: .zero, size: Self.defaultSize),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        // Before any SwiftUI view is added: those ask for the undo manager, and without a delegate the window makes its own.
        self.delegate = delegate
        let content = NSHostingView(rootView: MainView(model: model))
        content.sizingOptions = []

        title = "Mac n Keys"
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        backgroundColor = NSColor(Theme.background)
        toolbar = makeToolbar()
        toolbarStyle = .unified
        contentView = content
        contentMinSize = Self.minimumSize
        isReleasedWhenClosed = false
    }

    /// The saved frame may come from a version that allowed smaller windows.
    func growToMinimumSize() {
        let size = contentLayoutRect.size
        if size.width < Self.minimumSize.width || size.height < Self.minimumSize.height {
            setContentSize(NSSize(
                width: max(size.width, Self.minimumSize.width), height: max(size.height, Self.minimumSize.height)
            ))
        }
    }

    private func makeToolbar() -> NSToolbar {
        let toolbar = NSToolbar(identifier: "MainWindow")
        toolbar.delegate = self
        toolbar.displayMode = .iconOnly
        toolbar.allowsUserCustomization = false
        toolbar.centeredItemIdentifiers = [Self.pagesItem]
        return toolbar
    }

    func toolbarDefaultItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        [Self.pagesItem]
    }

    func toolbarAllowedItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        [Self.pagesItem]
    }

    func toolbar(
        _ toolbar: NSToolbar,
        itemForItemIdentifier identifier: NSToolbarItem.Identifier,
        willBeInsertedIntoToolbar flag: Bool
    ) -> NSToolbarItem? {
        let item = NSToolbarItem(itemIdentifier: identifier)
        item.label = "Pages"
        item.view = NSHostingView(rootView: NavigationBar(
            model: model, appState: model.appState, remapController: model.remapController
        ))
        return item
    }

    /// AppKit gives a window that appears for the first time a first responder, here the search field. It would keep the
    /// arrow keys from the list.
    override func order(_ place: NSWindow.OrderingMode, relativeTo otherWindow: Int) {
        let isAppearing = !isVisible && place != .out
        super.order(place, relativeTo: otherWindow)
        if isAppearing {
            makeFirstResponder(nil)
        }
    }

    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown, let key = ListKey(event), handle(key) {
            return
        }

        super.sendEvent(event)
    }

    private func handle(_ key: ListKey) -> Bool {
        let editor = firstResponder as? NSTextView
        // Search fields handle these keys themselves, and an input method needs them while composing.
        guard !(editor?.delegate is QueryTextField), editor?.hasMarkedText() != true else {
            return false
        }

        return model.handle(key, isTyping: firstResponder is NSText)
    }

    /// Edit > Select All and Edit > Delete arrive here when no text field wants them.
    @objc override func selectAll(_ sender: Any?) {
        model.selectAll()
    }

    @objc func delete(_ sender: Any?) {
        model.deleteSelection()
    }

    override func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        switch menuItem.action {
        case #selector(delete(_:)): return model.hasSelection && !model.isEditorOpen
        case #selector(selectAll(_:)): return model.page != .settings && !model.isEditorOpen
        default: return super.validateMenuItem(menuItem)
        }
    }
}

private extension ListKey {
    init?(_ event: NSEvent) {
        let modifiers = event.modifierFlags.intersection([.command, .option, .control, .shift])

        switch Int(event.keyCode) {
        case kVK_UpArrow where modifiers.isSubset(of: .shift): self = .move(-1, extending: !modifiers.isEmpty)
        case kVK_DownArrow where modifiers.isSubset(of: .shift): self = .move(1, extending: !modifiers.isEmpty)
        case _ where !modifiers.isEmpty || event.isARepeat: return nil
        case kVK_Return, kVK_ANSI_KeypadEnter: self = .open
        case kVK_Delete, kVK_ForwardDelete: self = .delete
        case kVK_Escape: self = .cancel
        default: return nil
        }
    }
}
