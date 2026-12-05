import AppKit
import Foundation

/// Interactive agent mode: Difform runs its own Claude Code session in the background, connected
/// to the chat panel. What the person writes goes to that session at once and its answers come
/// back to the panel, for as long as the panel is open. It is a new session, separate from the
/// one in the terminal (which only starts it, after asking the person).
@MainActor
final class InteractiveAgent {
    private var process: Process?
    private var input: FileHandle?
    private weak var chat: AgentChat?

    var isRunning: Bool { process?.isRunning ?? false }

    /// Where Claude Code is installed, looked up in the usual places and then in the login shell.
    static func claudePath() -> String? {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let candidates = ["/opt/homebrew/bin/claude", "/usr/local/bin/claude", "\(home)/.local/bin/claude",
                          "\(home)/.claude/local/claude", "\(home)/.npm-global/bin/claude"]
        if let found = candidates.first(where: { FileManager.default.isExecutableFile(atPath: $0) }) { return found }
        let shell = Process()
        shell.executableURL = URL(fileURLWithPath: "/bin/zsh")
        shell.arguments = ["-lc", "command -v claude"]
        let pipe = Pipe()
        shell.standardOutput = pipe
        try? shell.run()
        shell.waitUntilExit()
        let path = String(data: pipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return path.isEmpty ? nil : path
    }

    /// The comparison the session works on.
    private(set) var comparisonID: String?

    /// Starts the session for one comparison. `context` is what the agent that started it knows
    /// (the task so far), handed over so the new session doesn't start from nothing.
    func start(chat: AgentChat, comparisonID: String, left: URL?, right: URL?, context: String?) throws {
        stop()
        guard let claude = Self.claudePath() else {
            throw AgentError("Claude Code was not found on this Mac: install it, or use agent mode from the terminal session.")
        }
        self.chat = chat
        self.comparisonID = comparisonID
        var prompt = """
        You are the agent inside the chat panel of Difform, a diff viewer the person is looking at. \
        The person writes to you in that panel and your replies are shown there, so keep them short \
        and plain. Work on comparison_id \(comparisonID) with the difform tools (pass that \
        comparison_id): read the differences, move the view to what you discuss, and to change files \
        call set_edit_mode semi_manual, apply_difference, then save. Answer in the person's language.
        """
        if let left { prompt += " Side A is \(left.path)." }
        if let right { prompt += " Side B is \(right.path)." }
        if let context, !context.isEmpty { prompt += "\n\nWhat the agent that opened this chat knows so far:\n\(context)" }

        let p = Process()
        p.executableURL = URL(fileURLWithPath: claude)
        // Sonnet with high effort, whatever the person's own default model (card Cesoie).
        p.arguments = ["-p", "--model", "sonnet", "--effort", "high",
                       "--input-format", "stream-json", "--output-format", "stream-json", "--verbose",
                       "--allowedTools", "mcp__difform,Read,Grep,Glob", "--append-system-prompt", prompt]
        p.currentDirectoryURL = left?.deletingLastPathComponent() ?? FileManager.default.homeDirectoryForCurrentUser
        var env = ProcessInfo.processInfo.environment
        env["PATH"] = "/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:" + (env["PATH"] ?? "")
        p.environment = env
        let stdin = Pipe(), stdout = Pipe()
        p.standardInput = stdin
        p.standardOutput = stdout
        p.standardError = FileHandle.nullDevice
        p.terminationHandler = { [weak self] _ in
            Task { @MainActor in self?.ended() }
        }
        try p.run()
        process = p
        input = stdin.fileHandleForWriting
        readLines(stdout.fileHandleForReading)
    }

    /// Sends what the person wrote as the session's next turn.
    func send(_ text: String) {
        guard let input, isRunning else { return }
        let message: [String: Any] = ["type": "user", "message": ["role": "user", "content": text]]
        guard var data = try? JSONSerialization.data(withJSONObject: message) else { return }
        data.append(0x0A)
        try? input.write(contentsOf: data)
    }

    func stop() {
        try? input?.close()
        if let process, process.isRunning { process.terminate() }
        process = nil
        input = nil
    }

    private func ended() {
        guard process != nil else { return }
        process = nil
        chat?.agentBusy = false
        chat?.agentSays(L("The interactive session has ended. Close the panel, or ask the agent in the terminal to start it again."))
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
                Task { @MainActor in self?.handle(object) }
            }
        }
    }

    private func handle(_ event: [String: Any]) {
        guard let chat else { return }
        switch event["type"] as? String {
        case "assistant":
            let content = (event["message"] as? [String: Any])?["content"] as? [[String: Any]] ?? []
            let text = content.filter { $0["type"] as? String == "text" }.compactMap { $0["text"] as? String }
                .joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
            if !text.isEmpty { chat.agentSays(text) }
            if content.contains(where: { $0["type"] as? String == "tool_use" }) { chat.agentBusy = true }
        case "result":
            chat.agentBusy = false
        default:
            break
        }
    }
}

/// Lets the reading thread hand data over.
private final class Box<T>: @unchecked Sendable {
    var value: T
    init(_ value: T) { self.value = value }
}
