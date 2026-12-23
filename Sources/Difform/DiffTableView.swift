import AppKit
import Combine
import SwiftUI

/// The scrolling list of a text comparison: an NSTableView whose visible rows are drawn by
/// SwiftUI. Only the rows on screen exist, row heights not yet measured are estimated, so
/// opening, scrolling and jumping stay immediate in texts of hundreds of thousands of lines.
struct DiffTableView: NSViewRepresentable {
    let items: [DisplayItem]
    /// Changes whenever the rows' content or look changes (selection, options, notes).
    let renderToken: String
    /// Changes when the list itself changes (new comparison, collapse, notes added).
    let itemsToken: String
    /// Changes when the rows' own content changes (texts, view mode): while it stays the same, a
    /// new list keeps the heights measured for the rows it shares with the old one.
    var contentToken = ""
    let viewport: ViewportState
    let estimatedRowHeight: CGFloat
    /// Estimated height of each item before it is measured.
    let estimate: (Int) -> CGFloat
    let model: ComparisonModel
    let makeRow: (DisplayItem) -> AnyView
    let onWidthChange: (CGFloat) -> Void
    /// A double click on a row: its index and where across the list it happened (0...1).
    /// Returns true when it handled the click (an editor opened), so the click goes no further.
    var onDoubleClick: (Int, CGFloat, CGFloat) -> Bool = { _, _, _ in false }
    /// A single click anywhere in the list: the row (-1 below the last one) and where across the
    /// list it happened (0...1). The click still goes on to the row's own views (text selection,
    /// buttons): selectable text took it before, and a click on a changed line didn't select it
    /// (the owner's 1.6.2 round, E).
    var onClick: (Int, CGFloat) -> Void = { _, _ in }
    /// With the minimap shown the scroll bar is left out: the minimap scrolls the same text, at
    /// the same size, beside it.
    var showsScroller = true

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> NSScrollView {
        let table = NSTableView()
        table.headerView = nil
        table.style = .plain
        table.intercellSpacing = .zero
        table.gridStyleMask = []
        table.selectionHighlightStyle = .none
        table.backgroundColor = .clear
        table.usesAutomaticRowHeights = false
        table.rowHeight = estimatedRowHeight
        table.allowsColumnResizing = false
        table.columnAutoresizingStyle = .uniformColumnAutoresizingStyle
        table.focusRingType = .none
        let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("row"))
        column.resizingMask = .autoresizingMask
        table.addTableColumn(column)

        let scroll = NSScrollView()
        scroll.contentView = RowClipView()
        scroll.documentView = table
        scroll.hasVerticalScroller = true
        scroll.hasHorizontalScroller = false
        scroll.autohidesScrollers = true
        scroll.drawsBackground = true
        scroll.backgroundColor = Theme.nsBackground
        scroll.contentView.postsBoundsChangedNotifications = true

