import ApplicationServices
import Carbon
import CoreGraphics
import Foundation

@MainActor
public protocol ComboRemapBackend: AnyObject {
    var isRunning: Bool { get }
    /// Starts, or replaces the rules of a running tap. The caller must have checked Accessibility first,
    /// because creating a tap without it can make macOS show a permission prompt.
    func start(rules: [ComboRule]) throws
    func stop()
    func releaseHeldModifiers()
}

public enum ComboRemapError: LocalizedError, Equatable, Sendable {
    case tapCreationFailed

    public var errorDescription: String? {
        "macOS did not allow Mac n Keys to watch for key combos. Check the Accessibility permission."
    }
}

@MainActor
public final class EventTapComboBackend: ComboRemapBackend {
    private var tap: ComboEventTap?

    public init() {}

    /// False if macOS disabled the tap for good, so that the next refresh replaces it.
    public var isRunning: Bool {
        tap?.isEnabled ?? false
    }

    public func start(rules: [ComboRule]) throws {
        if let tap, tap.isEnabled {
            tap.replaceRules(rules)
            return
        }

        stop()
        guard let tap = ComboEventTap(rules: rules) else {
            throw ComboRemapError.tapCreationFailed
        }

        self.tap = tap
        tap.start()
    }

    public func stop() {
        tap?.stop()
        tap = nil
    }

    public func releaseHeldModifiers() {
        tap?.interrupt()
    }
}

/// Runs on its own thread: every keystroke waits for the tap, so a busy main thread would make typing lag.
/// `lock` guards the state machine; the other stored properties are set before the thread starts.
private final class ComboEventTap: @unchecked Sendable {
    private let lock = NSLock()
    private var machine: ComboStateMachine
    private var isStopped = false
    private var port: CFMachPort?
    private var runLoop: CFRunLoop?
    private var releaseLocation = CGEventTapLocation.cgSessionEventTap

    init?(rules: [ComboRule]) {
        machine = ComboStateMachine(rules: rules)

        // Prefer the earliest tap, so that system shortcuts also see the rewritten modifiers.
        for (location, downstream) in [
            (CGEventTapLocation.cghidEventTap, CGEventTapLocation.cgSessionEventTap),
            (.cgSessionEventTap, .cgAnnotatedSessionEventTap)
        ] {
            port = CGEvent.tapCreate(
                tap: location,
                place: .headInsertEventTap,
                options: .defaultTap,
                eventsOfInterest: Self.eventMask,
                callback: { proxy, type, event, context in
                    guard let context else {
                        return Unmanaged.passUnretained(event)
                    }

                    return Unmanaged<ComboEventTap>.fromOpaque(context).takeUnretainedValue()
                        .handle(proxy: proxy, type: type, event: event)
                },
                userInfo: Unmanaged.passUnretained(self).toOpaque()
            )

            if port != nil {
                releaseLocation = downstream
                return
            }
        }

        return nil
    }

    var isEnabled: Bool {
        port.map { CFMachPortIsValid($0) && CGEvent.tapIsEnabled(tap: $0) } ?? false
    }

    func start() {
        let ready = DispatchSemaphore(value: 0)
        // The thread keeps the tap alive, because the callback holds an unretained pointer to it.
        let thread = Thread { [self] in
            guard let port, let source = CFMachPortCreateRunLoopSource(nil, port, 0) else {
                ready.signal()
                return
            }

            runLoop = CFRunLoopGetCurrent()
            CFRunLoopAddSource(runLoop, source, .commonModes)
            ready.signal()
            CFRunLoopRun()
            CFMachPortInvalidate(port)
        }
        thread.name = "MacNKeys combo remaps"
        thread.qualityOfService = .userInteractive
        thread.start()
        ready.wait()
    }

    func stop() {
        lock.withLock { isStopped = true }
        if let port {
            CGEvent.tapEnable(tap: port, enable: false)
        }
        interrupt()

        if let runLoop {
            CFRunLoopPerformBlock(runLoop, CFRunLoopMode.commonModes.rawValue) {
                CFRunLoopStop(CFRunLoopGetCurrent())
            }
            CFRunLoopWakeUp(runLoop)
        }
    }

