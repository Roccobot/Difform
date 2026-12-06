import AppKit
import DifformCore
import SwiftUI

/// The window an agent shows when it opens Difform (Bivio, 1.5.0): the person chooses which copy
/// of Difform it works in, how it works, and whether the chat is in the window. The last choice is
/// already selected (Ricordare-01), so Return is enough when nothing changes.
/// Author: Rocco Casadei, a.k.a. Roccobot
struct AgentSessionChooserView: View {
    let agentName: String
    @Binding var choice: AgentSessionChoice
    /// Whether Difform can start a new conversation with this agent; when not, the option is
    /// there but off, with the reason (the owner's choice of 2026-12-06).
    var newConversation: InteractiveAgent.Availability = .available(.claudeCode)
    var onCancel: () -> Void = {}
    var onStart: () -> Void = {}

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 14) {
                IconIntroFrame.icon.frame(width: 52, height: 52)
                VStack(alignment: .leading, spacing: 3) {
                    Text(LF("%@ wants to use Difform", agentName))
                        .font(.system(size: 17, weight: .semibold)).foregroundStyle(Theme.text)
                    Text(L("Choose where and how it works."))
                        .font(.system(size: 13)).foregroundStyle(Theme.secondaryText)
                }
            }

            section(L("Copy of Difform")) {
                HStack(spacing: 10) {
                    card(symbol: "macwindow", title: L("This copy"),
                         text: L("It works on the windows and comparisons you already have open."),
                         selected: choice.copy == .same) { choice.copy = .same }
                    card(symbol: "macwindow.on.rectangle", title: L("A separate copy"),
                         text: L("A second Difform with your settings: what it does there doesn't change yours."),
                         selected: choice.copy == .separate) { choice.copy = .separate }
                }
                .fixedSize(horizontal: false, vertical: true)
            }

            section(L("Mode")) {
                HStack(spacing: 10) {
                    card(symbol: "macwindow.and.cursorarrow", title: L("Normal"),
                         text: L("Its windows open like yours."),
                         selected: choice.mode == .visible) { choice.mode = .visible }
                    card(symbol: "eye", title: L("Live"),
                         text: L("The window comes to the front, with a notice in the bottom bar."),
                         selected: choice.mode == .live) { choice.mode = .live }
                    card(symbol: "eye.slash", title: L("Out of sight"),
                         text: L("It works off the screen; Difform's icon in the menu bar shows it is at work."),
                         selected: choice.mode == .headless) { choice.mode = .headless }
                }
                .fixedSize(horizontal: false, vertical: true)
            }

            section(L("Chat")) {
                VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(L("Integrated chat")).font(.system(size: 13, weight: .medium)).foregroundStyle(Theme.text)
                        Text(Self.keepingLastWords(choice.chatAvailable
                             ? L("Talk with the agent in the integrated chat panel.")
                             : L("Not available out of sight: the chat needs a window visible on the screen.")))
                            .font(.system(size: 12)).foregroundStyle(Theme.secondaryText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 12)
                    Toggle("", isOn: Binding(get: { choice.effective.chat }, set: { choice.chat = $0 }))
                        .toggleStyle(.switch).labelsHidden()
                        .disabled(!choice.chatAvailable)
                }
                if choice.effective.chat {
                    ConversationPicker(selection: $choice.conversation, newEnabled: newConversationKind != nil)
                        .frame(maxWidth: .infinity)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(Self.keepingLastWords(conversationText))
                        .font(.system(size: 12)).foregroundStyle(Theme.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                }
                .padding(12)
                .background(RoundedRectangle(cornerRadius: 10).fill(Theme.surface))
                .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Theme.divider, lineWidth: 1))
                .opacity(choice.chatAvailable ? 1 : 0.6)
            }

            HStack(spacing: 10) {
                Spacer()
                Button(L("Cancel"), action: onCancel).keyboardShortcut(.cancelAction)
                Button(L("Start"), action: onStart).keyboardShortcut(.defaultAction).buttonStyle(.borderedProminent)
            }
        }
        .padding(22)
        .frame(width: 600)
        .background(Theme.background)
    }

    private var newConversationKind: InteractiveAgentKind? {
        if case .available(let kind) = newConversation { return kind }
        return nil
    }

    /// What the chosen conversation means, and why a new one can't start when it can't.
    private var conversationText: String {
        switch (choice.conversation, newConversation) {
        case (.new, .available(let kind)):
            return LF("Difform starts a new %@ session, connected to the chat.", kind.displayName)
        case (_, .unavailable(let reason)):
            return L("In the chat you answer the agent you're already talking to.") + " " + reason
        default:
            return L("In the chat you answer the agent you're already talking to.")
        }
    }

    /// The last two words held together, so no line is a lone word (the house rule on paragraphs
    /// of an interface): the text's last space becomes a non-breaking one.
    static func keepingLastWords(_ text: String) -> String {
        guard let space = text.lastIndex(of: " ") else { return text }
        return text.replacingCharacters(in: space...space, with: "\u{00A0}")
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.system(size: 12, weight: .semibold)).foregroundStyle(Theme.secondaryText)
            content()
        }
    }

    /// One option: a symbol, a name and what it means, the chosen one outlined in the accent.
    private func card(symbol: String, title: String, text: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 6) {
                Image(systemName: symbol).font(.system(size: 18)).foregroundStyle(selected ? Theme.accentText : Theme.secondaryText)
                    .frame(height: 22)
                Text(title).font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.text)
                Text(Self.keepingLastWords(text)).font(.system(size: 11.5)).foregroundStyle(Theme.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(12)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(RoundedRectangle(cornerRadius: 10).fill(selected ? Theme.accentSoft : Theme.surface))
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(selected ? Theme.accent : Theme.divider, lineWidth: selected ? 2 : 1))
            .contentShape(RoundedRectangle(cornerRadius: 10))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// The two conversations, as macOS draws a segmented control, with 'New conversation' off when
