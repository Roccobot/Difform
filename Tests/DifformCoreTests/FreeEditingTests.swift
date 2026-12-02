import Testing
@testable import DifformCore

/// Editing both files whole (the owner's 1.6.2 round, G): line colors while typing, and ⌃← and ⌃→
/// copying the difference under the caret.
/// Author: Rocco Casadei, a.k.a. Roccobot
@Suite("Free editing")
struct FreeEditingTests {
    let left = "same\nold words here\nkeep\nonly in A"
    let right = "same\nnew words here\nadded in B\nkeep"

    @Test func everyLineHasItsKind() {
        let k = FreeEditing.kinds(left: left, right: right, options: DiffOptions())
        #expect(k.left == [.equal, .change, .equal, .deletion])
        #expect(k.right == [.equal, .change, .insertion, .equal])
    }

    @Test func theKindsFollowTheTyping() {
        let k = FreeEditing.kinds(left: left, right: "same\nold words here\nkeep\nonly in A", options: DiffOptions())
        #expect(k.left.allSatisfy { $0 == .equal } && k.right.allSatisfy { $0 == .equal })
    }

    @Test func copyToACopiesTheWholeRun() {
        // The caret on B's added line: its run also holds the changed line before it.
        let out = FreeEditing.copy(left: left, right: right, side: "right", line: 2, toLeft: true, options: DiffOptions())
        #expect(out?.left == "same\nnew words here\nadded in B\nkeep\nonly in A")
        #expect(out?.right == right)
    }

    @Test func copyToBFromAMissingLine() {
        // The caret on A's last line, which B doesn't have: B gets it after 'keep'.
        let out = FreeEditing.copy(left: left, right: right, side: "left", line: 3, toLeft: false, options: DiffOptions())
        #expect(out?.right == "same\nnew words here\nadded in B\nkeep\nonly in A")
    }

    @Test func aLineInNoDifferenceCopiesNothing() {
        #expect(FreeEditing.copy(left: left, right: right, side: "left", line: 0, toLeft: true, options: DiffOptions()) == nil)
    }
}
