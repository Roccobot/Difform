import Foundation

/// Editing both files whole (the third editing mode), as the comparison sees it while the person
/// types: every line's kind, for the line colors, and copying the difference under the caret to
/// the other side (⌃← and ⌃→, the owner's 1.6.2 round, G).
/// Author: Rocco Casadei, a.k.a. Roccobot
public enum FreeEditing {
    /// The kind of every line of each side (`equal` for the lines no difference holds).
    public struct Kinds: Equatable, Sendable {
        public var left: [ChangeKind]
        public var right: [ChangeKind]
        public init(left: [ChangeKind] = [], right: [ChangeKind] = []) { self.left = left; self.right = right }
    }

    /// An editor's text as lines: the editors join them with line feeds and add none at the end.
    public static func lines(_ text: String) -> [String] {
        text.isEmpty ? [] : text.components(separatedBy: "\n")
    }

    public static func comparison(left: String, right: String, options: DiffOptions) -> TextComparison {
        var a = TextDocument(title: "A", text: ""), b = TextDocument(title: "B", text: "")
        a.lines = lines(left)
        b.lines = lines(right)
        return TextComparison(left: a, right: b, options: options)
    }

    public static func kinds(of c: TextComparison) -> Kinds {
        var left = [ChangeKind](repeating: .equal, count: c.left.lines.count)
        var right = [ChangeKind](repeating: .equal, count: c.right.lines.count)
        for row in c.rows where row.kind != .equal {
            for i in row.left where i < left.count { left[i] = row.kind }
            for j in row.right where j < right.count { right[j] = row.kind }
        }
        return Kinds(left: left, right: right)
    }

    public static func kinds(left: String, right: String, options: DiffOptions) -> Kinds {
        kinds(of: comparison(left: left, right: right, options: options))
    }

    /// Copies the difference that holds the caret's line (0-based, on `side`, "left" or "right")
    /// to A (`toLeft`) or to B, the whole run of different lines as in the comparison. Nil when
    /// the line is in no difference.
    public static func copy(left: String, right: String, side: String, line: Int, toLeft: Bool, options: DiffOptions) -> (left: String, right: String)? {
        let c = comparison(left: left, right: right, options: options)
        func range(_ r: DiffRow) -> Range<Int> { side == "right" ? r.right : r.left }
        // The row that holds the line; on a line where this side's lines are missing, the
        // different row that misses them just before it.
        guard let row = c.rows.firstIndex(where: { $0.kind != .equal && range($0).contains(line) })
                ?? c.rows.firstIndex(where: { $0.kind != .equal && range($0).isEmpty && range($0).lowerBound == line }),
              let index = c.rows[row].changeIndex, let span = c.span(ofDifference: index) else { return nil }
        var a = c.left.lines, b = c.right.lines
        if toLeft { a.replaceSubrange(span.left, with: b[span.right]) } else { b.replaceSubrange(span.right, with: a[span.left]) }
        return (a.joined(separator: "\n"), b.joined(separator: "\n"))
    }
}
