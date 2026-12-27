import AppKit
import MackeysCore
import SwiftUI

struct KeyRecorderField: View {
    private static let silenceLimit = UInt64(6_000_000_000)

    @ObservedObject var model: ShortcutRecorderModel
    @State private var monitor = KeyEventMonitor()

    private var recorder: KeyRecorder {
        model.recorder
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            LabeledContent("Shortcut") {
                HStack(spacing: 8) {
                    field
                    if recorder.keys != nil, !recorder.isRecording {
                        Button("Change") { model.send(.start) }
                    }
                }
            }

            if let notice = recorder.notice {
                Label(notice.message, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.primary, .orange)
                    .font(.callout)
                    .fixedSize(horizontal: false, vertical: true)
            } else if recorder.isRecording {
                Text("Escape cancels. Delete clears.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        }
        .background(WindowReader { monitor.window = $0 })
        .onChange(of: recorder.isRecording) { isRecording in
            if isRecording {
                monitor.start(model.send)
            } else {
                monitor.stop()
            }
        }
        .onChange(of: recorder.notice) { notice in
            notice.map { Announcement.post($0.message) }
        }
        .onChange(of: recorder.keys) { keys in
            Announcement.post(keys.map { "Shortcut set to \(KeyChordText.spoken($0))" } ?? "Shortcut cleared")
        }
        .task(id: recorder.isRecording) {
            if recorder.isRecording, (try? await Task.sleep(nanoseconds: Self.silenceLimit)) != nil {
                model.send(.timeout)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didResignKeyNotification)) { notification in
            if notification.object as? NSWindow === monitor.window {
                model.send(.stop)
            }
        }
        .onDisappear {
            model.send(.stop)
            monitor.stop()
        }
    }

    private var field: some View {
        Button {
            model.send(recorder.isRecording ? .stop : .start)
        } label: {
            content
                .frame(minWidth: 150, minHeight: 26)
                .padding(.horizontal, 10)
                .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 6))
                .overlay(
                    RoundedRectangle(cornerRadius: 6).strokeBorder(
                        recorder.isRecording ? Color.accentColor : Color.primary.opacity(0.2),
                        lineWidth: recorder.isRecording ? 2 : 1
                    )
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Shortcut")
        .accessibilityValue(accessibilityValue)
        .accessibilityHint(recorder.isRecording ? "Stops recording" : "Records a new shortcut")
    }

    @ViewBuilder private var content: some View {
        if recorder.isRecording {
            if recorder.heldModifiers.isEmpty {
                Text("Type shortcut…").foregroundStyle(.secondary)
            } else {
                let held = KeyModifier.displayOrder.filter(recorder.heldModifiers.contains)
                Keycaps(parts: held.map(\.symbol) + ["…"], spoken: held.map(\.displayName).joined(separator: " "))
            }
        } else if let keys = recorder.keys {
            Keycaps(parts: KeyboardLayoutLabels.parts(for: keys), spoken: KeyChordText.spoken(keys))
        } else {
            Text("Click to record")
        }
    }

    private var accessibilityValue: String {
        if recorder.isRecording {
            return "Recording"
        }

        return recorder.keys.map(KeyChordText.spoken) ?? "None"
    }
}

/// Sees key presses before menus and buttons do, so that ⌘W, Return and Escape can be recorded.
/// Only covers this app's own events, which needs no permission.
@MainActor
private final class KeyEventMonitor {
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

private struct WindowReader: NSViewRepresentable {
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
