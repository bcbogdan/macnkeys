import AppKit
import XCTest
@testable import MacNKeysCore

@MainActor
final class SystemServicesTests: XCTestCase {
    func testCatalogIncludesFinderAndSafari() async {
        let apps = await AppCatalogService().loadInstalledApplications()

        XCTAssertTrue(apps.contains { $0.bundleID == "com.apple.finder" })
        XCTAssertTrue(apps.contains { $0.bundleID == "com.apple.Safari" })
        XCTAssertEqual(Set(apps.map(\.bundleID)).count, apps.count)
    }

    func testScreenshotArguments() async throws {
        let recorder = ProcessRecorder()
        let service = screenshots(isGranted: true, recorder: recorder, displays: 2)

        try await service.capture(.area)
        try await service.capture(.window)
        try await service.capture(.screen)

        let calls = await recorder.calls
        let name = ScreenshotService.fileNames(date: Date(timeIntervalSince1970: 0), count: 2)
        XCTAssertEqual(calls, [
            ["-i", "-s", "/shots/\(name[0])"],
            ["-i", "-w", "/shots/\(name[0])"],
            ["/shots/\(name[0])", "/shots/\(name[1])"]
        ])
    }

    func testScreenshotWithoutPermissionAsksAndDoesNotCapture() async {
        let recorder = ProcessRecorder()

        await assertThrows({ try await self.screenshots(isGranted: false, recorder: recorder).capture(.area) }) {
            XCTAssertEqual($0 as? ScreenshotError, .permissionMissing)
        }
        let calls = await recorder.calls
        XCTAssertEqual(calls, [])
    }

    func testCancelledScreenshotIsNotAnErrorButAFailureIs() async throws {
        let cancelled = ProcessRecorder(result: ProcessResult(status: 1, errorOutput: ""))
        try await screenshots(isGranted: true, recorder: cancelled).capture(.area)

        let failed = ProcessRecorder(result: ProcessResult(status: 1, errorOutput: "no display"))
        await assertThrows({ try await self.screenshots(isGranted: true, recorder: failed).capture(.area) }) {
            XCTAssertEqual($0 as? ScreenshotError, .failed("no display"))
        }
    }

    func testProcessReportsStatusAndErrorOutput() async throws {
        let success = try await ProcessResult.running(URL(fileURLWithPath: "/usr/bin/true"), arguments: [])
        XCTAssertEqual(success, ProcessResult(status: 0, errorOutput: ""))

        let failure = try await ProcessResult.running(URL(fileURLWithPath: "/bin/ls"), arguments: ["/does-not-exist"])
        XCTAssertNotEqual(failure.status, 0)
        XCTAssertFalse(failure.errorOutput.isEmpty)
    }

    private func screenshots(isGranted: Bool, recorder: ProcessRecorder, displays: Int = 1) -> ScreenshotService {
        ScreenshotService(
            permission: FakeCapturePermission(isGranted: isGranted),
            run: { await recorder.run($1) },
            directory: { URL(fileURLWithPath: "/shots") },
            displayCount: { displays },
            now: { Date(timeIntervalSince1970: 0) }
        )
    }
}

private struct FakeCapturePermission: ScreenCapturePermission {
    let isGranted: Bool
    func request() {}
}

private actor ProcessRecorder {
    private(set) var calls: [[String]] = []
    private let result: ProcessResult

    init(result: ProcessResult = ProcessResult(status: 0, errorOutput: "")) {
        self.result = result
    }

    func run(_ arguments: [String]) -> ProcessResult {
        calls.append(arguments)
        return result
    }
}