        let c = context.coordinator
        c.table = table
        c.scroll = scroll
        c.parent = self
        table.dataSource = c
        table.delegate = c
        // Double clicks are caught on the table itself, so selectable text inside a row
        // can't swallow them (that kept the editor from opening on changed lines).
        // Double clicks are caught before any view sees them: the selectable text inside a row
        // would otherwise take them to select a word, and the editor would never open.
        c.clickMonitor = NSEvent.addLocalMonitorForEvents(matching: .leftMouseDown) { [weak c] event in
            guard let c, let table = c.table, event.window === table.window else { return event }
            let point = table.convert(event.locationInWindow, from: nil)
            guard table.visibleRect.contains(point) else { return event }
            if event.clickCount == 1 {
                c.parent?.onClick(table.row(at: point), point.x / max(1, table.bounds.width))
                return event
            }
            guard event.clickCount == 2 else { return event }
            return c.doubleClicked(at: point) ? nil : event
        }
        NotificationCenter.default.addObserver(c, selector: #selector(Coordinator.boundsChanged), name: NSView.boundsDidChangeNotification, object: scroll.contentView)
        NotificationCenter.default.addObserver(c, selector: #selector(Coordinator.frameChanged), name: NSView.frameDidChangeNotification, object: scroll.contentView)
        c.subscribe()
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        if scroll.hasVerticalScroller != showsScroller { scroll.hasVerticalScroller = showsScroller }
        let c = context.coordinator
        let old = c.parent
        // The row at the top of the view, taken from the list as it was before this update.
        let anchor = c.topAnchor()
        c.parent = self
        if old?.itemsToken != itemsToken || old?.items.count != items.count {
            if let old, old.contentToken == contentToken, !contentToken.isEmpty {
                // Only notes or collapsed runs changed: the other rows keep their heights. Measured
                // again, every row was estimated for a moment, long lines as two, and adding or
                // saving a note made the rows above it jump (the owner's 1.7.0 screen test).
                c.forgetChanged(old: old.items, new: items)
            } else {
                c.measured.removeAll()
            }
            c.sizers.removeAll()
            c.table?.reloadData()
            // The row at the top stays where it was, and the rows that will show are measured now,
            // before they are drawn: measured as they showed, they were drawn once at their
            // estimated heights and then corrected, and the text jumped (a flash on adding or
            // editing a note, on line-by-line comparison and on the editing mode: the owner's 1.6.1
            // and 1.6.2 rounds, Bivio-16).
            c.pendingAnchor = anchor
            c.settleVisibleRows()
            c.report()
            c.schedulePrefetch()
        } else if old?.renderToken != renderToken {
            // The kept sizers show the rows as they were.
            c.sizers.removeAll()
            if old?.renderToken.split(separator: "|").dropFirst(4) != renderToken.split(separator: "|").dropFirst(4) {
                // A layout option changed (font, wrapping...): every height must be measured again.
                // Without animation: an animated change moved every row for a moment, and switching
                // the editing mode made the text jump (the owner's 1.6.2 round, J).
                c.measured.removeAll()
                c.noteHeights(IndexSet(integersIn: 0..<items.count))
                c.pendingAnchor = anchor
                c.settleVisibleRows()
            }
            c.reloadVisible()
            c.schedulePrefetch()
        }
        if old?.model !== model { c.subscribe() }
    }

    @MainActor
    final class Coordinator: NSObject, NSTableViewDataSource, NSTableViewDelegate {
        var parent: DiffTableView?
        weak var table: NSTableView?
        weak var scroll: NSScrollView?
        private var subscription: Any?
        private var lastWidth: CGFloat = 0
        /// Measured heights by item id, at the current width.
        var measured: [Int: CGFloat] = [:]
        private let sizer = NSHostingController(rootView: AnyView(EmptyView()))
        /// One sizer per row measured while the width changes, kept with its view built, so a
        /// new width costs a layout and not a new view (the owner's 1.7.0 screen test: resizing
        /// was slow). Emptied whenever the rows' content changes.
        var sizers: [Int: NSHostingController<AnyView>] = [:]
        private var pendingRows = IndexSet()
        /// For tests: rows on screen whose height was corrected after they were drawn.
        static var lateVisibleFixes = 0
        /// For tests: every scroll position of the lists, in order, while `recordsScroll` is on.
        static var scrollLog: [CGFloat] = []
        static var recordsScroll = false

        func tableView(_ tableView: NSTableView, heightOfRow row: Int) -> CGFloat {
            guard let parent, row < parent.items.count else { return 1 }
            if let h = measured[parent.items[row].id] { return h }
            return max(1, parent.estimate(row))
        }

        /// Forgets the heights a new list of the same rows may have changed: its notes, its
        /// collapsed runs, and the row right under a note, which the note's frame encloses.
        func forgetChanged(old: [DisplayItem], new: [DisplayItem]) {
            for list in [old, new] {
                for (i, item) in list.enumerated() {
                    switch item.kind {
                    case .row: continue
                    case .collapsed: measured[item.id] = nil
                    case .note:
                        measured[item.id] = nil
                        if i + 1 < list.count { measured[list[i + 1].id] = nil }
                    }
                }
            }
        }

        /// Measures a row at the table's width and keeps its height; true when it differs from
        /// the height the table had for it.
        @discardableResult
        private func measureHeight(row: Int, keepingView: Bool = false) -> Bool {
            guard let parent, let table, row < parent.items.count else { return false }
            let item = parent.items[row]
            // The visible width, the one frameChanged tracks: the table's own frame follows it
            // only at its next layout, and a row measured at the old, narrower width kept a
            // two-line height after it had become one line.
            let width = scroll?.contentView.bounds.width ?? table.bounds.width
            guard width > 150 else { return false }
            let size: CGSize
            if keepingView {
                if sizers.count > 400 { sizers.removeAll() }
                let kept = sizers[item.id] ?? NSHostingController(rootView: parent.makeRow(item))
                sizers[item.id] = kept
                size = kept.sizeThatFits(in: NSSize(width: width, height: 100_000))
            } else {
                sizer.rootView = parent.makeRow(item)
                size = sizer.sizeThatFits(in: NSSize(width: width, height: 100_000))
            }
            let h = max(1, ceil(size.height))
            let old = measured[item.id] ?? parent.estimate(row)
            measured[item.id] = h
            return abs(old - h) > 0.5
        }

        /// Measures the rows that the view shows, with the anchored row at the top, and gives the
        /// table their heights before anything is drawn. A height that changes moves the rows
        /// below it, so the rows shown are looked at again, a few times at most.
        func settleVisibleRows(keepingViews: Bool = false) {
            guard let table, let scroll, let parent, !parent.items.isEmpty else { return }
            applyAnchor()
            for _ in 0..<4 {
                let shown = table.rows(in: scroll.contentView.bounds)
                guard shown.length > 0 else { break }
                var changed = IndexSet()
                for row in shown.location..<min(parent.items.count, shown.location + shown.length)
                where measured[parent.items[row].id] == nil {
                    if measureHeight(row: row, keepingView: keepingViews) { changed.insert(row) }
                }
                guard !changed.isEmpty else { break }
                noteHeights(changed)
                applyAnchor()
            }
            restoreAnchor()
        }

        /// Measures a row as it shows; a height that changes is given to the table a moment later.
        private func measure(row: Int) {
            if measureHeight(row: row) {
                pendingRows.insert(row)
                if pendingRows.count == 1 {
                    DispatchQueue.main.async { [weak self] in
                        guard let self, let table = self.table else { return }
                        let rows = self.pendingRows
                        self.pendingRows = IndexSet()
                        // Rows on screen corrected after they were drawn: each one is a visible jump.
                        let shown = table.rows(in: table.visibleRect)
                        Self.lateVisibleFixes += rows.filter { $0 >= shown.location && $0 < shown.location + shown.length }.count
                        self.updateMeasuredHeights(rows, keepingTop: true)
                        self.report()
                    }
                }
            }
        }

        /// Gives the table new heights at once: an animated change slides every row below them,
        /// which on a window being resized made the whole text dance (the owner's 1.6.2 round, A).
        func noteHeights(_ rows: IndexSet) {
            guard let table, !rows.isEmpty else { return }
            NSAnimationContext.beginGrouping()
            NSAnimationContext.current.duration = 0
            NSAnimationContext.current.allowsImplicitAnimation = false
            table.noteHeightOfRows(withIndexesChanged: rows)
            NSAnimationContext.endGrouping()
        }

        func subscribe() {
            guard let model = parent?.model else { return }
            subscription = model.scrollRequests.sink { [weak self] request in
                self?.scrollTo(id: request.0, anchor: request.1)
            }
            model.scrollToY = { [weak self] y in self?.scroll(toY: y) }
        }

        func numberOfRows(in tableView: NSTableView) -> Int { parent?.items.count ?? 0 }

        var clickMonitor: Any?

        func doubleClicked(at point: NSPoint) -> Bool {
            guard let table else { return false }
            let row = table.row(at: point)
            guard row >= 0 else { return false }
            return parent?.onDoubleClick(row, point.x / max(1, table.bounds.width), point.y - table.rect(ofRow: row).minY) ?? false
        }

        deinit { if let clickMonitor { NSEvent.removeMonitor(clickMonitor) } }

        func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
            guard let parent, row < parent.items.count else { return nil }
            let id = NSUserInterfaceItemIdentifier("HostingCell")
            let cell = (tableView.makeView(withIdentifier: id, owner: nil) as? HostingCell) ?? HostingCell(identifier: id)
            cell.host.show(parent.makeRow(parent.items[row]))
            if measured[parent.items[row].id] == nil { Self.measuredOnScreen += 1; measure(row: row) }
            return cell
        }

        func tableView(_ tableView: NSTableView, shouldSelectRow row: Int) -> Bool { false }

        func reloadVisible() {
            guard let table else { return }
            let range = table.rows(in: table.visibleRect)
            guard range.length > 0 else { return }
            for row in range.location..<(range.location + range.length) {
                if let cell = table.view(atColumn: 0, row: row, makeIfNecessary: false) as? HostingCell, let parent, row < parent.items.count {
                    cell.host.show(parent.makeRow(parent.items[row]))
                    if measured[parent.items[row].id] == nil { measure(row: row) }
                }
            }
        }

        /// The row at the top of the view and how far above the view's top it begins, kept across
        /// a reload of the list until its rows are measured again.
        var pendingAnchor: (id: Int, offset: CGFloat)?

        func topAnchor() -> (id: Int, offset: CGFloat)? {
            guard let table, let scroll, let parent, table.numberOfRows > 0 else { return nil }
            let top = scroll.contentView.bounds.minY
            guard top > 0 else { return nil }
            let row = table.row(at: NSPoint(x: 1, y: top + 0.5))
            guard row >= 0, row < parent.items.count else { return nil }
            return (parent.items[row].id, top - table.rect(ofRow: row).minY)
        }

        /// Puts the anchored row back at the top; the anchor lasts until the end of this turn of
        /// the run loop and the next one, when the rows shown so far have been measured.
        func restoreAnchor() {
            guard let id = pendingAnchor?.id else { return }
            applyAnchor()
            DispatchQueue.main.async { [weak self] in
                DispatchQueue.main.async { if self?.pendingAnchor?.id == id { self?.pendingAnchor = nil } }
            }
        }

        /// Scrolls so the anchored row is at the top again, as far above it as it was.
        private func applyAnchor() {
            guard let anchor = pendingAnchor, let table, let scroll, let parent,
                  let row = parent.items.firstIndex(where: { $0.id == anchor.id }) else { return }
            table.tile()
            let rect = table.rect(ofRow: row)
            // The row may have become shorter (a wider window): its top part stays in view.
            let y = rect.minY + min(anchor.offset, max(0, rect.height - 1))
            let maxY = max(0, table.bounds.height - scroll.contentView.bounds.height)
            scroll.contentView.setBoundsOrigin(NSPoint(x: 0, y: min(maxY, max(0, y))))
            scroll.reflectScrolledClipView(scroll.contentView)
        }

        func scrollTo(id: Int, anchor: UnitPoint) {
            pendingAnchor = nil
            guard let table, let scroll, let parent, let row = parent.items.firstIndex(where: { $0.id == id }) else { return }
            if measureHeight(row: row) { noteHeights(IndexSet(integer: row)) }
            table.layoutSubtreeIfNeeded()
            let rect = table.rect(ofRow: row)
            let visible = scroll.contentView.bounds.height
            let maxY = max(0, table.bounds.height - visible)
            let y = min(maxY, max(0, rect.minY - anchor.y * visible))
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.15
                scroll.contentView.animator().setBoundsOrigin(NSPoint(x: 0, y: y))
            } completionHandler: {
                MainActor.assumeIsolated { scroll.reflectScrolledClipView(scroll.contentView) }
            }
        }

