import AppKit
import DifformCore
import SwiftUI
import UniformTypeIdentifiers

@MainActor
final class AppController: NSObject, NSApplicationDelegate, NSMenuItemValidation {
    static let shared = AppController()

    private(set) var controllers: [ComparisonWindowController] = []
    private var openedSomething = false
    private var settingsWindow: NSWindow?
    var screenshotMode = false
    var launchedByAgent = false
    private var agentServer: AgentServer?
    private var agentIdle: Task<Void, Never>?
    private var activeAgentRequests = 0

    /// The separate, explicitly authorized test can exercise a cold start without opening
    /// the first window. It still uses the normal on-demand activation.
    static var withoutWindowsTest: Bool {
        let instance = Instance.current
        return (instance == "test" || instance?.hasPrefix("test-") == true)
            && ProcessInfo.processInfo.environment["DIFFORM_DEBUG_KEYS"] != nil
            && ProcessInfo.processInfo.environment["DIFFORM_TEST_WITHOUT_WINDOWS"] == "1"
    }

    private var agentDebugging: Bool {
        ProcessInfo.processInfo.environment["DIFFORM_DEBUG_KEYS"] != nil && !Self.withoutWindowsTest
    }
    /// The person has used this Difform, which the agent started (--launched-by-agent): it no
    /// longer quits on its own when the agent goes (AgentLoss).
    private var personUsedIt = false
    private var personWatch: Any?
    /// The quit, a while after the agent went, of a Difform the person never used.
    private var autoQuit: Task<Void, Never>?

    // MARK: Lifecycle

