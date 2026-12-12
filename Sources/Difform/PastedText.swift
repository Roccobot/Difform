import AppKit
import DifformCore
import SwiftUI
import UniformTypeIdentifiers

/// The paste symbol: `document.on.clipboard`, the native glyph of Paste, or its older name where
/// the system lacks it.
enum PasteSymbol {
    static let name: String = NSImage(systemSymbolName: "document.on.clipboard", accessibilityDescription: nil) != nil
        ? "document.on.clipboard" : "doc.on.clipboard"
}

/// The backups of the pasted texts (`PastedTexts`): made at each paste, kept up to date by the
/// comparisons that use them, moved to the Trash when they are no longer needed, and offered in
/// File › Recoverable pasted texts when a crash left some behind.
@MainActor
final class PastedStore: NSObject, NSMenuDelegate {
    static let shared = PastedStore()

    var folder: URL { AgentAPI.supportDirectory.appendingPathComponent(PastedTexts.folderName, isDirectory: true) }
    var fallbackFolder: URL { AgentAPI.supportDirectory.appendingPathComponent(PastedTexts.fallbackFolderName, isDirectory: true) }

    /// The backups an open comparison uses, by path: never offered as recoverable.
    private var live: Set<String> = []
    /// The last text written to each backup, so an unchanged text isn't written again.
    private var written: [String: Int] = [:]
    /// Backups already moved away: a late write (a draft ending as its window closes) must never
    /// bring one back.
    private var retired: Set<String> = []
    private var sweepTimer: Timer?

    /// A new backup for a text pasted on one side. The path is returned even when the text
    /// couldn't be written: the text stays in memory, and the next change tries again.
    func create(_ text: String, left: Bool) -> URL {
        let url = PastedTexts.newBackupURL(in: folder, left: left)
        live.insert(url.path)
        retired.remove(url.path)
        update(url, text: text)
        return url
    }

    func update(_ url: URL, text: String) {
        let hash = text.hashValue
        guard !retired.contains(url.path), written[url.path] != hash else { return }
        do {
            try PastedTexts.write(text, to: url)
            written[url.path] = hash
        } catch {
            NSLog("Difform: the backup %@ couldn't be written: %@", url.path, error.localizedDescription)
        }
    }

    /// A backup that is no longer needed goes to the Trash; when the Trash can't take it (or, in
    /// the App Store edition, would take it only inside the app's container), to the fallback
    /// folder, emptied after `PastedTexts.retentionDays`.
    func discard(_ url: URL) {
        live.remove(url.path)
        written[url.path] = nil
        retired.insert(url.path)
        Self.moveAway(url, fallback: fallbackFolder)
    }

    nonisolated static func moveAway(_ url: URL, fallback: URL) {
        let fm = FileManager.default
        guard fm.fileExists(atPath: url.path) else { return }
        var trashed: NSURL?
        if (try? fm.trashItem(at: url, resultingItemURL: &trashed)) != nil {
            // A sandboxed app's Trash may be a folder of its own container, which the person never
            // sees: there the file goes to the fallback folder instead, which is cleaned up.
            guard let path = (trashed as URL?)?.path, path.contains("/Library/Containers/") else { return }
            moveToFallback(URL(fileURLWithPath: path), fallback: fallback)
            return
        }
        moveToFallback(url, fallback: fallback)
    }

    nonisolated private static func moveToFallback(_ url: URL, fallback: URL) {
        let fm = FileManager.default
        try? fm.createDirectory(at: fallback, withIntermediateDirectories: true)
        let target = fallback.appendingPathComponent(url.lastPathComponent)
        try? fm.removeItem(at: target)
        if (try? fm.moveItem(at: url, to: target)) != nil {
            // The retention counts from the day it got there.
            try? fm.setAttributes([.modificationDate: Date()], ofItemAtPath: target.path)
        } else {
            try? fm.removeItem(at: url)
        }
    }

    // MARK: Files left behind

    var orphans: [URL] { PastedTexts.orphans(in: folder, inUse: live) }

