import AppKit
import DifformCore
import SwiftUI

/// The editor that replaces a block's lines while they are edited by hand: plain text,
/// no smart quotes or dashes, ⌘↩ applies and Esc cancels.
struct InlineEditor: View {
    let lineCount: Int
    let metrics: TextMetrics
    let language: SyntaxLanguage?
    let side: Side?
    /// The edited block's own edge color, for the frame and the round Apply button.
    let tint: Color
    /// The caret starts at the beginning instead of the end.
    let caretAtStart: Bool
    /// Told the text at every change, so the status bar's Apply can write it.
    let onTextChange: (String) -> Void
    let commit: (String) -> Void
    let cancel: () -> Void

    @State private var text: String

    init(initialText: String, lineCount: Int, metrics: TextMetrics, language: SyntaxLanguage? = nil, side: Side? = nil,
         tint: Color = Theme.accent, caretAtStart: Bool = false, onTextChange: @escaping (String) -> Void = { _ in },
         commit: @escaping (String) -> Void, cancel: @escaping () -> Void) {
        self.lineCount = lineCount; self.metrics = metrics; self.language = language; self.side = side
        self.tint = tint; self.caretAtStart = caretAtStart
        self.onTextChange = onTextChange; self.commit = commit; self.cancel = cancel
        _text = State(initialValue: initialText)
    }

    var body: some View {
        // Cancel and Apply, with the keys that do the same, are in the window's status bar; Apply
        // is also the round button in the editor's corner.
        PlainTextEditor(text: $text, font: metrics.font, language: Prefs.shared.syntaxColors ? language : nil,
                        side: side, caretAtEnd: !caretAtStart, arrowCorner: 32, onCommit: { commit(text) }, onCancel: cancel)
            .frame(height: CGFloat(min(max(lineCount + 1, 3), 18)) * metrics.lineHeight + 10)
            .background(RoundedRectangle(cornerRadius: 5).fill(Theme.surface))
            .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(tint, lineWidth: 1.5))
            // A round Apply in the bottom right corner, there only while the block is edited, so
            // the edit can be confirmed where the pointer already is (the owner's 1.7.0 screen test).
            .overlay(alignment: .bottomTrailing) {
                Button { commit(text) } label: {
                    Image(systemName: "checkmark")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(tint)
                        .frame(width: 20, height: 20)
                        .background(Circle().fill(tint.opacity(0.16)))
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .help(L("Apply"))
                .accessibilityLabel(L("Apply"))
                .padding(5)
            }
            .padding(6)
            .onChange(of: text) { _, new in onTextChange(new) }
    }
}

/// An AppKit text view: SwiftUI's TextEditor follows the system's smart quotes, which would
/// change code and data.
struct PlainTextEditor: NSViewRepresentable {
    @Binding var text: String
    /// When it goes up the text is another one, shown as it is. While it stays the same, a text
    /// changed from outside (a difference copied, Replace all) is an edit like typing it: ⌘Z takes
    /// it back.
    var generation = 0
    let font: NSFont
    var language: SyntaxLanguage? = nil
    var side: Side? = nil
    /// Where the caret starts: at the end for a block, at the top for a whole file.
    var caretAtEnd = true
    /// Whether the editor takes the keyboard when it appears.
    var takesFocus = true
    /// A line to start on (0-based): the caret goes to its start and the view scrolls to it.
    var caretLine: Int? = nil
    /// False shows a file that can only be read (the half of a comparison whose other file is gone).
    var editable = true
    /// In whole-file editing: every line's kind, for the full-width line colors, and line numbers
    /// in the margin (the owner's 1.6.2 round, G). Nil for a block's editor.
    var lineKinds: [ChangeKind]? = nil
    var numberFont: NSFont? = nil
    /// Where the other file has lines this one lacks: a thin line above that line (by line,
    /// 0-based; the line count for the end), as in the comparison.
    var lineGaps: [Int: ChangeKind] = [:]
    /// The side of a square in the bottom right corner where the pointer is an arrow, for a button
    /// drawn over the text (the round Apply); 0 for none.
    var arrowCorner: CGFloat = 0
    /// False hides the scroll bar: free editing has the minimap, which already shows where the
    /// text is (the owner's 1.8.0 notes, D).
    var showsScroller = true
    /// Told the caret's line (0-based) when it moves.
    var onCaretLine: ((Int) -> Void)? = nil
    /// Given the text view once it is made (free editing scrolls the two editors together).
    var onMade: ((KeyTextView) -> Void)? = nil
    /// Given the files dropped on the text, which then does not write their paths into it.
    var onFileDrop: (([URL]) -> Void)? = nil
    let onCommit: () -> Void
    let onCancel: () -> Void

