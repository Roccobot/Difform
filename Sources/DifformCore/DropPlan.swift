import Foundation

/// What the files dropped on a comparison do, by the side they land on and what is there already:
/// the same in every editing mode, except that in free editing the texts being written stay.
/// The app has already left out what it can't compare, and cut more than two files to two.
/// Author: Rocco Casadei, a.k.a. Roccobot
public enum DropPlan: Equatable, Sendable {
    public enum Side: Equatable, Sendable { case left, right }

    /// One file in a window with nothing loaded: it goes to this side.
    case load(on: Side)
    /// Two files in a window that isn't complete: they fill it, placed by the A and B choice.
    case loadBoth
    /// One file takes the place of this side, and the other side stays.
    case replace(Side)
    /// One file opens in a comparison of its own, on this side, with the other side empty.
    case openAlone(on: Side)
    /// Two files open in a comparison of their own, placed by the A and B choice.
    case openBoth

    /// - Parameters:
    ///   - side: the side the files land on.
    ///   - onPane: they land on one of the two drop areas of the start screen, not on the window
    ///     around them. Only there does the side count for a single file in an empty window.
    ///   - left, right: whether that side has something loaded.
    public static func decide(files count: Int, on side: Side, onPane: Bool, left: Bool, right: Bool,
                              freeEditing: Bool) -> DropPlan? {
        guard count > 0 else { return nil }
        if count == 1 {
            if !left, !right { return .load(on: onPane ? side : .left) }
            return freeEditing ? .openAlone(on: side) : .replace(side)
        }
        return freeEditing || (left && right) ? .openBoth : .loadBoth
    }
}
