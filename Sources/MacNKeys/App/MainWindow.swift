import AppKit
import Carbon.HIToolbox
import SwiftUI

/// The dark window from the design. It also routes the keys of the focused list, because `onKeyPress` needs macOS 14.
final class MainWindow: NSWindow {
    static let defaultSize = NSSize(width: 880, height: 760)
    static let minimumSize = NSSize(width: 680, height: 520)

    private let model: AppModel

    init(model: AppModel) {
        self.model = model
        super.init(
            contentRect: NSRect(origin: .zero, size: Self.defaultSize),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        let content = FullSizeHostingView(rootView: MainView(model: model))
        content.sizingOptions = []

        title = "MacNKeys"
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        appearance = NSAppearance(named: .darkAqua)
        backgroundColor = NSColor(Theme.background)
        contentView = content
        contentMinSize = Self.minimumSize
        isReleasedWhenClosed = false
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

/// Has no safe area. With one, SwiftUI stretches scroll views under the title bar, where they cover the navigation.
private final class FullSizeHostingView<Content: View>: NSHostingView<Content> {
    override var safeAreaInsets: NSEdgeInsets {
        NSEdgeInsets()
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
