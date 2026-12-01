import AppKit

/// Where Difform's windows open (Bivio-03, the owner's rule on the 1.4.0 round): in the middle
/// of the screen the person is working on, every time a window appears; the person can then
/// move it anywhere. With other comparison windows open, a new one is moved down and to the
/// right of the middle, one step for each, so none hides another.
/// Author: Rocco Casadei, a.k.a. Roccobot
extension NSWindow {
    /// How far each further window moves from the middle, down and to the right.
    static let cascadeStep: CGFloat = 28

    /// In the middle of the screen with the pointer (not a little above it, as `center()` places
    /// it), `cascade` steps down and to the right, kept inside the screen.
    func centerOnCurrentScreen(cascade: Int = 0) {
        let pointer = NSEvent.mouseLocation
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(pointer) }) ?? NSScreen.main else { return center() }
        let area = screen.visibleFrame
        let shift = CGFloat(cascade) * Self.cascadeStep
        let x = min(max(area.minX, area.midX - frame.width / 2 + shift), area.maxX - frame.width)
        let y = max(min(area.maxY - frame.height, area.midY - frame.height / 2 - shift), area.minY)
        setFrameOrigin(NSPoint(x: x.rounded(), y: y.rounded()))
    }
}
