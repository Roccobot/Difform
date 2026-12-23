import AppKit
import DifformCore
import SwiftUI
import UniformTypeIdentifiers

/// Where a row of the list sits across it: the list may leave room for a scroll bar or a margin,
/// which would put the rows' middle off the window's.
private struct RowSpanKey: PreferenceKey {
    static let defaultValue: CGRect? = nil
    static func reduce(value: inout CGRect?, nextValue: () -> CGRect?) { value = value ?? nextValue() }
}

/// One visible row of the folder list.
private struct FolderRow: Identifiable {
    let item: FolderItem
    let depth: Int
    let index: Int
    var id: String { item.id }
}

/// File icons by kind (extension or folder), looked up once: asking the Finder for every row's
/// own icon reads the disk, which made big folders slow to scroll.
@MainActor
private enum FolderIcons {
    private static var cache: [String: NSImage] = [:]
    static func icon(for item: FolderItem) -> NSImage {
        let key = item.isDirectory ? "/" : (item.name as NSString).pathExtension.lowercased()
        if let image = cache[key] { return image }
        let type = item.isDirectory ? UTType.folder : (UTType(filenameExtension: key) ?? .data)
        let image = NSWorkspace.shared.icon(for: type)
        cache[key] = image
        return image
    }
}

struct FolderDiffView: View {
    @ObservedObject var model: ComparisonModel
    @ObservedObject var prefs = Prefs.shared
    let comparison: FolderComparison
    let openPair: (URL, URL) -> Void

