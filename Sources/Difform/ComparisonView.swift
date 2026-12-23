import AppKit
import DifformCore
import SwiftUI
import UniformTypeIdentifiers

struct ComparisonView: View {
    @ObservedObject var model: ComparisonModel
    @ObservedObject var prefs = Prefs.shared
    let openPair: (URL, URL) -> Void

    @State private var dropTargeted = false
    /// The window content's width, to tell on which side a file was dropped.
    @State private var contentWidth: CGFloat = 0
    @FocusState private var findFocused: Bool
    @FocusState private var replaceFocused: Bool

    /// The side chat goes opposite the minimap, or to the left when the minimap is hidden.
    private var chatOnLeft: Bool { prefs.minimapPosition != .left }

    /// The side under a point, split at the text's middle line (the minimap and a side chat
    /// take their width out first, as in the path bar).
    private func sideAt(_ x: CGFloat) -> Side {
        let minimap = model.textComparison != nil && prefs.minimapPosition != .hidden && model.activeScrollable.scrolls
        let chat = model.agentChat.isOpen ? AgentChat.sideWidth + 1 : 0
        let leading = (minimap && prefs.minimapPosition == .left ? 65 : 0) + (chatOnLeft ? chat : 0)
        let trailing = (minimap && prefs.minimapPosition == .right ? 65 : 0) + (chatOnLeft ? 0 : chat)
        let middle = leading + (contentWidth - leading - trailing) / 2
        return x < middle ? .left : .right
    }

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 0) {
            // A rounded bar that floats under the toolbar, shown once a file is known.
            if model.left != nil || model.right != nil {
                PathBarSlot(model: model, scrollable: model.activeScrollable)
                    .tourArea(.paths)
                    .padding(.horizontal, 10)
                    .padding(.top, 8)
                    // A loaded single side still shows the drop areas, with their own inset.
                    .padding(.bottom, model.left != nil && model.right != nil ? 8 : 0)
            }
            if model.findVisible { findBar; Divider() }
            HStack(spacing: 0) {
                if model.agentChat.isOpen && chatOnLeft {
                    AgentChatPanel(chat: model.agentChat) { [weak model] in model?.chatTyping = $0 }
                    Color.clear.frame(width: 1)
                }
                content
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    // While a comparison runs, the previous result stays on screen until the
                    // animation appears, but can't be clicked: it is about to be replaced.
                    .allowsHitTesting(!model.isLoading || model.isLoadingVisible)
                    .tourArea(.text)
                if model.agentChat.isOpen && !chatOnLeft {
                    Color.clear.frame(width: 1)
                    AgentChatPanel(chat: model.agentChat) { [weak model] in model?.chatTyping = $0 }
                }
            }
            }
            // The side chat's edge: one line from the path bar's top down to the bottom bar, or,
            // in an empty window with no path bar, through the title bar next to the chat's
            // frosted glass (the owner's 1.10.0 note: a gap was left in the toolbar). With a path
            // bar the line stays inside the bar's height (his 1.7.0 screen test). Dragging it
            // sets the chat's width.
            .overlay(alignment: chatOnLeft ? .leading : .trailing) {
                if model.agentChat.isOpen {
                    let hasPathBar = model.left != nil || model.right != nil
                    ChatEdge(onLeft: chatOnLeft, maxWidth: contentWidth - 360)
                        .padding(chatOnLeft ? .leading : .trailing, AgentChat.sideWidth - ChatEdge.grip / 2 + 0.5)
                        .padding(.top, hasPathBar ? 8 : 0)
                        .ignoresSafeArea(edges: hasPathBar ? [] : .top)
                }
            }
            Divider()
            BottomBarView(model: model)
        }
        .onReceive(model.agentChat.objectWillChange) { _ in model.objectWillChange.send() }
        .overlayPreferenceValue(TourAnchorKey.self) { anchors in
            TourOverlay(model: model, anchors: anchors)
        }
        .background(GeometryReader { g in
            Color.clear
                .onAppear { contentWidth = g.size.width }
                .onChange(of: g.size.width) { contentWidth = g.size.width }
        })
        .onDrop(of: [.fileURL], isTargeted: $dropTargeted) { providers, location in
            loadURLs(providers) { model.drop($0, on: sideAt(location.x), in: NSApp.keyWindow) }
            return true
        }
        .overlay {
            if dropTargeted {
                RoundedRectangle(cornerRadius: 8).strokeBorder(Theme.accent, lineWidth: 3).padding(4).allowsHitTesting(false)
            }
        }
        .foregroundStyle(Theme.text)
        .tint(Theme.accent)
        // The page's color runs up under the transparent title bar, so both are one surface.
        .background(Theme.background.ignoresSafeArea())
        .id(prefs.languageRevision)
        // Outside the part rebuilt when the language changes, so the confirmation of that
        // change stays on screen.
        .overlay { ToastOverlay() }
        // The explanation of the first note, under the toolbar (Bivio-05).
        .overlay(alignment: .topLeading) { NotesIntroCard(anchorX: model.saveButtonMidX) }
        .frame(minWidth: 640, minHeight: 360)
    }

    @ViewBuilder
    private var content: some View {
        switch model.state {
        case .empty:
            // A new window's first comparison: the start screen would flash, so nothing shows
            // until the result or the loading animation.
            if model.isLoading { Color.clear } else { EmptyComparisonView(model: model) }
        case .loading:
            LoadingView(model: model)
                .transition(.opacity)
        case .failed(let message):
            LoadFailureView(message: message) { model.reload() }
        case .partial(let left, let right):
            HStack(spacing: 0) {
                LoadedSideView(side: left) { model.reload() }
                Divider()
                LoadedSideView(side: right) { model.reload() }
            }
        case .text(let t):
            if t.left.lines.isEmpty && t.right.lines.isEmpty {
                Text(L("Both texts are empty")).foregroundStyle(Theme.secondaryText).frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if model.editMode == .free && model.fullDraft != nil {
                FullFileEditorView(model: model, comparison: t)
            } else {
                TextDiffView(model: model, comparison: t)
            }
        case .folder(let f):
            FolderDiffView(model: model, comparison: f, openPair: openPair)
        }
    }

    private var findBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").foregroundStyle(Theme.secondaryText)
            TextField(L("Find in both texts"), text: $model.findText)
                .textFieldStyle(.roundedBorder)
                .frame(maxWidth: 260)
                .focused($findFocused)
                .onChange(of: model.findText) { model.findCurrent = nil; model.updateFind() }
            Toggle(isOn: $model.findRegex) { Text(".*").font(.system(size: 11, weight: .semibold, design: .monospaced)) }
                .toggleStyle(FindOptionStyle())
                .tip(L("Regular expression"))
                .onChange(of: model.findRegex) { model.updateFind() }
            Toggle(isOn: $model.findCaseSensitive) { Text("Aa").font(.system(size: 11, weight: .semibold)) }
                .toggleStyle(FindOptionStyle())
                .tip(L("Match case"))
                .onChange(of: model.findCaseSensitive) { model.updateFind() }
            if model.editingUnlocked {
                TextField(model.findRegex ? L("Replace ($1 for groups)") : L("Replace"), text: $model.replaceText)
                    .textFieldStyle(.roundedBorder)
                    .focused($replaceFocused)
                    .frame(maxWidth: 200)
                Picker(L("Where to replace"), selection: $model.replaceTarget) {
                    ForEach(ReplaceTarget.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()
                .tip(L("Where to replace"))
                Button(L("Replace all")) { model.replaceAll() }
                    .disabled(model.findExpression == nil)
            }
            // A fixed place for the count, so the row doesn't move as it changes (owner's 1.8.0
            // notes, C): as wide as the longest of the two texts.
            ZStack(alignment: .leading) {
                Text(L("No results")).hidden()
                Text(LF("%d rows", 8888)).hidden()
                Text(model.findText.isEmpty ? "" : (model.findMatches.isEmpty ? L("No results") : LF("%d rows", model.findMatches.count)))
            }
            .font(.system(size: 11).monospacedDigit())
            .foregroundStyle(Theme.secondaryText)
            .lineLimit(1)
            .fixedSize()
            Button { model.findNext(backwards: true) } label: { Image(systemName: "chevron.up") }
                .tip(.findPrevious)
            Button { model.findNext() } label: { Image(systemName: "chevron.down") }
                .tip(.findNext)
            Spacer()
            Button(L("Done")) { model.closeFind() }
        }
        .buttonStyle(.app)
        .controlSize(.small)
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        // On the next turn, once the field is in the window: set while it is still being added,
        // the focus was lost, and the keys went to the document (the owner's 1.9.0 notes, 03).
        .onAppear { DispatchQueue.main.async { findFocused = true } }
        .onReceive(model.findFocusRequests) { DispatchQueue.main.async { findFocused = true } }
        // Return and Esc in these fields are KeyRouter's: it asks here which one has the keyboard.
        .onChange(of: findFocused) { model.findTyping = findFocused || replaceFocused }
        .onChange(of: replaceFocused) { model.findTyping = findFocused || replaceFocused }
        .onDisappear { model.findTyping = false }
    }
}

