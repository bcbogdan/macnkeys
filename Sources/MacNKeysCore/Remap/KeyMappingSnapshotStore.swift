import Foundation

public struct KeyMappingSnapshot: Codable, Equatable, Sendable {
    public struct Record: Codable, Equatable, Sendable {
        public var registryID: UInt64
        /// What the keyboard had before MacNKeys touched it.
        public var original: [KeyMapping]
        /// Every mapping MacNKeys may have left on the keyboard. Two entries exist only while replacing one with another.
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
    private let url: URL
    private let legacyURL: URL?

    public init(url: URL, legacyURL: URL? = nil) {
        self.url = url
        self.legacyURL = legacyURL
    }

    public init() {
        self.init(
            url: URL.applicationSupportDirectory.appendingPathComponent("MacNKeys/remap-snapshot.json"),
            legacyURL: URL.applicationSupportDirectory.appendingPathComponent(LegacyApp.snapshotPath)
        )
    }

    public func load() throws -> KeyMappingSnapshot? {
        try adoptLegacySnapshot()
        guard FileManager.default.fileExists(atPath: url.path) else {
            return nil
        }

        return try JSONDecoder().decode(KeyMappingSnapshot.self, from: Data(contentsOf: url))
    }

    /// Moved rather than copied, because a snapshot may only be restored once.
    private func adoptLegacySnapshot() throws {
        let fileManager = FileManager.default
        guard let legacyURL, fileManager.fileExists(atPath: legacyURL.path),
              !fileManager.fileExists(atPath: url.path) else {
            return
        }

        try fileManager.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try fileManager.moveItem(at: legacyURL, to: url)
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
