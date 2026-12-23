import AppKit
import Combine
import DifformCore
import SwiftUI

/// One comparison window. AppKit owns the window (fast to open, native tabs); SwiftUI draws it.
final class ComparisonWindow: NSWindow {
    weak var leftDropRegion: DropPane.Host?
    weak var rightDropRegion: DropPane.Host?

    override func sendEvent(_ event: NSEvent) {
        if let controller = windowController as? ComparisonWindowController,
           let panel = controller.recentsPanel,
           [.leftMouseDown, .rightMouseDown, .otherMouseDown].contains(event.type) {
            // A click in the panel must never select the pane underneath it.
            if panel.bounds.contains(panel.convert(event.locationInWindow, from: nil)) {
                super.sendEvent(event)
            } else {
                controller.hideRecents()
            }
            return
        }
        if event.type == .leftMouseDown, attachedSheet == nil {
            let point = event.locationInWindow
            // Clicking outside the paste field removes its focus even on a non-focusable surface.
            if let field = firstResponder as? PasteTargetView, !field.bounds.contains(field.convert(point, from: nil)) {
                makeFirstResponder(nil)
            }
            if let region = leftDropRegion, region.contains(point) {
                region.select()
            } else if let region = rightDropRegion, region.contains(point) {
                region.select()
            }
        }
        super.sendEvent(event)
    }
}

@MainActor
final class ComparisonWindowController: NSWindowController, NSWindowDelegate, NSMenuItemValidation, NSToolbarItemValidation {
    let model: ComparisonModel
    private var cancellables: Set<AnyCancellable> = []
    private(set) var recentsPanel: NSHostingView<RecentPairsView>?
    private var recentsObservation: AnyCancellable?
    private static let recentsFade: TimeInterval = 0.12

    init(model: ComparisonModel, activate: Bool = true) {
        self.model = model
        let window = ComparisonWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1180, height: 760),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        // The title bar shows the page's color below it, in both themes.
        window.titlebarAppearsTransparent = true
        window.backgroundColor = Theme.nsBackground
        window.toolbarStyle = .unified
        window.tabbingIdentifier = "DifformComparison"
        window.tabbingMode = Prefs.shared.preferTabs ? .preferred : .automatic
        // macOS keeps the size and place in the app's own defaults, whatever the instance: another
        // copy of Difform (Instance) would move the person's window, so only theirs remembers it.
        if Instance.current == nil { window.setFrameAutosaveName("DifformComparisonWindow") }
        window.isReleasedWhenClosed = false
        super.init(window: window)
        window.delegate = self

