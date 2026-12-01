import AppKit
import SwiftUI
import DifformCore

/// Bivio-04: holding ⌥ and pressing ⇥ shows every open comparison, windows and panels alike, as
/// a card with a picture of the window and its title, over the window in front dimmed; ⇥ and ⇧⇥
/// move, letting ⌥ go opens the chosen one, Esc closes the grid, a click opens a card at once.
/// The comparisons an agent keeps out of sight are left out. The order and the stepping are in
/// DifformCore (SwitcherCycle, RecentOrder).
/// Author: Rocco Casadei, a.k.a. Roccobot
@MainActor
final class ComparisonSwitcher: ObservableObject {
    static let shared = ComparisonSwitcher()

    struct Entry: Identifiable {
        let id: String
        let title: String
        let picture: NSImage?
        weak var controller: ComparisonWindowController?
    }

    @Published private(set) var entries: [Entry] = []
    @Published private(set) var chosen = 0
    private var cycle: SwitcherCycle?
    private var recent = RecentOrder()
    private var panel: NSPanel?
    private var flagsMonitor: Any?
    private var resignObserver: Any?

    var isShowing: Bool { panel != nil }

    /// A comparison came in front.
    func touch(_ id: String) { recent.touch(id) }
    func forget(_ id: String) { recent.forget(id) }

    /// ⌥⇥ or ⌥⇧⇥: opens the grid, or moves in it. False with fewer than two comparisons.
    func press(backward: Bool) -> Bool {
        if cycle != nil {
            cycle?.step(backward: backward)
            chosen = cycle?.index ?? 0
            return true
        }
        let open = AppController.shared.controllers.filter { c in
            c.window != nil && !AgentPresence.shared.isHidden(c.model.id)
        }
        let order = recent.sorted(open.map(\.model.id))
        let byID = Dictionary(open.map { ($0.model.id, $0) }, uniquingKeysWith: { a, _ in a })
        let list = order.compactMap { byID[$0] }
        guard let next = SwitcherCycle(count: list.count, backward: backward) else { return false }
        cycle = next
        chosen = next.index
        entries = list.map { c in
            Entry(id: c.model.id, title: c.window?.title ?? "", picture: Self.picture(of: c.window), controller: c)
        }
        show(over: NSApp.keyWindow ?? list.first?.window)
        return true
    }

    /// ⌥ let go: the chosen comparison comes in front.
    func commit() { open(chosen) }

    func open(_ index: Int) {
        let target = entries.indices.contains(index) ? entries[index].controller : nil
        close()
        guard let window = target?.window else { return }
        window.makeKeyAndOrderFront(nil)
        NSApp.activate()
    }

    func close() {
        panel?.orderOut(nil)
        panel = nil
        cycle = nil
        entries = []
        if let flagsMonitor { NSEvent.removeMonitor(flagsMonitor) }
        flagsMonitor = nil
        if let resignObserver { NotificationCenter.default.removeObserver(resignObserver) }
        resignObserver = nil
    }

    private func show(over window: NSWindow?) {
        guard let screen = window?.screen ?? NSScreen.main else { return }
        let size = SwitcherGrid.size(count: entries.count)
        var frame = window?.frame ?? screen.visibleFrame
        let grid = NSRect(x: frame.midX - size.width / 2, y: frame.midY - size.height / 2, width: size.width, height: size.height)
        frame = frame.union(grid).intersection(screen.visibleFrame)
        let panel = NSPanel(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .floating
        // The panel never becomes key (the keys stay with the comparison), so it asks for the
        // pointer's moves itself, or its cards would never know they are under it (Bivio-14).
        panel.acceptsMouseMovedEvents = true
        panel.isReleasedWhenClosed = false
        panel.contentView = NSHostingView(rootView: SwitcherGrid(switcher: self))
        panel.orderFrontRegardless()
        self.panel = panel
        flagsMonitor = NSEvent.addLocalMonitorForEvents(matching: .flagsChanged) { [weak self] event in
            if !event.modifierFlags.contains(.option) { self?.commit() }
            return event
        }
        resignObserver = NotificationCenter.default.addObserver(forName: NSApplication.didResignActiveNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.close() }
        }
    }

