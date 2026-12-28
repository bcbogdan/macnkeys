import Foundation

public struct RemapIssue: Equatable, Sendable {
    public enum Severity: Equatable, Sendable {
        case warning
        case error
    }

    public enum Kind: Equatable, Sendable {
        case emptyID
        case duplicateID
        case unknownKey(String)
        case mapsToItself
        case duplicateSource(otherID: String)
        case losesKey(RemapKey, device: RemapDeviceSelector)
        case mediaLayerNeedsFunctionKey
        case unsupportedComboKey
        case comboTargetMustBeModifier
        case comboMustApplyToAllKeyboards
    }

    public var remapID: String
    public var severity: Severity
    public var kind: Kind

    public init(remapID: String, severity: Severity, kind: Kind) {
        self.remapID = remapID
        self.severity = severity
        self.kind = kind
    }

    public var message: String {
        switch kind {
        case .emptyID:
            return "A remap has an empty ID."
        case .duplicateID:
            return "Remap ID \"\(remapID)\" is used more than once."
        case .unknownKey(let name):
            return "Remap \"\(remapID)\" uses unknown key \"\(name)\"."
        case .mapsToItself:
            return "Remap \"\(remapID)\" maps a key to itself."
        case .duplicateSource(let otherID):
            return "Remap \"\(remapID)\" remaps the same key as \"\(otherID)\" on the same keyboard."
        case .losesKey(let key, let device):
            return "Remap \"\(remapID)\" leaves no way to type \(key.displayName) (\(device.displayName))."
        case .mediaLayerNeedsFunctionKey:
            return "Remap \"\(remapID)\" uses the media layer, which only applies to F1 to F12."
        case .unsupportedComboKey:
            return "Remap \"\(remapID)\" uses a key that cannot trigger a combo."
        case .comboTargetMustBeModifier:
            return "Remap \"\(remapID)\" must turn its combo into Control, Shift, Option or Command."
        case .comboMustApplyToAllKeyboards:
            return "Remap \"\(remapID)\" is a combo, so it must apply to all keyboards."
        }
    }
}

public struct RemapValidator: Sendable {
    public init() {}

    public func validate(_ remaps: [KeyRemap]) -> [RemapIssue] {
        let ruleIssues = remaps.flatMap(validate(remap:))
        let invalidIDs = Set(ruleIssues.filter { $0.severity == .error }.map(\.remapID))
        let active = firstWithEachID(remaps.filter { $0.enabled && !invalidIDs.contains($0.id) })
        let sourceIssues = duplicateSources(in: active)
        let duplicateSourceIDs = Set(sourceIssues.map(\.remapID))
        return ruleIssues + duplicateIDs(in: remaps) + sourceIssues
            + lostKeyIssues(in: active.filter { !duplicateSourceIDs.contains($0.id) })
    }

    /// Dropping one rule can take away the only way to type a key that another rule moves, so this
    /// repeats until the rules that remain lose nothing vital.
    private func lostKeyIssues(in remaps: [KeyRemap]) -> [RemapIssue] {
        let issues = lostKeys(in: remaps)
        let errors = issues.filter { $0.severity == .error }
        guard !errors.isEmpty else {
            return issues
        }

        let rejectedIDs = Set(errors.map(\.remapID))
        return errors + lostKeyIssues(in: remaps.filter { !rejectedIDs.contains($0.id) })
    }

    private func firstWithEachID(_ remaps: [KeyRemap]) -> [KeyRemap] {
        var seen = Set<String>()
        return remaps.filter { seen.insert($0.id).inserted }
    }

    /// Drops every rule with an error, so that one bad rule does not disable the rest.
    public func usableRemaps(_ remaps: [KeyRemap]) -> [KeyRemap] {
        let issues = validate(remaps)
        let rejectedIDs = Set(issues.filter { issue in
            guard issue.severity == .error else {
                return false
            }

            if case .duplicateID = issue.kind { return false }
            return true
        }.map(\.remapID))

        return firstWithEachID(remaps.filter { $0.enabled && !rejectedIDs.contains($0.id) })
    }

    private func validate(remap: KeyRemap) -> [RemapIssue] {
        var issues: [RemapIssue] = []

        func add(_ kind: RemapIssue.Kind, _ severity: RemapIssue.Severity = .error) {
            issues.append(RemapIssue(remapID: remap.id, severity: severity, kind: kind))
        }

        if remap.id.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            add(.emptyID)
        }

        for key in [remap.from.key, remap.to] where key.definition == nil {
            add(.unknownKey(key.rawValue))
        }

        guard issues.isEmpty else {
            return issues
        }