        let root = ComparisonView(model: model) { [weak self] a, b in
            self?.openPair(a, b)
        }
        let hosting = NSHostingController(rootView: root)
        hosting.sceneBridgingOptions = []
        // Keep the SwiftUI comparison and the transient Recents panel as siblings.
        // SwiftUI owns the hosting view's subviews and can reorder them on updates.
        let container = NSViewController()
        container.view = NSView(frame: NSRect(origin: .zero, size: window.frame.size))
        container.addChild(hosting)
        container.view.addSubview(hosting.view)
        hosting.view.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            hosting.view.leadingAnchor.constraint(equalTo: container.view.leadingAnchor),
            hosting.view.trailingAnchor.constraint(equalTo: container.view.trailingAnchor),
            hosting.view.topAnchor.constraint(equalTo: container.view.topAnchor),
            hosting.view.bottomAnchor.constraint(equalTo: container.view.bottomAnchor)
        ])
        window.contentViewController = container
        window.setContentSize(NSSize(width: 1180, height: 760))
        installToolbar()

        model.objectWillChange
            .receive(on: DispatchQueue.main)
            .sink { [weak self] in self?.updateTitle() }
            .store(in: &cancellables)
        updateTitle()
        model.documentFocusRequests
            .sink { [weak self] in self?.focusDocument() }
            .store(in: &cancellables)
        NotesIntro.shared.$visible
            .receive(on: DispatchQueue.main)
            .sink { [weak self] on in self?.toolbarDelegate.highlightSave(on) }
            .store(in: &cancellables)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    /// After the search: the editor that is open takes the keyboard back (in free editing the side
    /// of the caret), otherwise the window itself, where the shortcuts of the comparison work.
    private func focusDocument() {
        guard let window else { return }
        var editor: NSView?
        if model.fullDraft != nil {
            editor = model.freeScroll.editor(model.fullCaret?.side ?? .left)
        } else if model.editing != nil, let content = window.contentView {
            func find(_ view: NSView) -> NSView? {
                view is PlainTextEditor.KeyTextView ? view : view.subviews.lazy.compactMap(find).first
            }
            editor = find(content)
        }
        window.makeFirstResponder(editor)
    }

    func languageChanged() {
        hideRecents(animated: false)
        installToolbar()
        updateTitle()
    }

    private func installToolbar() {
        // One identifier per window: AppKit keeps toolbars with the same identifier in step, so
        // the Export button a package adds to its own toolbar went into every window's, twice
        // with a second package, and laying out the duplicate ended the app.
        let toolbar = NSToolbar(identifier: "DifformToolbar-\(model.id)")
        toolbar.displayMode = .iconOnly
        toolbar.delegate = toolbarDelegate
        window?.toolbar = toolbar
    }

    private lazy var toolbarDelegate = ToolbarDelegate(controller: self)

    func updateTitle() {
        guard let window else { return }
        // Notes not saved in the comparison get a dot after its title; the close button's dot
        // stands for anything not saved, text or notes (the owner's 1.7.0 screen test).
        window.title = model.notesUnsaved ? model.title + " \u{2022}" : model.title
        window.subtitle = model.subtitle
        window.representedURL = model.left?.url
        window.isDocumentEdited = model.hasPendingEdits || model.notesUnsaved
        toolbarDelegate.refreshLock()
    }

    private func openPair(_ a: URL, _ b: URL) {
        AppController.shared.openComparison(left: .file(a), right: .file(b), tabbedWith: window)
    }

    /// What is not saved is asked about first: save it, leave it, or keep the window open.
    func windowShouldClose(_ sender: NSWindow) -> Bool {
        if closeConfirmed {
            closeConfirmed = false
        } else if model.notesUnsaved {
            confirmNotes(sender) { [weak self, weak sender] confirmed in
                guard confirmed, let self, let sender else { return }
                self.closeConfirmed = true
                sender.performClose(nil)
            }
            return false
        } else {
            guard confirmDiscard(sender) else { return false }
        }
        // The last comparison window goes back to the start screen instead of closing.
        let others = AppController.shared.controllers.filter { $0 !== self && ($0.window?.isVisible ?? false) }
        if others.isEmpty && !AppController.shared.isTerminating && (model.left != nil || model.right != nil) {
            model.resetToStart()
            return false
        }
        return true
    }

    /// The questions about the notes, and then the edits, are answered: the window can close.
    private var closeConfirmed = false

    /// Notes not saved in a .difform (Bivio-20, Dre-01): save the comparison, or lose them. The text
    /// files' edits are another matter, asked about in the same sheet or in the next one. `done`
    /// gets false when the person changes their mind or something could not be written.
    func confirmNotes(_ sender: NSWindow, done: @escaping (Bool) -> Void) {
        guard sender.attachedSheet == nil else { done(false); return }
        // A sheet has gone before whatever follows it opens or closes the window.
        let after: (@escaping () -> Void) -> Void = { step in DispatchQueue.main.async { step() } }
        // A package already: save the notes there, as the edits are. A .dre keeps no notes, so
        // it gets the choice below, which offers the package alone.
        if let saved = model.package {
            let alert = NSAlert()
            alert.messageText = LF("Do you want to save the notes in %@?", saved.lastPathComponent)
            alert.informativeText = L("If you don't save them, the notes added or changed will be lost.")
            alert.addButton(withTitle: L("Save"))
            alert.addButton(withTitle: L("Cancel"))
            alert.addButton(withTitle: L("Don't save"))
            alert.beginSheetModal(for: sender) { [weak self, weak sender] response in
                after {
                    guard let self, let sender else { return }
                    switch response {
                    case .alertFirstButtonReturn:
                        do { try self.model.updateSavedComparison() } catch {
                            NSAlert(error: error).beginSheetModal(for: sender)
                            done(false)
                            return
                        }
                        done(!self.model.notesUnsaved && self.confirmDiscard(sender))
                    case .alertThirdButtonReturn: done(self.confirmDiscard(sender))
                    default: done(false)
                    }
                }
            }
            return
        }
        // One sheet for the notes and, when there are any, the pending edits (the owner's 1.7.0
        // round, 15): Don't save drops both, Save the files only writes the edits and drops the
        // notes, the package keeps both in its copies (the original files are never changed).
        let dirty = model.hasPendingEdits
        SaveChoice.present(on: sender, title: L("Do you want to close the files?"),
                           subtitle: dirty
                               ? L("There are pending changes: choose whether to apply them. Also, notes aren't stored in your documents: save the comparison as a package to keep them.")
                               : L("The notes won't be saved.\nSave the comparison as a package to keep them."),
                           closeAnyway: { after { done(true) } },
                           saveFiles: dirty ? { [weak self, weak sender] in
                               after {
                                   guard let self, let sender else { return }
                                   done(self.model.save(in: sender))
                               }
                           } : nil,
                           cancelled: { done(false) }) { [weak self] asPackage in
            self?.saveComparison(asPackage: asPackage) { saved in after { done(saved) } }
        }
    }

    /// Unsaved edits: save them, leave them, or keep the window as it is. The sample files' edits
    /// are just dropped, as they can't be saved (the owner's 1.10.0 notes, A).
    func confirmDiscard(_ sender: NSWindow) -> Bool {
        guard model.hasPendingEdits else { return true }
        let alert = NSAlert()
        // Pasted texts exist only in Difform: unsaved, they go to the Trash (the owner's 1.13.0
        // request).
        let pasted = [model.isPasted(.left), model.isPasted(.right)].filter { $0 }.count
        if pasted > 0 {
            alert.messageText = pasted == 2 ? L("Do you want to save the pasted texts?") : L("Do you want to save the pasted text?")
            alert.informativeText = pasted == 2 ? L("If you don't save them, the pasted texts will go to the Trash.")
                                                : L("If you don't save it, the pasted text will go to the Trash.")
        } else {
            alert.messageText = L("Do you want to save the changes?")
            alert.informativeText = L("Your edits will be lost if you don't save them.")
        }
        alert.addButton(withTitle: L("Save"))
        alert.addButton(withTitle: L("Cancel"))
        alert.addButton(withTitle: L("Don't save"))
        // When both sides were edited, either one can also be saved alone, from a card that
        // shows its file (as the recent comparisons do).
        let onlyLeft = NSApplication.ModalResponse(rawValue: 9001), onlyRight = NSApplication.ModalResponse(rawValue: 9002)
        if model.pending(.left) && model.pending(.right) {
            let cards = SaveOneSideCards(left: model.left?.url, leftTitle: model.left?.title ?? "A",
                                         right: model.right?.url, rightTitle: model.right?.title ?? "B") { side in
                NSApp.stopModal(withCode: side == .left ? onlyLeft : onlyRight)
                alert.window.orderOut(nil)
            }
            let host = NSHostingView(rootView: cards)
            host.frame = NSRect(x: 0, y: 0, width: 300, height: host.fittingSize.height)
            alert.accessoryView = host
        }
        switch alert.runModal() {
        case .alertFirstButtonReturn: return model.save(in: sender)
        // The other side's edits are dropped with the window.
        case onlyLeft: return model.save(in: sender, only: .left)
        case onlyRight: return model.save(in: sender, only: .right)
        case .alertThirdButtonReturn: return true
        default: return false
        }
    }

    /// ⌘Z in the window: the steps on the comparison, or those of the editor that is open.
    func windowWillReturnUndoManager(_ window: NSWindow) -> UndoManager? { model.activeUndo }

    /// The order of use that ⌥⇥ follows (Bivio-04).
    func windowDidBecomeKey(_ notification: Notification) {
        ComparisonSwitcher.shared.touch(model.id)
        (window?.firstResponder as? PasteTargetView)?.updateCaret()
    }

    func windowDidResignKey(_ notification: Notification) {
        hideRecents()
        (window?.firstResponder as? PasteTargetView)?.updateCaret()
    }

    /// The first note's explanation follows the Save comparison button when the window changes size.
    func windowDidResize(_ notification: Notification) {
        layoutRecents()
        if NotesIntro.shared.visible { toolbarDelegate.locateSave() }
    }

    func windowWillClose(_ notification: Notification) {
        hideRecents(animated: false)
        model.close()
        AppController.shared.windowClosed(self)
    }

    // MARK: Actions (reached through the responder chain from menus and shortcuts)

    @objc func showRecents(_ sender: Any?) {
        if recentsPanel != nil { hideRecents(); return }
        guard let window, let content = window.contentView, window.attachedSheet == nil else { return }
        let panel = NSHostingView(rootView: recentPairs(maxWidth: window.contentLayoutRect.width - 76))
        panel.alphaValue = 0
        panel.wantsLayer = true
        panel.layer?.shadowOpacity = 0.24
        panel.layer?.shadowRadius = 16
        panel.layer?.shadowOffset = CGSize(width: 0, height: -4)
        content.addSubview(panel, positioned: .above, relativeTo: nil)
        recentsPanel = panel
        layoutRecents()
        recentsObservation = RecentPairs.shared.objectWillChange
            .receive(on: DispatchQueue.main)
            .sink { [weak self] in self?.layoutRecents() }
        guard window.isVisible else { panel.alphaValue = 1; return }
        NSAnimationContext.runAnimationGroup { context in
            context.duration = Self.recentsFade
            panel.animator().alphaValue = 1
        }
    }

    /// The SwiftUI content host lays out its own tree. Size the extra AppKit
    /// subview explicitly and use the whole window, including its title bar.
    private func layoutRecents() {
        guard let panel = recentsPanel, let window, let content = window.contentView else { return }
        let limit = max(1, window.contentLayoutRect.width - 76)
        if panel.rootView.maxWidth != limit { panel.rootView.maxWidth = limit }
        let size = panel.fittingSize
        let center = content.convert(NSPoint(x: window.frame.width / 2, y: window.frame.height / 2), from: nil)
        let rect = NSRect(x: center.x - size.width / 2, y: center.y - size.height / 2,
                          width: size.width, height: size.height)
        panel.frame = content.backingAlignedRect(rect, options: .alignAllEdgesNearest)
        panel.layoutSubtreeIfNeeded()
    }

    func hideRecents(animated: Bool = true) {
        guard let panel = recentsPanel else { return }
        recentsObservation = nil
        recentsPanel = nil
        guard animated, window?.isVisible == true else { panel.removeFromSuperview(); return }
        NSAnimationContext.runAnimationGroup { context in
            context.duration = Self.recentsFade
            panel.animator().alphaValue = 0
        } completionHandler: {
            panel.removeFromSuperview()
        }
    }

    func recentPairs(maxWidth: CGFloat) -> RecentPairsView {
        RecentPairsView(maxWidth: maxWidth) { [weak self] pair in
            guard let self else { return }
            self.hideRecents()
            // Reuse the start screen. Keep a comparison with a loaded side intact.
            let empty = self.model.left == nil && self.model.right == nil && !self.model.isLoading
            RecentPairs.open(pair, into: empty ? self.model : nil)
        } clear: { [weak self] in
            guard let self, let window = self.window else { return }
            self.hideRecents()
            RecentsMenu.confirmClearing(in: window)
        }
    }

    // In free editing the differences are those of the two editors, with the caret in one of them.
    @objc func nextChange(_ sender: Any?) { model.fullDraft != nil ? model.goToFullDifference(forward: true) : model.nextChange() }
    @objc func previousChange(_ sender: Any?) { model.fullDraft != nil ? model.goToFullDifference(forward: false) : model.previousChange() }
    @objc func nextNote(_ sender: Any?) { model.goToNote(forward: true) }
    @objc func previousNote(_ sender: Any?) { model.goToNote(forward: false) }
    @objc func swapSides(_ sender: Any?) { model.swap() }

    /// ⌘O and ⌘P (Bivio-05, Bivio-12): a note on the selected difference, on A or on B, written at
    /// once; always on the side asked for (Lato-01). A row that has a note already opens it (Note-01).
    @objc func addNoteLeft(_ sender: Any?) { addNote(on: "left") }
    @objc func addNote(_ sender: Any?) { addNote(on: "right") }

    private func addNote(on side: String) {
        guard let t = model.textComparison, let ci = model.currentChange,
              let row = t.rows.first(where: { $0.changeIndex == ci }) else { NSSound.beep(); return }
        let place = NotePlacement.shortcut(asked: side, in: row)
        model.addPersonNote(side: place.side == "left" ? .left : .right, line: place.line, change: ci)
    }
    @objc func showFind(_ sender: Any?) { model.openFind() }
    @objc func findNextMatch(_ sender: Any?) { model.findVisible = true; model.findNext() }
    @objc func findPreviousMatch(_ sender: Any?) { model.findVisible = true; model.findNext(backwards: true) }

    @objc func toggleEditingLock(_ sender: Any?) { model.toggleEditingLock() }
    @objc func copyToLeft(_ sender: Any?) { copyDifference(toLeft: true) }
    @objc func copyToRight(_ sender: Any?) { copyDifference(toLeft: false) }
    private func copyDifference(toLeft: Bool) {
        if model.fullDraft != nil { model.copyInFullDraft(toLeft: toLeft) } else { model.apply(toLeft ? .copyToLeft : .copyToRight) }
    }
    @objc func keepBothAThenB(_ sender: Any?) { model.apply(.keepBothAThenB) }
    @objc func keepBothBThenA(_ sender: Any?) { model.apply(.keepBothBThenA) }
    @objc func editLeft(_ sender: Any?) { model.beginEditingSelected(side: .left) }
    @objc func editRight(_ sender: Any?) { model.beginEditingSelected(side: .right) }
    @objc func editSelectedFromKeyboard(_ sender: Any?) { model.editSelectedDifferenceFromKeyboard() }
    @objc func editWholeFiles(_ sender: Any?) { model.toggleWholeFileEditing() }
    @objc func saveDocument(_ sender: Any?) { model.save(in: window) }

    /// ⌘V where no text field has the keyboard (the owner's 1.13.0 request): on the start screen
    /// a text goes on the empty side, or on the side under the pointer (A when the pointer is
    /// outside the window); files copied in the Finder load as when they are dropped.
    @objc func paste(_ sender: Any?) { model.paste(from: .general, origin: .generic, in: window) }

    /// ⇧⌘S and the toolbar button: a comparison that came from a .difform updates it (Bivio-21),
    /// and so does one from a .dre while it has no notes, which a .dre can't keep (Dre-01); any
    /// other asks how and where to save it.
    @objc func saveComparison(_ sender: Any?) {
        guard let window, window.attachedSheet == nil else { return }
        if model.package != nil || (model.savedReference != nil && model.notes.isEmpty) {
            do { try model.updateSavedComparison() } catch { NSAlert(error: error).beginSheetModal(for: window) }
            return
        }
        saveComparisonAs(sender)
    }

    /// ⌥⇧⌘S, in the File menu only: always asks how and where to save, first with the sheet that
    /// explains the two ways (references .dre or a package .difform), then with the save panel.
    @objc func saveComparisonAs(_ sender: Any?) {
        guard let window, window.attachedSheet == nil else { return }
        SaveChoice.present(on: window) { [weak self] asPackage in self?.saveComparison(asPackage: asPackage) }
    }

    /// The save panel, then the file; `done` says whether it was written.
    private func saveComparison(asPackage: Bool, done: @escaping (Bool) -> Void = { _ in }) {
        guard let window else { done(false); return }
        let panel = NSSavePanel()
        panel.nameFieldStringValue = model.title.replacingOccurrences(of: " | ", with: " - ")
        panel.message = asPackage
            ? L("Save a package with a copy of both files and a history of every change.")
            : L("Save references to the two files.")
        panel.allowedContentTypes = [.init(filenameExtension: asPackage ? PackageComparison.fileExtension : ReferenceComparison.fileExtension)!]
        panel.beginSheetModal(for: window) { [weak self] response in
            guard response == .OK, let url = panel.url, let self else { done(false); return }
            do {
                try self.model.saveComparison(to: url, asPackage: asPackage)
                done(true)
            } catch {
                NSAlert(error: error).beginSheetModal(for: window)
                done(false)
            }
        }
    }

    /// ⌘E in a package's window: copies its two files to a folder of the person's choice.
    @objc func exportPackage(_ sender: Any?) {
        guard let window, model.package != nil else { NSSound.beep(); return }
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.prompt = L("Export")
        panel.message = L("Choose where to copy the two files of this comparison.")
        panel.beginSheetModal(for: window) { [weak self] response in
            guard response == .OK, let folder = panel.url, let self else { return }
            do { _ = try self.model.exportPackage(to: folder) }
            catch { NSAlert(error: error).beginSheetModal(for: window) }
        }
    }
    @objc func saveLeft(_ sender: Any?) { model.save(in: window, only: .left) }
    @objc func saveRight(_ sender: Any?) { model.save(in: window, only: .right) }
    @objc func revertDocumentToSaved(_ sender: Any?) { model.revert() }

    @objc func jumpToLine(_ sender: Any?) {
        guard let window, model.textComparison != nil else { NSSound.beep(); return }
        let alert = NSAlert()
        alert.messageText = L("Go to line")
        alert.informativeText = L("Type a line number of A, or B followed by a number for side B (e.g. B42).")
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 220, height: 24))
        field.placeholderString = "42"
        alert.accessoryView = field
        alert.addButton(withTitle: L("Go"))
        alert.addButton(withTitle: L("Cancel"))
        alert.window.initialFirstResponder = field
        alert.beginSheetModal(for: window) { [weak self] response in
            guard response == .alertFirstButtonReturn else { return }
            var text = field.stringValue.trimmingCharacters(in: .whitespaces).uppercased()
            var right = false
            if text.hasPrefix("B") { right = true; text.removeFirst() } else if text.hasPrefix("A") { text.removeFirst() }
            if let n = Int(text.trimmingCharacters(in: .whitespaces)), n > 0 { self?.model.goToLine(n, rightSide: right) }
        }
    }

    /// The swap button works only once both sides are loaded.
    func validateToolbarItem(_ item: NSToolbarItem) -> Bool {
        if item.action == #selector(swapSides(_:)) { return model.left != nil && model.right != nil }
        if item.action == #selector(saveComparison(_:)) { return canSaveComparison }
        return true
    }

    /// Two files on disk, and not the sample files (the owner's 1.10.0 notes, A).
    private var canSaveComparison: Bool {
        model.left?.url != nil && model.right?.url != nil && !(model.left?.isDirectory ?? false) && !model.holdsSamples
    }

    /// The event under way is an arrow with ⌘ and without ⌃: in a text it moves the caret.
    private static var movesCaret: Bool {
        guard let event = NSApp.currentEvent, event.type == .keyDown, (123...126).contains(event.keyCode) else { return false }
        return event.modifierFlags.contains(.command) && !event.modifierFlags.contains(.control)
    }

    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        switch menuItem.action {
        case #selector(nextChange(_:)), #selector(previousChange(_:)):
            return model.textComparison != nil && !(model.fullDraft != nil && Self.movesCaret)
        case #selector(jumpToLine(_:)), #selector(showFind(_:)), #selector(findNextMatch(_:)), #selector(findPreviousMatch(_:)):
            return model.textComparison != nil
        // The notes are on the comparison: free editing doesn't show them.
        case #selector(nextNote(_:)), #selector(previousNote(_:)):
            return model.textComparison != nil && !model.notes.isEmpty && model.fullDraft == nil
        case #selector(addNote(_:)), #selector(addNoteLeft(_:)):
            return model.fullDraft == nil
        case #selector(swapSides(_:)):
            return model.left != nil && model.right != nil
        // In free editing they copy the difference under the caret, while ⌘← and ⌘→ move the caret.
        case #selector(copyToLeft(_:)) where model.fullDraft != nil, #selector(copyToRight(_:)) where model.fullDraft != nil:
            return model.fullCurrent != nil && !Self.movesCaret
        // While a block is being edited, these keys belong to the editor (⌘← moves the caret).
        case #selector(copyToLeft(_:)), #selector(copyToRight(_:)), #selector(keepBothAThenB(_:)),
             #selector(keepBothBThenA(_:)), #selector(editLeft(_:)), #selector(editRight(_:)):
            return model.fullDraft == nil && model.textComparison != nil && model.currentChange != nil && model.editing == nil && model.editingUnlocked
        case #selector(toggleEditingLock(_:)):
            menuItem.title = LF("Change mode (now: %@)", model.editMode.title)
            return model.textComparison != nil
        // While a block editor is open, ⌘↩ belongs to it (it applies the block).
        // Neither while the agent chat's field has the keyboard (the owner's 1.7.0 screen test).
        case #selector(editWholeFiles(_:)):
            return model.textComparison != nil && model.editing == nil && !model.chatTyping
        case #selector(editSelectedFromKeyboard(_:)):
            // Not while a note is written: its keys are the note's (the owner's 1.6.2 round).
            return (model.textComparison?.changeCount ?? 0) > 0 && model.editing == nil && model.fullDraft == nil && !model.writingNote && !model.chatTyping
        case #selector(saveComparison(_:)), #selector(saveComparisonAs(_:)):
            return canSaveComparison
        case #selector(exportPackage(_:)):
            return model.package != nil
        case #selector(saveLeft(_:)):
            return model.pending(.left) && model.editing == nil
        case #selector(saveRight(_:)):
            return model.pending(.right) && model.editing == nil
        // Save answers even with nothing to write, and a package saves its notes too; on the
        // sample files only when the other side is a file of the person's with edits.
        case #selector(saveDocument(_:)):
            return model.textComparison != nil && model.editing == nil && (!model.holdsSamples || model.hasPendingEdits)
        case #selector(revertDocumentToSaved(_:)):
            return (model.isDirty || model.typed(.left) || model.typed(.right)) && model.editing == nil
        case #selector(paste(_:)):
            return model.canPaste(from: .general)
        default:
            return true
        }
    }
}

