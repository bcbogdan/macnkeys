import Foundation

struct ProcessResult: Equatable, Sendable {
    var status: Int32
    var errorOutput: String

    /// Runs an executable directly, without a shell, and waits for it without blocking a thread.
    @Sendable
    static func running(_ executable: URL, arguments: [String]) async throws -> ProcessResult {
        let process = Process()
        let errorPipe = Pipe()
        process.executableURL = executable
        process.arguments = arguments
        process.standardOutput = FileHandle.nullDevice
        process.standardError = errorPipe

        return try await withCheckedThrowingContinuation { continuation in
            process.terminationHandler = { process in
                let output = errorPipe.fileHandleForReading.readDataToEndOfFile()
                continuation.resume(returning: ProcessResult(
                    status: process.terminationStatus,
                    errorOutput: String(decoding: output, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
                ))
            }

            do {
                try process.run()
            } catch {
                process.terminationHandler = nil
                continuation.resume(throwing: error)
            }
        }
    }
}
