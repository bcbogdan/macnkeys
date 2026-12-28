import XCTest
@testable import MacNKeysCore

final class RemapPresentationTests: XCTestCase {
    private let caps = RemapFixtures.remap("capsLock", "escape", id: "caps")

    func testRowsNameKeysAndNeverShowIDs() {
        let combo = RemapFixtures.remap("cmd+escape", "leftControl", id: "combo-id")
        let media = RemapFixtures.remap("f7", "previousTrack", device: RemapFixtures.logitech.selector, layer: .media)
        let duplicate = RemapFixtures.remap("capsLock", "leftControl", id: "dupe-id")
        let remaps = [caps, combo, media, duplicate]
        let rows = RemapRow.rows(
            for: remaps,
            issues: RemapValidator().validate(remaps),
            comboState: .needsAccessibility
        )

        XCTAssertEqual(rows.map(\.fromParts), [["Caps Lock"], ["⌘", "Escape"], ["F7"], ["Caps Lock"]])
        XCTAssertNil(rows[0].detail)
        XCTAssertEqual(rows[1].spoken, "Command Escape to Left Control")
        XCTAssertEqual(rows[1].detail, "While held")
        XCTAssertEqual(RemapText.sentence(media), "F7 (as media key) → Previous Track")
        XCTAssertEqual(rows[1].problems.map(\.message), ["Needs the Accessibility permission."])
        XCTAssertEqual(rows[2].detail, "Logitech · As media key")
        XCTAssertEqual(rows[3].problems.map(\.message), ["This key is already remapped to Escape on the same keyboard."])
        XCTAssertFalse(rows.flatMap(\.problems).contains { $0.message.contains("-id") })
    }

    func testKeyboardRowsMergeServicesAndListDisconnectedOnes() {
        var second = RemapFixtures.logitech
        second.registryID = 9
        let states = [
            RemapDeviceState(device: RemapFixtures.logitech, status: .unchanged),
            RemapDeviceState(device: second, status: .applied(count: 2)),
            RemapDeviceState(device: RemapFixtures.builtIn(), status: .unchanged)
        ]
        let away = RemapDeviceSelector.device(vendorID: 1, productID: 2, name: "Office")
        let remaps = [RemapFixtures.remap("f1", "f2", device: away)]

        let rows = KeyboardStatusRow.rows(deviceStates: states, remaps: remaps, isRemapping: true)
        XCTAssertEqual(rows.map(\.name), ["Logitech", "Built-in keyboard", "Office"])
        XCTAssertEqual(rows.map(\.status), [.active(count: 2), .noRemaps, .notConnected])

        let off = KeyboardStatusRow.rows(deviceStates: [states[2]], remaps: [], isRemapping: false)
        XCTAssertEqual(off.map(\.status), [.off])
    }

    func testAddingAModifierDropsWhatACombinationCannotDo() {
        var draft = RemapDraft(isSwap: true)
        draft.from = .f7
        draft.to = .previousTrack
        draft.device = .builtIn
        draft.isMediaLayer = true

        draft.modifiers = [.cmd]

        XCTAssertNil(draft.from)
        XCTAssertNil(draft.to)
        XCTAssertEqual(draft.device, .all)
        XCTAssertFalse(draft.isMediaLayer)
        XCTAssertFalse(draft.isSwap)
        XCTAssertEqual(draft.sourceKeys.count, 5)
        XCTAssertEqual(draft.destinationKeys.count, 8)
    }

    func testDraftRoundTripsAndSwapAddsTheOpposite() {
        let media = RemapFixtures.remap("f7", "previousTrack", device: .builtIn, layer: .media, id: "m")
        XCTAssertEqual(RemapDraft(remap: media).remaps(id: "m"), [media])

        var draft = RemapDraft(isSwap: true)
        draft.from = .fn
        draft.to = .leftControl
        draft.device = .builtIn
        XCTAssertEqual(draft.remaps().map(\.from.key), [.fn, .leftControl])
        XCTAssertEqual(draft.remaps().map(\.to), [.leftControl, .fn])
        XCTAssertFalse(draft.destinationKeys.contains { $0.category == .media }, "Media keys cannot be swapped")
    }

    func testDraftReportsOnlyProblemsItAdds() {
        let bad = RemapFixtures.remap("bogus", "a", id: "bad")
        var draft = RemapDraft()
        draft.from = .capsLock
        draft.to = .leftControl
        XCTAssertEqual(draft.newIssues(in: [bad]), [])

        XCTAssertEqual(draft.newIssues(in: [bad, caps]).map(\.blocksSaving), [true])
        XCTAssertEqual(draft.newIssues(in: [bad, caps], replacingID: "caps"), [])

        var letter = RemapDraft()
        letter.from = RemapKey(rawValue: "q")
        letter.to = .escape
        XCTAssertEqual(letter.newIssues(in: []).map(\.blocksSaving), [true])
        letter.to = RemapKey(rawValue: "w")
        letter.isSwap = true
        XCTAssertEqual(letter.newIssues(in: []), [])
    }

    func testKeySearchUsesNamesAliasesAndCategories() {
        func names(_ query: String) -> [String] {
            RemapKeySection.sections(of: RemapKeyTable.all, matching: query).flatMap(\.keys).map(\.displayName)
        }

        XCTAssertEqual(names("esc"), ["Escape"])
        XCTAssertEqual(names("left alt"), ["Left Option"])
        XCTAssertTrue(names("globe").contains("Fn / Globe"))
        XCTAssertEqual(names("").count, RemapKeyTable.all.count)
        XCTAssertEqual(RemapKeySection.sections(of: RemapKeyTable.all).first?.category, .modifier)
    }

    func testImportPlanSeparatesNewPresentAndConflicting() throws {
        let result = try KarabinerImporter().importRemaps(from: RemapFixtures.karabinerJSON)
        let existing = [caps, RemapFixtures.remap("rightCommand", "rightControl", id: "mine")]

        let plan = RemapImportPlan(result: result, existing: existing, devices: [RemapFixtures.logitech])

        XCTAssertEqual(plan.alreadyPresent.map(\.from.key), [.capsLock])
        XCTAssertEqual(plan.conflicting.map(\.from.key), [.rightCommand])
        XCTAssertEqual(plan.added.count, result.remaps.count - 2)
        XCTAssertTrue(plan.added.contains { $0.device.displayName == "Logitech" })
    }
}
