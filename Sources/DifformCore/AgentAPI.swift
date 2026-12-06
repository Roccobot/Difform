import Foundation
#if canImport(AppKit)
import AppKit
#endif

/// The local connection between Difform and its helpers (the `difform` command line tool and
/// the `difform-mcp` connector for AI agents). The app listens on 127.0.0.1 only and writes the
/// port and a random token to a file only the current user can read.
public enum AgentAPI {
    public static let bundleIdentifier = "com.roccobot.difform"

    /// The copy of Difform this process talks to: its own instance, or the one the person chose
    /// for the agent (difform-mcp, after start_session).
    nonisolated(unsafe) public static var targetInstance: String? = Instance.current

    /// Difform's folder in Application Support; another instance has one of its own (`Instance`).
    public static var supportDirectory: URL { supportDirectory(of: targetInstance) }

    public static func supportDirectory(of instance: String?) -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        return Instance.supportPath(instance).reduce(base) { $0.appendingPathComponent($1, isDirectory: true) }
    }

    /// This connector's own id (difform-mcp sets one at start, AgentLease): sent with every call,
    /// so the app knows the connector is alive. Nil for the difform command and the app itself.
    nonisolated(unsafe) public static var helperID: String?

    public static var endpointFile: URL { supportDirectory.appendingPathComponent("agent-endpoint.json") }

    public struct Endpoint: Codable, Sendable {
        public var port: UInt16
        public var token: String
        public var pid: Int32
        public var version: String
        public init(port: UInt16, token: String, pid: Int32, version: String) {
            self.port = port; self.token = token; self.pid = pid; self.version = version
        }
    }

    public static func readEndpoint() -> Endpoint? { readEndpoint(of: targetInstance) }

    /// The endpoint of a given copy of Difform (nil: the person's own), if it is running.
    public static func readEndpoint(of instance: String?) -> Endpoint? {
        let file = supportDirectory(of: instance).appendingPathComponent("agent-endpoint.json")
        guard let data = try? Data(contentsOf: file),
              let ep = try? JSONDecoder().decode(Endpoint.self, from: data) else { return nil }
        // The file may be left over from an app that has quit.
        if kill(ep.pid, 0) != 0 && errno == ESRCH { return nil }
        return ep
    }

    /// Left by Difform when it quits (AgentQuit): its helpers don't start it again on their own.
    public static var personQuitFile: URL { supportDirectory.appendingPathComponent(AgentQuit.signalFileName) }

    public static var personQuit: Bool { FileManager.default.fileExists(atPath: personQuitFile.path) }

    public static func setPersonQuit(_ quit: Bool) {
        if quit {
            try? FileManager.default.createDirectory(at: supportDirectory, withIntermediateDirectories: true)
            try? Data().write(to: personQuitFile)
        } else {
            try? FileManager.default.removeItem(at: personQuitFile)
        }
    }

    public enum ClientError: Error, LocalizedError {
        case notRunning, personQuit, launchFailed(String), server(String), transport(String)
        public var errorDescription: String? {
            switch self {
            case .notRunning: return "Difform is not running."
            case .personQuit: return AgentQuit.quitMessage
            case .launchFailed(let s): return "Difform could not be started: \(s)"
            case .server(let s): return s
            case .transport(let s): return "No answer from Difform: \(s)"
            }
        }
    }

    /// Calls one method of the running app. `params` and the result are JSON objects.
    public static func call(_ method: String, params: [String: Any] = [:], agent: String? = nil, helper: String? = helperID,
                            endpoint: Endpoint, timeout: TimeInterval = 30) throws -> Any {
        var request = URLRequest(url: URL(string: "http://127.0.0.1:\(endpoint.port)/v1/\(method)")!)
        request.httpMethod = "POST"
        request.timeoutInterval = timeout
        request.setValue("Bearer \(endpoint.token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let agent { request.setValue(agent, forHTTPHeaderField: "X-Difform-Agent") }
        if let helper { request.setValue(helper, forHTTPHeaderField: AgentLease.header) }
        request.httpBody = try JSONSerialization.data(withJSONObject: params)

        let semaphore = DispatchSemaphore(value: 0)
        let box = Box<Result<Any, Error>>(.failure(ClientError.transport("timeout")))
        let task = URLSession.shared.dataTask(with: request) { data, response, error in
            defer { semaphore.signal() }
            if let error { box.value = .failure(ClientError.transport(error.localizedDescription)); return }
            guard let data, let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                box.value = .failure(ClientError.transport("unreadable answer")); return
            }
            if let message = object["error"] as? String { box.value = .failure(ClientError.server(message)); return }
            box.value = .success(object["result"] ?? NSNull())
        }
        task.resume()
        if semaphore.wait(timeout: .now() + timeout + 1) == .timedOut { task.cancel() }
        return try box.value.get()
    }

    /// The connector ends (end of its input, or a signal): the app learns at once that it is gone,
    /// instead of after AgentLease.timeout. Best effort, never starting Difform.
    public static func sayGoodbye() {
        guard let helperID, let endpoint = readEndpoint() else { return }
        _ = try? call("agent_goodbye", helper: helperID, endpoint: endpoint, timeout: 1)
    }

    #if canImport(AppKit)
    /// The Difform.app that contains this helper, if the helper lives inside one.
    public static func enclosingAppURL() -> URL? {
        var url = URL(fileURLWithPath: CommandLine.arguments[0]).resolvingSymlinksInPath()
        if !url.path.hasPrefix("/") {
            url = URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent(CommandLine.arguments[0]).resolvingSymlinksInPath()
        }
        while url.path != "/" {
            url.deleteLastPathComponent()
            if url.pathExtension == "app" { return url }
        }
        return nil
    }

    /// Returns the endpoint of the running app, starting the app when needed and allowed
    /// (AgentQuit): `tool` is the connector's tool being called, `byPerson` true for the difform
    /// command, which the person runs.
    public static func ensureRunning(timeout: TimeInterval = 15, tool: String? = nil, byPerson: Bool = false) throws -> Endpoint {
        if AgentQuit.clearsSignal(tool: tool, byPerson: byPerson) { setPersonQuit(false) }
        if let ep = readEndpoint(), (try? call("status", endpoint: ep, timeout: 2)) != nil { return ep }
        guard AgentQuit.mayLaunch(personQuit: personQuit, tool: tool, byPerson: byPerson) else { throw ClientError.personQuit }
        let appURL = enclosingAppURL() ?? NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleIdentifier)
        guard let appURL else { throw ClientError.launchFailed("Difform.app was not found.") }
        let config = NSWorkspace.OpenConfiguration()
        config.activates = false
        config.addsToRecentItems = false
        // No window of its own: the agent opens what it needs, on the screen or off it.
        config.arguments = ["--launched-by-agent"]
        // A helper of another instance starts that instance, beside the user's own copy.
        if let instance = targetInstance {
            config.environment = [Instance.variable: instance]
            config.createsNewApplicationInstance = true
        }
        let sem = DispatchSemaphore(value: 0)
        let launchError = Box<Error?>(nil)
        NSWorkspace.shared.openApplication(at: appURL, configuration: config) { _, error in
            launchError.value = error
            sem.signal()
        }
        _ = sem.wait(timeout: .now() + timeout)
        if let error = launchError.value { throw ClientError.launchFailed(error.localizedDescription) }
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if let ep = readEndpoint(), (try? call("status", endpoint: ep, timeout: 2)) != nil { return ep }
            Thread.sleep(forTimeInterval: 0.1)
        }
        throw ClientError.notRunning
    }
    #endif
}

/// A mutable cell shared with a completion handler that runs on another thread.
public final class Box<T>: @unchecked Sendable {
    public var value: T
    public init(_ value: T) { self.value = value }
}
