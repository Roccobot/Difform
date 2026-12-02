import Foundation

public enum UnifiedDiff {
    /// Standard unified diff text (as `diff -u` writes it), with `context` lines around changes.
    public static func render(_ c: TextComparison, context: Int = 3, leftLabel: String? = nil, rightLabel: String? = nil) -> String {
        if c.isIdentical { return "" }
        var out = "--- \(leftLabel ?? c.left.path ?? c.left.title)\n+++ \(rightLabel ?? c.right.path ?? c.right.title)\n"
        // Flatten rows into per-line operations.
        enum Op { case same(Int, Int), del(Int), ins(Int) }
        var ops: [Op] = []
        for row in c.rows {
            switch row.kind {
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
                    case .same(let x, _): out += " \(c.left.lines[x])\n"
                    case .del(let x): out += "-\(c.left.lines[x])\n"
                    case .ins(let y): out += "+\(c.right.lines[y])\n"
                    }
                }
                i = end
                continue
            }
            i += 1
        }
        return out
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
        differenceRows.indices.compactMap { index in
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
        if isIdentical { return bytesDiffer ? "No differences (only ignored ones)" : "Identical" }
        func n(_ v: Int, _ one: String, _ many: String) -> String? { v == 0 ? nil : (v == 1 ? one : "\(v) \(many)") }
        return [n(onlyInA, "1 line only in A", "lines only in A"), n(onlyInB, "1 line only in B", "lines only in B"), countsChangedLines ? n(changed, "1 changed line", "changed lines") : n(changedDifferences, "1 difference", "differences")]
            .compactMap { $0 }.joined(separator: ", ")
    }
}
