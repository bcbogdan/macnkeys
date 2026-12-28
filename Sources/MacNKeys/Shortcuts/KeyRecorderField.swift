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
        VStack(alignment: .leading, spacing: 6) {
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
        HStack(spacing: 12) {
            combo
            Spacer(minLength: 0)
            Button(action: toggle) {
                RoundedRectangle(cornerRadius: 7)
                    .fill(recorder.isRecording ? Theme.dangerDim : Theme.keycapTop)
                    .frame(width: 32, height: 32)
                    .overlay {
                        RoundedRectangle(cornerRadius: recorder.isRecording ? 1 : 5)
                            .fill(recorder.isRecording ? Theme.danger : Theme.text)
                            .frame(width: recorder.isRecording ? 8 : 10, height: recorder.isRecording ? 8 : 10)
                    }
            }
            .buttonStyle(.plain)
            .help(recorder.isRecording ? "Stop recording" : "Record a key combo")
            .accessibilityLabel(recorder.isRecording ? "Stop recording" : "Record key combo")
            .accessibilityValue(recorder.keys.map(KeyChordText.spoken) ?? "No keys recorded yet")
        }
        .padding(.horizontal, 12)
        .frame(minHeight: 50)
        .background(Theme.raised, in: shape)
        .overlay(shape.strokeBorder(
            recorder.isRecording ? Theme.accent : Theme.border,
            style: StrokeStyle(lineWidth: 1, dash: recorder.isRecording ? [] : [4, 3])
        ))
        .contentShape(shape)
        .onTapGesture(perform: toggle)
    }

    @ViewBuilder private var combo: some View {
        if recorder.isRecording {
            let held = KeyModifier.displayOrder.filter(recorder.heldModifiers.contains)
            if held.isEmpty {
                hint("Press your key combo… Escape cancels, Delete clears.")
            } else {
                Keycaps(parts: held.map(\.symbol) + ["…"], spacing: 5)
            }
        } else if let keys = recorder.keys {
            Keycaps(parts: KeyboardLayoutLabels.parts(for: keys), spacing: 5)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(KeyChordText.spoken(keys))
        } else {
            hint("No keys recorded yet. Click to record.")
        }
    }

    private func hint(_ text: String) -> some View {
        Text(text).font(.system(size: 12.5)).foregroundColor(Theme.textDim)
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: Theme.controlRadius)
    }

    private func toggle() {
        model.send(recorder.isRecording ? .stop : .start)
    }
}
