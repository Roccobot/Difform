import XCTest
@testable import DifformCore

final class DiffEngineTests: XCTestCase {
    /// Rebuilds b from a and the match runs, and checks every run really matches.
    private func check(_ a: [Int], _ b: [Int], file: StaticString = #filePath, line: UInt = #line) -> [MatchRun] {
        let runs = DiffEngine.matches(a, b)
        var lastA = 0, lastB = 0
        for r in runs {
            XCTAssertGreaterThanOrEqual(r.aStart, lastA, file: file, line: line)
            XCTAssertGreaterThanOrEqual(r.bStart, lastB, file: file, line: line)
            for k in 0..<r.length { XCTAssertEqual(a[r.aStart + k], b[r.bStart + k], file: file, line: line) }
            lastA = r.aStart + r.length; lastB = r.bStart + r.length
        }
        return runs
    }

    func testIdentical() {
        let runs = check([1, 2, 3], [1, 2, 3])
        XCTAssertEqual(runs, [MatchRun(aStart: 0, bStart: 0, length: 3)])
    }

    func testEmptySides() {
        XCTAssertTrue(check([], [1, 2]).isEmpty)
        XCTAssertTrue(check([1, 2], []).isEmpty)
    }

    func testClassicMyersExample() {
        // ABCABBA vs CBABAC: the longest common subsequence has 4 elements.
        let a = [0, 1, 2, 0, 1, 1, 0], b = [2, 1, 0, 1, 0, 2]
        let runs = check(a, b)
        XCTAssertEqual(runs.reduce(0) { $0 + $1.length }, 4)
    }

    func testRandomIsOptimalOnSmallInputs() {
        var rng = SystemRandomNumberGenerator()
        for _ in 0..<300 {
            let a = (0..<Int.random(in: 0...12, using: &rng)).map { _ in Int.random(in: 0...3, using: &rng) }
            let b = (0..<Int.random(in: 0...12, using: &rng)).map { _ in Int.random(in: 0...3, using: &rng) }
            let runs = check(a, b)
            XCTAssertEqual(runs.reduce(0) { $0 + $1.length }, lcs(a, b), "\(a) \(b)")
        }
    }

    func testLargeInputsStayValid() {
        var rng = SystemRandomNumberGenerator()
        let a = (0..<20_000).map { _ in Int.random(in: 0...5_000, using: &rng) }
        var b = a
        for _ in 0..<300 { b[Int.random(in: 0..<b.count, using: &rng)] = Int.random(in: 0...5_000, using: &rng) }
        b.insert(contentsOf: [1, 2, 3], at: 5_000)
        b.removeSubrange(9_000..<9_050)
        _ = check(a, b)
    }

    private func lcs(_ a: [Int], _ b: [Int]) -> Int {
        var t = [[Int]](repeating: [Int](repeating: 0, count: b.count + 1), count: a.count + 1)
        for i in 0..<a.count { for j in 0..<b.count {
            t[i + 1][j + 1] = a[i] == b[j] ? t[i][j] + 1 : max(t[i][j + 1], t[i + 1][j])
        } }
        return t[a.count][b.count]
    }

    func testTextComparisonKinds() {
        let left = TextDocument(title: "a", text: "one\ntwo\nthree\nfour\n")
        let right = TextDocument(title: "b", text: "one\ntwo changed\nthree\nfive\nsix\n")
        let c = TextComparison(left: left, right: right)
        XCTAssertFalse(c.isIdentical)
        XCTAssertEqual(c.rows.filter { $0.kind == .equal }.count, 2)
        let kinds = c.changeRows.map { c.rows[$0].kind }
        XCTAssertEqual(kinds.first, .change)
        XCTAssertFalse(c.highlights(of: c.rows[c.changeRows[0]]).right.isEmpty)
    }

