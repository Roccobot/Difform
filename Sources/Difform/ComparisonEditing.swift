import AppKit
import DifformCore

/// A block of lines being edited by hand: a side, and the lines it replaces.
struct EditTarget: Equatable {
    var side: Side
    var range: Range<Int>
    /// The row the editor is shown in.
    var rowIndex: Int
    /// The caret starts at the beginning of the first line (opened from the keyboard) instead
    /// of at the end of the text (double click).
    var caretAtStart = false
}

/// How the files can be changed: read-only, edited in Difform's own editor, or edited freely
/// in Difform's own editor, side by side.
enum EditMode: String, CaseIterable {
    case locked, limited, free

    var symbol: String {
        switch self {
        case .locked: return "lock.fill"
        case .limited: return "lock.open.fill"
        case .free: return "square.and.pencil"
        }
    }

    /// The official names, used for the menu and the toasts. The two toolbar buttons are named
    /// after the mode they turn on, guided and free editing; with both off the files are in
    /// read-only mode (the owner's 1.7.0 screen test).
    var title: String {
        switch self {
        case .locked: return L("Read-only mode")
        case .limited: return L("Guided editing")
        case .free: return L("Free editing")
        }
    }

    var toast: String { title }
}

/// Where Replace All writes.
enum ReplaceTarget: String, CaseIterable {
    case left, right, both
    var title: String { self == .left ? "A" : (self == .right ? "B" : L("A and B")) }
}

/// How a difference is resolved.
enum MergeAction {
    /// B's version replaces A's (⌘← by default).
    case copyToLeft
    /// A's version replaces B's (⌘→ by default).
    case copyToRight
    /// Both sides get A's lines followed by B's.
    case keepBothAThenB
    /// Both sides get B's lines followed by A's.
    case keepBothBThenA

    var actionName: String {
        switch self {
        case .copyToLeft: return L("Copy to A")
        case .copyToRight: return L("Copy to B")
        case .keepBothAThenB: return L("Keep both (A then B)")
        case .keepBothBThenA: return L("Keep both (B then A)")
        }
    }
}

extension ComparisonModel {
    // MARK: Merging

    /// Resolves a difference (the selected one when none is given).
    @discardableResult
    func apply(_ action: MergeAction, change index: Int? = nil) -> Bool {
        guard requireUnlocked() else { return false }
        // The index is one of the differences on screen, which can be those from before the last
        // edit: the same lines are looked for in the comparison as it is now.
        let shown = textComparison
        applyEditors()
        let moved = isSettling
        // The whole difference, all its rows (Blocchi-01).
        guard let t = settle(), let now = texts,
              let ci = index.map({ moved ? shown.flatMap { EditedTexts.difference(index!, of: $0, in: t) } : $0 }) ?? currentChange,
              let span = t.span(ofDifference: ci) else {
            NSSound.beep()
            return false
        }
        var a = now.left, b = now.right
        let aLines = Array(a.lines[span.left]), bLines = Array(b.lines[span.right])
        switch action {
        case .copyToLeft:
            a.lines.replaceSubrange(span.left, with: bLines)
        case .copyToRight:
            b.lines.replaceSubrange(span.right, with: aLines)
        case .keepBothAThenB:
            a.lines.replaceSubrange(span.left, with: aLines + bLines)
            b.lines.replaceSubrange(span.right, with: aLines + bLines)
        case .keepBothBThenA:
            a.lines.replaceSubrange(span.left, with: bLines + aLines)
            b.lines.replaceSubrange(span.right, with: bLines + aLines)
        }
        commit(left: a, right: b, actionName: action.actionName, select: ci)
        // An agent's change while the person is in free editing: the editors show it, as a step ⌘Z
        // takes back.
        if let draft = fullDraft, let texts { fullDraft = FullDraft(texts, generation: draft.generation) }
        return true
    }

    // MARK: Lock

    /// The editing control in the toolbar: read-only, editing blocks, then whole files.
    func toggleEditingLock() {
        let all = EditMode.allCases
        setEditMode(all[(all.firstIndex(of: editMode)! + 1) % all.count])
    }