        @objc func boundsChanged() {
            guard let scroll else { return }
            let offset = scroll.contentView.bounds.minY
            if Self.recordsScroll { Self.scrollLog.append(offset) }
            let movement = offset - lastOffset
            lastOffset = offset
            if !movingItself, abs(movement) > 0.5 {
                lastScroll = Date()
                scheduleLookahead(movement: movement)
                schedulePrefetch()
            }
            report()
        }

        // MARK: Measuring ahead

        /// When the view last moved: rows are measured ahead only once it has been still a moment.
        private var lastScroll = Date.distantPast
        private var prefetchWork: DispatchWorkItem?
        private var lastOffset: CGFloat = 0
        private var lookaheadPending = false
        private var lookaheadMovement: CGFloat = 0
        /// True while measuring ahead puts the top row back: that move is not the person's.
        private var movingItself = false
        /// How many rows above and below the view are measured ahead.
        static let prefetchReach = 400
        /// For tests: rows measured ahead, and rows measured as they came on screen.
        static var prefetched = 0
        static var measuredOnScreen = 0

        /// Measures the rows off screen while nothing moves, nearest first, a few milliseconds at a
        /// time, so a row that scrolls into view has its height already. Measuring a row as it
        /// showed took nearly all of a scroll step, which made inertial scrolling look like a low
        /// refresh rate (the owner's 1.7.0 screen test).
        func schedulePrefetch(after delay: TimeInterval = 0.25) {
            prefetchWork?.cancel()
            let work = DispatchWorkItem { [weak self] in self?.prefetch() }
            prefetchWork = work
            DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
        }

