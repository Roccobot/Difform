import AppKit
import DifformCore
import SwiftUI

/// Measures used to draw rows and to estimate their heights for the minimap.
struct TextMetrics: Equatable {
    var font: NSFont
    var lineHeight: CGFloat
    var charWidth: CGFloat
    var digitsWidth: CGFloat
    /// Line numbers: a monospaced face a little smaller than the text, and how far to raise their
    /// baseline so the digits sit centered on the text's first line (the owner's 1.6.2 round, H).
    var numberFont: NSFont
    var numberRaise: CGFloat
    var tabWidth: Int

    @MainActor
    init(prefs: Prefs, maxLineNumber: Int) {
        font = prefs.nsFont
        let lm = NSLayoutManager()
        lineHeight = ceil(lm.defaultLineHeight(for: font)) + 2
        let sample = "the quick brown fox jumps over the lazy dog, THE QUICK BROWN FOX 0123456789"
        charWidth = (sample as NSString).size(withAttributes: [.font: font]).width / CGFloat(sample.count)
        let digits = max(3, String(maxLineNumber).count)
        numberFont = NSFont.monospacedSystemFont(ofSize: max(8.5, (font.pointSize * 0.8).rounded()), weight: .regular)
        // The middle of the text's line box, measured from its baseline, minus half the height of
        // the digits: the number's baseline goes that far above the text's.
        numberRaise = (font.ascender + font.descender) / 2 - numberFont.capHeight / 2
        digitsWidth = (String(repeating: "8", count: digits) as NSString).size(withAttributes: [.font: numberFont]).width + 12
        tabWidth = max(1, prefs.tabWidth)
    }
}

/// Builds the visible text of a line: tabs expanded, invisibles shown on request, and
/// the changed words highlighted.
enum LineRenderer {
    static func plain(_ line: String, tabWidth: Int) -> String {
        line.contains("\t") ? line.replacingOccurrences(of: "\t", with: String(repeating: " ", count: tabWidth)) : line
    }

    static func attributed(_ line: String, highlights: [Range<Int>], color: Color, tabWidth: Int, invisibles: Bool,
                           syntax: [(range: Range<Int>, kind: SyntaxKind)] = [],
                           marks: [Range<Int>] = [], markColor: Color = .clear,
                           found: [Range<Int>] = [], foundColor: Color = .clear) -> AttributedString {
        var out = AttributedString()
        var offset = 0
        var hl = highlights.makeIterator()
        var current = hl.next()
        var tokens = syntax.makeIterator()
        var token = tokens.next()
        var segment = ""
        var segmentHighlighted = false
        var segmentKind: SyntaxKind? = nil
        // The words a note is about (Bivio-05) take the note's color over the difference's.
        var segmentMarked = false
        // A search result takes its own color over both, with dark text that reads on it.
        var segmentFound = false

        func flush() {
            guard !segment.isEmpty else { return }
            var part = AttributedString(segment)
            if segmentFound {
                part.backgroundColor = foundColor
                part.foregroundColor = .black
            } else if segmentMarked { part.backgroundColor = markColor } else if segmentHighlighted { part.backgroundColor = color }
            if let k = segmentKind, !segmentFound {
                part.foregroundColor = Theme.syntax(k)
                if k == .heading { part.inlinePresentationIntent = .stronglyEmphasized }
                if k == .emphasis { part.inlinePresentationIntent = .emphasized }
            }
            out += part
            segment = ""
        }

        for ch in line {
            while let r = current, offset >= r.upperBound { current = hl.next() }
            while let t = token, offset >= t.range.upperBound { token = tokens.next() }
            let isHighlighted = current.map { $0.contains(offset) } ?? false
            let kind = token.flatMap { $0.range.contains(offset) ? $0.kind : nil }
            let isMarked = marks.contains { $0.contains(offset) }
            let isFound = found.contains { $0.contains(offset) }
            if isHighlighted != segmentHighlighted || kind != segmentKind || isMarked != segmentMarked || isFound != segmentFound {
                flush(); segmentHighlighted = isHighlighted; segmentKind = kind; segmentMarked = isMarked; segmentFound = isFound
            }
            if ch == "\t" {
                segment += invisibles ? "→" + String(repeating: " ", count: max(0, tabWidth - 1)) : String(repeating: " ", count: tabWidth)
            } else if ch == " " && invisibles {
                segment += "·"
            } else {
                segment.append(ch)
            }
            offset += 1
        }
        flush()
        if invisibles {
            var mark = AttributedString("¬")
            mark.foregroundColor = Theme.outline
            out += mark
        }
        return out
    }
}

