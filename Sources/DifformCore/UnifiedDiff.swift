import Foundation

public enum UnifiedDiff {
    /// Standard unified diff text (as `diff -u` writes it), with `context` lines around changes.
    /// A last line that ends without a newline says so, so the text works as a patch.
    public static func render(_ c: TextComparison, context: Int = 3, leftLabel: String? = nil, rightLabel: String? = nil) -> String {
        let context = max(0, context)
        let aLast = c.left.lines.count - 1, bLast = c.right.lines.count - 1
        // The same last line, with its newline on one side only: a difference, unless ignored.
        let newlineDiffers = !c.options.ignoreWhitespace && c.left.endsWithNewline != c.right.endsWithNewline && aLast >= 0 && bLast >= 0
        if c.isIdentical && !newlineDiffers { return "" }
        var out = "--- \(leftLabel ?? c.left.path ?? c.left.title)\n+++ \(rightLabel ?? c.right.path ?? c.right.title)\n"
        // Flatten rows into per-line operations.
        enum Op { case same(Int, Int), del(Int), ins(Int) }
        var ops: [Op] = []
        for row in c.rows {
            switch row.kind {
            case .equal where newlineDiffers && (row.left.lowerBound == aLast || row.right.lowerBound == bLast)
                && endsWithNewline(c.left, row.left.lowerBound) != endsWithNewline(c.right, row.right.lowerBound):
                ops += [.del(row.left.lowerBound), .ins(row.right.lowerBound)]
            case .equal: ops.append(.same(row.left.lowerBound, row.right.lowerBound))
            default:
                for i in row.left { ops.append(.del(i)) }
                for j in row.right { ops.append(.ins(j)) }
            }
        }
        var aBefore = [Int](repeating: 0, count: ops.count + 1)
        var bBefore = [Int](repeating: 0, count: ops.count + 1)
        for (k, op) in ops.enumerated() {
            switch op {
            case .same: aBefore[k + 1] = aBefore[k] + 1; bBefore[k + 1] = bBefore[k] + 1
            case .del: aBefore[k + 1] = aBefore[k] + 1; bBefore[k + 1] = bBefore[k]
            case .ins: aBefore[k + 1] = aBefore[k]; bBefore[k + 1] = bBefore[k] + 1
            }
        }
        var i = 0
        while i < ops.count {
            guard case .same = ops[i] else {
                // find hunk extent
                var start = i
                var back = 0
                while start > 0, back < context, case .same = ops[start - 1] { start -= 1; back += 1 }
                var end = i
                var sameRun = 0
                while end < ops.count {
                    if case .same = ops[end] {
                        sameRun += 1
                        if sameRun > context * 2 { break }
                    } else { sameRun = 0 }
                    end += 1
                }
                // trim trailing context to `context`
                var trailing = 0
                var e = end
                while e > start, case .same = ops[e - 1] { trailing += 1; e -= 1 }
                end = e + min(trailing, context)
                // header: unified diff counts lines before the hunk when a side is empty
                var aLen = 0, bLen = 0
                for op in ops[start..<end] {
                    switch op {
                    case .same: aLen += 1; bLen += 1
                    case .del: aLen += 1
                    case .ins: bLen += 1
                    }
                }
                let aStart = aBefore[start] + (aLen == 0 ? 0 : 1)
                let bStart = bBefore[start] + (bLen == 0 ? 0 : 1)
                out += "@@ -\(aStart),\(aLen) +\(bStart),\(bLen) @@\n"
                for op in ops[start..<end] {
                    switch op {
                    case .same(let x, _): out += " \(c.left.lines[x])\n" + noNewline(c.left, x)
                    case .del(let x): out += "-\(c.left.lines[x])\n" + noNewline(c.left, x)
                    case .ins(let y): out += "+\(c.right.lines[y])\n" + noNewline(c.right, y)
                    }
                }
                i = end
                continue
            }
            i += 1
        }
        return out
    }

    private static func endsWithNewline(_ text: TextDocument, _ line: Int) -> Bool {
        line < text.lines.count - 1 || text.endsWithNewline
    }

    private static func noNewline(_ text: TextDocument, _ line: Int) -> String {
        endsWithNewline(text, line) ? "" : "\\ No newline at end of file\n"
    }
}

/// A plain description of one change, used by the command line tool and the agent connector.
public struct ChangeSummary: Codable, Sendable {
    public var index: Int
    public var kind: ChangeKind
    /// 1-based line numbers; `count` 0 means the side has no lines there.
    public var leftStart: Int
    public var leftCount: Int
    public var rightStart: Int
    public var rightCount: Int
    public var leftText: [String]
    public var rightText: [String]
    /// The lines of the difference only in A, only in B, and changed (Blocchi-01: a difference can
    /// hold all three).
    public var onlyInA: Int
    public var onlyInB: Int
    public var changed: Int
}

extension TextComparison {
    public func summaries(maxLinesPerSide: Int = 200) -> [ChangeSummary] {
        let maxLinesPerSide = max(0, maxLinesPerSide)
        return differenceRows.indices.compactMap { index in
            guard let span = span(ofDifference: index) else { return nil }
            let counts = TextComparison.lineCounts(rows[differenceRows[index]])
            return ChangeSummary(
                index: index,
                kind: kind(ofDifference: index),
                leftStart: span.left.lowerBound + 1,
                leftCount: span.left.count,
                rightStart: span.right.lowerBound + 1,
                rightCount: span.right.count,
                leftText: Array(left.lines[span.left].prefix(maxLinesPerSide)),
                rightText: Array(right.lines[span.right].prefix(maxLinesPerSide)),
                onlyInA: counts.onlyInA, onlyInB: counts.onlyInB, changed: counts.changed
            )
        }
    }

    /// "2 lines only in A, 1 line only in B, 3 differences" style counts (changed lines in the
    /// line-by-line mode), in English (the app localizes its own).
    public var countsDescription: String {
        switch likeness {
        case .identical?: return "Identical"
        case .ignoring?: return "No differences (only ignored ones)"
        case .unseen?: return "No visible differences, but the bytes differ (encoding, line endings, final newline or the way accents are written)"
        case nil: break
        }
        func n(_ v: Int, _ one: String, _ many: String) -> String? { v == 0 ? nil : (v == 1 ? one : "\(v) \(many)") }
        return [n(onlyInA, "1 line only in A", "lines only in A"), n(onlyInB, "1 line only in B", "lines only in B"), countsChangedLines ? n(changed, "1 changed line", "changed lines") : n(changedDifferences, "1 difference", "differences")]
            .compactMap { $0 }.joined(separator: ", ")
    }
}
