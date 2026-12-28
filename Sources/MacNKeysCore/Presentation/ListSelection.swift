/// Which rows of a list are selected, with the same click and arrow key rules as a native table.
///
/// `order` is always the IDs of the visible rows, so that rows hidden by a filter are never acted on.
public struct ListSelection: Equatable, Sendable {
    public private(set) var ids: Set<String> = []
    /// The row the arrow keys move from.
    public private(set) var cursor: String?
    /// The fixed end of a range that is being extended.
    private var anchor: String?

    public init() {}

    public mutating func select(_ id: String) {
        ids = [id]
        cursor = id
        anchor = id
    }

    public mutating func toggle(_ id: String) {
        if ids.remove(id) == nil {
            ids.insert(id)
        }
        cursor = id
        anchor = id
    }

    public mutating func extend(to id: String, in order: [String]) {
        guard let end = order.firstIndex(of: id) else {
            return
        }

        let start = anchor.flatMap(order.firstIndex(of:)) ?? end
        anchor = order[start]
        cursor = id
        ids = Set(order[min(start, end)...max(start, end)])
    }

    /// Moves by `offset` rows, or onto the cursor or the nearest end when nothing is selected.
    public mutating func move(by offset: Int, extending: Bool = false, in order: [String]) {
        guard !order.isEmpty else {
            return
        }

        let target: String
        if let index = cursor.flatMap(order.firstIndex(of:)) {
            target = ids.isEmpty ? order[index] : order[min(max(index + offset, 0), order.count - 1)]
        } else {
            target = offset > 0 ? order[0] : order[order.count - 1]
        }

        if extending {
            extend(to: target, in: order)
        } else {
            select(target)
        }
    }

    public mutating func selectAll(in order: [String]) {
        ids = Set(order)
        cursor = cursor ?? order.first
        anchor = order.first
    }

    public mutating func clear() {
        ids = []
        anchor = nil
    }

    /// Drops everything that is not visible any more.
    public mutating func keep(only order: [String]) {
        ids.formIntersection(order)
        if let current = cursor, !order.contains(current) {
            cursor = nil
        }
        if let current = anchor, !order.contains(current) {
            anchor = nil
        }
    }

    /// Call before rows are deleted, so that the arrow keys continue from where they were.
    public mutating func willDelete(_ deleted: Set<String>, in order: [String]) {
        if let index = cursor.flatMap(order.firstIndex(of:)), deleted.contains(order[index]) {
            cursor = order[index...].first { !deleted.contains($0) } ?? order[..<index].last { !deleted.contains($0) }
        }
        ids.subtract(deleted)
        anchor = nil
    }
}
