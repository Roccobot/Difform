import Foundation

/// Editing both files whole (the third editing mode), as the comparison sees it while the person
/// types: every line's kind, for the line colors, and copying the difference under the caret to
/// the other side (⌃⌘← and ⌃⌘→; ⌃← and ⌃→ in the owner's 1.6.2 round, G, which macOS gives to
/// Mission Control).
/// Author: Rocco Casadei, a.k.a. Roccobot
public enum FreeEditing {
    /// UTF-16 offsets shared by the caret, the gutter and synchronized scrolling.
    public struct LineIndex: Sendable {
        public let starts: [Int]

        public init(_ string: String) {
            // Asked at every key: a text whose bytes are at hand is read in one pass, counting
            // UTF-16 units (two for a character of four bytes, none for a continuation byte).
            if let found = string.utf8.withContiguousStorageIfAvailable({ bytes -> [Int] in
                var starts = [0], units = 0
                for byte in bytes {
                    if byte & 0xC0 != 0x80 { units += byte >= 0xF0 ? 2 : 1 }
                    if byte == 0x0A { starts.append(units) }
                }
                return starts
            }) {
                starts = found
                return
            }
            let ns = string as NSString
            var starts = [0]
            var i = 0
            while i < ns.length {
                let r = ns.range(of: "\n", options: .literal, range: NSRange(location: i, length: ns.length - i))
                if r.location == NSNotFound { break }
                starts.append(r.location + 1)
                i = r.location + 1
            }
            self.starts = starts
        }

        /// The line (0-based) that holds a character offset.
        public func line(at offset: Int) -> Int {
            var lo = 0, hi = starts.count - 1
            while lo < hi {
                let mid = (lo + hi + 1) / 2
                if starts[mid] <= offset { lo = mid } else { hi = mid - 1 }
            }
            return lo
        }

        /// A redraw can start halfway through a wrapped line. The first fragment in
        /// that redraw is not necessarily the first fragment of the logical line.
        public func fragment(at offset: Int) -> (line: Int, showsNumber: Bool) {
            let index = line(at: offset)
            return (index, starts[index] == offset)
        }
    }

    /// The kind of every line of each side (`equal` for the lines no difference holds).
    public struct Kinds: Equatable, Sendable {
        public var left: [ChangeKind]
        public var right: [ChangeKind]
        public init(left: [ChangeKind] = [], right: [ChangeKind] = []) { self.left = left; self.right = right }
    }

    /// An editor's text as lines: the editors join them with line feeds and add none at the end.
    /// A text pasted from another program can bring its own line endings (CRLF, CR): they end a
    /// line like the others and never stay inside it, where saving would write them twice.
    public static func lines(_ text: String) -> [String] {
        var out: [String] = []
        if text.isEmpty { return out }
        let utf8 = text.utf8
        var start = utf8.startIndex, i = utf8.startIndex
        while i != utf8.endIndex {
            let byte = utf8[i]
            guard byte == 0x0A || byte == 0x0D else { i = utf8.index(after: i); continue }
            out.append(String(text[start..<i]))
            i = utf8.index(after: i)
            if byte == 0x0D, i != utf8.endIndex, utf8[i] == 0x0A { i = utf8.index(after: i) }
            start = i
        }
        out.append(String(text[start..<utf8.endIndex]))
        return out
    }

