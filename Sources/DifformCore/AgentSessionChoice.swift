import Foundation

/// What the person chooses when an agent opens Difform (the chooser window, 1.5.0): which copy of
/// Difform it works in, how, and whether the chat in the window is on. Without windows there is no
/// chat (the owner's choice Combinazioni-01: the chat lives in a window on the screen). The chat,
/// when on, continues the conversation of the agent that called (the owner's choice of 2026-12-06:
/// Difform no longer starts a session of its own).
/// Author: Rocco Casadei, a.k.a. Roccobot
public struct AgentSessionChoice: Equatable, Sendable, Codable {
    /// The person's own copy, or a second one started with a copy of their settings (Istanza-01).
    public enum Copy: String, CaseIterable, Sendable, Codable { case same, separate }

    public var copy: Copy
    public var mode: AgentWorkMode
    /// The chat panel in the window.
    public var chat: Bool

    public init(copy: Copy = .same, mode: AgentWorkMode = .live, chat: Bool = false) {
        self.copy = copy
        self.mode = mode
        self.chat = chat
    }

    /// The window opens with the chat on every time (the owner's 1.9.0 notes, B, and his choice
    /// of 2026-12-06): only the copy and the mode are the last ones.
    public var opening: AgentSessionChoice {
        var choice = self
        choice.chat = true
        return choice
    }

    /// The choice the window opens with: `opening`, changed where the agent passed what the
    /// person asked for (Bivio-10: 'open Difform out of sight in a separate copy'). Values it
    /// doesn't know are left as they were. `conversation` is accepted and ignored: older clients
    /// may still send it (start_session once offered a new session of the caller's agent).
    public func preselected(copy: String?, mode: String?, chat: Bool?, conversation: String? = nil) -> AgentSessionChoice {
        var choice = self
        if let copy = copy.flatMap(Copy.init(rawValue:)) { choice.copy = copy }
        if let mode = mode.flatMap(AgentWorkMode.init(rawValue:)) { choice.mode = mode }
        if let chat { choice.chat = chat }
        return choice
    }

    /// The chat needs a window on the screen.
    public var chatAvailable: Bool { mode.showsNewWindows }

    /// The choice as it takes effect: no chat out of sight, whatever the switch said before.
    public var effective: AgentSessionChoice {
        var choice = self
        if !chatAvailable { choice.chat = false }
        return choice
    }
}

extension AgentWorkMode: Codable {}
