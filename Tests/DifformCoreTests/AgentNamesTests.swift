import Testing
@testable import DifformCore

/// Agents have short, readable names (owner's 1.8.0 notes, E).
/// Author: Rocco Casadei, a.k.a. Roccobot
@Suite("Agent names")
struct AgentNamesTests {
    @Test func knownClientsHaveTheirShortName() {
        #expect(AgentNames.display("codex-mcp-client") == "Codex")
        #expect(AgentNames.display("claude-code") == "Claude Code")
        #expect(AgentNames.display("cursor-vscode") == "Cursor")
        #expect(AgentNames.display("grok-cli") == "Grok")
        #expect(AgentNames.display("Visual Studio Code") == "VS Code")
    }

    @Test func otherClientsLoseTheSuffixes() {
        #expect(AgentNames.display("acme-agent-mcp-client") == "Acme Agent")
        #expect(AgentNames.display("mcp") == "Mcp")
        #expect(AgentNames.display("") == "")
    }
}
