import Testing
@testable import DifformCore

/// The owner's 1.6.2 round, Blocco: a run of different lines is one difference in the standard
/// mode, lines only on one side are counted as added there, and notes keep their line when the
/// differences are numbered again.
/// Author: Rocco Casadei, a.k.a. Roccobot
@Suite("Difference groups")
struct DifferenceGroupTests {
    // A line only in A, then a changed line, then two lines only in B, all in one run; then an
    // equal line and a changed one.
    let a = TextDocument(title: "a", text: "same\nThis sentence disappears entirely from the text.\nThe last line is edited a little.\nkeep\nalpha beta\n")
    let b = TextDocument(title: "b", text: "same\nThe last line was edited a little.\nA brand new sentence that only B has.\nAnother one, also new.\nkeep\nalpha gamma\n")

    @Test func aRunOfDifferentLinesIsOneDifference() {
        let c = TextComparison(left: a, right: b)
        #expect(c.changeCount == 2)
        #expect(c.differenceRows[0].count > 1)
        // Every row of the run belongs to the first difference.
        #expect(c.rows[c.differenceRows[0]].allSatisfy { $0.changeIndex == 0 })
        #expect(c.kind(ofDifference: 0) == .change)
        #expect(c.kind(ofDifference: 1) == .change)
    }

    @Test func lineByLineKeepsEveryRowApart() {
        let c = TextComparison(left: a, right: b, options: DiffOptions(lineByLine: true))
        #expect(c.changeCount > 2)
        #expect(c.differenceRows.allSatisfy { $0.count == 1 })
    }

    @Test func theSpanCoversTheWholeRun() {
        let c = TextComparison(left: a, right: b)
        let span = c.span(ofDifference: 0)
        #expect(span?.left == 1..<3)
        #expect(span?.right == 1..<4)
        let summary = c.summaries()[0]
        #expect(summary.leftCount == 2 && summary.rightCount == 3)
        #expect(summary.onlyInA == 1 && summary.onlyInB == 2 && summary.changed == 1)
    }

    @Test func theCountsAreLines() {
        let c = TextComparison(left: a, right: b)
        #expect(c.onlyInA == 1)
        #expect(c.onlyInB == 2)
        #expect(c.changed == 2)
        #expect(c.countsDescription == "1 line only in A, 2 lines only in B, 2 differences")
    }

    @Test func theThirdCountIsDifferencesOrChangedLines() {
        // A run of three changed lines is one difference, and three changed lines line by line.
        let x = TextDocument(title: "x", text: "keep\none\ntwo\nthree\n")
        let y = TextDocument(title: "y", text: "keep\nOne\nTwo\nThree\n")
        let grouped = TextComparison(left: x, right: y)
        #expect(grouped.changedDifferences == 1 && grouped.changed == 3)
        #expect(grouped.countsDescription == "1 difference")
        let lines = TextComparison(left: x, right: y, options: DiffOptions(lineByLine: true))
        #expect(lines.changedDifferences == 3)
        #expect(lines.countsDescription == "3 changed lines")
    }

    @Test func aNoteWithALineFollowsItsLine() {
        let grouped = TextComparison(left: a, right: b)
        let lines = TextComparison(left: a, right: b, options: DiffOptions(lineByLine: true))
        // A note on line 3 of B (the first line only in B), saved on some difference number.
        for c in [grouped, lines] {
            let row = NotePlacement.row(change: 7, side: "right", line: 3, in: c.rows)
            #expect(row.map { c.rows[$0].right.contains(2) } == true)
        }
    }

    @Test func aNoteOnAMissingSideStaysOnItsDifference() {
        // ⌘O on lines only in B: the note is on A, at the line where A's lines are missing.
        let x = TextDocument(title: "x", text: "one\ntwo\n")
        let y = TextDocument(title: "y", text: "one\nnew\ntwo\n")
        let c = TextComparison(left: x, right: y)
        let gap = c.rows.firstIndex { $0.kind == .insertion }!
        let asked = NotePlacement.shortcut(asked: "left", in: c.rows[gap])
        #expect(NotePlacement.row(change: 0, side: asked.side, line: asked.line, in: c.rows) == gap)
        // The same line with no difference is the equal line itself.
        #expect(NotePlacement.row(change: nil, side: asked.side, line: asked.line, in: c.rows).map { c.rows[$0].kind } == .equal)
    }

    @Test func aNoteSavedWithoutALineKeepsTheOldNumbering() {
        // Before 1.7.0 every different row was a difference: the third one is the third row.
        let c = TextComparison(left: a, right: b)
        let different = c.rows.indices.filter { c.rows[$0].kind != .equal }
        #expect(NotePlacement.row(change: 2, side: nil, line: nil, in: c.rows) == different[2])
        #expect(NotePlacement.row(change: 99, side: nil, line: nil, in: c.rows) == nil)
    }

    @Test func aNoteGivenOnlyADifferenceGetsItsFirstLine() {
        let c = TextComparison(left: a, right: b)
        let anchor = NotePlacement.line(ofDifference: c.differenceRows[0], in: c.rows)
        #expect(anchor?.side == "left" && anchor?.line == 2)
    }
}