/// Difform can't start the agent (SwiftUI's segmented picker can't turn off one segment).
private struct ConversationPicker: NSViewRepresentable {
    @Binding var selection: AgentSessionChoice.Conversation
    let newEnabled: Bool

    func makeNSView(context: Context) -> NSSegmentedControl {
        let control = NSSegmentedControl(labels: [L("Continue this conversation"), L("New conversation")],
                                         trackingMode: .selectOne, target: context.coordinator,
                                         action: #selector(Coordinator.changed(_:)))
        control.segmentDistribution = .fillEqually
        return control
    }

    func updateNSView(_ control: NSSegmentedControl, context: Context) {
        context.coordinator.selection = $selection
        control.setEnabled(newEnabled, forSegment: 1)
        control.selectedSegment = selection == .new && newEnabled ? 1 : 0
    }

    func makeCoordinator() -> Coordinator { Coordinator(selection: $selection) }

    @MainActor
    final class Coordinator: NSObject {
        var selection: Binding<AgentSessionChoice.Conversation>
        init(selection: Binding<AgentSessionChoice.Conversation>) { self.selection = selection }
        @objc func changed(_ sender: NSSegmentedControl) {
            selection.wrappedValue = sender.selectedSegment == 1 ? .new : .current
        }
    }
}

/// `--chooser-preview <folder>`: draws the chooser window in both themes and both languages, and
/// once with Out of sight chosen, to look at it outside the app (the prototype of Bivio).
@MainActor
enum ChooserPreview {
    /// What the preview shows for an agent: Claude Code on, Codex as not installed (whatever this
    /// Mac has), the others as Difform finds them.
    private static func availability(of agent: String) -> InteractiveAgent.Availability {
        switch agent {
        case "Claude Code": .available(.claudeCode)
        case "Codex": .unavailable(reason: LF("%@ is not installed on this Mac.", "Codex"))
        default: InteractiveAgent.availability(for: agent)
        }
    }

