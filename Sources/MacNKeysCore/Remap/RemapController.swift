import Combine
import Foundation

public struct RemapDeviceState: Equatable, Identifiable, Sendable {
    public enum Status: Equatable, Sendable {
        /// No rule applies to this keyboard.
        case unchanged
        case applied(count: Int)
        /// `applied` rules work; `withheld` ones need Input Monitoring.
        case needsInputMonitoring(applied: Int, withheld: Int)
        case failed(String)
    }

    public var id: UInt64 { device.registryID }
    public var device: KeyboardDevice
    public var status: Status
    /// Media-layer rules this keyboard cannot reproduce while F-keys act as standard function keys.
    public var inapplicableRemapIDs: [String]

    public init(device: KeyboardDevice, status: Status, inapplicableRemapIDs: [String] = []) {
        self.device = device
        self.status = status
        self.inapplicableRemapIDs = inapplicableRemapIDs
    }
}

public enum ComboRemapState: Equatable, Sendable {
    case notNeeded
    case active
    case needsAccessibility
    case failed(String)
}

@MainActor
public final class RemapController: ObservableObject {
    /// The user's switch. Off survives a relaunch.
    @Published public private(set) var isEnabled: Bool
    @Published public private(set) var deviceStates: [RemapDeviceState] = []
    @Published public private(set) var comboState: ComboRemapState = .notNeeded
    @Published public private(set) var issues: [RemapIssue] = []
    @Published public private(set) var errorMessage: String?
    @Published public private(set) var isKarabinerRunning = false
    @Published public private(set) var hasBrokenKeyMapping = false

    private let backend: KeyMappingBackend
    private let session: KeyMappingSession
    private let comboBackend: ComboRemapBackend
    private let monitor: KeyboardChangeMonitoring
    private let environment: RemapEnvironment
    private let preferences: RemapPreferenceStoring
    private let validator = RemapValidator()
    private let resolver = RemapResolver()
    private var usableRemaps: [KeyRemap] = []
    private var activeComboRules: [ComboRule] = []
    private var isStarted = false
    private var hasRecovered = false

    public init(
        backend: KeyMappingBackend,
        store: KeyMappingSnapshotStore,
        comboBackend: ComboRemapBackend,
        monitor: KeyboardChangeMonitoring,
        environment: RemapEnvironment,
        preferences: RemapPreferenceStoring,
        bootSessionID: String = BootSession.currentID
    ) {
        self.backend = backend
        self.comboBackend = comboBackend
        self.monitor = monitor
        self.environment = environment
        self.preferences = preferences
        isEnabled = !preferences.isRemappingOff
        session = KeyMappingSession(backend: backend, store: store, bootSessionID: bootSessionID)
    }

    public static func live(permissionService: PermissionChecking) -> RemapController {
        RemapController(
            backend: HIDKeyMappingBackend(),
            store: FileKeyMappingSnapshotStore(),
            comboBackend: EventTapComboBackend(),
            monitor: KeyboardChangeMonitor(),
            environment: SystemRemapEnvironment(permissionService: permissionService),
            preferences: UserDefaultsRemapPreferenceStore()
        )
    }

    /// Undoes anything a crash left behind, then applies `remaps` and keeps them applied.
    public func start(remaps: [KeyRemap]) {
        guard !isStarted else {
            update(remaps: remaps)
            return
        }

        isStarted = true
        setRemaps(remaps)
        monitor.onChange = { [weak self] in self?.refresh() }
        monitor.onInterruption = { [weak self] in self?.comboBackend.releaseHeldModifiers() }
        // macOS can still report the old permission at this point, so stop first and check again in `onChange`.
        monitor.onAccessibilityChange = { [weak self] in self?.stopCombos(state: .notNeeded) }
        monitor.start()

        let recoveryError = recoverFromLastRun()
        refresh()
        errorMessage = errorMessage ?? recoveryError
    }

    /// Safe to call on every config reload; does nothing when the remaps did not change.
    public func update(remaps: [KeyRemap]) {
        let previous = usableRemaps
        setRemaps(remaps)
        if usableRemaps != previous {
            refresh()
        }
    }

    /// True while Karabiner-Elements has the keyboards. Remapping them twice would garble keys, so
    /// nothing is applied until a refresh finds it gone.
    public var isBlockedByKarabiner: Bool {
        isEnabled && isKarabinerRunning
    }