        /// Measure a small band on the edge that is about to come into view. The spare work
        /// runs once per turn and stops after a short budget, even in a very large comparison.
        private func scheduleLookahead(movement: CGFloat) {
            lookaheadMovement = movement
            guard !lookaheadPending else { return }
            lookaheadPending = true
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.lookaheadPending = false
                self.measureAhead(movement: self.lookaheadMovement)
            }
        }

        private func measureAhead(movement: CGFloat) {
            guard let table, let scroll, let parent, !scroll.inLiveResize,
                  pendingAnchor == nil, !parent.items.isEmpty else { return }
            let visible = scroll.contentView.bounds
            let shown = table.rows(in: visible)
            guard shown.length > 0 else { return }
            let forward = movement > 0
            let step = forward ? 1 : -1
            var row = forward ? NSMaxRange(shown) : shown.location - 1
            let distance = min(360, max(120, abs(movement) * 3))
            let deadline = CACurrentMediaTime() + 0.003
            var changed = IndexSet()
            while parent.items.indices.contains(row), CACurrentMediaTime() < deadline {
                let rect = table.rect(ofRow: row)
                let gap = forward ? rect.minY - visible.maxY : visible.minY - rect.maxY
                if gap > distance { break }
                if measured[parent.items[row].id] == nil {
                    if measureHeight(row: row) { changed.insert(row) }
                    Self.prefetched += 1
                }
                row += step
            }
            updateMeasuredHeights(changed, keepingTop: !forward)
        }

        private func updateMeasuredHeights(_ rows: IndexSet, keepingTop: Bool) {
            guard !rows.isEmpty else { return }
            let previousAnchor = pendingAnchor
            let anchor = keepingTop ? previousAnchor ?? topAnchor() : nil
            movingItself = true
            defer { movingItself = false }
            noteHeights(rows)
            if let anchor {
                pendingAnchor = anchor
                applyAnchor()
                pendingAnchor = previousAnchor
            }
        }

        private func prefetch() {
            guard let table, let scroll, let parent, !parent.items.isEmpty else { return }
            // Not while the window is resized or the view is still moving: then later.
            if scroll.inLiveResize || Date().timeIntervalSince(lastScroll) < 0.2 { schedulePrefetch(); return }
            // The sizers kept for a resize aren't needed once it is over.
            if !sizers.isEmpty { sizers.removeAll() }
            let start = Date()
            let shown = table.rows(in: scroll.contentView.bounds)
            let count = parent.items.count
            var below = IndexSet(), above = IndexSet()
            var down = shown.location + shown.length, up = shown.location - 1
            let last = min(count, down + Self.prefetchReach), first = max(0, up - Self.prefetchReach + 1)
            while (down < last || up >= first) && Date().timeIntervalSince(start) < 0.004 {
                if down < last {
                    if measured[parent.items[down].id] == nil {
                        if measureHeight(row: down) { below.insert(down) }
                        Self.prefetched += 1
                    }
                    down += 1
                }
                if up >= first {
                    if measured[parent.items[up].id] == nil {
                        if measureHeight(row: up) { above.insert(up) }
                        Self.prefetched += 1
                    }
                    up -= 1
                }
            }
            // Rows below change nothing on screen; rows above move it, so the row at the top is
            // put back where it was.
            updateMeasuredHeights(below, keepingTop: false)
            updateMeasuredHeights(above, keepingTop: true)
            if !below.isEmpty || !above.isEmpty { report() }
            if down < last || up >= first { schedulePrefetch(after: 0.01) }
        }

        @objc func frameChanged() {
            guard let scroll, table != nil else { return }
            let width = scroll.contentView.bounds.width
            if abs(width - lastWidth) > 1 {
                // The rows wrap again at the new width as it changes, with the row at the top held
                // in place and the rows on screen measured before they are drawn: the text follows
                // the window at once, without animation (the owner's 1.6.2 round, A, his first way).
                let anchor = pendingAnchor ?? topAnchor()
                lastWidth = width
                publishWidth(width)
                measured.removeAll()
                noteHeights(IndexSet(integersIn: 0..<(parent?.items.count ?? 0)))
                pendingAnchor = anchor
                // The cells on screen follow the new width by themselves: building their views
                // again at every step made resizing slow.
                settleVisibleRows(keepingViews: true)
            }
            report()
        }

        private var widthWork: DispatchWorkItem?

        /// The new width for the minimap's layout, which goes over every line: while the window is
        /// being resized it is given once the size has held for a moment, not at every frame.
        private func publishWidth(_ width: CGFloat) {
            widthWork?.cancel()
            guard scroll?.inLiveResize == true else { parent?.onWidthChange(width); return }
            let work = DispatchWorkItem { [weak self] in self?.parent?.onWidthChange(width) }
            widthWork = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2, execute: work)
        }

        func report() {
            guard let scroll, let table, let vp = parent?.viewport else { return }
            let offset = scroll.contentView.bounds.minY
            let visible = scroll.contentView.bounds.height
            let rows = table.numberOfRows
            let content = rows > 0 ? max(table.rect(ofRow: rows - 1).maxY, 1) : 1
            if abs(vp.offset - offset) > 0.5 { vp.offset = offset }
            if abs(vp.visible - visible) > 0.5 { vp.visible = visible }
            if abs(vp.content - content) > 0.5 { vp.content = content }
            vp.scrollable.update(content: vp.content, visible: vp.visible)
        }

        /// Scrolls so the estimated position `y` (in list coordinates) is at the top.
        func scroll(toY y: CGFloat) {
            guard let scroll, let table else { return }
            let maxY = max(0, table.bounds.height - scroll.contentView.bounds.height)
            scroll.contentView.setBoundsOrigin(NSPoint(x: 0, y: min(maxY, max(0, y))))
            scroll.reflectScrolledClipView(scroll.contentView)
        }
    }
}

