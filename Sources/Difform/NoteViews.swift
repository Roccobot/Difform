import AppKit
import DifformCore
import SwiftUI

/// The notes of a comparison (Bivio-05): each sits above the line it is about and its frame wraps
/// that line too; the person's are amber with a person symbol and their name, an agent's teal
/// with its sparkles. A double click on the text edits it, one on the person's name renames them.
/// Author: Rocco Casadei, a.k.a. Roccobot
struct NoteCardView: View {
    let note: AgentNote
    @ObservedObject var model: ComparisonModel
    @ObservedObject var prefs = Prefs.shared
    let metrics: TextMetrics
    /// Side by side: the card takes the half of its side.
    let blocks: Bool

    var body: some View {
        if blocks, let side = note.side {
            HalvesLayout(gutter: CenterGutter.width) {
                if side == "left" { card } else { Color.clear.frame(height: 1) }
                Color.clear.frame(height: 1)
                if side == "right" { card } else { Color.clear.frame(height: 1) }
            }
        } else {
            card
        }
    }

    private var card: some View {
        NoteCard(note: note, model: model, metrics: metrics)
            .padding(.top, 4)
    }
}

/// The card itself: the note's color, its author and its text, the top of the frame.
private struct NoteCard: View {
    let note: AgentNote
    @ObservedObject var model: ComparisonModel
    let metrics: TextMetrics
    @State private var draft = ""
    @State private var renaming = false
    @State private var name = ""
    @FocusState private var focused: Bool
    @FocusState private var nameFocused: Bool

    private var editing: Bool { model.editingNoteID == note.id }

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: note.person ? "person.crop.circle.fill" : "sparkles")
                .foregroundStyle(NoteColors.edge(note))
                .font(.system(size: 14))
            VStack(alignment: .leading, spacing: 2) {
                author
                if editing {
                    TextField(L("Note"), text: $draft, axis: .vertical)
                        .textFieldStyle(.plain)
                        .focused($focused)
                        .onSubmit { model.setNoteText(note.id, draft) }
                        .onAppear { draft = note.text; focused = true }
                        .onChange(of: focused) { _, now in if !now { model.setNoteText(note.id, draft) } }
                } else {
                    Text(note.text.isEmpty ? L("Double-click to write the note") : note.text)
                        .foregroundStyle(note.text.isEmpty ? Theme.secondaryText : Theme.text)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                        .onTapGesture(count: 2) { model.editingNoteID = note.id }
                }
            }
            .font(.system(size: max(11, metrics.font.pointSize - 1)))
            Button { model.removeNote(note.id) } label: { Image(systemName: "xmark") }
                .accessibilityLabel(L("Remove the note"))
                .buttonStyle(.borderless)
                .tip(L("Remove the note"))
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(NoteColors.fill(note))
        .clipShape(UnevenRoundedRectangle(topLeadingRadius: NoteColors.radius, topTrailingRadius: NoteColors.radius))
        .overlay(NoteFrame(top: true).stroke(NoteColors.edge(note), lineWidth: 1.5))
        .padding(.horizontal, NoteColors.inset)
    }

    @ViewBuilder private var author: some View {
        if renaming {
            TextField(L("Your name"), text: $name)
                .textFieldStyle(.plain)
                .font(.system(size: 12, weight: .semibold))
                .focused($nameFocused)
                .onAppear { name = Prefs.shared.noteName; nameFocused = true }
                .onSubmit(rename)
                .onChange(of: nameFocused) { _, now in if !now { rename() } }
        } else {
            Text(note.person ? Prefs.shared.userName : note.author)
                .font(.system(size: 12, weight: .semibold))
                .onTapGesture(count: 2) { if note.person { renaming = true } }
        }
    }

    private func rename() {
        Prefs.shared.noteName = name.trimmingCharacters(in: .whitespaces)
        renaming = false
        model.objectWillChange.send()
    }
}

/// One half of a frame: the top with its sides (the card) or the sides with the bottom (the line).
struct NoteFrame: Shape {
    let top: Bool
    func path(in rect: CGRect) -> Path {
        let r = NoteColors.radius
        let box = rect.insetBy(dx: 0.75, dy: 0)
        var p = Path()
        if top {
            p.move(to: CGPoint(x: box.minX, y: box.maxY))
            p.addLine(to: CGPoint(x: box.minX, y: box.minY + r))
            p.addArc(center: CGPoint(x: box.minX + r, y: box.minY + r), radius: r, startAngle: .degrees(180), endAngle: .degrees(270), clockwise: false)
            p.addLine(to: CGPoint(x: box.maxX - r, y: box.minY))
            p.addArc(center: CGPoint(x: box.maxX - r, y: box.minY + r), radius: r, startAngle: .degrees(270), endAngle: .degrees(0), clockwise: false)
            p.addLine(to: CGPoint(x: box.maxX, y: box.maxY))
        } else {
            p.move(to: CGPoint(x: box.minX, y: box.minY))
            p.addLine(to: CGPoint(x: box.minX, y: box.maxY - r))
            p.addArc(center: CGPoint(x: box.minX + r, y: box.maxY - r), radius: r, startAngle: .degrees(180), endAngle: .degrees(90), clockwise: true)
            p.addLine(to: CGPoint(x: box.maxX - r, y: box.maxY))
            p.addArc(center: CGPoint(x: box.maxX - r, y: box.maxY - r), radius: r, startAngle: .degrees(90), endAngle: .degrees(0), clockwise: true)
            p.addLine(to: CGPoint(x: box.maxX, y: box.minY))
        }
        return p
    }
}