    /// Reapplies everything, or takes it back if remapping is off or Karabiner started. Call after a
    /// permission or function-key setting changed.
    public func refresh() {
        isKarabinerRunning = environment.isKarabinerRunning
        hasBrokenKeyMapping = environment.hasBrokenKeyMapping

        guard isStarted else {
            return
        }

        guard isEnabled, !isKarabinerRunning else {
            releaseEverything()
            return
        }

        refreshKeyboards()
        refreshCombos()
    }

    /// Undoes what a crash left behind without starting. For a launch where the config does not load.
    public func recoverWithoutStarting() {
        guard !isStarted else {
            return
        }

        errorMessage = recoverFromLastRun()
    }

    /// Emergency off switch. Stays off, including across wake, reconnect and relaunch, until `enable()`.
    /// Also works before `start`, so a config that does not load cannot keep a crashed run's mappings on.
    public func disableAll() {
        preferences.isRemappingOff = true
        isEnabled = false
        let recoveryError = recoverFromLastRun()
        releaseEverything()
        errorMessage = errorMessage ?? recoveryError
    }

    public func enable() {
        preferences.isRemappingOff = false
        isEnabled = true
        refresh()
    }

    /// Call when the app quits. Mappings would otherwise stay active until the next restart.
    public func stop() {
        monitor.stop()
        releaseEverything()
        isStarted = false
    }

    private func recoverFromLastRun() -> String? {
        guard !hasRecovered else {
            return nil
        }

        hasRecovered = true
        do {
            try session.recover(canRemapCharacters: environment.canRemapCharacters)
            return nil
        } catch {
            return "Key mappings from the last run could not be undone: \(error.localizedDescription)"
        }
    }

    private func setRemaps(_ remaps: [KeyRemap]) {
        issues = validator.validate(remaps)
        usableRemaps = validator.usableRemaps(remaps)
    }

    private func releaseEverything() {
        comboBackend.stop()
        activeComboRules = []
        comboState = .notNeeded

        let failures = session.restoreAll(canRemapCharacters: environment.canRemapCharacters)
        errorMessage = failures.values.first.map {
            "Some keyboards could not be reset: \($0.localizedDescription)"
        }

        var devices = deviceStates.map(\.device)
        do {
            devices = try backend.keyboards()
        } catch {
            errorMessage = errorMessage ?? error.localizedDescription
        }

        deviceStates = devices.map { device in
            RemapDeviceState(
                device: device,
                status: failures[device.id].map { .failed($0.localizedDescription) } ?? .unchanged,
                inapplicableRemapIDs: []
            )
        }
    }

    private func refreshKeyboards() {
        do {
            deviceStates = try backend.keyboards().map(apply(to:))
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func apply(to device: KeyboardDevice) -> RemapDeviceState {
        let resolved = resolver.resolve(
            usableRemaps,
            for: device,
            usesStandardFunctionKeys: environment.usesStandardFunctionKeys
        )
        var state = RemapDeviceState(
            device: device,
            status: .unchanged,
            inapplicableRemapIDs: resolved.inapplicableRemapIDs
        )

        do {
            let withheld = try session.apply(
                resolved.mappings,
                to: device.registryID,
                canRemapCharacters: environment.canRemapCharacters
            )
            let applied = resolved.mappings.count - withheld.count
            if !withheld.isEmpty {
                state.status = .needsInputMonitoring(applied: applied, withheld: withheld.count)
            } else if applied > 0 {
                state.status = .applied(count: applied)
            }
        } catch {
            state.status = .failed(error.localizedDescription)
        }

        return state
    }

    private func refreshCombos() {
        let rules = usableRemaps.compactMap(ComboRule.init(remap:))

        guard !rules.isEmpty else {
            stopCombos(state: .notNeeded)
            return
        }

        guard environment.isAccessibilityGranted else {
            stopCombos(state: .needsAccessibility)
            return
        }

        guard rules != activeComboRules || !comboBackend.isRunning else {
            return
        }

        do {
            try comboBackend.start(rules: rules)
            activeComboRules = rules
            comboState = .active
        } catch {
            stopCombos(state: .failed(error.localizedDescription))
        }
    }

    private func stopCombos(state: ComboRemapState) {
        comboBackend.stop()
        activeComboRules = []
        comboState = state
    }
}