/// The window toolbar: saving, editing mode and view mode. The minimap's place is a setting
/// only, in Settings (the owner's 1.7.0 screen test).
@MainActor
final class ToolbarDelegate: NSObject, NSToolbarDelegate {
    weak var controller: ComparisonWindowController?
    init(controller: ComparisonWindowController) { self.controller = controller }

    static let modeID = NSToolbarItem.Identifier("viewMode")
    static let swapID = NSToolbarItem.Identifier("swap")
    static let lockID = NSToolbarItem.Identifier("lock")
    /// Export, shown only for a comparison opened from a .difform package.
    static let exportID = NSToolbarItem.Identifier("export")
    /// The mark that an agent works out of sight, shown only then, before the save button.
    static let agentID = NSToolbarItem.Identifier("agentAtWork")
    /// Save the comparison, first on the left.
    static let saveID = NSToolbarItem.Identifier("saveComparison")
    static let recentsID = NSToolbarItem.Identifier("recentComparisons")
    /// Fixed gaps, so the spacing is the same every time: wide between the groups of controls,
    /// narrower between the two view controls.

    private weak var lockGroup: NSToolbarItemGroup?
    private weak var modeGroup: NSToolbarItemGroup?
    private var cancellables: Set<AnyCancellable> = []
    private weak var saveItem: NSToolbarItem?

