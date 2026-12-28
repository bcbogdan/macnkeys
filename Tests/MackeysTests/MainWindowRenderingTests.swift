import AppKit
import MackeysCore
import SwiftUI
import XCTest
@testable import Mackeys

/// A missing environment object is a fatal error, so these tests crash instead of failing.
@MainActor
final class MainWindowRenderingTests: XCTestCase {
    func testEverySectionRendersInAWindow() throws {
        let model = try makeModel()
        let window = show(MainView().modelEnvironment(model))
        defer { window.close() }

        for section in SidebarSection.allCases {
            model.section = section
            settle(window)
        }
        model.section = .shortcuts
        settle(window)
    }

    func testShortcutRowsSurviveFilteringAndSelection() throws {
        let model = try makeModel()
        let window = show(MainView().modelEnvironment(model))
        defer { window.close() }

        model.selectedShortcuts = ["app-1"]
        settle(window)
        model.searchText = "maximize"
        settle(window)
        model.searchText = ""
        settle(window)
        window.setContentSize(NSSize(width: 860, height: 500))
        settle(window)
    }

    private func show(_ view: some View) -> NSWindow {
        _ = NSApplication.shared
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 920, height: 620),
            styleMask: [.titled, .resizable],
            backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false
        window.alphaValue = 0
        window.ignoresMouseEvents = true
        window.contentView = NSHostingView(rootView: view)
        window.orderBack(nil)
        settle(window)
        return window
    }

    private func settle(_ window: NSWindow) {
        for _ in 0..<5 {
            window.contentView?.layoutSubtreeIfNeeded()
            window.displayIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        }
    }

    private func makeModel() throws -> AppModel {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: directory) }

        let store = ConfigFileStore(configURL: directory.appendingPathComponent("config.json"))
        try store.save(MackeysConfig(version: 1, shortcuts: try makeShortcuts(), remaps: [
            KeyRemap(id: "caps", from: RemapTrigger(rawValue: "capsLock"), to: RemapKey(rawValue: "escape"))
        ]))

        return AppModel(
            appState: MackeysAppState(configStore: store),
            remapController: RemapController(
                backend: NoKeyboards(), store: NoSnapshots(), comboBackend: NoCombos(),
                monitor: NoMonitor(), environment: NoRemapEnvironment(), preferences: InMemoryRemapPreferenceStore()
            ),
            permissions: PermissionsModel(permissions: NoPermissions()),
            loginItem: LoginItemModel(loginItem: MainAppLoginItem()),
            apps: AppDirectory(loadInstalled: { [] }),
            readKarabinerConfig: { Data() }
        )
    }

    private func makeShortcuts() throws -> [ShortcutRule] {
        let apps = ["com.apple.Safari", "com.apple.finder", "com.apple.mail", "com.example.missing"]
        let others: [ShortcutAction] = [
            .window(.maximize), .spotify(.next), .openURL("raycast://extensions/a/b/c"), .system(.screenshotTool)
        ]
        let actions = apps.map { ShortcutAction.openApp(bundleId: $0) } + others
        return try actions.enumerated().map { index, action in
            ShortcutRule(
                id: "app-\(index)", enabled: true, keys: try KeyChord("option+\(index)"),
                scope: .global(exceptApps: []), action: action
            )
        }
    }
}