    func replaceRules(_ rules: [ComboRule]) {
        interrupt()
        lock.withLock {
            machine.rules = rules
        }
    }

    func interrupt() {
        let flags = CGEventSource.flagsState(.hidSystemState).rawValue
        let transitions = lock.withLock {
            machine.interrupt(flags: flags)
        }
        for event in transitions.compactMap(Self.makeEvent) {
            event.post(tap: releaseLocation)
        }
    }

    private var isHolding: Bool {
        lock.withLock { machine.isHolding }
    }

    private func handle(proxy: CGEventTapProxy, type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            interrupt()
            reenable()
            return nil
        }

        guard let comboEvent = Self.comboEvent(type: type, event: event) else {
            return Unmanaged.passUnretained(event)
        }

        let (outcome, beganHold) = lock.withLock {
            // Events already queued when the tap stopped must not start a hold that nothing would end.
            guard !isStopped else {
                return (ComboOutcome(), false)
            }

            let wasHolding = machine.isHolding
            let outcome = machine.handle(comboEvent)
            return (outcome, machine.isHolding && !wasHolding)
        }

        if beganHold {
            watchForSecureInput()
        }

        for transition in outcome.transitions.compactMap(Self.makeEvent) {
            transition.tapPostEvent(proxy)
        }

        switch outcome.disposition {
        case .pass:
            return Unmanaged.passUnretained(event)
        case .suppress:
            return nil
        case .rewriteFlags(let flags):
            event.flags = CGEventFlags(rawValue: flags)
            return Unmanaged.passUnretained(event)
        }
    }

    /// A tap that outlives its permission blocks all input, so it must stay off once Accessibility is gone.
    private func reenable() {
        guard let port, AXIsProcessTrusted() else {
            return
        }

        CGEvent.tapEnable(tap: port, enable: true)
        // `stop` may have run in the meantime.
        if lock.withLock({ isStopped }) {
            CGEvent.tapEnable(tap: port, enable: false)
        }
    }

    /// Password fields hide keyboard events from taps without any notification, so the key-up would be missed.
    private func watchForSecureInput() {
        let interval = 0.25
        let timer = CFRunLoopTimerCreateWithHandler(nil, CFAbsoluteTimeGetCurrent() + interval, interval, 0, 0) {
            [weak self] timer in
            guard let self, self.isHolding else {
                CFRunLoopTimerInvalidate(timer)
                return
            }

            if IsSecureEventInputEnabled() {
                self.interrupt()
            }
        }
        CFRunLoopAddTimer(CFRunLoopGetCurrent(), timer, .commonModes)
    }

    private static let pointerTypes: [CGEventType] = [
        .leftMouseDown, .leftMouseUp, .leftMouseDragged,
        .rightMouseDown, .rightMouseUp, .rightMouseDragged,
        .otherMouseDown, .otherMouseUp, .otherMouseDragged,
        .scrollWheel
    ]

    private static let eventMask = ([.keyDown, .keyUp, .flagsChanged] + pointerTypes)
        .reduce(CGEventMask(0)) { $0 | CGEventMask(1) << $1.rawValue }

    private static func comboEvent(type: CGEventType, event: CGEvent) -> ComboEvent? {
        let kind: ComboEvent.Kind
        switch type {
        case .keyDown:
            kind = .keyDown(isAutorepeat: event.getIntegerValueField(.keyboardEventAutorepeat) != 0)
        case .keyUp:
            kind = .keyUp
        case .flagsChanged:
            kind = .modifiersChanged
        default:
            guard pointerTypes.contains(type) else {
                return nil
            }

            return ComboEvent(kind: .pointer, keyCode: .max, flags: event.flags.rawValue)
        }

        return ComboEvent(
            kind: kind,
            keyCode: UInt16(truncatingIfNeeded: event.getIntegerValueField(.keyboardEventKeycode)),
            flags: event.flags.rawValue
        )
    }

    private static func makeEvent(_ transition: ModifierTransition) -> CGEvent? {
        let event = CGEvent(keyboardEventSource: nil, virtualKey: transition.keyCode, keyDown: transition.isDown)
        event?.type = .flagsChanged
        event?.flags = CGEventFlags(rawValue: transition.flags)
        return event
    }
}