/// How a row paints the search hits: where they are in a line, and their color (the current
/// result stronger than the others).
struct FindPaint {
    let ranges: (String) -> [Range<Int>]
    let color: Color
    static let none = FindPaint(ranges: { _ in [] }, color: .clear)
    static let currentColor = Color(red: 1.0, green: 0.62, blue: 0.1)
    static let otherColor = Color(red: 1.0, green: 0.87, blue: 0.25)
}

/// Shows its content (the minimap) only while the text is taller than the window, so there is
/// something to scroll. Stable: with the minimap gone the text gets wider and, if anything,
/// shorter, so it doesn't come back by itself.
struct OnlyWhenScrolling<Content: View>: View {
    @ObservedObject var scrollable: Scrollable
    @ViewBuilder let content: () -> Content

    var body: some View {
        if scrollable.scrolls {
            content()
        }
    }
}

struct TextDiffView: View {
    @ObservedObject var model: ComparisonModel
    @ObservedObject var prefs = Prefs.shared
    let comparison: TextComparison

    var body: some View {
        let metrics = TextMetrics(prefs: prefs, maxLineNumber: max(comparison.left.lines.count, comparison.right.lines.count))
        HStack(spacing: 0) {
            if prefs.minimapPosition == .left {
                OnlyWhenScrolling(scrollable: model.viewport.scrollable) { minimap(metrics); Divider() }
            }
            scrollArea(metrics)
            if prefs.minimapPosition == .right {
                OnlyWhenScrolling(scrollable: model.viewport.scrollable) { Divider(); minimap(metrics) }
            }
        }
    }

    private func minimap(_ metrics: TextMetrics) -> some View {
        MinimapView(model: model, viewport: model.viewport, comparison: comparison, metrics: metrics) { y in
            model.scrollToY?(y)
        }
        .frame(width: 64)
    }

    private func scrollArea(_ metrics: TextMetrics) -> some View {
        let renderToken = "\(Theme.paletteKey)|\(model.currentChange ?? -1)|\(model.agentFocus ?? -1)|\(model.findCurrent ?? -1)/\(model.findPaintKey)|\(prefs.viewMode)|\(prefs.wrapLines)|\(prefs.showInvisibles)|\(metrics.font.fontName)|\(metrics.font.pointSize)|\(prefs.tabWidth)|\(model.editing.map { "\($0.rowIndex)\($0.side)" } ?? "-")|\(model.editMode.rawValue)|\(prefs.syntaxColors)"
        let itemsToken = "\(model.changeTick)|\(model.displayItems.count)|\(model.notes.map { "\($0.id)\($0.text.hashValue)\($0.marks.count)" }.joined())|\(model.editingNoteID ?? "-")|\(prefs.noteName)|\(model.displayItems.first?.id ?? 0)|\(model.displayItems.last?.id ?? 0)|\(prefs.viewMode)"
        return DiffTableView(
            items: model.displayItems,
            renderToken: renderToken,
            itemsToken: itemsToken,
            contentToken: "\(model.changeTick)|\(prefs.viewMode)",
            viewport: model.viewport,
            estimatedRowHeight: metrics.lineHeight,
            estimate: { [layout = model.minimapLayout(comparison: comparison, metrics: metrics, prefs: prefs)] row in
                row < layout.heights.count ? layout.heights[row] : metrics.lineHeight
            },
            model: model,
            makeRow: { item in AnyView(itemView(item, metrics)) },
            onWidthChange: { width in
                DispatchQueue.main.async { if abs(model.listWidth - width) > 1 { model.listWidth = width } }
            },
            onDoubleClick: { row, fraction in
                guard row < model.displayItems.count, case .row(let index) = model.displayItems[row].kind else { return false }
                // A double click edits any line, read-only included (card Uguale); the decision
                // lives in the core.
                let open = model.editing.map { (row: $0.rowIndex, side: $0.side == .left ? LineDoubleClick.Side.left : .right) }
                guard let picked = LineDoubleClick.side(row: index, sideBySide: prefs.viewMode == .blocks,
                                                        fraction: Double(fraction), leftIsEmpty: comparison.rows[index].left.isEmpty,
                                                        pointed: prefs.viewMode == .blocks ? nil : pointedSide(row: index),
                                                        openEditor: open, freeEditing: model.fullDraft != nil) else { return false }
                model.editLine(rowIndex: index, side: picked == .left ? .left : .right)
                return model.editing != nil
            },
            onClick: { row, fraction in
                guard row >= 0, row < model.displayItems.count, case .row(let index) = model.displayItems[row].kind else {
                    model.clickedOutsideEditor(row: nil)
                    return
                }
                // Side by side, the other half of the edited row is outside the editor too; the
                // band in the middle holds the copy arrows, which act on their own.
                let half: Side? = prefs.viewMode != .blocks ? nil : fraction < 0.47 ? .left : fraction > 0.53 ? .right : nil
                model.clickedOutsideEditor(row: index, side: half)
                if let ci = comparison.rows[index].changeIndex, model.currentChange != ci { model.select(change: ci, scroll: false) }
            },
            showsScroller: prefs.minimapPosition == .hidden
        )
    }

