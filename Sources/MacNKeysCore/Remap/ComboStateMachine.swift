import Carbon
import CoreGraphics
import IOKit.hidsystem

/// The modifier a combo acts as while it is held.
public struct ComboTarget: Equatable, Sendable {
    public var modifier: KeyModifier
    public var keyCode: UInt16
    /// The generic flag plus the left/right bit that real modifier keys also set.
    public var flags: UInt64

    public init?(key: RemapKey) {
        let row: (KeyModifier, Int, Int32)
        switch key.rawValue {
        case "leftControl":
            row = (.ctrl, kVK_Control, NX_DEVICELCTLKEYMASK)
        case "rightControl":
            row = (.ctrl, kVK_RightControl, NX_DEVICERCTLKEYMASK)
        case "leftShift":
            row = (.shift, kVK_Shift, NX_DEVICELSHIFTKEYMASK)
        case "rightShift":
            row = (.shift, kVK_RightShift, NX_DEVICERSHIFTKEYMASK)
        case "leftOption":
            row = (.option, kVK_Option, NX_DEVICELALTKEYMASK)
        case "rightOption":
            row = (.option, kVK_RightOption, NX_DEVICERALTKEYMASK)
        case "leftCommand":
            row = (.cmd, kVK_Command, NX_DEVICELCMDKEYMASK)
        case "rightCommand":
            row = (.cmd, kVK_RightCommand, NX_DEVICERCMDKEYMASK)
        default:
            return nil
        }

        modifier = row.0
        keyCode = UInt16(row.1)
        flags = row.0.genericFlag | UInt64(row.2)
    }
}

public struct ComboRule: Equatable, Sendable {
    public var remapID: String
    public var keyCode: UInt16
    public var modifiers: Set<KeyModifier>
    public var target: ComboTarget

    public init?(remap: KeyRemap) {
        guard
            remap.enabled,
            remap.isCombo,
            let keyCode = Self.triggerKeyCode(for: remap.from.key),
            let target = ComboTarget(key: remap.to)
        else {
            return nil
        }

        remapID = remap.id
        self.keyCode = keyCode
        modifiers = remap.from.modifiers
        self.target = target
    }

    /// Limited to keys whose virtual key code does not depend on the keyboard layout.
    public static func triggerKeyCode(for key: RemapKey) -> UInt16? {
        switch key.rawValue {
        case "escape":
            return UInt16(kVK_Escape)
        case "tab":
            return UInt16(kVK_Tab)
        case "returnKey":
            return UInt16(kVK_Return)
        case "space":
            return UInt16(kVK_Space)
        case "delete":
            return UInt16(kVK_Delete)
        default:
            return nil
        }
    }
}

public struct ComboEvent: Equatable, Sendable {
    public enum Kind: Equatable, Sendable {
        case keyDown(isAutorepeat: Bool)
        case keyUp
        case modifiersChanged
        case pointer
    }

    public var kind: Kind
    public var keyCode: UInt16
    public var flags: UInt64

    public init(kind: Kind, keyCode: UInt16, flags: UInt64) {
        self.kind = kind
        self.keyCode = keyCode
        self.flags = flags
    }
}

public struct ModifierTransition: Equatable, Sendable {
    public var keyCode: UInt16
    public var isDown: Bool
    public var flags: UInt64
}

public struct ComboOutcome: Equatable, Sendable {
    public enum Disposition: Equatable, Sendable {
        case pass
        case suppress
        case rewriteFlags(UInt64)
    }

    /// Modifier events to send before the original event.
    public var transitions: [ModifierTransition] = []
    public var disposition: Disposition = .pass
}

public struct ComboStateMachine: Sendable {
    private struct Hold: Sendable {
        var rule: ComboRule
        /// Trigger modifiers hidden from apps. Releasing and pressing one again makes it visible.
        var hiddenModifiers: Set<KeyModifier>
        /// Real keys for the same modifier, pressed during the hold.
        var realTargetKeys: Set<UInt16> = []
    }

    private enum State: Sendable {
        case idle
        case held(Hold)
        /// The hold was cut short, so the trigger's repeats and key-up must not leak out as the original key.
        case awaitingKeyUp(UInt16)
    }

    /// Interrupt any hold before replacing these.
    public var rules: [ComboRule]
    private var state = State.idle

    public init(rules: [ComboRule]) {
        self.rules = rules
    }

    public var isHolding: Bool {
        if case .held = state { return true }
        return false
    }

    public mutating func handle(_ event: ComboEvent) -> ComboOutcome {
        switch state {
        case .idle:
            return beginHoldIfMatching(event)
        case .awaitingKeyUp(let keyCode):
            return handleAwaitingKeyUp(event, keyCode: keyCode)
        case .held(let hold):
            return handleHeld(event, hold: hold)
        }
    }

    /// Ends a hold whose key-up may never arrive.
    /// - Parameter flags: the modifiers physically held right now.
    public mutating func interrupt(flags: UInt64) -> [ModifierTransition] {
        guard case .held(let hold) = state else {
            return []
        }

        state = .awaitingKeyUp(hold.rule.keyCode)
        return [Self.release(hold, flags: flags)]
    }

