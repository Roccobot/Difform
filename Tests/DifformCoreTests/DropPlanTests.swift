import Testing
@testable import DifformCore

/// The table of what dropped files do (Revisione-17).
/// Author: Rocco Casadei, a.k.a. Roccobot
@Suite("Dropped files")
struct DropPlanTests {
    private func plan(_ files: Int, _ side: DropPlan.Side, pane: Bool = false, left: Bool = false, right: Bool = false,
                      free: Bool = false) -> DropPlan? {
        DropPlan.decide(files: files, on: side, onPane: pane, left: left, right: right, freeEditing: free)
    }

    @Test func nothingToCompareDoesNothing() {
        #expect(plan(0, .left) == nil)
        #expect(plan(0, .right, left: true, right: true, free: true) == nil)
    }

    /// In an empty window a single file goes where it is dropped on a drop area, and to A elsewhere.
    @Test func oneFileInAnEmptyWindow() {
        #expect(plan(1, .left, pane: true) == .load(on: .left))
        #expect(plan(1, .right, pane: true) == .load(on: .right))
        #expect(plan(1, .right) == .load(on: .left))
    }

    /// With something loaded, one file takes the place of the side it lands on, loaded or empty.
    @Test func oneFileTakesItsSide() {
        for (left, right) in [(true, false), (false, true), (true, true)] {
            for pane in [false, true] {
                #expect(plan(1, .left, pane: pane, left: left, right: right) == .replace(.left))
                #expect(plan(1, .right, pane: pane, left: left, right: right) == .replace(.right))
            }
        }
    }

    /// In free editing the texts being written stay: what is dropped opens on its own.
    @Test func freeEditingKeepsItsTexts() {
        #expect(plan(1, .left, left: true, right: true, free: true) == .openAlone(on: .left))
        #expect(plan(1, .right, left: true, right: true, free: true) == .openAlone(on: .right))
        #expect(plan(2, .left, left: true, right: true, free: true) == .openBoth)
    }

    /// Two files fill a window that isn't complete, and open their own next to a complete one.
    @Test func twoFiles() {
        #expect(plan(2, .left) == .loadBoth)
        #expect(plan(2, .right, pane: true) == .loadBoth)
        #expect(plan(2, .right, left: true) == .loadBoth)
        #expect(plan(2, .left, right: true) == .loadBoth)
        #expect(plan(2, .right, left: true, right: true) == .openBoth)
    }
}
