import Foundation

/// Bivio-04: the grid of open comparisons that ⌥⇥ shows, like ⌘⇥ for apps. The comparisons are in
/// the order they were last used, the one in front first; the first ⇥ chooses the one used before
/// it, each further ⇥ the next one and ⇧⇥ the previous one, round the end.
/// Author: Rocco Casadei, a.k.a. Roccobot
public struct SwitcherCycle: Equatable, Sendable {
    public let count: Int
    public private(set) var index: Int

    /// Nil with fewer than two comparisons: there is nothing to switch to.
    public init?(count: Int, backward: Bool) {
        guard count > 1 else { return nil }
        self.count = count
        index = backward ? count - 1 : 1
    }

    public mutating func step(backward: Bool) {
        index = (index + (backward ? count - 1 : 1)) % count
    }

    /// Columns of the grid: square-ish, at most `limit` across.
    public static func columns(count: Int, limit: Int = 4) -> Int {
        max(1, min(limit, Int(Double(count).squareRoot().rounded(.up))))
    }
}

/// The order in which the comparisons were last in front, most recent first.
public struct RecentOrder: Equatable, Sendable {
    public private(set) var ids: [String] = []
    public init() {}

    public mutating func touch(_ id: String) {
        ids.removeAll { $0 == id }
        ids.insert(id, at: 0)
    }

    public mutating func forget(_ id: String) { ids.removeAll { $0 == id } }

    /// `open` in the order of use; any never in front go last, in their own order.
    public func sorted(_ open: [String]) -> [String] {
        let known = ids.filter(open.contains)
        return known + open.filter { !known.contains($0) }
    }
}

/// Bivio-04: at the eighth comparison window, once, Difform asks whether to turn on the panels.
public enum PanelsSuggestion {
    public static let windows = 8

    public static func shouldAsk(openWindows: Int, panelsOn: Bool, alreadyAsked: Bool) -> Bool {
        openWindows >= windows && !panelsOn && !alreadyAsked
    }
}