    /// In the unified view, whose lines of a difference the pointer is on; nil on an unchanged line
    /// and on an open editor.
    private func pointedSide(row index: Int) -> LineDoubleClick.Side? {
        guard model.pointerRow == index, comparison.rows[index].kind != .equal, let side = model.pointerSide else { return nil }
        return side == "right" ? .right : .left
    }

    private func perform(_ action: RowAction, rowIndex: Int) {
        let row = comparison.rows[rowIndex]
        switch action {
        case .edit(let side): model.beginEditing(side: side, rowIndex: rowIndex)
        case .merge(let m): if let ci = row.changeIndex { model.apply(m, change: ci) }
        case .commit(let text): model.finishEditing(text: text)
        case .cancel: model.cancelEditing()
        }
    }

    @ViewBuilder
    private func rowMenu(_ row: DiffRow, rowIndex: Int, side: Side? = nil) -> some View {
        if let ci = row.changeIndex {
            Button(menuTitle(.copyToLeft)) { model.apply(.copyToLeft, change: ci) }
            Button(menuTitle(.copyToRight)) { model.apply(.copyToRight, change: ci) }
            Divider()
            Button(menuTitle(.keepBothAThenB)) { model.apply(.keepBothAThenB, change: ci) }
            Button(menuTitle(.keepBothBThenA)) { model.apply(.keepBothBThenA, change: ci) }
            Divider()
        }
        Button(L("Edit A")) { model.beginEditing(side: .left, rowIndex: rowIndex) }
        Button(L("Edit B")) { model.beginEditing(side: .right, rowIndex: rowIndex) }
        // A note on this row, on the side clicked (the owner's 1.11.0 round, A): side by side each
        // half has its own menu, as a menu is made when its row is drawn and the pointer read
        // there was not where the click came; the middle column has none. Unified, on A. A note
        // already there is edited from its own menu (1.9.0 round, 10). Not while a difference is
        // edited semi-manually (Bivio-22).
        let name = side.map { $0 == .right ? "right" : "left" }
        if model.editing == nil && model.fullDraft == nil && (side != nil || prefs.viewMode != .blocks)
            && model.offersNote(rowIndex: rowIndex, side: name) {
            Divider()
            Button(L("Add a note")) { model.noteFromMenu(rowIndex: rowIndex, side: name) }
        }
    }

    private func menuTitle(_ command: CommandID) -> String { command.tooltip }