        if remap.isCombo {
            if ComboRule.triggerKeyCode(for: remap.from.key) == nil {
                add(.unsupportedComboKey)
            }

            if ComboTarget(key: remap.to) == nil {
                add(.comboTargetMustBeModifier)
            }

            if remap.device != .all {
                add(.comboMustApplyToAllKeyboards)
            }

            return issues
        }

        if remap.from.key == remap.to, !Self.isLayoutCorrection(remap) {
            // On one keyboard this is a useful way to opt out of an "all keyboards" rule.
            add(.mapsToItself, remap.device == .all ? .error : .warning)
        }

        if remap.layer == .media, !Self.mediaRowKeys.contains(remap.from.key) {
            add(.mediaLayerNeedsFunctionKey)
        }

        return issues
    }

    /// These two do something on external ISO keyboards, where the key's HID usage and the character it types differ.
    private static func isLayoutCorrection(_ remap: KeyRemap) -> Bool {
        remap.from.key == .graveAccent || remap.from.key == .nonUSBackslash
    }

    private static let mediaRowKeys = Set((1...12).map { RemapKey(rawValue: "f\($0)") })

    private func duplicateIDs(in remaps: [KeyRemap]) -> [RemapIssue] {
        var seen = Set<String>()
        return remaps.compactMap { remap in
            seen.insert(remap.id).inserted
                ? nil
                : RemapIssue(remapID: remap.id, severity: .error, kind: .duplicateID)
        }
    }

    private struct SourceKey: Hashable {
        var trigger: RemapTrigger
        var device: RemapDeviceSelector
        var layer: FunctionKeyLayer
    }

    private func duplicateSources(in remaps: [KeyRemap]) -> [RemapIssue] {
        var owners: [SourceKey: String] = [:]
        return remaps.compactMap { remap in
            let source = SourceKey(trigger: remap.from, device: remap.device, layer: remap.layer)
            guard let owner = owners[source] else {
                owners[source] = remap.id
                return nil
            }

            return RemapIssue(remapID: remap.id, severity: .error, kind: .duplicateSource(otherID: owner))
        }
    }

    private func lostKeys(in remaps: [KeyRemap]) -> [RemapIssue] {
        let simple = remaps.filter { !$0.isCombo && $0.layer == .standard }
        let general = simple.filter { $0.device == .all }
        var devices: [RemapDeviceSelector] = [.all]
        for remap in simple where !devices.contains(remap.device) {
            devices.append(remap.device)
        }

        var reported = Set<String>()
        return devices.flatMap { device -> [RemapIssue] in
            var rules = Dictionary(general.map { ($0.from.key, $0) }, uniquingKeysWith: { first, _ in first })
            if device != .all {
                for remap in simple.reversed() where remap.device == device {
                    rules[remap.from.key] = remap
                }
            }

            let produced = Set(Self.commonKeys.map { rules[$0]?.to ?? $0 })
            return Self.commonKeys.compactMap { key in
                guard let culprit = rules[key], !Self.canType(key, with: produced) else {
                    return nil
                }

                guard reported.insert(culprit.id).inserted else {
                    return nil
                }

                return RemapIssue(
                    remapID: culprit.id,
                    severity: Self.isVital(key) ? .error : .warning,
                    kind: .losesKey(key, device: device)
                )
            }
        }
    }

    /// Keys that every supported keyboard has, so losing one of them cannot be excused by a duplicate elsewhere.
    private static let commonKeys: [RemapKey] = RemapKeyTable.all.filter { definition in
        switch definition.category {
        case .letter, .digit, .editing:
            return true
        case .punctuation:
            return !["nonUSPound", "nonUSBackslash"].contains(definition.key.rawValue)
        case .modifier:
            return definition.key.rawValue.hasPrefix("left") || [.capsLock, .fn].contains(definition.key)
        case .function, .navigation, .keypad, .media:
            return false
        }
    }.map(\.key)

    private static func canType(_ key: RemapKey, with produced: Set<RemapKey>) -> Bool {
        if key == .capsLock || key == .fn || produced.contains(key) {
            return true
        }

        let rightHanded = key.rawValue.replacingOccurrences(of: "left", with: "right")
        return key.definition?.category == .modifier && produced.contains(RemapKey(rawValue: rightHanded))
    }

    /// Without these the user could be unable to type a password or undo the change.
    private static func isVital(_ key: RemapKey) -> Bool {
        switch key.definition?.category {
        case .letter, .digit:
            return true
        case .editing:
            return !["escape", "tab"].contains(key.rawValue)
        default:
            return false
        }
    }
}