    func applicationWillFinishLaunching(_ notification: Notification) {
        NSAppleEventManager.shared().setEventHandler(self, andSelector: #selector(handleURLEvent(_:reply:)), forEventClass: AEEventClass(kInternetEventClass), andEventID: AEEventID(kAEGetURL))
        NSWindow.allowsAutomaticWindowTabbing = true
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        ReferenceComparison.securityScoped = Edition.isAppStore
        Prefs.shared.applyAppearance()
        MainMenu.install()
        KeyRouter.install()
        AutoFillItems.install()
        SelectionNoteMenu.shared.install()
        // Pasted texts left behind longer than a week go to the Trash (PastedStore).
        if !screenshotMode { PastedStore.shared.sweep() }
        if !screenshotMode && !Edition.isAppStore {
            // Opened by the person: its helpers may start it again later (AgentQuit).
            if !launchedByAgent { AgentAPI.setPersonQuit(false) }
            DistributedNotificationCenter.default().addObserver(self,
                selector: #selector(activateAgentConnection(_:)), name: AgentAPI.activationNotification,
                object: AgentAPI.activationObject(for: Instance.current),
                suspensionBehavior: .deliverImmediately)
            AgentAPI.registerRunningInstance()
            activateAgentConnection(nil)
            if launchedByAgent && agentServer == nil {
                // Older helpers can ask Launch Services to open a copy without an activation.
                // Do not leave an invisible copy waiting for a connection that was never requested.
                isTerminating = true
                NSApp.terminate(nil)
                return
            }
            claimFileTypes()
            if launchedByAgent { watchForThePerson() }
        }
        #if !APPSTORE
        Updater.shared.start(testInstance: screenshotMode || Instance.current != nil
                             || ProcessInfo.processInfo.environment["DIFFORM_DEBUG_KEYS"] != nil)
        #endif
        DispatchQueue.main.async { [self] in
            // Started by the agent connector (--launched-by-agent): no window of its own, so an agent
            // working out of sight leaves the screen as it was.
            guard !openedSomething && !screenshotMode && !launchedByAgent && !Self.withoutWindowsTest else { return }
            // The very first launch opens the two sample files and the short tour.
            if !AppDefaults.store.bool(forKey: "firstLaunchDone"), let samples = Self.copySamples() {
                AppDefaults.store.set(true, forKey: "firstLaunchDone")
                let c = openComparison(left: .file(samples.0), right: .file(samples.1))
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { c.model.tourStep = 0 }
            } else {
                newComparison(nil)
            }
        }
    }

    @objc private func activateAgentConnection(_ notification: Notification?) {
        guard !Edition.isAppStore, !screenshotMode else { return }
        let requested = AgentAPI.consumeActivation()
        guard requested || (notification == nil && agentDebugging) else { return }
        if agentServer == nil {
            agentServer = AgentServer()
            agentServer?.start()
        }
        scheduleAgentStop(after: 10)
    }

    func agentRequestBegan() {
        activeAgentRequests += 1
        agentIdle?.cancel()
    }

    func agentRequestEnded() {
        activeAgentRequests -= 1
        scheduleAgentStop()
    }

    private func scheduleAgentStop(after seconds: Int = 2) {
        agentIdle?.cancel()
        agentIdle = nil
        guard agentServer != nil, !agentDebugging, activeAgentRequests == 0,
              !AgentPresence.shared.agentConnected else { return }
        agentIdle = Task { [weak self] in
            try? await Task.sleep(for: .seconds(seconds))
            guard !Task.isCancelled, let self else { return }
            self.agentServer?.stop()
            self.agentServer = nil
            self.agentIdle = nil
        }
    }

    /// The first time this version runs, makes Difform the app that opens its own files (.dre and
    /// .difform), so a double click on one opens it here. Asked once: a later choice made in the
    /// Finder's Get Info is kept.
    private func claimFileTypes() {
        // A test instance leaves the Finder's choices to the user's copy.
        guard Instance.current == nil, !AppDefaults.store.bool(forKey: "fileTypesClaimed") else { return }
        AppDefaults.store.set(true, forKey: "fileTypesClaimed")
        let app = Bundle.main.bundleURL
        for id in ["com.roccobot.difform.reference", "com.roccobot.difform.package"] {
            guard let type = UTType(id) else { continue }
            NSWorkspace.shared.setDefaultApplication(at: app, toOpen: type) { _ in }
        }
    }

    /// Copies the sample files out of the app, as they ship, and returns the copies.
    static func copySamples() -> (URL, URL)? {
        guard let source = Bundle.main.resourceURL?.appendingPathComponent("Samples") else { return nil }
        return SampleFiles.refresh(from: source, into: samplesFolder)
    }

    /// Where the sample files are copied: they open from there and are never saved (SampleFiles).
    static var samplesFolder: URL { AgentAPI.supportDirectory.appendingPathComponent("Samples", isDirectory: true) }

    /// Help › Show the tour: on the frontmost comparison (the samples when none is open).
    @objc func showTour(_ sender: Any?) {
        if let c = controllers.first(where: { $0.window?.isKeyWindow ?? false }) ?? controllers.first, c.model.textComparison != nil {
            c.model.tourStep = 0
        } else if let samples = Self.copySamples() {
            let c = openComparison(left: .file(samples.0), right: .file(samples.1))
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { c.model.tourStep = 0 }
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        // The person opens Difform again: it stays, and its helpers may start it again.
        if !Edition.isAppStore { AgentAPI.setPersonQuit(false) }
        personActed()
        if background != nil { leaveBackground(); return true }
        if !flag { newComparison(nil) }
        return true
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    /// True while quitting, so closing windows doesn't turn them into the start screen.
    private(set) var isTerminating = false

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        // Edits and notes not saved are asked about, a window at a time, as when it closes.
        let unsaved = controllers.filter { $0.model.hasPendingEdits || $0.model.notesUnsaved }
        if !unsaved.isEmpty, background != nil { comeForward() }
        guard unsaved.contains(where: { $0.model.notesUnsaved }) else {
            for c in unsaved {
                c.window?.makeKeyAndOrderFront(nil)
                if let w = c.window, !c.confirmDiscard(w) { return .terminateCancel }
            }
            return quits() ? .terminateNow : .terminateCancel
        }
        // The question about the notes is a sheet, whose answer comes later.
        DispatchQueue.main.async { [weak self] in
            self?.confirmQuitting(unsaved[...]) { confirmed in
                sender.reply(toApplicationShouldTerminate: confirmed && (self?.quits() ?? true))
            }
        }
        return .terminateLater
    }

    private func confirmQuitting(_ waiting: ArraySlice<ComparisonWindowController>, done: @escaping (Bool) -> Void) {
        guard let c = waiting.first else { done(true); return }
        let next: (Bool) -> Void = { [weak self] confirmed in
            guard confirmed, let self else { done(false); return }
            self.confirmQuitting(waiting.dropFirst(), done: done)
        }
        guard let window = c.window else { next(true); return }
        window.makeKeyAndOrderFront(nil)
        if c.model.notesUnsaved { c.confirmNotes(window, done: next) } else { next(c.confirmDiscard(window)) }
    }

    /// Nothing is left to ask: Difform quits, unless an agent has work going, which it may finish in
    /// the background (AgentQuit, card Cesoie).
    private func quits() -> Bool {
        if !Edition.isAppStore, !screenshotMode, background == nil, AgentQuit.onQuit(agentWork) == .finishInBackground {
            finishInBackground()
            return false
        }
        isTerminating = true
        return true
    }

    func applicationWillTerminate(_ notification: Notification) {
        agentIdle?.cancel()
        agentServer?.stop()
        if !Edition.isAppStore && !screenshotMode {
            DistributedNotificationCenter.default().removeObserver(self)
            AgentAPI.unregisterRunningInstance()
        }
        for c in controllers { c.model.close() }
        // Its helpers don't start it again on their own (AgentQuit).
        if !Edition.isAppStore && !screenshotMode { AgentAPI.setPersonQuit(true) }
    }

    // MARK: An agent's work after the person quits (AgentQuit, card Cesoie)

    /// While Difform finishes an agent's work after the person quit: since when, and when it
    /// asked the person whether the agent may go on.
    private struct Background {
        var since = Date()
        var askedAt: Date?
        var timer: Timer?
        var question: NSAlert?
    }
    private var background: Background?

    var agentWork: AgentQuit.Work {
        AgentQuit.Work(hiddenComparisons: AgentPresence.shared.hiddenIDs.count,
                       headless: AgentPresence.shared.mode == .headless,
                       chatActive: controllers.contains { $0.model.agentChat.isOpen },
                       connected: AgentPresence.shared.agentConnected)
    }

    /// The person's windows and the Dock icon go away; the agent goes on, with the menu bar icon,
    /// whose menu also quits at once.
    private func finishInBackground() {
        NSApp.hide(nil)
        NSApp.setActivationPolicy(.accessory)
        var state = Background()
        state.timer = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { _ in
            MainActor.assumeIsolated { AppController.shared.checkBackground() }
        }
        background = state
        AgentPresence.shared.finishingAfterQuit = true
    }

    private func checkBackground() {
        guard let state = background else { return }
        switch AgentQuit.check(agentWork, since: state.since, askedAt: state.askedAt, now: Date()) {
        case .keepGoing: break
        case .quit: quitNow()
        case .askPerson: askToGoOn()
        }
    }

    /// The Dock icon comes back and bounces, and a window asks whether the agent may go on. It is
    /// not modal: the agent's calls keep running while the question waits.
    private func askToGoOn() {
        guard background != nil, background?.askedAt == nil else { return }
        background?.askedAt = Date()
        NSApp.setActivationPolicy(.regular)
        let alert = NSAlert()
        let minutes = Int(AgentQuit.grace / 60)
        alert.messageText = LF("Let the agent work for another %d minutes?", minutes)
        alert.informativeText = LF("You quit Difform %d minutes ago, and the agent in the chat hasn't finished. If you quit now, its work stops.", minutes)
        alert.addButton(withTitle: L("Let it go on"))
        alert.addButton(withTitle: L("Quit Difform"))
        alert.buttons[0].target = self
        alert.buttons[0].action = #selector(letAgentGoOn(_:))
        alert.buttons[1].target = self
        alert.buttons[1].action = #selector(quitFromBackground(_:))
        alert.layout()
        background?.question = alert
        alert.window.center()
        alert.window.orderFrontRegardless()
        NSApp.requestUserAttention(.criticalRequest)
    }

    @objc private func letAgentGoOn(_ sender: Any?) {
        background?.question?.window.orderOut(nil)
        background?.question = nil
        background?.askedAt = nil
        background?.since = Date()
        NSApp.hide(nil)
        NSApp.setActivationPolicy(.accessory)
    }

    @objc func quitFromBackground(_ sender: Any?) { quitNow() }

    /// The time is up, the agent is done, or the person chose to quit.
    private func quitNow() {
        background?.timer?.invalidate()
        background?.question?.window.orderOut(nil)
        isTerminating = true
        NSApp.terminate(nil)
    }

    /// Before a question about unsaved edits: Difform comes back on the screen.
    private func comeForward() {
        NSApp.setActivationPolicy(.regular)
        NSApp.unhide(nil)
        NSApp.requestUserAttention(.criticalRequest)
    }

    /// The person opens Difform again, or brings an agent's comparison forward from the menu bar
    /// icon: Difform stays, as it was before they quit.
    func personReturned() {
        personActed()
        leaveBackground()
    }

    /// Back from finishing an agent's work after the person quit: the person returned, or asked
    /// the agent for Difform (start_session).
    func leaveBackground() {
        guard let state = background else { return }
        state.timer?.invalidate()
        state.question?.window.orderOut(nil)
        background = nil
        AgentPresence.shared.finishingAfterQuit = false
        NSApp.setActivationPolicy(.regular)
        NSApp.unhide(nil)
        NSApp.activate()
    }

    // MARK: When the agent goes (AgentLease, AgentLoss)

    /// A Difform the agent started: the first key, click or scroll of the person in it means
    /// they use it (an agent drives it through its connector, not with events).
    private func watchForThePerson() {
        personWatch = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .leftMouseDown, .rightMouseDown, .otherMouseDown, .scrollWheel]) { event in
            MainActor.assumeIsolated {
                if !SessionChooser.owns(event.window) { AppController.shared.personActed() }
            }
            return event
        }
    }

