import AppKit
import Combine
import DifformCore
import SwiftUI

enum Source: Equatable {
    case file(URL)
    case text(String, title: String)
    /// A text pasted on the start screen ('testo al volo', the owner's 1.13.0 request): in memory
    /// like `text`, with a backup on disk until it is saved or let go (PastedStore).
    case pasted(String, backup: URL)

    var title: String {
        switch self {
        case .file(let url): return url.lastPathComponent
        case .text(_, let title): return title
        case .pasted: return L("Pasted text")
        }
    }

    var url: URL? { if case .file(let u) = self { return u } else { return nil } }

    var isDirectory: Bool {
        guard let url else { return false }
        var isDir: ObjCBool = false
        return FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir) && isDir.boolValue
    }
}

struct AgentNote: Identifiable, Equatable {
    let id: String
    var changeIndex: Int?
    var side: String?
    var line: Int?
    var text: String
    var author: String
    var date = Date()
    /// The person's own note (Bivio-05), not an agent's.
    var person = false
    /// The words it is about.
    var marks: [NoteMark] = []

    var saved: SavedNote {
        SavedNote(author: author, person: person, side: side, line: line, change: changeIndex, text: text, marks: marks.map(\.saved))
    }

    init(id: String, changeIndex: Int?, side: String?, line: Int?, text: String, author: String, person: Bool = false, marks: [NoteMark] = []) {
        self.id = id; self.changeIndex = changeIndex; self.side = side; self.line = line
        self.text = text; self.author = author; self.person = person; self.marks = marks
    }

    init(_ saved: SavedNote) {
        self.init(id: String(UUID().uuidString.prefix(8)).lowercased(), changeIndex: saved.change, side: saved.side,
                  line: saved.line, text: saved.text, author: saved.author, person: saved.person, marks: saved.markList)
    }
}

struct AgentActivity: Equatable {
    var author: String
    var message: String
    var date = Date()
}

/// One item in the scrolling list: a diff row, a run of hidden unchanged lines, or an agent note.
struct DisplayItem: Identifiable, Equatable {
    enum Kind: Equatable { case row(Int), collapsed(start: Int, count: Int), note(String) }
    let id: Int
    let kind: Kind
}

enum ComparisonState {
    case empty
    case loading
    case text(TextComparison)
    case folder(FolderComparison)
    /// One side (or both) couldn't be loaded: each half shows its text or why it is missing.
    case partial(left: LoadedSide, right: LoadedSide)
    case failed(String)
}

/// The visible part of the scrolling list, shared with the minimap.
/// The texts of both sides while they are edited whole.
struct FullDraft: Equatable {
    var left: String
    var right: String
    /// Goes up when the texts are replaced as a whole (the sides swapped, the files read again):
    /// the editors then show the new ones as they are, not as an edit ⌘Z would take back.
    var generation = 0

    init(left: String, right: String, generation: Int = 0) {
        self.left = left; self.right = right; self.generation = generation
    }

    init(_ texts: EditedTexts, generation: Int = 0) {
        self.init(left: texts.left.editorText, right: texts.right.editorText, generation: generation)
    }
}

final class ViewportState: ObservableObject {
    @Published var offset: CGFloat = 0
    var width: CGFloat = 800
    @Published var visible: CGFloat = 1
    @Published var content: CGFloat = 1
    /// Whether the text is taller than the view, for the views that need only that (the
    /// minimap, the path bar): observing the whole state rebuilt them at every point scrolled.
    let scrollable = Scrollable()
}

final class Scrollable: ObservableObject {
    @Published private(set) var scrolls = false

    func update(content: CGFloat, visible: CGFloat) {
        let now = content > visible + 1
        set(now)
    }

    func set(_ now: Bool) {
        if now != scrolls { scrolls = now }
    }
}

@MainActor
final class ComparisonModel: ObservableObject, Identifiable {
    let id: String = String(UUID().uuidString.prefix(8)).lowercased()
    @Published var left: Source?
    @Published var right: Source?
    /// Each change of the texts reaches the backups of the pasted ones (an Apply, a merge, a paste).
    @Published private(set) var state: ComparisonState = .empty { didSet { if holdsPasted { writeBackups() } } }
    /// The side under the pointer on the start screen, where a plain ⌘V pastes (nil: outside).
    var hoveredSide: Side?
    @Published var selectedPasteSide: Side?
    /// The backups of the texts pasted in this comparison, still to let go.
    var ownedBackups: Set<URL> = []
    /// Backups an Undo can still bring back, kept until the toast is gone.
    var heldBackups: Set<URL> = []
    /// The side replaced last, while its toast offers Undo.
    var pendingReplacement: PendingReplacement?
    /// The comparison that is loading opens in free editing (a pasted text, as Settings says).
    var openFreeWhenReady = false
    var backupTask: Task<Void, Never>?
    @Published var currentChange: Int?
    @Published var notes: [AgentNote] = []
    /// The reference (.dre) this comparison was opened from or last saved to; a package is known
    /// from its files (`package`). Save comparison updates it (Bivio-21).
    var savedReference: URL?
    /// Where the Save comparison button is, across the window's content from its left edge: the
    /// first note's explanation sits under it (Bivio-19). Nil while it isn't known.
    @Published var saveButtonMidX: CGFloat?
    /// The notes as they are in the saved comparison, to tell whether closing would lose any
    /// (Bivio-20, the owner's choice Avviso-01).
    var savedNotes: [SavedNote] = []
    /// Never on the sample files, whose comparison can't be saved (the owner's 1.10.0 notes, A).
    var notesUnsaved: Bool { !holdsSamples && !SavedNote.same(notes.map(\.saved), savedNotes) }
    func markNotesSaved() { savedNotes = notes.map(\.saved) }
    /// The note right above each row that has one, by row index: the row is drawn inside its frame.
    @Published private(set) var noteAbove: [Int: [AgentNote]] = [:]
    /// Side by side, the note on B sharing a line of cards with the note on A, by their ids.
    private var notePartners: [String: String] = [:]

    /// The note above a row on one side (a note with no side counts as A).
    func note(above row: Int, side: String?) -> AgentNote? {
        let right = side == "right"
        return noteAbove[row]?.first { ($0.side == "right") == right }
    }

