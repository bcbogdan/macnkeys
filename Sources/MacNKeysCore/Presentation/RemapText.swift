/// Names keys, triggers and problems of remaps for people. Remap IDs are never shown.
public enum RemapText {
    static func parts(of trigger: RemapTrigger) -> [String] {
        KeyModifier.displayOrder.filter(trigger.modifiers.contains).map(\.symbol) + [trigger.key.displayName]
    }

    static func spokenTrigger(_ trigger: RemapTrigger) -> String {
        let modifiers = KeyModifier.displayOrder.filter(trigger.modifiers.contains).map(\.displayName)
        return (modifiers + [trigger.key.displayName]).joined(separator: " ")
    }

    public static func sentence(_ remap: KeyRemap) -> String {
        let from = parts(of: remap.from).joined(separator: " ")
        let layer = remap.layer == .media ? " (as media key)" : ""
        let hold = remap.isCombo ? " (while held)" : ""
        return "\(from)\(layer) → \(remap.to.displayName)\(hold)"
    }

    public static func explanation(of issue: RemapIssue, in remaps: [KeyRemap]) -> String {
        switch issue.kind {
        case .emptyID:
            return "This remap has no ID in the config file."
        case .duplicateID:
            return "Another remap has the same ID in the config file, so this one is ignored."
        case .unknownKey(let name):
            return "“\(name)” is not a key Mac n Keys knows."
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
