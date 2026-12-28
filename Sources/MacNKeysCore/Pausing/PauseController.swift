import Combine
import Foundation

/// Owns the "pause everything" state, including automatic resume of timed pauses.
@MainActor
public final class PauseController: ObservableObject {
    public typealias Scheduler = @MainActor (Date, @escaping @MainActor () -> Void) -> AnyCancellable

    @Published public private(set) var pause: ShortcutPause?

    private let store: PauseStoring
    private let now: () -> Date
    private let schedule: Scheduler
    private var scheduledResume: AnyCancellable?

    public init(
        store: PauseStoring,
        now: @escaping () -> Date = Date.init,
        schedule: @escaping Scheduler = WallClockTimer.schedule
    ) {
        self.store = store
        self.now = now
        self.schedule = schedule
        self.pause = store.pause
        resumeOrRescheduleTimedPause()
    }

    public func pauseIndefinitely() {
        set(.indefinite)
    }

    public func pause(for duration: TimeInterval) {
        guard duration > 0 else {
            return
        }

        set(.until(now().addingTimeInterval(duration)))
    }

    public func resume() {
        set(nil)
    }

    /// Catches a timer that is late, for example right after the Mac wakes up.
    public func resumeIfExpired() {
        if pause?.isExpired(at: now()) == true {
            resume()
        }
    }

    private func set(_ newPause: ShortcutPause?) {
        store.pause = newPause
        pause = newPause
        resumeOrRescheduleTimedPause()
    }

    private func resumeOrRescheduleTimedPause() {
        scheduledResume = nil
        guard case .until(let end) = pause else {
            return
        }

        guard end > now() else {
            resume()
            return
        }

        scheduledResume = schedule(end) { [weak self] in
            self?.resumeOrRescheduleTimedPause()
        }
    }
}

public enum WallClockTimer {
    /// Wall-clock deadlines keep counting during sleep and fire on wake if they passed meanwhile.
    @MainActor
    public static func schedule(at date: Date, action: @escaping @MainActor () -> Void) -> AnyCancellable {
        let timer = DispatchSource.makeTimerSource(queue: .main)
        timer.schedule(wallDeadline: .now() + date.timeIntervalSinceNow)
        timer.setEventHandler {
            MainActor.assumeIsolated(action)
        }
        timer.resume()
        return AnyCancellable { timer.cancel() }
    }
}