    /// Finds the Save comparison button in the toolbar and tells the model where it is, so the
    /// first note's explanation goes under it (Bivio-19).
    func locateSave() {
        guard let window = controller?.window, let frame = window.contentView?.superview else { return }
        func find(_ view: NSView) -> NSView? {
            if let control = view as? NSControl, control.action == #selector(ComparisonWindowController.saveComparison(_:)) { return control }
            for sub in view.subviews { if let found = find(sub) { return found } }
            return nil
        }
        guard let button = find(frame), let content = window.contentView else { return }
        let rect = button.convert(button.bounds, to: content)
        if controller?.model.saveButtonMidX != rect.midX { controller?.model.saveButtonMidX = rect.midX }
    }

    /// The Save comparison button, ringed in the accent while the first note's explanation is on
    /// screen (Bivio-05): that is where the notes are kept. The ring is drawn into the button's own
    /// image, so the toolbar centres it on the button like any icon.
    func highlightSave(_ on: Bool) {
        if on { DispatchQueue.main.async { [weak self] in self?.locateSave() } }
        let symbol = NSImage(systemSymbolName: "square.and.arrow.down", accessibilityDescription: L("Save comparison"))
        guard on, let glyph = symbol?.withSymbolConfiguration(.init(pointSize: 15, weight: .regular)
            .applying(.init(paletteColors: [Theme.nsAccentText]))) else {
            saveItem?.image = symbol
            return
        }
        let side: CGFloat = 34
        let ringed = NSImage(size: NSSize(width: side, height: side), flipped: false) { rect in
            let ring = NSBezierPath(ovalIn: rect.insetBy(dx: 1, dy: 1))
            Theme.nsAccentSoft.setFill(); ring.fill()
            Theme.nsAccent.setStroke(); ring.lineWidth = 2; ring.stroke()
            let size = glyph.size
            glyph.draw(in: NSRect(x: (rect.width - size.width) / 2, y: (rect.height - size.height) / 2,
                                  width: size.width, height: size.height))
            return true
        }
        ringed.accessibilityDescription = L("Save comparison")
        saveItem?.image = ringed
    }

