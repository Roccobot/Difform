import AppKit
import DifformCore
import Foundation

/// Interactive agent mode: Difform runs a session of its own of the agent that called it (Claude
/// Code, Codex, Gemini CLI or Cursor: InteractiveAgentKind), connected to the chat panel. What the
/// person writes goes to that session and its answers come back to the panel, for as long as the
/// panel is open. It is a new session, separate from the one in the terminal (which only starts
/// it, after asking the person).
@MainActor
final class InteractiveAgent {
    private var kind: InteractiveAgentKind?
    private var executable: String?
    private var process: Process?
    private var input: FileHandle?
    private weak var chat: AgentChat?
    private var prompt = ""
    private var folder: URL?
    /// The id the agent gave its conversation, to resume it at the next message.
    private var session: String?
    private var parser: InteractiveAgentParser?
    /// Messages written while the agent answers the one before (one process for each message).
    private var waiting: [String] = []
    private var active = false

    /// The session is on: its process runs, or, for the agents with a process for each message,
    /// it waits for the next one.
    var isRunning: Bool { active }

    /// The comparison the session works on.
    private(set) var comparisonID: String?

    /// Whether Difform can start a new conversation with the agent of that name, and why not.
    enum Availability: Equatable {
        case available(InteractiveAgentKind)
        case unavailable(reason: String)
    }

    static func availability(for agentName: String) -> Availability {
        guard let kind = InteractiveAgentKind(agentName: agentName) else {
            return .unavailable(reason: LF("Difform can't start %@ on its own: a new conversation works with Claude Code, Codex, Gemini CLI and Cursor.", agentName))
        }
        guard executable(for: kind) != nil else {
            return .unavailable(reason: LF("%@ is not installed on this Mac.", kind.displayName))
        }
        return .available(kind)
    }