    final class KeyTextView: NSTextView, NSTextStorageDelegate {
        var onCommit: (() -> Void)?
        var onCancel: (() -> Void)?
        var onFileDrop: (([URL]) -> Void)?

        /// The files being dragged, when they go to `onFileDrop`.
        private func files(_ drag: NSDraggingInfo) -> [URL]? {
            guard onFileDrop != nil else { return nil }
            let urls = ComparisonInput.files(in: drag.draggingPasteboard)
            return urls.isEmpty ? nil : urls
        }
        override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
            files(sender) != nil ? .copy : super.draggingEntered(sender)
        }
        override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
            files(sender) != nil ? .copy : super.draggingUpdated(sender)
        }
        override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
            guard let urls = files(sender) else { return super.performDragOperation(sender) }
            onFileDrop?(urls)
            return true
        }

        /// Over a button drawn on the text the pointer is an arrow, not the text cursor, which
        /// the text view would set over its whole area (the owner's 1.7.0 screen test).
        var arrowCorner: CGFloat = 0 { didSet { if arrowCorner != oldValue { window?.invalidateCursorRects(for: self) } } }
        private var cornerRect: NSRect {
            let v = visibleRect
            return NSRect(x: v.maxX - arrowCorner, y: isFlipped ? v.maxY - arrowCorner : v.minY, width: arrowCorner, height: arrowCorner)
        }
        private func inCorner(_ event: NSEvent) -> Bool {
            arrowCorner > 0 && cornerRect.contains(convert(event.locationInWindow, from: nil))
        }
        override func resetCursorRects() {
            super.resetCursorRects()
            if arrowCorner > 0 { addCursorRect(cornerRect, cursor: .arrow) }
        }
        override func mouseMoved(with event: NSEvent) {
            if inCorner(event) { NSCursor.arrow.set() } else { super.mouseMoved(with: event) }
        }
        override func cursorUpdate(with event: NSEvent) {
            if inCorner(event) { NSCursor.arrow.set() } else { super.cursorUpdate(with: event) }
        }

        /// Each line's kind; a line with no kind is equal. Drawn full width behind the text.
        var lineKinds: [ChangeKind] = [] { didSet { if lineKinds != oldValue { needsDisplay = true; enclosingScrollView?.verticalRulerView?.needsDisplay = true } } }
        var lineGaps: [Int: ChangeKind] = [:] { didSet { if lineGaps != oldValue { needsDisplay = true } } }

        /// Where each line starts, in UTF-16 offsets, for finding a character's line.
        private var lines = FreeEditing.LineIndex("")
        var lineStarts: [Int] { lines.starts }

        func measureLines(_ text: String) {
            lines = FreeEditing.LineIndex(text)
            updateMargin()
        }

        /// The text as Swift keeps its own: `string` reads the text view's storage at every
        /// character, which for a long text compared at every key is slow.
        func plainText() -> String {
            if let data = (string as NSString).data(using: String.Encoding.utf8.rawValue) { return String(decoding: data, as: UTF8.self) }
            var text = string
            text.makeContiguousUTF8()
            return text
        }

        func line(at offset: Int) -> Int { lines.line(at: offset) }

        /// Line numbers in a margin of the text view itself, left of the text (whole-file editing).
        var numberFont: NSFont? { didSet { updateMargin() } }
        private var marginWidth: CGFloat = 0

        func updateMargin() {
            guard let numberFont else { return }
            let digits = max(String(lineStarts.count).count, 2)
            let width = ceil(CGFloat(digits) * ("0" as NSString).size(withAttributes: [.font: numberFont]).width) + 12
            if abs(width - marginWidth) > 0.5 {
                marginWidth = width
                textContainerInset = NSSize(width: width + 6, height: 4)
            }
        }

        override func drawBackground(in rect: NSRect) {
            super.drawBackground(in: rect)
            guard !lineKinds.isEmpty || numberFont != nil, let layout = layoutManager, let container = textContainer else { return }
            let glyphs = layout.glyphRange(forBoundingRect: rect, in: container)
            let origin = textContainerOrigin
            let attributes: [NSAttributedString.Key: Any] = numberFont.map { [.font: $0, .foregroundColor: NSColor(Theme.gutterText)] } ?? [:]
            // A difference's numbers stand out (the owner's 1.7.0 screen test): semibold, in the
            // difference's color, on the darker tint of the comparison's number column.
            let strongFont = numberFont.map { font in
                NSFont(descriptor: font.fontDescriptor.addingAttributes([.traits: [NSFontDescriptor.TraitKey.weight: NSFont.Weight.semibold]]),
                       size: font.pointSize) ?? font
            }
            // The caret's line in the editor with the keyboard (whole-file editing): a light band
            // over its colors and its number in the text color, so the caret is easy to find (the
            // owner's 1.7.0 screen test).
            let caretLine = numberFont != nil && window?.firstResponder === self && selectedRange().length == 0
                ? line(at: selectedRange().location) : nil
            layout.enumerateLineFragments(forGlyphRange: glyphs) { fragment, used, _, range, _ in
                let offset = layout.characterIndexForGlyph(at: range.location)
                let (line, showsNumber) = self.lines.fragment(at: offset)
                let y = fragment.minY + origin.y
                let kind = line < self.lineKinds.count ? self.lineKinds[line] : .equal
                if kind != .equal {
                    NSColor(Theme.background(kind, selected: false)).setFill()
                    NSRect(x: rect.minX, y: y, width: rect.width, height: fragment.height).fill()
                    if self.numberFont != nil {
                        NSColor(Theme.gutter(kind)).setFill()
                        NSRect(x: 0, y: y, width: self.marginWidth + 3, height: fragment.height).fill()
                    }
                }
                if line == caretLine {
                    NSColor(Theme.text.opacity(0.12)).setFill()
                    NSRect(x: rect.minX, y: y, width: rect.width, height: fragment.height).fill()
                }
                // The number on the line's first fragment, centered on the text's line box.
                guard self.numberFont != nil, showsNumber else { return }
                var attributes = attributes
                if kind != .equal, let strongFont {
                    attributes[.font] = strongFont
                    attributes[.foregroundColor] = NSColor(Theme.accent(kind))
                }
                if line == caretLine, let strongFont {
                    attributes[.font] = strongFont
                    attributes[.foregroundColor] = Theme.nsText
                }
                let label = String(line + 1) as NSString
                let size = label.size(withAttributes: attributes)
                label.draw(at: NSPoint(x: self.marginWidth - size.width, y: y + (used.height - size.height) / 2), withAttributes: attributes)
            }
            // The extra line after a final line feed has no glyphs, no color and no number.
            for (line, kind) in lineGaps {
                let y: CGFloat
                if line < lineStarts.count, lineStarts[line] < (string as NSString).length {
                    let glyph = layout.glyphIndexForCharacter(at: lineStarts[line])
                    y = layout.lineFragmentRect(forGlyphAt: glyph, effectiveRange: nil).minY + origin.y
                } else {
                    y = layout.usedRect(for: container).maxY + origin.y
                }
                guard y >= rect.minY - 2, y <= rect.maxY + 2 else { continue }
                NSColor(Theme.line(kind)).setFill()
                NSRect(x: rect.minX, y: max(0, y - 1), width: rect.width, height: 2).fill()
            }
        }

        override func becomeFirstResponder() -> Bool {
            let ok = super.becomeFirstResponder()
            if ok { (delegate as? Coordinator)?.reportCaret(self); needsDisplay = true }
            return ok
        }

        override func resignFirstResponder() -> Bool {
            let ok = super.resignFirstResponder()
            if ok, numberFont != nil { needsDisplay = true }
            return ok
        }

        override func keyDown(with event: NSEvent) {
            let flags = event.modifierFlags.intersection([.command, .option, .control, .shift])
            if event.keyCode == 53 { onCancel?(); return }                                   // Esc
            if event.keyCode == 36 && flags == .command { onCommit?(); return }               // ⌘↩
            if event.charactersIgnoringModifiers?.lowercased() == "d" && flags == .command { duplicateLines(nil); return } // ⌘D
            super.keyDown(with: event)
        }

        override func performKeyEquivalent(with event: NSEvent) -> Bool {
            let flags = event.modifierFlags.intersection([.command, .option, .control, .shift])
            if window?.firstResponder === self, event.charactersIgnoringModifiers?.lowercased() == "d", flags == .command {
                duplicateLines(nil); return true
            }
            // ⌘↩ applies here, before the menu sees it (the menu's ⌘↩ edits the selected difference).
            if window?.firstResponder === self, event.keyCode == 36, flags == .command {
                onCommit?(); return true
            }
            return super.performKeyEquivalent(with: event)
        }

        /// The whole lines the selection touches (the caret's line when nothing is selected).
        private var selectedLineRange: NSRange {
            (string as NSString).lineRange(for: selectedRange())
        }

        @objc func duplicateLines(_ sender: Any?) {
            let ns = string as NSString
            let range = selectedLineRange
            var block = ns.substring(with: range)
            if !block.hasSuffix("\n") { block = "\n" + block }
            let insertAt = NSMaxRange(range)
            if shouldChangeText(in: NSRange(location: insertAt, length: 0), replacementString: block) {
                replaceCharacters(in: NSRange(location: insertAt, length: 0), with: block)
                didChangeText()
                undoManager?.setActionName(L("Duplicate line"))
            }
        }

        /// Sorts the selected lines A to Z (all of them when the selection is a single line).
        @objc func sortSelectedLines(_ sender: Any?) {
            let ns = string as NSString
            var range = selectedLineRange
            if ns.substring(with: range).components(separatedBy: "\n").filter({ !$0.isEmpty }).count < 2 {
                range = NSRange(location: 0, length: ns.length)
            }
            let text = ns.substring(with: range)
            let trailing = text.hasSuffix("\n")
            var lines = (trailing ? String(text.dropLast()) : text).components(separatedBy: "\n")
            lines.sort { $0.localizedStandardCompare($1) == .orderedAscending }
            let out = lines.joined(separator: "\n") + (trailing ? "\n" : "")
            if shouldChangeText(in: range, replacementString: out) {
                replaceCharacters(in: range, with: out)
                didChangeText()
                undoManager?.setActionName(L("Sort selected lines"))
            }
        }

        override func validateMenuItem(_ item: NSMenuItem) -> Bool {
            if item.action == #selector(sortSelectedLines(_:)) || item.action == #selector(duplicateLines(_:)) { return isEditable }
            return super.validateMenuItem(item)
        }

        override func menu(for event: NSEvent) -> NSMenu? {
            let menu = super.menu(for: event) ?? NSMenu()
            menu.insertItem(.separator(), at: 0)
            let sort = NSMenuItem(title: L("Sort selected lines"), action: #selector(sortSelectedLines(_:)), keyEquivalent: "")
            if let s = ShortcutStore.shared.shortcut(for: .sortLines) {
                sort.keyEquivalent = s.key
                sort.keyEquivalentModifierMask = s.flags
            }
            menu.insertItem(sort, at: 0)
            let dup = NSMenuItem(title: L("Duplicate line"), action: #selector(duplicateLines(_:)), keyEquivalent: "d")
            dup.keyEquivalentModifierMask = .command
            menu.insertItem(dup, at: 0)
            return menu
        }

        override func willOpenMenu(_ menu: NSMenu, with event: NSEvent) {
            super.willOpenMenu(menu, with: event)
            AutoFillItems.strip(menu)
        }

        /// Where the text changed since it was last colored; nil after more than one change.
        private var changed: (range: NSRange?, count: Int) = (nil, 0)
        nonisolated func textStorage(_ storage: NSTextStorage, didProcessEditing mask: NSTextStorageEditActions, range: NSRange, changeInLength: Int) {
            guard mask.contains(.editedCharacters) else { return }
            MainActor.assumeIsolated { changed = (changed.count == 0 ? range : nil, changed.count + 1) }
        }

        /// Colors the lines that changed. Coloring them all at every key made the system lay out
        /// the whole text again, and typing in a file of thousands of lines slow.
        func highlightChanges() {
            let ns = string as NSString
            guard var range = changed.range, NSMaxRange(range) <= ns.length else { return highlight() }
            // One character more: after a line feed that is the line it made, still in the colors
            // it had as the end of the line above.
            range.length = min(range.length + 1, ns.length - range.location)
            highlight(ns.lineRange(for: range))
        }

        /// Colors the code, line by line, with the same rules as the comparison.
        var language: SyntaxLanguage?
        var baseInk = Theme.nsText
        func highlight(_ part: NSRange? = nil) {
            guard let storage = textStorage else { return }
            changed = (nil, 0)
            let part = part ?? NSRange(location: 0, length: storage.length)
            storage.beginEditing()
            storage.removeAttribute(.foregroundColor, range: part)
            storage.addAttribute(.foregroundColor, value: baseInk, range: part)
            if let language {
                let end = NSMaxRange(part)
                var location = part.location
                for line in (string as NSString).substring(with: part).components(separatedBy: "\n") {
                    let lineNS = line as NSString
                    // Character offsets to UTF-16 offsets within the line.
                    var utf16At: [Int] = [0]
                    utf16At.reserveCapacity(line.count + 1)
                    var acc = 0
                    for ch in line { acc += ch.utf16.count; utf16At.append(acc) }
                    for token in language.tokens(line) {
                        let start = utf16At[token.range.lowerBound], end = utf16At[token.range.upperBound]
                        storage.addAttribute(.foregroundColor, value: NSColor(Theme.syntax(token.kind)),
                                             range: NSRange(location: location + start, length: end - start))
                    }
                    location += lineNS.length + 1
                    if location > end { break }
                }
            }
            storage.endEditing()
        }
    }

    final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: PlainTextEditor
        /// The generation of the text on screen.
        var generation: Int
        /// The text is being changed to the one the model has: nothing to tell it.
        var following = false
        /// The text on screen, kept as Swift keeps its own: the text view's is slow to compare.
        var shown: String
        init(_ parent: PlainTextEditor) { self.parent = parent; generation = parent.generation; shown = parent.text }
        func textDidChange(_ notification: Notification) {
            guard let view = notification.object as? KeyTextView else { return }
            shown = view.plainText()
            view.measureLines(shown)
            if !following { parent.text = shown }
            view.highlightChanges()
        }

        /// Only the editor with the keyboard tells where its caret is: in free editing the other
        /// one sets its own caret when it appears.
        func textViewDidChangeSelection(_ notification: Notification) {
            guard let view = notification.object as? KeyTextView, view.window?.firstResponder === view else { return }
            if view.numberFont != nil { view.needsDisplay = true }
            reportCaret(view)
        }

        func reportCaret(_ view: KeyTextView) {
            parent.onCaretLine?(view.line(at: view.selectedRange().location))
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> NSScrollView {
        let scroll = KeyTextView.scrollableTextView()
        scroll.drawsBackground = false
        scroll.borderType = .noBorder
        scroll.hasVerticalScroller = showsScroller
        let view = KeyTextView(frame: .zero)
        view.isRichText = false
        view.isEditable = editable
        view.allowsUndo = true
        view.isAutomaticQuoteSubstitutionEnabled = false
        view.isAutomaticDashSubstitutionEnabled = false
        view.isAutomaticTextReplacementEnabled = false
        view.isAutomaticSpellingCorrectionEnabled = false
        view.isContinuousSpellCheckingEnabled = false
        view.isGrammarCheckingEnabled = false
        view.drawsBackground = false
        view.font = font
        view.baseInk = Theme.nsSideText(side)
        view.textColor = view.baseInk
        view.insertionPointColor = Theme.nsText
        view.textContainerInset = NSSize(width: 4, height: 4)
        view.isVerticallyResizable = true
        view.autoresizingMask = [.width]
        view.textContainer?.widthTracksTextView = true
        view.string = text
        view.delegate = context.coordinator
        view.onCommit = onCommit
        view.onCancel = onCancel
        view.onFileDrop = onFileDrop
        view.arrowCorner = arrowCorner
        view.language = language
        view.measureLines(text)
        view.highlight()
        view.textStorage?.delegate = view
        scroll.documentView = view
        if let lineKinds, let numberFont {
            view.lineKinds = lineKinds
            view.numberFont = numberFont
        }
        view.lineGaps = lineGaps
        onMade?(view)
        let atEnd = caretAtEnd, focus = takesFocus, line = caretLine
        DispatchQueue.main.async {
            if focus { view.window?.makeFirstResponder(view) }
            let ns = view.string as NSString
            var location = atEnd ? ns.length : 0
            if let line, line > 0 {
                // The start of that line: skip `line` line breaks.
                var count = 0, i = 0
                while i < ns.length && count < line {
                    if ns.character(at: i) == 10 { count += 1 }
                    i += 1
                }
                location = i
            }
            view.setSelectedRange(NSRange(location: location, length: 0))
            if line != nil {
                view.layoutManager?.ensureLayout(for: view.textContainer!)
                view.scrollRangeToVisible(NSRange(location: location, length: 0))
            }
        }
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        context.coordinator.parent = self
        guard let view = scroll.documentView as? KeyTextView else { return }
        view.onCommit = onCommit
        view.onCancel = onCancel
        let coordinator = context.coordinator
        if !coordinator.shown.sameBytes(as: text) {
            // The text changes from outside: the caret stays where it was.
            let caret = view.selectedRange()
            view.breakUndoCoalescing()
            coordinator.following = true
            if editable, coordinator.generation == generation {
                let edit = Self.difference(from: view.string as NSString, to: text as NSString)
                if view.shouldChangeText(in: edit.range, replacementString: edit.new) {
                    view.replaceCharacters(in: edit.range, with: edit.new)
                    view.didChangeText()
                }
                view.breakUndoCoalescing()
            } else {
                view.string = text
                view.measureLines(text)
                view.highlight()
            }
            coordinator.shown = text
            coordinator.following = false
            view.setSelectedRange(NSRange(location: min(caret.location, (text as NSString).length), length: 0))
        }
        coordinator.generation = generation
        if view.font != font { view.font = font }
        if scroll.hasVerticalScroller != showsScroller { scroll.hasVerticalScroller = showsScroller }
        if let lineKinds { view.lineKinds = lineKinds }
        view.lineGaps = lineGaps
    }
}

extension PlainTextEditor {
    /// The one stretch that turns a text into another: what is between the parts they share at the
    /// start and at the end, never through the middle of a character.
    static func difference(from old: NSString, to new: NSString) -> (range: NSRange, new: String) {
        let shorter = min(old.length, new.length)
        var top = 0
        while top < shorter, old.character(at: top) == new.character(at: top) { top += 1 }
        var bottom = 0
        while bottom < shorter - top, old.character(at: old.length - 1 - bottom) == new.character(at: new.length - 1 - bottom) { bottom += 1 }
        if top > 0, UTF16.isLeadSurrogate(old.character(at: top - 1)) { top -= 1 }
        if bottom > 0, UTF16.isTrailSurrogate(old.character(at: old.length - bottom)) { bottom -= 1 }
        return (NSRange(location: top, length: old.length - top - bottom),
                new.substring(with: NSRange(location: top, length: new.length - top - bottom)))
    }
}

/// The third editing mode: both files whole, side by side, in Difform's editor (syntax colors,
/// ⌘D duplicates a line, ⌃⌘↩ sorts the selected lines). ⌘↩ applies and goes back to the
/// comparison; Esc forgets the changes; the status bar has the same two buttons. The two files
/// scroll together by corresponding lines, with the minimap of the comparison where the person
/// keeps it (the owner's 1.7.0 screen test).
struct FullFileEditorView: View {
    @ObservedObject var model: ComparisonModel
    @ObservedObject var prefs = Prefs.shared
    let comparison: TextComparison

    private func binding(_ side: Side) -> Binding<String> {
        Binding(get: { side == .left ? (model.fullDraft?.left ?? "") : (model.fullDraft?.right ?? "") },
                set: { text in
                    if side == .left { model.fullDraft?.left = text } else { model.fullDraft?.right = text }
                })
    }

    var body: some View {
        let metrics = TextMetrics(prefs: prefs, maxLineNumber: max(comparison.left.lines.count, comparison.right.lines.count))
        let scrollable = model.freeScroll.viewport.scrollable
        HStack(spacing: 0) {
            if prefs.minimapPosition == .left {
                OnlyWhenScrolling(scrollable: scrollable) { minimap; Divider() }
            }
            editor(.left, metrics: metrics)
            Divider()
            editor(.right, metrics: metrics)
            if prefs.minimapPosition == .right {
                OnlyWhenScrolling(scrollable: scrollable) { Divider(); minimap }
            }
        }
    }

    private var minimap: some View {
        FreeMinimapView(snapshot: model.fullSnapshot, current: model.fullCurrent, viewport: model.freeScroll.viewport) { point in
            model.freeScroll.scroll(toScale: Double(point))
        }
        .frame(width: 64)
    }

    /// The differences with no lines on this side, where the comparison draws a thin line.
    private func gaps(_ side: Side) -> [Int: ChangeKind] {
        var out: [Int: ChangeKind] = [:]
        for d in model.fullSnapshot.differences {
            let lines = side == .left ? d.left : d.right
            if lines.isEmpty { out[lines.lowerBound] = d.kind }
        }
        return out
    }

    private func editor(_ side: Side, metrics: TextMetrics) -> some View {
        PlainTextEditor(text: binding(side), generation: model.fullDraft?.generation ?? 0, font: metrics.font,
                        language: prefs.syntaxColors ? SyntaxLanguage.forFile(side == .left ? comparison.left.title : comparison.right.title) : nil,
                        side: side, caretAtEnd: false, takesFocus: side == .left,
                        caretLine: side == .left ? model.fullCaretLines.0 : model.fullCaretLines.1,
                        lineKinds: side == .left ? model.fullSnapshot.kinds.left : model.fullSnapshot.kinds.right,
                        numberFont: metrics.numberFont,
                        lineGaps: gaps(side),
                        showsScroller: prefs.minimapPosition == .hidden,
                        onCaretLine: { line in model.fullCaret = (side, line) },
                        onMade: { view in model.freeScroll.attach(view, side: side) },
                        onFileDrop: { urls in model.drop(urls, on: side, in: NSApp.keyWindow) },
                        onCommit: { model.finishFullEditing() }, onCancel: { model.cancelFullEditing() })
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// The minimap of free editing: the differences on the scale the two editors share, the visible
/// part, and a click or a drag that moves both editors.
struct FreeMinimapView: View {
    let snapshot: FreeEditing.Snapshot
    let current: Int?
    let viewport: ViewportState
    let scrollTo: (CGFloat) -> Void

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .topLeading) {
                MinimapScaledMarkers(viewport: viewport, layout: Self.layout(snapshot), current: current, focus: nil)
                MinimapViewportView(viewport: viewport)
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        let total = max(viewport.content, viewport.visible, 1)
                        let fraction = min(1, max(0, value.location.y / max(1, geo.size.height)))
                        let target = fraction * total - viewport.visible / 2
                        scrollTo(max(0, min(target, viewport.content - viewport.visible)))
                    }
            )
        }
        .background(Theme.barBackground)
        .tip(L("Minimap: click or drag to move through the text"))
    }

    static func layout(_ s: FreeEditing.Snapshot) -> MinimapLayout {
        var layout = MinimapLayout()
        let total = max(s.total, 1)
        layout.total = CGFloat(total)
        for segment in s.segments {
            guard let index = segment.difference else { continue }
            layout.markers.append(MinimapMarker(start: CGFloat(segment.start / total), end: CGFloat((segment.start + segment.length) / total),
                                                kind: segment.kind, changeIndex: index))
        }
        return layout
    }
}
