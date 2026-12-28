import AppKit
import Combine
import Foundation

@MainActor
public final class MacNKeysAppState: ObservableObject {
    /// The last valid config. `nil` until one has loaded.
    @Published public private(set) var loadedConfig: MacNKeysConfig?
    @Published public private(set) var configErrorMessage: String?
    @Published public private(set) var configWarnings: [ConfigWarning] = []
    /// False until a valid config is loaded, and after a failed reload. Every save throws meanwhile.
    @Published public private(set) var canEditConfig = false
    @Published public private(set) var configPath: String?
    @Published public private(set) var pause: ShortcutPause?
    @Published public private(set) var activeBundleID: String?
    @Published public private(set) var activeApplicationName = "Unknown App"
    @Published public private(set) var activeApplicationIcon: NSImage?
    /// The last active app other than MacNKeys, for "Pause in X".
    @Published public private(set) var lastExternalApplication: ActiveApplicationInfo?
    @Published public private(set) var isRecordingShortcut = false
    @Published public private(set) var hotkeyRegistrationFailures: [HotkeyRegistrationFailure] = []
    @Published public private(set) var actionErrorMessage: String?
    /// Why the last edit made in the UI was not saved.
    @Published public var editErrorMessage: String?
    @Published public private(set) var isAccessibilityPermissionGranted: Bool
    @Published public private(set) var activeShortcutCount = 0

    private let configSession: ConfigSession
    private let hotkeyRegistry: HotkeyRegistry?
    private let actionRunner: ActionRunner?
    private let permissionService: PermissionChecking?
    private let configFileWatcher: ConfigFileWatcher?
    private let pauseController: PauseController
    private var cancellables: Set<AnyCancellable> = []
    private(set) var lastActionTask: Task<Void, Never>?

    /// Pass `configStoreError` when creating the store failed, so the reason is shown and saving is refused.
    public init(
        configStore: ConfigFileStore? = nil,
        configStoreError: Error? = nil,
        hotkeyRegistry: HotkeyRegistry? = nil,
        actionRunner: ActionRunner? = nil,
        permissionService: PermissionChecking? = nil,
        configFileWatcher: ConfigFileWatcher? = nil,
        pauseController: PauseController? = nil
    ) {
        self.configSession = ConfigSession(store: configStore, storeError: configStoreError)
        self.hotkeyRegistry = hotkeyRegistry
        self.actionRunner = actionRunner
        self.permissionService = permissionService
        self.configFileWatcher = configFileWatcher
        self.pauseController = pauseController ?? PauseController(store: InMemoryPauseStore())
        self.configPath = configStore?.configURL.path
        self.configErrorMessage = configStoreError?.localizedDescription
        self.isAccessibilityPermissionGranted = permissionService?.isAccessibilityGranted ?? false

        observeHotkeys()
        observePause()

        // Watching first means a change made while loading is still noticed.
        configFileWatcher?.start { [weak self] in
            self?.reloadConfig()
        }
        reloadConfig()
    }

    public var shortcutRules: [ShortcutRule] {
        loadedConfig?.shortcuts ?? []
    }

    public var pausedApps: [String] {
        loadedConfig?.pausedApps ?? []
    }

    public var remaps: [KeyRemap] {
        loadedConfig?.remaps ?? []
    }

    public var isShortcutsEnabled: Bool {
        pause == nil
    }

    public func clearActionError() {
        actionErrorMessage = nil
    }

    public func reloadConfig() {
        guard configSession.hasStore else {
            return
        }

        do {
            try configSession.load()
            configDidChange()
            configErrorMessage = nil
        } catch {
            configErrorMessage = error.localizedDescription
        }

        canEditConfig = configSession.canSave
    }

    public func saveConfig(_ config: MacNKeysConfig) throws {
        do {
            try configSession.save(config)
        } catch ConfigError.changedOnDisk {
            reloadConfig()
            throw ConfigError.changedOnDisk
        }

        configErrorMessage = nil
        configDidChange()
    }

