import AppKit
import Combine
import DifformCore
import SwiftUI

/// How the connected agent works (AgentWorkMode, set by its set_agent_mode tool) and what shows
/// it: the comparisons it keeps off the screen, the menu bar icon while it works out of sight,
/// whose menu lists them and brings one forward (then the agent goes on live, the owner's choice
/// Mostra-01), and the mark in the person's own windows (Avviso-03). Full version only: the App
/// Store edition has no agent connector.
/// Author: Rocco Casadei, a.k.a. Roccobot
@MainActor
final class AgentPresence: NSObject, ObservableObject, NSMenuDelegate {
    static let shared = AgentPresence()

    @Published private(set) var mode: AgentWorkMode = .visible
    /// The agent's comparisons kept off the screen, by id.
    @Published private(set) var hiddenIDs: [String] = []
    private var statusItem: NSStatusItem?
    /// The person quit and Difform finishes the agent's work (AgentQuit): the icon stays, and its
    /// menu also quits at once.
    var finishingAfterQuit = false {
        didSet {
            refreshIndicator()
            if finishingAfterQuit, !oldValue { showQuitNotice() } else if !finishingAfterQuit { closeQuitNotice() }
        }
    }
    /// The balloon that points at the icon when the person quits and the agent goes on (owner's
    /// 1.8.0 screen test, 02): the same notice the icon's menu shows.
    private var quitPopover: NSPopover?

    private func showQuitNotice() {
        // A new status item has no place in the menu bar yet: the balloon waits for it.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in self?.presentQuitNotice() }
    }

    private func presentQuitNotice() {
        guard finishingAfterQuit, quitPopover == nil, let button = statusItem?.button, button.window != nil else { return }
        let popover = NSPopover()
        popover.behavior = .applicationDefined
        popover.contentViewController = NSHostingController(rootView: QuitNotice().padding(10))
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        quitPopover = popover
        DispatchQueue.main.asyncAfter(deadline: .now() + 12) { [weak self, weak popover] in
            if let popover, self?.quitPopover === popover { self?.closeQuitNotice() }
        }
    }

    private func closeQuitNotice() {
        quitPopover?.close()
        quitPopover = nil
    }

    // MARK: Whether an agent is connected (AgentLease, the owner's 1.9.0 notes, C)

    private var lease = AgentLease()
    private var leaseTimer: Timer?
    /// An agent was connected at the last check: its going away is still to be handled.
    private var hadAgent = false

    /// An agent is connected (its connector's lease is alive).
    var agentConnected: Bool { lease.connected }

    func hasConnector(_ helper: String) -> Bool {
        lease.contains(helper)
    }

    /// A call reached the app (AgentServer): its connector is alive.
    /// `arrived`: when the call reached the server, before it waited for the main thread.
    func heard(helper: String?, agent: String?, at arrived: Date) {
        lease.heard(helper: helper, agent: agent, at: arrived)
        if leaseTimer == nil, lease.connected {
            // Checked every two seconds, so a silent connector is noticed soon after AgentLease.timeout.
            leaseTimer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { _ in
                MainActor.assumeIsolated { AgentPresence.shared.refreshConnection() }
            }
        }
        refreshConnection()
    }

    /// The connector said goodbye (end of its input, or a signal).
    func goodbye(helper: String) {
        lease.goodbye(helper)
        refreshConnection()
    }

    private func refreshConnection() {
        lease.expire(at: Date())
        if agentConnected {
            if !hadAgent { hadAgent = true; AppController.shared.agentArrived() }
        } else {
            leaseTimer?.invalidate()
            leaseTimer = nil
            if hadAgent {
                hadAgent = false
                agentLost()
            }
        }
    }

    /// The last agent is gone: what it left goes back to the person (owner's choice of t226u). The
    /// chat closes, the mode is normal again and hidden comparisons come on the screen.
    private func agentLost() {
        let chat = AgentChat.shared
        let leftSomething = chat.isOpen || mode != .visible || !hiddenIDs.isEmpty
        if chat.isOpen { chat.close(byPerson: false) }
        if mode != .visible || !hiddenIDs.isEmpty { set(.visible) }
        AppController.shared.controllers.forEach { $0.model.agentLive = false }
        AppController.shared.agentLeft(announce: leftSomething)
    }

    func set(_ mode: AgentWorkMode) {
        self.mode = mode
        for id in mode.windowsToShow(hidden: hiddenIDs) { bringOnScreen(id, front: false) }
        if mode != .headless { hiddenIDs.removeAll() }
        refreshIndicator()
    }