    private mutating func beginHoldIfMatching(_ event: ComboEvent) -> ComboOutcome {
        guard
            event.kind == .keyDown(isAutorepeat: false),
            let rule = rules.first(where: {
                $0.keyCode == event.keyCode && $0.modifiers == KeyModifier.held(in: event.flags)
            })
        else {
            return ComboOutcome()
        }

        let hold = Hold(rule: rule, hiddenModifiers: rule.modifiers)
        state = .held(hold)
        return ComboOutcome(
            transitions: [
                ModifierTransition(
                    keyCode: rule.target.keyCode,
                    isDown: true,
                    flags: Self.heldFlags(event.flags, hold: hold)
                )
            ],
            disposition: .suppress
        )
    }

    private mutating func handleAwaitingKeyUp(_ event: ComboEvent, keyCode: UInt16) -> ComboOutcome {
        guard event.keyCode == keyCode else {
            return ComboOutcome()
        }

        switch event.kind {
        case .keyDown(isAutorepeat: true):
            return ComboOutcome(disposition: .suppress)
        case .keyUp:
            state = .idle
            return ComboOutcome(disposition: .suppress)
        case .keyDown(isAutorepeat: false):
            state = .idle
            return beginHoldIfMatching(event)
        case .modifiersChanged, .pointer:
            return ComboOutcome()
        }
    }

    private mutating func handleHeld(_ event: ComboEvent, hold: Hold) -> ComboOutcome {
        var hold = hold

        if event.keyCode == hold.rule.keyCode {
            switch event.kind {
            case .keyDown(isAutorepeat: true):
                return ComboOutcome(disposition: .suppress)
            case .keyUp:
                state = .idle
                return ComboOutcome(
                    transitions: [Self.release(hold, flags: event.flags)],
                    disposition: .suppress
                )
            case .keyDown(isAutorepeat: false):
                // A second press means the key-up was lost.
                state = .idle
                let release = Self.release(hold, flags: event.flags)
                var outcome = beginHoldIfMatching(event)
                outcome.transitions.insert(release, at: 0)
                return outcome
            case .modifiersChanged, .pointer:
                break
            }
        }

        if event.kind == .modifiersChanged {
            hold.hiddenModifiers.formIntersection(KeyModifier.held(in: event.flags))
            if hold.rule.target.modifier.keyCodes.contains(event.keyCode) {
                hold.realTargetKeys.formSymmetricDifference([event.keyCode])
            }
            state = .held(hold)
        }

        return ComboOutcome(disposition: .rewriteFlags(Self.heldFlags(event.flags, hold: hold)))
    }

    private static func heldFlags(_ flags: UInt64, hold: Hold) -> UInt64 {
        hold.hiddenModifiers.reduce(flags) { $0 & ~$1.allFlags } | hold.rule.target.flags
    }

    private static func release(_ hold: Hold, flags: UInt64) -> ModifierTransition {
        let target = hold.rule.target
        // A trigger modifier can only be this same modifier if the user really holds it.
        let isReallyHeld = !hold.realTargetKeys.isEmpty || hold.hiddenModifiers.contains(target.modifier)
        return ModifierTransition(
            keyCode: target.keyCode,
            isDown: false,
            flags: isReallyHeld ? flags : flags & ~target.modifier.allFlags
        )
    }
}

extension KeyModifier {
    static func held(in flags: UInt64) -> Set<KeyModifier> {
        Set(allCases.filter { flags & $0.genericFlag != 0 })
    }

    var genericFlag: UInt64 {
        switch self {
        case .cmd:
            return CGEventFlags.maskCommand.rawValue
        case .option:
            return CGEventFlags.maskAlternate.rawValue
        case .ctrl:
            return CGEventFlags.maskControl.rawValue
        case .shift:
            return CGEventFlags.maskShift.rawValue
        }
    }

    var allFlags: UInt64 {
        switch self {
        case .cmd:
            return genericFlag | UInt64(NX_DEVICELCMDKEYMASK | NX_DEVICERCMDKEYMASK)
        case .option:
            return genericFlag | UInt64(NX_DEVICELALTKEYMASK | NX_DEVICERALTKEYMASK)
        case .ctrl:
            return genericFlag | UInt64(NX_DEVICELCTLKEYMASK | NX_DEVICERCTLKEYMASK)
        case .shift:
            return genericFlag | UInt64(NX_DEVICELSHIFTKEYMASK | NX_DEVICERSHIFTKEYMASK)
        }
    }

    var keyCodes: Set<UInt16> {
        switch self {
        case .cmd:
            return [UInt16(kVK_Command), UInt16(kVK_RightCommand)]
        case .option:
            return [UInt16(kVK_Option), UInt16(kVK_RightOption)]
        case .ctrl:
            return [UInt16(kVK_Control), UInt16(kVK_RightControl)]
        case .shift:
            return [UInt16(kVK_Shift), UInt16(kVK_RightShift)]
        }
    }
}
