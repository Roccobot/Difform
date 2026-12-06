import AppKit
import DifformCore
import SwiftUI

/// The notes of a comparison (Bivio-05): each sits above the line it is about and its frame wraps
/// that line too; the person's are amber with a person symbol and their name, an agent's teal
/// with its sparkles. A double click on the text edits it, one on the person's name renames them.
/// Author: Rocco Casadei, a.k.a. Roccobot
struct NoteCardView: View {
    let note: AgentNote
    /// Side by side, the note on B of the same row, which shares this line of cards (the owner's
    /// 1.7.0 round, 07: one note on each side of a row).
    var partner: AgentNote? = nil
    @ObservedObject var model: ComparisonModel
    @ObservedObject var prefs = Prefs.shared
    let metrics: TextMetrics
    /// Side by side: the card takes the half of its side.
    let blocks: Bool

    var body: some View {
        if blocks, let partner {
            // Both cards reach the bottom of the line, so each frame meets its half of the row.
            HalvesLayout(gutter: CenterGutter.width) {
                card(note, fills: true)
                Color.clear.frame(height: 1)
                card(partner, fills: true)
            }
            // Measure the shared row at its content height, then stretch the shorter card.
            .fixedSize(horizontal: false, vertical: true)
        } else if blocks, let side = note.side {
            HalvesLayout(gutter: CenterGutter.width) {
                if side == "left" { card(note) } else { Color.clear.frame(height: 1) }
                Color.clear.frame(height: 1)
                if side == "right" { card(note) } else { Color.clear.frame(height: 1) }
            }
        } else {
            card(note)
        }
    }

    private func card(_ note: AgentNote, fills: Bool = false) -> some View {
        NoteCard(note: note, model: model, metrics: metrics, fills: fills)
            .id(note.id)
            .padding(.top, 4)
    }
}

/// The card itself: the note's color, its author and its text, the top of the frame.
private struct NoteCard: View {
    let note: AgentNote
    @ObservedObject var model: ComparisonModel
    let metrics: TextMetrics
    /// As tall as the line of cards it shares with the note on the other side.
    var fills = false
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
                        .onChange(of: focused) { _, now in if !now { model.setNoteText(note.id, draft) } }
                        // The field takes the keyboard once its row is in the window: a note added
                        // while another was being written appears in a row the table makes a
                        // moment later, and a focus asked for before that was lost (the owner's
                        // 1.7.0 round, 07: only the first note could be written at once).
                        .task(id: note.id) {
                            draft = note.text
                            for _ in 0..<10 where !focused {
                                focused = true
                                try? await Task.sleep(for: .milliseconds(40))
                            }
                        }
                } else {
                    Text(note.text.isEmpty ? L("Double-click to write the note") : note.text)
                        .foregroundStyle(note.text.isEmpty ? Theme.secondaryText : Theme.text)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                        .onTapGesture(count: 2) { model.editingNoteID = note.id }
                        // The closed note's own menu edits it; while it is written there is none
                        // (the owner's 1.9.0 round, 10).
                        .contextMenu { Button(L("Edit the note")) { model.editingNoteID = note.id } }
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
        .frame(maxHeight: fills ? .infinity : nil, alignment: .top)
        .background(NoteColors.fill(note, active: editing))
        .clipShape(UnevenRoundedRectangle(topLeadingRadius: NoteColors.radius, topTrailingRadius: NoteColors.radius))
        .overlay(NoteFrame(top: true).stroke(NoteColors.edge(note), lineWidth: NoteColors.lineWidth(active: editing)))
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
    /// The note being written: its frame is drawn thicker, like its card's.
    var active = false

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
        NoteFrame(top: false).stroke(NoteColors.edge(note), lineWidth: NoteColors.lineWidth(active: active))
            .padding(.horizontal, NoteColors.inset)
            .padding(.bottom, 1)
    }
}

