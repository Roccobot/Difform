import XCTest
@testable import DifformCore

/// A stand-in for the running app: it serves a tool list with a revision and runs only the
/// tools of the real catalog, as the app does.
private final class FakeApp: MCPAppLink {
    var tools: [[String: Any]] = [["name": "list_comparisons", "description": "List.", "inputSchema": ["type": "object"]]]
    var revision: String? = "r1"
    var listCalls = 0
    var called: [String] = []

    func listTools() throws -> (tools: [[String: Any]], revision: String) {
        listCalls += 1
        guard let revision else { throw AgentAPI.ClientError.notRunning }
        return (tools, revision)
    }

    func callTool(_ name: String, arguments: [String: Any], agent: String) throws -> Any {
        guard ToolCatalog.method(forTool: name) != nil else {
            throw AgentAPI.ClientError.server("Difform has no tool named '\(name)'. Read tools/list again for the current tools.")
        }
        called.append(name)
        return ["ok": true]
    }

    func runningRevision() -> String? { revision }

    var pending: [(comparisonID: String, messages: [String])] = []
    func pendingChat() -> [(comparisonID: String, messages: [String])] {
        defer { pending = [] }
        return pending
    }

    var instructions: String? = "Instructions of the running app."
    func runningInstructions() -> String? { revision == nil ? nil : instructions }
}

final class MCPSessionTests: XCTestCase {
    private func request(_ method: String, _ params: [String: Any] = [:], id: Int = 1) -> [String: Any] {
        ["jsonrpc": "2.0", "id": id, "method": method, "params": params]
    }

    func testInitializeSaysTheListCanChange() {
        let answer = MCPSession(link: FakeApp()).handle(request("initialize", ["protocolVersion": "2025-06-18"]))
        let result = answer?["result"] as? [String: Any]
        let tools = (result?["capabilities"] as? [String: Any])?["tools"] as? [String: Any]
        XCTAssertEqual(tools?["listChanged"] as? Bool, true)
    }

    func testChatMessagesArePushedIntoTheSession() {
        let app = FakeApp()
        let session = MCPSession(link: app)
        XCTAssertTrue(session.chatNotifications().isEmpty, "nothing written, nothing pushed")
        app.pending = [("c1", ["Porta in A la riga 2", "e salva"])]
        let notes = session.chatNotifications()
        XCTAssertEqual(notes.count, 1)
        XCTAssertEqual(notes[0]["method"] as? String, "notifications/claude/channel")
        XCTAssertNil(notes[0]["id"])
        let params = notes[0]["params"] as? [String: Any]
        XCTAssertEqual(params?["content"] as? String, "Porta in A la riga 2\n\ne salva")
        XCTAssertEqual((params?["meta"] as? [String: String])?["comparison_id"], "c1")
        XCTAssertTrue(session.chatNotifications().isEmpty, "each message is pushed once")
    }

    func testInitializeOffersTheChannel() {
        let result = MCPSession(link: FakeApp()).handle(request("initialize"))?["result"] as? [String: Any]
        let experimental = (result?["capabilities"] as? [String: Any])?["experimental"] as? [String: Any]
        XCTAssertNotNil(experimental?["claude/channel"])
    }

    func testInstructionsComeFromTheRunningApp() {
        let app = FakeApp()
        var result = MCPSession(link: app).handle(request("initialize"))?["result"] as? [String: Any]
        XCTAssertEqual(result?["instructions"] as? String, "Instructions of the running app.")
        app.revision = nil
        result = MCPSession(link: app).handle(request("initialize"))?["result"] as? [String: Any]
        XCTAssertEqual(result?["instructions"] as? String, ToolCatalog.instructions)
    }

    func testInstructionsNameEveryTool() {
        for tool in ToolCatalog.tools {
            let name = tool["name"] as? String ?? ""
            XCTAssertTrue(ToolCatalog.instructions.contains(name), "the instructions don't name \(name)")
        }
    }

    func testToolListComesFromTheApp() {
        let app = FakeApp()
        let session = MCPSession(link: app)
        app.tools = [["name": "brand_new_tool", "description": "Added in a later build.", "inputSchema": ["type": "object"]]]
        let answer = session.handle(request("tools/list"))
        let tools = (answer?["result"] as? [String: Any])?["tools"] as? [[String: Any]]
        XCTAssertEqual(tools?.map { $0["name"] as? String }, ["brand_new_tool"])
        XCTAssertEqual(app.listCalls, 1)
    }

    func testNotificationWhenTheAppRestartsWithOtherTools() {
        let app = FakeApp()
        let session = MCPSession(link: app)
        _ = session.handle(request("tools/list"))
        app.revision = "r2"
        let notification = session.checkForChangedTools()
        XCTAssertEqual(notification?["method"] as? String, "notifications/tools/list_changed")
        XCTAssertNil(notification?["id"], "a notification has no id")
        // Sent once: asking again with the same app says nothing more.
        XCTAssertNil(session.checkForChangedTools())
    }

    func testNoNotificationWhenTheToolsStayTheSame() {
        let app = FakeApp()
        let session = MCPSession(link: app)
        _ = session.handle(request("tools/list"))
        XCTAssertNil(session.checkForChangedTools())
        // The app quits: nothing to compare, nothing to say.
        app.revision = nil
        XCTAssertNil(session.checkForChangedTools())
        // It comes back with the same tools: still nothing.
        app.revision = "r1"
        XCTAssertNil(session.checkForChangedTools())
    }

    func testNoNotificationBeforeTheClientHasAList() {
        let app = FakeApp()
        let session = MCPSession(link: app)
        app.revision = "r2"
        XCTAssertNil(session.checkForChangedTools())
    }

    func testUnknownToolIsRefusedClearly() {
        let app = FakeApp()
        let session = MCPSession(link: app)
        let answer = session.handle(request("tools/call", ["name": "no_such_tool", "arguments": [:]]))
        let result = answer?["result"] as? [String: Any]
        XCTAssertEqual(result?["isError"] as? Bool, true)
        let text = ((result?["content"] as? [[String: Any]])?.first?["text"] as? String) ?? ""
        XCTAssertTrue(text.contains("no tool named 'no_such_tool'"), text)
        XCTAssertTrue(app.called.isEmpty)
    }

    func testKnownToolIsRelayedByName() {
        let app = FakeApp()
        let session = MCPSession(link: app)
        let answer = session.handle(request("tools/call", ["name": "list_comparisons", "arguments": [:]]))
        XCTAssertEqual((answer?["result"] as? [String: Any])?["isError"] as? Bool, false)
        XCTAssertEqual(app.called, ["list_comparisons"])
    }

    func testCatalogHasAMethodForEveryToolAndAStableRevision() {
        for tool in ToolCatalog.tools {
            let name = tool["name"] as? String ?? ""
            XCTAssertNotNil(ToolCatalog.method(forTool: name), name)
        }
        XCTAssertNil(ToolCatalog.method(forTool: "debug_key"), "test-only methods are not tools")
        XCTAssertEqual(ToolCatalog.revision.count, 16)
    }
}