    /// At launch and twice a day: backups left behind for longer than the retention go to the
    /// Trash, and the fallback folder loses what is older than that.
    func sweep() {
        for url in PastedTexts.expired(orphans) { discard(url) }
        for url in PastedTexts.expired(PastedTexts.contents(of: fallbackFolder)) { try? FileManager.default.removeItem(at: url) }
        if sweepTimer == nil {
            sweepTimer = Timer.scheduledTimer(withTimeInterval: 12 * 3600, repeats: true) { _ in
                MainActor.assumeIsolated { PastedStore.shared.sweep() }
            }
        }
    }

    /// File › Recoverable pasted texts, shown only while some are there.
    static let menuTag = 7_310
    func menuNeedsUpdate(_ menu: NSMenu) {
        guard let item = menu.item(withTag: Self.menuTag) else { return }
        let count = orphans.count
        item.isHidden = count == 0
        item.title = count > 1 ? LF("Recoverable pasted texts (%d)", count) : L("Recoverable pasted texts")
    }

    @objc func showOrphans(_ sender: Any?) {
        let urls = orphans
        guard !urls.isEmpty else { return }
        NSWorkspace.shared.activateFileViewerSelecting(urls)
    }

    @objc func trashOrphans(_ sender: Any?) {
        let urls = orphans
        guard !urls.isEmpty else { return }
        for url in urls { discard(url) }
        ToastCenter.shared.show(urls.count == 1 ? L("1 pasted text moved to the Trash") : LF("%d pasted texts moved to the Trash", urls.count), symbol: "trash")
    }
}

// MARK: - Pasting in a comparison

extension Source {
    /// The backup of a pasted text.
    var pastedBackup: URL? { if case .pasted(_, let backup) = self { return backup } else { return nil } }
    var isPasted: Bool { pastedBackup != nil }
}

/// A side replaced with a paste or a click on ×, which the toast's Undo (or ⌘Z) puts back for
/// five seconds.
struct PendingReplacement {
    let id = UUID()
    let side: Side
    let previous: Source?
    let token = NSObject()
}

extension ComparisonModel {
    enum PasteOrigin: Equatable {
        /// ⌘V with no field chosen: the side follows the owner's rules (PastedTexts.target).
        case generic
        case agent
        /// The Paste button, the paste field or a text dropped on a side: always that side.
        case side(Side)
    }

    func isPasted(_ side: Side) -> Bool { (side == .left ? left : right)?.isPasted ?? false }
    var holdsPasted: Bool { isPasted(.left) || isPasted(.right) }

    /// The start screen: a side still empty, nothing loading.
    var isStartScreen: Bool { (left == nil || right == nil) && !isLoading }

    /// ⌘V answers on the start screen (a text, or files copied in the Finder), and in a
    /// comparison only for two files copied in the Finder, which open in a comparison of their own.
    func canPaste(from pasteboard: NSPasteboard) -> Bool {
        if isStartScreen { return true }
        return Self.fileURLs(in: pasteboard).count >= 2
    }

