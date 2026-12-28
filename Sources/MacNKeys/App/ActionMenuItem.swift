import AppKit

@MainActor
final class ActionMenuItem: NSMenuItem, NSMenuItemValidation {
    private let handler: @MainActor () -> Void
    private let isAvailable: @MainActor () -> Bool

    init(
        _ title: String,
        key: String = "",
        modifiers: NSEvent.ModifierFlags = .command,
        isAvailable: @escaping @MainActor () -> Bool = { true },
        handler: @escaping @MainActor () -> Void
    ) {
        self.handler = handler
        self.isAvailable = isAvailable
        super.init(title: title, action: #selector(perform(_:)), keyEquivalent: key)
        keyEquivalentModifierMask = modifiers
        target = self
    }

    @available(*, unavailable)
    required init(coder: NSCoder) {
        fatalError("Not used from a nib")
    }

    @objc private func perform(_ sender: Any?) {
        handler()
    }

    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        isAvailable()
    }
}