/// The search's option buttons (.* and Aa): on, they are filled with the accent color and the
/// label turns white, so their state reads at a glance (owner's 1.8.0 notes, C).
struct FindOptionStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle() } label: {
            configuration.label
                .foregroundStyle(configuration.isOn ? Color.white : Theme.text)
                .frame(minWidth: 26, minHeight: 20)
                .background(RoundedRectangle(cornerRadius: 5)
                    .fill(configuration.isOn ? Theme.accent : Color.clear))
                .overlay(RoundedRectangle(cornerRadius: 5)
                    .strokeBorder(configuration.isOn ? Theme.accent : Theme.outline, lineWidth: 1))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(configuration.isOn ? .isSelected : [])
    }
}

func loadURLs(_ providers: [NSItemProvider], completion: @escaping @MainActor ([URL]) -> Void) {
    let group = DispatchGroup()
    let box = Box<[Int: URL]>([:])
    for (i, provider) in providers.enumerated() {
        group.enter()
        _ = provider.loadObject(ofClass: URL.self) { url, _ in
            if let url { DispatchQueue.main.async { box.value[i] = url; group.leave() } } else { group.leave() }
        }
    }
    group.notify(queue: .main) {
        let urls = box.value.keys.sorted().compactMap { box.value[$0] }
        MainActor.assumeIsolated { completion(urls) }
    }
}

