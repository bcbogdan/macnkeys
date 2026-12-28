import Combine

/// Feeds remaps from the config to the controller. Pausing shortcuts deliberately plays no part here:
/// keys must not change meaning when an app is paused.
@MainActor
public final class RemapCoordinator {
    private let controller: RemapController
    private var cancellables: Set<AnyCancellable> = []

    public init(appState: MacNKeysAppState, controller: RemapController) {
        self.controller = controller

        appState.$loadedConfig
            .compactMap { $0?.remaps }
            .removeDuplicates()
            .sink { [controller] in controller.start(remaps: $0) }
            .store(in: &cancellables)

        if appState.loadedConfig == nil {
            controller.recoverWithoutStarting()
        }

        appState.$isAccessibilityPermissionGranted
            .removeDuplicates()
            .dropFirst()
            .sink { [controller] _ in controller.refresh() }
            .store(in: &cancellables)
    }

    /// Takes all mappings back. Later config changes are ignored, because the app is quitting.
    public func stop() {
        cancellables = []
        controller.stop()
    }
}