/// The bottom of a note's frame around the row under it: on its side's half, or across the row.
struct NoteEmbrace: View {
    let note: AgentNote
    let blocks: Bool

    var body: some View {
        if blocks, let side = note.side {
            HalvesLayout(gutter: CenterGutter.width) {
                if side == "left" { edge } else { Color.clear }
                Color.clear
                if side == "right" { edge } else { Color.clear }
            }
            .allowsHitTesting(false)
        } else {
            edge.allowsHitTesting(false)
        }
    }

    private var edge: some View {
        NoteFrame(top: false).stroke(NoteColors.edge(note), lineWidth: 1.5)
            .padding(.horizontal, NoteColors.inset)
            .padding(.bottom, 1)
    }
}

enum NoteColors {
    static let radius: CGFloat = 8
    static let inset: CGFloat = 4
    static func fill(_ note: AgentNote) -> Color { note.person ? Theme.noteFill : Theme.agentBackground }
    static func edge(_ note: AgentNote) -> Color { note.person ? Theme.noteEdge : Theme.agentAccent }
    static func mark(_ note: AgentNote) -> Color { note.person ? Theme.noteMark : Theme.agentMark }
}

/// The explanation shown the first time the person adds a note (Bivio-05, text by the owner),
/// with the Export button of the toolbar outlined while it is on screen.
@MainActor
final class NotesIntro: ObservableObject {
    static let shared = NotesIntro()
    @Published var visible = false
    private static let key = "notesIntroShown"

    static func noteAdded() {
        guard !AppDefaults.store.bool(forKey: key) else { return }
        AppDefaults.store.set(true, forKey: key)
        shared.visible = true
    }
}

struct NotesIntroCard: View {
    @ObservedObject var intro = NotesIntro.shared
    /// The Save comparison button's middle, across the window: the card goes under it, a little to
    /// its left (Bivio-19); at the right edge while it isn't known.
    var anchorX: CGFloat? = nil
    static let width: CGFloat = 360

    var body: some View {
        if intro.visible {
            VStack(alignment: .leading, spacing: 10) {
                Text(L("Working notes")).font(.system(size: 14, weight: .semibold)).foregroundStyle(Theme.text)
                Text((try? AttributedString(markdown: L("Notes are temporary jottings and aren't saved in the text files. To keep them from one session to the next, save the comparison as a reference (.dre) or a package (.difform). Click **Save comparison** and choose the format."))) ?? "")
                    .font(.system(size: 12.5)).foregroundStyle(Theme.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                HStack {
                    Spacer()
                    Button(L("Got it")) { intro.visible = false }.keyboardShortcut(.defaultAction)
                }
            }
            .padding(16)
            .frame(width: Self.width)
            .background(RoundedRectangle(cornerRadius: 12).fill(Theme.surface).shadow(color: .black.opacity(0.18), radius: 14, y: 6))
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Theme.divider))
            .padding(.top, 10)
            .modifier(IntroPlacement(anchorX: anchorX))
        }
    }
}

/// The card's place across the window: its left edge 40 points left of the Save comparison
/// button's middle, kept 16 points inside the window; at the right edge while the button isn't
/// known.
private struct IntroPlacement: ViewModifier {
    let anchorX: CGFloat?

    func body(content: Content) -> some View {
        GeometryReader { geo in
            let width = geo.size.width
            let leading = anchorX.map { min(max(16, $0 - 40), width - NotesIntroCard.width - 16) } ?? (width - NotesIntroCard.width - 16)
            content.offset(x: max(16, leading))
        }
    }
}

/// Bivio-13: a right click on selected text opens macOS's own menu for it (Look up, Translate,
/// Copy...), not the row's. When it opens in a comparison window it keeps only the web search and
/// Copy, with no separators, and gets the note item at the bottom: 'Highlight in a new note', or 'Add to note' when
/// the row under the pointer already has a note. The item goes away with the menu.
@MainActor
final class SelectionNoteMenu: NSObject {
    static let shared = SelectionNoteMenu()
    private var added: [(NSMenu, NSMenuItem)] = []

