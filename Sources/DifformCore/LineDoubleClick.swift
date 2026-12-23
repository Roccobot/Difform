import Foundation

/// A double click on a line of a text comparison (the owner's 1.6.2 round, I, and card Uguale):
/// it edits the line, whatever its kind and whatever the mode, read-only included, as the 1.7.0
/// notes say. Until card Uguale, read-only, a double click on the text of an unchanged line only
/// selected a word.
/// Author: Rocco Casadei, a.k.a. Roccobot
public enum LineDoubleClick {
    public enum Side: Equatable, Sendable { case left, right }

    /// The side whose line a double click edits, or nil when the click is left to the text.
    /// - sideBySide: the two files in two columns, A on the left half; otherwise one column, where
    ///   a row shows A's lines and then B's: the lines under the pointer (`pointed`) say which, or
    ///   A's, or B's when A has none there.
    /// - fraction: where across the list the click is (0...1).
    /// - openEditor: the row and side of the editor already open, if any: a double click inside it
    ///   selects a word, as in any text field. In one column that is a double click anywhere in its
    ///   row, except on the other file's lines.
    /// - freeEditing: both files edited whole, where the editors take every click.
    public static func side(row: Int, sideBySide: Bool, fraction: Double, leftIsEmpty: Bool, pointed: Side? = nil,
                            openEditor: (row: Int, side: Side)?, freeEditing: Bool) -> Side? {
        if freeEditing { return nil }
        let side: Side = sideBySide ? (fraction < 0.5 ? .left : .right) : (pointed ?? (leftIsEmpty ? .right : .left))
        if let open = openEditor, open.row == row, open.side == side || (!sideBySide && pointed == nil) { return nil }
        return side
    }
}
