import Foundation

/// What difform-mcp needs from the running app. The real link talks to it through AgentAPI;
/// tests use a fake one.
public protocol MCPAppLink: AnyObject {
    /// The app's tools and their revision (starting the app if needed).
    func listTools() throws -> (tools: [[String: Any]], revision: String)
    /// What the person wrote in agent-mode chat panels since the last time, taken from the app
    /// (empty when the app is not running; it must not start it).
    func pendingChat() -> [(comparisonID: String, messages: [String])]
    /// Runs one tool in the app; the app refuses names it doesn't know.
    func callTool(_ name: String, arguments: [String: Any], agent: String) throws -> Any
    /// The tools revision of the app running now, or nil when no app is running. It must not
    /// start the app: it is asked every few seconds.
    func runningRevision() -> String?
    /// From now on talk to this copy of Difform (`Instance`), or to the person's own with nil:
    /// the person chose it in the window start_session shows.
    func follow(instance: String?)
}

public extension MCPAppLink {
    func follow(instance: String?) {}
}

/// The Model Context Protocol side of difform-mcp: answers JSON-RPC messages and decides when to
/// tell the client that the tool list changed. It keeps no list of tools of its own.
public final class MCPSession {
    public static let supportedVersions = ["2025-06-18", "2025-03-26", "2024-11-05"]

    private let link: MCPAppLink
    private let lock = NSLock()
    /// The revision of the list the client has been given (nil before the first tools/list).
    private var announcedRevision: String?
    public private(set) var agentName = "AI agent"

    public init(link: MCPAppLink) { self.link = link }

    /// The answer to one JSON-RPC message, or nil for a notification (no id).
    public func handle(_ message: [String: Any]) -> [String: Any]? {
        guard let id = message["id"] else { return nil }
        let method = message["method"] as? String ?? ""
        let params = message["params"] as? [String: Any] ?? [:]
        switch method {
        case "initialize":
            let asked = params["protocolVersion"] as? String ?? Self.supportedVersions[0]
            if let client = params["clientInfo"] as? [String: Any], let name = client["name"] as? String {
                agentName = AgentNames.display(name)
            }
            return ["jsonrpc": "2.0", "id": id, "result": [
                "protocolVersion": Self.supportedVersions.contains(asked) ? asked : Self.supportedVersions[0],
                // The list can change while connected: a new build of the app brings new tools.
                // claude/channel: Claude Code can take messages pushed by this server into the
                // session (the agent-mode chat), when it was started with this server as a channel.
                "capabilities": ["tools": ["listChanged": true], "experimental": ["claude/channel": [String: Any]()]] as [String: Any],
                "serverInfo": ["name": "difform", "title": "Difform", "version": AgentAPI.appVersion],
                // The text this helper was built with: a client connects before it needs
                // Difform, so the app isn't asked for its own.
                "instructions": ToolCatalog.instructions,
            ] as [String: Any]]
        case "ping":
            return ["jsonrpc": "2.0", "id": id, "result": [String: Any]()]
        case "tools/list":
            do {
                let list = try link.listTools()
                lock.lock(); announcedRevision = list.revision; lock.unlock()
                return ["jsonrpc": "2.0", "id": id, "result": ["tools": list.tools]]
            } catch {
                return ["jsonrpc": "2.0", "id": id, "error": ["code": -32603, "message": "Difform did not give its tools: \(error.localizedDescription)"]]
            }
        case "tools/call":
            let name = params["name"] as? String ?? ""
            let arguments = params["arguments"] as? [String: Any] ?? [:]
            do {
                let result = try link.callTool(name, arguments: arguments, agent: agentName)
                // start_session says which copy of Difform the person chose: the next calls go there.
                if let answer = result as? [String: Any], answer.keys.contains("instance") {
                    link.follow(instance: answer["instance"] as? String)
                }
                return ["jsonrpc": "2.0", "id": id, "result": ["content": try Self.content(for: result), "isError": false] as [String: Any]]
            } catch {
                return ["jsonrpc": "2.0", "id": id, "result": ["content": [["type": "text", "text": error.localizedDescription]], "isError": true] as [String: Any]]
            }
        default:
            return ["jsonrpc": "2.0", "id": id, "error": ["code": -32601, "message": "Method not found: \(method)"]]
        }
    }

    /// What a client reads when it starts the connector without `--session`, as an old permanent
    /// registration does.
    public static let missingSession = """
    Difform's connector starts only with the --session argument, and this registration doesn't have it. \
    Remove the registration (in Claude Code: claude mcp remove difform) and use the command or the JSON \
    in Difform's Settings, Integrations.
    """

    /// The answer to the first request of such a client, or nil for a notification.
    public static func refusal(to message: [String: Any]) -> [String: Any]? {
        guard let id = message["id"] else { return nil }
        return ["jsonrpc": "2.0", "id": id, "error": ["code": -32000, "message": missingSession] as [String: Any]]
    }

    /// The content items of a tool's answer: its JSON as text, and, when the app sends a picture
    /// (image_base64 and mime_type, from the screenshot tool), the picture first, as an image the
    /// agent sees, with the rest of the answer as text.
    public static func content(for result: Any) throws -> [[String: Any]] {
        func text(_ value: Any) throws -> [String: Any] {
            let data = try JSONSerialization.data(withJSONObject: value, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes, .fragmentsAllowed])
            return ["type": "text", "text": String(data: data, encoding: .utf8) ?? "{}"]
        }
        guard var answer = result as? [String: Any], let image = answer.removeValue(forKey: "image_base64") as? String else {
            return [try text(result)]
        }
        let mime = answer.removeValue(forKey: "mime_type") as? String ?? "image/png"
        return [["type": "image", "data": image, "mimeType": mime], try text(answer)]
    }

    /// Asked every second: one channel notification per window where the person wrote in the
    /// agent-mode chat. Claude Code adds it to the session as a message from Difform, so the
    /// agent answers without the person writing in the terminal.
    public func chatNotifications() -> [[String: Any]] {
        link.pendingChat().map { item in
            ["jsonrpc": "2.0", "method": "notifications/claude/channel",
             "params": ["content": item.messages.joined(separator: "\n\n"),
                        "meta": ["comparison_id": item.comparisonID, "from": "difform_chat"]] as [String: Any]]
        }
    }

    /// Asked every few seconds: the notification to send when the app now running offers a list
    /// different from the one the client has, or nil (same list, no app, or no list given yet).
    public func checkForChangedTools() -> [String: Any]? {
        guard let running = link.runningRevision() else { return nil }
        lock.lock(); defer { lock.unlock() }
        guard let announced = announcedRevision, announced != running else { return nil }
        // Announced once; the client's next tools/list records the new revision.
        announcedRevision = running
        return ["jsonrpc": "2.0", "method": "notifications/tools/list_changed"]
    }
}