/// The agent chat's edge: a one-point line in a wider grip that resizes the chat when dragged,
/// with the column-resize pointer (the owner's 1.7.0 screen test).
struct ChatEdge: View {
    let onLeft: Bool
    /// The widest the chat may get, so the text keeps room.
    let maxWidth: CGFloat
    static let grip: CGFloat = 9
    @ObservedObject private var prefs = Prefs.shared
    @State private var startWidth: Double?

    var body: some View {
        Rectangle().fill(Theme.divider).frame(width: 1)
            .frame(width: Self.grip)
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .pointerStyle(.columnResize)
            .gesture(DragGesture(minimumDistance: 1, coordinateSpace: .global)
                .onChanged { drag in
                    let start = startWidth ?? prefs.chatWidth
                    startWidth = start
                    let wanted = start + Double(drag.translation.width) * (onLeft ? 1 : -1)
                    let top = min(AgentChat.widthRange.upperBound, max(AgentChat.widthRange.lowerBound, Double(maxWidth)))
                    prefs.chatWidth = min(max(wanted, AgentChat.widthRange.lowerBound), top).rounded()
                }
                .onEnded { _ in startWidth = nil })
            .accessibilityLabel(L("Chat width"))
    }
}

/// The two sides' names under the toolbar, with the swap button between them.
/// The path bar, told where the minimap is, so its swap button sits on the text's middle line.
struct PathBarSlot: View {
    @ObservedObject var model: ComparisonModel
    @ObservedObject var scrollable: Scrollable
    @ObservedObject var prefs = Prefs.shared

    var body: some View {
        // The minimap and its divider take 65 points on their side, but only while shown.
        let shown = model.textComparison != nil && prefs.minimapPosition != .hidden && scrollable.scrolls
        // A side chat takes its width (and its divider) on the side opposite the minimap.
        let chat = model.agentChat.isOpen ? AgentChat.sideWidth + 1 : 0
        let chatLeft = prefs.minimapPosition != .left
        PathBarView(model: model,
                    leadingInset: (shown && prefs.minimapPosition == .left ? 65 : 0) + (chatLeft ? chat : 0),
                    trailingInset: (shown && prefs.minimapPosition == .right ? 65 : 0) + (chatLeft ? 0 : chat),
                    chatHeaderOnLeft: chat > 0 ? chatLeft : nil)
    }
}

struct PathBarView: View {
    @ObservedObject var model: ComparisonModel
    /// Width the minimap takes on each side of the window, outside the text.
    var leadingInset: CGFloat = 0
    var trailingInset: CGFloat = 0
    /// With the chat at the side, its header sits in the bar above it (left or right side).
    var chatHeaderOnLeft: Bool? = nil
    /// The bar's own margin from the window's edges.
    static let margin: CGFloat = 10
    static let swapWidth: CGFloat = 22
    /// Where each side starts, from the left edge of its text column: A over column A, B over
    /// column B, the same distance in, wherever the minimap is.
    static let inset: CGFloat = 16

