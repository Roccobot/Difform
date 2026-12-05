import Foundation

/// The short, readable name of an agent, from the name its MCP client gives (owner's 1.8.0 notes,
/// E): `Codex`, not `codex-mcp-client`.
/// Author: Rocco Casadei, a.k.a. Roccobot
public enum AgentNames {
    /// Known clients, by the start of their name in lowercase.
    private static let known: [(prefix: String, name: String)] = [
        ("claude-code", "Claude Code"), ("claude-ai", "Claude"), ("claude", "Claude"),
        ("codex", "Codex"), ("openai", "ChatGPT"), ("chatgpt", "ChatGPT"),
        ("cursor", "Cursor"), ("grok", "Grok"), ("gemini", "Gemini"),
        ("windsurf", "Windsurf"), ("zed", "Zed"), ("cline", "Cline"),
        ("visual studio code", "VS Code"), ("vscode", "VS Code"), ("copilot", "Copilot"),
    ]

    public static func display(_ client: String) -> String {
        let raw = client.trimmingCharacters(in: .whitespacesAndNewlines)
        let lower = raw.lowercased()
        if let match = known.first(where: { lower.hasPrefix($0.prefix) }) { return match.name }
        // Anything else: the words of its name, without the MCP client suffixes.
        var words = lower.split(whereSeparator: { "-_ .".contains($0) }).map(String.init)
        while let last = words.last, ["mcp", "client", "cli", "app"].contains(last), words.count > 1 { words.removeLast() }
        let name = words.map { $0.prefix(1).uppercased() + $0.dropFirst() }.joined(separator: " ")
        return name.isEmpty ? raw : name
    }
}
