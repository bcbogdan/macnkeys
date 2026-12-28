import AppKit

enum ScreenshotKind {
    case area
    case window
    /// Every display, one file each.
    case screen
}

@MainActor
protocol ScreenCapturePermission {
    var isGranted: Bool { get }
    func request()
}

struct SystemScreenCapturePermission: ScreenCapturePermission {
    var isGranted: Bool { CGPreflightScreenCaptureAccess() }

    func request() {
        CGRequestScreenCaptureAccess()
    }
}

@MainActor
struct ScreenshotService {
    private static let tool = URL(fileURLWithPath: "/usr/sbin/screencapture")
    var permission: ScreenCapturePermission = SystemScreenCapturePermission()
    var run: @Sendable (URL, [String]) async throws -> ProcessResult = ProcessResult.running
    var directory: () -> URL = ScreenshotService.preferredDirectory
    var displayCount: () -> Int = { NSScreen.screens.count }
    var now: () -> Date = Date.init

    func capture(_ kind: ScreenshotKind) async throws {
        guard permission.isGranted else {
            permission.request()
            throw ScreenshotError.permissionMissing
        }

        let files = Self.fileNames(date: now(), count: kind == .screen ? max(displayCount(), 1) : 1)
            .map { directory().appendingPathComponent($0).path }
        let result = try await run(Self.tool, Self.options(for: kind) + files)

        // Pressing Escape also exits with an error status, but without a message.
        guard result.status == 0 || result.errorOutput.isEmpty else {
            throw ScreenshotError.failed(result.errorOutput)
        }
    }

    static func options(for kind: ScreenshotKind) -> [String] {
        switch kind {
        case .area: return ["-i", "-s"]
        case .window: return ["-i", "-w"]
        case .screen: return []
        }
    }

    static func fileNames(date: Date, count: Int) -> [String] {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd 'at' HH.mm.ss"
        let base = "Screenshot \(formatter.string(from: date))"
        return (1...count).map { $0 == 1 ? "\(base).png" : "\(base) (\($0)).png" }
    }

    /// The folder chosen in the macOS screenshot options, or the Desktop.
    private static func preferredDirectory() -> URL {
        let desktop = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Desktop", isDirectory: true)
        guard let location = UserDefaults(suiteName: "com.apple.screencapture")?.string(forKey: "location") else {
            return desktop
        }

        let path = (location as NSString).expandingTildeInPath
        var isDirectory: ObjCBool = false
        let exists = FileManager.default.fileExists(atPath: path, isDirectory: &isDirectory)
        return exists && isDirectory.boolValue ? URL(fileURLWithPath: path, isDirectory: true) : desktop
    }
}

enum ScreenshotError: LocalizedError, Equatable {
    case permissionMissing
    case failed(String)

    var errorDescription: String? {
        switch self {
        case .permissionMissing:
            return "Screen Recording permission is required. Allow Mac n Keys in System Settings > Privacy & Security, then relaunch it."
        case .failed(let message):
            return "The screenshot failed: \(message)"
        }
    }
}
