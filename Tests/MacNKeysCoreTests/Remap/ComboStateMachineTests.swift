import Carbon
import XCTest
@testable import MacNKeysCore

final class ComboStateMachineTests: XCTestCase {
    private let escape = UInt16(kVK_Escape)
    private let control = UInt16(kVK_Control)
    private let command = UInt16(kVK_Command)
    private let cKey = UInt16(kVK_ANSI_C)
    private let cmd: UInt64 = 0x100008
    private let ctrl: UInt64 = 0x40001
    private let shift: UInt64 = 0x20002
    private let capsLock = CGEventFlags.maskAlphaShift.rawValue

    private func makeMachine() -> ComboStateMachine {
        ComboStateMachine(rules: [ComboRule(remap: RemapFixtures.remap("cmd+escape", "leftControl"))!])
    }

    private func down(_ keyCode: UInt16, _ flags: UInt64, isAutorepeat: Bool = false) -> ComboEvent {
        ComboEvent(kind: .keyDown(isAutorepeat: isAutorepeat), keyCode: keyCode, flags: flags)
    }

    private func up(_ keyCode: UInt16, _ flags: UInt64) -> ComboEvent {
        ComboEvent(kind: .keyUp, keyCode: keyCode, flags: flags)
    }

    private func modifiers(_ keyCode: UInt16, _ flags: UInt64) -> ComboEvent {
        ComboEvent(kind: .modifiersChanged, keyCode: keyCode, flags: flags)
    }

    private func controlUp(_ flags: UInt64) -> ModifierTransition {
        ModifierTransition(keyCode: control, isDown: false, flags: flags)
    }

    private func heldMachine() -> ComboStateMachine {
        var machine = makeMachine()
        XCTAssertEqual(machine.handle(down(escape, cmd)), ComboOutcome(
            transitions: [ModifierTransition(keyCode: control, isDown: true, flags: ctrl)],
            disposition: .suppress
        ))
        XCTAssertTrue(machine.isHolding)
        return machine
    }

    func testOtherKeysBecomeControlShortcutsWhileHeld() {
        var machine = heldMachine()
        XCTAssertEqual(machine.handle(down(cKey, cmd)).disposition, .rewriteFlags(ctrl))
        XCTAssertEqual(machine.handle(up(cKey, cmd)).disposition, .rewriteFlags(ctrl))
        XCTAssertEqual(machine.handle(down(cKey, cmd | shift)).disposition, .rewriteFlags(ctrl | shift))
        XCTAssertEqual(
            machine.handle(ComboEvent(kind: .pointer, keyCode: .max, flags: cmd)).disposition,
            .rewriteFlags(ctrl)
        )
    }

    func testReleasingEscapeFirstGivesCommandBack() {
        var machine = heldMachine()
        XCTAssertEqual(
            machine.handle(up(escape, cmd)),
            ComboOutcome(transitions: [controlUp(cmd)], disposition: .suppress)
        )
        XCTAssertFalse(machine.isHolding)
        XCTAssertEqual(machine.handle(down(cKey, cmd)), ComboOutcome())
    }

    func testReleasingCommandFirstKeepsControlUntilEscapeIsReleased() {
        var machine = heldMachine()
        XCTAssertEqual(machine.handle(modifiers(command, 0)).disposition, .rewriteFlags(ctrl))
        XCTAssertEqual(machine.handle(down(cKey, 0)).disposition, .rewriteFlags(ctrl))
        XCTAssertEqual(
            machine.handle(up(escape, 0)),
            ComboOutcome(transitions: [controlUp(0)], disposition: .suppress)
        )
        XCTAssertEqual(machine.handle(down(cKey, 0)), ComboOutcome())
    }

    func testPressingCommandAgainAddsItToControl() {
        var machine = heldMachine()
        _ = machine.handle(modifiers(command, 0))
        XCTAssertEqual(machine.handle(modifiers(command, cmd)).disposition, .rewriteFlags(ctrl | cmd))
        XCTAssertEqual(machine.handle(down(cKey, cmd)).disposition, .rewriteFlags(ctrl | cmd))
    }

