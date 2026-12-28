import Foundation

/// Applies mappings on top of whatever a keyboard already had, and puts that back afterwards.
/// The snapshot is written before each change, so a crash at any point can be undone on the next launch.
@MainActor
public final class KeyMappingSession {
    private let backend: KeyMappingBackend
    private let store: KeyMappingSnapshotStore
    private let bootSessionID: String
    private var records: [UInt64: KeyMappingSnapshot.Record] = [:]

    public init(
        backend: KeyMappingBackend,
        store: KeyMappingSnapshotStore,
        bootSessionID: String = BootSession.currentID
    ) {
        self.backend = backend
        self.store = store
        self.bootSessionID = bootSessionID
    }

    /// Undoes mappings left behind by a crash.
    public func recover(canRemapCharacters: Bool) throws {
        guard let snapshot = try store.load() else {
            return
        }

        guard snapshot.bootSessionID == bootSessionID else {
            try store.save(nil)
            return
        }

        records = Dictionary(snapshot.records.map { ($0.registryID, $0) }, uniquingKeysWith: { first, _ in first })
        if let error = restoreAll(canRemapCharacters: canRemapCharacters).values.first {
            throw error
        }
    }

    /// - Returns: the mappings left out because they need Input Monitoring.
    public func apply(
        _ mappings: [KeyMapping],
        to registryID: UInt64,
        canRemapCharacters: Bool
    ) throws -> [KeyMapping] {
        let allowed = canRemapCharacters ? mappings : mappings.filter { !$0.requiresInputMonitoring }
        let withheld = canRemapCharacters ? [] : mappings.filter(\.requiresInputMonitoring)

        guard !allowed.isEmpty else {
            try restore(registryID, canRemapCharacters: canRemapCharacters)
            return withheld
        }

        let current = Self.normalized(try backend.mapping(for: registryID))
        let previous = records[registryID]
        let isOurs = previous?.applied.contains(current) ?? false
        let original = isOurs ? previous?.original ?? [] : current
        let effective = Self.overlay(allowed, on: original)

        // macOS ignores the whole list if any entry is not permitted, including one we did not add.
        guard canRemapCharacters || !effective.contains(where: \.requiresInputMonitoring) else {
            throw KeyMappingError.inputMonitoringRequired
        }

        try save(KeyMappingSnapshot.Record(
            registryID: registryID,
            original: original,
            applied: isOurs ? [current, effective] : [effective]
        ))
        try backend.setMapping(effective, for: registryID)

        guard Self.normalized(try backend.mapping(for: registryID)) == effective else {
            throw KeyMappingError.notStored
        }

        try save(KeyMappingSnapshot.Record(registryID: registryID, original: original, applied: [effective]))
        return withheld
    }

    public func restoreAll(canRemapCharacters: Bool) -> [UInt64: Error] {
        records.keys.sorted().reduce(into: [:]) { failures, registryID in
            do {
                try restore(registryID, canRemapCharacters: canRemapCharacters)
            } catch {
                failures[registryID] = error
            }
        }
    }

    private func restore(_ registryID: UInt64, canRemapCharacters: Bool) throws {
        guard let record = records[registryID] else {
            return
        }

        do {
            let current = Self.normalized(try backend.mapping(for: registryID))
            // A different mapping means another tool took over since, so leave it alone.
            if record.applied.contains(current) {
                let canRestore = canRemapCharacters || !record.original.contains(where: \.requiresInputMonitoring)
                try backend.setMapping(canRestore ? record.original : [], for: registryID)
            }
        } catch KeyMappingError.keyboardNotFound {}

        records[registryID] = nil
        try persist()
    }

    private func save(_ record: KeyMappingSnapshot.Record) throws {
        records[record.registryID] = record
        try persist()
    }

    private func persist() throws {
        let sorted = records.values.sorted { $0.registryID < $1.registryID }
        try store.save(sorted.isEmpty ? nil : KeyMappingSnapshot(bootSessionID: bootSessionID, records: sorted))
    }

    private static func overlay(_ mappings: [KeyMapping], on original: [KeyMapping]) -> [KeyMapping] {
        let sources = Set(mappings.map(\.source))
        return normalized(original.filter { !sources.contains($0.source) } + mappings)
    }

    private static func normalized(_ mappings: [KeyMapping]) -> [KeyMapping] {
        mappings.sorted { ($0.source, $0.destination) < ($1.source, $1.destination) }
    }
}