    @State private var expanded: Set<String> = []
    @State private var didAutoExpand = false
    /// The folders with differences when the list was last filled: only new ones open on their own.
    @State private var knownChanged: Set<String> = []
    @State private var showDifferent = true
    @State private var showEqual = true
    @State private var showUnmatched = true
    @State private var nameFilter = ""
    @State private var selection: String?
    /// The visible rows, worked out again only when what they depend on changes.
    @State private var rows: [FolderRow] = []
    /// The list's width and where its rows start and how wide they are, to put the middle line
    /// of every row exactly in the list's middle, under the path bar's swap button.
    @State private var listWidth: CGFloat = 0
    @State private var rowSpan: CGRect?
    /// The middle column, as wide as the text comparison's, with its line in the middle.
    static let gutterWidth: CGFloat = 52

    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .short
        f.doesRelativeDateFormatting = true
        return f
    }()

    var body: some View {
        VStack(spacing: 0) {
            filterBar
            Divider()
            header
            Divider()
            // A list recycles its rows (only those on screen exist), so a folder of any size
            // scrolls smoothly.
            ScrollViewReader { reader in
                List(rows) { entry in
                    row(entry.item, entry.depth, odd: entry.index % 2 == 1)
                        .listRowInsets(EdgeInsets())
                        .listRowSeparator(.hidden)
                        .listRowBackground(Color.clear)
                        .background(GeometryReader { g in
                            Color.clear.preference(key: RowSpanKey.self, value: g.frame(in: .named("folderList")))
                        })
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .environment(\.defaultMinListRowHeight, 24)
                .coordinateSpace(.named("folderList"))
                .onPreferenceChange(RowSpanKey.self) { span in
                    guard let span else { return }
                    if rowSpan?.minX != span.minX || rowSpan?.width != span.width { rowSpan = span }
                }
                .background(GeometryReader { g in
                    Color.clear
                        .onAppear { listWidth = g.size.width }
                        .onChange(of: g.size.width) { listWidth = g.size.width }
                })
                .background(Theme.background)
                .onReceive(model.folderKeys) { key in
                    press(key)
                    if let selection { reader.scrollTo(selection) }
                }
            }
        }
        .onAppear {
            if !didAutoExpand {
                didAutoExpand = true
                if prefs.expandChangedFolders { expanded = changedFolders }
                knownChanged = changedFolders
            }
            rebuildRows()
        }
        .onChange(of: expanded) { rebuildRows() }
        .onChange(of: showDifferent) { rebuildRows() }
        .onChange(of: showEqual) { rebuildRows() }
        .onChange(of: showUnmatched) { rebuildRows() }
        .onChange(of: nameFilter) { rebuildRows() }
        // The same view shows the folders again after a reload or a swap: the rows are the new
        // comparison's, and a folder that differs only now opens like the others did.
        .onChange(of: ObjectIdentifier(comparison)) {
            if prefs.expandChangedFolders { expanded.formUnion(changedFolders.subtracting(knownChanged)) }
            knownChanged = changedFolders
            rebuildRows()
        }
    }

    private var changedFolders: Set<String> {
        Set(comparison.flattened().filter { $0.0.isDirectory && $0.0.status != .equal }.map { $0.0.id })
    }

    private var filterBar: some View {
        HStack(spacing: 12) {
            Toggle(L("Different"), isOn: $showDifferent)
            Toggle(L("Equal"), isOn: $showEqual)
            Toggle(L("Unmatched"), isOn: $showUnmatched)
            Spacer()
            Button(L("Expand folders with differences")) {
                expanded = changedFolders
            }
            .buttonStyle(.app)
            Button(L("Collapse all")) { expanded = [] }
                .buttonStyle(.app)
            TextField(L("Filter by name"), text: $nameFilter)
                .textFieldStyle(.roundedBorder)
                .frame(width: 180)
                // Return leaves the field, and the arrows move in the list.
                .onSubmit { leaveFilter() }
        }
        .toggleStyle(.checkbox)
        .controlSize(.small)
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
    }

    /// Side A's width so the middle column is centered in the list (and so under the swap
    /// button); nil until the rows are measured, when both sides simply share the row.
    private func leftWidth(rowStart: CGFloat) -> CGFloat? {
        guard listWidth > 0 else { return nil }
        return max(0, listWidth / 2 - rowStart - Self.gutterWidth / 2)
    }

    private var header: some View {
        HStack(spacing: 0) {
            columnsHeader.frame(width: leftWidth(rowStart: 0))
            Theme.divider.frame(width: 1).frame(width: Self.gutterWidth)
            columnsHeader
        }
        .font(.system(size: 11, weight: .medium))
        .foregroundStyle(Theme.secondaryText)
        .frame(height: 22)
    }

    private var columnsHeader: some View {
        HStack(spacing: 0) {
            Text(L("Name")).frame(maxWidth: .infinity, alignment: .leading).padding(.leading, 54)
            Text(L("Date modified")).frame(width: 150, alignment: .leading)
            Text(L("Size")).frame(width: 80, alignment: .trailing).padding(.trailing, 10)
        }
    }

    private func passes(_ item: FolderItem) -> Bool {
        switch item.status {
        case .equal: if !showEqual { return false }
        case .onlyLeft, .onlyRight: if !showUnmatched { return false }
        default: if !showDifferent { return false }
        }
        return true
    }

    /// The ids of the items whose name holds the filter, or that hold such an item: one walk of
    /// the tree (a check per row walked each item's subtree again).
    private func nameMatches() -> Set<String>? {
        guard !nameFilter.isEmpty else { return nil }
        var ids = Set<String>()
        @discardableResult func walk(_ item: FolderItem) -> Bool {
            var hit = item.name.localizedCaseInsensitiveContains(nameFilter)
            for child in item.children where walk(child) { hit = true }
            if hit { ids.insert(item.id) }
            return hit
        }
        for item in comparison.root.children { walk(item) }
        return ids
    }

    private func rebuildRows() {
        let matches = nameMatches()
        var out: [FolderRow] = []
        func walk(_ items: [FolderItem], _ depth: Int) {
            for item in items {
                let keep = item.isDirectory ? (passes(item) || item.children.contains { passes($0) }) : passes(item)
                guard keep, matches?.contains(item.id) ?? true else { continue }
                out.append(FolderRow(item: item, depth: depth, index: out.count))
                if item.isDirectory && (expanded.contains(item.id) || matches != nil) { walk(item.children, depth + 1) }
            }
        }
        walk(comparison.root.children, 0)
        rows = out
    }

    private func color(_ status: ItemStatus) -> Color {
        switch status {
        case .equal: return .clear
        case .onlyLeft: return Theme.deletionBackground
        case .onlyRight: return Theme.insertionBackground
        case .different, .kindMismatch: return Theme.changeBackground
        case .error: return Theme.deletionBackground
        }
    }

    private func icon(_ status: ItemStatus) -> (String, Color)? {
        switch status {
        case .equal: return nil
        case .onlyLeft: return ("minus.square.fill", Theme.deletionAccent)
        case .onlyRight: return ("plus.square.fill", Theme.insertionAccent)
        case .different, .kindMismatch: return ("square.and.pencil", Theme.changeAccent)
        case .error: return ("exclamationmark.triangle.fill", .orange)
        }
    }

    private func row(_ item: FolderItem, _ depth: Int, odd: Bool) -> some View {
        let selected = selection == item.id
        return HStack(spacing: 0) {
            sideCell(item, depth, info: item.left, other: item.right, url: comparison.leftURL)
                .frame(width: rowSpan.flatMap { leftWidth(rowStart: $0.minX) })
            centerGutter(item)
            sideCell(item, depth, info: item.right, other: item.left, url: comparison.rightURL)
        }
        .frame(height: 24)
        .background(selected ? Theme.accent.opacity(0.22) : (odd ? Color.primary.opacity(0.03) : .clear))
        // The colors of a difference cover that tint: the frame says which row the arrows are on.
        .overlay {
            if selected { RoundedRectangle(cornerRadius: 4).strokeBorder(Theme.accentText, lineWidth: 1.5).allowsHitTesting(false) }
        }
        .contentShape(Rectangle())
        .onTapGesture(count: 2) { open(item) }
        .onTapGesture { leaveFilter(); selection = item.id; if item.isDirectory { toggle(item) } }
        .tip(item.assumedEqualBySize ? L("Same size: contents not read because the file is larger than the limit in Settings.") : (item.errorMessage ?? ""))
        // One element for VoiceOver, with the state the colors and symbols show.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(item.name)
        .accessibilityValue(spoken(item))
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction { selection = item.id; if item.isDirectory { toggle(item) } else { open(item) } }
    }

    /// What VoiceOver says of a row after its name: its state, whether a folder is expanded, and
    /// the dates and sizes on each side where they differ.
    private func spoken(_ item: FolderItem) -> String {
        var parts: [String] = []
        switch item.status {
        case .equal: parts.append(L("no differences"))
        case .different: parts.append(L("with differences"))
        case .onlyLeft: parts.append(L("only in A"))
        case .onlyRight: parts.append(L("only in B"))
        case .kindMismatch: parts.append(L("a file on one side, a folder on the other"))
        case .error: parts.append(L("couldn't be read"))
        }
        if item.isDirectory { parts.append(expanded.contains(item.id) ? L("expanded folder") : L("collapsed folder")) }
        func details(_ info: FileInfo) -> String {
            [info.modified.map { Self.dateFormatter.string(from: $0) },
             info.isDirectory ? nil : ByteCountFormatter.string(fromByteCount: info.size, countStyle: .file)].compactMap { $0 }.joined(separator: ", ")
        }
        if let a = item.left, let b = item.right, item.status == .different, !item.isDirectory {
            parts += ["A: " + details(a), "B: " + details(b)]
        } else if let info = item.left ?? item.right {
            parts.append(details(info))
        }
        return parts.filter { !$0.isEmpty }.joined(separator: ", ")
    }

    /// The keyboard goes back from the name filter to the list.
    private func leaveFilter() {
        if NSApp.keyWindow?.firstResponder is NSTextView { NSApp.keyWindow?.makeFirstResponder(nil) }
        if selection == nil || !rows.contains(where: { $0.id == selection }) { selection = rows.first?.id }
    }

    private func press(_ key: ComparisonModel.FolderKey) {
        guard let at = rows.firstIndex(where: { $0.id == selection }) else { selection = rows.first?.id; return }
        let item = rows[at].item, isOpen = item.isDirectory && expanded.contains(item.id)
        switch key {
        case .up: selection = rows[max(0, at - 1)].id
        case .down: selection = rows[min(rows.count - 1, at + 1)].id
        // As in the Finder's list: a folder already open goes to what it holds, one already closed
        // to the folder that holds it.
        case .expand:
            if item.isDirectory && !isOpen { expanded.insert(item.id) }
            else if isOpen, at + 1 < rows.count, rows[at + 1].depth > rows[at].depth { selection = rows[at + 1].id }
        case .collapse:
            if isOpen { expanded.remove(item.id) }
            else if let parent = rows[..<at].last(where: { $0.depth < rows[at].depth }) { selection = parent.id }
        case .open:
            if item.left != nil, item.right != nil { open(item) } else { NSSound.beep() }
        }
    }

    /// The middle column: a line, as in the text comparison, with a dot on the folders that
    /// hold differences.
    private func centerGutter(_ item: FolderItem) -> some View {
        ZStack {
            Theme.divider.frame(width: 1)
            if item.isDirectory && item.status == .different {
                Image(systemName: "circle.fill").font(.system(size: 7)).foregroundStyle(Theme.changeAccent)
            }
        }
        .frame(width: Self.gutterWidth)
        .frame(maxHeight: .infinity)
    }

    private func sideCell(_ item: FolderItem, _ depth: Int, info: FileInfo?, other: FileInfo?, url: URL) -> some View {
        let differs = item.status == .different && !item.isDirectory
        return HStack(spacing: 4) {
            Group {
                if info != nil, let (name, tint) = icon(item.status) {
                    Image(systemName: name).foregroundStyle(tint)
                } else {
                    Color.clear
                }
            }
            .frame(width: 20)
            if let info {
                Color.clear.frame(width: CGFloat(depth) * 16)
                if item.isDirectory {
                    Image(systemName: expanded.contains(item.id) ? "chevron.down" : "chevron.right")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(Theme.secondaryText)
                        .frame(width: 12)
                } else {
                    Color.clear.frame(width: 12)
                }
                Image(nsImage: FolderIcons.icon(for: item))
                    .resizable()
                    .frame(width: 16, height: 16)
                Text(item.name)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(info.modified.map { Self.dateFormatter.string(from: $0) } ?? "")
                    .foregroundStyle(differs && info.modified != other?.modified ? Theme.changeAccent : Theme.secondaryText)
                    .frame(width: 150, alignment: .leading)
                Text(info.isDirectory ? "" : ByteCountFormatter.string(fromByteCount: info.size, countStyle: .file))
                    .foregroundStyle(differs && info.size != other?.size ? Theme.changeAccent : Theme.secondaryText)
                    .frame(width: 80, alignment: .trailing)
                    .padding(.trailing, 10)
            } else {
                Spacer()
            }
        }
        .font(.system(size: 13))
        .padding(.leading, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(info == nil ? color(item.status).opacity(0.4) : color(item.status))
    }

    private func toggle(_ item: FolderItem) {
        if expanded.contains(item.id) { expanded.remove(item.id) } else { expanded.insert(item.id) }
    }

    private func open(_ item: FolderItem) {
        guard item.left != nil, item.right != nil else { return }
        let a = comparison.leftURL.appendingPathComponent(item.id)
        let b = comparison.rightURL.appendingPathComponent(item.id)
        openPair(a, b)
    }
}
