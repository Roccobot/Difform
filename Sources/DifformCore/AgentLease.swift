import Foundation

/// Whether an agent is still connected to Difform (Difform 1.10.0). The connector, difform-mcp,
/// talks to the app with single HTTP requests, so the app can't see it go: each connector names
/// itself in every call (`header`), and asks for the chat at least once a second, which keeps its
/// lease. A connector that says goodbye (end of its input, or a signal) or that is silent for
/// `timeout` is gone. A connector of an older Difform names no helper: once one has called, the app
/// uses the same silence timeout (`legacy`).
/// Author: Rocco Casadei, a.k.a. Roccobot
public struct AgentLease: Equatable, Sendable {
    /// The request header with the connector's own id, a new one for each process.
    public static let header = "X-Difform-Helper"
    /// How long a connector may be silent before it counts as gone: ten polls of the chat.
    public static let timeout: TimeInterval = 10

    /// The connectors heard from, with the time of their last call.
    private var lastSeen: [String: Date] = [:]
    /// An agent called through a connector that names no helper (an older one).
    private var legacyLastSeen: Date?
    public var legacy: Bool { legacyLastSeen != nil }

    public init() {}

    /// A call reached the app. `helper` is the connector's id, `agent` the agent's name; the
    /// difform command names neither, and doesn't count.
    public mutating func heard(helper: String?, agent: String?, at now: Date) {
        if let helper, !helper.isEmpty {
            lastSeen[helper] = now
        } else if agent != nil {
            legacyLastSeen = now
        }
    }

    public func contains(_ helper: String) -> Bool {
        lastSeen[helper] != nil
    }

    /// The connector said goodbye.
    public mutating func goodbye(_ helper: String) {
        lastSeen[helper] = nil
    }

    /// The last check, to tell a silent connector from an app that could not listen.
    private var lastCheck: Date?

    /// Drops the connectors silent for longer than `timeout`. After a gap that long between two
    /// checks (the Mac asleep, or the app busy with a modal window) the silence is the app's, not
    /// the connectors': each gets a whole `timeout` again.
    public mutating func expire(at now: Date) {
        defer { lastCheck = now }
        if let lastCheck, now.timeIntervalSince(lastCheck) >= Self.timeout {
            for helper in lastSeen.keys { lastSeen[helper] = now }
            if legacy { legacyLastSeen = now }
            return
        }
        lastSeen = lastSeen.filter { now.timeIntervalSince($0.value) < Self.timeout }
        if let legacyLastSeen, now.timeIntervalSince(legacyLastSeen) >= Self.timeout { self.legacyLastSeen = nil }
    }

    /// Whether an agent may still be connected.
    public var connected: Bool { legacy || !lastSeen.isEmpty }
}

/// What Difform does once the last agent is gone (Difform 1.10.0, the owner's choices of t226u).
public enum AgentLoss {
    /// How long a Difform the agent started, and the person never used, waits before it quits.
    public static let quitDelay: TimeInterval = 30

    /// Whether to quit on its own: only a Difform started by the connector (--launched-by-agent)
    /// that the person never touched, and not while it already finishes after the person quit.
    public static func quitsOnItsOwn(launchedByAgent: Bool, personUsedIt: Bool, finishingAfterQuit: Bool) -> Bool {
        launchedByAgent && !personUsedIt && !finishingAfterQuit
    }
}