    @ViewBuilder
    private func itemView(_ item: DisplayItem, _ metrics: TextMetrics) -> some View {
        switch item.kind {
        case .row(let index):
            let row = comparison.rows[index]
            let selected = row.changeIndex != nil && row.changeIndex == model.currentChange
            let found = model.findCurrent == item.id
            let paint = model.findMatchSet.contains(item.id)
                ? FindPaint(ranges: { [model] in model.findRanges(in: $0) }, color: found ? FindPaint.currentColor : FindPaint.otherColor)
                : .none
            Group {
                if prefs.viewMode == .blocks {
                    // A block right above or below this one shares a single edge line with it.
                    let before = index > 0 ? comparison.rows[index - 1] : nil
                    let after = index + 1 < comparison.rows.count ? comparison.rows[index + 1] : nil
                    BlocksRowView(row: row, comparison: comparison, metrics: metrics, selected: selected, agentFocus: row.changeIndex != nil && row.changeIndex == model.agentFocus, prefs: RowStyle(prefs),
                                  blockAbove: before.flatMap { $0.kind == .equal ? nil : ($0.kind, $0.changeIndex != nil && $0.changeIndex == model.currentChange) },
                                  blockBelow: after.map { $0.kind != .equal } ?? false,
                                  editingSide: model.editing?.rowIndex == index ? model.editing?.side : nil,
                                  editable: model.editingUnlocked,
                                  caretAtStart: model.editing?.caretAtStart ?? false,
                                  onEditorText: { model.editingText = $0 },
                                  perform: { action in perform(action, rowIndex: index) },
                                  noteMarks: { side, line in model.marks(row: index, side: side == .right ? "right" : "left", line: line + 1) },
                                  markColor: model.noteAbove[index]?.first.map(NoteColors.mark) ?? .clear,
                                  onAddNote: { side, line in model.addPersonNote(side: side, line: line + 1) },
                                  sideMenu: { side in AnyView(rowMenu(row, rowIndex: index, side: side)) },
                                  onPointerSide: { side in model.pointerSide = side == .right ? "right" : "left" },
                                  found: paint)
                } else {
                    UnifiedRowView(row: row, comparison: comparison, metrics: metrics, selected: selected, prefs: RowStyle(prefs),
                                   noteMarks: { side, line in model.marks(row: index, side: side == .right ? "right" : "left", line: line + 1) },
                                   markColor: model.noteAbove[index]?.first.map(NoteColors.mark) ?? .clear,
                                   onAddNote: { side, line in model.addPersonNote(side: side, line: line + 1) },
                                   editingSide: model.editing?.rowIndex == index ? model.editing?.side : nil,
                                   caretAtStart: model.editing?.caretAtStart ?? false,
                                   onEditorText: { model.editingText = $0 },
                                   perform: { action in perform(action, rowIndex: index) },
                                   onPointerSide: { side in model.pointerSide = side.map { $0 == .right ? "right" : "left" } },
                                   found: paint)
                }
            }
            .overlay(alignment: .leading) {
                if found { Rectangle().fill(FindPaint.currentColor).frame(width: 4) }
            }
            .overlay {
                // The bottom of the frame of the note right above this row (Bivio-05).
                ForEach(model.noteAbove[index] ?? [], id: \.id) { note in NoteEmbrace(note: note, blocks: prefs.viewMode == .blocks, active: model.editingNoteID == note.id) }
            }
            .contentShape(Rectangle())
            .onTapGesture {
                if let ci = row.changeIndex { model.select(change: ci, scroll: false) }
            }
            .contextMenu { rowMenu(row, rowIndex: index) }
            .onHover { inside in if inside { model.pointerRow = index } }
            .id(item.id)
        case .collapsed(let start, let count):
            CollapsedRowView(count: count, metrics: metrics) { model.expandRun(containing: start) }
                .id(item.id)
        case .note(let noteID):
            if let note = model.notes.first(where: { $0.id == noteID }) {
                NoteCardView(note: note, partner: model.partner(of: note), model: model, metrics: metrics, blocks: prefs.viewMode == .blocks)
                    .id(item.id)
            }
        }
    }
}

/// One aligned row of the side-by-side view: side A, the divider, side B.
struct BlocksRowView: View {
    let row: DiffRow
    let comparison: TextComparison
    let metrics: TextMetrics
    let selected: Bool
    let agentFocus: Bool
    let prefs: RowStyle
    /// The block right above this one (its kind, and whether it is selected), if any.
    var blockAbove: (ChangeKind, Bool)? = nil
    /// Whether a block follows right below: then that one draws the shared line.
    var blockBelow = false
    var editingSide: Side? = nil
    var editable = false
    /// The block editor starts with the caret at the beginning (opened from the keyboard).
    var caretAtStart = false
    /// The open editor's text as it is typed, for the status bar's Apply.
    var onEditorText: (String) -> Void = { _ in }
    var perform: (RowAction) -> Void = { _ in }
    /// The words the note above is about, by side and line index, and the note's color.
    var noteMarks: (Side, Int) -> [Range<Int>] = { _, _ in [] }
    var markColor: Color = .clear
    var onAddNote: ((Side, Int) -> Void)? = nil
    /// The row's menu for a click on one half, which knows its side.
    var sideMenu: ((Side) -> AnyView)? = nil
    /// Told the half the pointer enters.
    var onPointerSide: (Side) -> Void = { _ in }
    var found: FindPaint = .none