    /// The window's content as drawn, also when it is a panel not in front.
    private static func picture(of window: NSWindow?) -> NSImage? {
        guard let view = window?.contentView, view.bounds.width > 0,
              let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return nil }
        view.cacheDisplay(in: view.bounds, to: rep)
        let image = NSImage(size: view.bounds.size)
        image.addRepresentation(rep)
        return image
    }
}

/// The grid as in the approved preview: cards on a material box, the chosen one with the accent
/// border, the keys under it.
private struct SwitcherGrid: View {
    @ObservedObject var switcher: ComparisonSwitcher
    /// The card under the pointer: a click opens it, so it shows it can be clicked (Bivio-14).
    @State private var hovered: String?

    static let card: CGFloat = 196
    static let gap: CGFloat = 14
    static let cardHeight: CGFloat = 130

    static func size(count: Int) -> CGSize {
        let columns = SwitcherCycle.columns(count: count)
        let rows = (count + columns - 1) / columns
        return CGSize(width: CGFloat(columns) * card + CGFloat(columns - 1) * gap + 40,
                      height: CGFloat(rows) * cardHeight + CGFloat(rows - 1) * gap + 70)
    }

    var body: some View {
        let columns = SwitcherCycle.columns(count: switcher.entries.count)
        ZStack {
            Color.black.opacity(0.35)
            VStack(spacing: Self.gap) {
                ScrollView {
                    LazyVGrid(columns: Array(repeating: GridItem(.fixed(Self.card), spacing: Self.gap), count: columns), spacing: Self.gap) {
                        ForEach(Array(switcher.entries.enumerated()), id: \.element.id) { i, entry in
                            card(entry, on: i == switcher.chosen, hover: hovered == entry.id)
                                .onHover { inside in hovered = inside ? entry.id : (hovered == entry.id ? nil : hovered) }
                                .onTapGesture { switcher.open(i) }
                        }
                    }
                }
                .scrollIndicators(.never)
                .frame(maxHeight: Self.size(count: switcher.entries.count).height - 70)
                .fixedSize(horizontal: true, vertical: false)
                Text(L("⌥⇥ next · ⌥⇧⇥ back · let go of ⌥ to open"))
                    .font(.system(size: 11.5)).foregroundStyle(Theme.secondaryText)
            }
            .padding(20)
            .background(RoundedRectangle(cornerRadius: 18).fill(.regularMaterial))
            .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(Theme.divider))
            .padding(12)
        }
        .ignoresSafeArea()
    }

    private func card(_ entry: ComparisonSwitcher.Entry, on: Bool, hover: Bool) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Group {
                if let picture = entry.picture {
                    Image(nsImage: picture).resizable().interpolation(.high).aspectRatio(contentMode: .fit)
                } else {
                    Color.clear
                }
            }
            .frame(width: Self.card - 16, height: 92)
            .background(RoundedRectangle(cornerRadius: 6).fill(Theme.surface))
            .clipShape(RoundedRectangle(cornerRadius: 6))
            Text(entry.title).font(.system(size: 11, weight: on ? .semibold : .regular)).foregroundStyle(Theme.text)
                .lineLimit(1).truncationMode(.middle)
        }
        .padding(8)
        .frame(width: Self.card)
        .background(RoundedRectangle(cornerRadius: 10).fill(on ? Theme.accentSoft : hover ? Theme.accentSoft.opacity(0.55) : Color.clear))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(on ? Theme.accent : hover ? Theme.accent.opacity(0.45) : Color.clear, lineWidth: on ? 2 : 1.5))
        .animation(.easeOut(duration: 0.12), value: hover)
        .contentShape(Rectangle())
        .accessibilityLabel(entry.title)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}
