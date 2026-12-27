import Foundation

public struct KeyMappingSnapshot: Codable, Equatable, Sendable {
    public struct Record: Codable, Equatable, Sendable {
        public var registryID: UInt64
        /// What the keyboard had before Mackeys touched it.
        public var original: [KeyMapping]
        /// Every mapping Mackeys may have left on the keyboard. Two entries exist only while replacing one with another.
        public var applied: [[KeyMapping]]
    }

    /// Registry IDs are only meaningful within one boot, and mappings do not survive a restart either.
    public var bootSessionID: String
    public var records: [Record]
}

public protocol KeyMappingSnapshotStore {
    func load() throws -> KeyMappingSnapshot?
    func save(_ snapshot: KeyMappingSnapshot?) throws
}

public struct FileKeyMappingSnapshotStore: KeyMappingSnapshotStore {
    public let url: URL

    public init(url: URL) {
        self.url = url
    }

    public init() {
        self.init(url: URL.applicationSupportDirectory.appendingPathComponent("Mackeys/remap-snapshot.json"))
    }

    public func load() throws -> KeyMappingSnapshot? {
        guard FileManager.default.fileExists(atPath: url.path) else {
            return nil
        }

        return try JSONDecoder().decode(KeyMappingSnapshot.self, from: Data(contentsOf: url))
    }

    public func save(_ snapshot: KeyMappingSnapshot?) throws {
        guard let snapshot else {
            if FileManager.default.fileExists(atPath: url.path) {
                try FileManager.default.removeItem(at: url)
            }

            return
        }

        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try JSONEncoder().encode(snapshot).write(to: url, options: .atomic)
    }
}

public enum BootSession {
    public static var currentID: String {
        var size = 0
        sysctlbyname("kern.bootsessionuuid", nil, &size, nil, 0)
        var buffer = [CChar](repeating: 0, count: max(size, 1))
        sysctlbyname("kern.bootsessionuuid", &buffer, &size, nil, 0)
        return String(cString: buffer)
    }
}
