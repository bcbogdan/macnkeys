import Darwin

public struct KarabinerDetector: Sendable {
    private let processNames: @Sendable () -> [String]

    public init(processNames: @escaping @Sendable () -> [String] = KarabinerDetector.runningProcessNames) {
        self.processNames = processNames
    }

    /// The daemon that grabs keyboards keeps running after the user quits Karabiner. It only grabs them
    /// while the per-user server is connected, so both have to be there.
    public var isRunning: Bool {
        let names = Set(processNames())
        return !names.isDisjoint(with: ["Karabiner-Core-Service", "karabiner_grabber"])
            && !names.isDisjoint(with: ["Karabiner-Console-User-Server", "karabiner_console_user_server"])
    }

    @Sendable public static func runningProcessNames() -> [String] {
        let capacity = Int(proc_listallpids(nil, 0)) + 64
        var pids = [pid_t](repeating: 0, count: capacity)
        let count = Int(proc_listallpids(&pids, Int32(capacity * MemoryLayout<pid_t>.stride)))
        return pids.prefix(max(count, 0)).compactMap { pid in
            var path = [CChar](repeating: 0, count: 4 * Int(MAXPATHLEN))
            guard proc_pidpath(pid, &path, UInt32(path.count)) > 0 else {
                return nil
            }

            return String(cString: path).split(separator: "/").last.map(String.init)
        }
    }
}