    func install() {
        NotificationCenter.default.addObserver(self, selector: #selector(began(_:)), name: NSMenu.didBeginTrackingNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(ended(_:)), name: NSMenu.didEndTrackingNotification, object: nil)
    }

    @objc private func began(_ note: Notification) {
        guard let menu = note.object as? NSMenu, menu.supermenu == nil, menu !== NSApp.mainMenu,
              menu.items.contains(where: { $0.action == #selector(NSText.copy(_:)) }),
              !menu.items.contains(where: { $0.action == #selector(addNote(_:)) }),
              let controller = NSApp.keyWindow?.windowController as? ComparisonWindowController
        else { return }
        Self.trim(menu, editable: (NSApp.keyWindow?.firstResponder as? NSTextView)?.isEditable == true)
        guard controller.model.textComparison != nil, let row = controller.model.pointerRow,
              // While a difference is edited semi-manually the highlights are off, so a note
              // about the words would make no sense there (Bivio-22).
              controller.model.editing == nil, controller.model.fullDraft == nil
        else { return }
        let title = controller.model.noteAbove[row] != nil ? L("Add to note") : L("Highlight in a new note")
        let item = NSMenuItem(title: title, action: #selector(addNote(_:)), keyEquivalent: "")
        item.target = self
        item.representedObject = [row, Self.pointerSide(in: controller.window) == "left" ? 0 : 1]
        menu.addItem(item)
        added = [(menu, item)]
    }

    /// Only what a comparison's text needs, in every case (the owner's choice, 2026-12-01, and his
    /// 1.6.2 round, L): searching the web for the words, Copy, and Difform's own items; in a box
    /// being edited also Cut and Paste (Menu-01). Look up, Translate, Share, Font, Summarize,
    /// Writing Tools, Spelling, Substitutions and Speech go, and the separators with them, except
    /// one between Difform's items and the rest.
    static func trim(_ menu: NSMenu, editable: Bool) {
        let ours: Set<String> = ["sortSelectedLines:", "duplicateLines:"]
        var kept: [NSMenuItem] = []
        for item in menu.items {
            let name = item.action.map(NSStringFromSelector) ?? ""
            let keep = item.action == #selector(NSText.copy(_:)) || name.lowercased().contains("searchwith") || ours.contains(name)
                || (editable && (item.action == #selector(NSText.cut(_:)) || item.action == #selector(NSText.paste(_:))))
            if keep { kept.append(item) }
        }
        menu.removeAllItems()
        let own = kept.filter { ours.contains($0.action.map(NSStringFromSelector) ?? "") }
        let rest = kept.filter { !own.contains($0) }
        own.forEach(menu.addItem)
        if !own.isEmpty && !rest.isEmpty { menu.addItem(.separator()) }
        rest.forEach(menu.addItem)
    }

    @objc private func ended(_ note: Notification) {
        // After the item's action, which runs once the menu has closed.
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            for (menu, item) in self.added where menu.items.contains(item) { menu.removeItem(item) }
            self.added = []
        }
    }

    @objc private func addNote(_ sender: NSMenuItem) {
        guard let place = sender.representedObject as? [Int], place.count == 2,
              let controller = NSApp.keyWindow?.windowController as? ComparisonWindowController,
              let words = SelectionReader.selectedText(),
              controller.model.addSelectionNote(rowIndex: place[0], words: words, side: place[1] == 0 ? "left" : "right")
        else { NSSound.beep(); return }
    }

    /// The half of the window the pointer is on: in the side-by-side view, A on the left and B on
    /// the right; the words selected are on that side.
    static func pointerSide(in window: NSWindow?) -> String? {
        guard let window, let content = window.contentView, Prefs.shared.viewMode == .blocks else { return nil }
        let x = window.convertPoint(fromScreen: NSEvent.mouseLocation).x
        return x < content.bounds.midX ? "left" : "right"
    }
}

/// The words selected in the comparison's text, read by asking the selected text to copy itself
/// and then putting back what the clipboard held: SwiftUI's selectable text doesn't tell its
/// selection otherwise. Used by 'Highlight in a new note' and 'Add to note'.
@MainActor
enum SelectionReader {
    static func selectedText() -> String? {
        let board = NSPasteboard.general
        let saved: [[NSPasteboard.PasteboardType: Data]] = (board.pasteboardItems ?? []).map { item in
            Dictionary(uniqueKeysWithValues: item.types.compactMap { type in item.data(forType: type).map { (type, $0) } })
        }
        let before = board.changeCount
        NSApp.sendAction(#selector(NSText.copy(_:)), to: nil, from: nil)
        guard board.changeCount != before else { return nil }
        let text = board.string(forType: .string)
        board.clearContents()
        board.writeObjects(saved.map { entries in
            let item = NSPasteboardItem()
            for (type, data) in entries { item.setData(data, forType: type) }
            return item
        })
        return text
    }
}