    /// The person uses Difform: it stays when the agent goes.
    func personActed() {
        autoQuit?.cancel()
        autoQuit = nil
        guard !personUsedIt else { return }
        personUsedIt = true
        if let personWatch { NSEvent.removeMonitor(personWatch) }
        personWatch = nil
    }

    /// An agent is connected again: a quit on its own waiting for its going is off.
    func agentArrived() {
        autoQuit?.cancel()
        autoQuit = nil
    }

    /// The last agent is gone (AgentPresence). `announce` is true when it left something on the
    /// screen (the chat, hidden comparisons), which just went back to normal.
    func agentLeft(announce: Bool) {
        scheduleAgentStop()
        if AgentLoss.quitsOnItsOwn(launchedByAgent: launchedByAgent, personUsedIt: personUsedIt, finishingAfterQuit: background != nil) {
            ToastCenter.shared.show(LF("The agent disconnected. Difform will quit in %d seconds.", Int(AgentLoss.quitDelay)),
                                    symbol: "power", seconds: 6)
            autoQuit?.cancel()
            autoQuit = Task { [weak self] in
                try? await Task.sleep(for: .seconds(AgentLoss.quitDelay))
                guard !Task.isCancelled else { return }
                self?.quitNow()
            }
            return
        }
        if announce { ToastCenter.shared.show(L("The agent disconnected."), symbol: AgentPresence.symbol, seconds: 4) }
        // Finishing the agent's work after the person quit: there is none left, so it quits now.
        checkBackground()
    }

