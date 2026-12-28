import Foundation

public struct RemapRow: Identifiable, Equatable, Sendable {
    public struct Problem: Equatable, Sendable {
        public var message: String
        /// The remap is not applied at all.
        public var isError: Bool
    }

    public var id: String { remap.id }
    public var remap: KeyRemap
    public var fromParts: [String]
    public var to: String
    /// The keyboard, unless it applies to all, and what is special about it.
    public var detail: String?
    public var spoken: String
    public var problems: [Problem]

    public static func rows(
        for remaps: [KeyRemap],
        issues: [RemapIssue],
        deviceStates: [RemapDeviceState] = [],
        comboState: ComboRemapState = .notNeeded
    ) -> [RemapRow] {
        remaps.map { remap in
            var problems = issues.filter { $0.remapID == remap.id }.map {
                Problem(message: RemapText.explanation(of: $0, in: remaps), isError: $0.severity == .error)
            }

            let unreachable = deviceStates.filter { $0.inapplicableRemapIDs.contains(remap.id) }
            if !unreachable.isEmpty {
                let names = unreachable.map(\.device.displayName).joined(separator: ", ")
                problems.append(Problem(
                    message: "Has no effect on \(names) while F1, F2, etc. are used as standard function keys.",
                    isError: false
                ))
            }

            if remap.enabled, remap.isCombo {
                switch comboState {
                case .needsAccessibility:
                    problems.append(Problem(message: "Needs the Accessibility permission.", isError: true))
                case .failed(let reason):
                    problems.append(Problem(message: reason, isError: true))
                case .notNeeded, .active:
                    break
                }
            }

            var details = remap.device == .all ? [] : [remap.device.displayName(among: deviceStates.map(\.device))]
            if remap.layer == .media {
                details.append("As media key")
            }
            if remap.isCombo {
                details.append("While held")
            }

            return RemapRow(
                remap: remap,
                fromParts: RemapText.parts(of: remap.from),
                to: remap.to.displayName,
                detail: details.isEmpty ? nil : details.joined(separator: " · "),
                spoken: "\(RemapText.spokenTrigger(remap.from)) to \(remap.to.displayName)",
                problems: problems
            )
        }
    }
}

extension KeyboardDevice {
    public var displayName: String {
        isBuiltIn ? "Built-in keyboard" : name
    }

    public var selector: RemapDeviceSelector {
        isBuiltIn ? .builtIn : .device(vendorID: vendorID, productID: productID, name: name)
    }
}

extension RemapDeviceSelector {
    /// Prefers the connected keyboard's own name over the one saved in the config.
    public func displayName(among devices: [KeyboardDevice]) -> String {
        guard case .device(let vendorID, let productID, _) = self,
              let device = devices.first(where: { $0.vendorID == vendorID && $0.productID == productID }) else {
            return displayName
        }

        return device.name
    }
}