enum NoteColors {
    static let radius: CGFloat = 8
    static let inset: CGFloat = 4
    /// The note being written is filled more strongly and framed thicker, so it reads as the
    /// active one (the owner's 1.7.0 round, 08).
    static func fill(_ note: AgentNote, active: Bool = false) -> Color {
        if active { return note.person ? Theme.noteFillActive : Theme.agentAccent.opacity(0.26) }
        return note.person ? Theme.noteFill : Theme.agentBackground
    }
    static func lineWidth(active: Bool) -> CGFloat { active ? 2.5 : 1.5 }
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
                Text((try? AttributedString(markdown: L("Notes are temporary jottings and aren't saved in the text files. To keep them from one session to the next, save the comparison as a package (.difform). Click **Save comparison** and choose the package."))) ?? "")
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
/// Copy, with no separators, and gets 'Add a note' at the bottom, for the row under the pointer
/// when that side has none (the owner's 1.7.0 screen test). Never in a text being typed, a note
/// above all: a note is edited from its own menu (1.9.0 round, 10). The item goes away with the menu.
@MainActor
final class SelectionNoteMenu: NSObject {
    static let shared = SelectionNoteMenu()
    private var added: [(NSMenu, NSMenuItem)] = []
    /// The menu kept trimmed while it is open, and whether its text can be edited.
    private var watched: (menu: NSMenu, editable: Bool)?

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
        let editable = (NSApp.keyWindow?.firstResponder as? NSTextView)?.isEditable == true
        Self.trim(menu, editable: editable)
        // macOS adds AutoFill to an editable text's menu after it has started to open, so the
        // menu is trimmed again whenever an item arrives (the owner's 1.7.0 screen test).
        watched = (menu, editable)
        NotificationCenter.default.addObserver(self, selector: #selector(itemArrived(_:)), name: NSMenu.didAddItemNotification, object: menu)
        // And once more right after it opens, in case the item arrives without a notification.
        itemArrived(Notification(name: NSMenu.didAddItemNotification, object: menu))
        guard controller.model.textComparison != nil, let row = controller.model.pointerRow,
              // While a difference is edited semi-manually the highlights are off, so a note
              // about the words would make no sense there (Bivio-22).
              controller.model.editing == nil, controller.model.fullDraft == nil,
              !editable, controller.model.editingNoteID == nil
        else { return }
        let side = Self.pointerSide(in: controller.window)
        guard controller.model.offersNote(rowIndex: row, side: side) else { return }
        let item = NSMenuItem(title: L("Add a note"), action: #selector(addNote(_:)), keyEquivalent: "")
        item.target = self
        item.representedObject = [row, side == "left" ? 0 : 1]
        menu.addItem(item)
        added = [(menu, item)]
    }

    /// Only what a comparison's text needs, in every case (the owner's choice, 2026-12-01, and his
    /// 1.6.2 round, L): searching the web for the words, Copy, and Difform's own items; in a box
    /// being edited also Cut and Paste (Menu-01). Look up, Translate, Share, Font, Summarize,
    /// Writing Tools, Spelling, Substitutions and Speech go, and the separators with them, except
    /// one between Difform's items and the rest.
    static func trim(_ menu: NSMenu, editable: Bool) {
        let kept = menu.items.filter { kept($0, editable: editable) }
        menu.removeAllItems()
        let own = kept.filter { ours.contains($0.action.map(NSStringFromSelector) ?? "") }
        let rest = kept.filter { !own.contains($0) }
        own.forEach(menu.addItem)
        if !own.isEmpty && !rest.isEmpty { menu.addItem(.separator()) }
        rest.forEach(menu.addItem)
    }

    /// An item that is not one of the kept ones goes, on the next turn of the run loop, which
    /// also runs while the menu is open; the note item stays at the bottom.
    @objc private func itemArrived(_ note: Notification) {
        DispatchQueue.main.async { [weak self] in
            guard let self, let (menu, editable) = self.watched else { return }
            let note = self.added.first { $0.0 === menu }?.1
            let stray = menu.items.contains { !$0.isSeparatorItem && $0 !== note && !Self.kept($0, editable: editable) }
            guard stray else { return }
            if let note { menu.removeItem(note) }
            Self.trim(menu, editable: editable)
            if let note { menu.addItem(note) }
        }
    }

    @objc private func ended(_ note: Notification) {
        if let menu = note.object as? NSMenu, menu === watched?.menu {
            NotificationCenter.default.removeObserver(self, name: NSMenu.didAddItemNotification, object: menu)
            watched = nil
        }
        // After the item's action, which runs once the menu has closed.
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            for (menu, item) in self.added where menu.items.contains(item) { menu.removeItem(item) }
            self.added = []
        }
    }

    /// Difform's own items in an editing box.
    private static let ours: Set<String> = ["sortSelectedLines:", "duplicateLines:"]

    static func kept(_ item: NSMenuItem, editable: Bool) -> Bool {
        let name = item.action.map(NSStringFromSelector) ?? ""
        return item.action == #selector(NSText.copy(_:)) || name.lowercased().contains("searchwith") || ours.contains(name)
            || (editable && (item.action == #selector(NSText.cut(_:)) || item.action == #selector(NSText.paste(_:))))
    }

    @objc private func addNote(_ sender: NSMenuItem) {
        guard let place = sender.representedObject as? [Int], place.count == 2,
              let controller = NSApp.keyWindow?.windowController as? ComparisonWindowController
        else { NSSound.beep(); return }
        controller.model.noteFromMenu(rowIndex: place[0], side: place[1] == 0 ? "left" : "right")
    }

    /// The half of the window the pointer is on: in the side-by-side view, A on the left and B on
    /// the right; the words selected are on that side.
    static func pointerSide(in window: NSWindow?) -> String? {
        guard let window, let content = window.contentView, Prefs.shared.viewMode == .blocks else { return nil }
        let x = window.convertPoint(fromScreen: NSEvent.mouseLocation).x
        return x < content.bounds.midX ? "left" : "right"
    }
}
