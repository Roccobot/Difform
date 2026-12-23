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
        if let answer, name == "start_session" { return answer }
        if name == "screenshot" { return ["image_base64": "iVBORw0KGgo=", "mime_type": "image/png", "path": "/tmp/shot.png", "width": 2560] }
        return ["ok": true]
    }

    func runningRevision() -> String? { revision }

    var pending: [(comparisonID: String, messages: [String])] = []
    func pendingChat() -> [(comparisonID: String, messages: [String])] {
        defer { pending = [] }
        return pending
    }

    var answer: [String: Any]? = nil
    var followed: [String?] = []
    func follow(instance: String?) { followed.append(instance) }
}

final class MCPSessionTests: XCTestCase {
    private func request(_ method: String, _ params: [String: Any] = [:], id: Int = 1) -> [String: Any] {
        ["jsonrpc": "2.0", "id": id, "method": method, "params": params]
    }

    /// Bivio: with a separate copy chosen in start_session's window, the connector works there.
    func testTheConnectorFollowsTheCopyThePersonChose() {
        let app = FakeApp()
        let session = MCPSession(link: app)
        app.answer = ["copy": "separate", "instance": "agent"]
        _ = session.handle(request("tools/call", ["name": "start_session", "arguments": [:]]))
        app.answer = ["copy": "same", "instance": NSNull()]
        _ = session.handle(request("tools/call", ["name": "start_session", "arguments": [:]], id: 2))
        _ = session.handle(request("tools/call", ["name": "list_comparisons", "arguments": [:]], id: 3))
        XCTAssertEqual(app.followed, ["agent", nil])
    }

    func testInitializeSaysTheListCanChange() {
        let answer = MCPSession(link: FakeApp()).handle(request("initialize", ["protocolVersion": "2025-06-18"]))
        let result = answer?["result"] as? [String: Any]
        let tools = (result?["capabilities"] as? [String: Any])?["tools"] as? [String: Any]
        XCTAssertEqual(tools?["listChanged"] as? Bool, true)
    }

    /// Regia: a screenshot reaches the agent as a picture it sees, first, and the rest of the
    /// answer as text, without the picture's data in it.
    func testAScreenshotIsAnImageTheAgentSees() {
        let answer = MCPSession(link: FakeApp()).handle(request("tools/call", ["name": "screenshot", "arguments": [String: Any]()]))
        let content = (answer?["result"] as? [String: Any])?["content"] as? [[String: Any]]
        XCTAssertEqual(content?.first?["type"] as? String, "image")
        XCTAssertEqual(content?.first?["data"] as? String, "iVBORw0KGgo=")
        XCTAssertEqual(content?.first?["mimeType"] as? String, "image/png")
        let text = content?.last?["text"] as? String ?? ""
        XCTAssertTrue(text.contains("/tmp/shot.png"))
        XCTAssertFalse(text.contains("iVBORw0KGgo="), "the picture is not repeated as text")
        let plain = MCPSession(link: FakeApp()).handle(request("tools/call", ["name": "list_comparisons", "arguments": [String: Any]()]))
        let plainContent = (plain?["result"] as? [String: Any])?["content"] as? [[String: Any]]
        XCTAssertEqual(plainContent?.count, 1)
        XCTAssertEqual(plainContent?.first?["type"] as? String, "text")
    }

    /// Regia: out of sight new windows stay off the screen and nothing shows them until the agent
    /// is done or the person asks; live brings each one forward.
    func testAgentWorkModes() {
        XCTAssertFalse(AgentWorkMode.headless.showsNewWindows)
        XCTAssertTrue(AgentWorkMode.live.showsNewWindows)
        XCTAssertTrue(AgentWorkMode.visible.showsNewWindows)
        XCTAssertTrue(AgentWorkMode.live.bringsWindowForward)
        XCTAssertFalse(AgentWorkMode.headless.bringsWindowForward)
        XCTAssertTrue(AgentWorkMode.headless.showsIndicator)
        XCTAssertFalse(AgentWorkMode.live.showsIndicator)
        XCTAssertEqual(AgentWorkMode.headless.windowsToShow(hidden: ["a", "b"]), [])
        XCTAssertEqual(AgentWorkMode.live.windowsToShow(hidden: ["a", "b"]), ["a", "b"])
        XCTAssertEqual(AgentWorkMode.visible.windowsToShow(hidden: ["a"]), ["a"])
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

    /// A client connects before it needs Difform: the instructions are there with no app running,
    /// and nothing is asked of it.
    func testInstructionsNeedNoRunningApp() {
        let app = FakeApp()
        app.revision = nil
        let result = MCPSession(link: app).handle(request("initialize"))?["result"] as? [String: Any]
        XCTAssertEqual(result?["instructions"] as? String, ToolCatalog.instructions)
        XCTAssertEqual(app.listCalls, 0)
    }

    /// Revisione-02: a registration without `--session` is told what to do, in the answer to its
    /// first request, and a notification isn't answered.
    func testAnOldRegistrationIsToldWhatToDo() {
        let answer = MCPSession.refusal(to: request("initialize", id: 7))
        XCTAssertEqual(answer?["id"] as? Int, 7)
        let message = (answer?["error"] as? [String: Any])?["message"] as? String ?? ""
        XCTAssertTrue(message.contains("--session"))
        XCTAssertTrue(message.contains("claude mcp remove difform"))
        XCTAssertFalse(message.contains("\n"))
        XCTAssertNil(MCPSession.refusal(to: ["jsonrpc": "2.0", "method": "notifications/initialized"]))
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