    /// Files dropped on the Dock icon, opened from the Finder or with `open -a Difform a b`.
    func application(_ application: NSApplication, open urls: [URL]) {
        openedSomething = true
        personActed()
        // Saved comparisons open on their own; the other files are paired as before.
        let saved = urls.filter(Self.isSavedComparison)
        for url in saved { _ = openSaved(url) }
        let fileURLs = SupportedFiles.filter(urls.filter { $0.isFileURL && !saved.contains($0) })
        let schemeURLs = urls.filter { $0.scheme == "difform" }
        schemeURLs.forEach(handleSchemeURL)
        guard !fileURLs.isEmpty else { return }
        // A window still waiting for its second file takes a single file dropped on the Dock
        // icon, and the two are then placed by the A and B choice in Settings.
        if fileURLs.count == 1, let waiting = controllers.last(where: { ($0.model.left == nil) != ($0.model.right == nil) }),
           let first = waiting.model.left?.url ?? waiting.model.right?.url {
            let (a, b) = Prefs.shared.abAssignment.arrange(first, fileURLs[0])
            waiting.model.setSides(left: .file(a), right: .file(b))
            waiting.window?.makeKeyAndOrderFront(nil)
            return
        }
        // Two files dropped together are placed by that choice too; a single one goes into A.
        var i = 0
        while i < fileURLs.count {
            if i + 1 < fileURLs.count {
                let (a, b) = Prefs.shared.abAssignment.arrange(fileURLs[i], fileURLs[i + 1])
                openComparison(left: .file(a), right: .file(b))
            } else {
                openComparison(left: .file(fileURLs[i]), right: nil)
            }
            i += 2
        }
    }

    /// Opens a saved comparison (.dif or .difform). A .dif whose file can't be found asks what to
    /// do. Returns the window, or nil when nothing was opened.
    @discardableResult
    /// A saved comparison (.dre or .difform), which always opens as a comparison, never as a file
    /// or a folder to compare (Bivio-11).
    static func isSavedComparison(_ url: URL) -> Bool { SavedComparisonFile.isSaved(url) }

    /// Saved comparisons dropped on a comparison window (Bivio-11): the first goes into that window
    /// when both its sides are empty, the others into new windows or panels, as Settings says.
    func openSaved(_ urls: [URL], droppedOn model: ComparisonModel) {
        let here = controllers.first { $0.model === model }
        var target = model.left == nil && model.right == nil ? here : nil
        for url in urls {
            let host = Prefs.shared.preferTabs ? here?.window : nil
            if let c = openSaved(url, into: target, tabbedWith: target == nil ? host : nil) {
                c.window?.makeKeyAndOrderFront(nil)
            }
            target = nil
        }
    }

    func openSaved(_ url: URL, interactive: Bool = true, activate: Bool = true, visible: Bool = true, byAgent: Bool = false,
                   into target: ComparisonWindowController? = nil, tabbedWith host: NSWindow? = nil) -> ComparisonWindowController? {
        do {
            if url.pathExtension.lowercased() == PackageComparison.fileExtension {
                let contents = try PackageComparison.open(url)
                let c = openComparison(left: .file(contents.left), right: .file(contents.right), label: url.deletingPathExtension().lastPathComponent,
                                       activate: activate, tabbedWith: host, visible: visible, byAgent: byAgent, into: target)
                c.model.notes = PackageComparison.notes(url).map(AgentNote.init)
                c.model.markNotesSaved()
                return c
            }
            var sides = try ReferenceComparison.read(url)
            for isLeft in [true, false] {
                guard case .missing(let name, _) = isLeft ? sides.left : sides.right else { continue }
                guard interactive else { throw AgentError(LF("Can't find file %@ (%@).", isLeft ? "A" : "B", name)) }
                let alert = NSAlert()
                alert.messageText = LF("Can't find file %@ (%@)", isLeft ? "A" : "B", name)
                alert.informativeText = L("If it was deleted, you can try to recover it, choose a new file or delete this save.")
                alert.addButton(withTitle: L("Choose a new file…"))
                alert.addButton(withTitle: L("Cancel"))
                alert.addButton(withTitle: L("Delete this save"))
                switch alert.runModal() {
                case .alertFirstButtonReturn:
                    let panel = NSOpenPanel()
                    panel.message = LF("Choose the new file %@", isLeft ? "A" : "B")
                    guard panel.runModal() == .OK, let chosen = panel.url else { return nil }
                    try ReferenceComparison.replace(side: isLeft, with: chosen, in: url)
                    sides = try ReferenceComparison.read(url)
                case .alertThirdButtonReturn:
                    try FileManager.default.trashItem(at: url, resultingItemURL: nil)
                    ToastCenter.shared.show(LF("%@ moved to the Trash", url.lastPathComponent), symbol: "trash")
                    return nil
                default:
                    return nil
                }
            }
            guard case .found(let a) = sides.left, case .found(let b) = sides.right else { return nil }
            let c = openComparison(left: .file(a), right: .file(b), label: url.deletingPathExtension().lastPathComponent,
                                   activate: activate, tabbedWith: host, visible: visible, byAgent: byAgent, into: target)
            // A .dre saved by an older version may have notes: they come back, but as not saved,
            // because only a package keeps them now (Dre-01), so closing offers one.
            c.model.notes = ReferenceComparison.notes(url).map(AgentNote.init)
            c.model.savedReference = url
            return c
        } catch {
            if interactive {
                let alert = NSAlert(error: error)
                alert.runModal()
            }
            return nil
        }
    }

