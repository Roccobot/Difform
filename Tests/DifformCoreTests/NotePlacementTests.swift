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

    /// Bivio-12: ⌘O on A, ⌘P on B, the other side when the asked one has no lines.
    @Test func theShortcutsPickTheirSide() {
        let changed = DiffRow(id: 1, kind: .change, left: 1..<3, right: 1..<2, changeIndex: 0)
        #expect(NotePlacement.shortcut(asked: "left", in: changed)! == ("left", 2))
        #expect(NotePlacement.shortcut(asked: "right", in: changed)! == ("right", 2))
        let added = DiffRow(id: 2, kind: .insertion, left: 3..<3, right: 4..<6, changeIndex: 1)
        #expect(NotePlacement.shortcut(asked: "left", in: added)! == ("right", 5))
        let removed = DiffRow(id: 3, kind: .deletion, left: 5..<6, right: 6..<6, changeIndex: 2)
        #expect(NotePlacement.shortcut(asked: "right", in: removed)! == ("left", 6))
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
