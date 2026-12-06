import AppKit
import DifformCore

/// Free editing (the third editing mode) as the comparison shows it: the two whole-file editors
/// scroll together by corresponding lines, and a minimap of the differences moves both (the
/// owner's 1.7.0 screen test, Scorrimento-01). Positions go through the shared scale of
/// `FreeEditing.Snapshot`: a line position on one side, a point on the scale, a line position on
/// the other side.
/// Author: Rocco Casadei, a.k.a. Roccobot
@MainActor
final class FreeScrollSync {
    /// Where the editors are on the shared scale, for the minimap: `offset` and `visible` in
    /// scale units, `content` the scale's length.
    let viewport = ViewportState()
    var snapshot = FreeEditing.Snapshot() { didSet { report() } }

    private var views: [Side: PlainTextEditor.KeyTextView] = [:]
    private var observers: [Side: [NSObjectProtocol]] = [:]
    /// The side scrolled last, which the other one follows.
    private var leading: Side = .left
    /// Set while one editor is moved to follow the other, so it doesn't lead in turn.
    private var syncing = false

    /// An editor of free editing has appeared.
    func attach(_ view: PlainTextEditor.KeyTextView, side: Side) {
        detach(side)
        views[side] = view
        guard let scroll = view.enclosingScrollView else { return }
        let clip = scroll.contentView
        clip.postsBoundsChangedNotifications = true
        clip.postsFrameChangedNotifications = true
        view.postsFrameChangedNotifications = true
        let center = NotificationCenter.default
        observers[side] = [
            center.addObserver(forName: NSView.boundsDidChangeNotification, object: clip, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.moved(side) }
            },
            center.addObserver(forName: NSView.frameDidChangeNotification, object: clip, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.report() }
            },
            center.addObserver(forName: NSView.frameDidChangeNotification, object: view, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.report() }
            },
        ]
        paintFind(in: view, side: side)
    }

    /// Free editing has closed: the editors go away with it.
    func reset() {
        detach(.left)
        detach(.right)
    }

    private func detach(_ side: Side) {
        observers[side]?.forEach { NotificationCenter.default.removeObserver($0) }
        observers[side] = nil
        views[side] = nil
    }

    // MARK: Line positions

    private static func key(_ side: Side) -> String { side == .left ? "left" : "right" }

    /// The extent of a line (0-based) in the text view's coordinates.
    private func extent(of line: Int, in view: PlainTextEditor.KeyTextView) -> (y: CGFloat, height: CGFloat)? {
        guard let layout = view.layoutManager, let container = view.textContainer else { return nil }
        let ns = view.string as NSString
        let starts = view.lineStarts
        guard line < starts.count else { return nil }
        let start = starts[line]
        let end = line + 1 < starts.count ? starts[line + 1] : ns.length
        let origin = view.textContainerOrigin.y
        if end > start {
            let glyphs = layout.glyphRange(forCharacterRange: NSRange(location: start, length: end - start), actualCharacterRange: nil)
            let rect = layout.boundingRect(forGlyphRange: glyphs, in: container)
            // The first line takes the inset above the text too, so the top of both editors is
            // line 0 and they start level.
            if line == 0 { return (0, rect.maxY + origin) }
            return (rect.minY + origin, rect.height)
        }
        // An empty last line has no glyphs: it sits under the extra line fragment.
        let rect = layout.extraLineFragmentRect
        return (rect.minY + origin, max(rect.height, view.font.map { layout.defaultLineHeight(for: $0) } ?? 0))
    }

    /// The line position at a height of the text view: the line there, plus the part of it above.
    private func position(atY y: CGFloat, in view: PlainTextEditor.KeyTextView) -> Double {
        guard let layout = view.layoutManager, let container = view.textContainer, !view.string.isEmpty else { return 0 }
        let inContainer = y - view.textContainerOrigin.y
        if y <= 0 { return 0 }
        if inContainer >= layout.usedRect(for: container).maxY { return Double(view.lineStarts.count) }
        let glyph = layout.glyphIndex(for: NSPoint(x: 0, y: max(0, inContainer)), in: container)
        let line = view.line(at: layout.characterIndexForGlyph(at: glyph))
        guard let e = extent(of: line, in: view), e.height > 0 else { return Double(line) }
        return Double(line) + Double(min(1, max(0, (y - e.y) / e.height)))
    }

    /// Scrolls a text view so the line position is at its top.
    private func setTop(_ view: PlainTextEditor.KeyTextView, at position: Double) {
        guard let scroll = view.enclosingScrollView else { return }
        let clip = scroll.contentView
        let line = Int(max(0, position))
        var y: CGFloat
        if let e = extent(of: line, in: view) {
            y = e.y + e.height * CGFloat(position - Double(line))
        } else {
            y = view.frame.height
        }
        y = min(max(0, y), max(0, view.frame.height - clip.bounds.height))
        guard abs(y - clip.bounds.minY) > 0.5 else { return }
        clip.scroll(to: NSPoint(x: clip.bounds.minX, y: y))
        scroll.reflectScrolledClipView(clip)
    }

    // MARK: Following

    private func moved(_ side: Side) {
        guard !syncing, let view = views[side] else { return }
        leading = side
        let other: Side = side == .left ? .right : .left
        if let follower = views[other] {
            let point = snapshot.scale(atLine: position(atY: view.visibleRect.minY, in: view), side: Self.key(side))
            syncing = true
            setTop(follower, at: snapshot.line(atScale: point, side: Self.key(other)))
            syncing = false
        }
        report()
    }

    /// A click or a drag in the minimap: both editors go to that point of the scale.
    func scroll(toScale point: Double) {
        syncing = true
        for (side, view) in views { setTop(view, at: snapshot.line(atScale: point, side: Self.key(side))) }
        syncing = false
        report()
    }

    /// The editor of one side, while free editing is open.
    func editor(_ side: Side) -> NSView? { views[side] }

    /// Puts the caret at the start of a line and scrolls it a quarter of the way down; the
    /// other editor follows.
    func show(line: Int, side: Side) {
        guard let view = views[side] else { return }
        let ns = view.string as NSString
        let location = line < view.lineStarts.count ? view.lineStarts[line] : ns.length
        view.window?.makeFirstResponder(view)
        view.setSelectedRange(NSRange(location: location, length: 0))
        reveal(line: line, side: side)
    }

    /// Scrolls a line a quarter of the way down, the keyboard and the caret where they are (the
    /// search moves through its results from its own field); the other editor follows.
    func reveal(line: Int, side: Side) {
        guard let view = views[side], let scroll = view.enclosingScrollView else { return }
        let clip = scroll.contentView
        let top = (extent(of: line, in: view)?.y ?? view.frame.height) - clip.bounds.height / 4
        let y = min(max(0, top), max(0, view.frame.height - clip.bounds.height))
        if abs(y - clip.bounds.minY) > 0.5 {
            clip.scroll(to: NSPoint(x: clip.bounds.minX, y: y))
            scroll.reflectScrolledClipView(clip)
        } else {
            moved(side)
        }
    }

    // MARK: Search

    /// The search as the editors paint it: every match, and those on the current hit's line in
    /// the stronger color, as in the comparison's rows.
    private var find: (expression: NSRegularExpression, current: (side: Side, line: Int)?)?

    func paintFind(_ expression: NSRegularExpression?, current: (side: Side, line: Int)?) {
        find = expression.map { ($0, current) }
        for (side, view) in views { paintFind(in: view, side: side) }
    }

    /// Temporary attributes: they color the text without entering it or its undo.
    private func paintFind(in view: PlainTextEditor.KeyTextView, side: Side) {
        guard let layout = view.layoutManager else { return }
        let ns = view.string as NSString
        let all = NSRange(location: 0, length: ns.length)
        layout.removeTemporaryAttribute(.backgroundColor, forCharacterRange: all)
        layout.removeTemporaryAttribute(.foregroundColor, forCharacterRange: all)
        guard let find, all.length > 0 else { return }
        var currentLine: NSRange?
        if let c = find.current, c.side == side, c.line < view.lineStarts.count {
            let start = view.lineStarts[c.line]
            let end = c.line + 1 < view.lineStarts.count ? view.lineStarts[c.line + 1] : ns.length
            currentLine = NSRange(location: start, length: end - start)
        }
        let strong = NSColor(FindPaint.currentColor), soft = NSColor(FindPaint.otherColor)
        for match in find.expression.matches(in: view.string, range: all) where match.range.length > 0 {
            let isCurrent = currentLine.map { NSIntersectionRange($0, match.range).length > 0 } ?? false
            layout.addTemporaryAttributes([.backgroundColor: isCurrent ? strong : soft, .foregroundColor: NSColor.black],
                                          forCharacterRange: match.range)
        }
    }

    /// Tells the minimap where the leading editor is, and whether there is anything to scroll.
    private func report() {
        guard let view = views[leading] ?? views.values.first else { return }
        let key = Self.key(views[leading] != nil ? leading : (leading == .left ? .right : .left))
        let visibleRect = view.visibleRect
        let top = snapshot.scale(atLine: position(atY: visibleRect.minY, in: view), side: key)
        let bottom = snapshot.scale(atLine: position(atY: visibleRect.maxY, in: view), side: key)
        let total = CGFloat(max(snapshot.total, 1))
        let visible = CGFloat(max(bottom - top, 1))
        if viewport.content != total { viewport.content = total }
        if abs(viewport.visible - visible) > 0.01 { viewport.visible = visible }
        if abs(viewport.offset - CGFloat(top)) > 0.01 { viewport.offset = CGFloat(top) }
        // The minimap shows while either file is taller than its editor.
        let scrolls = views.values.contains { v in
            guard let clip = v.enclosingScrollView?.contentView else { return false }
            return v.frame.height > clip.bounds.height + 1
        }
        viewport.scrollable.set(scrolls)
    }

    // MARK: Tests

    /// For tests only: scrolls one editor as the person would.
    func debugScroll(_ side: Side, y: Double) {
        guard let scroll = views[side]?.enclosingScrollView else { return }
        scroll.contentView.scroll(to: NSPoint(x: 0, y: y))
        scroll.reflectScrolledClipView(scroll.contentView)
    }

    /// For tests only: the line position at the top of each editor.
    func debugTops() -> [String: Double] {
        var out: [String: Double] = [:]
        for (side, view) in views { out[Self.key(side)] = position(atY: view.visibleRect.minY, in: view) }
        return out
    }
}