    /// What an editor opened on some lines makes of them, or nil when they are still as they were:
    /// a blank line opened and closed stays, though its editor is empty.
    public static func replacement(of lines: ArraySlice<String>, with typed: String) -> [String]? {
        if lines.joined(separator: "\n").utf8.elementsEqual(typed.utf8) { return nil }
        return Self.lines(typed)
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

    /// What the free editing shows besides the colors (the owner's 1.7.0 screen test): where the
    /// differences are, the counts under the title, and a scale both files share, so they scroll
    /// together by corresponding lines and one minimap moves both.
    ///
    /// The shared scale is the comparison's rows end to end, each as long as its longer side: a
    /// line position on one side (a line number plus the part of that line scrolled past) maps to
    /// a point on the scale, and back to a line position on the other side.
    public struct Snapshot: Equatable, Sendable {
        public struct Segment: Equatable, Sendable {
            public var start: Double
            public var length: Double
            public var left: Range<Int>
            public var right: Range<Int>
            public var kind: ChangeKind
            public var difference: Int?
            func lines(_ side: String) -> Range<Int> { side == "right" ? right : left }
        }

        public var kinds = Kinds()
        public var segments: [Segment] = []
        /// Each difference's lines on each side and its kind, in order.
        public var differences: [(left: Range<Int>, right: Range<Int>, kind: ChangeKind)] = []
        public var total: Double = 0
        public var lineCounts: (left: Int, right: Int) = (0, 0)
        /// The counts under the title, as the comparison gives them.
        public var onlyInA = 0, onlyInB = 0, changed = 0
        public var countsChangedLines = false
        /// With no difference at all, what the texts have in common; nil when there are some.
        public var likeness: TextComparison.Likeness? = .identical
        public var isIdentical: Bool { likeness != nil }

        public init() {}

        public static func == (a: Snapshot, b: Snapshot) -> Bool {
            a.kinds == b.kinds && a.segments == b.segments && a.total == b.total && a.changed == b.changed
                && a.onlyInA == b.onlyInA && a.onlyInB == b.onlyInB && a.countsChangedLines == b.countsChangedLines
                && a.likeness == b.likeness
        }

        public var differenceCount: Int { differences.count }

        /// The point on the shared scale of a line position on `side` ("left" or "right").
        public func scale(atLine position: Double, side: String) -> Double {
            let count = side == "right" ? lineCounts.right : lineCounts.left
            guard position < Double(count) else { return total }
            let line = Int(max(0, position))
            for s in segments where s.lines(side).contains(line) {
                let lines = s.lines(side)
                return s.start + (max(0, position) - Double(lines.lowerBound)) * s.length / Double(lines.count)
            }
            return total
        }

        /// The line position on `side` of a point on the shared scale; inside a stretch where the
        /// side has no lines, the line that follows them.
        public func line(atScale point: Double, side: String) -> Double {
            let count = side == "right" ? lineCounts.right : lineCounts.left
            guard point < total else { return Double(count) }
            let p = max(0, point)
            for s in segments where p < s.start + s.length {
                let lines = s.lines(side)
                if lines.isEmpty { return Double(lines.lowerBound) }
                return Double(lines.lowerBound) + (p - s.start) * Double(lines.count) / s.length
            }
            return Double(count)
        }

        /// The difference that holds a line of `side`, for the caret's place in the bottom bar.
        /// A line after a place where this side's lines are missing is in none (copying with the
        /// caret there still copies that difference, `copy`).
        public func difference(atLine line: Int, side: String) -> Int? {
            segments.first { $0.difference != nil && $0.lines(side).contains(line) }?.difference
        }

        /// Where a difference starts on the shared scale.
        public func start(ofDifference index: Int) -> Double? {
            segments.first { $0.difference == index }?.start
        }

        /// The first line of a difference on `side` (where the side has none, the line after).
        public func firstLine(ofDifference index: Int, side: String) -> Int? {
            guard differences.indices.contains(index) else { return nil }
            return (side == "right" ? differences[index].right : differences[index].left).lowerBound
        }

        /// The difference after (`forward`) or before the one at a line of `side`, or the nearest
        /// one when the line is in none; nil at the end, unless `wrap`.
        public func difference(from line: Int, side: String, forward: Bool, wrap: Bool) -> Int? {
            let count = differences.count
            guard count > 0 else { return nil }
            if let here = difference(atLine: line, side: side) {
                let next = here + (forward ? 1 : -1)
                if (0..<count).contains(next) { return next }
                return wrap ? (next + count) % count : nil
            }
            let point = scale(atLine: Double(line), side: side)
            let starts = (0..<count).map { start(ofDifference: $0) ?? 0 }
            if forward {
                if let i = starts.firstIndex(where: { $0 > point }) { return i }
                return wrap ? 0 : nil
            }
            if let i = starts.lastIndex(where: { $0 < point }) { return i }
            return wrap ? count - 1 : nil
        }
    }

    public static func snapshot(of c: TextComparison) -> Snapshot {
        var s = Snapshot()
        s.kinds = kinds(of: c)
        s.lineCounts = (c.left.lines.count, c.right.lines.count)
        var start = 0.0
        for row in c.rows {
            let length = Double(max(row.left.count, row.right.count, 1))
            s.segments.append(.init(start: start, length: length, left: row.left, right: row.right,
                                    kind: row.kind, difference: row.kind == .equal ? nil : row.changeIndex))
            start += length
        }
        s.total = start
        s.differences = (0..<c.changeCount).compactMap { i in
            c.span(ofDifference: i).map { ($0.left, $0.right, c.kind(ofDifference: i)) }
        }
        s.onlyInA = c.onlyInA
        s.onlyInB = c.onlyInB
        s.countsChangedLines = c.countsChangedLines
        s.changed = c.countsChangedLines ? c.changed : c.changedDifferences
        s.likeness = c.likeness
        return s
    }

    public static func snapshot(left: String, right: String, options: DiffOptions) -> Snapshot {
        snapshot(of: comparison(left: left, right: right, options: options))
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