    var body: some View {
        let highlights = comparison.highlights(of: row)
        HalvesLayout(gutter: CenterGutter.width) {
            side(.left, lines: comparison.left.lines, range: row.left, highlights: highlights.left)
            CenterGutter(kind: row.kind, selected: selected, leftEmpty: row.left.isEmpty, rightEmpty: row.right.isEmpty, editable: editable,
                         firstLineHeight: metrics.lineHeight + 2, perform: perform)
            side(.right, lines: comparison.right.lines, range: row.right, highlights: highlights.right)
        }
        .fixedSize(horizontal: false, vertical: true)
        .overlay {
            // One straight line above and one below the whole block, across A, the middle
            // column and B, so the edges of a difference read as continuous.
            // Two blocks that touch share one 1-pixel line, in the color halfway between theirs.
            if row.kind != .equal {
                VStack(spacing: 0) {
                    if let (aboveKind, aboveSelected) = blockAbove {
                        let opacity = (selected || aboveSelected) ? 1.0 : 0.6
                        ZStack {
                            Theme.line(aboveKind)
                            Theme.line(row.kind).opacity(0.5)
                        }
                        .opacity(opacity)
                        .frame(height: 1)
                    } else {
                        Theme.line(row.kind).opacity(selected ? 1 : 0.6).frame(height: 1)
                    }
                    Spacer(minLength: 0)
                    if !blockBelow {
                        Theme.line(row.kind).opacity(selected ? 1 : 0.6).frame(height: 1)
                    }
                }
                .allowsHitTesting(false)
            }
        }
        .overlay {
            if agentFocus {
                RoundedRectangle(cornerRadius: 3).strokeBorder(Theme.agentAccent, lineWidth: 2)
            }
        }
    }
}

enum Side {
    case left, right

    var letter: String { self == .left ? "A" : "B" }
    var pasteSlot: PastedTexts.Slot { self == .left ? .left : .right }
}

/// Side A, the middle column and side B, the two sides exactly half of what the middle column
/// leaves each: a stack shares the width by what each side holds, so a side with long lines
/// took more and the middle line moved away from the swap button above it.
struct HalvesLayout: Layout {
    let gutter: CGFloat

    private func half(_ width: CGFloat) -> CGFloat { max(0, (width - gutter) / 2) }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 800
        let h = half(width)
        let widths = [h, gutter, h]
        var height: CGFloat = 0
        for (view, w) in zip(subviews, widths) {
            height = max(height, view.sizeThatFits(ProposedViewSize(width: w, height: proposal.height)).height)
        }
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let h = half(bounds.width)
        var x = bounds.minX
        for (view, w) in zip(subviews, [h, gutter, h]) {
            view.place(at: CGPoint(x: x, y: bounds.minY), proposal: ProposedViewSize(width: w, height: bounds.height))
            x += w
        }
    }
}

/// What a row asks the comparison to do.
enum RowAction {
    case edit(Side)
    case merge(MergeAction)
    case commit(String)
    case cancel
}

extension BlocksRowView {
    /// A change whose two sides are the same once spaces and tabs are removed: nothing would
    /// show what changed, so its invisible characters are drawn.
    static func differsOnlyInSpaces(_ c: TextComparison, _ row: DiffRow) -> Bool {
        func squeeze(_ lines: ArraySlice<String>) -> String {
            lines.joined(separator: "\n").filter { $0 != " " && $0 != "\t" && $0 != "\u{00A0}" }
        }
        return squeeze(c.left.lines[row.left]) == squeeze(c.right.lines[row.right])
    }

    /// One side of the row: its lines, or the editor when that side is being edited.
    /// A double click starts editing.
    @ViewBuilder
    func side(_ side: Side, lines: [String], range: Range<Int>, highlights: [[Range<Int>]]) -> some View {
        if editingSide == side {
            RowEditor(row: row, comparison: comparison, side: side, metrics: metrics, caretAtStart: caretAtStart,
                      onEditorText: onEditorText, perform: perform)
        } else {
            SideBlockView(lines: lines, range: range, highlights: highlights, kind: row.kind, side: side, selected: selected, metrics: metrics, prefs: prefs,
                          spacesOnly: row.kind == .change && BlocksRowView.differsOnlyInSpaces(comparison, row),
                          language: SyntaxLanguage.forFile(side == .left ? comparison.left.title : comparison.right.title),
                          marks: { noteMarks(side, $0) }, markColor: markColor,
                          addNote: onAddNote.map { add in { add(side, $0) } }, found: found)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .contentShape(Rectangle())
                .onHover { inside in if inside { onPointerSide(side) } }
                .contextMenu { sideMenu?(side) }
        }
    }
}

/// The editor in the place of a row's lines on one side, in both views.
struct RowEditor: View {
    let row: DiffRow
    let comparison: TextComparison
    let side: Side
    let metrics: TextMetrics
    let caretAtStart: Bool
    let onEditorText: (String) -> Void
    let perform: (RowAction) -> Void