    var body: some View {
        GeometryReader { geo in
            // Positions in the bar's coordinates. The text's middle line is half the window
            // without the minimap, shifted by the minimap when it is on the left.
            let window = geo.size.width + 2 * Self.margin
            let columnA = leadingInset - Self.margin
            let columnBEnd = window - trailingInset - Self.margin
            let middle = (window - leadingInset - trailingInset) / 2 + leadingInset - Self.margin
            let aStart = max(0, columnA) + Self.inset
            HStack(spacing: 0) {
                Color.clear.frame(width: aStart)
                side(model.left, dirty: model.pending(.left), sideID: .left)
                    .frame(width: max(0, middle - Self.swapWidth / 2 - aStart - 6))
                Color.clear.frame(width: 6)
                swapButton
                Color.clear.frame(width: Self.inset - Self.swapWidth / 2)
                side(model.right, dirty: model.pending(.right), sideID: .right)
                    .frame(width: max(0, min(geo.size.width, columnBEnd) - middle - Self.inset - 6))
                Spacer(minLength: 0)
            }
            .frame(height: geo.size.height)
            .overlay(alignment: chatHeaderOnLeft == true ? .leading : .trailing) {
                if let onLeft = chatHeaderOnLeft {
                    HStack(spacing: 0) {
                        // The window's own line runs through here (ComparisonView).
                        if !onLeft { Color.clear.frame(width: 1) }
                        AgentChatHeader(chat: model.agentChat)
                        if onLeft { Color.clear.frame(width: 1) }
                    }
                    .frame(width: AgentChat.sideWidth + 1 - Self.margin)
                }
            }
        }
        .frame(height: 34)
        .background(Theme.barBackground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private var swapButton: some View {
        Button { model.swap() } label: {
            Image(systemName: "arrow.left.arrow.right.circle.fill")
                .font(.system(size: 16))
                .foregroundStyle(Theme.secondaryText)
        }
        .buttonStyle(.borderless)
        .hoverHighlight(cornerRadius: 10)
        .tip(.swapSides)
        .frame(width: Self.swapWidth)
        .disabled(model.left == nil || model.right == nil)
    }

    private func side(_ source: Source?, dirty: Bool, sideID: Side) -> some View {
        HStack(spacing: 6) {
            SideBadge(side: sideID, fontSize: 11, size: 18, behind: Theme.barBackground)
            if let source {
                if let url = source.url {
                    // Inside a .difform package the folder shown is the package, not its A or B.
                    let parent = PackageComparison.package(containing: url)?.lastPathComponent ?? url.deletingLastPathComponent().lastPathComponent
                    if !parent.isEmpty && parent != "/" {
                        // The folder: a double click opens it in the Finder.
                        HStack(spacing: 6) {
                            Image(systemName: "folder.fill").foregroundStyle(Theme.secondaryText).font(.system(size: 11))
                            Text(parent).foregroundStyle(Theme.secondaryText).lineLimit(1)
                        }
                        .contentShape(Rectangle())
                        .onTapGesture(count: 2) { NSWorkspace.shared.open(url.deletingLastPathComponent()) }
                        .contextMenu {
                            Button(L("Open")) { NSWorkspace.shared.open(url.deletingLastPathComponent()) }
                        }
                        .tip(url.deletingLastPathComponent().path)
                        Image(systemName: "chevron.right").font(.system(size: 9)).foregroundStyle(.tertiary)
                    }
                    // The file: a double click opens it in its usual app.
                    HStack(spacing: 6) {
                        Image(nsImage: NSWorkspace.shared.icon(forFile: url.path)).resizable().frame(width: 14, height: 14)
                        Text(url.lastPathComponent).lineLimit(1).truncationMode(.middle)
                    }
                    .contentShape(Rectangle())
                    .onTapGesture(count: 2) { NSWorkspace.shared.open(url) }
                    .contextMenu {
                        Button(L("Open")) { NSWorkspace.shared.open(url) }
                        Button(L("Add to a comparison in a new window")) { AppController.shared.openInNewWindow(left: url) }
                        Divider()
                        Button(L("Show in Finder")) { NSWorkspace.shared.activateFileViewerSelecting([url]) }
                    }
                    .tip(url.path)
                    if dirty {
                        UnsavedDot()
                        SaveSideButton(side: sideID) { model.save(in: NSApp.keyWindow, only: sideID) }
                    }
                } else {
                    Image(systemName: source.isPasted ? PasteSymbol.name : "doc.plaintext").foregroundStyle(Theme.secondaryText).font(.system(size: 11))
                    Text(source.title).lineLimit(1)
                    if dirty {
                        UnsavedDot()
                        SaveSideButton(side: sideID) { model.save(in: NSApp.keyWindow, only: sideID) }
                    }
                }
            }
            Spacer(minLength: 0)
            if let t = model.textComparison {
                FormatMenu(model: model, side: sideID, doc: sideID == .left ? t.left : t.right)
            }
        }
        .font(.system(size: 12))
        .frame(maxWidth: .infinity)
    }
}

/// The dot after a file's name while its text is not saved, as macOS marks an edited document
/// (the owner's 1.7.0 screen test).
struct UnsavedDot: View {
    var body: some View {
        Circle()
            .fill(Theme.accent)
            .frame(width: 7, height: 7)
            .padding(.horizontal, 2)
            .tip(L("Unsaved changes"))
            .accessibilityLabel(L("Unsaved changes"))
    }
}

/// Two drop areas shown until both sides are known.
struct EmptyComparisonView: View {
    @ObservedObject var model: ComparisonModel
    @State private var width: CGFloat = 0

    var body: some View {
        dropZones
            .padding(.horizontal, 38)
            .padding(.vertical, 24)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(GeometryReader { g in
                Color.clear
                    .onAppear { width = g.size.width }
                    .onChange(of: g.size.width) { width = g.size.width }
            })
            // Plain ⌘V uses the half under the pointer when no side was selected.
            .contentShape(Rectangle())
            .onContinuousHover { phase in
                switch phase {
                case .active(let p): model.hoveredSide = p.x < width / 2 ? .left : .right
                case .ended: model.hoveredSide = nil
                }
            }
    }

    private var dropZones: some View {
        HStack(spacing: 0) {
            DropPane(side: .left, model: model)
            VStack(spacing: 5) {
                Image(systemName: "arrow.right")
                Image(systemName: "arrow.left")
            }
            .font(.system(size: 19, weight: .medium))
            .foregroundStyle(Theme.startOutline)
            .frame(width: 40)
            .accessibilityHidden(true)
            DropPane(side: .right, model: model)
        }
        .onDisappear {
            model.selectedPasteSide = nil
            model.hoveredSide = nil
        }
    }
}

/// Accept the native drag, including all its file URLs. Asking a text provider
/// for a string first can turn a Finder selection into a single pasted text.
struct DropPane: NSViewRepresentable {
    let side: Side
    let model: ComparisonModel

    func makeNSView(context: Context) -> Host {
        let host = Host(rootView: DropZone(side: side, model: model))
        host.sizingOptions = []
        host.registerForDraggedTypes([.fileURL, .string])
        return host
    }

    func updateNSView(_ host: Host, context: Context) {
        if host.rootView.model !== model || host.rootView.side != side {
            host.rootView = DropZone(side: side, model: model)
        }
    }

    final class Host: NSHostingView<DropZone> {
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard let window = window as? ComparisonWindow else { return }
            if rootView.side == .left { window.leftDropRegion = self } else { window.rightDropRegion = self }
        }

        func contains(_ point: NSPoint) -> Bool {
            guard window != nil, !isHiddenOrHasHiddenAncestor else { return false }
            return NSBezierPath(roundedRect: bounds, xRadius: 44, yRadius: 44)
                .contains(convert(point, from: nil))
        }

        func select() { rootView.model.selectedPasteSide = rootView.side }

        override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
            rootView.targeted = true
            return .copy
        }

        override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation { .copy }

        override func draggingExited(_ sender: NSDraggingInfo?) { rootView.targeted = false }
        override func draggingEnded(_ sender: NSDraggingInfo) {
            if rootView.targeted { rootView.targeted = false }
        }

        override func prepareForDragOperation(_ sender: NSDraggingInfo) -> Bool {
            rootView.model.isStartScreen && sender.draggingPasteboard.availableType(from: [.fileURL, .string]) != nil
        }

        override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
            rootView.targeted = false
            return receive(sender.draggingPasteboard)
        }