    /// The editing control (Lucchetto-01, the owner's 1.6.2 round, I): the lock, closed while
    /// read-only and open, and lit, while lines are edited semi-manually; and free editing, lit
    /// while it is on.
    func refreshLock() {
        guard let group = lockGroup, let model = controller?.model else { return }
        let open = model.editMode == .limited
        let lock = open ? EditMode.limited : .locked
        // The button is named after the mode it turns on, closed or open.
        if group.subitems.count == 2 {
            group.subitems[0].image = NSImage(systemSymbolName: lock.symbol, accessibilityDescription: EditMode.limited.title)
            group.subitems[0].toolTip = EditMode.limited.title
            group.subitems[0].label = EditMode.limited.title
        }
        group.setSelected(open, at: 0)
        group.setSelected(model.editMode == .free, at: 1)
        group.isEnabled = model.textComparison != nil
        refreshExport()
    }

    /// Adds the Export button (and the same gap the other groups have) to a package's window, and
    /// takes it away from any other.
    private func refreshExport() {
        guard let toolbar = controller?.window?.toolbar, let model = controller?.model else { return }
        let shown = toolbar.items.contains { $0.itemIdentifier == Self.exportID }
        let wanted = model.package != nil
        // Inserted just before the editing modes, once the toolbar has its items (an index past
        // the end raises an exception, which stopped every later task of the app).
        if wanted && !shown, let lock = toolbar.items.firstIndex(where: { $0.itemIdentifier == Self.lockID }) {
            toolbar.insertItem(withItemIdentifier: Self.exportID, at: lock)
            for i in 1...3 { toolbar.insertItem(withItemIdentifier: .space, at: lock + i) }
        } else if !wanted && shown, let i = toolbar.items.firstIndex(where: { $0.itemIdentifier == Self.exportID }) {
            for _ in 0..<4 where i < toolbar.items.count { toolbar.removeItem(at: i) }
        }
    }

