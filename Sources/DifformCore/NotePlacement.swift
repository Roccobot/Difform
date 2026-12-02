import Foundation

/// Where a note goes in a comparison (Bivio-05): above the row it is about, and, for words chosen
/// in the text, on the side and line that hold them.
/// Author: Rocco Casadei, a.k.a. Roccobot
public enum NotePlacement {
    /// The row a note sits above, nil when there is none (the note goes on top of the list).
    ///
    /// A note with a line (1-based) stays with that line, whatever the differences are numbered
    /// (Blocchi-01 groups them since 1.7.0, and the options renumber them): the row that holds the
    /// line on the note's side; for a note about a difference, where that side has no lines there,
    /// the different row whose lines are missing just before it (a ⌘O note on lines only in B).
    /// A note with no line, saved by an earlier version, keeps its difference as those versions
    /// numbered them: one per different row.
    public static func row(change: Int?, side: String?, line: Int?, in rows: [DiffRow]) -> Int? {
        if let line, line > 0 {
            let index = line - 1
            func lines(_ r: DiffRow) -> Range<Int> { side == "right" ? r.right : r.left }
            let holding = rows.firstIndex { lines($0).contains(index) }
            if change != nil, holding.map({ rows[$0].kind == .equal }) ?? true,
               let gap = rows.firstIndex(where: { $0.kind != .equal && lines($0).isEmpty && lines($0).lowerBound == index }) {
                return gap
            }
            if let holding { return holding }
        }
        guard let change, change >= 0 else { return nil }
        var seen = 0
        for (i, r) in rows.enumerated() where r.kind != .equal {
            if seen == change { return i }
            seen += 1
        }
        return nil
    }

    /// Where a note given only a difference goes: the first line of that difference, on A when A
    /// has lines there, else on B. Placed by its line, it keeps its place when the differences
    /// are numbered again.
    public static func line(ofDifference rows: Range<Int>, in all: [DiffRow]) -> (side: String, line: Int)? {
        guard let first = rows.first else { return nil }
        let row = all[first]
        return row.left.isEmpty ? ("right", row.right.lowerBound + 1) : ("left", row.left.lowerBound + 1)
    }

    /// ⌘O and ⌘P (Bivio-12): the side ("left" or "right") and line (1-based) a note on the current
    /// difference goes to: always the side asked for (Lato-01, the owner's 1.6.2 round, D; until
    /// then a side with no lines in the row gave the note to the other one, and ⌘O put it on B).
    /// Where the side has no lines, the line is the one that follows the place they are missing
    /// from; the note keeps its difference, which places it.
    public static func shortcut(asked: String, in row: DiffRow) -> (side: String, line: Int) {
        let range = asked == "left" ? row.left : row.right
        return (asked == "left" ? "left" : "right", range.lowerBound + 1)
    }

    /// One note per row (the owner's 1.6.2 round, B): the notes, by their index in `rows` (each
    /// note's row, nil when it has none), that share a row with an earlier one, grouped under the
    /// first. Notes saved by earlier versions can share one, and become one note.
    public static func sharedRows(_ rows: [Int?]) -> [(keep: Int, merge: [Int])] {
        var first: [Int: Int] = [:]
        var merged: [Int: [Int]] = [:]
        for (i, row) in rows.enumerated() {
            guard let row else { continue }
            if let f = first[row] { merged[f, default: []].append(i) } else { first[row] = i }
        }
        return merged.keys.sorted().map { ($0, merged[$0]!) }
    }

    /// The words selected in a row: the side and line (1-based) that hold them and where they are
    /// in that line. When both sides hold them, the side the selection was made on (`prefer`, read
    /// from where the pointer is, Bivio-13), else B (the newer version, the owner's 'decidi tu').
    public static func anchor(selected: String, in row: DiffRow, left: [String], right: [String], prefer: String? = nil) -> (side: String, line: Int, range: Range<Int>)? {
        let words = selected.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !words.isEmpty, !words.contains("\n") else { return nil }
        let sides = [("right", row.right, right), ("left", row.left, left)]
        for (side, range, lines) in prefer == "left" ? sides.reversed() : sides {
            for index in range where index < lines.count {
                let text = lines[index]
                guard let found = text.range(of: words) else { continue }
                let start = text.distance(from: text.startIndex, to: found.lowerBound)
                return (side, index + 1, start..<(start + words.count))
            }
        }
        return nil
    }
}