        func receive(_ board: NSPasteboard) -> Bool {
            let model = rootView.model, side = rootView.side
            guard model.isStartScreen, let input = ComparisonInput(from: board) else { return false }
            switch input {
            case .files(let urls):
                model.drop(urls, on: side, in: window, onPane: true)
            case .text(let text):
                model.pasteText(text, origin: .side(side))
            }
            return true
        }
    }
}

/// One pane of the start screen: what to drop or choose, then, after a separator, the
/// Paste button and the paste field (the owner's 1.13.0 request). A side that holds something
/// shows it as a small sheet with the start of its text. Where the window is short the half
/// gives up first the separator, then the sheet (a 48-point icon instead) and the field.
struct DropZone: View {
    let side: Side
    @ObservedObject var model: ComparisonModel
    private var source: Source? { side == .left ? model.left : model.right }
    var targeted = false
    @State private var hovering = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 44)
        let selected = model.selectedPasteSide == side
        ViewThatFits(in: .vertical) {
            layout(.roomy)
            layout(.snug)
            layout(.tight)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(shape.fill(targeted || hovering ? Theme.startHover : Theme.startPane))
        .overlay {
            shape.strokeBorder(selected ? Theme.startSelection : Theme.startOutline,
                               style: StrokeStyle(lineWidth: selected ? 3 : 2, dash: [10, 7]))
                .allowsHitTesting(false)
        }
        .contentShape(shape)
        .onHover { hovering = $0 }
    }

    private enum Room { case roomy, snug, tight }

    @ViewBuilder
    private func layout(_ room: Room) -> some View {
        VStack(spacing: 0) {
            VStack(spacing: room == .tight ? 8 : 12) {
                SideBadge(side: side, fontSize: 22, size: 40, behind: Theme.startPane)
                if let source {
                    SidePreview(source: source, compact: room != .roomy) { [model, side] in model.clearSide(side) }
                } else {
                    Text(L("Drop a file or folder here")).font(.headline)
                    if room != .tight {
                        Text(L("Two files at once also work here or on the Dock icon.")).font(.subheadline).foregroundStyle(Theme.secondaryText).multilineTextAlignment(.center)
                    }
                }
                if room != .tight { chooseButton }
            }
            if room == .roomy {
                Theme.divider.frame(width: 160, height: 1).padding(.vertical, 20)
            } else {
                Color.clear.frame(height: room == .snug ? 16 : 10)
            }
            HStack(spacing: 10) {
                PasteSideButton(side: side) { select(); paste() }
                if room != .tight {
                    PasteTargetField(onPaste: paste, onSelect: select)
                } else {
                    chooseButton
                }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func select() { model.selectedPasteSide = side }

    private var chooseButton: some View {
        Button(L("Choose…")) {
            select()
            let panel = NSOpenPanel()
            panel.canChooseDirectories = true
            panel.allowsMultipleSelection = true
            if panel.runModal() == .OK {
                model.drop(panel.urls, on: side, in: NSApp.keyWindow, onPane: true)
            }
        }
        .buttonStyle(.app)
    }

    /// The Paste button and the paste field paste on this side, replacing what it has (with Undo).
    private func paste() {
        model.paste(from: .general, origin: .side(side), in: NSApp.keyWindow)
    }
}

/// Files dropped or chosen: text files and folders go on, anything else is left out with a
/// toast, each time.
@MainActor
enum SupportedFiles {
    static func filter(_ urls: [URL]) -> [URL] {
        let ok = urls.filter { !$0.isFileURL || TextLoader.isComparable($0) }
        if ok.count < urls.count {
            ToastCenter.shared.show(L("Only text files are supported."), symbol: "doc.text.magnifyingglass")
        }
        // Difform compares pairs: more than two items are refused with a notice, or cut to two
        // as Settings › General says.
        guard ok.count > 2 else { return ok }
        switch Prefs.shared.multiDrop {
        case .ignore:
            ToastCenter.shared.show(L("No files loaded.\nDrag only 1 or 2 files at a time."), symbol: "exclamationmark.triangle")
            return []
        case .firstTwo:
            return Prefs.shared.multiDropPick.pick(ok)
        }
    }
}

struct BottomBarView: View {
    @ObservedObject var model: ComparisonModel
    @ObservedObject var prefs = Prefs.shared

    var body: some View {
        HStack(spacing: 4) {
            if model.textComparison != nil {
                HStack(spacing: 4) {
                    toggle("space", .ignoreWhitespace, $prefs.ignoreWhitespace)
                    toggle("list.bullet.indent", .lineByLine, $prefs.lineByLine)
                        .tourArea(.lineByLine)
                    toggle("text.word.spacing", .wrapLines, $prefs.wrapLines)
                    toggle("rectangle.compress.vertical", .collapseUnchanged, $prefs.collapseUnchanged)
                    toggle("paragraphsign", .showInvisibles, $prefs.showInvisibles)
                }
                .tourArea(.toggles)
            }
            Spacer()
            if model.agentLive {
                HStack(spacing: 5) {
                    Image(systemName: "sparkles").foregroundStyle(Theme.accentText)
                    Text(L("An agent is at work: don't edit by hand.")).lineLimit(1)
                }
                .font(.system(size: 11, weight: .medium))
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Capsule().fill(Theme.agentBackground))
            } else if let activity = model.agentActivity {
                HStack(spacing: 5) {
                    Image(systemName: "sparkles").foregroundStyle(Theme.accentText)
                    Text("\(activity.author): \(activity.message)").lineLimit(1).truncationMode(.tail)
                }
                .font(.system(size: 11))
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Capsule().fill(Theme.agentBackground))
                .tip(activity.message)
            }
            Spacer()
            if model.fullDraft != nil {
                // Free editing has its own differences, as typed (the owner's 1.7.0 screen test).
                let s = model.fullSnapshot
                Text(s.differenceCount == 0 ? L("No differences") : (model.fullCurrent.map { LF("Difference %d of %d", $0 + 1, s.differenceCount) } ?? (s.differenceCount == 1 ? L("1 difference") : LF("%d differences", s.differenceCount))))
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.secondaryText)
                    .monospacedDigit()
                Button { model.goToFullDifference(forward: false) } label: { Image(systemName: "chevron.up") }
                    .buttonStyle(.hoverIcon)
                    .tip(.previousChange)
                    .disabled(s.differenceCount == 0)
                Button { model.goToFullDifference(forward: true) } label: { Image(systemName: "chevron.down") }
                    .buttonStyle(.hoverIcon)
                    .tip(.nextChange)
                    .disabled(s.differenceCount == 0)
                Divider().frame(height: 14).padding(.horizontal, 4)
                editorControls
            } else if model.editing != nil {
                editorControls
            } else if let t = model.textComparison {
                // From one note to the next, only when there are notes (Naviga-01).
                if !model.notes.isEmpty {
                    let order = model.notesInOrder
                    Text(model.currentNoteID.flatMap { order.firstIndex(of: $0) }.map { LF("Note %d of %d", $0 + 1, order.count) }
                         ?? (order.count == 1 ? L("1 note") : LF("%d notes", order.count)))
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.secondaryText)
                        .monospacedDigit()
                    Button { model.goToNote(forward: false) } label: { Image(systemName: "chevron.up") }
                        .buttonStyle(.hoverIcon)
                        .tip(.previousNote)
                    Button { model.goToNote(forward: true) } label: { Image(systemName: "chevron.down") }
                        .buttonStyle(.hoverIcon)
                        .tip(.nextNote)
                    Divider().frame(height: 14).padding(.horizontal, 4)
                }
                Text(t.changeCount == 0 ? L("No differences") : (model.currentChange.map { LF("Difference %d of %d", $0 + 1, t.changeCount) } ?? (t.changeCount == 1 ? L("1 difference") : LF("%d differences", t.changeCount))))
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.secondaryText)
                    .monospacedDigit()
                Button { model.previousChange() } label: { Image(systemName: "chevron.up") }
                    .buttonStyle(.hoverIcon)
                    .tip(.previousChange)
                    .disabled(t.changeCount == 0)
                Button { model.nextChange() } label: { Image(systemName: "chevron.down") }
                    .buttonStyle(.hoverIcon)
                    .tip(.nextChange)
                    .disabled(t.changeCount == 0)
            }
        }
        .padding(.horizontal, 10)
        .frame(height: 30)
        .background(Theme.barBackground)
    }

    /// While an editor is open: the keys, then Cancel and Apply (in the edited block's color).
    @ViewBuilder
    private var editorControls: some View {
        let tint: Color = {
            if let e = model.editing, let t = model.textComparison, e.rowIndex < t.rows.count, t.rows[e.rowIndex].kind != .equal {
                return Theme.line(t.rows[e.rowIndex].kind)
            }
            return Theme.accent
        }()
        HStack(spacing: 8) {
            Text(L("⌘⏎ to confirm, Esc to cancel."))
                .font(.system(size: 11))
                .foregroundStyle(Theme.secondaryText)
            Button(L("Cancel")) {
                if model.fullDraft != nil { model.cancelFullEditing() } else { model.cancelEditing() }
            }
            .buttonStyle(AppButtonStyle(compact: true))
            Button(L("Apply")) {
                if model.fullDraft != nil { model.finishFullEditing() } else { model.finishEditing(text: model.editingText) }
            }
            .buttonStyle(ProminentButtonStyle(tint: tint, compact: true))
        }
    }

    private func toggle(_ symbol: String, _ command: CommandID, _ binding: Binding<Bool>) -> some View {
        Button { binding.wrappedValue.toggle() } label: {
            Image(systemName: symbol)
                .frame(width: 22, height: 20)
                .foregroundStyle(binding.wrappedValue ? Theme.accentText : Theme.secondaryText)
                .background(RoundedRectangle(cornerRadius: 4).fill(binding.wrappedValue ? Theme.accent.opacity(0.2) : .clear))
        }
        .buttonStyle(.plain)
        .hoverHighlight()
        .tip(command)
        .accessibilityAddTraits(binding.wrappedValue ? .isSelected : [])
    }
}