    @objc func handleURLEvent(_ event: NSAppleEventDescriptor, reply: NSAppleEventDescriptor) {
        guard let string = event.paramDescriptor(forKeyword: keyDirectObject)?.stringValue, let url = URL(string: string) else { return }
        openedSomething = true
        personActed()
        handleSchemeURL(url)
    }

    /// difform://compare?a=/path&b=/path&label=Text
    private func handleSchemeURL(_ url: URL) {
        guard let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems else { return }
        let a = items.first { $0.name == "a" }?.value
        let b = items.first { $0.name == "b" }?.value
        let label = items.first { $0.name == "label" }?.value
        openComparison(left: a.map { .file(URL(fileURLWithPath: $0)) }, right: b.map { .file(URL(fileURLWithPath: $0)) }, label: label)
    }

    // MARK: Windows

    @discardableResult
    /// `visible` false keeps the window off the screen: an agent's comparison out of sight
    /// (AgentPresence), which never takes the person's empty window.
    func openComparison(left: Source?, right: Source?, label: String? = nil, activate: Bool = true, tabbedWith: NSWindow? = nil, visible: Bool = true, byAgent: Bool = false,
                        into target: ComparisonWindowController? = nil) -> ComparisonWindowController {
        openedSomething = true
        // A given window with both sides empty takes the comparison (a saved one dropped on it).
        if let target, target.model.left == nil, target.model.right == nil {
            target.model.label = label
            target.model.setSides(left: left, right: right)
            return target
        }
        // Reuse an untouched empty window instead of piling up windows.
        if visible, let empty = controllers.first(where: { $0.model.left == nil && $0.model.right == nil && $0.model.notes.isEmpty }), tabbedWith == nil {
            empty.model.label = label
            empty.model.setSides(left: left, right: right)
            if activate { empty.window?.makeKeyAndOrderFront(nil); NSApp.activate() }
            return empty
        }
        let model = ComparisonModel(left: left, right: right, label: label)
        let controller = ComparisonWindowController(model: model)
        controllers.append(controller)
        if !visible {
            controller.window?.centerOnCurrentScreen()
            return controller
        }
        if let host = tabbedWith ?? (Prefs.shared.preferTabs ? NSApp.keyWindow : nil), let window = controller.window, host.tabbingIdentifier == window.tabbingIdentifier {
            host.addTabbedWindow(window, ordered: .above)
        } else if let window = controller.window {
            place(window)
        }
        if activate {
            controller.showWindow(nil)
            NSApp.activate()
        } else {
            controller.window?.orderFrontRegardless()
        }
        if !byAgent { suggestPanelsIfNeeded(controller.window) }
        return controller
    }

    /// Bivio-15: once the panels are on, the comparison windows on the screen become panels of the
    /// first one opened, in the order they were opened (an agent's comparisons out of sight stay
    /// where they are).
    func gatherIntoPanels() {
        // Panels of other groups are windows too, just not in front: all of them are taken.
        let windows = controllers.filter { !AgentPresence.shared.isHidden($0.model.id) }.compactMap(\.window)
        guard var last = windows.first else { return }
        for window in windows {
            window.tabbingMode = .preferred
            if window !== windows[0] {
                last.addTabbedWindow(window, ordered: .above)
                last = window
            }
        }
        windows[0].makeKeyAndOrderFront(nil)
    }

    /// The comparison windows on the screen, a group of panels counting once.
    private var windowsOnScreen: [NSWindow] {
        controllers.compactMap(\.window).filter { w in
            w.isVisible && (w.tabGroup?.selectedWindow ?? w) === w
        }
    }

