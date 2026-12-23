import Foundation

/// The two small files through which a helper finds and wakes a copy of Difform, in that copy's
/// folder (`AgentAPI.supportDirectory(of:)`): the process ID of the running app, and a request to
/// open the local connection, which is worth something only until its deadline.
/// Author: Rocco Casadei, a.k.a. Roccobot
enum AgentActivation {
    private static func pidFile(_ folder: URL) -> URL { folder.appendingPathComponent("instance.pid") }
    private static func requestFile(_ folder: URL) -> URL { folder.appendingPathComponent("agent-activation") }

    static func register(pid: Int32, in folder: URL) {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true,
                                                 attributes: [.posixPermissions: 0o700])
        try? String(pid).write(to: pidFile(folder), atomically: true, encoding: .utf8)
    }

    /// The process ID the app left there, alive or not: a killed app doesn't take it away.
    static func registeredPID(in folder: URL) -> Int32? {
        guard let text = try? String(contentsOf: pidFile(folder), encoding: .utf8), let pid = Int32(text), pid > 0 else { return nil }
        return pid
    }

    /// Takes the process ID away, unless another process has written its own meanwhile.
    static func unregister(pid: Int32, in folder: URL) {
        if registeredPID(in: folder) == pid { try? FileManager.default.removeItem(at: pidFile(folder)) }
    }

    static func request(in folder: URL, until deadline: Date) throws {
        try String(deadline.timeIntervalSince1970).write(to: requestFile(folder), atomically: true, encoding: .utf8)
    }

    static func withdrawRequest(in folder: URL) {
        try? FileManager.default.removeItem(at: requestFile(folder))
    }

    /// Whether there was a request still worth answering. It is taken away in any case, so it
    /// opens the connection once.
    static func consumeRequest(in folder: URL, now: Date = Date()) -> Bool {
        let file = requestFile(folder)
        guard let text = try? String(contentsOf: file, encoding: .utf8),
              (try? FileManager.default.removeItem(at: file)) != nil,
              let deadline = Double(text) else { return false }
        return now.timeIntervalSince1970 < deadline
    }
}
