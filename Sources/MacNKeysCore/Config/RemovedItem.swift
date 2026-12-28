/// What is needed to undo removing an item from a list.
public struct RemovedItem<Element> {
    public let element: Element
    public let index: Int
}

extension RemovedItem: Equatable where Element: Equatable {}
extension RemovedItem: Sendable where Element: Sendable {}

extension Array where Element: Identifiable {
    mutating func removeItems(ids: Set<Element.ID>) -> [RemovedItem<Element>] {
        let removed = enumerated()
            .filter { ids.contains($0.element.id) }
            .map { RemovedItem(element: $0.element, index: $0.offset) }
        removeAll { ids.contains($0.id) }
        return removed
    }

    /// Items must be in their original order, as `removeItems` returns them.
    mutating func restore(_ removed: [RemovedItem<Element>]) {
        for item in removed {
            insert(item.element, at: Swift.min(item.index, count))
        }
    }
}
