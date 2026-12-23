import Testing
@testable import DifformCore

@Suite("Note placement")
struct NotePlacementTests {
    private let rows = [
        DiffRow(id: 0, kind: .equal, left: 0..<1, right: 0..<1, changeIndex: nil),
        DiffRow(id: 1, kind: .change, left: 1..<3, right: 1..<2, changeIndex: 0),
        DiffRow(id: 2, kind: .equal, left: 3..<4, right: 2..<3, changeIndex: nil),
    ]

    @Test func aNoteSitsAboveItsDifferenceOrItsLine() {
        #expect(NotePlacement.row(change: 0, side: nil, line: nil, in: rows) == 1)
        #expect(NotePlacement.row(change: nil, side: "left", line: 3, in: rows) == 1)
        #expect(NotePlacement.row(change: nil, side: "right", line: 3, in: rows) == 2)
        #expect(NotePlacement.row(change: nil, side: "left", line: 9, in: rows) == nil)
        #expect(NotePlacement.row(change: nil, side: nil, line: nil, in: rows) == nil)
    }

    /// Bivio-12: ⌘O on A, ⌘P on B; the side asked for even where it has no lines (Lato-01, the
    /// owner's 1.6.2 round, D: ⌘O on a line only in B put the note on B).
    @Test func theShortcutsKeepTheirSide() {
        let changed = DiffRow(id: 1, kind: .change, left: 1..<3, right: 1..<2, changeIndex: 0)
        #expect(NotePlacement.shortcut(asked: "left", in: changed) == ("left", 2))
        #expect(NotePlacement.shortcut(asked: "right", in: changed) == ("right", 2))
        let added = DiffRow(id: 2, kind: .insertion, left: 3..<3, right: 4..<6, changeIndex: 1)
        #expect(NotePlacement.shortcut(asked: "left", in: added) == ("left", 4))
        let removed = DiffRow(id: 3, kind: .deletion, left: 5..<6, right: 6..<6, changeIndex: 2)
        #expect(NotePlacement.shortcut(asked: "right", in: removed) == ("right", 7))
    }

    /// The note on A and the one on B of a row stand over their halves, on one line (the owner's
    /// 1.11.0 round, B): only side by side, and only that pair.
    @Test func theNotesOnAAndBShareALine() {
        #expect(NotePlacement.shareALine(["left", "right"], sideBySide: true))
        #expect(!NotePlacement.shareALine(["left", "right"], sideBySide: false))
        #expect(!NotePlacement.shareALine(["left"], sideBySide: true))
        #expect(!NotePlacement.shareALine(["right"], sideBySide: true))
        #expect(!NotePlacement.shareALine([nil, "right"], sideBySide: true))
        #expect(!NotePlacement.shareALine([], sideBySide: true))
    }

    /// One note per side of a row: notes sharing a row and a side are grouped under the first;
    /// notes with no row, or alone on theirs, are left as they are.
    @Test func notesSharingARowAreGrouped() {
        let rows: [Int?] = [4, nil, 4, 7, 4, nil, 9, 7]
        let groups = NotePlacement.sharedRows(rows, sides: Array(repeating: "left", count: rows.count))
        #expect(groups.count == 2)
        #expect(groups[0].keep == 0 && groups[0].merge == [2, 4])
        #expect(groups[1].keep == 3 && groups[1].merge == [7])
        #expect(NotePlacement.sharedRows([1, 2, nil, nil], sides: ["left", "left", nil, nil]).isEmpty)
    }

    /// The owner's 1.7.0 round (07): a row holds a note on A and one on B; a note with no side
    /// counts as A.
    @Test func aRowHoldsOneNotePerSide() {
        #expect(NotePlacement.sharedRows([4, 4], sides: ["left", "right"]).isEmpty)
        let groups = NotePlacement.sharedRows([4, 4, 4, 4], sides: ["left", "right", nil, "right"])
        #expect(groups.count == 2)
        #expect(groups[0].keep == 0 && groups[0].merge == [2])
        #expect(groups[1].keep == 1 && groups[1].merge == [3])
    }
}