    @objc func exportChosen(_ sender: Any?) { controller?.exportPackage(sender) }

    /// The segment clicked is the one whose lit state no longer matches the mode: the lock opens
    /// or closes, free editing starts or ends (back to read-only).
    @objc func editModeChosen(_ sender: NSToolbarItemGroup) {
        guard let model = controller?.model else { return }
        if sender.isSelected(at: 1) != (model.editMode == .free) {
            model.setEditMode(model.editMode == .free ? .locked : .free)
        } else if sender.isSelected(at: 0) != (model.editMode == .limited) {
            model.setEditMode(model.editMode == .limited ? .locked : .limited)
        }
        refreshLock()
    }

    @objc func viewModeChosen(_ sender: NSToolbarItemGroup) {
        Prefs.shared.viewMode = sender.selectedIndex == 1 ? .unified : .blocks
    }

    /// Each item sits in its own glass capsule; three standard spaces between groups give the
    /// same gap (about 23 pt) everywhere.
    /// Swapping A and B is in the path bar, so the toolbar doesn't repeat it.
    func toolbarDefaultItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        [.flexibleSpace, Self.agentID, Self.recentsID, .space, .space, .space,
         Self.saveID, .space, .space, .space, Self.lockID, .space, .space, .space, Self.modeID]
    }

    func toolbarAllowedItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        [.flexibleSpace, .space, Self.agentID, Self.recentsID, Self.saveID, Self.lockID, Self.swapID, Self.modeID, Self.exportID]
    }

    /// A native group of toggle buttons: macOS draws its hover outline and selection itself.
    private func group(_ id: NSToolbarItem.Identifier, symbols: [String], titles: [String], action: Selector,
                       selection: NSToolbarItemGroup.SelectionMode = .selectOne) -> NSToolbarItemGroup {
        let images = symbols.enumerated().map { NSImage(systemSymbolName: $0.element, accessibilityDescription: titles[$0.offset])! }
        let group = NSToolbarItemGroup(itemIdentifier: id, images: images, selectionMode: selection, labels: titles, target: self, action: action)
        group.controlRepresentation = .expanded
        for (i, item) in group.subitems.enumerated() { item.toolTip = titles[i] }
        return group
    }

    func toolbar(_ toolbar: NSToolbar, itemForItemIdentifier id: NSToolbarItem.Identifier, willBeInsertedIntoToolbar flag: Bool) -> NSToolbarItem? {
        switch id {
        case Self.agentID:
            // The mark that an agent works out of sight (Avviso-03): shown only then, and a click
            // brings its comparisons forward, as the menu bar icon does.
            let item = NSToolbarItem(itemIdentifier: id)
            item.label = L("Agent")
            item.toolTip = L("An agent is using Difform out of sight")
            item.image = NSImage(systemSymbolName: AgentPresence.symbol, accessibilityDescription: L("An agent is using Difform out of sight"))
            item.target = AgentPresence.shared
            item.action = #selector(AgentPresence.showAll(_:))
            // Only in the person's windows: the agent's own, off the screen, have no mark.
            let id = controller?.model.id
            AgentPresence.shared.$mode.combineLatest(AgentPresence.shared.$hiddenIDs).sink { [weak item] mode, hidden in
                item?.isHidden = !mode.showsIndicator || hidden.contains(id ?? "")
            }.store(in: &cancellables)
            return item
        case Self.modeID:
            let g = group(id, symbols: ["rectangle.split.2x1", "list.bullet.rectangle"],
                          titles: [CommandID.sideBySide.tooltip, CommandID.unified.tooltip], action: #selector(viewModeChosen(_:)))
            g.label = L("View")
            modeGroup = g
            Prefs.shared.$viewMode.sink { [weak g] mode in g?.selectedIndex = mode == .unified ? 1 : 0 }.store(in: &cancellables)
            return g
        case Self.exportID:
            // A button with its own view: a titled toolbar item made the bar taller.
            let item = NSToolbarItem(itemIdentifier: id)
            item.label = L("Export")
            let button = NSButton(title: L("Export"), image: NSImage(systemSymbolName: "square.and.arrow.up", accessibilityDescription: nil)!,
                                  target: self, action: #selector(exportChosen(_:)))
            button.imagePosition = .imageLeading
            button.bezelStyle = .toolbar
            button.toolTip = CommandID.exportPackage.tooltip
            item.view = button
            return item
        case Self.lockID:
            let g = group(id, symbols: [EditMode.locked.symbol, EditMode.free.symbol], titles: [EditMode.limited.title, EditMode.free.title],
                          action: #selector(editModeChosen(_:)), selection: .selectAny)
            g.label = L("Editing")
            lockGroup = g
            refreshLock()
            return g
        case Self.recentsID:
            let item = NSToolbarItem(itemIdentifier: id)
            item.label = L("Recents")
            item.toolTip = L("Recent comparisons")
            item.image = NSImage(systemSymbolName: "clock.arrow.circlepath", accessibilityDescription: L("Recents"))
            item.target = controller
            item.action = #selector(ComparisonWindowController.showRecents(_:))
            return item
        case Self.saveID:
            let item = NSToolbarItem(itemIdentifier: id)
            saveItem = item
            item.label = L("Save comparison")
            item.toolTip = CommandID.saveComparison.tooltip
            item.action = #selector(ComparisonWindowController.saveComparison(_:))
            highlightSave(NotesIntro.shared.visible)
            return item
        case Self.swapID:
            let item = NSToolbarItem(itemIdentifier: id)
            item.label = L("Swap A and B")
            item.toolTip = CommandID.swapSides.tooltip
            item.image = NSImage(systemSymbolName: "arrow.left.arrow.right", accessibilityDescription: L("Swap A and B"))
            item.action = #selector(ComparisonWindowController.swapSides(_:))
            item.isBordered = true
            return item
        default:
            return nil
        }
    }
}
