import DifformCore
import Foundation

/// `difform-mcp`: a Model Context Protocol server over standard input and output.
/// It lets an AI agent (Claude Code, Claude Desktop, Cursor...) drive the Difform window. It
/// keeps no tools of its own: it asks the running app for them and relays every call, so a new
/// build of the app shows its new tools to a session that is already connected. Only a change
/// to this helper itself needs the client to reconnect.

setvbuf(stdout, nil, _IOLBF, 0)

// This connector's id in every call to the app, so the app knows when it is gone (AgentLease).
AgentAPI.helperID = UUID().uuidString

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
    func listTools() throws -> (tools: [[String: Any]], revision: String) {
        // A client lists the tools as soon as it connects, long before it needs Difform: with no
        // app running, the list this helper was built with, so connecting never starts Difform
        // (card Cesoie). A newer app, once started, announces its own list.
        guard let endpoint = AgentAPI.readEndpoint() else { return (ToolCatalog.tools, ToolCatalog.revision) }
        let result = try AgentAPI.call("list_tools", endpoint: endpoint, timeout: 15) as? [String: Any] ?? [:]
        guard let tools = result["tools"] as? [[String: Any]], let revision = result["revision"] as? String else {
            throw AgentAPI.ClientError.server("This Difform is too old to list its tools: update it.")
        }
        return (tools, revision)
    }

    func runningInstructions() -> String? {
        guard let endpoint = AgentAPI.readEndpoint(),
              let result = try? AgentAPI.call("list_tools", endpoint: endpoint, timeout: 2) as? [String: Any] else { return nil }
        return result["instructions"] as? String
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
        if name == "start_session" { follow(instance: Instance.current) }
        // After the person quits, only start_session starts Difform again (AgentQuit).
        let endpoint = try AgentAPI.ensureRunning(tool: name)
        // start_session waits for the person to choose in its window.
        let timeout: TimeInterval = name == "start_session" ? 15 * 60 : 60
        return try AgentAPI.call("tool_call", params: ["name": name, "arguments": arguments], agent: agent, endpoint: endpoint, timeout: timeout)
    }

    /// The copy of Difform the person chose for this session in start_session's window.
    func follow(instance: String?) {
        AgentAPI.targetInstance = instance
        lastPid = nil
    }

    /// Cheap enough to ask every few seconds: the endpoint file, and `status` only when the app
    /// behind it is a new process.
    private var lastPid: Int32?
    private var lastRevision: String?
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

let session = MCPSession(link: AppLink())

// Every second: what the person wrote in Difform's agent-mode chat goes straight into the
// session. Every 3 seconds: if Difform restarted with a different list of tools, say so.
Thread.detachNewThread {
    var tick = 0
    while true {
        Thread.sleep(forTimeInterval: 1)
        tick += 1
        for notification in session.chatNotifications() { send(notification) }
        if tick % 3 == 0, let notification = session.checkForChangedTools() { send(notification) }
    }
}

while let line = readLine(strippingNewline: true) {
    guard !line.isEmpty,
          let message = try? JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any] else { continue }
    if let answer = session.handle(message) { send(answer) }
}
// The client closed the connection.
AgentAPI.sayGoodbye()
