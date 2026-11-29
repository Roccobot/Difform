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
}

extension TextComparison {
    public func summaries(maxLinesPerSide: Int = 200) -> [ChangeSummary] {
        changeRows.enumerated().map { (index, rowIndex) in
            let row = rows[rowIndex]
            return ChangeSummary(
                index: index,
                kind: row.kind,
                leftStart: row.left.lowerBound + 1,
                leftCount: row.left.count,
                rightStart: row.right.lowerBound + 1,
                rightCount: row.right.count,
                leftText: Array(left.lines[row.left].prefix(maxLinesPerSide)),
                rightText: Array(right.lines[row.right].prefix(maxLinesPerSide))
            )
        }
    }

    /// "1 addition, 1 deletion, 3 changes" style counts, in English (the app localizes its own).
    public var countsDescription: String {
        if isIdentical { return bytesDiffer ? "No differences (only ignored ones)" : "Identical" }
        func n(_ v: Int, _ one: String, _ many: String) -> String? { v == 0 ? nil : "\(v) \(v == 1 ? one : many)" }
        return [n(additions, "addition", "additions"), n(deletions, "deletion", "deletions"), n(changes, "change", "changes")]
            .compactMap { $0 }.joined(separator: ", ")
    }
}
