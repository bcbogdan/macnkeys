import AppKit
import Carbon.HIToolbox
import MacNKeysCore
import XCTest
@testable import MacNKeys

/// The app's real window over inert backends and a temporary config. It is ordered in, but fully transparent.
@MainActor
final class WindowHarness {
    let model: AppModel
    let window: MainWindow
    let store: ConfigFileStore
    let hotkeys = InertHotkeys()
    private let controller: MainWindowController
    private let directory: URL

    init(shortcuts: [ShortcutRule] = Fixtures.shortcuts, isConfigValid: Bool = true) throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        store = ConfigFileStore(configURL: directory.appendingPathComponent("config.json"))
        if isConfigValid {
            try store.save(MacNKeysConfig(
                version: 1, shortcuts: shortcuts, pausedApps: ["com.apple.finder", "com.example.missing"],
                remaps: Fixtures.remaps
            ))
        } else {
            try Data("{ broken".utf8).write(to: store.configURL)
        }

        model = AppModel(
            appState: MacNKeysAppState(configStore: store, hotkeyRegistry: HotkeyRegistry(backend: hotkeys)),
            remapController: RemapController(
                backend: NoKeyboards(), store: NoSnapshots(), comboBackend: NoCombos(),
                monitor: NoMonitor(), environment: NoRemapEnvironment(), preferences: InMemoryRemapPreferenceStore()
            ),
            permissions: PermissionsModel(permissions: NoPermissions()),
            loginItem: LoginItemModel(loginItem: MainAppLoginItem()),
            apps: AppDirectory(loadInstalled: { Fixtures.installedApps }),
            readKarabinerConfig: { Fixtures.karabinerConfig }
        )
        _ = NSApplication.shared
        controller = MainWindowController(model: model)
        window = controller.makeWindow()
        window.alphaValue = 0
        window.ignoresMouseEvents = true
        window.orderBack(nil)
        settle()
    }

    func close() {
        window.delegate = nil
        window.close()
        try? FileManager.default.removeItem(at: directory)
    }

    func settle() {
        for _ in 0..<4 {
            window.contentView?.layoutSubtreeIfNeeded()
            window.displayIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.04))
        }
    }

    func press(_ keyCode: Int, _ modifiers: NSEvent.ModifierFlags = []) {
        for type in [NSEvent.EventType.keyDown, .keyUp] {
            window.sendEvent(NSEvent.keyEvent(
                with: type, location: .zero, modifierFlags: modifiers, timestamp: 0, windowNumber: window.windowNumber,
                context: nil, characters: "", charactersIgnoringModifiers: "", isARepeat: false, keyCode: UInt16(keyCode)
            )!)
        }
        settle()
    }

    /// - Parameter point: from the top left corner of the window.
    func click(_ point: CGPoint) {
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            window.sendEvent(NSEvent.mouseEvent(
                with: type, location: CGPoint(x: point.x, y: window.frame.height - point.y), modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil,
                eventNumber: 0, clickCount: 1, pressure: 1
            )!)
        }
        settle()
    }

    struct Element {
        let label: String
        /// On the screen.
        let frame: NSRect
    }

    func accessibilityLabels() -> [String] {
        accessibilityElements().map(\.label)
    }

    func accessibilityElements() -> [Element] {
        // What VoiceOver sets. SwiftUI only builds its accessibility tree when something asks for it.
        // Sent by name because the method is deprecated, although VoiceOver still uses it.
        func enable(_ isEnabled: Bool) {
            NSApp.perform(
                NSSelectorFromString("accessibilitySetValue:forAttribute:"), with: isEnabled, with: "AXEnhancedUserInterface"
            )
        }
        enable(true)
        defer { enable(false) }
        settle()

        func collect(_ element: Any) -> [Element] {
            let element = element as AnyObject
            let label = element.accessibilityLabel?() ?? nil
            let children = element.accessibilityChildren?() ?? nil
            let frame = element.accessibilityFrame?() ?? .zero
            return [label].compactMap { $0.map { Element(label: $0, frame: frame) } } + (children ?? []).flatMap(collect)
        }
        return window.contentView.map(collect) ?? []
    }

    /// The list of the page, which is the largest thing that scrolls.
    func list() throws -> NSScrollView {
        let scrollViews = window.contentView?.descendants(NSScrollView.self) ?? []
        return try XCTUnwrap(scrollViews.max { $0.frame.height < $1.frame.height })
    }

    func focusSearch() throws -> QueryTextField {
        let field = try XCTUnwrap(window.contentView?.firstDescendant(QueryTextField.self))
        window.makeFirstResponder(field)
        settle()
        return field
    }

    var savedShortcutIDs: [String] {
        (try? store.load().shortcuts.map(\.id)) ?? []
    }
}

enum Fixtures {
    static let installedApps = [
        ("Safari", "com.apple.Safari"), ("Mail", "com.apple.mail"), ("Finder", "com.apple.finder")
    ].map { InstalledApp(name: $0.0, bundleID: $0.1) }

    static let actions: [ShortcutAction] = [
        .openApp(bundleId: "com.apple.Safari"), .openApp(bundleId: "com.apple.finder"),
        .openApp(bundleId: "com.apple.mail"), .openApp(bundleId: "com.example.missing"),
        .window(.maximize), .spotify(.next), .openURL("raycast://extensions/a/b/c"), .system(.screenshotTool)
    ]

    static let shortcuts = actions.enumerated().map { index, action in
        ShortcutRule(
            id: "s\(index)", enabled: true, keys: try! KeyChord("option+\(index)"),
            scope: .global(exceptApps: []), action: action
        )
    }

    static let remaps = [
        KeyRemap(id: "caps", from: RemapTrigger(rawValue: "capsLock"), to: .escape),
        KeyRemap(id: "combo", from: RemapTrigger(rawValue: "cmd+escape"), to: .leftControl)
    ]

    static let karabinerConfig = Data(#"""
    {"profiles":[{"selected":true,"simple_modifications":[
      {"from":{"key_code":"right_command"},"to":[{"key_code":"left_control"}]}
    ]}]}
    """#.utf8)
}

private extension NSView {
    func descendants<View: NSView>(_ type: View.Type) -> [View] {
        subviews.flatMap { ($0 as? View).map { [$0] } ?? $0.descendants(type) }
    }

    func firstDescendant<View: NSView>(_ type: View.Type) -> View? {
        for subview in subviews {
            if let match = subview as? View ?? subview.firstDescendant(type) {
                return match
            }
        }
        return nil
    }
}
