/// One line per keyboard: connected ones with their state, then others that remaps mention.
public struct KeyboardStatusRow: Identifiable, Equatable, Sendable {
    public enum Status: Equatable, Sendable {
        case off
        case noRemaps
        case active(count: Int)
        case needsInputMonitoring(active: Int, withheld: Int)
        case failed(String)
        case notConnected

        public var label: String {
            switch self {
            case .off: return "Connected, remaps off"
            case .noRemaps: return "Connected, no remaps"
            case .active(let count): return count == 1 ? "1 remap active" : "\(count) remaps active"
            case .needsInputMonitoring(let active, let withheld):
                return "\(active) active, \(withheld) waiting for Input Monitoring"
            case .failed(let reason): return reason
            case .notConnected: return "Not connected"
            }
        }

        fileprivate var severity: Int {
            switch self {
            case .off, .notConnected, .noRemaps: return 0
            case .active: return 1
            case .needsInputMonitoring: return 2
            case .failed: return 3
            }
        }
    }

    public var id: RemapDeviceSelector { selector }
    public var selector: RemapDeviceSelector
    public var name: String
    public var status: Status

    /// - Parameter isRemapping: false while remaps are switched off or blocked.
    public static func rows(
        deviceStates: [RemapDeviceState],
        remaps: [KeyRemap],
        isRemapping: Bool
    ) -> [KeyboardStatusRow] {
        var rows: [KeyboardStatusRow] = []

        // One keyboard can show up as several services, so keep the state that matters most.
        for state in deviceStates {
            let selector = state.device.selector
            let status = Status(state.status, isRemapping: isRemapping)
            if let index = rows.firstIndex(where: { $0.selector == selector }) {
                if status.severity > rows[index].status.severity {
                    rows[index].status = status
                }
            } else {
                rows.append(KeyboardStatusRow(selector: selector, name: state.device.displayName, status: status))
            }
        }

        for selector in remaps.map(\.device) where selector != .all {
            let isConnected = deviceStates.contains { selector.matches($0.device) }
            if !isConnected, !rows.contains(where: { $0.selector == selector }) {
                rows.append(KeyboardStatusRow(selector: selector, name: selector.displayName, status: .notConnected))
            }
        }

        return rows
    }
}

private extension KeyboardStatusRow.Status {
    init(_ status: RemapDeviceState.Status, isRemapping: Bool) {
        switch status {
        case .failed(let reason): self = .failed(reason)
        case _ where !isRemapping: self = .off
        case .unchanged: self = .noRemaps
        case .applied(let count): self = .active(count: count)
        case .needsInputMonitoring(let applied, let withheld):
            self = .needsInputMonitoring(active: applied, withheld: withheld)
        }
    }
}

extension RemapDeviceSelector {
    func matches(_ device: KeyboardDevice) -> Bool {
        switch self {
        case .all: return true
        case .builtIn: return device.isBuiltIn
        case .device(let vendorID, let productID, _):
            return device.vendorID == vendorID && device.productID == productID
        }
    }
}
