import AppKit
import MacNKeysCore

/// Both apps would register the same hotkeys and remap the same keys, so they must not run together.
@MainActor
enum LegacyAppGuard {
    private static let quitTimeout: TimeInterval = 10

    /// - Returns: whether MacNKeys may start.
    static func resolve() -> Bool {
        while let app = NSRunningApplication.runningApplications(withBundleIdentifier: LegacyApp.bundleID).first {
            NSApp.activate(ignoringOtherApps: true)
            let alert = NSAlert()
            alert.messageText = "\(LegacyApp.name), the old version of this app, is still running."
            alert.informativeText = "Both would react to the same shortcuts. Mac n Keys can start once \(LegacyApp.name) has quit."
            alert.addButton(withTitle: "Quit \(LegacyApp.name)")
            alert.addButton(withTitle: "Quit Mac n Keys")
            guard alert.runModal() == .alertFirstButtonReturn else {
                return false
            }

            app.terminate()
            let deadline = Date().addingTimeInterval(quitTimeout)
            while !app.isTerminated, Date() < deadline {
                RunLoop.main.run(until: Date().addingTimeInterval(0.1))
            }
        }
        return true
    }
}