    /// Where the agent's command is installed, looked up in the usual places and then in the
    /// login shell.
    static func executable(for kind: InteractiveAgentKind) -> String? {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        // Node installs (npm -g for Codex, Gemini CLI) live under nvm's version folders, which only an
        // interactive shell puts on the PATH; the newest version first.
        let nvm = "\(home)/.nvm/versions/node"
        let versions = ((try? FileManager.default.contentsOfDirectory(atPath: nvm)) ?? []).sorted { $0.compare($1, options: .numeric) == .orderedDescending }
        let candidates = kind.candidates(home: home) + versions.map { "\(nvm)/\($0)/bin/\(kind.command)" }
        if let found = candidates.first(where: { FileManager.default.isExecutableFile(atPath: $0) }) { return found }
        let shell = Process()
        shell.executableURL = URL(fileURLWithPath: "/bin/zsh")
        shell.arguments = ["-lc", "command -v \(kind.command)"]
        let pipe = Pipe()
        shell.standardOutput = pipe
        shell.standardError = FileHandle.nullDevice
        try? shell.run()
        shell.waitUntilExit()
        let path = String(data: pipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return path.hasPrefix("/") && FileManager.default.isExecutableFile(atPath: path) ? path : nil
    }

    /// Starts the session for one comparison. `context` is what the agent that started it knows
    /// (the task so far), handed over so the new session doesn't start from nothing.
    func start(_ kind: InteractiveAgentKind, chat: AgentChat, comparisonID: String, left: URL?, right: URL?, context: String?) throws {
        stop()
        guard let executable = Self.executable(for: kind) else {
            throw AgentError("\(kind.displayName) was not found on this Mac: install it, or use agent mode from the terminal session.")
        }
        self.kind = kind
        self.executable = executable
        self.chat = chat
        self.comparisonID = comparisonID
        session = nil
        waiting = []
        folder = left?.deletingLastPathComponent() ?? FileManager.default.homeDirectoryForCurrentUser
        prompt = """
        You are the agent inside the chat panel of Difform, a diff viewer the person is looking at. \
        The person writes to you in that panel and your replies are shown there, so keep them short \
        and plain. Work on comparison_id \(comparisonID) with the difform tools (pass that \
        comparison_id): read the differences, move the view to what you discuss, and to change files \
        call set_edit_mode semi_manual, apply_difference, then save. Answer in the person's language.
        """
        if let left { prompt += " Side A is \(left.path)." }
        if let right { prompt += " Side B is \(right.path)." }
        if let context, !context.isEmpty { prompt += "\n\nWhat the agent that opened this chat knows so far:\n\(context)" }
        active = true
        if kind.keepsOneProcess {
            try run(message: nil)
        }
    }

    /// Sends what the person wrote as the session's next turn.
    func send(_ text: String) {
        guard active, let kind else { return }
        if kind.keepsOneProcess {
            guard let input else { return }
            let message: [String: Any] = ["type": "user", "message": ["role": "user", "content": text]]
            guard var data = try? JSONSerialization.data(withJSONObject: message) else { return }
            data.append(0x0A)
            try? input.write(contentsOf: data)
        } else if process != nil {
            waiting.append(text)
        } else {
            do { try run(message: text) } catch { failed(error.localizedDescription) }
        }
    }

    func stop() {
        active = false
        waiting = []
        try? input?.close()
        if let process, process.isRunning { process.terminate() }
        process = nil
        input = nil
    }

    private func run(message: String?) throws {
        guard let kind, let executable else { return }
        let p = Process()
        p.executableURL = URL(fileURLWithPath: executable)
        p.arguments = kind.arguments(prompt: prompt, message: message, session: session)
        p.currentDirectoryURL = folder
        var env = ProcessInfo.processInfo.environment
        env["PATH"] = "/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:" + (env["PATH"] ?? "")
        p.environment = env
        let stdout = Pipe()
        p.standardOutput = stdout
        p.standardError = FileHandle.nullDevice
        if kind.keepsOneProcess {
            let stdin = Pipe()
            p.standardInput = stdin
            input = stdin.fileHandleForWriting
        } else {
            p.standardInput = FileHandle.nullDevice
        }
        p.terminationHandler = { [weak self] ended in
            let id = ObjectIdentifier(ended), status = ended.terminationStatus
            Task { @MainActor in self?.processEnded(id, status: status) }
        }
        parser = InteractiveAgentParser(kind: kind)
        try p.run()
        process = p
        chat?.agentBusy = message != nil
        readLines(stdout.fileHandleForReading)
    }

    /// A process ended: the session's own, not one stopped before.
    private func processEnded(_ ended: ObjectIdentifier, status: Int32) {
        guard let running = process, ObjectIdentifier(running) == ended else { return }
        process = nil
        guard active, let kind else { return }
        if kind.keepsOneProcess {
            active = false
            chat?.agentBusy = false
            chat?.agentSays(L("The interactive session has ended. Close the panel, or ask the agent in the terminal to start it again."))
            return
        }
        chat?.agentBusy = false
        if status != 0 && session == nil { failed(LF("%@ ended without answering.", kind.displayName)); return }
        guard !waiting.isEmpty else { return }
        let next = waiting.joined(separator: "\n\n")
        waiting = []
        do { try run(message: next) } catch { failed(error.localizedDescription) }
    }

    /// The agent couldn't answer: the panel says why, and the session ends.
    private func failed(_ reason: String) {
        active = false
        waiting = []
        chat?.agentBusy = false
        chat?.agentSays(LF("The interactive session has stopped: %@", reason))
    }

    /// Reads the session's output line by line: text goes to the panel, tool use and the end of
    /// a turn update the "working" line.
    private func readLines(_ handle: FileHandle) {
        let buffer = Box<Data>(Data())
        handle.readabilityHandler = { [weak self] h in
            let chunk = h.availableData
            if chunk.isEmpty { h.readabilityHandler = nil; return }
            buffer.value.append(chunk)
            while let newline = buffer.value.firstIndex(of: 0x0A) {
                let line = buffer.value.subdata(in: buffer.value.startIndex..<newline)
                buffer.value.removeSubrange(buffer.value.startIndex...newline)
                guard let object = try? JSONSerialization.jsonObject(with: line) as? [String: Any] else { continue }
                let event = EventBox(object)
                Task { @MainActor in self?.handle(event.value) }
            }
        }
    }

    private func handle(_ event: [String: Any]) {
        guard let chat, active, var parser else { return }
        let outputs = parser.feed(event)
        self.parser = parser
        for output in outputs {
            switch output {
            case .session(let id): session = id
            case .text(let text): chat.agentSays(text)
            case .working: chat.agentBusy = true
            case .done: chat.agentBusy = false
            case .failed(let reason): chat.agentSays(LF("The agent couldn't answer: %@", reason))
            }
        }
    }
}

/// Lets the reading thread hand data over.
private final class Box<T>: @unchecked Sendable {
    var value: T
    init(_ value: T) { self.value = value }
}

/// A line of the agent's output, handed to the main thread.
private final class EventBox: @unchecked Sendable {
    let value: [String: Any]
    init(_ value: [String: Any]) { self.value = value }
}
