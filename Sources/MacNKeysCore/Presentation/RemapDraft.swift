import Foundation

/// A remap being edited. Combos only work with some keys and on all keyboards, so changing one field
/// can reset others.
public struct RemapDraft: Equatable, Sendable {
    public var enabled = true
    public var from: RemapKey? {
        didSet { dropInvalidChoices() }
    }
    public var modifiers: Set<KeyModifier> = [] {
        didSet { dropInvalidChoices() }
    }
    public var to: RemapKey?
    public var device: RemapDeviceSelector = .all
    /// Replaces what F1 to F12 do as media keys instead of what they do as function keys.
    public var isMediaLayer = false
    /// Also adds the opposite remap.
    public var isSwap = false

    public init(isSwap: Bool = false) {
        self.isSwap = isSwap
    }

    public init(remap: KeyRemap) {
        enabled = remap.enabled
        from = remap.from.key
        modifiers = remap.from.modifiers
        to = remap.to
        device = remap.device
        isMediaLayer = remap.layer == .media
    }

    public var isCombo: Bool {
        !modifiers.isEmpty
    }

    public var canUseMediaLayer: Bool {
        !isCombo && from.map(Self.mediaRowKeys.contains) == true
    }

    public var canSwap: Bool {
        !isCombo && !isMediaLayer && to?.definition?.category != .media
    }

    /// Keys that can start a remap with the current modifiers.
    public var sourceKeys: [RemapKeyDefinition] {
        RemapKeyTable.all.filter { !isCombo || ComboRule.triggerKeyCode(for: $0.key) != nil }
    }

    public var destinationKeys: [RemapKeyDefinition] {
        RemapKeyTable.all.filter { definition in
            (!isCombo || ComboTarget(key: definition.key) != nil) && (!isSwap || definition.category != .media)
        }
    }

    /// Empty while a key is missing. IDs are made unique when the remaps are added.
    public func remaps(id: String? = nil) -> [KeyRemap] {
        guard let from, let to else {
            return []
        }

        let remap = KeyRemap(
            id: id ?? "\(from.rawValue)-to-\(to.rawValue)",
            enabled: enabled,
            from: RemapTrigger(key: from, modifiers: modifiers),
            to: to,
            device: device,
            layer: isMediaLayer ? .media : .standard
        )
        guard isSwap, canSwap, from != to else {
            return [remap]
        }

        var opposite = remap
        opposite.id = "\(to.rawValue)-to-\(from.rawValue)"
        opposite.from = RemapTrigger(key: to)
        opposite.to = from
        return [remap, opposite]
    }

    /// Problems saving would add. Ones that existed before are not this draft's fault.
    public func newIssues(in existing: [KeyRemap], replacingID: String? = nil) -> [RemapDraftIssue] {
        let drafted = remaps(id: replacingID)
        guard !drafted.isEmpty else {
            return []
        }

        var updated = existing
        if let index = existing.firstIndex(where: { $0.id == replacingID }) {
            updated.replaceSubrange(index...index, with: drafted)
        } else {
            // Placeholder IDs, so that a taken one is not reported: it is replaced when saving.
            updated += drafted.enumerated().map { index, remap in
                var remap = remap
                remap.id = "\u{0}draft-\(index)"
                return remap
            }
        }

        let validator = RemapValidator()
        let known = validator.validate(existing)
        var messages = Set<String>()
        return validator.validate(updated).filter { !known.contains($0) }.compactMap { issue in
            let message = RemapText.explanation(of: issue, in: updated)
            guard messages.insert(message).inserted else {
                return nil
            }

            return RemapDraftIssue(message: message, blocksSaving: issue.severity == .error)
        }
    }

    private mutating func dropInvalidChoices() {
        if isCombo {
            device = .all
            isSwap = false
            if let from, ComboRule.triggerKeyCode(for: from) == nil {
                self.from = nil
            }
            if let to, ComboTarget(key: to) == nil {
                self.to = nil
            }
        }

        if !canUseMediaLayer {
            isMediaLayer = false
        }
    }

    private static let mediaRowKeys = Set((1...12).map { RemapKey(rawValue: "f\($0)") })
}

public struct RemapDraftIssue: Equatable, Sendable {
    public var message: String
    public var blocksSaving: Bool
}
