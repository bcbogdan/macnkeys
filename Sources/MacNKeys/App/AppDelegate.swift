import AppKit
import MacNKeysCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var environment: AppEnvironment?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        AppIcon.apply()
        guard LegacyAppGuard.resolve() else {
            return NSApp.terminate(nil)
        }

        LegacyPreferencesMigration().run()
        let environment = AppEnvironment()
        self.environment = environment
        NSApp.mainMenu = MainMenu.make(model: environment.model, showWindow: environment.windowController.show)
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        environment?.refreshSystemState()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        environment?.windowController.show()
        return false
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard environment?.model.isDraftDirty == true else {
            return .terminateNow
        }

        environment?.windowController.show()
        let alert = NSAlert()
        alert.messageText = "Quit without saving your changes?"
        alert.informativeText = "The shortcut or remap you are editing has not been saved."
        alert.addButton(withTitle: "Quit Without Saving")
        alert.addButton(withTitle: "Cancel")
        return alert.runModal() == .alertFirstButtonReturn ? .terminateNow : .terminateCancel
    }

    func applicationWillTerminate(_ notification: Notification) {
        environment?.stop()
    }
}
