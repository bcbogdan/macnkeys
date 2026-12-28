import Foundation

/// Reports changes to what the config path leads to: in-place writes, atomic replacements, and
/// changes to or behind any symlink on the way.
public final class ConfigFileWatcher {
    private let configURL: URL
    private let debounceInterval: TimeInterval
    /// Guards all mutable state below.
    private let queue = DispatchQueue(label: "macnkeys.config-watcher")
    private var watches: [FileSystemWatch] = []
    private var pendingCheck: DispatchWorkItem?
    private var lastContents: Data?
    private var onChange: (() -> Void)?
    private var generation = 0

    public init(configURL: URL, debounceInterval: TimeInterval = 0.25) {
        self.configURL = configURL
        self.debounceInterval = debounceInterval
    }

    deinit {
        // No queue.sync: the last reference can be released on the queue itself.
        pendingCheck?.cancel()
        watches.forEach { $0.cancel() }
    }

    /// `onChange` is called on the main queue.
    public func start(onChange: @escaping () -> Void) {
        queue.sync {
            reset()
            self.onChange = onChange
            rearm()
            lastContents = try? Data(contentsOf: configURL)
        }
    }

    /// No callback runs after this returns when called on the main thread.
    public func stop() {
        queue.sync { reset() }
    }

    func notifyChangedForTesting() {
        queue.sync { scheduleCheck(isForced: true) }
    }

    private func reset() {
        generation += 1
        pendingCheck?.cancel()
        pendingCheck = nil
        watches.forEach { $0.cancel() }
        watches = []
        onChange = nil
        lastContents = nil
    }

    private func rearm() {
        watches.forEach { $0.cancel() }

        guard let resolved = try? ResolvedConfigPath(configURL) else {
            watches = [configURL.deletingLastPathComponent().path].compactMap(watch(path:))
            return
        }

        watches = resolved.decidingDirectories.union([resolved.target.path]).compactMap(watch(path:))
    }

    private func watch(path: String) -> FileSystemWatch? {
        FileSystemWatch(path: path, queue: queue) { [weak self] in
            self?.scheduleCheck(isForced: false)
        }
    }

    private func scheduleCheck(isForced: Bool) {
        guard onChange != nil else {
            return
        }

        pendingCheck?.cancel()
        let check = DispatchWorkItem { [weak self] in
            self?.check(isForced: isForced)
        }
        pendingCheck = check
        queue.asyncAfter(deadline: .now() + debounceInterval, execute: check)
    }

    private func check(isForced: Bool) {
        // Rearm before reading, so a change made after the read is always reported.
        rearm()
        let contents = try? Data(contentsOf: configURL)
        guard isForced || contents != lastContents else {
            return
        }

        lastContents = contents
        let generation = generation
        DispatchQueue.main.async { [weak self] in
            self?.currentCallback(for: generation)?()
        }
    }

    private func currentCallback(for generation: Int) -> (() -> Void)? {
        queue.sync { generation == self.generation ? onChange : nil }
    }
}