/// The A / B badge. In the light theme the letter takes the color of the surface behind the
/// badge, so it reads as cut out of the green; in the dark theme it is drawn in the on-accent
/// color.
/// A supercircle (superellipse |x|^4 + |y|^4 = 1): between a circle and a square, with no
/// straight edge meeting a corner.
struct Supercircle: Shape {
    var exponent: Double = 4

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let a = rect.width / 2, b = rect.height / 2
        // Enough points that the corners of large, nearly square shapes stay smooth.
        let steps = exponent > 6 ? 720 : 160
        for i in 0...steps {
            let t = Double(i) / Double(steps) * 2 * .pi
            let c = cos(t), s = sin(t)
            let x = a * CGFloat(copysign(pow(abs(c), 2 / exponent), c))
            let y = b * CGFloat(copysign(pow(abs(s), 2 / exponent), s))
            let point = CGPoint(x: rect.midX + x, y: rect.midY + y)
            if i == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        path.closeSubpath()
        return path
    }
}

struct SideBadge: View {
    let side: Side
    let fontSize: CGFloat
    let size: CGFloat
    /// The surface the badge sits on.
    let behind: Color
    @Environment(\.colorScheme) private var colorScheme
    var body: some View {
        let letter = side.letter
        let shift = SideBadge.inkCenterShift(letter, size: fontSize)
        ZStack {
            Supercircle().fill(Theme.sideBadge(side))
            Text(letter)
                .font(.system(size: fontSize, weight: .bold))
                .foregroundStyle(colorScheme == .light ? behind : Theme.background)
                .offset(x: shift.width, y: shift.height)
        }
        .frame(width: size, height: size)
        .accessibilityElement()
        .accessibilityLabel(letter)
    }