    static func write(to folder: URL) {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let cases: [(String, NSAppearance.Name, String, AgentSessionChoice)] = [
            ("it-chiaro", .aqua, "it", AgentSessionChoice()),
            ("it-scuro", .darkAqua, "it", AgentSessionChoice()),
            ("en-light", .aqua, "en", AgentSessionChoice()),
            ("en-dark", .darkAqua, "en", AgentSessionChoice()),
            ("it-chiaro-senza-finestre", .aqua, "it", AgentSessionChoice(copy: .separate, mode: .headless, chat: true)),
            ("it-scuro-chat", .darkAqua, "it", AgentSessionChoice(copy: .same, mode: .visible, chat: true)),
            ("it-chiaro-chat-nuova", .aqua, "it", AgentSessionChoice(copy: .same, mode: .live, chat: true, conversation: .new)),
            ("en-light-chat", .aqua, "en", AgentSessionChoice(copy: .same, mode: .live, chat: true)),
        ]
        // The 'New conversation' option off: an agent that is not installed, and one Difform can't start.
        let off: [(String, String)] = [("en-light-chat-codex-missing", "Codex"), ("it-chiaro-chat-grok", "Grok")]
        let all = cases.map { ($0, $1, $2, $3, "Claude Code") }
            + off.map { ($0.0, NSAppearance.Name.aqua, $0.0.hasPrefix("it") ? "it" : "en", AgentSessionChoice(copy: .same, mode: .live, chat: true), $0.1) }
        for (name, appearance, language, choice, agent) in all {
            Localization.use(language)
            let view = AgentSessionChooserView(agentName: agent, choice: .constant(choice), newConversation: Self.availability(of: agent))
            let window = NSWindow(contentRect: .zero, styleMask: [.titled, .closable, .fullSizeContentView], backing: .buffered, defer: false)
            window.titlebarAppearsTransparent = true
            window.titleVisibility = .hidden
            window.appearance = NSAppearance(named: appearance)
            let host = NSHostingView(rootView: view)
            window.contentView = host
            window.setContentSize(host.fittingSize)
            _ = Screenshot.write(window, to: folder.appendingPathComponent("\(name).png"))
        }
    }
}

/// The chooser window on the screen, waiting for the person: start_session's side of Bivio.
@MainActor
final class SessionChooser: NSObject, ObservableObject, NSWindowDelegate {
    @Published var choice: AgentSessionChoice
    private var window: NSWindow?
    private var continuation: CheckedContinuation<AgentSessionChoice?, Never>?
    private static var current: SessionChooser?
    private static let key = "agentSessionChoice"

    /// The last choice, selected again next time (Ricordare-01).
    static var lastChoice: AgentSessionChoice {
        get { AppDefaults.store.data(forKey: key).flatMap { try? JSONDecoder().decode(AgentSessionChoice.self, from: $0) } ?? AgentSessionChoice() }
        set { AppDefaults.store.set(try? JSONEncoder().encode(newValue), forKey: key) }
    }

    private let newConversation: InteractiveAgent.Availability

    private init(choice: AgentSessionChoice, newConversation: InteractiveAgent.Availability) {
        self.choice = choice
        self.newConversation = newConversation
    }

    /// Whether a window is the chooser on the screen: choosing how the agent works is not using
    /// Difform yet (AgentLoss).
    static func owns(_ window: NSWindow?) -> Bool { window != nil && window === current?.window }

    /// Shows the window in front and waits: the person's choice, or nil when they cancel or close it.
    static func ask(agent: String, preset: AgentSessionChoice? = nil) async -> AgentSessionChoice? {
        current?.finish(nil)
        var choice = preset ?? lastChoice.opening
        let availability = InteractiveAgent.availability(for: agent)
        if case .unavailable = availability { choice.conversation = .current }
        let chooser = SessionChooser(choice: choice, newConversation: availability)
        current = chooser
        return await withCheckedContinuation { continuation in
            chooser.continuation = continuation
            chooser.show(agent: agent)
        }
    }

