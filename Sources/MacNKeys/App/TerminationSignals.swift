import Foundation

/// Runs `handler` on the main queue for SIGTERM, SIGINT and SIGHUP, which would otherwise end the process at once.
@MainActor
final class TerminationSignals {
    private let sources: [DispatchSourceSignal]

    init(handler: @escaping @MainActor () -> Void) {
        sources = [SIGTERM, SIGINT, SIGHUP].map { number in
            signal(number, SIG_IGN)
            let source = DispatchSource.makeSignalSource(signal: number, queue: .main)
            source.setEventHandler { MainActor.assumeIsolated(handler) }
            source.resume()
            return source
        }
    }
}
