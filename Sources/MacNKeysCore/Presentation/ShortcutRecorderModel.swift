import Combine

@MainActor
public protocol HotkeySuspending: AnyObject {
    var isRecordingShortcutPublisher: AnyPublisher<Bool, Never> { get }
    func beginRecording()
    func endRecording()
}

extension MacNKeysAppState: HotkeySuspending {
    public var isRecordingShortcutPublisher: AnyPublisher<Bool, Never> {
        $isRecordingShortcut.eraseToAnyPublisher()
    }
}

/// Keeps hotkeys suspended exactly while its recorder is recording.
@MainActor
public final class ShortcutRecorderModel: ObservableObject {
    @Published public private(set) var recorder: KeyRecorder

    private let suspender: HotkeySuspending
    private var cancellable: AnyCancellable?

    public init(keys: KeyChord?, suspender: HotkeySuspending) {
        recorder = KeyRecorder(keys: keys)
        self.suspender = suspender

        // The hotkeys are already back when this arrives, so there is nothing to end.
        cancellable = suspender.isRecordingShortcutPublisher
            .dropFirst()
            .filter { !$0 }
            .sink { [weak self] _ in self?.recorder.handle(.interrupt) }
    }

    public func send(_ input: KeyRecorder.Input) {
        let wasRecording = recorder.isRecording
        recorder.handle(input)

        if !wasRecording, recorder.isRecording {
            suspender.beginRecording()
        } else if wasRecording, !recorder.isRecording {
            suspender.endRecording()
        }
    }
}
