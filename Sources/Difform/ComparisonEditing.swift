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
        // The whole difference, all its rows (Blocchi-01).
        guard let t = textComparison, let ci = index ?? currentChange, let span = t.span(ofDifference: ci) else {
            NSSound.beep()
            return false
        }
        var a = t.left, b = t.right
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
        let changedLeft = a.lines != t.left.lines, changedRight = b.lines != t.right.lines
        commit(left: a, right: b, leftChanged: changedLeft, rightChanged: changedRight, actionName: action.actionName, select: ci)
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
        if mode == .free, let t = textComparison {
            fullDraft = FullDraft(left: t.left.lines.joined(separator: "\n"), right: t.right.lines.joined(separator: "\n"))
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
        fullDraft = FullDraft(left: out.left, right: out.right)
    }

    /// Writes the whole-file editors' texts into the comparison (one undo step) and closes them;
    /// keepOpen leaves them open, for saving while editing.
    func applyFullDraft(keepOpen: Bool = false) {
        guard let draft = fullDraft, let t = textComparison else { fullDraft = nil; return }
        if !keepOpen { fullDraft = nil }
        func lines(_ text: String) -> [String] { text.isEmpty ? [] : text.components(separatedBy: "\n") }
        var a = t.left, b = t.right
        let newLeft = lines(draft.left), newRight = lines(draft.right)
        let leftChanged = newLeft != a.lines, rightChanged = newRight != b.lines
        guard leftChanged || rightChanged else { return }
        a.lines = newLeft
        b.lines = newRight
        commit(left: a, right: b, leftChanged: leftChanged, rightChanged: rightChanged, actionName: L("Edit files"), select: currentChange)
    }

    /// ⌘↩ in the whole-file editors: apply and go back to the comparison, ready to edit blocks.
    func finishFullEditing() {
        applyFullDraft()
        editMode = returnMode ?? .limited
        returnMode = nil
        ToastCenter.shared.show(L("Changes applied"), symbol: "checkmark")
    }

    /// Esc in the whole-file editors: forget what was typed there.
    func cancelFullEditing() {
        fullDraft = nil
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
        guard let t = textComparison, editing == nil, fullDraft == nil, !writingNote, t.changeCount > 0 else { return }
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
        guard let t = textComparison, rowIndex < t.rows.count else { return }
        let row = t.rows[rowIndex]
        editingText = (side == .left ? t.left.lines[row.left] : t.right.lines[row.right]).joined(separator: "\n")
        editing = EditTarget(side: side, range: side == .left ? row.left : row.right, rowIndex: rowIndex)
        if let ci = row.changeIndex { currentChange = ci }
    }

    /// A double click on a line (the owner's 1.6.2 round, I): read-only and semi-manual editing are
    /// two faces of one mode. From read-only the lock opens for this line and closes again when the
    /// editor does; with another line's editor open, that one is applied and this one opens at once.
    /// The side asked for, or the other one when the row has no lines there.
    func editLine(rowIndex: Int, side asked: Side) {
        guard let t = textComparison, rowIndex < t.rows.count, fullDraft == nil, !writingNote else { return }
        let row = t.rows[rowIndex]
        let side: Side = (asked == .left ? row.left : row.right).isEmpty ? (asked == .left ? .right : .left) : asked
        var line = (side == .left ? row.left : row.right).lowerBound
        var index = rowIndex
        if let open = editing {
            if open.rowIndex == rowIndex && open.side == side { return }
            let typed = editingText.isEmpty ? 0 : editingText.components(separatedBy: "\n").count
            // The open editor is applied without leaving the mode: the next line opens in it.
            let back = returnMode
            returnMode = nil
            finishEditing(text: editingText)
            returnMode = back
            // Lines added or removed above, on the same side, move this one.
            if open.side == side && open.range.upperBound <= line { line += typed - open.range.count }
            guard let now = textComparison else { return }
            let found = now.rows.firstIndex { (side == .left ? $0.left : $0.right).contains(line) }
                ?? now.rows.firstIndex { (side == .left ? $0.left : $0.right).lowerBound == line }
            guard let found else { leaveKeyboardEditing(); return }
            index = found
        } else if editMode == .locked {
            returnMode = .locked
            setEditMode(.limited)
        }
        beginEditing(side: side, rowIndex: index)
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
        guard let ci = currentChange, let r = rowIndex(ofChange: ci) else { NSSound.beep(); return }
        beginEditing(side: side, rowIndex: r)
    }

    func cancelEditing() { editing = nil; leaveKeyboardEditing() }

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
        guard let target = editing, let t = textComparison else { editing = nil; return }
        editing = nil
        var newLines = text.components(separatedBy: "\n")
        if text.isEmpty { newLines = [] }
        var a = t.left, b = t.right
        if target.side == .left {
            guard target.range.upperBound <= a.lines.count else { return }
            if Array(a.lines[target.range]) == newLines { return }
            a.lines.replaceSubrange(target.range, with: newLines)
        } else {
            guard target.range.upperBound <= b.lines.count else { return }
            if Array(b.lines[target.range]) == newLines { return }
            b.lines.replaceSubrange(target.range, with: newLines)
        }
        commit(left: a, right: b, leftChanged: target.side == .left, rightChanged: target.side == .right,
               actionName: L("Edit text"), select: t.rows[target.rowIndex].changeIndex ?? currentChange)
    }

    /// Records the change for undo, marks the sides as edited and compares again.
    private func commit(left a: TextDocument, right b: TextDocument, leftChanged: Bool, rightChanged: Bool, actionName: String, select: Int?) {
        guard let t = textComparison else { return }
        let before = (t.left, t.right, leftDirty, rightDirty, currentChange)
        undoManager?.registerUndo(withTarget: self) { model in
            MainActor.assumeIsolated {
                model.restore(left: before.0, right: before.1, leftDirty: before.2, rightDirty: before.3, select: before.4, actionName: actionName)
            }
        }
        undoManager?.setActionName(actionName)
        if leftChanged { leftDirty = true }
        if rightChanged { rightDirty = true }
        recompute(left: a, right: b, select: select)
        // In a package too a change waits for ⌘S, with the unsaved dot, as in any document (the
        // owner's choice Pacchetto-01): written at once, it left nothing to save and no mark.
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
        let kept = notes
        if asPackage {
            // The package copies the files as they are on disk; edits not saved yet go into the
            // copies, never into the originals. From here on the window works on the copies.
            let t = textComparison
            try PackageComparison.create(at: url, left: a, right: b,
                                         leftText: leftDirty ? t.map { Self.encode($0.left) } : nil,
                                         rightText: rightDirty ? t.map { Self.encode($0.right) } : nil,
                                         notes: kept.map(\.saved))
            let contents = try PackageComparison.open(url)
            leftDirty = false
            rightDirty = false
            setSides(left: .file(contents.left), right: .file(contents.right))
            notes = kept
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
            if isDirty { _ = save(in: nil) }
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
        if isDirty { _ = save(in: nil) }
        let out = try PackageComparison.export(package, to: folder)
        ToastCenter.shared.show(LF("Exported to %@", folder.lastPathComponent), symbol: "square.and.arrow.up")
        return out
    }

    private func restore(left a: TextDocument, right b: TextDocument, leftDirty ld: Bool, rightDirty rd: Bool, select: Int?, actionName: String) {
        guard let t = textComparison else { return }
        let current = (t.left, t.right, leftDirty, rightDirty, currentChange)
        undoManager?.registerUndo(withTarget: self) { model in
            MainActor.assumeIsolated {
                model.restore(left: current.0, right: current.1, leftDirty: current.2, rightDirty: current.3, select: current.4, actionName: actionName)
            }
        }
        undoManager?.setActionName(actionName)
        leftDirty = ld
        rightDirty = rd
        recompute(left: a, right: b, select: select)
    }

    // MARK: Find and replace, encodings and line endings

    /// Replaces every match in A, B or both (regular expressions use $1, $2... for groups).
    func replaceAll() {
        guard requireUnlocked(), let t = textComparison, let re = findExpression else { return }
        let template = findRegex ? replaceText : NSRegularExpression.escapedTemplate(for: replaceText)
        var count = 0
        // In free editing the replacement goes into the two editors' texts, which Apply writes.
        if editMode == .free, let draft = fullDraft {
            func replacedText(_ text: String) -> String {
                let range = NSRange(location: 0, length: (text as NSString).length)
                count += re.numberOfMatches(in: text, range: range)
                return re.stringByReplacingMatches(in: text, range: range, withTemplate: template)
            }
            let left = replaceTarget != .right ? replacedText(draft.left) : draft.left
            let right = replaceTarget != .left ? replacedText(draft.right) : draft.right
            guard count > 0 else { ToastCenter.shared.show(L("No results"), symbol: "magnifyingglass"); return }
            fullDraft = FullDraft(left: left, right: right)
            ToastCenter.shared.show(count == 1 ? L("1 replacement") : LF("%d replacements", count), symbol: "arrow.2.squarepath")
            return
        }
        func replaced(_ doc: TextDocument) -> TextDocument {
            var d = doc
            let text = doc.lines.joined(separator: "\n")
            let range = NSRange(location: 0, length: (text as NSString).length)
            count += re.numberOfMatches(in: text, range: range)
            let out = re.stringByReplacingMatches(in: text, range: range, withTemplate: template)
            d.lines = out.isEmpty ? [] : out.components(separatedBy: "\n")
            return d
        }
        let doLeft = replaceTarget != .right, doRight = replaceTarget != .left
        let a = doLeft ? replaced(t.left) : t.left
        let b = doRight ? replaced(t.right) : t.right
        guard count > 0 else { ToastCenter.shared.show(L("No results"), symbol: "magnifyingglass"); return }
        commit(left: a, right: b, leftChanged: a.lines != t.left.lines, rightChanged: b.lines != t.right.lines,
               actionName: L("Replace all"), select: currentChange)
        ToastCenter.shared.show(count == 1 ? L("1 replacement") : LF("%d replacements", count), symbol: "arrow.2.squarepath")
    }

    static let encodings = ["UTF-8", "UTF-8 (BOM)", "UTF-16", "Windows Latin 1", "Mac OS Roman"]

    /// Changes how a side is written when saved: its encoding or its line endings.
    func setFormat(_ side: Side, encoding: String? = nil, lineEnding: TextDocument.LineEnding? = nil) {
        guard requireUnlocked(), let t = textComparison else { return }
        var a = t.left, b = t.right
        func apply(_ d: inout TextDocument) {
            if let encoding { d.encodingName = encoding }
            if let lineEnding { d.lineEnding = lineEnding }
        }
        if side == .left { apply(&a) } else { apply(&b) }
        commit(left: a, right: b, leftChanged: side == .left, rightChanged: side == .right,
               actionName: encoding != nil ? L("Change encoding") : L("Change line endings"), select: currentChange)
    }

    // MARK: Saving

    /// Writes the edited sides. Texts without a file ask where to save them.
    /// Returns false when something could not be written (or the person cancelled).
    @discardableResult
    func save(in window: NSWindow?, only side: Side? = nil) -> Bool {
        // Free editing saves what is typed and stays open.
        if fullDraft != nil { applyFullDraft(keepOpen: true) }
        guard let t = textComparison else { return true }
        var ok = true
        // The sample files stay as they ship (owner's 1.8.0 notes, B): their side is left out, and
        // a save with nothing else to write says so in a toast (owner's 1.10.0 notes, A).
        let savesLeft = pending(.left) && side != .right, savesRight = pending(.right) && side != .left
        if !savesLeft, !savesRight, writesSamples(only: side) {
            refuseSampleSave()
            return false
        }
        if savesLeft { ok = write(t.left, source: left, side: .left, window: window) && ok }
        if savesRight { ok = write(t.right, source: right, side: .right, window: window) && ok }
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

    private func write(_ doc: TextDocument, source: Source?, side: Side, window: NSWindow?) -> Bool {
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
            try Self.encode(doc).write(to: url, options: .atomic)
            if side == .left {
                leftDirty = false
                if source?.url == nil { left = .file(url) }
            } else {
                rightDirty = false
                if source?.url == nil { right = .file(url) }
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

    /// The text in the encoding, line endings and final newline it was read with.
    nonisolated static func encode(_ doc: TextDocument) -> Data {
        let text = doc.text
        switch doc.encodingName {
        case "UTF-8 (BOM)": return Data([0xEF, 0xBB, 0xBF]) + Data(text.utf8)
        case "UTF-16": return text.data(using: .utf16) ?? Data(text.utf8)
        case "Windows Latin 1": return text.data(using: .windowsCP1252) ?? Data(text.utf8)
        case "Mac OS Roman": return text.data(using: .macOSRoman) ?? Data(text.utf8)
        default: return Data(text.utf8)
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
        // The pane decides only where a single file goes in an empty window.
        // Multiple files always follow the same preferences as the window background.
        if ok.count == 1, onPane, left == nil, right == nil {
            accept(urls: ok, preferRight: side == .right)
        } else if ok.count == 1, left != nil || right != nil {
            guard fullDraft != nil else { replace(side, with: ok[0], in: window); return }
            let file = Source.file(ok[0])
            openElsewhere(left: side == .left ? file : nil, right: side == .left ? nil : file, from: window)
        } else if ok.count >= 2, fullDraft != nil || (ok.count == 2 && left != nil && right != nil) {
            let (a, b) = Prefs.shared.abAssignment.arrange(ok[0], ok[1])
            openElsewhere(left: .file(a), right: .file(b), from: window)
        } else {
            accept(urls: ok)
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
        if side == .left { leftDirty = false } else { rightDirty = false }
        let otherDirty = side == .left ? rightDirty : leftDirty
        // With edits still open on the other side, its text in memory is kept and only the new
        // file is read; otherwise both are read again.
        if otherDirty, let t = textComparison, let doc = try? TextLoader.load(url: url) {
            if side == .left {
                left = .file(url)
                recompute(left: doc, right: t.right)
            } else {
                right = .file(url)
                recompute(left: t.left, right: doc)
            }
            releaseUnusedBackups()
            return
        }
        if side == .left { setSides(left: .file(url), right: right) } else { setSides(left: left, right: .file(url)) }
    }

    /// Back to the start screen: no files, the two drop areas and the recent pairs.
    func resetToStart() {
        // The pasted texts go with what the window showed (their question was asked).
        discardAllBackups()
        leftDirty = false
        rightDirty = false
        editing = nil
        // A whole-file draft (free editing) ends with the window's files: left behind, its bar
        // would show again on the next start screen.
        backupTask?.cancel()
        fullDraft = nil
        returnMode = nil
        editMode = .locked
        label = nil
        agentActivity = nil
        agentLive = false
        agentFocus = nil
        findVisible = false
        findText = ""
        undoManager?.removeAllActions(withTarget: self)
        setSides(left: nil, right: nil)
    }

    /// Forgets the edits and reads the files again.
    func revert() {
        leftDirty = false
        rightDirty = false
        editing = nil
        undoManager?.removeAllActions(withTarget: self)
        reload(keepPosition: true)
    }
}