    var body: some View {
        let text = side == .left ? comparison.left : comparison.right
        let range = side == .left ? row.left : row.right
        InlineEditor(initialText: text.lines[range].joined(separator: "\n"), lineCount: range.count, metrics: metrics,
                     language: SyntaxLanguage.forFile(text.title),
                     side: side, tint: row.kind == .equal ? Theme.accent : Theme.line(row.kind),
                     caretAtStart: caretAtStart,
                     onTextChange: onEditorText,
                     commit: { perform(.commit($0)) }, cancel: { perform(.cancel) })
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .background(Theme.background(row.kind, selected: true))
    }
}

/// A copy of the options the rows draw with. Rows get values, not the shared settings
/// object, so SwiftUI redraws them when an option changes.
struct RowStyle: Equatable {
    var viewMode: ViewMode
    var wrapLines: Bool
    var showInvisibles: Bool
    var syntaxColors: Bool
    /// The highlight palette and intensity: rows redraw when they change.
    var paletteKey: String

    @MainActor init(_ prefs: Prefs) {
        paletteKey = "\(prefs.diffPalette)@\(prefs.intensity(for: prefs.diffPalette))"
        viewMode = prefs.viewMode
        wrapLines = prefs.wrapLines
        showInvisibles = prefs.showInvisibles
        syntaxColors = prefs.syntaxColors
    }
}

/// The column between A and B: it carries each block across, so the eye follows a change
/// from one side to the other.
struct CenterGutter: View {
    let kind: ChangeKind
    let selected: Bool
    let leftEmpty: Bool
    let rightEmpty: Bool
    var editable = false
    /// Height of a block's first line, so the arrows sit centered on it.
    var firstLineHeight: CGFloat = 20
    var perform: (RowAction) -> Void = { _ in }
    @State private var hovering = false

    var body: some View {
        ZStack(alignment: .top) {
            Theme.divider.frame(width: 1).frame(maxWidth: .infinity, maxHeight: .infinity)
            if kind != .equal {
                Theme.background(kind, selected: selected)
                // The middle line runs through blocks too, in the block's own line color, so the
                // middle of the window (under the swap button) reads on every row.
                Theme.line(kind).opacity(selected ? 0.9 : 0.5).frame(width: 1).frame(maxWidth: .infinity, maxHeight: .infinity)
                // Copy this difference across with one click (shown on the selected one and on hover).
                // Side by side so they fit a single line, centered on the block.
                if editable && (selected || hovering) {
                    HStack(spacing: 3) {
                        mergeButton("arrow.left", .copyToLeft, .copyToLeft)
                        mergeButton("arrow.right", .copyToRight, .copyToRight)
                    }
                    .frame(maxHeight: .infinity)
                }
            }
        }
        .onHover { hovering = $0 }
        .frame(width: CenterGutter.width)
        .frame(maxHeight: .infinity)
    }

    static let width: CGFloat = 52

    private func mergeButton(_ symbol: String, _ action: MergeAction, _ command: CommandID) -> some View {
        Button { perform(.merge(action)) } label: {
            Image(systemName: symbol)
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(Theme.mergeGlyph(kind))
                .frame(width: 21, height: 15)
                .background(RoundedRectangle(cornerRadius: 4).fill(Theme.mergeFill(kind)))
        }
        .buttonStyle(.plain)
        .tip(command)
    }
}

