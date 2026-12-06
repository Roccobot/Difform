import Testing
@testable import DifformCore

/// 1.9.0 notes, B: 'New conversation' starts the agent that called, when Difform can.
@Suite("Interactive agent kinds")
struct InteractiveAgentKindTests {
    @Test func theCallerPicksTheAgent() {
        #expect(InteractiveAgentKind(agentName: AgentNames.display("claude-code")) == .claudeCode)
        #expect(InteractiveAgentKind(agentName: AgentNames.display("codex-mcp-client")) == .codex)
        #expect(InteractiveAgentKind(agentName: AgentNames.display("gemini-cli-mcp-client")) == .gemini)
        #expect(InteractiveAgentKind(agentName: AgentNames.display("cursor-vscode")) == .cursor)
        #expect(InteractiveAgentKind(agentName: AgentNames.display("grok")) == nil)
        #expect(InteractiveAgentKind(agentName: "An agent") == nil)
    }

    @Test func theFirstMessageCarriesTheInstructionsAndLaterOnesResume() {
        let first = InteractiveAgentKind.codex.arguments(prompt: "P", message: "hi", session: nil)
        #expect(first.last == "P\n\nhi")
        #expect(first.contains("read-only"))
        #expect(InteractiveAgentKind.codex.arguments(prompt: "P", message: "again", session: "t1")
                == ["exec", "resume", "--json", "t1", "again"])
        let gemini = InteractiveAgentKind.gemini.arguments(prompt: "P", message: "again", session: "s1")
        #expect(gemini.suffix(4) == ["--resume", "s1", "--prompt", "again"])
        let cursor = InteractiveAgentKind.cursor.arguments(prompt: "P", message: "again", session: "c1")
        #expect(cursor.suffix(3) == ["--resume", "c1", "again"])
        let claude = InteractiveAgentKind.claudeCode.arguments(prompt: "P", message: nil, session: nil)
        #expect(claude.last == "P" && claude.contains("stream-json"))
    }

    @Test func codexAnswersAndEndsItsTurn() {
        var parser = InteractiveAgentParser(kind: .codex)
        #expect(parser.feed(["type": "thread.started", "thread_id": "t1"]) == [.session("t1")])
        #expect(parser.feed(["type": "item.started", "item": ["type": "mcp_tool_call"]]) == [.working])
        #expect(parser.feed(["type": "item.completed", "item": ["type": "agent_message", "text": " Done. "]]) == [.text("Done.")])
        #expect(parser.feed(["type": "turn.completed"]) == [.done])
        #expect(parser.feed(["type": "turn.failed", "error": ["message": "quota"]]) == [.failed("quota")])
    }

    @Test func geminiJoinsItsPiecesAtTheEnd() {
        var parser = InteractiveAgentParser(kind: .gemini)
        #expect(parser.feed(["type": "init", "session_id": "s1"]) == [.session("s1")])
        #expect(parser.feed(["type": "message", "role": "user", "content": "hi"]).isEmpty)
        #expect(parser.feed(["type": "message", "role": "assistant", "content": "Hel", "delta": true]).isEmpty)
        #expect(parser.feed(["type": "tool_use", "tool_name": "difform"]) == [.working])
        #expect(parser.feed(["type": "message", "role": "assistant", "content": "lo", "delta": true]).isEmpty)
        #expect(parser.feed(["type": "result", "status": "success"]) == [.text("Hello"), .done])
    }

    @Test func cursorAndClaudeShareTheirShape() {
        var cursor = InteractiveAgentParser(kind: .cursor)
        #expect(cursor.feed(["type": "system", "subtype": "init", "session_id": "c1"]) == [.session("c1")])
        let answer: [String: Any] = ["type": "assistant", "message": ["content": [["type": "text", "text": "Ok"]]]]
        #expect(cursor.feed(answer) == [.text("Ok")])
        #expect(cursor.feed(["type": "tool_call", "subtype": "started"]) == [.working])
        #expect(cursor.feed(["type": "result", "is_error": false]) == [.done])
        var claude = InteractiveAgentParser(kind: .claudeCode)
        #expect(claude.feed(["type": "system", "session_id": "x"]).isEmpty)
        #expect(claude.feed(["type": "assistant", "message": ["content": [["type": "tool_use"]]]]) == [.working])
    }
}
