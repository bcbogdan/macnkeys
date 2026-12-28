import Combine

@MainActor
public final class PermissionsModel: ObservableObject {
    @Published public private(set) var statuses: [PermissionKind: PermissionStatus] = [:]

    /// Called after the user answered a prompt.
    public var onRequest: (() -> Void)?

    private let permissions: SystemPermissions

    public init(permissions: SystemPermissions) {
        self.permissions = permissions
    }

    public func refresh() async {
        for kind in PermissionKind.allCases {
            let status = await permissions.status(of: kind)
            if statuses[kind] != status {
                statuses[kind] = status
            }
        }
    }

    public func request(_ kind: PermissionKind) async {
        await permissions.request(kind)
        await refresh()
        onRequest?()
    }

    public func openSettings(for kind: PermissionKind) {
        permissions.openSettings(for: kind)
    }
}