    /// Text is centered by its advance width and line height, which leaves a letter's ink a
    /// little off center (an "A" sits to the right). This returns the shift that puts the
    /// horizontal center of the drawn glyph on the center of the badge.
    static func inkCenterShift(_ letter: String, size: CGFloat) -> CGSize {
        let font = NSFont.systemFont(ofSize: size, weight: .bold)
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: letter, attributes: [.font: font]))
        var ascent: CGFloat = 0, descent: CGFloat = 0, leading: CGFloat = 0
        let width = CGFloat(CTLineGetTypographicBounds(line, &ascent, &descent, &leading))
        let ink = CTLineGetImageBounds(line, nil)
        guard !ink.isNull, ink.width > 0 else { return .zero }
        // Only the horizontal shift: vertically SwiftUI's own centering measured within half a
        // pixel of the ink's center.
        _ = (ascent, descent, leading)
        // Optical correction: the B's stem puts its weight on the left, so centered by its ink
        // box it reads off to the left. Shifted by 4% of the type size, the B's ink weight sits
        // on the badge's center (measured: 0.2 px off on the large badge, 0.5 px on the small one).
        let optical: CGFloat = letter == "B" ? size * 0.04 : 0
        return CGSize(width: width / 2 - ink.midX + optical, height: 0)
    }
}