struct SideBlockView: View {
    let lines: [String]
    let range: Range<Int>
    let highlights: [[Range<Int>]]
    let kind: ChangeKind
    let side: Side
    let selected: Bool
    let metrics: TextMetrics
    let prefs: RowStyle
    var spacesOnly = false
    var language: SyntaxLanguage? = nil
    /// The words a note is about, by line index of this side.
    var marks: (Int) -> [Range<Int>] = { _ in [] }
    var markColor: Color = .clear
    var addNote: ((Int) -> Void)? = nil
    /// The search hits, by line index of this side.
    var found: FindPaint = .none

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(range.enumerated()), id: \.offset) { (offset, lineIndex) in
                LineView(text: lines[lineIndex], number: lineIndex + 1,
                         highlights: offset < highlights.count ? highlights[offset] : [],
                         kind: kind, selected: selected, onFill: selected, metrics: metrics, prefs: prefs, side: side, forceInvisibles: spacesOnly, language: language,
                         marks: marks(lineIndex), markColor: markColor,
                         onAddNote: addNote.map { add in { add(lineIndex) } },
                         found: found.ranges(lines[lineIndex]), foundColor: found.color, markerTip: false)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .overlay(alignment: .leading) {
            // One tooltip for the signs of the whole block, over their column.
            if !range.isEmpty && kind != .equal {
                Color.clear
                    .frame(width: max(14, metrics.charWidth * 1.6))
                    .padding(.leading, metrics.digitsWidth)
                    .tip(Theme.markerMeaning(kind, sign: Theme.marker(kind)))
                    // Clicks reach the lines; the tooltip is AppKit's, which needs none.
                    .allowsHitTesting(false)
            }
        }
        .background(alignment: .leading) {
            // The line-number column of a block takes a darker tint, or the full accent for
            // the selected difference.
            if !range.isEmpty && kind != .equal {
                Rectangle().fill(selected ? Theme.accent(kind) : Theme.gutter(kind))
                    .frame(width: metrics.digitsWidth + max(14, metrics.charWidth * 1.6))
            }
        }
        .background(range.isEmpty ? Theme.background(kind, selected: selected).opacity(0.45) : Theme.background(kind, selected: selected))
    }
}

struct LineView: View {
    let text: String
    let number: Int?
    let highlights: [Range<Int>]
    let kind: ChangeKind
    let selected: Bool
    /// The number and the sign are on the difference's full color, not on its background.
    var onFill = false
    let metrics: TextMetrics
    let prefs: RowStyle
    var side: Side? = nil
    var markerOverride: String? = nil
    var secondNumber: Int? = nil
    var forceInvisibles = false
    var language: SyntaxLanguage? = nil
    /// The words of this line a note is about, in the note's color.
    var marks: [Range<Int>] = []
    var markColor: Color = .clear
    /// A right click on the line number adds a note to this line (Bivio-05).
    var onAddNote: (() -> Void)? = nil
    /// Where the search hits this line, and their color.
    var found: [Range<Int>] = []
    var foundColor: Color = .clear
    /// Whether this line's sign carries its own tooltip: not on unchanged lines, which have none
    /// to explain, nor inside a block, which has one for all its lines.
    var markerTip = true

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            // Line numbers always show (the owner's 1.6.2 round, H).
            Text(number.map(String.init) ?? "")
                .font(Font(metrics.numberFont))
                .foregroundStyle(onFill && kind != .equal ? Theme.onAccent(kind) : Theme.gutterText)
                .frame(width: metrics.digitsWidth, alignment: .trailing)
                .alignmentGuide(.firstTextBaseline) { d in d[.firstTextBaseline] + metrics.numberRaise }
                .contentShape(Rectangle())
                .contextMenu { if let onAddNote { Button(L("Add a note")) { onAddNote() } } }
            if secondNumber != nil || markerOverride != nil {
                Text(secondNumber.map(String.init) ?? "")
                    .font(Font(metrics.numberFont))
                    .foregroundStyle(Theme.gutterText)
                    .frame(width: metrics.digitsWidth, alignment: .trailing)
                    .alignmentGuide(.firstTextBaseline) { d in d[.firstTextBaseline] + metrics.numberRaise }
            }
            Text(markerOverride ?? Theme.marker(kind))
                .font(Font(metrics.font))
                .foregroundStyle(onFill && kind != .equal ? Theme.onAccent(kind) : Theme.accent(kind))
                .frame(width: max(14, metrics.charWidth * 1.6))
                // The sign's meaning, on its own lines only: side by side a block has one for all
                // its lines (SideBlockView), as every line of it has the same sign. A tooltip is
                // an AppKit view, and one on every line slowed scrolling (the owner's 1.7.0
                // round, 20).
                .modifier(OptionalTip(text: markerTip ? Theme.markerMeaning(kind, sign: markerOverride ?? Theme.marker(kind)) : nil))
            content
                .font(Font(metrics.font))
                .foregroundStyle(Theme.sideText(side))
                .lineLimit(prefs.wrapLines ? nil : 1)
                .truncationMode(.tail)
                .frame(maxWidth: .infinity, alignment: .leading)
                .textSelection(.enabled)
        }
        .padding(.vertical, 1)
        .padding(.trailing, 8)
        .frame(minHeight: metrics.lineHeight, alignment: .topLeading)
    }

    @ViewBuilder
    private var content: some View {
        let invisibles = (prefs.showInvisibles && kind != .equal) || forceInvisibles
        let syntax = prefs.syntaxColors ? (language?.tokens(text) ?? []) : []
        if highlights.isEmpty && !invisibles && syntax.isEmpty && marks.isEmpty && found.isEmpty {
            Text(verbatim: LineRenderer.plain(text, tabWidth: metrics.tabWidth))
        } else {
            Text(LineRenderer.attributed(text, highlights: highlights, color: Theme.word(kind, selected: selected), tabWidth: metrics.tabWidth,
                                         invisibles: invisibles, syntax: syntax, marks: marks, markColor: markColor,
                                         found: found, foundColor: foundColor))
        }
    }
}