    /// A comparison the agent opened out of sight.
    func keepHidden(_ controller: ComparisonWindowController) {
        controller.window?.isExcludedFromWindowsMenu = true
        hiddenIDs.append(controller.model.id)
        refreshIndicator()
    }

    func isHidden(_ id: String) -> Bool { hiddenIDs.contains(id) }

    /// A comparison closed: it leaves the icon's menu.
    func forget(_ id: String) {
        hiddenIDs.removeAll { $0 == id }
        refreshIndicator()
    }

    /// From the icon's menu or the windows' mark: the comparison comes forward and the agent goes
    /// on live, in front of the person.
    @objc func showComparison(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? String else { return }
        hiddenIDs.removeAll { $0 == id }
        AppController.shared.personReturned()
        bringOnScreen(id, front: true)
        set(.live)
    }

    @objc func showAll(_ sender: Any?) {
        AppController.shared.personReturned()
        let first = hiddenIDs.first
        set(.live)
        if let first { bringOnScreen(first, front: true) }
    }

    private func bringOnScreen(_ id: String, front: Bool) {
        guard let controller = AppController.shared.controllers.first(where: { $0.model.id == id }), let window = controller.window else { return }
        window.isExcludedFromWindowsMenu = false
        if !window.isVisible { window.centerOnCurrentScreen() }
        if front {
            NSApp.activate()
            window.makeKeyAndOrderFront(nil)
        } else {
            window.orderFront(nil)
        }
    }

    private func refreshIndicator() {
        guard mode.showsIndicator || finishingAfterQuit else {
            if let item = statusItem { NSStatusBar.system.removeStatusItem(item) }
            statusItem = nil
            return
        }
        if statusItem == nil {
            let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
            item.button?.image = Self.menuBarImage
            item.button?.toolTip = L("An agent is using Difform out of sight")
            let menu = NSMenu()
            menu.delegate = self
            item.menu = menu
            statusItem = item
        }
    }

    /// The menu, built each time it opens: what the agent has open off the screen.
    func menuNeedsUpdate(_ menu: NSMenu) {
        closeQuitNotice()
        menu.removeAllItems()
        let head = NSMenuItem(title: L("An agent is using Difform out of sight"), action: nil, keyEquivalent: "")
        head.isEnabled = false
        menu.addItem(head)
        let controllers = AppController.shared.controllers.filter { hiddenIDs.contains($0.model.id) }
        if !controllers.isEmpty {
            menu.addItem(.separator())
            for c in controllers {
                let item = NSMenuItem(title: c.model.title, action: #selector(showComparison(_:)), keyEquivalent: "")
                item.target = self
                item.representedObject = c.model.id
                menu.addItem(item)
            }
            menu.addItem(.separator())
            let all = NSMenuItem(title: L("Show and watch live"), action: #selector(showAll(_:)), keyEquivalent: "")
            all.target = self
            menu.addItem(all)
        }
        if finishingAfterQuit {
            menu.addItem(.separator())
            let note = NSMenuItem()
            let host = NSHostingView(rootView: QuitNotice().padding(.horizontal, 12).padding(.vertical, 4))
            host.frame.size = host.fittingSize
            note.view = host
            menu.addItem(note)
            let quit = NSMenuItem(title: L("Quit Difform now"), action: #selector(AppController.quitFromBackground(_:)), keyEquivalent: "")
            quit.target = AppController.shared
            menu.addItem(quit)
        }
    }

    /// The notice of the wait after quitting, in a tinted box: in the balloon and in the icon's menu.
    struct QuitNotice: View {
        var body: some View {
            Text(LF("Difform will quit once the agent finishes its current work (within %d minutes at most).", Int(AgentQuit.grace / 60)))
                .font(.system(size: 13))
                .fixedSize(horizontal: false, vertical: true)
                .frame(width: 290, alignment: .leading)
                .padding(.horizontal, 14).padding(.vertical, 11)
                .background(RoundedRectangle(cornerRadius: 9).fill(Color.accentColor.opacity(0.16)))
        }
    }

    /// The icon of the windows' mark.
    static let symbol = "sparkles"

    /// The menu bar icon: Difform's glyph as one solid shape (Resources/MenuBarIcon.pdf, drawn by
    /// Tools/MakeMenuBarIcon.swift), a template image that macOS tints like the other icons there.
    /// Without the bundle (swift run), the windows' mark stands in.
    static var menuBarImage: NSImage? {
        let image = Bundle.main.url(forResource: "MenuBarIcon", withExtension: "pdf").flatMap(NSImage.init(contentsOf:))
            ?? NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
        image?.isTemplate = true
        image?.accessibilityDescription = L("An agent is using Difform out of sight")
        return image
    }
}
