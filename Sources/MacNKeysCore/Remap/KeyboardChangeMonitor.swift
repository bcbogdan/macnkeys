import AppKit
import IOKit

@MainActor
public protocol KeyboardChangeMonitoring: AnyObject {
    /// Keyboards may have connected, or the Mac woke up.
    var onChange: (() -> Void)? { get set }
    /// Key-up events may be missed from now on, because of sleep or fast user switching.
    var onInterruption: (() -> Void)? { get set }
    /// Some app gained or lost Accessibility, possibly this one. `onChange` follows once macOS has settled.
    var onAccessibilityChange: (() -> Void)? { get set }

    func start()
    func stop()
}

@MainActor
public final class KeyboardChangeMonitor: NSObject, KeyboardChangeMonitoring {
    public var onChange: (() -> Void)?
    public var onInterruption: (() -> Void)?
    public var onAccessibilityChange: (() -> Void)?

    /// Undocumented, but the only notice macOS gives.
    private static let accessibilityNotification = Notification.Name("com.apple.accessibility.api")
    private var notificationPort: IONotificationPortRef?
    private var iterator: io_iterator_t = IO_OBJECT_NULL
    private var pendingChange: Task<Void, Never>?

    public func start() {
        guard notificationPort == nil, let port = IONotificationPortCreate(kIOMainPortDefault) else {
            return
        }

        notificationPort = port
        IONotificationPortSetDispatchQueue(port, .main)
        IOServiceAddMatchingNotification(
            port,
            kIOFirstMatchNotification,
            IOServiceMatching("IOHIDEventService"),
            { context, iterator in
                KeyboardChangeMonitor.drain(iterator)
                guard let context else {
                    return
                }

                let monitor = Unmanaged<KeyboardChangeMonitor>.fromOpaque(context).takeUnretainedValue()
                MainActor.assumeIsolated {
                    monitor.scheduleChange()
                }
            },
            Unmanaged.passUnretained(self).toOpaque(),
            &iterator
        )
        // The notification is armed only once the existing services have been read.
        Self.drain(iterator)

        let center = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.didWakeNotification, NSWorkspace.sessionDidBecomeActiveNotification] {
            center.addObserver(self, selector: #selector(didResume), name: name, object: nil)
        }
        for name in [NSWorkspace.willSleepNotification, NSWorkspace.sessionDidResignActiveNotification] {
            center.addObserver(self, selector: #selector(willSuspend), name: name, object: nil)
        }
        DistributedNotificationCenter.default().addObserver(
            self,
            selector: #selector(accessibilityDidChange),
            name: Self.accessibilityNotification,
            object: nil,
            suspensionBehavior: .deliverImmediately
        )
    }

    public func stop() {
        NSWorkspace.shared.notificationCenter.removeObserver(self)
        DistributedNotificationCenter.default().removeObserver(self)
        pendingChange?.cancel()
        pendingChange = nil

        if iterator != IO_OBJECT_NULL {
            IOObjectRelease(iterator)
            iterator = IO_OBJECT_NULL
        }

        if let notificationPort {
            IONotificationPortDestroy(notificationPort)
            self.notificationPort = nil
        }
    }

    @objc private func didResume() {
        scheduleChange()
    }

    @objc private func willSuspend() {
        onInterruption?()
    }

    @objc private func accessibilityDidChange() {
        onAccessibilityChange?()
        scheduleChange()
    }

    /// The kernel announces a keyboard before the event system lists it, so check again a little later.
    private func scheduleChange() {
        pendingChange?.cancel()
        pendingChange = Task { [weak self] in
            for delay in [UInt64(500_000_000), 2_000_000_000] {
                guard (try? await Task.sleep(nanoseconds: delay)) != nil else {
                    return
                }

                self?.onChange?()
            }
        }
    }

    nonisolated private static func drain(_ iterator: io_iterator_t) {
        while case let service = IOIteratorNext(iterator), service != IO_OBJECT_NULL {
            IOObjectRelease(service)
        }
    }
}