    private func show(agent: String) {
        let host = NSHostingController(rootView: ChooserHost(chooser: self, agentName: agent))
        let w = NSWindow(contentViewController: host)
        // Its real size before it is placed, or the middle would be computed on an empty window.
        w.setContentSize(host.view.fittingSize)
        w.styleMask = [.titled, .closable, .fullSizeContentView]
        w.titlebarAppearsTransparent = true
        w.titleVisibility = .hidden
        w.title = LF("%@ wants to use Difform", agent)
        w.isReleasedWhenClosed = false
        w.backgroundColor = Theme.nsBackground
        w.delegate = self
        w.centerOnCurrentScreen()
        // It appears above every other window, active, and the Dock icon bounces, so the person
        // sees it is ready even when Difform was in the background (Bivio-09); once in front it
        // is a window like any other (the owner's correction on the 1.5.1 test).
        w.level = .floating
        window = w
        NSApp.activate()
        w.orderFrontRegardless()
        w.makeKey()
        attention = NSApp.requestUserAttention(.criticalRequest)
    }

    private var attention: Int?

    func windowDidBecomeKey(_ notification: Notification) {
        if let attention { NSApp.cancelUserAttentionRequest(attention) }
        attention = nil
        window?.level = .normal
    }

    func finish(_ result: AgentSessionChoice?) {
        guard let continuation else { return }
        self.continuation = nil
        if let attention { NSApp.cancelUserAttentionRequest(attention) }
        attention = nil
        if let result { Self.lastChoice = result }
        window?.delegate = nil
        window?.close()
        window = nil
        if Self.current === self { Self.current = nil }
        continuation.resume(returning: result)
    }

    func windowWillClose(_ notification: Notification) { finish(nil) }

    private struct ChooserHost: View {
        @ObservedObject var chooser: SessionChooser
        let agentName: String
        var body: some View {
            AgentSessionChooserView(agentName: agentName, choice: $chooser.choice, newConversation: chooser.newConversation,
                                    onCancel: { chooser.finish(nil) },
                                    onStart: { chooser.finish(chooser.choice.effective) })
        }
    }
}

/// Another copy of Difform, reached for the agent: the separate one (started, when it isn't
/// running, with a copy of the person's settings: Istanza-01), or the person's own.
@MainActor
enum OtherCopy {
    static func reach(_ instance: String?) async throws -> AgentAPI.Endpoint {
        if let ep = AgentAPI.readEndpoint(of: instance), await answers(ep) { return ep }
        if let instance { copySettings(to: instance) }
        let config = NSWorkspace.OpenConfiguration()
        config.activates = false
        config.addsToRecentItems = false
        config.arguments = ["--launched-by-agent"]
        // Another copy of this same app may be running: a new process, never that one brought forward.
        config.createsNewApplicationInstance = true
        if let instance { config.environment = [Instance.variable: instance] }
        _ = try await NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: config)
        for _ in 0..<150 {
            if let ep = AgentAPI.readEndpoint(of: instance), await answers(ep) { return ep }
            try await Task.sleep(for: .milliseconds(100))
        }
        throw AgentError("The other copy of Difform did not start.")
    }

    /// Calls a method on another copy, off the main thread (the call waits for the answer).
    /// `helper` is the connector's id, so the other copy keeps its lease too (AgentLease).
    static func call(_ method: String, _ params: [String: Any], agent: String?, helper: String? = nil, on endpoint: AgentAPI.Endpoint) async throws -> Any {
        let box = ParamsBox(params)
        return try await Task.detached { try AgentAPI.call(method, params: box.value, agent: agent, helper: helper, endpoint: endpoint, timeout: 60) }.value
    }

    private static func answers(_ endpoint: AgentAPI.Endpoint) async -> Bool {
        (try? await call("status", [:], agent: nil, on: endpoint)) != nil
    }

    /// The person's settings, recent comparisons and shortcuts, copied into the separate copy's
    /// own domain before it starts: what the agent changes there stays there.
    private static func copySettings(to instance: String) {
        let mine = Instance.defaultsSuite(Instance.current) ?? AgentAPI.bundleIdentifier
        guard let theirs = Instance.defaultsSuite(instance),
              let settings = UserDefaults.standard.persistentDomain(forName: mine) else { return }
        UserDefaults.standard.setPersistentDomain(settings, forName: theirs)
    }

    private final class ParamsBox: @unchecked Sendable {
        let value: [String: Any]
        init(_ value: [String: Any]) { self.value = value }
    }
}