    static func fileURLs(in pasteboard: NSPasteboard) -> [URL] {
        (pasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL]) ?? []
    }

    /// ⌘V, the Paste button or the paste field: files copied in the Finder load as when they are
    /// dropped, a text goes on its side.
    func paste(from pasteboard: NSPasteboard, origin: PasteOrigin, in window: NSWindow?) {
        let urls = Self.fileURLs(in: pasteboard)
        if !urls.isEmpty {
            pasteFiles(urls, origin: origin, in: window)
            return
        }
        pasteText(pasteboard.string(forType: .string), origin: origin)
    }

    /// Files from the clipboard: two (or more, as Settings says) open a comparison, here when the
    /// window is empty and in a new window or tab otherwise; one goes on its side.
    private func pasteFiles(_ dropped: [URL], origin: PasteOrigin, in window: NSWindow?) {
        let saved = dropped.filter(AppController.isSavedComparison)
        if !saved.isEmpty { AppController.shared.openSaved(saved, droppedOn: self) }
        let ok = SupportedFiles.filter(dropped.filter { !saved.contains($0) })
        guard !ok.isEmpty else { return }
        if ok.count >= 2 {
            let (a, b) = Prefs.shared.abAssignment.arrange(ok[0], ok[1])
            if left == nil && right == nil {
                setSides(left: .file(a), right: .file(b))
            } else {
                let host = Prefs.shared.preferTabs ? window : nil
                let c = AppController.shared.openComparison(left: .file(a), right: .file(b), tabbedWith: host)
                if host == nil { c.window?.makeKeyAndOrderFront(nil) }
            }
            return
        }
        guard isStartScreen, let side = side(for: origin) else { return }
        place(.file(ok[0]), on: side, undoable: true)
    }

    /// A text from the clipboard or dropped from another app.
    func pasteText(_ text: String?, origin: PasteOrigin) {
        guard isStartScreen else { return }
        guard let text = PastedTexts.usableText(text) else {
            ToastCenter.shared.show(L("The clipboard has no text"), symbol: PasteSymbol.name)
            return
        }
        guard let side = side(for: origin) else { return }
        let other = side == .left ? right : left
        if other?.isDirectory == true {
            ToastCenter.shared.show(L("A text can only be compared with a text file"), symbol: "exclamationmark.triangle")
            return
        }
        let backup = PastedStore.shared.create(text, left: side == .left)
        ownedBackups.insert(backup)
        place(.pasted(text, backup: backup), on: side, undoable: true)
    }

    private func side(for origin: PasteOrigin) -> Side? {
        switch origin {
        case .side(let s): return s
        case .generic, .agent:
            let hovered = origin == .generic ? hoveredSide?.pasteSlot : nil
            let selected = origin == .generic ? selectedPasteSide?.pasteSlot : nil
            switch PastedTexts.target(leftFilled: left != nil, rightFilled: right != nil, hovered: hovered, selected: selected) {
            case .left: return .left
            case .right: return .right
            case nil: return nil
            }
        }
    }

    /// × on a side of the start screen: empties it, with Undo.
    func clearSide(_ side: Side) {
        place(nil, on: side, undoable: true)
    }

    /// Puts a source on a side. A side that had something gets it back with the toast's Undo or
    /// ⌘Z for five seconds; then what it had is let go (a pasted text's backup goes to the Trash).
    func place(_ source: Source?, on side: Side, undoable: Bool) {
        let previous = side == .left ? left : right
        // The comparison opens: an Undo still offered on the start screen ends here, so it never
        // changes a comparison already being edited.
        if source != nil, previous == nil, (side == .left ? right : left) != nil, let pending = pendingReplacement {
            finishReplacement(pending.id)
        }
        if undoable, previous != nil {
            if let pending = pendingReplacement { finishReplacement(pending.id) }
            let replacement = PendingReplacement(side: side, previous: previous)
            pendingReplacement = replacement
            if let held = previous?.pastedBackup { heldBackups.insert(held) }
            let id = replacement.id
            undoManager?.registerUndo(withTarget: replacement.token) { [weak self] _ in
                MainActor.assumeIsolated { self?.undoReplacement(id, fromUndoManager: true) }
            }
            undoManager?.setActionName(source == nil ? L("Clear") : L("Replace"))
            let letter = side == .left ? "A" : "B"
            ToastCenter.shared.show(source == nil ? LF("%@ cleared", letter) : LF("The content of %@ was replaced", letter),
                                    symbol: source == nil ? "xmark" : "arrow.2.squarepath", seconds: 5, actionTitle: L("Undo"),
                                    action: { [weak self] in self?.undoReplacement(id, fromUndoManager: false) },
                                    onEnd: { [weak self] in self?.finishReplacement(id) })
        }
        if side == .left { setSides(left: source, right: right) } else { setSides(left: left, right: source) }
    }

    /// Undo on the toast, or ⌘Z: the side gets back what it had.
    func undoReplacement(_ id: UUID, fromUndoManager: Bool) {
        guard let pending = pendingReplacement, pending.id == id else { return }
        pendingReplacement = nil
        if !fromUndoManager { undoManager?.removeAllActions(withTarget: pending.token) }
        if let held = pending.previous?.pastedBackup { heldBackups.remove(held) }
        if pending.side == .left { setSides(left: pending.previous, right: right) } else { setSides(left: left, right: pending.previous) }
        ToastCenter.shared.show(L("Undone"), symbol: "arrow.uturn.backward")
    }

    /// The five seconds are over: what the side had is let go.
    func finishReplacement(_ id: UUID) {
        guard let pending = pendingReplacement, pending.id == id else { return }
        pendingReplacement = nil
        undoManager?.removeAllActions(withTarget: pending.token)
        if let held = pending.previous?.pastedBackup { heldBackups.remove(held) }
        releaseUnusedBackups()
    }

    /// Backups no side shows any more (and no Undo can bring back) go to the Trash.
    func releaseUnusedBackups() {
        let shown = Set([left?.pastedBackup, right?.pastedBackup].compactMap { $0 })
        for url in ownedBackups where !shown.contains(url) && !heldBackups.contains(url) {
            ownedBackups.remove(url)
            PastedStore.shared.discard(url)
        }
    }

    /// The comparison closes: every backup it still has goes to the Trash (its texts were saved,
    /// or the person chose not to save them).
    func discardAllBackups() {
        if let pending = pendingReplacement {
            pendingReplacement = nil
            undoManager?.removeAllActions(withTarget: pending.token)
        }
        heldBackups.removeAll()
        for url in ownedBackups { PastedStore.shared.discard(url) }
        ownedBackups.removeAll()
    }

    /// Writes each pasted side's text as it is now (in free editing, as typed) to its backup.
    func writeBackups() {
        for side in [Side.left, .right] {
            guard let source = side == .left ? left : right, case .pasted(let original, let backup) = source else { continue }
            let text: String
            if let draft = fullDraft {
                text = side == .left ? draft.left : draft.right
            } else if let t = textComparison {
                text = (side == .left ? t.left : t.right).text
            } else {
                text = original
            }
            PastedStore.shared.update(backup, text: text)
        }
    }

    /// While free editing is typed in, the backups follow about a second after the last key.
    func scheduleBackups() {
        guard holdsPasted else { return }
        backupTask?.cancel()
        backupTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled else { return }
            self?.writeBackups()
        }
    }
}

