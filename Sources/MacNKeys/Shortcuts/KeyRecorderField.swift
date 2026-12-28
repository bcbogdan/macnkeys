import AppKit
import MacNKeysCore
import SwiftUI

struct KeyRecorderField: View {
    private static let silenceLimit = UInt64(6_000_000_000)

    @ObservedObject var model: ShortcutRecorderModel
    @State private var monitor = KeyEventMonitor()

    private var recorder: KeyRecorder {
        model.recorder
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.s) {
            box
            if let notice = recorder.notice {
                ProblemText(message: notice.message)
            }
        }
        .background(WindowReader { monitor.window = $0 })
        .onChange(of: recorder.isRecording) { isRecording in
            if isRecording {
                monitor.window?.makeFirstResponder(nil)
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

    private var box: some View {
        Button(action: toggle) {
            VStack(spacing: Theme.Space.m) {
                keys.frame(height: Theme.Size.heroKeycap)
                caption
            }
            .frame(maxWidth: .infinity)
            .frame(height: Theme.Size.keyWell)
            .tone(Theme.well)
            .focusOutline(recorder.isRecording)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .motion(Theme.Motion.press, value: recorder)
        .help(recorder.isRecording ? "Stop recording" : "Record a key combo")
        .accessibilityLabel(recorder.isRecording ? "Stop recording" : "Record key combo")
        .accessibilityValue(recorder.keys.map(KeyChordText.spoken) ?? "No keys recorded yet")
    }

    @ViewBuilder private var keys: some View {
        if recorder.isRecording {
            let held = KeyModifier.displayOrder.filter(recorder.heldModifiers.contains).map(\.symbol)
            HStack(spacing: Theme.Space.s) {
                if !held.isEmpty {
                    keycaps(held, look: .pressed)
                }
                Keycap(label: " ", height: Theme.Size.heroKeycap, look: .empty)
            }
        } else if let keys = recorder.keys {
            keycaps(KeyboardLayoutLabels.parts(for: keys), look: .normal)
                .transition(.scale(scale: 0.95).combined(with: .opacity))
        } else {
            keycaps(["⌥", " "], look: .empty)
        }
    }

    /// As large as fits, because a combo can have five keys or a long name.
    private func keycaps(_ parts: [String], look: Keycap.Look) -> some View {
        ViewThatFits(in: .horizontal) {
            Keycaps(parts: parts, height: Theme.Size.heroKeycap, look: look)
            Keycaps(parts: parts, height: Theme.Size.heroKeycap * 0.75, look: look)
            Keycaps(parts: parts, look: look)
        }
    }

    @ViewBuilder private var caption: some View {
        if recorder.isRecording {
            HStack(spacing: 6) {
                Circle().fill(Theme.accentMark).frame(width: 6, height: 6)
                Text("Press keys · Esc cancels, ⌫ clears").foregroundColor(Theme.text)
            }
            .font(Typography.caption)
        } else {
            Text(recorder.keys == nil ? "Click to record keys" : "Click to change")
                .font(Typography.caption)
                .foregroundColor(Theme.textDim)
        }
    }

    private func toggle() {
        model.send(recorder.isRecording ? .stop : .start)
    }
}
