import DifformCore
import Foundation

/// `difform-mcp`: a Model Context Protocol server over standard input and output.
/// It lets an AI agent (Claude Code, Claude Desktop, Cursor...) drive the Difform window. It
/// keeps no tools of its own: it asks the running app for them and relays every call, so a new
/// build of the app shows its new tools to a session that is already connected. Only a change
/// to this helper itself needs the client to reconnect.

// An old, permanently registered client can still spawn this binary. Without a per-session
// opt-in it answers the first request with an error that says what to do, and exits: no
// discovery, no polling, no contact with the app. A client that asks nothing isn't waited for.
guard CommandLine.arguments.dropFirst().contains("--session") else {
    FileHandle.standardError.write(Data((MCPSession.missingSession + "\n").utf8))
    if isatty(STDIN_FILENO) == 0 {
        DispatchQueue.global().asyncAfter(deadline: .now() + 10) { exit(0) }
        while let line = readLine(strippingNewline: true) {
            guard let message = try? JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any],
                  let answer = MCPSession.refusal(to: message),
                  let data = try? JSONSerialization.data(withJSONObject: answer, options: [.withoutEscapingSlashes]) else { continue }
            FileHandle.standardOutput.write(data + Data("\n".utf8))
            break
        }
    }
    exit(0)
}

setvbuf(stdout, nil, _IOLBF, 0)

// Stopped by its client (SIGTERM, SIGHUP, SIGINT): it says goodbye before it goes. A process
// killed outright can't, and the app finds out from its silence.
let stopSignals = [SIGTERM, SIGHUP, SIGINT].map { number in
    signal(number, SIG_IGN)
    let source = DispatchSource.makeSignalSource(signal: number, queue: .global())
    source.setEventHandler {
        AgentAPI.sayGoodbye()
        exit(0)
    }
    source.resume()
    return source
}

/// The running app, reached through AgentAPI.
final class AppLink: MCPAppLink {
    private(set) var active = false

    func listTools() throws -> (tools: [[String: Any]], revision: String) {
        guard active, let endpoint = AgentAPI.readEndpoint() else { return (ToolCatalog.tools, ToolCatalog.revision) }
        let result = try AgentAPI.call("list_tools", helper: nil, endpoint: endpoint, timeout: 15) as? [String: Any] ?? [:]
        guard let tools = result["tools"] as? [[String: Any]], let revision = result["revision"] as? String else {
            throw AgentAPI.ClientError.server("This Difform is too old to list its tools: update it.")
        }
        return (tools, revision)
    }

    func pendingChat() -> [(comparisonID: String, messages: [String])] {
        guard let endpoint = AgentAPI.readEndpoint(),
              let items = try? AgentAPI.call("chat_pending", endpoint: endpoint, timeout: 2) as? [[String: Any]] else { return [] }
        return items.compactMap { item in
            guard let id = item["comparison_id"] as? String, let messages = item["messages"] as? [String] else { return nil }
            return (id, messages)
        }
    }

    func callTool(_ name: String, arguments: [String: Any], agent: String) throws -> Any {
        // The chooser opens in the copy this connector belongs to, wherever the last choice sent it.
        if name == "start_session" {
            if active { AgentAPI.sayGoodbye() }
            active = false
            AgentAPI.helperID = UUID().uuidString
            follow(instance: Instance.current)
        }
        // After the person quits, only start_session starts Difform again (AgentQuit).
        let endpoint = try AgentAPI.ensureRunning(tool: name)
        // start_session waits for the person to choose in its window.
        let timeout: TimeInterval = name == "start_session" ? 15 * 60 : 60
        let result = try AgentAPI.call("tool_call", params: ["name": name, "arguments": arguments], agent: agent, endpoint: endpoint, timeout: timeout)
        if name == "start_session" { active = (result as? [String: Any])?["instance"] != nil }
        return result
    }

    /// The copy of Difform the person chose for this session in start_session's window.
    func follow(instance: String?) {
        AgentAPI.targetInstance = instance
        revisionLock.withLock { lastPid = nil }
    }

    /// Cheap enough to ask every few seconds: the endpoint file, and `status` only when the app
    /// behind it is a new process.
    private var lastPid: Int32?
    private var lastRevision: String?
    private let revisionLock = NSLock()
    func runningRevision() -> String? {
        guard let endpoint = AgentAPI.readEndpoint() else { lastPid = nil; return nil }
        if endpoint.pid == lastPid, let lastRevision { return lastRevision }
        guard let status = try? AgentAPI.call("status", endpoint: endpoint, timeout: 2) as? [String: Any],
              let revision = status["tools_revision"] as? String else { return nil }
        lastPid = endpoint.pid
        lastRevision = revision
        return revision
    }
}

let output = NSLock()
func send(_ object: [String: Any]) {
    guard let data = try? JSONSerialization.data(withJSONObject: object, options: [.withoutEscapingSlashes]) else { return }
    output.lock(); defer { output.unlock() }
    FileHandle.standardOutput.write(data)
    FileHandle.standardOutput.write(Data("\n".utf8))
}

let link = AppLink()
let session = MCPSession(link: link)
let activityQueue = DispatchQueue(label: "com.roccobot.difform.mcp-activity")
let expiry = DispatchSource.makeTimerSource(queue: activityQueue)
expiry.setEventHandler {
    AgentAPI.sayGoodbye()
    exit(0)
}
let inactiveDeadline: DispatchTimeInterval = .seconds(120)
expiry.schedule(deadline: .now() + inactiveDeadline)
expiry.resume()

// No timer contacts the app until the person confirms the session chooser.
let polling = DispatchSource.makeTimerSource(queue: activityQueue)
polling.schedule(deadline: .distantFuture)
let ticks = Box(0)
polling.setEventHandler {
    guard AgentAPI.readEndpoint() != nil else { exit(0) }
    ticks.value += 1
    for notification in session.chatNotifications() { send(notification) }
    if ticks.value % 3 == 0, let notification = session.checkForChangedTools() { send(notification) }
}
polling.resume()

while let line = readLine(strippingNewline: true) {
    guard !line.isEmpty,
          let message = try? JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any] else { continue }
    let params = message["params"] as? [String: Any]
    let tool = (message["method"] as? String == "tools/call") ? params?["name"] as? String : nil
    if tool == "end_session", let id = message["id"] {
        AgentAPI.sayGoodbye()
        send(["jsonrpc": "2.0", "id": id, "result": ["content": [["type": "text", "text": "Difform session ended."]]]])
        polling.cancel()
        expiry.cancel()
        exit(0)
    }
    if !link.active, let tool, tool != "start_session", let id = message["id"] {
        send(["jsonrpc": "2.0", "id": id, "result": [
            "isError": true,
            "content": [["type": "text", "text": "Open a Difform session with start_session when the person asks."]],
        ]])
        continue
    }
    if tool != nil { expiry.schedule(deadline: .distantFuture) }
    if tool == "start_session" { polling.schedule(deadline: .distantFuture) }
    if let answer = session.handle(message) {
        send(answer)
        if tool == "start_session" {
            if link.active {
                polling.schedule(deadline: .now(), repeating: .seconds(1))
            } else {
                // A cancelled or failed chooser may already have briefly leased the app.
                AgentAPI.sayGoodbye()
                polling.cancel()
                expiry.cancel()
                exit(0)
            }
        }
    }
    if tool != nil { expiry.schedule(deadline: .now() + inactiveDeadline) }
}
polling.cancel()
expiry.cancel()
AgentAPI.sayGoodbye()
