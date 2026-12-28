import Foundation

public struct ResolvedDeviceMapping: Equatable, Sendable {
    public var mappings: [KeyMapping]
    /// Media-layer rules that cannot be reproduced on this keyboard with the current macOS function-key setting.
    public var inapplicableRemapIDs: [String]
}

public struct RemapResolver: Sendable {
    public init() {}

    /// - Parameter usesStandardFunctionKeys: the "Use F1, F2, etc. keys as standard function keys" setting.
    public func resolve(
        _ remaps: [KeyRemap],
        for device: KeyboardDevice,
        usesStandardFunctionKeys: Bool
    ) -> ResolvedDeviceMapping {
        var chosen: [HIDUsage: (priority: Int, destination: HIDUsage)] = [:]
        var inapplicable: [String] = []

        for remap in remaps where remap.enabled && !remap.isCombo {
            guard
                let specificity = specificity(of: remap.device, for: device),
                let from = remap.from.key.usage,
                let to = remap.to.usage
            else {
                continue
            }

            guard let source = source(
                from,
                layer: remap.layer,
                device: device,
                usesStandardFunctionKeys: usesStandardFunctionKeys
            ) else {
                inapplicable.append(remap.id)
                continue
            }

            // Karabiner runs simple modifications before function-key ones, so the standard layer wins a tie.
            let priority = specificity * 2 + (remap.layer == .standard ? 1 : 0)
            guard priority > (chosen[source]?.priority ?? -1) else {
                continue
            }

            chosen[source] = (priority, destination(to, on: device))
        }

        let mappings = chosen
            .filter { $0.key != $0.value.destination }
            .map { KeyMapping(source: $0.key, destination: $0.value.destination) }
            .sorted { $0.source < $1.source }
        return ResolvedDeviceMapping(mappings: mappings, inapplicableRemapIDs: inapplicable)
    }

    private func specificity(of selector: RemapDeviceSelector, for device: KeyboardDevice) -> Int? {
        switch selector {
        case .all:
            return 0
        case .builtIn:
            return device.isBuiltIn ? 1 : nil
        case .device(let vendorID, let productID, _):
            return device.vendorID == vendorID && device.productID == productID ? 2 : nil
        }
    }

    private func source(
        _ usage: HIDUsage,
        layer: FunctionKeyLayer,
        device: KeyboardDevice,
        usesStandardFunctionKeys: Bool
    ) -> HIDUsage? {
        guard layer == .media else {
            return usage
        }

        if let translated = device.functionKeyMap[usage] {
            return translated
        }

        return usesStandardFunctionKeys ? nil : usage
    }

    /// macOS swaps these two usages after remapping on external ISO keyboards. Built-in ones already send
    /// the usage of the character on the key, so swapping there would make both keys type the same character.
    private func destination(_ usage: HIDUsage, on device: KeyboardDevice) -> HIDUsage {
        guard device.layout == .iso, !device.isBuiltIn else {
            return usage
        }

        switch usage {
        case RemapKey.graveAccent.usage:
            return RemapKey.nonUSBackslash.usage ?? usage
        case RemapKey.nonUSBackslash.usage:
            return RemapKey.graveAccent.usage ?? usage
        default:
            return usage
        }
    }
}