// MARK: - Views of the start screen

/// The Paste button of a side: a squircle in the color of the A and B badges, with the paste
/// glyph in negative (the owner's choice).
struct PasteSideButton: View {
    let side: Side
    var size: CGFloat = 30
    let action: () -> Void
    @State private var hovering = false
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Button(action: action) {
            ZStack {
                Supercircle().fill(Theme.sideBadge(side))
                Supercircle().fill(Color.black.opacity(hovering ? (colorScheme == .light ? 0.12 : 0) : 0))
                Supercircle().fill(Color.white.opacity(hovering && colorScheme == .dark ? 0.12 : 0))
                Image(systemName: PasteSymbol.name)
                    .font(.system(size: size / 2, weight: .semibold))
                    .foregroundStyle(colorScheme == .light ? Theme.surface : Theme.background)
            }
            .frame(width: size, height: size)
            .contentShape(Supercircle())
        }
        .buttonStyle(.plain)
        .onHover { h in withAnimation(.easeOut(duration: 0.12)) { hovering = h } }
        .tip(L("Paste the text (⌘V)"))
        .accessibilityLabel(L("Paste the text"))
    }
}

/// The paste field of a side: it only shows that a text can be pasted there. It takes the
/// keyboard when clicked, answers Paste (⌘V or its menu) and nothing else, and never shows the
/// text: the text goes on the side at once.
struct PasteTargetField: View {
    let onPaste: () -> Void
    let onSelect: () -> Void
    var width: CGFloat = 200
    @State private var focused = false