    func setEditMode(_ mode: EditMode) {
        guard mode != editMode else { return }
        // Leaving whole-file editing, or a block's editor, keeps what was typed there.
        applyOpenEditor()
        if editMode == .free { applyFullDraft() }
        editMode = mode
        if mode == .free, let t = settle() {
            showInEditors()
            fullSnapshot = FreeEditing.snapshot(of: t)
            // The editors open with the caret at the start of the selected difference's line.
            let row = currentChange.flatMap { rowIndex(ofChange: $0) }.map { t.rows[$0] }
            fullCaretLines = (row?.left.lowerBound ?? 0, row?.right.lowerBound ?? 0)
        }
        ToastCenter.shared.show(mode.toast, symbol: mode.symbol)
    }

    /// Recomputes the comparison of the whole-file editors, a quarter of a second after the last
    /// key, off the main thread (G).
    func refreshFullKinds() {
        fullKindsTask?.cancel()
        guard let draft = fullDraft else { fullCaret = nil; freeScroll.reset(); return }
        let options = Prefs.shared.diffOptions
        fullKindsTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(250))
            guard !Task.isCancelled else { return }
            let snapshot = await Task.detached(priority: .userInitiated) { FreeEditing.snapshot(left: draft.left, right: draft.right, options: options) }.value
            guard !Task.isCancelled, let self, self.fullDraft == draft else { return }
            if self.fullSnapshot != snapshot { self.fullSnapshot = snapshot }
        }
    }

    func updateFullCurrent() {
        var now = fullCaret.flatMap { fullSnapshot.difference(atLine: $0.line, side: $0.side == .left ? "left" : "right") }
        // A difference with no lines on the caret's side has the caret on the line after it: it
        // stays the current one until the caret moves.
        if now == nil, let landed = fullLanded, let caret = fullCaret, landed.side == caret.side, landed.line == caret.line,
           landed.index < fullSnapshot.differenceCount {
            now = landed.index
        }
        if now != fullCurrent { fullCurrent = now }
    }

    /// ⌘↑ and ⌘↓ in the bottom bar, ⌃⌘↑ and ⌃⌘↓ in the editors: the caret goes to the start of
    /// the difference before or after the one under it, on its side, and both editors scroll there
    /// (Scorciatoie-01).
    func goToFullDifference(forward: Bool) {
        let caret = fullCaret ?? (.left, fullCaretLines.0)
        let key = caret.side == .left ? "left" : "right"
        let count = fullSnapshot.differenceCount
        var index: Int?
        if let here = fullCurrent {
            let next = here + (forward ? 1 : -1)
            index = (0..<count).contains(next) ? next : (Prefs.shared.wrapAround && count > 0 ? (next + count) % count : nil)
        } else {
            index = fullSnapshot.difference(from: caret.line, side: key, forward: forward, wrap: Prefs.shared.wrapAround)
        }
        guard let index, let line = fullSnapshot.firstLine(ofDifference: index, side: key) else {
            NSSound.beep()
            return
        }
        fullLanded = (index, caret.side, line)
        freeScroll.show(line: line, side: caret.side)
        updateFullCurrent()
    }

    /// ⌃⌘← and ⌃⌘→ in the whole-file editors: the difference under the caret goes to A or to B
    /// (G). Beeps where the caret's line is in no difference.
    func copyInFullDraft(toLeft: Bool) {
        guard let draft = fullDraft, let caret = fullCaret,
              let out = FreeEditing.copy(left: draft.left, right: draft.right, side: caret.side == .left ? "left" : "right",
                                         line: caret.line, toLeft: toLeft, options: Prefs.shared.diffOptions) else {
            NSSound.beep()
            return
        }
        fullDraft = FullDraft(left: out.left, right: out.right, generation: draft.generation)
    }

    /// Writes the whole-file editors' texts into the comparison and closes them; keepOpen leaves
    /// them open, for saving while editing.
    func applyFullDraft(keepOpen: Bool = false) {
        guard let draft = fullDraft else { return }
        if let now = texts, typed(.left) || typed(.right) {
            let new = now.applying(draftLeft: draft.left, draftRight: draft.right)
            texts?.set(left: new.left, right: new.right)
            if keepOpen { recompute() }
        }
        if !keepOpen { closeFullEditors() }
    }

    /// The whole-file editors go away. All that reached the comparison while they were open, by a
    /// save or by closing them, is one step of Undo.
    private func closeFullEditors() {
        fullDraft = nil
        let base = fullBase
        fullBase = nil
        guard let base, let now = texts, !now.left.sameContent(as: base.left) || !now.right.sameContent(as: base.right) else {
            followFiles()
            return
        }
        registerUndo(left: base.left, right: base.right, select: base.change, actionName: L("Edit files"))
        recompute(select: currentChange)
    }

    /// ⌘↩ in the whole-file editors: apply and go back to the comparison, ready to edit blocks.
    func finishFullEditing() {
        applyFullDraft()
        editMode = returnMode ?? .limited
        returnMode = nil
        ToastCenter.shared.show(L("Changes applied"), symbol: "checkmark")
    }

    /// Esc in the whole-file editors: forget what was typed there since the last save.
    func cancelFullEditing() {
        closeFullEditors()
        editMode = returnMode ?? .limited
        returnMode = nil
    }

    // MARK: From the keyboard

    /// ⇧⌘↩: opens both files whole, the caret at the start of the selected difference's line;
    /// pressed again, applies them and goes back to the mode it came from.
    func toggleWholeFileEditing() {
        guard textComparison != nil, editing == nil else { return }
        if fullDraft != nil { finishFullEditing(); return }
        returnMode = editMode
        setEditMode(.free)
    }

    /// ⌘↩: edits the selected difference (the first one if none is selected) on side A, or B
    /// when A has no lines there, the caret at the start of its first line; ⌘↩ applies it and
    /// goes back to the mode it came from.
    func editSelectedDifferenceFromKeyboard() {
        guard editing == nil, fullDraft == nil, !writingNote, let t = settle(), t.changeCount > 0 else { return }
        if editMode != .limited {
            returnMode = editMode
            setEditMode(.limited)
        }
        let change = currentChange ?? 0
        select(change: change)
        guard let r = rowIndex(ofChange: change) else { return }
        beginEditing(side: t.rows[r].left.isEmpty ? .right : .left, rowIndex: r)
        editing?.caretAtStart = true
    }

    /// After a block edit opened from the keyboard, back to the mode it came from.
    private func leaveKeyboardEditing() {
        guard let mode = returnMode else { return }
        returnMode = nil
        editMode = mode
    }

    /// While locked, a change attempt only reminds where the control is.
    func requireUnlocked() -> Bool {
        if editingUnlocked { return true }
        ToastCenter.shared.show(L("Editing locked: choose an editing mode in the toolbar"), symbol: "lock.fill")
        return false
    }

    // MARK: Editing by hand

    func beginEditing(side: Side, rowIndex: Int) {
        guard requireUnlocked() else { return }
        if editMode == .free { return }
        // Another editor still open is applied first, and the rows on screen can be those from
        // before the last edit: the row is found again in the comparison as it is now.
        let shown = textComparison
        if editing != nil { finishEditing(text: editingText); if !editingUnlocked { return } }
        let moved = isSettling
        guard let t = settle(), let rowIndex = moved ? shown.flatMap({ row(rowIndex, side: side, of: $0, in: t) }) : rowIndex,
              rowIndex < t.rows.count else { return }
        let row = t.rows[rowIndex]
        editingText = (side == .left ? t.left.lines[row.left] : t.right.lines[row.right]).joined(separator: "\n")
        editing = EditTarget(side: side, range: side == .left ? row.left : row.right, rowIndex: rowIndex)
        if let ci = row.changeIndex { currentChange = ci }
    }

    /// The row that now holds the lines a row of `before` had on a side, a moment and an edit ago.
    private func row(_ index: Int, side: Side, of before: TextComparison, in now: TextComparison) -> Int? {
        guard index < before.rows.count else { return nil }
        let old = side == .left ? before.rows[index].left : before.rows[index].right
        guard let line = EditedTexts.line(old.lowerBound, from: side == .left ? before.left.lines : before.right.lines,
                                          to: side == .left ? now.left.lines : now.right.lines) else { return nil }
        return now.rows.firstIndex { (side == .left ? $0.left : $0.right).contains(line) }
            ?? now.rows.firstIndex { (side == .left ? $0.left : $0.right).lowerBound == line }
    }

    /// A double click on a line (the owner's 1.6.2 round, I): read-only and semi-manual editing are
    /// two faces of one mode. From read-only the lock opens for this line and closes again when the
    /// editor does; with another line's editor open, that one is applied and this one opens at once.
    /// The side asked for, or the other one when the row has no lines there.
    func editLine(rowIndex: Int, side asked: Side) {
        guard let t = textComparison, rowIndex < t.rows.count, fullDraft == nil, !writingNote else { return }
        let row = t.rows[rowIndex]
        let side: Side = (asked == .left ? row.left : row.right).isEmpty ? (asked == .left ? .right : .left) : asked
        if let open = editing {
            if open.rowIndex == rowIndex && open.side == side { return }
            // The open editor is applied without leaving the mode: the next line opens in it.
            let back = returnMode
            returnMode = nil
            beginEditing(side: side, rowIndex: rowIndex)
            returnMode = back
            if editing == nil { leaveKeyboardEditing() }
        } else {
            if editMode == .locked {
                returnMode = .locked
                setEditMode(.limited)
            }
            beginEditing(side: side, rowIndex: rowIndex)
            if editing == nil { leaveKeyboardEditing() }
        }
    }

    /// A click outside the open editor applies it and, when the lock opened only for it, closes the
    /// lock again (the owner's 1.6.2 round, I).
    /// The side counts when the row is shown side by side: a click on the other file's half of the
    /// edited row applies it too (the owner's 1.7.0 screen test).
    func clickedOutsideEditor(row: Int?, side: Side? = nil) {
        guard let open = editing, open.rowIndex != row || (side != nil && side != open.side) else { return }
        finishEditing(text: editingText)
    }

    /// Edits the selected difference's lines on one side.
    func beginEditingSelected(side: Side) {
        settle()
        guard let ci = currentChange, let r = rowIndex(ofChange: ci) else { NSSound.beep(); return }
        beginEditing(side: side, rowIndex: r)
    }

    func cancelEditing() {
        editing = nil
        leaveKeyboardEditing()
        followFiles()
    }

    /// Applies the open editor before an action that closes it: only Esc and Cancel throw the
    /// typed text away (the owner's 1.7.0 screen test: the lock and swapping lost it). The mode
    /// is left to the action.
    func applyOpenEditor() {
        guard editing != nil else { return }
        returnMode = nil
        finishEditing(text: editingText)
    }

    /// Replaces the edited lines with the editor's text.
    func finishEditing(text: String) {
        defer { leaveKeyboardEditing() }
        guard let target = editing else { return }
        let change = textComparison.flatMap { target.rowIndex < $0.rows.count ? $0.rows[target.rowIndex].changeIndex : nil }
        editing = nil
        guard let now = texts else { return }
        var a = now.left, b = now.right
        let old = target.side == .left ? a.lines : b.lines
        guard target.range.upperBound <= old.count, let new = FreeEditing.replacement(of: old[target.range], with: text) else {
            followFiles()
            return
        }
        if target.side == .left { a.lines.replaceSubrange(target.range, with: new) } else { b.lines.replaceSubrange(target.range, with: new) }
        commit(left: a, right: b, actionName: L("Edit text"), select: change ?? currentChange)
    }

    /// The texts after an edit: a step of Undo, and the comparison again.
    private func commit(left a: TextDocument, right b: TextDocument, actionName: String, select: Int?) {
        guard let now = texts, !a.sameContent(as: now.left) || !b.sameContent(as: now.right) else { return }
        // While the whole-file editors are open, all that changes is the one step they leave.
        if fullDraft == nil { registerUndo(left: now.left, right: now.right, select: currentChange, actionName: actionName) }
        texts?.set(left: a, right: b)
        recompute(select: select)
        // In a package too a change waits for ⌘S, with the unsaved dot, as in any document (the
        // owner's choice Pacchetto-01): written at once, it left nothing to save and no mark.
    }

    private func registerUndo(left: TextDocument, right: TextDocument, select: Int?, actionName: String) {
        undoManager.registerUndo(withTarget: self) { model in
            MainActor.assumeIsolated { model.restore(left: left, right: right, select: select, actionName: actionName) }
        }
        undoManager.setActionName(actionName)
    }

    /// Undo and Redo: the texts as they were. Whether they are the files' again is worked out from
    /// what was last saved, so a step taken back after a save is an edit to save.
    private func restore(left a: TextDocument, right b: TextDocument, select: Int?, actionName: String) {
        guard let now = texts else { return }
        registerUndo(left: now.left, right: now.right, select: currentChange, actionName: actionName)
        texts?.set(left: a, right: b)
        recompute(select: select)
    }

    /// The .difform package these files belong to, when the comparison was opened from one.
    var package: URL? { left?.url.flatMap(PackageComparison.package(containing:)) }

    // MARK: Saving the comparison

    /// Saves the comparison: as references to the two files (.dre) or as a package with copies.
    func saveComparison(to url: URL, asPackage: Bool) throws {
        guard let a = left?.url, let b = right?.url else {
            throw AgentError(L("Only a comparison of two files on disk can be saved."))
        }
        // Nothing about the sample files is kept (the owner's 1.10.0 notes, A).
        guard !holdsSamples else { throw AgentError(L("You can't apply changes to the sample files.")) }
        // The notes live only in a package (Bivio-05, the owner's choice Dre-01): a .dre is a link
        // to the two files and nothing more.
        if asPackage {
            // The package copies the files as they are on disk; edits not saved yet, or still in an
            // open editor, go into the copies, never into the originals.
            applyEditors()
            try PackageComparison.create(at: url, left: a, right: b,
                                         leftText: leftDirty ? texts.map { try Self.bytes(of: $0.left) } : nil,
                                         rightText: rightDirty ? texts.map { try Self.bytes(of: $0.right) } : nil,
                                         notes: notes.map(\.saved))
            // From here on the window works on the copies: the same texts, so nothing is read
            // again, and what is open and what Undo has stay.
            let contents = try PackageComparison.open(url)
            left = .file(contents.left)
            right = .file(contents.right)
            texts?.markLeftSaved()
            texts?.markRightSaved()
            watchFiles()
            RecentPairs.shared.record(left: contents.left, right: contents.right, isFolder: false)
        } else {
            try ReferenceComparison.write(left: a, right: b, to: url)
            RecentPairs.shared.record(left: a, right: b, isFolder: false)
        }
        savedReference = asPackage ? nil : url
        if asPackage { markNotesSaved() }
        ToastCenter.shared.show(LF("Comparison saved as %@", url.lastPathComponent), symbol: "square.and.arrow.down")
    }

    /// Save comparison on a comparison that came from a .dre or a .difform (Bivio-21, the owner's
    /// choice Salva-01): that file is updated with no questions. A package takes the notes and the
    /// edits not saved yet, into its copies; a .dre only the two links (Dre-01).
    func updateSavedComparison() throws {
        if let package {
            // Files that could not be written have said why: the notes wait with them.
            if hasPendingEdits, !save(in: nil) { return }
            try PackageComparison.writeNotes(notes.map(\.saved), to: package)
            markNotesSaved()
            ToastCenter.shared.show(LF("Comparison saved as %@", package.lastPathComponent), symbol: "square.and.arrow.down")
        } else if let url = savedReference, let a = left?.url, let b = right?.url {
            try ReferenceComparison.write(left: a, right: b, to: url)
            ToastCenter.shared.show(LF("Comparison saved as %@", url.lastPathComponent), symbol: "square.and.arrow.down")
        }
    }

    /// Copies a package's two files to a folder.
    func exportPackage(to folder: URL) throws -> [URL] {
        guard let package else { throw AgentError(L("Only a comparison opened from a .difform package can be exported.")) }
        applyEditors()
        for text in [leftDirty ? texts?.left : nil, rightDirty ? texts?.right : nil].compactMap({ $0 }) { _ = try Self.bytes(of: text) }
        if hasPendingEdits, !save(in: nil) { throw AgentError(L("The files couldn't be saved, so they weren't exported.")) }
        let out = try PackageComparison.export(package, to: folder)
        ToastCenter.shared.show(LF("Exported to %@", folder.lastPathComponent), symbol: "square.and.arrow.up")
        return out
    }

    // MARK: Find and replace, encodings and line endings

    /// Replaces every match in A, B or both (regular expressions use $1, $2... for groups).
    func replaceAll() {
        guard requireUnlocked(), let re = findExpression else { return }
        if editing != nil { finishEditing(text: editingText) }
        guard let now = texts else { return }
        let template = findRegex ? replaceText : NSRegularExpression.escapedTemplate(for: replaceText)
        var count = 0
        func replaced(_ text: String) -> String {
            let range = NSRange(location: 0, length: (text as NSString).length)
            count += re.numberOfMatches(in: text, range: range)
            return re.stringByReplacingMatches(in: text, range: range, withTemplate: template)
        }
        // In free editing the replacement goes into the two editors' texts, which Apply writes.
        let from = fullDraft ?? FullDraft(now)
        let left = replaceTarget != .right ? replaced(from.left) : from.left
        let right = replaceTarget != .left ? replaced(from.right) : from.right
        guard count > 0 else { ToastCenter.shared.show(L("No results"), symbol: "magnifyingglass"); return }
        if fullDraft != nil {
            fullDraft = FullDraft(left: left, right: right, generation: from.generation)
        } else {
            let new = now.applying(draftLeft: left, draftRight: right)
            commit(left: new.left, right: new.right, actionName: L("Replace all"), select: currentChange)
        }
        ToastCenter.shared.show(count == 1 ? L("1 replacement") : LF("%d replacements", count), symbol: "arrow.2.squarepath")
    }

    static let encodings = ["UTF-8", "UTF-8 (BOM)", "UTF-16", "Windows Latin 1", "Mac OS Roman"]

    /// Changes how a side is written when saved: its encoding or its line endings.
    func setFormat(_ side: Side, encoding: String? = nil, lineEnding: TextDocument.LineEnding? = nil) {
        guard requireUnlocked() else { return }
        applyEditors()
        guard let now = texts else { return }
        var a = now.left, b = now.right
        func apply(_ d: inout TextDocument) {
            if let encoding { d.encodingName = encoding }
            if let lineEnding { d.lineEnding = lineEnding }
        }
        if side == .left { apply(&a) } else { apply(&b) }
        commit(left: a, right: b, actionName: encoding != nil ? L("Change encoding") : L("Change line endings"), select: currentChange)
    }

    // MARK: Saving

    /// What is typed in an editor still open goes in the texts, before they are saved or written
    /// another way. The whole-file editors stay open, a block's closes.
    func applyEditors() {
        if editing != nil { finishEditing(text: editingText) }
        applyFullDraft(keepOpen: true)
    }

    /// A text's bytes as they go in its file, or an error the person can read.
    static func bytes(of text: TextDocument) throws -> Data {
        do { return try text.encoded() } catch let error as TextEncodeError {
            throw AgentError(LF("%@ can't be saved as %@.", text.title, error.encoding) + " " + reason(error))
        }
    }

    private static func reason(_ error: TextEncodeError) -> String {
        LF("Line %d has the character '%@', which this encoding doesn't have.", error.line, error.character)
    }

    /// The sides whose text has a character their old encoding can't write become UTF-8 when the
    /// person says so; false when they would rather not save.
    private func settleEncodings(_ sides: [Side]) -> Bool {
        for side in sides {
            guard let now = texts else { return true }
            let text = side == .left ? now.left : now.right
            do { _ = try text.encoded() } catch let error as TextEncodeError {
                let alert = NSAlert()
                alert.messageText = LF("%@ can't be saved as %@.", text.title, error.encoding)
                alert.informativeText = Self.reason(error)
                alert.addButton(withTitle: L("Save as UTF-8"))
                alert.addButton(withTitle: L("Cancel"))
                guard alert.runModal() == .alertFirstButtonReturn else { return false }
                var other = text
                other.encodingName = Self.encodings[0]
                commit(left: side == .left ? other : now.left, right: side == .left ? now.right : other,
                       actionName: L("Change encoding"), select: currentChange)
            } catch { continue }
        }
        return true
    }

    /// Writes the edited sides. Texts without a file ask where to save them.
    /// Returns false when something could not be written (or the person cancelled).
    @discardableResult
    func save(in window: NSWindow?, only side: Side? = nil) -> Bool {
        applyEditors()
        guard texts != nil else { return true }
        var ok = true
        // The sample files stay as they ship (owner's 1.8.0 notes, B): their side is left out, and
        // a save with nothing else to write says so in a toast (owner's 1.10.0 notes, A).
        let savesLeft = pending(.left) && side != .right, savesRight = pending(.right) && side != .left
        if !savesLeft, !savesRight, writesSamples(only: side) {
            refuseSampleSave()
            return false
        }
        guard settleEncodings([savesLeft ? .left : nil, savesRight ? .right : nil].compactMap { $0 }) else { return false }
        if savesLeft { ok = write(.left, window: window) && ok }
        if savesRight { ok = write(.right, window: window) && ok }
        // Each save of a package's files is a step of its history.
        // A history that can't be written is said, never skipped in silence (the 1.8.0 review).
        if ok, savesLeft || savesRight, let package {
            do { try PackageComparison.recordHistory(package, action: "save") } catch {
                ok = false
                let alert = NSAlert()
                alert.messageText = L("The files are saved, but the package history couldn't be updated.")
                alert.informativeText = error.localizedDescription
                if let window { alert.beginSheetModal(for: window) } else { alert.runModal() }
            }
        }
        // A package keeps its notes with its files, so saving updates them too (the owner's 1.7.0
        // screen test: the dot after the title stayed after ⌘S).
        var savesNotes = false
        if ok, side == nil, let package, notesUnsaved {
            do {
                try PackageComparison.writeNotes(notes.map(\.saved), to: package)
                markNotesSaved()
                savesNotes = true
            } catch {
                ok = false
                let alert = NSAlert(error: error)
                if let window { alert.beginSheetModal(for: window) } else { alert.runModal() }
            }
        }
        if ok { agentActivity = nil }
        if ok {
            // Every save says what it did, also when there was nothing to write (the owner's
            // 1.7.0 screen test: 'updated' fits loose files and packages alike).
            let wrote = savesLeft || savesRight || savesNotes
            let text = !wrote ? L("No changes to save")
                : package != nil ? L("Package updated")
                : savesLeft && savesRight ? L("Both files updated") : (savesRight ? L("File B updated") : L("File A updated"))
            ToastCenter.shared.show(text, symbol: wrote ? "checkmark" : "info.circle")
        }
        return ok
    }

    /// ⌘S on the sample files, also while Save is off: a toast says they can't be saved.
    func refuseSampleSave() {
        ToastCenter.shared.show(L("You can't apply changes to the sample files."), symbol: "lock")
    }

    /// Whether saving (one side, or both) would write over a sample file.
    func writesSamples(only side: Side? = nil) -> Bool {
        let folder = AppController.samplesFolder
        return (leftDirty && side != .right && SampleFiles.isSample(left?.url, in: folder))
            || (rightDirty && side != .left && SampleFiles.isSample(right?.url, in: folder))
    }

    private func write(_ side: Side, window: NSWindow?) -> Bool {
        guard let doc = side == .left ? texts?.left : texts?.right else { return true }
        let source = side == .left ? left : right
        var url = source?.url
        if url == nil {
            let panel = NSSavePanel()
            panel.nameFieldStringValue = doc.title.isEmpty ? (side == .left ? "A.txt" : "B.txt") : doc.title
            guard panel.runModal() == .OK, let chosen = panel.url else { return false }
            url = chosen
        }
        guard let url else { return false }
        do {
            ignoreWatchersUntil = Date().addingTimeInterval(1.5)
            try FileWriting.write(Self.bytes(of: doc), to: url)
            if side == .left { texts?.markLeftSaved() } else { texts?.markRightSaved() }
            if source?.url == nil {
                if side == .left { left = .file(url) } else { right = .file(url) }
                watchFiles()
            }
            // A pasted text saved is a file now: its backup goes to the Trash.
            if source?.isPasted == true { releaseUnusedBackups() }
            return true
        } catch {
            let alert = NSAlert(error: error)
            if let window { alert.beginSheetModal(for: window) } else { alert.runModal() }
            return false
        }
    }

    /// Files dropped on the window, by the side they land on, the same in every editing mode (the
    /// owner's 1.11.0 round, C: in free editing a file dropped on a text was written into it as its
    /// path). Saved comparisons open as comparisons (Bivio-11). One file takes the place of its
    /// side, even when both sides are loaded; in free editing, where the texts being written stay,
    /// it opens instead alone on its side, the other one empty (the owner's 1.12.0 round, 05), in a
    /// comparison of its own, in a new tab or window as Settings says, in the usual mode. Two files on a complete comparison, or in free
    /// editing, open a comparison of their own too, placed by the A and B choice.
    func drop(_ dropped: [URL], on side: Side, in window: NSWindow?, onPane: Bool = false) {
        let saved = dropped.filter(AppController.isSavedComparison)
        if !saved.isEmpty { AppController.shared.openSaved(saved, droppedOn: self) }
        let ok = SupportedFiles.filter(dropped.filter { !saved.contains($0) })
        guard !ok.isEmpty else { return }
        switch DropPlan.decide(files: ok.count, on: side == .left ? .left : .right, onPane: onPane,
                               left: left != nil, right: right != nil, freeEditing: fullDraft != nil) {
        case .load(let place):
            accept(urls: ok, preferRight: place == .right)
        case .loadBoth:
            accept(urls: ok)
        case .replace(let place):
            replace(place == .left ? .left : .right, with: ok[0], in: window)
        case .openAlone(let place):
            let file = Source.file(ok[0])
            openElsewhere(left: place == .left ? file : nil, right: place == .left ? nil : file, from: window)
        case .openBoth:
            let (a, b) = Prefs.shared.abAssignment.arrange(ok[0], ok[1])
            openElsewhere(left: .file(a), right: .file(b), from: window)
        case nil:
            break
        }
    }

    private func openElsewhere(left: Source?, right: Source?, from window: NSWindow?) {
        let host = Prefs.shared.preferTabs ? window : nil
        let c = AppController.shared.openComparison(left: left, right: right, tabbedWith: host)
        if host == nil { c.window?.makeKeyAndOrderFront(nil) }
    }

    /// A file dropped on one side takes its place. When that side has edits not saved yet, asks
    /// first: save them, drop them, or keep the file.
    func replace(_ side: Side, with url: URL, in window: NSWindow?) {
        let current = side == .left ? left : right
        guard pending(side), let current else { putFile(url, on: side); return }
        let alert = NSAlert()
        alert.messageText = LF("You're about to add %@ in place of %@, which will be closed: do you want to save its changes?",
                               url.lastPathComponent, current.title)
        alert.addButton(withTitle: L("Save"))
        alert.addButton(withTitle: L("Don't save"))
        alert.addButton(withTitle: L("Cancel"))
        let answer: (NSApplication.ModalResponse) -> Void = { [weak self] response in
            guard let self else { return }
            switch response {
            case .alertFirstButtonReturn:
                if self.save(in: window, only: side) { self.putFile(url, on: side) }
            case .alertSecondButtonReturn:
                self.putFile(url, on: side)
            default:
                break
            }
        }
        if let window { alert.beginSheetModal(for: window, completionHandler: answer) } else { answer(alert.runModal()) }
    }

    /// Loads a file on one side, dropping that side's edits; edits on the other side stay.
    func putFile(_ url: URL, on side: Side) {
        // A block open on this side goes with its text; one on the other side is applied.
        if let open = editing { if open.side == side { cancelEditing() } else { finishEditing(text: editingText) } }
        // With edits not saved on the other side, its text in memory is kept and only the new
        // file is read; otherwise both are read again.
        if side == .left ? rightDirty : leftDirty, !Source.file(url).isDirectory {
            let doc: TextDocument
            do { doc = try TextLoader.load(url: url) } catch {
                // The other side's edits are worth more than a file that can't be shown.
                let alert = NSAlert()
                alert.messageText = (error as? TextLoadError).map(Self.message) ?? error.localizedDescription
                alert.runModal()
                return
            }
            if side == .left { left = .file(url); texts?.loadLeft(doc) } else { right = .file(url); texts?.loadRight(doc) }
            // It is another comparison now: no step to take back, no note on the lines of before,
            // and not the one in the .dre.
            undoManager.removeAllActions(withTarget: self)
            savedReference = nil
            notes.removeAll()
            markNotesSaved()
            watchFiles()
            recompute()
            releaseUnusedBackups()
            return
        }
        if side == .left { setSides(left: .file(url), right: right) } else { setSides(left: left, right: .file(url)) }
    }

    /// Back to the start screen: no files, the two drop areas and the recent pairs.
    func resetToStart() {
        // The pasted texts go with what the window showed (their question was asked).
        discardAllBackups()
        returnMode = nil
        editing = nil
        // A whole-file draft (free editing) ends with the window's files: left behind, its bar
        // would show again on the next start screen.
        backupTask?.cancel()
        fullDraft = nil
        fullBase = nil
        editMode = .locked
        label = nil
        agentActivity = nil
        agentLive = false
        agentFocus = nil
        findVisible = false
        findText = ""
        setSides(left: nil, right: nil)
        // The comparison is over, though the window stays: git difftool goes on to the next file.
        tellClosed()
    }

    /// Forgets the edits and reads the files again.
    func revert() {
        if editing != nil { cancelEditing() }
        // With no texts in memory the whole-file editors, if open, take the files' too.
        texts = nil
        undoManager.removeAllActions(withTarget: self)
        reload(keepPosition: true)
    }
}
