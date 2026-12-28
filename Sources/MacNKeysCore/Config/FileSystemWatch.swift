import Foundation

/// Watches one file or directory. The descriptor belongs to the dispatch source and is closed by it.
final class FileSystemWatch {
    private let source: DispatchSourceFileSystemObject

    init?(path: String, queue: DispatchQueue, onEvent: @escaping () -> Void) {
        let descriptor = open(path, O_EVTONLY | O_CLOEXEC)
        guard descriptor >= 0 else {
            return nil
        }

        source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: descriptor,
            eventMask: [.write, .extend, .attrib, .rename, .delete, .revoke],
            queue: queue
        )
        source.setEventHandler(handler: onEvent)
        source.setCancelHandler { close(descriptor) }
        source.resume()
    }

    func cancel() {
        source.cancel()
    }
}
