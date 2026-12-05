import AppKit
import DifformCore
import SwiftUI

/// One message of the conversation with an agent, in the panel under the comparison.
struct AgentChatMessage: Identifiable, Equatable {
    enum From: Equatable { case person, agent }
    let id = UUID()
    let from: From
    let text: String
    let date = Date()
}

/// The conversation with an agent in agent mode. The person writes in the panel; the agent
/// reads with wait_for_message (it waits until something arrives) and answers with
/// send_message, so nobody has to switch between Difform and the chat window.
/// One conversation for the whole app, shown in every window (owner's 1.8.0 notes, F): who works
/// with windows rather than tabs follows the agent wherever it goes.
@MainActor
final class AgentChat: ObservableObject {
    static let shared = AgentChat()
    private init() {}

    @Published var isOpen = false
    /// The panel is always at the side, opposite the minimap, or on the left when the minimap is
    /// hidden: the minimap's setting decides (the owner's 1.7.0 screen test).
    /// Its width is the person's, dragged on its edge, within these limits.
    static var sideWidth: CGFloat { CGFloat(Prefs.shared.chatWidth) }
    static let widthRange: ClosedRange<Double> = 240...640
    @Published var agentName = "Agent"
    @Published private(set) var messages: [AgentChatMessage] = []
    /// The agent is working on the last message (shown as a small "thinking" line).
    @Published var agentBusy = false
    /// What the person wrote that the agent has not answered yet (ChatInbox: a pushed message
    /// stays until the agent reads or answers).
    private var inbox = ChatInbox<AgentChatMessage>()
    /// The person closed the panel; the agent learns it at its next read.
    private(set) var closedByPerson = false

    func open(agent: String) {
        agentName = agent
        isOpen = true
        closedByPerson = false
    }

    /// In interactive agent mode, Difform's own Claude Code session that answers in this panel.
    let interactive = InteractiveAgent()

    func close(byPerson: Bool) {
        isOpen = false
        agentBusy = false
        interactive.stop()
        if byPerson { closedByPerson = true }
    }

    func personSays(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let message = AgentChatMessage(from: .person, text: trimmed)
        messages.append(message)
        if interactive.isRunning {
            interactive.send(trimmed)
            agentBusy = true
        } else {
            inbox.add(message)
        }
    }

    func agentSays(_ text: String) {
        messages.append(AgentChatMessage(from: .agent, text: text))
        agentBusy = false
        inbox.acknowledge()
    }

    /// What the person wrote and nobody has read yet, taken now (for the connector, which pushes
    /// it into the agent's session as soon as it arrives).
    func takePending() -> [AgentChatMessage] {
        let arrived = inbox.takeForPush()
        if !arrived.isEmpty { agentBusy = true }
        return arrived
    }

    /// Waits up to `seconds` for the person to write; returns what arrived (possibly nothing).
    func waitForPerson(seconds: Double) async -> [AgentChatMessage] {
        agentBusy = false
        let deadline = Date().addingTimeInterval(seconds)
        while inbox.unread.isEmpty && isOpen && Date() < deadline {
            try? await Task.sleep(for: .milliseconds(250))
        }
        let arrived = inbox.takeForReading()
        if !arrived.isEmpty { agentBusy = true }
        return arrived
    }
}

/// The panel's title and its close button.
struct AgentChatHeader: View {
    @ObservedObject var chat: AgentChat
    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "sparkles").foregroundStyle(Theme.accentText)
            // The agent's short name (AgentNames); a call that names no agent shows none.
            Text(chat.agentName == "Difform" ? L("Agent") : LF("Agent: %@", chat.agentName))
                .font(.system(size: 12, weight: .semibold))
                .lineLimit(1).truncationMode(.tail)
            Spacer(minLength: 4)
            Button(action: confirmClose) { Image(systemName: "xmark") }
                .buttonStyle(.hoverIcon)
                .help(L("Close interactive agent mode"))
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
    }

    /// The × ends the agent's session only once the person says so (owner's 1.8.0 notes, G).
    private func confirmClose() {
        let alert = NSAlert()
        alert.messageText = L("Do you really want to end the session with the agent?")
        alert.addButton(withTitle: L("End session"))
        alert.addButton(withTitle: L("Cancel"))
        let answer: (NSApplication.ModalResponse) -> Void = { [chat] response in
            if response == .alertFirstButtonReturn { chat.close(byPerson: true) }
        }
        if let window = NSApp.keyWindow { alert.beginSheetModal(for: window, completionHandler: answer) } else { answer(alert.runModal()) }
    }
}

