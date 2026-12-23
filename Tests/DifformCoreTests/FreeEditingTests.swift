import AppKit
import Testing
@testable import DifformCore

/// Editing both files whole (the owner's 1.6.2 round, G): line colors while typing, and ⌃← and ⌃→
/// copying the difference under the caret.
/// Author: Rocco Casadei, a.k.a. Roccobot
@Suite("Free editing")
struct FreeEditingTests {
    let left = "same\nold words here\nkeep\nonly in A"
    let right = "same\nnew words here\nadded in B\nkeep"

    @Test func numbersSurvivePartialRedrawsOfWrappedLines() {
        let index = FreeEditing.LineIndex("one\n🌿abcdefghi\n\nend")
        // The emoji occupies two UTF-16 code units, as in TextKit.
        #expect(index.starts == [0, 4, 16, 17])
        // Each slice is a separate paint pass, including one starting on a continuation.
        func labels(_ offsets: [Int]) -> [Int] {
            offsets.compactMap { offset in
                let fragment = index.fragment(at: offset)
                return fragment.showsNumber ? fragment.line + 1 : nil
            }
        }
        #expect(labels([0, 4, 8, 12, 16, 17]) == [1, 2, 3, 4])
        #expect(labels([8, 12, 16]) == [3])
        #expect(labels([12]).isEmpty)
        #expect(labels([4, 8]) == [2])
        #expect(labels([16, 17]) == [3, 4])
        #expect(index.fragment(at: 8).line == 1)
        #expect(FreeEditing.LineIndex("").starts == [0])
        #expect(FreeEditing.LineIndex("a\n").starts == [0, 2])
        // Read byte by byte or through AppKit's string, the same offsets.
        let text = "caffè\n🌿 é\r\n\nfine\n"
        var native = text
        native.makeContiguousUTF8()
        let bridged = NSMutableString(string: text) as String
        #expect(FreeEditing.LineIndex(native).starts == [0, 6, 12, 13, 18])
        #expect(FreeEditing.LineIndex(bridged).starts == [0, 6, 12, 13, 18])
    }

    @MainActor
    @Test(arguments: [120, 310, 540])
    func textKitWrapsHaveOneNumberPerParagraph(width: Int) throws {
        let text = "First\n" + String(repeating: "A long line 🌿 with spaces. ", count: 18) + "\nLast"
        let index = FreeEditing.LineIndex(text)
        let storage = NSTextStorage(string: text, attributes: [.font: NSFont.systemFont(ofSize: 14)])
        let layout = NSLayoutManager()
        let container = NSTextContainer(size: NSSize(width: CGFloat(width), height: 10000))
        storage.addLayoutManager(layout)
        layout.addTextContainer(container)
        let glyphs = layout.glyphRange(for: container)
        var fragments: [NSRange] = []
        layout.enumerateLineFragments(forGlyphRange: glyphs) { _, _, _, range, _ in
            fragments.append(range)
        }
        try #require(fragments.count > 4)
        // Paint each fragment separately, as on a partial scroll invalidation.
        let numbers = fragments.compactMap { range -> Int? in
            let fragment = index.fragment(at: layout.characterIndexForGlyph(at: range.location))
            return fragment.showsNumber ? fragment.line + 1 : nil
        }
        #expect(numbers == [1, 2, 3])
    }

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

    // The shared scale (the owner's 1.7.0 screen test): rows end to end, each as long as its
    // longer side. Here: equal, change, B's added line, equal, A's extra line.

    @Test func theScaleHasEveryRow() {
        let s = FreeEditing.snapshot(left: left, right: right, options: DiffOptions())
        #expect(s.total == 5)
        #expect(s.differenceCount == 2)
        #expect(s.onlyInA == 1 && s.onlyInB == 1 && s.changed == 1)
    }

    @Test func correspondingLinesShareAPoint() {
        let s = FreeEditing.snapshot(left: left, right: right, options: DiffOptions())
        // A's 'keep' (line 2) and B's 'keep' (line 3) are the same point.
        #expect(s.scale(atLine: 2, side: "left") == s.scale(atLine: 3, side: "right"))
        #expect(s.line(atScale: s.scale(atLine: 2.5, side: "left"), side: "right") == 3.5)
        // Where A has no lines (B's added one), A stays at the line that follows.
        #expect(s.line(atScale: 2.5, side: "left") == 2)
        #expect(s.line(atScale: s.total, side: "right") == 4)
    }

    @Test func linesMissingOnOneSideHoldTheOtherStill() {
        let s = FreeEditing.snapshot(left: "a\nb\nc\nd\nz", right: "a\nX\nz", options: DiffOptions())
        // A's b and c are only in A, d faces X: while A scrolls through b and c, B stays on X.
        #expect(s.line(atScale: s.scale(atLine: 1.5, side: "left"), side: "right") == 1)
        #expect(s.line(atScale: s.scale(atLine: 3.5, side: "left"), side: "right") == 1.5)
        #expect(s.line(atScale: s.scale(atLine: 4, side: "left"), side: "right") == 2)
    }

    @Test func theDifferenceUnderTheCaret() {
        let s = FreeEditing.snapshot(left: left, right: right, options: DiffOptions())
        #expect(s.difference(atLine: 2, side: "right") == 0)
        #expect(s.difference(atLine: 0, side: "left") == nil)
        // A's line 2 follows the place where B's added line is missing on A: in no difference.
        #expect(s.difference(atLine: 2, side: "left") == nil)
        #expect(s.difference(atLine: 3, side: "left") == 1)
        #expect(s.firstLine(ofDifference: 1, side: "right") == 4)
    }

    @Test func fromOneDifferenceToTheNext() {
        let s = FreeEditing.snapshot(left: left, right: right, options: DiffOptions())
        #expect(s.difference(from: 0, side: "left", forward: true, wrap: false) == 0)
        #expect(s.difference(from: 1, side: "left", forward: true, wrap: false) == 1)
        #expect(s.difference(from: 3, side: "left", forward: true, wrap: false) == nil)
        #expect(s.difference(from: 3, side: "left", forward: true, wrap: true) == 0)
        #expect(s.difference(from: 2, side: "left", forward: false, wrap: false) == 0)
        #expect(s.difference(from: 0, side: "left", forward: false, wrap: false) == nil)
    }

    @Test func theTitleKnowsWhenTheTextsBecomeEqual() {
        #expect(!FreeEditing.snapshot(left: left, right: right, options: DiffOptions()).isIdentical)
        let same = FreeEditing.snapshot(left: "a\nb", right: "a\nb", options: DiffOptions())
        #expect(same.likeness == .identical && same.differenceCount == 0)
    }
}
