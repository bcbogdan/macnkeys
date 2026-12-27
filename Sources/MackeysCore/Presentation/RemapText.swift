/// Names keys, triggers and problems of remaps for people. Remap IDs are never shown.
public enum RemapText {
    public static func trigger(_ trigger: RemapTrigger, layer: FunctionKeyLayer) -> String {
        let modifiers = KeyModifier.displayOrder.filter(trigger.modifiers.contains).map(\.symbol)
        let name = (modifiers + [trigger.key.displayName]).joined(separator: " ")
        return layer == .media ? "\(name) (as media key)" : name
    }

    public static func spokenTrigger(_ trigger: RemapTrigger, layer: FunctionKeyLayer) -> String {
        let modifiers = KeyModifier.displayOrder.filter(trigger.modifiers.contains).map(\.displayName)
        let name = (modifiers + [trigger.key.displayName]).joined(separator: " ")
        return layer == .media ? "\(name) as media key" : name
    }

    public static func destination(of remap: KeyRemap) -> String {
        remap.isCombo ? "\(remap.to.displayName) (while held)" : remap.to.displayName
    }

    public static func sentence(_ remap: KeyRemap) -> String {
        "\(trigger(remap.from, layer: remap.layer)) → \(destination(of: remap))"
    }

    public static func explanation(of issue: RemapIssue, in remaps: [KeyRemap]) -> String {
        switch issue.kind {
        case .emptyID:
            return "This remap has no ID in the config file."
        case .duplicateID:
            return "Another remap has the same ID in the config file, so this one is ignored."
        case .unknownKey(let name):
            return "“\(name)” is not a key Mackeys knows."
        case .mapsToItself:
            return "This leaves the key unchanged. That is only useful to undo a remap for all keyboards on one keyboard."
        case .duplicateSource(let otherID):
            let other = remaps.first { $0.id == otherID }.map { " to \($0.to.displayName)" } ?? ""
            return "This key is already remapped\(other) on the same keyboard."
        case .losesKey(let key, let device):
            return "This leaves no way to type \(key.displayName) (\(device.displayName))."
        case .mediaLayerNeedsFunctionKey:
            return "Only F1 to F12 can be remapped as media keys."
        case .unsupportedComboKey:
            return "Combos work with Escape, Tab, Return, Space and Delete."
        case .comboTargetMustBeModifier:
            return "A combo can only become Control, Shift, Option or Command."
        case .comboMustApplyToAllKeyboards:
            return "A combo always applies to all keyboards."
        }
    }
}