    /// Bivio-04: at the eighth comparison window the person opens, once, the suggestion to turn on
    /// the panels; Yes turns on the option, so the next comparisons open as panels.
    private func suggestPanelsIfNeeded(_ window: NSWindow?) {
        let asked = AppDefaults.store.bool(forKey: "panelsSuggested")
        guard let window, PanelsSuggestion.shouldAsk(openWindows: windowsOnScreen.count, panelsOn: Prefs.shared.preferTabs, alreadyAsked: asked)
        else { return }
        // A moment after the window is on the screen: a sheet begun while it is still being shown
        // never appears. Asked counts only once the sheet is up.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak window] in
            guard let window, window.isVisible, window.attachedSheet == nil,
                  !AppDefaults.store.bool(forKey: "panelsSuggested") else { return }
            AppDefaults.store.set(true, forKey: "panelsSuggested")
            let alert = NSAlert()
            alert.messageText = L("Turn on panels?")
            alert.informativeText = L("They let you keep several comparisons open at the same time without lots of windows scattered across the screen.")
            alert.addButton(withTitle: L("Yes"))
            alert.addButton(withTitle: L("Not now"))
            alert.beginSheetModal(for: window) { response in
                if response == .alertFirstButtonReturn {
                    Prefs.shared.preferTabs = true
                    self.gatherIntoPanels()
                }
            }
        }
    }

    /// A new comparison window in the middle of the screen, one step down and to the right for
    /// each comparison window already on the screen (a group of panels counts once): Bivio-03.
    private func place(_ window: NSWindow) {
        window.centerOnCurrentScreen(cascade: windowsOnScreen.filter { $0 !== window }.count)
    }

    func windowClosed(_ controller: ComparisonWindowController) {
        controllers.removeAll { $0 === controller }
        ComparisonSwitcher.shared.forget(controller.model.id)
        AgentPresence.shared.forget(controller.model.id)
        // The chat is one for every window: it ends with the last window.
        let chat = AgentChat.shared
        if chat.isOpen, controllers.isEmpty { chat.close(byPerson: false) }
    }

    func controller(id: String?) -> ComparisonWindowController? {
        if let id { return controllers.first { $0.model.id == id } }
        if let key = NSApp.keyWindow, let c = controllers.first(where: { $0.window === key }) { return c }
        return controllers.last
    }

    // MARK: Menu actions

    /// A new window with one file on side A and side B waiting for the second one.
    func openInNewWindow(left url: URL) {
        let model = ComparisonModel(left: .file(url), right: nil)
        let controller = ComparisonWindowController(model: model)
        controllers.append(controller)
        if let last = controllers.dropLast().last?.window, let window = controller.window {
            window.setFrameTopLeftPoint(window.cascadeTopLeft(from: NSPoint(x: last.frame.minX, y: last.frame.maxY)))
        }
        controller.showWindow(nil)
        NSApp.activate()
        suggestPanelsIfNeeded(controller.window)
    }

    /// ⌘N and ⌘T: a new comparison, in a new panel of the window in front when the panels are on
    /// (Bivio-18), else in a new window.
    @objc func newComparison(_ sender: Any?) {
        let model = ComparisonModel()
        let controller = ComparisonWindowController(model: model)
        controllers.append(controller)
        if Prefs.shared.preferTabs, let host = NSApp.keyWindow, let window = controller.window,
           host.windowController is ComparisonWindowController, host.tabbingIdentifier == window.tabbingIdentifier {
            host.addTabbedWindow(window, ordered: .above)
        } else if let window = controller.window {
            place(window)
        }
        controller.showWindow(nil)
        NSApp.activate()
        suggestPanelsIfNeeded(controller.window)
    }

    @objc func openDocument(_ sender: Any?) {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = true
        panel.message = L("Choose two files or two folders to compare.")
        guard panel.runModal() == .OK else { return }
        application(NSApp, open: panel.urls)
    }

    private let settingsToolbar = SettingsToolbar()

    private func installSettingsToolbar(in window: NSWindow) {
        let toolbar = NSToolbar(identifier: "DifformSettingsToolbar")
        toolbar.delegate = settingsToolbar
        toolbar.displayMode = .iconOnly
        toolbar.centeredItemIdentifiers = [SettingsToolbar.tabsID]
        window.toolbar = toolbar
    }

    /// File › Close the tab / Close the window (⌘W): the tab when the window has several,
    /// otherwise the window (Settings and the About panel too).
    @objc func closeCurrent(_ sender: Any?) {
        (NSApp.keyWindow ?? NSApp.mainWindow)?.performClose(sender)
    }

    /// File › Close the window (⇧⌘W), shown while the window has tabs: closes all of them.
    @objc func closeWholeWindow(_ sender: Any?) {
        guard let window = NSApp.keyWindow ?? NSApp.mainWindow else { return }
        for tab in window.tabbedWindows ?? [window] { tab.performClose(sender) }
    }

    private var keyWindowHasTabs: Bool {
        ((NSApp.keyWindow ?? NSApp.mainWindow)?.tabbedWindows?.count ?? 0) > 1
    }

    /// File › Load test files: the two sample files of the tour, in the empty window or, when a
    /// comparison is open, in a new tab or window.
    @objc func loadTestFiles(_ sender: Any?) {
        guard let samples = Self.copySamples() else { NSSound.beep(); return }
        _ = openComparison(left: .file(samples.0), right: .file(samples.1))
    }

    /// Settings › General › Check associations: whether Difform opens .dre and .difform files,
    /// and if not, offers to make it so.
    func checkFileAssociations() {
        let app = Bundle.main.bundleURL.standardizedFileURL
        var others: [(String, String)] = []
        for (id, ext) in [("com.roccobot.difform.reference", ReferenceComparison.fileExtension), ("com.roccobot.difform.package", PackageComparison.fileExtension)] {
            guard let type = UTType(id) else { continue }
            let handler = NSWorkspace.shared.urlForApplication(toOpen: type)?.standardizedFileURL
            if handler != app {
                let name = handler.map { FileManager.default.displayName(atPath: $0.path) } ?? L("no app")
                others.append((ext, name))
            }
        }
        let alert = NSAlert()
        if others.isEmpty {
            alert.messageText = L("Difform opens .dre and .difform files.")
            alert.addButton(withTitle: L("OK"))
            alert.runModal()
            return
        }
        alert.messageText = L("Some saved comparisons don't open in Difform.")
        alert.informativeText = others.map { LF(".%@ files open with %@.", $0.0, $0.1) }.joined(separator: "\n")
        alert.addButton(withTitle: L("Use Difform"))
        alert.addButton(withTitle: L("Cancel"))
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        for id in ["com.roccobot.difform.reference", "com.roccobot.difform.package"] {
            guard let type = UTType(id) else { continue }
            NSWorkspace.shared.setDefaultApplication(at: Bundle.main.bundleURL, toOpen: type) { _ in }
        }
        ToastCenter.shared.show(L("Difform now opens .dre and .difform files"), symbol: "checkmark")
    }

    /// Difform › About Difform: the information panel (also in Settings › Info).
    @objc func showAbout(_ sender: Any?) { AboutWindow.show() }

    @objc func showSettings(_ sender: Any?) {
        makeSettingsWindowIfNeeded()
        if settingsWindow?.isVisible == false && !screenshotMode { settingsWindow?.centerOnCurrentScreen() }
        if screenshotMode {
            settingsWindow?.orderFrontRegardless()
        } else {
            settingsWindow?.makeKeyAndOrderFront(nil)
            NSApp.activate()
        }
    }

    /// The settings on a tab, for the agent's screenshot: on the screen, or, out of sight, made
    /// and drawn without showing it.
    func settingsWindowForAgent(tab: String, onScreen: Bool) -> NSWindow? {
        SettingsState.shared.tab = tab
        if onScreen { showSettings(nil) } else { makeSettingsWindowIfNeeded() }
        return settingsWindow
    }

    private func makeSettingsWindowIfNeeded() {
        if settingsWindow == nil {
            // The page starts below the toolbar: running it under the glass made the bar light up
            // on hover and flash at every change of tab.
            let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 720, height: 560),
                                  styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
            window.title = L("Settings")
            window.titleVisibility = .hidden
            window.toolbarStyle = .unified
            window.contentViewController = NSHostingController(rootView: SettingsView())
            installSettingsToolbar(in: window)
            window.setContentSize(NSSize(width: 720, height: 560))
            // In the screenshot mode, the App Store's 1280 by 800 points, title bar included, like the
            // comparison's window.
            if screenshotMode { window.setFrame(NSRect(x: 80, y: 80, width: 1280, height: 800), display: true) }
            window.isReleasedWhenClosed = false
            window.centerOnCurrentScreen()
            settingsWindow = window
        }
    }

    /// For checks: the settings window, when open.
    var settingsWindowForChecks: NSWindow? { settingsWindow }

    @objc func setSideBySide(_ sender: Any?) { Prefs.shared.viewMode = .blocks }
    @objc func setUnified(_ sender: Any?) { Prefs.shared.viewMode = .unified }
    @objc func toggleIgnoreWhitespace(_ sender: Any?) { Prefs.shared.ignoreWhitespace.toggle() }
    @objc func toggleLineByLine(_ sender: Any?) { Prefs.shared.lineByLine.toggle() }
    @objc func toggleWrapLines(_ sender: Any?) { Prefs.shared.wrapLines.toggle() }
    @objc func toggleCollapseUnchanged(_ sender: Any?) { Prefs.shared.collapseUnchanged.toggle() }
    @objc func toggleInvisibles(_ sender: Any?) { Prefs.shared.showInvisibles.toggle() }
    @objc func biggerText(_ sender: Any?) { Prefs.shared.biggerText() }
    @objc func smallerText(_ sender: Any?) { Prefs.shared.smallerText() }
    @objc func toggleWrapAround(_ sender: Any?) { Prefs.shared.wrapAround.toggle() }

    /// ⇧⌘T: light, dark, then the system's, with a short confirmation in the window.
    @objc func cycleTheme(_ sender: Any?) {
        // Two states. A fixed theme switches to the other one. Following macOS switches to the
        // theme opposite to the one macOS shows, and the next press goes back to following it
        // (unless the theme was changed elsewhere in between).
        let p = Prefs.shared
        let d = AppDefaults.store
        let returnKey = "themeToggleReturnsToSystemFrom"
        switch p.appearance {
        case .system:
            let systemIsDark = NSApp.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            p.appearance = systemIsDark ? .light : .dark
            d.set(p.appearance.rawValue, forKey: returnKey)
        case .light, .dark:
            if d.string(forKey: returnKey) == p.appearance.rawValue {
                p.appearance = .system
            } else {
                p.appearance = p.appearance == .light ? .dark : .light
            }
            d.removeObject(forKey: returnKey)
        }
        let (text, symbol): (String, String)
        switch p.appearance {
        case .light: (text, symbol) = (L("Light theme"), "sun.max")
        case .dark: (text, symbol) = (L("Dark theme"), "moon")
        case .system: (text, symbol) = (L("macOS theme"), "circle.lefthalf.filled")
        }
        ToastCenter.shared.show(text, symbol: symbol)
    }

    /// ⇧⌘L: English and the language of macOS in turn, with a short confirmation in the new
    /// language. Any language added later is reached the same way.
    @objc func switchLanguage(_ sender: Any?) {
        let p = Prefs.shared
        p.language = p.language == .en ? .system : .en
        languageChanged()
        let text: String
        if p.language == .en {
            text = L("Language: English")
        } else {
            let code = Localization.code
            let name = Locale(identifier: code).localizedString(forLanguageCode: code) ?? code
            text = LF("macOS language (%@)", name)
        }
        // After the windows have rebuilt their texts in the new language.
        DispatchQueue.main.async { ToastCenter.shared.show(text, symbol: "character.bubble") }
    }

    /// Rebuilds the texts that AppKit keeps (menus, titles, toolbars, settings).
    func languageChanged() {
        MainMenu.install()
        for c in controllers { c.languageChanged() }
        if let window = settingsWindow {
            window.title = L("Settings")
            window.contentViewController = NSHostingController(rootView: SettingsView())
            installSettingsToolbar(in: window)
        }
    }

    @objc func installCommandLineTool(_ sender: Any?) {
        let result = Integration.installCommandLineTool()
        let alert = NSAlert()
        switch result {
        case .success(let path):
            alert.messageText = L("The difform command is installed")
            alert.informativeText = LF("It is in %@. In Terminal, 'difform a.txt b.txt' opens the two files here. Use 'Set up Git' to make Difform the tool of 'git difftool'.", path)
            alert.addButton(withTitle: L("Set up Git"))
            alert.addButton(withTitle: L("Done"))
            if alert.runModal() == .alertFirstButtonReturn { configureGit(nil) }
        case .failure(let error):
            alert.messageText = L("The difform command could not be installed")
            alert.informativeText = error.localizedDescription
            alert.runModal()
        }
    }

    @objc func configureGit(_ sender: Any?) {
        let alert = NSAlert()
        switch Integration.configureGit() {
        case .success:
            alert.messageText = L("Git is set up")
            alert.informativeText = L("'git difftool' and 'git difftool -d' now open their comparisons in Difform.")
        case .failure(let error):
            alert.messageText = L("Git could not be set up")
            alert.informativeText = error.localizedDescription
        }
        alert.runModal()
    }

    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        if menuItem.action == #selector(closeCurrent(_:)) {
            menuItem.title = keyWindowHasTabs ? L("Close the tab") : L("Close the window")
            return NSApp.keyWindow ?? NSApp.mainWindow != nil
        }
        if menuItem.action == #selector(closeWholeWindow(_:)) {
            menuItem.isHidden = !keyWindowHasTabs
            return keyWindowHasTabs
        }
        #if !APPSTORE
        if menuItem.action == #selector(checkForUpdates(_:)) { return Updater.shared.canCheckForUpdates }
        #endif
        let p = Prefs.shared
        switch menuItem.action {
        case #selector(setSideBySide(_:)): menuItem.state = p.viewMode == .blocks ? .on : .off
        case #selector(setUnified(_:)): menuItem.state = p.viewMode == .unified ? .on : .off
        case #selector(toggleIgnoreWhitespace(_:)): menuItem.state = p.ignoreWhitespace ? .on : .off
        case #selector(toggleLineByLine(_:)): menuItem.state = p.lineByLine ? .on : .off
        case #selector(toggleWrapLines(_:)): menuItem.state = p.wrapLines ? .on : .off
        case #selector(toggleCollapseUnchanged(_:)): menuItem.state = p.collapseUnchanged ? .on : .off
        case #selector(toggleInvisibles(_:)): menuItem.state = p.showInvisibles ? .on : .off
        case #selector(toggleWrapAround(_:)): menuItem.state = p.wrapAround ? .on : .off
        default: break
        }
        return true
    }
}
