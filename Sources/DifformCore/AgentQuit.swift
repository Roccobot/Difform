import Foundation

/// What happens to an agent's work when the person quits Difform (card Cesoie). Difform must not
/// keep running out of sight: an agent may finish what it is doing for at most `grace`, then
/// Difform quits; when the integrated chat is still at work, it asks the person first, bouncing
/// its Dock icon. After the person quits, a connector does not start Difform again on its own:
/// only start_session (the person asked for Difform) or the person themself do.
/// Author: Rocco Casadei, a.k.a. Roccobot
public enum AgentQuit {
    /// How long an agent may go on after the person quits, and how long Difform waits for the
    /// person's answer when it asks.
    public static let grace: TimeInterval = 15 * 60

    /// What an agent has going in Difform.
    public struct Work: Equatable, Sendable {
        /// Comparisons it keeps off the screen.
        public var hiddenComparisons: Int
        /// It works out of sight (set_agent_mode headless).
        public var headless: Bool
        /// An integrated chat panel is open.
        public var chatActive: Bool
        /// An agent is still connected (AgentLease), or Difform's own Claude Code session runs:
        /// with nobody connected, what is left on the screen is no work in progress.
        public var connected: Bool

        public init(hiddenComparisons: Int, headless: Bool, chatActive: Bool, connected: Bool) {
            self.hiddenComparisons = hiddenComparisons
            self.headless = headless
            self.chatActive = chatActive
            self.connected = connected
        }

        public var any: Bool { connected && (hiddenComparisons > 0 || headless || chatActive) }
    }

    public enum OnQuit: Equatable, Sendable {
        case quitNow
        /// The person's windows go away, the Dock icon too, and the agent goes on in the background.
        case finishInBackground
    }

    /// The person quits (⌘Q or Difform › Quit Difform), after any unsaved edits were dealt with.
    public static func onQuit(_ work: Work) -> OnQuit {
        work.any ? .finishInBackground : .quitNow
    }

    public enum Check: Equatable, Sendable {
        case keepGoing
        case quit
        /// Bounce the Dock icon and ask whether the agent may go on for another `grace`.
        case askPerson
    }

    /// Asked every few seconds while Difform finishes an agent's work in the background.
    /// - since: when the person quit, or answered to let the agent go on.
    /// - askedAt: when Difform asked the person, if it is waiting for the answer.
    public static func check(_ work: Work, since: Date, askedAt: Date?, now: Date) -> Check {
        if !work.any { return .quit }
        if let askedAt { return now.timeIntervalSince(askedAt) >= grace ? .quit : .keepGoing }
        if now.timeIntervalSince(since) < grace { return .keepGoing }
        return work.chatActive ? .askPerson : .quit
    }

    /// The file Difform leaves in its folder when it quits, so its helpers know.
    public static let signalFileName = "person-quit"

    /// Whether a helper may start Difform, which is not running.
    /// - personQuit: Difform left its signal when it last quit.
    /// - tool: the connector's tool being called (nil for the difform command).
    /// - byPerson: the person runs the helper themself (the difform command).
    public static func mayLaunch(personQuit: Bool, tool: String?, byPerson: Bool) -> Bool {
        !personQuit || byPerson || tool == "start_session"
    }

    /// Whether this call means the person wants Difform again, so the signal goes.
    public static func clearsSignal(tool: String?, byPerson: Bool) -> Bool {
        byPerson || tool == "start_session"
    }

    /// The error an agent reads when the person quit Difform and it called a tool.
    public static let quitMessage = "The person quit Difform, so it was not started again. Ask them whether to open it: if they want it, call start_session."
}
