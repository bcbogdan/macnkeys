import MackeysCore

@MainActor
final class NoKeyboards: KeyMappingBackend {
    func keyboards() throws -> [KeyboardDevice] { [] }
    func mapping(for registryID: UInt64) throws -> [KeyMapping] { [] }
    func setMapping(_ mappings: [KeyMapping], for registryID: UInt64) throws {}
}

struct NoSnapshots: KeyMappingSnapshotStore {
    func load() throws -> KeyMappingSnapshot? { nil }
    func save(_ snapshot: KeyMappingSnapshot?) throws {}
}

@MainActor
final class NoCombos: ComboRemapBackend {
    let isRunning = false
    func start(rules: [ComboRule]) throws {}
    func stop() {}
    func releaseHeldModifiers() {}
}

@MainActor
final class NoMonitor: KeyboardChangeMonitoring {
    var onChange: (() -> Void)?
    var onInterruption: (() -> Void)?
    var onAccessibilityChange: (() -> Void)?
    func start() {}
    func stop() {}
}

@MainActor
final class NoRemapEnvironment: RemapEnvironment {
    let isAccessibilityGranted = false
    let canRemapCharacters = false
    let usesStandardFunctionKeys = false
    let isKarabinerRunning = false
    let hasBrokenKeyMapping = false
    func requestAccessibility() {}
    func requestInputMonitoring() {}
}

@MainActor
final class NoPermissions: SystemPermissions {
    func status(of kind: PermissionKind) async -> PermissionStatus { .notRequested }
    func request(_ kind: PermissionKind) async {}
    func openSettings(for kind: PermissionKind) {}
}