    var body: some View {
        ZStack(alignment: .leading) {
            RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.background)
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(focused ? Theme.startFieldFocus : Theme.divider, lineWidth: focused ? 2 : 1)
            Text(L("Or click here and paste"))
                .font(.system(size: 12))
                .foregroundStyle(Theme.secondaryText)
                .lineLimit(1)
                .padding(.horizontal, 10)
                .allowsHitTesting(false)
            PasteTargetRepresentable(onPaste: onPaste) { engaged in
                focused = engaged
                if engaged { onSelect() }
            }
        }
        .frame(width: width, height: 30)
    }
}

private struct PasteTargetRepresentable: NSViewRepresentable {
    let onPaste: () -> Void
    let onFocus: (Bool) -> Void

    func makeNSView(context: Context) -> PasteTargetView {
        let view = PasteTargetView()
        view.onPaste = onPaste
        view.onFocus = onFocus
        return view
    }

    func updateNSView(_ view: PasteTargetView, context: Context) {
        view.onPaste = onPaste
        view.onFocus = onFocus
    }
}

/// The AppKit side of the paste field: a responder that takes the keyboard on a click, pastes
/// with ⌘V or its menu, and lets typing go by.
final class PasteTargetView: NSView, NSMenuItemValidation {
    var onPaste: () -> Void = {}
    var onFocus: (Bool) -> Void = { _ in }

    /// True once the person chose this field (a click or Tab), as opposed to the keyboard landing
    /// on it by itself when the window opened: only then does ⌘V paste on its side instead of
    /// following the generic rules.
    private(set) var isEngaged = false

    override var acceptsFirstResponder: Bool { true }
    override func becomeFirstResponder() -> Bool {
        if NSApp.currentEvent?.type == .keyDown, NSApp.currentEvent?.keyCode == 48 { isEngaged = true }
        onFocus(isEngaged)
        return true
    }
    override func resignFirstResponder() -> Bool { isEngaged = false; onFocus(false); return true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseDown(with event: NSEvent) { engage() }

    private func engage() {
        isEngaged = true
        onFocus(true)
        window?.makeFirstResponder(self)
    }
    override func resetCursorRects() { addCursorRect(bounds, cursor: .iBeam) }

    override func keyDown(with event: NSEvent) {
        // Tab moves on as in any field; the other keys write nothing.
        if event.keyCode == 48 {
            if event.modifierFlags.contains(.shift) { window?.selectKeyView(preceding: self) } else { window?.selectKeyView(following: self) }
        } else if event.keyCode == 53 {
            window?.makeFirstResponder(nil)
        }
    }

    @objc func paste(_ sender: Any?) {
        if isEngaged { onPaste() } else { (window?.windowController as? ComparisonWindowController)?.paste(sender) }
    }

    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        menuItem.action == #selector(paste(_:)) ? true : false
    }

    override func menu(for event: NSEvent) -> NSMenu? {
        engage()
        let menu = NSMenu()
        let item = NSMenuItem(title: L("Paste"), action: #selector(paste(_:)), keyEquivalent: "v")
        item.target = self
        menu.addItem(item)
        return menu
    }

    override func isAccessibilityElement() -> Bool { true }
    override func accessibilityRole() -> NSAccessibility.Role? { .textField }
    override func accessibilityLabel() -> String? { L("Or click here and paste") }
}

/// What a side of the start screen holds: a small sheet with the start of the text (a pasted text
/// or a text file), or a 48-point icon where the space is short; a folder shows its icon.
struct SidePreview: View {
    let source: Source
    var compact = false
    let clear: () -> Void
    @State private var preview: PastedTexts.Preview?
    @State private var hovering = false

    private var caption: String { source.isPasted ? L("Pasted text") : source.title }
    private var symbol: String { source.isPasted ? PasteSymbol.name : (source.isDirectory ? "folder" : "doc.plaintext") }

