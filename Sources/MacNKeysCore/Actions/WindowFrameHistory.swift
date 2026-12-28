import CoreGraphics

/// Remembers where each window was before MacNKeys moved it.
struct WindowFrameHistory {
    private struct Entry {
        var windowID: AnyHashable
        var original: CGRect
        var placed: CGRect
    }

    private static let capacity = 100
    private static let tolerance: CGFloat = 2
    private var entries: [Entry] = []

    /// A run of placements keeps the frame from before the first one. Once the user moves the window
    /// themselves, their frame becomes the one to restore.
    mutating func recordPlacement(of windowID: AnyHashable, from current: CGRect, to placed: CGRect) {
        let previous = removeEntry(for: windowID)
        let original = previous.flatMap { Self.isSame($0.placed, current) ? $0.original : nil } ?? current
        entries.append(Entry(windowID: windowID, original: original, placed: placed))

        if entries.count > Self.capacity {
            entries.removeFirst()
        }
    }

    func originalFrame(of windowID: AnyHashable) -> CGRect? {
        entries.first { $0.windowID == windowID }?.original
    }

    mutating func forget(_ windowID: AnyHashable) {
        _ = removeEntry(for: windowID)
    }

    private mutating func removeEntry(for windowID: AnyHashable) -> Entry? {
        entries.firstIndex { $0.windowID == windowID }.map { entries.remove(at: $0) }
    }

    private static func isSame(_ lhs: CGRect, _ rhs: CGRect) -> Bool {
        abs(lhs.minX - rhs.minX) <= tolerance && abs(lhs.minY - rhs.minY) <= tolerance
            && abs(lhs.width - rhs.width) <= tolerance && abs(lhs.height - rhs.height) <= tolerance
    }
}
