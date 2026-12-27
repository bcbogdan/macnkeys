import AppKit

@MainActor
public final class WorkspaceOpener: AppOpening, URLOpening {
    private let workspace: NSWorkspace

    public init(workspace: NSWorkspace = .shared) {
        self.workspace = workspace
    }

    public func openApplication(bundleID: String, hideIfFrontmost: Bool) async throws {
        let running = runningApplication(bundleID: bundleID)

        if hideIfFrontmost, let running, running.isActive {
            guard running.hide() else {
                throw ActionRunnerError.couldNotHideApp(running.localizedName ?? bundleID)
            }

            return
        }

        // Prefer the running copy's own URL, so a second installed copy is never launched instead.
        guard let url = running?.bundleURL ?? workspace.urlForApplication(withBundleIdentifier: bundleID) else {
            throw ActionRunnerError.appNotFound(bundleID)
        }

        running?.unhide()

        // Also used for running apps: unlike NSRunningApplication.activate, it sends the reopen
        // event that makes an app without visible windows show one.
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = true
        _ = try await workspace.openApplication(at: url, configuration: configuration)
    }

    public func open(_ url: URL, activates: Bool) async throws {
        guard workspace.urlForApplication(toOpen: url) != nil else {
            throw ActionRunnerError.noAppForURL(scheme: url.scheme ?? "")
        }

        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = activates
        _ = try await workspace.open(url, configuration: configuration)
    }

    private func runningApplication(bundleID: String) -> NSRunningApplication? {
        let applications = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID)
            .filter { !$0.isTerminated }
        return applications.first(where: \.isActive) ?? applications.first
    }
}