/// The list's clip view, which says when the text is being scrolled.
final class RowClipView: NSClipView {
    /// When the visible part last moved.
    private(set) static var lastMove: CFTimeInterval = 0
    /// How long after the last move scrolling counts as over.
    static let settle: CFTimeInterval = 0.12
    static var scrolling: Bool { CACurrentMediaTime() - lastMove < settle }
    private var catchUp: DispatchWorkItem?

    override func setBoundsOrigin(_ newOrigin: NSPoint) {
        Self.lastMove = CACurrentMediaTime()
        super.setBoundsOrigin(newOrigin)
        // Once scrolling stops, the rows that let a layout go do it once.
        catchUp?.cancel()
        let work = DispatchWorkItem { RowHost.catchUp() }
        catchUp = work
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.settle + 0.02, execute: work)
    }
}

/// A row's hosting view. SwiftUI lays a hosting view out again whenever its place in the window
/// changes, so every row on screen was laid out at each scroll step, even of one point: about
/// 10 ms a step with 34 rows (measured on 1.6.2 and 1.7.0 alike), which made inertial scrolling
/// look like a low refresh rate on the owner's screen (1.7.0 screen test). While the text
/// scrolls, a row whose content and size are the same lets that layout go, since moving it
/// changes nothing drawn in it; when scrolling stops, the rows that let it go do it once.
final class RowHost: NSHostingView<AnyView> {
    /// For tests: how many times the rows were laid out, and how many layouts were let go.
    static var layouts = 0
    static var skipped = 0
    private static var waiting = NSHashTable<RowHost>.weakObjects()
    private var contentChanged = true
    private var laidOutSize = NSSize.zero