    /// Applies an edit to the current config and saves it.
    func updateConfig(_ edit: (inout MacNKeysConfig) throws -> Void) throws {
        var config = configSession.config
        try edit(&config)
        try saveConfig(config)
    }

    public func activeApplicationDidChange(to bundleID: String?) {
        activeApplicationDidChange(to: bundleID.map { ActiveApplicationInfo(name: $0, bundleID: $0, icon: nil) })
    }

    /// MacNKeys counts as an ordinary app: global shortcuts work while its window is in front, and
    /// rules for the app behind it do not.
    public func activeApplicationDidChange(to info: ActiveApplicationInfo?) {
        activeBundleID = info?.bundleID
        activeApplicationName = info?.name ?? "Unknown App"
        activeApplicationIcon = info?.icon
        pauseController.resumeIfExpired()
        refreshPermissionState()
        refreshHotkeyRegistrations()

        // Leaving the recorder without closing it must not leave every hotkey off.
        if info?.isMacNKeys == false {
            endRecording()
        }
    }

    public func lastExternalApplicationDidChange(to info: ActiveApplicationInfo?) {
        lastExternalApplication = info
    }

    public func pauseShortcuts() {
        pauseController.pauseIndefinitely()
    }

    public func pauseShortcuts(for duration: TimeInterval) {
        pauseController.pause(for: duration)
    }

    public func resumeShortcuts() {
        pauseController.resume()
    }

    /// Releases all hotkeys so the key recorder can receive them. Ends by itself when another app
    /// comes to the front, so watch `isRecordingShortcut` rather than assuming it stays on.
    public func beginRecording() {
        hotkeyRegistry?.beginRecording()
        isRecordingShortcut = true
    }

    public func endRecording() {
        guard isRecordingShortcut else {
            return
        }

        hotkeyRegistry?.endRecording()
        isRecordingShortcut = false
    }

    public func refreshPermissionState() {
        let isGranted = permissionService?.isAccessibilityGranted ?? false
        if isGranted != isAccessibilityPermissionGranted {
            isAccessibilityPermissionGranted = isGranted
        }
    }

    public func requestAccessibilityPermission() {
        permissionService?.requestAccessibilityPermission()
        refreshPermissionState()
    }

    private func observeHotkeys() {
        hotkeyRegistry?.onHotkeyPressed = { [weak self] keyChord in
            self?.hotkeyWasPressed(keyChord)
        }

        hotkeyRegistry?.$registrationFailures
            .sink { [weak self] in self?.hotkeyRegistrationFailures = $0 }
            .store(in: &cancellables)
    }

    private func observePause() {
        pauseController.$pause
            .sink { [weak self] in
                self?.pause = $0
                self?.refreshHotkeyRegistrations()
            }
            .store(in: &cancellables)
    }

    private func configDidChange() {
        let config = configSession.config
        loadedConfig = config
        configWarnings = ConfigValidator().warnings(for: config)
        refreshHotkeyRegistrations()
    }

    private func refreshHotkeyRegistrations() {
        let resolver = ShortcutResolver(config: configSession.config)
        let keyChords = isShortcutsEnabled ? resolver.activeKeyChords(for: activeBundleID) : []
        activeShortcutCount = keyChords.count
        hotkeyRegistry?.refreshRegistrations(nextKeyChords: keyChords)
    }

    private func hotkeyWasPressed(_ keyChord: KeyChord) {
        guard isShortcutsEnabled, !isRecordingShortcut else {
            return
        }

        let resolver = ShortcutResolver(config: configSession.config)
        guard let rule = resolver.rule(toExecuteFor: keyChord, activeBundleID: activeBundleID) else {
            return
        }

        actionErrorMessage = nil
        lastActionTask = Task { await run(rule) }
    }

    private func run(_ rule: ShortcutRule) async {
        do {
            try await actionRunner?.run(rule.action)
        } catch {
            actionErrorMessage = error.localizedDescription
        }

        refreshPermissionState()
    }
}