/// The chat panel at the side of the window: messages, and a field to write to the agent. Its
/// header sits in the path bar above it.
struct AgentChatPanel: View {
    @ObservedObject var chat: AgentChat
    /// Whether this window's message field has the keyboard (ComparisonModel.chatTyping).
    var typing: (Bool) -> Void
    @ObservedObject private var prefs = Prefs.shared
    @State private var draft = ""
    @FocusState private var focused: Bool

    var body: some View {
        VStack(spacing: 0) {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 8) {
                        if chat.messages.isEmpty {
                            Text(L("Write what the agent should do with these files. Its answers appear here."))
                                .font(.system(size: 12))
                                .foregroundStyle(Theme.secondaryText)
                        }
                        ForEach(chat.messages) { bubble($0).id($0.id) }
                        if chat.agentBusy {
                            HStack(spacing: 6) {
                                ProgressView().controlSize(.mini)
                                Text(LF("%@ is working…", chat.agentName)).font(.system(size: 11)).foregroundStyle(Theme.secondaryText)
                            }
                            .id("busy")
                        }
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .onChange(of: chat.messages.count) { _, _ in
                    withAnimation { proxy.scrollTo(chat.agentBusy ? AnyHashable("busy") : AnyHashable(chat.messages.last?.id), anchor: .bottom) }
                }
            }
            Divider()
            HStack(spacing: 8) {
                TextField(L("Message to the agent"), text: $draft, axis: .vertical)
                    .textFieldStyle(.plain)
                    .lineLimit(1...4)
                    .focused($focused)
                    .onSubmit(send)
                Button(L("Send"), action: send)
                    .buttonStyle(ProminentButtonStyle(tint: Theme.accent, compact: true))
                    .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
        }
        .frame(width: CGFloat(prefs.chatWidth))
        .frame(maxHeight: .infinity)
        .background(Theme.barBackground)
        // With no path bar above it (a window with no files yet) the messages scroll up under the
        // title bar: there they go behind frosted glass, as clear text under the window's title
        // was unreadable (the owner's 1.7.0 screen test).
        .overlay(alignment: .top) {
            GeometryReader { g in
                Rectangle()
                    .fill(.regularMaterial)
                    .frame(height: g.safeAreaInsets.top)
                    .frame(maxHeight: .infinity, alignment: .top)
                    .ignoresSafeArea(edges: .top)
            }
            .allowsHitTesting(false)
        }
        .onAppear { focused = true }
        .onChange(of: focused) { _, now in typing(now) }
        .onDisappear { typing(false) }
    }

    private func send() {
        chat.personSays(draft)
        draft = ""
    }

    @ViewBuilder
    private func bubble(_ m: AgentChatMessage) -> some View {
        let mine = m.from == .person
        HStack {
            if mine { Spacer(minLength: 60) }
            // Agents write Markdown (bold, lists, code): shown formatted, not as symbols.
            Text((try? AttributedString(markdown: m.text, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace))) ?? AttributedString(m.text))
                .font(.system(size: 13))
                .textSelection(.enabled)
                .foregroundStyle(Theme.text)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(mine ? Theme.recentColors(palette: Prefs.shared.diffPalette).fill : Theme.surface))
            if !mine { Spacer(minLength: 60) }
        }
    }
}