    /// The 1.8.0 review: on big, very different texts the word differences took most of the time.
    /// Past the first changed lines they are worked out when a row is shown, and come out the same.
    func testLateWordDifferencesMatchTheEarlyOnes() {
        // Every other line changed: one change row of two lines each time.
        let count = 2 * TextComparison.eagerHighlightLines
        let a = (0..<count).map { "riga \($0) con testo uguale" }
        let b = (0..<count).map { $0 % 2 == 1 ? "riga \($0) con testo diverso" : "riga \($0) con testo uguale" }
        let c = TextComparison(left: TextDocument(title: "a", text: a.joined(separator: "\n")),
                               right: TextDocument(title: "b", text: b.joined(separator: "\n")))
        let late = c.rows.filter(\.highlightsPending)
        XCTAssertFalse(late.isEmpty, "the rows past the first changed lines wait to be shown")
        XCTAssertEqual(c.rows.first { $0.kind == .change }?.highlightsPending, false, "the first ones are ready at once")
        for row in late.prefix(50) {
            let now = WordDiff.highlights(left: Array(c.left.lines[row.left]), right: Array(c.right.lines[row.right]), ignoreWhitespace: false)
            let shown = c.highlights(of: row)
            XCTAssertEqual(shown.left, now.left)
            XCTAssertEqual(shown.right, now.right)
            XCTAssertFalse(shown.right.joined().isEmpty)
        }
    }

    func testIgnoreWhitespace() {
        let left = TextDocument(title: "a", text: "  alpha\nbeta\n")
        let right = TextDocument(title: "b", text: "alpha   \nbeta\n")
        XCTAssertFalse(TextComparison(left: left, right: right).isIdentical)
        let c = TextComparison(left: left, right: right, options: DiffOptions(ignoreWhitespace: true))
        XCTAssertTrue(c.isIdentical)
        XCTAssertTrue(c.bytesDiffer)
    }

    func testDeletedParagraphIsADeletion() {
        let left = TextDocument(title: "a", text: "Keep this line as it is.\nThis sentence disappears entirely from the text.\nThe last line is edited a little.\n")
        let right = TextDocument(title: "b", text: "Keep this line as it is.\nThe last line was edited a little.\n")
        let c = TextComparison(left: left, right: right)
        // The rows keep their kinds; the run of different lines is one difference (Blocchi-01).
        XCTAssertEqual(c.rows.filter { $0.kind != .equal }.map(\.kind), [.deletion, .change])
        XCTAssertEqual(c.changeCount, 1)
    }

    func testLineEndings() {
        let d = TextDocument(title: "x", text: "a\r\nb\r\n")
        XCTAssertEqual(d.lines, ["a", "b"])
        XCTAssertEqual(d.lineEnding, .crlf)
        XCTAssertTrue(d.endsWithNewline)
        let e = TextDocument(title: "y", text: "a\nb")
        XCTAssertEqual(e.lines, ["a", "b"])
        XCTAssertFalse(e.endsWithNewline)
    }

    func testUnifiedDiff() {
        let left = TextDocument(title: "a", text: "1\n2\n3\n")
        let right = TextDocument(title: "b", text: "1\n2\n3\n4\n")
        let u = UnifiedDiff.render(TextComparison(left: left, right: right), leftLabel: "a", rightLabel: "b")
        XCTAssertTrue(u.contains("@@ -1,3 +1,4 @@"), u)
        XCTAssertTrue(u.contains("+4"))
    }

    func testLineByLineCountsEveryChangedLine() {
        let a = TextDocument(title: "a", text: "uno\ndue\ntre\nquattro\n")
        let b = TextDocument(title: "b", text: "uno\nDUE\nTRE\nQUATTRO\ncinque\n")
        let blocks = TextComparison(left: a, right: b)
        let lines = TextComparison(left: a, right: b, options: DiffOptions(lineByLine: true))
        XCTAssertLessThan(blocks.changeCount, lines.changeCount)
        // Three changed lines and one added line: four differences, each one line long.
        XCTAssertEqual(lines.changeCount, 4)
        for r in lines.changeRows.map({ lines.rows[$0] }) {
            XCTAssertLessThanOrEqual(r.left.count, 1)
            XCTAssertLessThanOrEqual(r.right.count, 1)
        }
        // Every line of both texts is still shown exactly once, in order.
        XCTAssertEqual(lines.rows.flatMap { Array($0.left) }, Array(0..<a.lines.count))
        XCTAssertEqual(lines.rows.flatMap { Array($0.right) }, Array(0..<b.lines.count))
    }
}
