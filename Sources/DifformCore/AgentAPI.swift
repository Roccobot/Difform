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
    /// The version of the app this program belongs to: the app itself, or the command and the
    /// connector inside it. "unknown" outside an app, as in a build folder.
    public static let appVersion: String = {
        let bundle = enclosingAppURL().flatMap(Bundle.init(url:)) ?? .main
        return bundle.infoDictionary?["CFBundleShortVersionString"] as? String ?? "unknown"
    }()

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

    public static let activationNotification = Notification.Name("com.roccobot.difform.activate-agent")
    public static func activationObject(for instance: String?) -> String {
        instance.map { "instance:" + $0 } ?? "main"
    }

    private static func instancePIDFile(_ instance: String?) -> URL {
        supportDirectory(of: instance).appendingPathComponent("instance.pid")
    }

    private static func activationFile(_ instance: String?) -> URL {
        supportDirectory(of: instance).appendingPathComponent("agent-activation")
    }

    // The sleeping app publishes only its process ID. No listener or polling timer is needed.
    public static func registerRunningInstance() {
        let folder = supportDirectory(of: Instance.current)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true,
                                                 attributes: [.posixPermissions: 0o700])
        try? String(getpid()).write(to: instancePIDFile(Instance.current), atomically: true, encoding: .utf8)
    }

    public static func unregisterRunningInstance() {
        let file = instancePIDFile(Instance.current)
        if (try? String(contentsOf: file, encoding: .utf8)) == String(getpid()) {
            try? FileManager.default.removeItem(at: file)
        }
    }

    public static func runningInstance(_ instance: String?) -> Bool {
        guard let text = try? String(contentsOf: instancePIDFile(instance), encoding: .utf8),
              let pid = Int32(text), pid > 0 else { return false }
        let app = NSRunningApplication(processIdentifier: pid)
        return app?.bundleIdentifier == bundleIdentifier && app?.isTerminated == false
    }

    /// The local helper creates this short-lived request before notifying the process. A
    /// distributed notification alone cannot wake the server.
    public static func consumeActivation() -> Bool {
        let file = activationFile(Instance.current)
        guard let text = try? String(contentsOf: file, encoding: .utf8),
              let deadline = Double(text),
              (try? FileManager.default.removeItem(at: file)) != nil else { return false }
        return Date().timeIntervalSince1970 < deadline
    }

    public static func ensureRunning(timeout: TimeInterval = 15, tool: String? = nil, byPerson: Bool = false) throws -> Endpoint {
        let instance = targetInstance
        if AgentQuit.clearsSignal(tool: tool, byPerson: byPerson) { setPersonQuit(false) }
        if let ep = respondingEndpoint(of: instance) { return ep }
        guard AgentQuit.mayLaunch(tool: tool, byPerson: byPerson) else {
            if personQuit { throw ClientError.personQuit }
            throw ClientError.server("Difform's local connection is off. Call start_session only when the person asks to use Difform.")
        }
        let appURL = enclosingAppURL() ?? NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleIdentifier)
        guard let appURL else { throw ClientError.launchFailed("Difform.app was not found.") }
        return try activate(instance: instance, appURL: appURL, timeout: timeout)
    }

    private static func respondingEndpoint(of instance: String?) -> Endpoint? {
        guard let ep = readEndpoint(of: instance),
              (try? call("status", helper: nil, endpoint: ep, timeout: 1)) != nil else { return nil }
        return ep
    }

    /// Only explicit requests get here: serialize concurrent launches of one instance, then
    /// wake an existing copy without activating it or launch a copy with no comparison window.
    public static func activate(instance: String?, appURL: URL, timeout: TimeInterval = 15) throws -> Endpoint {
        let folder = supportDirectory(of: instance)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true,
                                                attributes: [.posixPermissions: 0o700])
        let fd = open(folder.appendingPathComponent("agent-activation.lock").path, O_CREAT | O_RDWR, 0o600)
        guard fd >= 0 else { throw ClientError.launchFailed("Cannot prepare the local connection.") }
        defer { close(fd) }
        guard flock(fd, LOCK_EX) == 0 else { throw ClientError.launchFailed("Cannot lock the local connection.") }
        if let ep = respondingEndpoint(of: instance) { return ep }

        let deadline = Date().addingTimeInterval(timeout)
        let request = activationFile(instance)
        try String(deadline.timeIntervalSince1970).write(to: request, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: request) }
        if !runningInstance(instance) {
            let config = NSWorkspace.OpenConfiguration()
            config.activates = false
            config.addsToRecentItems = false
            config.arguments = ["--launched-by-agent"]
            if let instance {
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
        }
        while Date() < deadline {
            if let ep = respondingEndpoint(of: instance) { return ep }
            DistributedNotificationCenter.default().postNotificationName(activationNotification,
                object: activationObject(for: instance), userInfo: nil, deliverImmediately: true)
            Thread.sleep(forTimeInterval: 0.15)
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
