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

    /// One note per row (the owner's 1.6.2 round, B): notes sharing a row are grouped under the
    /// first; notes with no row, or alone on theirs, are left as they are.
    @Test func notesSharingARowAreGrouped() {
        let groups = NotePlacement.sharedRows([4, nil, 4, 7, 4, nil, 9, 7])
        #expect(groups.count == 2)
        #expect(groups[0].keep == 0 && groups[0].merge == [2, 4])
        #expect(groups[1].keep == 3 && groups[1].merge == [7])
        #expect(NotePlacement.sharedRows([1, 2, nil, nil]).isEmpty)
    }

    @Test func selectedWordsFindTheirSideAndLine() {
        let left = ["uno", "A watched pot", "never boils", "fine"]
        let right = ["uno", "A waatched pot", "fine"]
        let a = NotePlacement.anchor(selected: "waatched", in: rows[1], left: left, right: right)
        #expect(a?.side == "right" && a?.line == 2 && a?.range == 2..<10)
        let b = NotePlacement.anchor(selected: " boils ", in: rows[1], left: left, right: right)
        #expect(b?.side == "left" && b?.line == 3 && b?.range == 6..<11)
        #expect(NotePlacement.anchor(selected: "pot", in: rows[1], left: left, right: right)?.side == "right")
        // Bivio-13: words on both sides go to the side the selection was made on.
        #expect(NotePlacement.anchor(selected: "pot", in: rows[1], left: left, right: right, prefer: "left")?.side == "left")
        #expect(NotePlacement.anchor(selected: "waatched", in: rows[1], left: left, right: right, prefer: "left")?.side == "right")
        #expect(NotePlacement.anchor(selected: "", in: rows[1], left: left, right: right) == nil)
        #expect(NotePlacement.anchor(selected: "uno\ndue", in: rows[1], left: left, right: right) == nil)
    }
}