    func testAutorepeatIsSwallowedWhileHeld() {
        var machine = heldMachine()
        for flags in [cmd, 0] {
            XCTAssertEqual(
                machine.handle(down(escape, flags, isAutorepeat: true)),
                ComboOutcome(disposition: .suppress)
            )
        }
        XCTAssertTrue(machine.isHolding)
    }

    func testAutorepeatNeverStartsAHold() {
        var machine = makeMachine()
        XCTAssertEqual(machine.handle(down(escape, cmd, isAutorepeat: true)), ComboOutcome())
        XCTAssertFalse(machine.isHolding)
    }

    func testOnlyTheExactModifiersMatch() {
        for flags in [0, shift, cmd | shift, cmd | ctrl] {
            var machine = makeMachine()
            XCTAssertEqual(machine.handle(down(escape, flags)), ComboOutcome())
            XCTAssertEqual(machine.handle(up(escape, flags)), ComboOutcome())
        }

        var machine = makeMachine()
        _ = machine.handle(down(escape, cmd | capsLock))
        XCTAssertTrue(machine.isHolding)
    }

    func testInterruptionReleasesControlAndSwallowsTheRestOfThePress() {
        var machine = heldMachine()
        XCTAssertEqual(machine.interrupt(flags: cmd), [controlUp(cmd)])
        XCTAssertEqual(machine.interrupt(flags: cmd), [])
        XCTAssertEqual(machine.handle(down(cKey, cmd)), ComboOutcome())
        XCTAssertEqual(machine.handle(down(escape, cmd, isAutorepeat: true)).disposition, .suppress)
        XCTAssertEqual(machine.handle(up(escape, cmd)), ComboOutcome(disposition: .suppress))
        XCTAssertEqual(machine.handle(down(escape, 0)), ComboOutcome())
    }

    func testInterruptionThatMissedTheKeyUpDoesNotBreakTheNextPress() {
        var machine = heldMachine()
        _ = machine.interrupt(flags: 0)
        XCTAssertEqual(machine.handle(down(escape, 0)), ComboOutcome())

        machine = heldMachine()
        _ = machine.interrupt(flags: 0)
        _ = machine.handle(down(escape, cmd))
        XCTAssertTrue(machine.isHolding)
    }

    func testInterruptionStripsControlEvenIfTheSystemReportsIt() {
        var machine = heldMachine()
        XCTAssertEqual(machine.interrupt(flags: cmd | ctrl), [controlUp(cmd)])
    }

    func testLostKeyUpIsRepairedByTheNextEscapePress() {
        var machine = heldMachine()
        XCTAssertEqual(machine.handle(down(escape, 0)), ComboOutcome(transitions: [controlUp(0)]))
        XCTAssertFalse(machine.isHolding)
    }

    func testRealControlKeyStaysDownAfterRelease() {
        var machine = heldMachine()
        _ = machine.handle(modifiers(control, cmd | ctrl))
        XCTAssertEqual(machine.handle(up(escape, cmd | ctrl)).transitions, [controlUp(cmd | ctrl)])

        machine = heldMachine()
        _ = machine.handle(modifiers(control, cmd | ctrl))
        _ = machine.handle(modifiers(control, cmd))
        XCTAssertEqual(machine.handle(up(escape, cmd)).transitions, [controlUp(cmd)])
    }

    func testReplacingRulesAfterAnInterruptionStillSwallowsTheKeyUp() {
        var machine = heldMachine()
        _ = machine.interrupt(flags: cmd)
        machine.rules = []
        XCTAssertEqual(machine.handle(up(escape, cmd)).disposition, .suppress)
        XCTAssertEqual(machine.handle(down(escape, cmd)), ComboOutcome())
    }
}
