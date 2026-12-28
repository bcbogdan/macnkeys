/// What importing would do, so that it can be shown before anything is saved.
public struct RemapImportPlan: Equatable, Sendable {
    public var added: [KeyRemap] = []
    /// Already in the config with the same result.
    public var alreadyPresent: [KeyRemap] = []
    /// The config remaps the same key to something else, which is kept.
    public var conflicting: [KeyRemap] = []
    public var unsupported: [KarabinerImportResult.Unsupported]
    public var notes: [String]

    public init(result: KarabinerImportResult, existing: [KeyRemap], devices: [KeyboardDevice] = []) {
        unsupported = result.unsupported
        notes = result.notes

        for var remap in result.remaps {
            let match = existing.first {
                $0.from == remap.from && $0.device == remap.device && $0.layer == remap.layer
            }

            if let match {
                if match.to == remap.to {
                    alreadyPresent.append(remap)
                } else {
                    conflicting.append(remap)
                }
                continue
            }

            if case .device(let vendorID, let productID, nil) = remap.device,
               let device = devices.first(where: { $0.vendorID == vendorID && $0.productID == productID }) {
                remap.device = .device(vendorID: vendorID, productID: productID, name: device.name)
            }
            added.append(remap)
        }
    }
}
