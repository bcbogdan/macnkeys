import AppKit
import Combine
import MacNKeysCore

/// Builds the app's live object graph and connects it, independent of any window or menu being shown.
@MainActor
final class AppEnvironment {
    let model: AppModel
    let windowController: MainWindowController

    private let statusItemController: StatusItemController
    private let remapCoordinator: RemapCoordinator
    private let activeApplicationMonitor = ActiveApplicationMonitor()
    private var terminationSignals: TerminationSignals?
    private var cancellables: Set<AnyCancellable> = []

    init() {
        let configStore = Result { try ConfigFileStore() }
        let permissionService = PermissionService()
        let opener = WorkspaceOpener()

        let appState = MacNKeysAppState(
            configStore: try? configStore.get(),
            configStoreError: configStore.failure,
            hotkeyRegistry: HotkeyRegistry(backend: CarbonHotkeyBackend()),
            actionRunner: ActionRunner(
                appOpener: opener,
                urlOpener: opener,
                windowManager: WindowActionRunner(permissionService: permissionService),
                spotify: SpotifyActionRunner(),
                system: SystemActionRunner(appOpener: opener)
            ),
            permissionService: permissionService,
            configFileWatcher: (try? configStore.get()).map { ConfigFileWatcher(configURL: $0.configURL) },
            pauseController: PauseController(store: UserDefaultsPauseStore())
        )
        let remapController = RemapController.live(permissionService: permissionService)

        model = AppModel(
            appState: appState,
            remapController: remapController,
            permissions: PermissionsModel(permissions: LiveSystemPermissions(permissionService: permissionService)),
            loginItem: LoginItemModel(loginItem: MainAppLoginItem()),
            apps: AppDirectory(),
            readKarabinerConfig: { try Data(contentsOf: KarabinerImporter.defaultConfigURL) }
        )
        windowController = MainWindowController(model: model)
        statusItemController = StatusItemController(model: model, showWindow: windowController.show)
        remapCoordinator = RemapCoordinator(appState: appState, controller: remapController)

        activeApplicationMonitor.$activeApplicationInfo
            .sink { appState.activeApplicationDidChange(to: $0) }
            .store(in: &cancellables)
        activeApplicationMonitor.$lastExternalApplicationInfo
            .sink { appState.lastExternalApplicationDidChange(to: $0) }
            .store(in: &cancellables)

        model.permissions.onRequest = { [weak self] in self?.refreshSystemState() }
        // Key mappings outlive the process, so these signals must not end it before they are undone.
        terminationSignals = TerminationSignals { [weak self] in
            self?.stop()
            exit(0)
        }
    }

    /// Picks up what may have changed in System Settings or by quitting Karabiner.
    func refreshSystemState() {
        model.appState.refreshPermissionState()
        model.remapController.refresh()
        model.loginItem.refresh()
        Task { await model.permissions.refresh() }
    }

    func stop() {
        remapCoordinator.stop()
    }
}

private extension Result {
    var failure: Failure? {
        if case .failure(let error) = self {
            return error
        }

        return nil
    }
}
