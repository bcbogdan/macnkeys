import AppKit

@MainActor
public final class SystemActionRunner: SystemActionPerforming {
    private static let screenshotAppBundleID = "com.apple.screenshot.launcher"
    private let appOpener: AppOpening
    private let screenshots: ScreenshotService

    public convenience init(appOpener: AppOpening) {
        self.init(appOpener: appOpener, screenshots: ScreenshotService())
    }

    init(appOpener: AppOpening, screenshots: ScreenshotService) {
        self.appOpener = appOpener
        self.screenshots = screenshots
    }

    public func perform(_ action: SystemAction) async throws {
        switch action {
        case .screenshotTool:
            try await appOpener.openApplication(bundleID: Self.screenshotAppBundleID, hideIfFrontmost: false)
        case .screenshotArea:
            try await screenshots.capture(.area)
        case .screenshotWindow:
            try await screenshots.capture(.window)
        case .screenshotScreen:
            try await screenshots.capture(.screen)
        }
    }
}
