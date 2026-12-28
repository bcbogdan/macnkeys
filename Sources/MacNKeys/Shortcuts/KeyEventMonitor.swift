import AppKit
import MacNKeysCore
import SwiftUI

/// Sees key presses before menus and buttons do, so that ⌘W, Return and Escape can be recorded.
/// Only covers this app's own events, which needs no permission.
@MainActor
final class KeyEventMonitor {
    weak var window: NSWindow?
    private var token: Any?

    func start(_ send: @escaping @MainActor (KeyRecorder.Input) -> Void) {
        stop()
        token = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .flagsChanged]) { [weak self] event in
            guard let window = self?.window, event.window === window else {
                return event
            }

            if event.type == .flagsChanged {
                send(.modifiersChanged(event.modifierFlags))
            } else if !event.isARepeat {
                send(.keyDown(keyCode: event.keyCode, modifierFlags: event.modifierFlags))
            }
            return nil
        }
    }

    func stop() {
        token.map(NSEvent.removeMonitor)
        token = nil
    }
}

struct WindowReader: NSViewRepresentable {
    let onChange: (NSWindow?) -> Void

    func makeNSView(context: Context) -> NSView {
        ReaderView(onChange: onChange)
    }

    func updateNSView(_ view: NSView, context: Context) {}

    private final class ReaderView: NSView {
        private let onChange: (NSWindow?) -> Void

        init(onChange: @escaping (NSWindow?) -> Void) {
            self.onChange = onChange
            super.init(frame: .zero)
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) {
            fatalError("Not used from a nib")
        }

        override func viewDidMoveToWindow() {
            onChange(window)
        }
    }
}