    var body: some View {
        VStack(spacing: 8) {
            ZStack(alignment: .topTrailing) {
                if compact || source.isDirectory {
                    Image(systemName: symbol)
                        .font(.system(size: 34, weight: .light))
                        .foregroundStyle(Theme.secondaryText)
                        .frame(width: 48, height: 48)
                } else {
                    sheet
                }
                if hovering {
                    Button(action: clear) {
                        Image(systemName: "xmark")
                            .font(.system(size: 8, weight: .bold))
                            .foregroundStyle(Theme.secondaryText)
                            .frame(width: 18, height: 18)
                            .background(Circle().fill(Theme.surfaceHigh))
                            .overlay(Circle().strokeBorder(Theme.divider, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .offset(x: 7, y: -7)
                    .tip(L("Clear this side"))
                    .accessibilityLabel(L("Clear this side"))
                }
            }
            .onHover { h in withAnimation(.easeOut(duration: 0.12)) { hovering = h } }
            VStack(spacing: 2) {
                HStack(spacing: 5) {
                    Image(systemName: symbol).font(.system(size: 11)).foregroundStyle(Theme.secondaryText)
                    Text(caption).font(.system(size: 12, weight: .medium)).lineLimit(1).truncationMode(.middle)
                }
                if let preview {
                    Text(Self.counts(preview))
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.secondaryText)
                        .monospacedDigit()
                }
            }
        }
        .task(id: source) { preview = await Self.load(source) }
    }

    private var sheet: some View {
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        return VStack(alignment: .leading, spacing: 2) {
            ForEach(Array((preview?.lines ?? []).enumerated()), id: \.offset) { _, line in
                Text(line.isEmpty ? " " : line)
                    .font(.system(size: 8.5, design: .monospaced))
                    .foregroundStyle(Theme.text.opacity(0.75))
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 10)
        .frame(width: 104, height: 128, alignment: .topLeading)
        // The text fades out towards the bottom of the sheet.
        .mask(LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.55), .init(color: .clear, location: 0.95)],
                             startPoint: .top, endPoint: .bottom))
        .background(shape.fill(Theme.surface))
        .overlay(shape.strokeBorder(Theme.divider, lineWidth: 1))
        .clipShape(shape)
        .shadow(color: .black.opacity(0.08), radius: 4, y: 1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(caption)
    }

    /// '42 righe · 1.318 car.' in the interface's language.
    static func counts(_ p: PastedTexts.Preview) -> String {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.locale = Locale(identifier: Localization.code == "it" ? "it_IT" : "en_US")
        let lines = f.string(from: NSNumber(value: p.lineCount)) ?? "\(p.lineCount)"
        let chars = f.string(from: NSNumber(value: p.characterCount)) ?? "\(p.characterCount)"
        return p.lineCount == 1 ? LF("1 line · %@ chars", chars) : LF("%@ lines · %@ chars", lines, chars)
    }

    /// The start of the text, read away from the main thread for a file (at most 20 MB).
    static func load(_ source: Source) async -> PastedTexts.Preview? {
        switch source {
        case .pasted(let text, _), .text(let text, _):
            return await Task.detached(priority: .userInitiated) { PastedTexts.preview(of: text) }.value
        case .file(let url):
            guard !source.isDirectory else { return nil }
            return await Task.detached(priority: .userInitiated) { () -> PastedTexts.Preview? in
                let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
                guard size <= 20_000_000, let doc = try? TextLoader.load(url: url) else { return nil }
                return PastedTexts.preview(of: doc)
            }.value
        }
    }
}

/// Plain text dropped on a side from another app (a selection dragged from a browser or an
/// editor), when the drag brings no file.
@MainActor
func loadDroppedText(_ providers: [NSItemProvider], then: @escaping @MainActor (String) -> Void) -> Bool {
    guard !providers.contains(where: { $0.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) }),
          let provider = providers.first(where: { $0.canLoadObject(ofClass: NSString.self) }) else { return false }
    _ = provider.loadObject(ofClass: NSString.self) { object, _ in
        guard let text = object as? String else { return }
        DispatchQueue.main.async { MainActor.assumeIsolated { then(text) } }
    }
    return true
}