/// The encoding and line endings of one side, e.g. "UTF-8 · LF": a menu changes them (when
/// editing is allowed); the file is written that way when saved.
struct FormatMenu: View {
    @ObservedObject var model: ComparisonModel
    let side: Side
    let doc: TextDocument

    private func endingName(_ e: TextDocument.LineEnding) -> String {
        switch e {
        case .lf: return "LF"
        case .crlf: return "CRLF"
        case .cr: return "CR"
        case .mixed: return L("Mixed")
        case .none: return "LF"
        }
    }

    var body: some View {
        Menu {
            Section(L("Encoding")) {
                ForEach(ComparisonModel.encodings, id: \.self) { name in
                    Toggle(name, isOn: Binding(get: { doc.encodingName == name }, set: { if $0 { model.setFormat(side, encoding: name) } }))
                }
            }
            Section(L("Line endings")) {
                Toggle(L("LF (macOS, Linux)"), isOn: Binding(get: { doc.lineEnding == .lf || doc.lineEnding == .none }, set: { if $0 { model.setFormat(side, lineEnding: .lf) } }))
                Toggle(L("CRLF (Windows)"), isOn: Binding(get: { doc.lineEnding == .crlf }, set: { if $0 { model.setFormat(side, lineEnding: .crlf) } }))
                Toggle(L("CR (classic Mac)"), isOn: Binding(get: { doc.lineEnding == .cr }, set: { if $0 { model.setFormat(side, lineEnding: .cr) } }))
            }
        } label: {
            Text("\(doc.encodingName) · \(endingName(doc.lineEnding))")
                .font(.system(size: 11).monospacedDigit())
                .foregroundStyle(Theme.secondaryText)
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .tip(L("Encoding and line endings used when saving"))
    }
}

/// Why a comparison or a side couldn't be loaded, with the warning sign and Try again, which loads
/// it again (a file put back where it was comes back).
struct LoadFailureView: View {
    let message: String
    let retry: () -> Void

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: "exclamationmark.triangle").font(.system(size: 30)).foregroundStyle(Theme.secondaryText)
            Text(message).multilineTextAlignment(.center)
            Button(L("Try again"), action: retry).buttonStyle(.app)
        }
        .padding(30)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// One half of a comparison whose other file couldn't be loaded: the text, read-only, or the
/// reason this file is missing.
struct LoadedSideView: View {
    let side: LoadedSide
    let retry: () -> Void
    @ObservedObject private var prefs = Prefs.shared

    var body: some View {
        switch side {
        case .document(let document):
            PlainTextEditor(text: .constant(document.text), font: prefs.nsFont,
                            language: prefs.syntaxColors ? SyntaxLanguage.forFile(document.title) : nil,
                            caretAtEnd: false, takesFocus: false, editable: false,
                            onCommit: {}, onCancel: {})
                // The text starts under its name in the path bar (16 points in, with the editor's own 4).
                .padding(.leading, PathBarView.inset - 4)
                .padding(.top, 4)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .failed(let error):
            LoadFailureView(message: ComparisonModel.message(for: error), retry: retry)
        }
    }
}
