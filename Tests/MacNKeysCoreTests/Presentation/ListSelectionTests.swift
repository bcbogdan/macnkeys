import XCTest
@testable import MacNKeysCore

final class ListSelectionTests: XCTestCase {
    private let order = ["a", "b", "c", "d"]

    func testArrowKeysStartAtTheNearestEndAndStopAtTheOther() {
        var selection = ListSelection()
        selection.move(by: 1, in: order)
        XCTAssertEqual(selection.ids, ["a"])
        selection.move(by: -1, in: order)
        XCTAssertEqual(selection.ids, ["a"])

        selection = ListSelection()
        selection.move(by: -1, in: order)
        XCTAssertEqual(selection.ids, ["d"])
        selection.move(by: 1, in: [])
        XCTAssertEqual(selection.ids, ["d"])
    }

    func testShiftExtendsAndShrinksFromTheAnchor() {
        var selection = ListSelection()
        selection.select("b")
        selection.move(by: 1, extending: true, in: order)
        selection.move(by: 1, extending: true, in: order)
        XCTAssertEqual(selection.ids, ["b", "c", "d"])
        selection.move(by: -1, extending: true, in: order)
        XCTAssertEqual(selection.ids, ["b", "c"])
        selection.extend(to: "a", in: order)
        XCTAssertEqual(selection.ids, ["a", "b"])
    }

    func testToggle() {
        var selection = ListSelection()
        selection.select("a")
        selection.toggle("c")
        XCTAssertEqual(selection.ids, ["a", "c"])
        selection.toggle("a")
        XCTAssertEqual(selection.ids, ["c"])
    }

    func testHiddenRowsLeaveTheSelection() {
        var selection = ListSelection()
        selection.selectAll(in: order)
        selection.keep(only: ["b", "c"])
        XCTAssertEqual(selection.ids, ["b", "c"])

        selection.move(by: 1, in: ["b", "c"])
        XCTAssertEqual(selection.ids, ["b"])
    }

    func testDeletingSelectsNothingButKeepsThePlace() {
        var selection = ListSelection()
        selection.select("b")
        selection.willDelete(["b"], in: order)
        XCTAssertEqual(selection.ids, [])

        selection.move(by: 1, in: ["a", "c", "d"])
        XCTAssertEqual(selection.ids, ["c"])

        selection.select("d")
        selection.willDelete(["d"], in: ["a", "c", "d"])
        XCTAssertEqual(selection.cursor, "c")
    }
}