/// The unified view: one column, removed lines first, then added lines.
struct UnifiedRowView: View {
    let row: DiffRow
    let comparison: TextComparison
    let metrics: TextMetrics
    let selected: Bool
    let prefs: RowStyle
    /// The words the note above is about, by side and line index, and the note's color.
    var noteMarks: (Side, Int) -> [Range<Int>] = { _, _ in [] }
    var markColor: Color = .clear
    var onAddNote: ((Side, Int) -> Void)? = nil
    var editingSide: Side? = nil
    var caretAtStart = false
    var onEditorText: (String) -> Void = { _ in }
    var perform: (RowAction) -> Void = { _ in }
    /// Told whose lines the pointer enters, nil over an editor or an unchanged line.
    var onPointerSide: (Side?) -> Void = { _ in }
    var found: FindPaint = .none

    private func editor(_ side: Side) -> some View {
        RowEditor(row: row, comparison: comparison, side: side, metrics: metrics, caretAtStart: caretAtStart,
                  onEditorText: onEditorText, perform: perform)
            .onHover { inside in if inside { onPointerSide(nil) } }
    }

    /// The lines of a difference only on one side: A's come first, then B's.
    private func lines(_ side: Side, _ highlights: [[Range<Int>]]) -> some View {
        let text = side == .left ? comparison.left : comparison.right
        let kind: ChangeKind = side == .left ? .deletion : .insertion
        return VStack(alignment: .leading, spacing: 0) {
            ForEach(Array((side == .left ? row.left : row.right).enumerated()), id: \.offset) { (offset, i) in
                LineView(text: text.lines[i], number: side == .left ? i + 1 : nil,
                         highlights: offset < highlights.count ? highlights[offset] : [],
                         kind: kind, selected: selected, metrics: metrics, prefs: prefs, side: side,
                         markerOverride: side == .left ? "−" : "+", secondNumber: side == .left ? nil : i + 1,
                         marks: noteMarks(side, i), markColor: markColor,
                         onAddNote: onAddNote.map { add in { add(side, i) } },
                         found: found.ranges(text.lines[i]), foundColor: found.color)
                    .background(Theme.background(kind, selected: selected))
            }
        }
        .onHover { inside in if inside { onPointerSide(side) } }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if row.kind == .equal, let editingSide {
                editor(editingSide)
            } else if row.kind == .equal {
                let text = comparison.left.lines[row.left.lowerBound]
                LineView(text: text, number: row.left.lowerBound + 1, highlights: [], kind: .equal, selected: false, metrics: metrics, prefs: prefs, markerOverride: " ", secondNumber: row.right.lowerBound + 1,
                         marks: noteMarks(.left, row.left.lowerBound) + noteMarks(.right, row.right.lowerBound), markColor: markColor,
                         onAddNote: onAddNote.map { add in { add(.right, row.right.lowerBound) } },
                         found: found.ranges(text), foundColor: found.color, markerTip: false)
            } else {
                let highlights = comparison.highlights(of: row)
                if editingSide == .left { editor(.left) } else { lines(.left, highlights.left) }
                if editingSide == .right { editor(.right) } else { lines(.right, highlights.right) }
            }
        }
        .overlay(alignment: .leading) {
            if selected { Rectangle().fill(Theme.accent(row.kind)).frame(width: 4) }
        }
    }
}

struct CollapsedRowView: View {
    let count: Int
    let metrics: TextMetrics
    let expand: () -> Void

    var body: some View {
        Button(action: expand) {
            HStack(spacing: 6) {
                Image(systemName: "arrow.up.and.down")
                Text(count == 1 ? L("1 unchanged line") : LF("%d unchanged lines", count))
            }
            .font(.system(size: max(10, metrics.font.pointSize - 2)))
            .foregroundStyle(Theme.secondaryText)
            .frame(maxWidth: .infinity, minHeight: metrics.lineHeight + 4)
            .background(Theme.surfaceHigh)
        }
        .buttonStyle(.plain)
        .tip(L("Show the hidden lines"))
    }
}
