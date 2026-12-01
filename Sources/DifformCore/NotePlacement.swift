import Foundation

/// Where a note goes in a comparison (Bivio-05): above the row it is about, and, for words chosen
/// in the text, on the side and line that hold them.
/// Author: Rocco Casadei, a.k.a. Roccobot
public enum NotePlacement {
    /// The row a note sits above: its difference's first row, else the row that holds its line
    /// (1-based) on its side; nil when neither is there (the note goes on top of the list).
    public static func row(change: Int?, side: String?, line: Int?, in rows: [DiffRow]) -> Int? {
        if let change, let i = rows.firstIndex(where: { $0.changeIndex == change }) { return i }
        guard let line, line > 0 else { return nil }
        let index = line - 1
        return rows.firstIndex { (side == "right" ? $0.right : $0.left).contains(index) }
    }

    /// The words selected in a row: the side and line (1-based) that hold them and where they are
    /// in that line. B wins when both sides hold them (the newer version, the owner's 'decidi tu').
    public static func anchor(selected: String, in row: DiffRow, left: [String], right: [String]) -> (side: String, line: Int, range: Range<Int>)? {
        let words = selected.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !words.isEmpty, !words.contains("\n") else { return nil }
        for (side, range, lines) in [("right", row.right, right), ("left", row.left, left)] {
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
