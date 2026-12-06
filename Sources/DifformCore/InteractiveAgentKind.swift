import Foundation

/// The agents Difform can start in interactive agent mode, behind the chat panel ('New
/// conversation'): the one that called the connector, not always Claude Code (the owner's 1.9.0
/// notes, B; choices of 2026-12-06). Each has a command line with a mode without a terminal that
/// writes JSON lines. Claude Code keeps one process for the whole conversation; the others start a
/// process for each message and resume their session by its id.
/// Author: Rocco Casadei, a.k.a. Roccobot
public enum InteractiveAgentKind: String, CaseIterable, Sendable {
    case claudeCode, codex, gemini, cursor

    /// The agent for the name its MCP client gives (AgentNames.display), or nil when Difform
    /// can't start it.
    public init?(agentName: String) {
        switch agentName {
        case "Claude Code": self = .claudeCode
        case "Codex": self = .codex
        case "Gemini": self = .gemini
        case "Cursor": self = .cursor
        default: return nil
        }
    }

    /// The name shown over the chat.
    public var displayName: String {
        switch self {
        case .claudeCode: "Claude Code"
        case .codex: "Codex"
        case .gemini: "Gemini CLI"
        case .cursor: "Cursor"
        }
    }

    /// The command to look for.
    public var command: String {
        switch self {
        case .claudeCode: "claude"
        case .codex: "codex"
        case .gemini: "gemini"
        case .cursor: "cursor-agent"
        }
    }

    /// Where its installer usually puts it, besides the login shell's PATH.
    public func candidates(home: String) -> [String] {
        var dirs = ["/opt/homebrew/bin", "/usr/local/bin", "\(home)/.local/bin", "\(home)/.npm-global/bin", "\(home)/.bun/bin"]
        if self == .claudeCode { dirs.append("\(home)/.claude/local") }
        return dirs.map { "\($0)/\(command)" }
    }

    /// One process for the whole conversation, the messages written to its input.
    public var keepsOneProcess: Bool { self == .claudeCode }

    /// The arguments of a process. `prompt` is Difform's instructions; `message` the person's
    /// (nil for the one process of Claude Code, which reads them from its input); `session` the
    /// id the agent gave in its first answer, to resume the conversation.
    public func arguments(prompt: String, message: String?, session: String?) -> [String] {
        // The agents that have no place for instructions of their own get them with the first message.
        let firstTurn = session == nil
        let text = firstTurn ? "\(prompt)\n\n\(message ?? "")" : (message ?? "")
        switch self {
        case .claudeCode:
            // Sonnet with high effort, whatever the person's own default model (card Cesoie).
            return ["-p", "--model", "sonnet", "--effort", "high",
                    "--input-format", "stream-json", "--output-format", "stream-json", "--verbose",
                    "--allowedTools", "mcp__difform,Read,Grep,Glob", "--append-system-prompt", prompt]
        case .codex:
            // Read-only: it changes files only through Difform's tools.
            if let session { return ["exec", "resume", "--json", session, text] }
            return ["exec", "--json", "--skip-git-repo-check", "--sandbox", "read-only", text]
        case .gemini:
            // Its tools without asking (there is nobody to ask), inside macOS's sandbox, which
            // keeps its writes in the working folder; of the MCP servers only Difform's.
            var args = ["--output-format", "stream-json", "--approval-mode", "yolo", "--sandbox",
                        "--allowed-mcp-server-names", "difform"]
            if let session { args += ["--resume", session] }
            return args + ["--prompt", text]
        case .cursor:
            // Difform's tools approved; shell commands and edits still want an answer nobody can
            // give, so they don't run.
            var args = ["--print", "--output-format", "stream-json", "--trust", "--approve-mcps"]
            if let session { args += ["--resume", session] }
            return args + [text]
        }
    }
}

/// What a line of an interactive agent's output means for the chat panel.
public enum InteractiveAgentOutput: Equatable, Sendable {
    /// The id to resume the conversation with.
    case session(String)
    /// An answer to show.
    case text(String)
    /// It is using a tool: the panel shows it at work.
    case working
    /// The turn is over.
    case done
    /// The turn failed, with the agent's reason.
    case failed(String)
}

/// Reads the JSON lines of one kind of agent. Gemini sends its answer in pieces, which are joined
/// and shown once the turn ends.
public struct InteractiveAgentParser: Sendable {
    public let kind: InteractiveAgentKind
    private var pending = ""

    public init(kind: InteractiveAgentKind) { self.kind = kind }

    public mutating func feed(_ event: [String: Any]) -> [InteractiveAgentOutput] {
        let type = event["type"] as? String
        switch kind {
        case .claudeCode, .cursor:
            var out: [InteractiveAgentOutput] = []
            if kind == .cursor, let id = event["session_id"] as? String, type == "system" { out.append(.session(id)) }
            switch type {
            case "assistant":
                let content = (event["message"] as? [String: Any])?["content"] as? [[String: Any]] ?? []
                let text = content.filter { $0["type"] as? String == "text" }.compactMap { $0["text"] as? String }
                    .joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
                if !text.isEmpty { out.append(.text(text)) }
                if content.contains(where: { $0["type"] as? String == "tool_use" }) { out.append(.working) }
            case "tool_call":
                out.append(.working)
            case "result":
                if event["is_error"] as? Bool == true {
                    out.append(.failed(event["result"] as? String ?? "error"))
                } else {
                    out.append(.done)
                }
            default:
                break
            }
            return out
        case .codex:
            let item = event["item"] as? [String: Any]
            switch type {
            case "thread.started":
                return (event["thread_id"] as? String).map { [.session($0)] } ?? []
            case "item.started":
                return item?["type"] as? String == "agent_message" ? [] : [.working]
            case "item.completed":
                guard item?["type"] as? String == "agent_message",
                      let text = (item?["text"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty
                else { return [] }
                return [.text(text)]
            case "turn.completed":
                return [.done]
            case "turn.failed":
                return [.failed(((event["error"] as? [String: Any])?["message"] as? String) ?? "error")]
            default:
                return []
            }
        case .gemini:
            switch type {
            case "init":
                return (event["session_id"] as? String).map { [.session($0)] } ?? []
            case "message":
                if event["role"] as? String == "assistant", let piece = event["content"] as? String { pending += piece }
                return []
            case "tool_use":
                return [.working]
            case "result":
                var out: [InteractiveAgentOutput] = []
                let text = pending.trimmingCharacters(in: .whitespacesAndNewlines)
                pending = ""
                if !text.isEmpty { out.append(.text(text)) }
                if event["status"] as? String == "error" {
                    out.append(.failed(((event["error"] as? [String: Any])?["message"] as? String) ?? "error"))
                } else {
                    out.append(.done)
                }
                return out
            default:
                return []
            }
        }
    }
}
