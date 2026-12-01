import Foundation

/// When the loading animation of a comparison window shows. A comparison that ends within
/// `delay` never shows it (the window keeps what it had), and once shown it stays at least
/// `minimumShown`, so it never appears for a frame or two and vanishes.
/// Author: Rocco Casadei, a.k.a. Roccobot
public enum LoadingPacing {
    /// How long a comparison runs before the animation appears.
    public static let delay: TimeInterval = 1.0
    /// How long the animation stays once it has appeared, even if the result is ready sooner.
    public static let minimumShown: TimeInterval = 0.5

    /// How long a result that is ready at `now` waits before it replaces the animation, which
    /// appeared at `shownAt` (`nil` when it never appeared: the result shows at once).
    public static func hold(shownAt: Date?, now: Date) -> TimeInterval {
        guard let shownAt else { return 0 }
        return max(0, minimumShown - now.timeIntervalSince(shownAt))
    }
}