    /// The note sharing a line of cards with this one: the note on B of the same row, side by side.
    /// Read from `notes` each time, not kept from the last layout: a copy kept there missed the
    /// text written in the card afterwards, which showed empty and was lost at the next edit (the
    /// owner's 1.11.0 round, B).
    func partner(of note: AgentNote) -> AgentNote? {
        notePartners[note.id].flatMap { id in notes.first { $0.id == id } }
    }
    /// The note whose text is being written (a new one, or one double-clicked).
    @Published var editingNoteID: String?
    /// A note is being written now: its id is set and the note is still there (notes can be
    /// cleared while one is written).
    var writingNote: Bool { editingNoteID.map { id in notes.contains { $0.id == id } } ?? false }
    /// The agent's latest status in the bottom bar. It goes away on its own after a while, and
    /// when the person saves, so an old "save now" never lingers.
    @Published var agentActivity: AgentActivity? {
        didSet {
            guard let shown = agentActivity else { return }
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .seconds(ComparisonModel.activitySeconds))
                if self?.agentActivity == shown { self?.agentActivity = nil }
            }
        }
    }
    static let activitySeconds: Double = 15
    /// An agent asked the person to follow its edits live: the bottom bar says so, and asks not to
    /// edit by hand meanwhile. Ends when the agent says so, or after a few quiet minutes.
    @Published var agentLive = false
    /// The short tour shown at the first launch: the step on screen, or nil.
    @Published var tourStep: Int? { didSet { tourFocus = .next } }
    /// The tour card's button the keyboard is on: Next at every step.
    @Published var tourFocus: TourButton = .next
    /// Next (Done on the last step): the card's button, and Return while the tour is open.
    func advanceTour() {
        guard let step = tourStep else { return }
        tourStep = step + 1 < Tour.steps.count ? step + 1 : nil
    }

    /// The buttons the card shows at this step, in their order: no Close on the last step, no Back
    /// on the first.
    var tourButtons: [TourButton] {
        guard let step = tourStep else { return [] }
        return TourButton.allCases.filter { b in
            switch b {
            case .close: return step + 1 < Tour.steps.count
            case .back: return step > 0
            case .next: return true
            }
        }
    }

    /// Tab (forward) and Shift-Tab (backward) on the card, round the buttons it shows.
    func moveTourFocus(backward: Bool) {
        let buttons = tourButtons
        guard let i = buttons.firstIndex(of: tourFocus), !buttons.isEmpty else { tourFocus = .next; return }
        tourFocus = buttons[(i + (backward ? buttons.count - 1 : 1)) % buttons.count]
    }

    /// Return or Space on the card: the chosen button.
    func pressTourFocus() {
        guard let step = tourStep else { return }
        switch tourFocus {
        case .close: tourStep = nil
        case .back: tourStep = max(0, step - 1)
        case .next: advanceTour()
        }
    }
    /// Agent mode: the chat panel at the side, the same conversation in every window.
    var agentChat: AgentChat { AgentChat.shared }
    /// True while this window's chat field has the keyboard: then ⌘↩ and ⇧⌘↩ don't open the
    /// editors, and ⇧↩ starts a new line (the owner's 1.7.0 screen test).
    var chatTyping = false
    var agentLiveUntil = Date.distantPast
    func keepAgentLive() {
        agentLiveUntil = Date().addingTimeInterval(5 * 60)
        guard !agentLive else { return }
        agentLive = true
        Task { @MainActor [weak self] in
            while let self, self.agentLive {
                try? await Task.sleep(for: .seconds(20))
                if Date() > self.agentLiveUntil { self.agentLive = false }
            }
        }
    }
    @Published var agentFocus: Int?
    @Published var expandedRuns: Set<Int> = []
    @Published private(set) var displayItems: [DisplayItem] = []
    @Published var findText: String = ""
    @Published var replaceText: String = ""
    @Published var findRegex = false
    @Published var findCaseSensitive = false
    @Published var replaceTarget: ReplaceTarget = .both
    @Published var findVisible = false
    /// ⌘F: the search field takes the keyboard, also when the bar is already open or an editor
    /// has it (the owner's 1.9.0 notes, 03).
    let findFocusRequests = PassthroughSubject<Void, Never>()
    /// True while a field of the search bar has the keyboard (KeyRouter: Return and Esc there).
    var findTyping = false
    /// The search closes (Done, or Esc in its fields): the keyboard goes back to the document.
    let documentFocusRequests = PassthroughSubject<Void, Never>()
    @Published var findMatches: [Int] = []      // display item ids
    @Published var findCurrent: Int?
    /// The same rows as findMatches, for the rows that ask while they draw.
    private(set) var findMatchSet: Set<Int> = []
    @Published var label: String?
    /// The two texts as they are now, edits included: every edit, save and swap starts from these,
    /// never from `textComparison`, which for a moment still holds the texts of before. Nil when
    /// the window doesn't compare two texts, and while new files load.
    var texts: EditedTexts? {
        didSet {
            typedInDraft = (nil, nil)
            let l = texts?.leftDirty ?? false, r = texts?.rightDirty ?? false
            if leftDirty != l { leftDirty = l }
            if rightDirty != r { rightDirty = r }
        }
    }
    /// Sides changed in Difform and not saved yet.
    @Published private(set) var leftDirty = false
    @Published private(set) var rightDirty = false
    /// The comparison of `texts` being computed, while the window shows the one before: the
    /// difference to select when it arrives, and whether to scroll to it.
    private var comparing: (change: Int?, scroll: Bool)?
    /// The block being edited by hand, if any.
    @Published var editing: EditTarget? { didSet { if editing != oldValue { typingUndo.removeAllActions() } } }
    /// The steps on the comparison that Undo takes back: merges, blocks edited, a swap.
    let undoManager = UndoManager()
    /// What is typed in an open editor, a block's or the whole files', has steps of its own, which
    /// end with the editor: it goes in the comparison as one step. Mixed with the others, they
    /// would bring back texts the editor no longer shows.
    let typingUndo = UndoManager()
    /// The one ⌘Z acts on now.
    var activeUndo: UndoManager { editing != nil || fullDraft != nil ? typingUndo : undoManager }
    /// Saving writes the files, which the watchers would report as outside changes.
    var ignoreWatchersUntil = Date.distantPast
    var isDirty: Bool { leftDirty || rightDirty }
    /// A side showing one of the sample files. They stay as they ship, so their edits carry no
    /// mark, offer no save and ask nothing on closing (the owner's 1.10.0 notes, A).
    func isSample(_ side: Side) -> Bool {
        SampleFiles.isSample((side == .left ? left : right)?.url, in: AppController.samplesFolder)
    }
    /// Either side shows a sample file: the comparison itself (references, package, notes) is
    /// never saved, and the pair never goes in the recents.
    var holdsSamples: Bool { SampleFiles.involves(left?.url, right?.url, in: AppController.samplesFolder) }
    /// Whether the two texts of free editing differ from `texts`, once found out: the title, the
    /// path bar and the menus all ask at every key.
    private var typedInDraft: (left: Bool?, right: Bool?)
    /// What is typed in an editor still open (free editing, or a block's) and not applied yet.
    func typed(_ side: Side) -> Bool {
        guard let texts else { return false }
        let document = side == .left ? texts.left : texts.right
        if let draft = fullDraft {
            if let known = side == .left ? typedInDraft.left : typedInDraft.right { return known }
            let changed = !document.isShown(by: side == .left ? draft.left : draft.right)
            if side == .left { typedInDraft.left = changed } else { typedInDraft.right = changed }
            return changed
        }
        guard let target = editing, target.side == side, target.range.upperBound <= document.lines.count else { return false }
        return FreeEditing.replacement(of: document.lines[target.range], with: editingText) != nil
    }
    /// A side whose text differs from its file: edits not saved, or typed and not applied yet.
    /// A save would write it, so it is marked (the path bar, after the file's name: the owner's
    /// 1.7.0 screen test) and asked about before the window or the app closes. A pasted text is not
    /// saved until the person saves it; a sample file never is.
    func pending(_ side: Side) -> Bool {
        ((side == .left ? leftDirty : rightDirty) || isPasted(side) || typed(side)) && !isSample(side)
    }
    var hasPendingEdits: Bool { pending(.left) || pending(.right) }
    /// Files open read-only; the lock in the toolbar allows editing them.
    @Published var editMode: EditMode = .locked {
        // Into free editing or out of it, the search moves between the editors and the rows.
        didSet { if editMode != oldValue, findVisible, !findText.isEmpty { findCurrent = nil; updateFind() } }
    }
    /// The mode to go back to after an edit opened from the keyboard.
    var returnMode: EditMode?
    /// Where the whole-file editors put the caret (line of A, line of B).
    var fullCaretLines: (Int, Int) = (0, 0)
    /// The block editor's text as typed, written by Apply in the status bar.
    var editingText = ""
    /// The two whole texts while they are edited in full (the third editing mode).
    @Published var fullDraft: FullDraft? {
        didSet {
            if fullDraft?.left.sameBytes(as: oldValue?.left ?? "") != true { typedInDraft.left = nil }
            if fullDraft?.right.sameBytes(as: oldValue?.right ?? "") != true { typedInDraft.right = nil }
            guard fullDraft != oldValue else { return }
            if fullDraft?.generation != oldValue?.generation { typingUndo.removeAllActions() }
            refreshFullKinds()
            // What is typed reaches the pasted texts' backups about a second after the last key.
            scheduleBackups()
            // The search follows the typing in free editing, and goes back to the rows after it.
            if findVisible && !findText.isEmpty {
                if (fullDraft == nil) != (oldValue == nil) { findCurrent = nil }
                updateFind()
            }
        }
    }
    /// The texts the whole-file editors opened on, and the difference selected then: once they
    /// close, Undo goes back to these in one step.
    var fullBase: (left: TextDocument, right: TextDocument, change: Int?)?
    /// The comparison of the whole-file editors, a moment after the typing stops: each line's
    /// kind (G), the differences, the counts and the scale the two editors share.
    @Published var fullSnapshot = FreeEditing.Snapshot() { didSet { freeScroll.snapshot = fullSnapshot; updateFullCurrent() } }
    /// The side and line (0-based) of the caret in the whole-file editors, for ⌃⌘← and ⌃⌘→.
    var fullCaret: (side: Side, line: Int)? { didSet { updateFullCurrent() } }
    /// The difference under that caret, for the bottom bar.
    @Published var fullCurrent: Int?
    /// The difference the bottom bar's arrows went to last, and where they left the caret.
    var fullLanded: (index: Int, side: Side, line: Int)?
    /// The two editors scrolling together, and the minimap's place.
    let freeScroll = FreeScrollSync()
    /// Whether the text scrolls, in the comparison or in free editing, for the views that make
    /// room for the minimap.
    var activeScrollable: Scrollable { fullDraft != nil ? freeScroll.viewport.scrollable : viewport.scrollable }
    var fullKindsTask: Task<Void, Never>?
    var editingUnlocked: Bool { editMode != .locked }
    /// Width of the scrolling list; changes only on resize, so the minimap can depend on it.
    @Published var listWidth: CGFloat = 800
    private var minimapCache: (key: String, layout: MinimapLayout)?

    /// Display item id to scroll to; the view performs it.
    let scrollRequests = PassthroughSubject<(Int, UnitPoint), Never>()
    /// The keys of the folder list, from KeyRouter to the view that shows it.
    enum FolderKey { case up, down, expand, collapse, open }
    let folderKeys = PassthroughSubject<FolderKey, Never>()
    let viewport = ViewportState()
    /// Set by the list: scrolls to a position in list coordinates (used by the minimap).
    var scrollToY: ((CGFloat) -> Void)?
    var onClose: [() -> Void] = []
    var changeTick = 0

    private var cancellables: Set<AnyCancellable> = []
    private var loadTask: Task<Void, Never>?
    /// Stops the comparison being computed (Cancel under the loading animation).
    private var loadCancel: CancelFlag?
    /// When the loading animation appeared, while it is on screen.
    private var loadingShownAt: Date?
    /// Puts the loading animation on screen once the comparison has run for `LoadingPacing.delay`.
    private var revealLoading: DispatchWorkItem?
    /// How far a folder comparison has got, while it loads.
    @Published var loadProgress: FolderProgress?
    private var watchers: [FileWatcher] = []
    private let prefs = Prefs.shared

    init(left: Source? = nil, right: Source? = nil, label: String? = nil) {
        self.left = left
        self.right = right
        self.label = label
        prefs.$ignoreWhitespace.dropFirst().sink { [weak self] _ in self?.reloadSoon() }.store(in: &cancellables)
        prefs.$lineByLine.dropFirst().sink { [weak self] _ in self?.reloadSoon() }.store(in: &cancellables)
        prefs.$includeHiddenFiles.dropFirst().sink { [weak self] _ in self?.reloadSoon() }.store(in: &cancellables)
        prefs.$largeFileLimitMB.dropFirst().sink { [weak self] _ in self?.reloadSoon() }.store(in: &cancellables)
        prefs.$collapseUnchanged.dropFirst().sink { [weak self] _ in DispatchQueue.main.async { self?.rebuildDisplay() } }.store(in: &cancellables)
        prefs.$contextLines.dropFirst().sink { [weak self] _ in DispatchQueue.main.async { self?.rebuildDisplay() } }.store(in: &cancellables)
        reload()
    }

    var textComparison: TextComparison? { if case .text(let t) = state { return t } else { return nil } }
    var folderComparison: FolderComparison? { if case .folder(let f) = state { return f } else { return nil } }
    /// A comparison is being computed (not a quiet refresh that keeps the view): from the start,
    /// while the window still shows what it had, until the result is on screen.
    @Published private(set) var isLoading = false
    /// The loading animation is on screen (it appears only after `LoadingPacing.delay`).
    var isLoadingVisible: Bool { if case .loading = state { return true } else { return false } }

    var title: String {
        if let label, !label.isEmpty { return label }
        switch (left, right) {
        case (nil, nil): return L("New comparison")
        case (let a?, nil): return a.title
        case (nil, let b?): return b.title
        case (let a?, let b?): return "\(a.title) | \(b.title)"
        }
    }

    private static func likenessText(_ likeness: TextComparison.Likeness) -> String {
        switch likeness {
        case .identical: return L("The texts are identical")
        case .ignoring: return L("No differences, apart from ignored ones")
        case .unseen: return L("No visible differences, but the texts aren't identical")
        }
    }

    var subtitle: String {
        switch state {
        case .empty:
            if isLoading { return L("Comparing…") }
            return left == nil && right == nil ? L("Drop two files or folders") : L("Drop the second file or folder")
        case .loading: return L("Comparing…")
        case .failed(let message): return message
        // Each half says what happened to its file; the title bar doesn't repeat it.
        case .partial: return ""
        case .text(let t):
            // In free editing the counts follow the typing (the owner's 1.7.0 screen test).
            if fullDraft != nil {
                let s = fullSnapshot
                if let likeness = s.likeness {
                    // The editors hold the text alone: its encoding and line endings are the files'.
                    return Self.likenessText(likeness == .identical && !t.left.sameFormat(as: t.right) ? .unseen : likeness)
                }
                return Self.countsText(onlyInA: s.onlyInA, onlyInB: s.onlyInB, changed: s.changed, inLines: s.countsChangedLines)
            }
            if let likeness = t.likeness { return Self.likenessText(likeness) }
            return Self.countsText(onlyInA: t.onlyInA, onlyInB: t.onlyInB,
                                   changed: t.countsChangedLines ? t.changed : t.changedDifferences, inLines: t.countsChangedLines)
        case .folder(let f):
            var parts = [LF("%d different", f.summary.different), LF("%d equal", f.summary.equal), LF("%d unmatched", f.summary.unmatched)]
            if f.summary.ignored > 0 { parts.append(LF("%d ignored", f.summary.ignored)) }
            // A folder or file that couldn't be read makes the comparison incomplete, and says so.
            if f.summary.errors > 0 { parts.append(f.summary.errors == 1 ? L("1 couldn't be read") : LF("%d couldn't be read", f.summary.errors)) }
            if f.root.status == .error, let message = f.root.errorMessage { return message }
            return parts.joined(separator: ", ")
        }
    }

    /// The counts under the title (Segni-01): lines only in A, lines only in B, and the changed
    /// differences, or the changed lines in the line-by-line mode (the owner's 1.7.0 screen test).
    static func countsText(onlyInA: Int, onlyInB: Int, changed: Int, inLines: Bool) -> String {
        var parts: [String] = []
        if onlyInA > 0 { parts.append(onlyInA == 1 ? L("1 line only in A") : LF("%d lines only in A", onlyInA)) }
        if onlyInB > 0 { parts.append(onlyInB == 1 ? L("1 line only in B") : LF("%d lines only in B", onlyInB)) }
        if changed > 0 {
            if inLines { parts.append(changed == 1 ? L("1 changed line") : LF("%d changed lines", changed)) }
            else { parts.append(changed == 1 ? L("1 difference") : LF("%d differences", changed)) }
        }
        return parts.joined(separator: ", ")
    }

    // MARK: Loading

    /// New files or texts in the window: nothing of the comparison before stays, neither its edits
    /// nor its notes, saved or not, nor the .dre it came from (a comparison of other files saved
    /// with ⇧⌘S would take its place in there; who opens a .dre says so afterwards).
    func setSides(left: Source?, right: Source?) {
        if editing != nil { cancelEditing() }
        self.left = left
        self.right = right
        texts = nil
        comparing = nil
        fileChanged = false
        undoManager.removeAllActions(withTarget: self)
        savedReference = nil
        notes.removeAll()
        savedNotes = []
        currentChange = nil
        // A comparison with a pasted text on at least one side opens in free editing, as
        // Settings says (the owner's 1.13.0 choice, also when the other side is a file).
        openFreeWhenReady = left != nil && right != nil && (left?.isPasted == true || right?.isPasted == true)
            && Prefs.shared.openPastedInFreeEditing && editMode != .free
        releaseUnusedBackups()
        reload()
    }

    /// Fills the empty side (A first) with dropped files; two files replace both sides.
    func accept(urls: [URL], preferRight: Bool = false) {
        guard !urls.isEmpty else { return }
        if urls.count >= 2 {
            let (a, b) = prefs.abAssignment.arrange(urls[0], urls[1])
            setSides(left: .file(a), right: .file(b))
        } else if preferRight || (left != nil && right == nil) {
            setSides(left: left, right: .file(urls[0]))
        } else {
            setSides(left: .file(urls[0]), right: right)
        }
    }

    /// An editor whose text the files read again must not touch: something is typed there, or it
    /// is open on a block, whose place in the file is known by its lines.
    private var holdsEditor: Bool { editing != nil || typed(.left) || typed(.right) }
    /// A file changed elsewhere while an editor held it: it is read once the editor closes.
    private var fileChanged = false

    /// Follows the two files: a change made elsewhere shows at once, but edits not saved yet win.
    func watchFiles() {
        watchers = [left, right].compactMap { $0?.url }.map { url in
            FileWatcher(url: url) { [weak self] in
                guard let self, !self.isDirty, Date() > self.ignoreWatchersUntil else { return }
                self.announceOutsideChange(url)
                if self.holdsEditor { self.fileChanged = true } else { self.reloadSoon() }
            }
        }
    }

    /// An editor closed and left the texts as they were: a file changed meanwhile is read now.
    func followFiles() {
        if fileChanged, !isDirty, !holdsEditor { reloadSoon() }
    }

    /// Puts the texts as they are now in the whole-file editors: they open, or the files were read
    /// again. Undo goes back to these.
    func showInEditors() {
        guard let texts else {
            // The files can't be read any more: there is nothing to edit.
            fullDraft = nil
            fullBase = nil
            editMode = returnMode ?? .limited
            returnMode = nil
            return
        }
        fullBase = (texts.left, texts.right, currentChange)
        fullDraft = FullDraft(texts, generation: (fullDraft?.generation ?? 0) + 1)
    }

    private var reloadPending = false
    func reloadSoon() {
        guard !reloadPending else { return }
        reloadPending = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
            self?.reloadPending = false
            self?.reload(keepPosition: true)
        }
    }

    func reload(keepPosition: Bool = false) {
        // With unsaved edits the texts in memory are the ones to compare, not the files.
        if isDirty {
            recompute()
            return
        }
        loadTask?.cancel()
        loadCancel?.cancel()
        fileChanged = false
        guard let left, let right else {
            watchers.removeAll()
            stopLoading()
            texts = nil
            comparing = nil
            state = .empty
            rebuildDisplay()
            return
        }
        if !keepPosition { beginLoading() }
        let options = prefs.diffOptions
        let folderOptions = prefs.folderOptions
        watchFiles()
        let previousChange = currentChange
        let cancel = CancelFlag()
        loadCancel = cancel
        loadProgress = nil
        // Progress arrives on the comparison's threads and is shown on the main one.
        let progress: @Sendable (FolderProgress) -> Void = { [weak self] p in
            Task { @MainActor in if self?.loadCancel === cancel { self?.loadProgress = p } }
        }
        loadTask = Task { [weak self] in
            let result: ComparisonState = await Task.detached(priority: .userInitiated) {
                Self.compute(left: left, right: right, options: options, folderOptions: folderOptions, cancel: cancel, progress: progress)
            }.value
            guard let self, !Task.isCancelled, !cancel.isCancelled else { return }
            // Once the animation is on screen it stays its minimum, so it never just flashes.
            let hold = LoadingPacing.hold(shownAt: self.loadingShownAt, now: Date())
            if hold > 0 {
                try? await Task.sleep(for: .seconds(hold))
                guard !Task.isCancelled, !cancel.isCancelled else { return }
            }
            self.stopLoading()
            self.loadProgress = nil
            // Something was opened or typed while the files were read: it stays, and the files as
            // they are now are read once it is let go.
            if self.texts != nil, self.holdsEditor {
                self.fileChanged = true
                self.recompute()
                return
            }
            self.comparing = nil
            self.texts = result.textComparisonValue.map { EditedTexts(left: $0.left, right: $0.right) }
            self.state = result
            // The files read again go in the open editors too.
            if self.fullDraft != nil { self.showInEditors() }
            self.changeTick += 1
            if let lu = left.url, let ru = right.url {
                switch result {
                case .text: RecentPairs.shared.record(left: lu, right: ru, isFolder: false)
                case .folder: RecentPairs.shared.record(left: lu, right: ru, isFolder: true)
                default: break
                }
            }
            if let t = result.textComparisonValue {
                if let p = previousChange, p < t.changeCount { self.currentChange = p } else { self.currentChange = nil }
            }
            self.rebuildDisplay()
            if self.openFreeWhenReady {
                self.openFreeWhenReady = false
                if result.textComparisonValue != nil, self.editMode != .free {
                    self.returnMode = nil
                    self.setEditMode(.free)
                }
            }
        }
    }

    /// Cancel under the loading animation: stops the comparison and goes back to the start.
    func cancelLoading() {
        guard isLoading else { return }
        loadCancel?.cancel()
        loadTask?.cancel()
        loadCancel = nil
        loadProgress = nil
        stopLoading()
        resetToStart()
        ToastCenter.shared.show(L("Comparison cancelled"), symbol: "xmark")
    }

    /// A comparison starts: the window keeps what it shows, and the loading animation appears
    /// only if the comparison is still running after `LoadingPacing.delay`. A comparison started
    /// while the animation is already there (or about to appear) keeps that timing.
    private func beginLoading() {
        isLoading = true
        guard revealLoading == nil, !isLoadingVisible else { return }
        let reveal = DispatchWorkItem { [weak self] in
            guard let self, self.isLoading else { return }
            self.revealLoading = nil
            self.loadingShownAt = Date()
            withAnimation(.easeOut(duration: 0.25)) { self.state = .loading }
        }
        revealLoading = reveal
        DispatchQueue.main.asyncAfter(deadline: .now() + LoadingPacing.delay, execute: reveal)
    }

    private func stopLoading() {
        revealLoading?.cancel()
        revealLoading = nil
        loadingShownAt = nil
        isLoading = false
    }

    nonisolated static func compute(left: Source, right: Source, options: DiffOptions, folderOptions: FolderOptions,
                                    cancel: CancelFlag = CancelFlag(), progress: (@Sendable (FolderProgress) -> Void)? = nil) -> ComparisonState {
        if left.isDirectory || right.isDirectory {
            // A folder's partner that is gone can't be told from a file: it was a folder too.
            for source in [left, right] {
                if let url = source.url, !FileManager.default.fileExists(atPath: url.path) {
                    return .failed(LF("The folder %@ is no longer available.", url.lastPathComponent))
                }
            }
            guard left.isDirectory, right.isDirectory, let lu = left.url, let ru = right.url else {
                return .failed(L("A folder can only be compared with another folder."))
            }
            return .folder(FolderComparison(left: lu, right: ru, options: folderOptions, cancel: cancel, progress: progress))
        }
        switch TextPair(left: LoadedSide.load { try load(left) }, right: LoadedSide.load { try load(right) }) {
        case .both(let a, let b): return .text(TextComparison(left: a, right: b, options: options))
        case .partial(let a, let b): return .partial(left: a, right: b)
        }
    }

    /// What a half of the window says about a file it couldn't load, in the interface's language.
    nonisolated static func message(for error: TextLoadError) -> String {
        switch error {
        case .missing(let name): return LF("The file %@ is no longer available.", name)
        case .binary: return L("Difform compares only text files and folders: load another file.")
        case .unknownEncoding(let name): return LF("The text encoding of %@ couldn't be detected.", name)
        case .unreadable(let name, _): return LF("%@ seems to be unreadable.\nCheck that you have access to the file and to the folder that contains it.", name)
        }
    }

    nonisolated static func load(_ source: Source) throws -> TextDocument {
        switch source {
        case .file(let url): return try TextLoader.load(url: url)
        case .text(let text, let title): return TextDocument(title: title, text: text)
        // Its title is the name the save panel offers.
        case .pasted(let text, _): return TextDocument(title: L("Pasted text") + ".txt", text: text)
        }
    }

    // MARK: Display list

    /// One note per side of a row (the owner's 1.6.2 round, B, and 1.7.0 round): notes that land on
    /// the same side of a row (saved by an earlier version, or brought together by an edit) become
    /// the first one, the texts one after the other and the highlighted words of all.
    private func mergeNotesSharingRows(_ t: TextComparison) {
        let groups = NotePlacement.sharedRows(notes.map { NotePlacement.row(change: $0.changeIndex, side: $0.side, line: $0.line, in: t.rows) },
                                              sides: notes.map(\.side))
        guard !groups.isEmpty else { return }
        var merged = notes
        var gone = Set<Int>()
        for group in groups {
            for i in group.merge {
                let other = merged[i]
                merged[group.keep].text = [merged[group.keep].text, other.text].filter { !$0.isEmpty }.joined(separator: "\n")
                for mark in other.marks where !merged[group.keep].marks.contains(mark) { merged[group.keep].marks.append(mark) }
                if editingNoteID == other.id { editingNoteID = merged[group.keep].id }
                gone.insert(i)
            }
        }
        notes = merged.enumerated().filter { !gone.contains($0.offset) }.map(\.element)
    }

    func rebuildDisplay() {
        notePartners.removeAll(keepingCapacity: true)
        guard let t = textComparison else { displayItems = []; noteAbove = [:]; findMatches = []; return }
        mergeNotesSharingRows(t)
        var items: [DisplayItem] = []
        items.reserveCapacity(t.rows.count + notes.count)
        let context = max(0, prefs.contextLines)
        // Each note sits above the row it is about (Bivio-05); one with no row, on top.
        var notesByRow: [Int: [AgentNote]] = [:]
        for (n, note) in notes.enumerated() {
            if let row = NotePlacement.row(change: note.changeIndex, side: note.side, line: note.line, in: t.rows) {
                // The note keeps its line; its difference is the one that holds the line now (the
                // differences are numbered again when the options or the texts change).
                if note.line != nil, notes[n].changeIndex != t.rows[row].changeIndex { notes[n].changeIndex = t.rows[row].changeIndex }
                notesByRow[row, default: []].append(notes[n])
            } else {
                items.append(DisplayItem(id: Self.noteID(note.id), kind: .note(note.id)))
            }
        }
        // A then B, so the cards stand over their halves in that order.
        noteAbove = notesByRow.mapValues { list in list.sorted { $0.side != "right" && $1.side == "right" } }
        func appendRow(_ k: Int) {
            let above = noteAbove[k] ?? []
            // Side by side, a note on A and one on B share one line of cards, each over its half;
            // one item holds both, named after the note on A.
            if NotePlacement.shareALine(above.map(\.side), sideBySide: prefs.viewMode == .blocks) {
                notePartners[above[0].id] = above[1].id
                items.append(DisplayItem(id: Self.noteID(above[0].id), kind: .note(above[0].id)))
            } else {
                for note in above { items.append(DisplayItem(id: Self.noteID(note.id), kind: .note(note.id))) }
            }
            items.append(DisplayItem(id: k, kind: .row(k)))
        }

        var i = 0
        let rows = t.rows
        while i < rows.count {
            if rows[i].kind == .equal && prefs.collapseUnchanged {
                var j = i
                while j < rows.count && rows[j].kind == .equal { j += 1 }
                let runLength = j - i
                let keepBefore = i == 0 ? 0 : context
                let keepAfter = j == rows.count ? 0 : context
                // A run with a note on one of its rows stays open, so the note is seen.
                let noted = (i..<j).contains { notesByRow[$0] != nil }
                if runLength > keepBefore + keepAfter + 1 && !expandedRuns.contains(i) && !noted {
                    for k in i..<(i + keepBefore) { appendRow(k) }
                    let hiddenStart = i + keepBefore
                    let hiddenCount = runLength - keepBefore - keepAfter
                    items.append(DisplayItem(id: -1 - i, kind: .collapsed(start: hiddenStart, count: hiddenCount)))
                    for k in (j - keepAfter)..<j { appendRow(k) }
                    i = j
                    continue
                }
                for k in i..<j { appendRow(k) }
                i = j
                continue
            }
            appendRow(i)
            i += 1
        }
        displayItems = items
        updateFind()
    }

    static func noteID(_ id: String) -> Int { -10_000_000 - abs(id.hashValue % 1_000_000_000) }

    func expandRun(containing start: Int) {
        guard let t = textComparison else { return }
        var s = start
        while s > 0 && t.rows[s - 1].kind == .equal { s -= 1 }
        expandedRuns.insert(s)
        rebuildDisplay()
    }

    func minimapLayout(comparison: TextComparison, metrics: TextMetrics, prefs: Prefs) -> MinimapLayout {
        let key = "\(changeTick)|\(displayItems.count)|\(notes.count)|\(Int(listWidth))|\(metrics.font.fontName)|\(metrics.font.pointSize)|\(prefs.wrapLines)|\(prefs.viewMode)"
        if let cache = minimapCache, cache.key == key { return cache.layout }
        let layout = MinimapLayout.build(items: displayItems, comparison: comparison, notes: notes, metrics: metrics, width: listWidth, prefs: prefs)
        minimapCache = (key, layout)
        return layout
    }

    // MARK: Navigation

    var changeCount: Int { textComparison?.changeCount ?? 0 }

    func rowIndex(ofChange index: Int) -> Int? {
        guard let t = textComparison, index >= 0, index < t.changeRows.count else { return nil }
        return t.changeRows[index]
    }

    func select(change index: Int, scroll: Bool = true) {
        guard let row = rowIndex(ofChange: index) else { return }
        currentChange = index
        if scroll { scrollRequests.send((row, UnitPoint(x: 0, y: 0.25))) }
    }

    /// The change nearest below the top of the visible area, used when nothing is selected yet.
    var changeAtViewport: Int? {
        guard let t = textComparison, !t.changeRows.isEmpty else { return nil }
        let fraction = viewport.content > 0 ? viewport.offset / max(1, viewport.content) : 0
        let targetRow = Int(Double(t.rows.count) * Double(fraction))
        return t.changeRows.firstIndex { $0 >= targetRow }
    }

    func nextChange() {
        let count = changeCount
        guard count > 0 else { NSSound.beep(); return }
        var next: Int
        if let c = currentChange { next = c + 1 } else { next = changeAtViewport ?? 0 }
        if next >= count {
            guard prefs.wrapAround else { NSSound.beep(); return }
            next = 0
        }
        select(change: next)
    }

    func previousChange() {
        let count = changeCount
        guard count > 0 else { NSSound.beep(); return }
        var prev: Int
        if let c = currentChange { prev = c - 1 } else { prev = max(0, (changeAtViewport ?? 0) - 1) }
        if prev < 0 {
            guard prefs.wrapAround else { NSSound.beep(); return }
            prev = count - 1
        }
        select(change: prev)
    }

    /// The note last reached with Previous note and Next note (Naviga-01).
    @Published var currentNoteID: String?

    /// The notes in the order they show, top to bottom.
    var notesInOrder: [String] {
        displayItems.flatMap { item -> [String] in
            guard case .note(let id) = item.kind else { return [] }
            if let partner = notePartners[id] { return [id, partner] }
            return [id]
        }
    }

    /// Previous note and Next note (the owner's 1.6.2 round, C): like the differences, wrapping
    /// around when that option is on.
    func goToNote(forward: Bool) {
        let order = notesInOrder
        guard !order.isEmpty else { NSSound.beep(); return }
        var i: Int
        if let c = currentNoteID, let k = order.firstIndex(of: c) { i = forward ? k + 1 : k - 1 } else { i = forward ? 0 : order.count - 1 }
        if i < 0 || i >= order.count {
            guard prefs.wrapAround else { NSSound.beep(); return }
            i = (i + order.count) % order.count
        }
        let id = order[i]
        currentNoteID = id
        let displayID = notePartners.first { $0.value == id }?.key ?? id
        scrollRequests.send((Self.noteID(displayID), UnitPoint(x: 0, y: 0.3)))
    }

    func swap() {
        // A block's editor is applied first; free editing goes on, each text with its file.
        applyOpenEditor()
        exchangeSides()
    }

    /// A becomes B, with everything that is about one side: text, edits, notes, what is typed. A
    /// step of Undo like the edits, so undoing one made before the swap finds its side again.
    private func exchangeSides() {
        (left, right) = (right, left)
        notes = notes.map { note in
            var n = note
            if n.side == "left" { n.side = "right" } else if n.side == "right" { n.side = "left" }
            return n
        }
        guard texts != nil else { reload(keepPosition: true); return }
        texts?.swap()
        if let draft = fullDraft {
            // The editors' own steps are about the text each one had: they end here.
            fullBase = fullBase.map { ($0.right, $0.left, $0.change) }
            fullCaret = nil
            fullDraft = FullDraft(left: draft.right, right: draft.left, generation: draft.generation + 1)
        }
        undoManager.registerUndo(withTarget: self) { model in
            MainActor.assumeIsolated { model.exchangeSides() }
        }
        undoManager.setActionName(L("Swap A and B"))
        recompute()
        if let a = left?.url, let b = right?.url { RecentPairs.shared.record(left: a, right: b, isFolder: false) }
    }

    /// Says which app changed a file. macOS doesn't tell, so it's the app in front at that
    /// moment (the one being used), or "another app" when Difform itself is in front.
    private var lastAnnounced: [URL: Date] = [:]
    func announceOutsideChange(_ url: URL) {
        if let last = lastAnnounced[url], Date().timeIntervalSince(last) < 1 { return }
        lastAnnounced[url] = Date()
        let front = NSWorkspace.shared.frontmostApplication
        let app = (front?.processIdentifier == getpid() ? nil : front?.localizedName) ?? L("another app")
        ToastCenter.shared.show(LF("%@ modified by %@", url.lastPathComponent, app), symbol: "arrow.triangle.2.circlepath")
    }

    /// Compares the texts in memory again (after an edit, a merge or a swap). The window keeps the
    /// comparison it shows until the new one is ready.
    func recompute(select: Int? = nil) {
        guard let now = texts else { return }
        loadTask?.cancel()
        loadCancel?.cancel()
        let options = prefs.diffOptions
        comparing = (select ?? currentChange, select != nil)
        loadTask = Task { [weak self] in
            let t = await Task.detached(priority: .userInitiated) { TextComparison(left: now.left, right: now.right, options: options) }.value
            guard let self, !Task.isCancelled else { return }
            self.show(t)
        }
    }

    private func show(_ t: TextComparison) {
        let wanted = comparing
        comparing = nil
        state = .text(t)
        changeTick += 1
        if let p = wanted?.change, t.changeCount > 0 { currentChange = min(p, t.changeCount - 1) } else { currentChange = nil }
        rebuildDisplay()
        if let c = currentChange, wanted?.scroll == true { select(change: c) }
    }

    /// The comparison of the texts as they are now, for an action that works on its rows or its
    /// differences: when the last edit is still being compared it is finished here, at once, so
    /// two quick actions never both start from the texts of before.
    @discardableResult
    func settle() -> TextComparison? {
        guard comparing != nil, let now = texts else { return textComparison }
        loadTask?.cancel()
        show(TextComparison(left: now.left, right: now.right, options: prefs.diffOptions))
        return textComparison
    }

    /// The window still shows the comparison from before the last edit.
    var isSettling: Bool { comparing != nil }

    /// Scrolls so the given 1-based line of side A (or B) is visible.
    func goToLine(_ line: Int, rightSide: Bool) {
        guard let t = textComparison else { return }
        let target = line - 1
        if fullDraft != nil { freeScroll.show(line: target, side: rightSide ? .right : .left); return }
        guard let rowIndex = t.rows.firstIndex(where: { (rightSide ? $0.right : $0.left).contains(target) || (rightSide ? $0.right : $0.left).lowerBound > target }) else { return }
        if prefs.collapseUnchanged { expandRun(containing: rowIndex) }
        scrollRequests.send((rowIndex, UnitPoint(x: 0, y: 0.3)))
        if let ci = t.rows[rowIndex].changeIndex { currentChange = ci }
    }

    // MARK: Find

    /// The search as a regular expression (the text is escaped when regex is off), or nil
    /// while the pattern is incomplete.
    var findExpression: NSRegularExpression? {
        guard !findText.isEmpty else { return nil }
        let key = "\(findRegex)|\(findCaseSensitive)|\(findText)"
        if let cached = findCache, cached.key == key { return cached.expression }
        let pattern = findRegex ? findText : NSRegularExpression.escapedPattern(for: findText)
        let expression = try? NSRegularExpression(pattern: pattern, options: findCaseSensitive ? [] : [.caseInsensitive])
        findCache = (key, expression)
        return expression
    }
    /// What the rows paint of the search, as one number: when it changes they draw again (no
    /// separator inside, as it goes in the table's render token).
    var findPaintKey: Int {
        guard findVisible, !findText.isEmpty else { return 0 }
        var h = Hasher()
        h.combine(findText); h.combine(findRegex); h.combine(findCaseSensitive); h.combine(findMatches.count)
        return h.finalize()
    }
    /// The last search compiled: rows ask for it while they draw.
    private var findCache: (key: String, expression: NSRegularExpression?)?

    /// Where the search hits in one line, in characters (as LineRenderer counts them): the rows
    /// paint these, so the results stand out in the text (owner's 1.8.0 notes, C).
    func findRanges(in line: String) -> [Range<Int>] {
        guard findVisible, let re = findExpression, !line.isEmpty else { return [] }
        let ns = line as NSString
        return re.matches(in: line, range: NSRange(location: 0, length: ns.length)).compactMap { m in
            guard m.range.length > 0, let r = Range(m.range, in: line) else { return nil }
            let start = line.distance(from: line.startIndex, to: r.lowerBound)
            return start..<(start + line.distance(from: r.lowerBound, to: r.upperBound))
        }
    }

    /// In free editing the search runs on the two editors' texts (owner's 1.8.0 notes, C): one
    /// hit for each line with a match, in line order, A before B on the same line.
    private(set) var freeFindHits: [(side: Side, line: Int)] = []

    private var inFreeEditing: Bool { editMode == .free && fullDraft != nil }

    func updateFind() {
        if inFreeEditing, let draft = fullDraft { updateFreeFind(draft); return }
        guard let t = textComparison, let re = findExpression else { findMatches = []; findMatchSet = []; findCurrent = nil; return }
        var matches: [Int] = []
        func hit(_ s: String) -> Bool { re.firstMatch(in: s, range: NSRange(location: 0, length: (s as NSString).length)) != nil }
        for item in displayItems {
            guard case .row(let r) = item.kind else { continue }
            let row = t.rows[r]
            if t.left.lines[row.left].contains(where: hit) || t.right.lines[row.right].contains(where: hit) { matches.append(item.id) }
        }
        findMatches = matches
        findMatchSet = Set(matches)
        if let c = findCurrent, !matches.contains(c) { findCurrent = nil }
    }

    /// Opens the search with its field ready to type in.
    func openFind() {
        findVisible = true
        findFocusRequests.send(())
    }

    /// Done, or Esc in the search: the bar closes and the document has the keyboard again.
    func closeFind() {
        findVisible = false
        findText = ""
        findTyping = false
        updateFind()
        documentFocusRequests.send(())
    }

    func findNext(backwards: Bool = false) {
        updateFind()
        guard !findMatches.isEmpty else { NSSound.beep(); return }
        let next: Int
        if let c = findCurrent, let i = findMatches.firstIndex(of: c) {
            next = backwards ? (i - 1 + findMatches.count) % findMatches.count : (i + 1) % findMatches.count
        } else {
            next = backwards ? findMatches.count - 1 : 0
        }
        findCurrent = findMatches[next]
        if inFreeEditing {
            let hit = freeFindHits[next]
            freeScroll.reveal(line: hit.line, side: hit.side)
            freeScroll.paintFind(findExpression, current: hit)
        } else {
            scrollRequests.send((findMatches[next], UnitPoint(x: 0, y: 0.3)))
        }
    }

    private func updateFreeFind(_ draft: FullDraft) {
        findMatchSet = []
        guard findVisible, let re = findExpression else {
            freeFindHits = []; findMatches = []; findCurrent = nil
            freeScroll.paintFind(nil, current: nil)
            return
        }
        func hit(_ s: String) -> Bool { re.firstMatch(in: s, range: NSRange(location: 0, length: (s as NSString).length)) != nil }
        var hits: [(side: Side, line: Int)] = []
        for (side, text) in [(Side.left, draft.left), (Side.right, draft.right)] {
            for (i, line) in text.components(separatedBy: "\n").enumerated() where hit(line) { hits.append((side, i)) }
        }
        hits.sort { $0.line != $1.line ? $0.line < $1.line : ($0.side == .left && $1.side == .right) }
        let previous = findCurrent.flatMap { $0 < freeFindHits.count ? freeFindHits[$0] : nil }
        freeFindHits = hits
        findMatches = Array(hits.indices)
        // The current hit stays the same line while it still has a match.
        findCurrent = previous.flatMap { p in hits.firstIndex { $0.side == p.side && $0.line == p.line } }
        freeScroll.paintFind(re, current: findCurrent.map { hits[$0] })
    }

    // MARK: Agent

    func addNote(_ note: AgentNote) {
        notes.append(note)
        rebuildDisplay()
    }

    /// A note of the person on a line of A or B (Bivio-05), its text written at once.
    /// The row under the pointer, for the note items added to the menu of selected text
    /// (Bivio-13): that menu is macOS's own, and knows nothing of rows. Not published: it changes
    /// on every move of the pointer and nothing is drawn from it.
    var pointerRow: Int?
    /// The half of a side-by-side row under the pointer ("left" or "right"), taken from the halves
    /// themselves, for the same menu: the middle of the window is not the middle of the rows when
    /// the minimap or the chat is open. Not published, like `pointerRow`.
    var pointerSide: String?
    /// In the unified view, where B's lines start inside the row of a difference, by row: a double
    /// click edits the lines it is on. Not published, like `pointerRow`.
    var unifiedTopOfB: [Int: CGFloat] = [:]

    /// The context menu's note item on a row: a note on the side under the pointer (A when the
    /// view has no sides), as ⌘O and ⌘P make it; a row that has one opens it. It replaced
    /// 'Highlight in a new note' and 'Add to note', which took the difference's highlighted
    /// words more often than the ones selected (the owner's 1.7.0 screen test).
    func noteFromMenu(rowIndex: Int, side: String?) {
        guard let t = textComparison, t.rows.indices.contains(rowIndex) else { return }
        let row = t.rows[rowIndex]
        let place = NotePlacement.shortcut(asked: side ?? "left", in: row)
        addPersonNote(side: place.side == "right" ? .right : .left, line: place.line, change: row.changeIndex)
    }

    /// Whether a row's menu offers 'Add a note' there: not when that side of the row has one,
    /// which its own menu edits (the owner's 1.9.0 round, 10).
    func offersNote(rowIndex: Int, side: String?) -> Bool {
        note(above: rowIndex, side: side ?? "left") == nil
    }

    /// The row a note sits above, nil when it has none (it goes on top).
    func noteRow(change: Int?, side: String?, line: Int?) -> Int? {
        textComparison.flatMap { NotePlacement.row(change: change, side: side, line: line, in: $0.rows) }
    }

    /// A note of the person; on a side of a row that has a note already, that note opens to be
    /// written in, as a row has one note at most on each side (the owner's 1.6.2 round, B, his
    /// choice Note-01 and his 1.7.0 round).
    func addPersonNote(side: Side, line: Int, change: Int? = nil) {
        let sideName = side == .right ? "right" : "left"
        if let row = noteRow(change: change, side: sideName, line: line), let existing = note(above: row, side: sideName) {
            editingNoteID = existing.id
            return
        }
        let note = AgentNote(id: String(UUID().uuidString.prefix(8)).lowercased(), changeIndex: change,
                             side: side == .right ? "right" : "left", line: line, text: "", author: Prefs.shared.userName,
                             person: true)
        notes.append(note)
        editingNoteID = note.id
        rebuildDisplay()
        NotesIntro.noteAdded()
    }

    func setNoteText(_ id: String, _ text: String) {
        guard let i = notes.firstIndex(where: { $0.id == id }) else { return }
        notes[i].text = text
        if editingNoteID == id { editingNoteID = nil }
    }

    /// The marks of the notes above a row, for one side and line (1-based).
    func marks(row: Int, side: String, line: Int) -> [Range<Int>] {
        (noteAbove[row] ?? []).flatMap { note in note.marks.filter { $0.side == side && $0.line == line }.map(\.range) }
    }

    func removeNote(_ id: String) {
        notes.removeAll { $0.id == id }
        rebuildDisplay()
    }

    func clearNotes() {
        notes.removeAll()
        rebuildDisplay()
    }

    func close() {
        loadTask?.cancel()
        watchers.removeAll()
        backupTask?.cancel()
        // Texts pasted and never saved go to the Trash with the window (the person said no, or
        // saved them elsewhere).
        discardAllBackups()
        tellClosed()
    }

    /// Whoever waits for this comparison to be closed (git difftool, an agent) goes on: the window
    /// closed, or went back to the start screen.
    func tellClosed() {
        let callbacks = onClose
        onClose.removeAll()
        callbacks.forEach { $0() }
    }
}

extension ComparisonState {
    var textComparisonValue: TextComparison? { if case .text(let t) = self { return t } else { return nil } }
}

/// Watches a file for changes, including editors that save by replacing the file.
final class FileWatcher {
    private var source: DispatchSourceFileSystemObject?
    private let url: URL
    private let onChange: @MainActor () -> Void

    init(url: URL, onChange: @escaping @MainActor () -> Void) {
        self.url = url
        self.onChange = onChange
        arm()
    }

    private func arm() {
        source?.cancel()
        let fd = open(url.path, O_EVTONLY)
        guard fd >= 0 else { return }
        let src = DispatchSource.makeFileSystemObjectSource(fileDescriptor: fd, eventMask: [.write, .delete, .rename, .extend], queue: .main)
        src.setEventHandler { [weak self] in
            guard let self else { return }
            let events = src.data
            if events.contains(.delete) || events.contains(.rename) {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in self?.arm() }
            }
            MainActor.assumeIsolated { self.onChange() }
        }
        src.setCancelHandler { close(fd) }
        src.resume()
        source = src
    }

    deinit { source?.cancel() }
}