    /// Shows a row: the next layout is always done.
    func show(_ view: AnyView) {
        contentChanged = true
        rootView = view
    }

    override func layout() {
        if !contentChanged && bounds.size == laidOutSize && RowClipView.scrolling {
            Self.skipped += 1
            Self.waiting.add(self)
            return
        }
        contentChanged = false
        laidOutSize = bounds.size
        Self.layouts += 1
        super.layout()
    }

    static func catchUp() {
        let rows = waiting.allObjects
        waiting.removeAllObjects()
        for row in rows where row.window != nil { row.contentChanged = true; row.needsLayout = true }
    }
}

final class HostingCell: NSTableCellView {
    let host = RowHost(rootView: AnyView(EmptyView()))

    init(identifier: NSUserInterfaceItemIdentifier) {
        super.init(frame: .zero)
        self.identifier = identifier
        host.translatesAutoresizingMaskIntoConstraints = false
        host.sizingOptions = []
        // A row has no safe area of its own: the title bar is above the list, not over a row.
        host.safeAreaRegions = []
        addSubview(host)
        NSLayoutConstraint.activate([
            host.leadingAnchor.constraint(equalTo: leadingAnchor),
            host.trailingAnchor.constraint(equalTo: trailingAnchor),
            host.topAnchor.constraint(equalTo: topAnchor),
            host.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
    }

    required init?(coder: NSCoder) { fatalError("not used") }
}

