import Foundation

/// What the person chooses when an agent opens Difform (the chooser window, 1.5.0): which copy of
/// Difform it works in, how, and whether the chat in the window is on. Without windows there is no
/// chat (the owner's choice Combinazioni-01: the chat lives in a window on the screen).
/// Author: Rocco Casadei, a.k.a. Roccobot
public struct AgentSessionChoice: Equatable, Sendable, Codable {
    /// The person's own copy, or a second one started with a copy of their settings (Istanza-01).
    public enum Copy: String, CaseIterable, Sendable, Codable { case same, separate }

    public var copy: Copy
    public var mode: AgentWorkMode
    /// The chat panel in the window.
    public var chat: Bool
    /// Who answers in the chat: the agent of the conversation that opened Difform, or a new
    /// Claude Code session that Difform starts (the owner's request of 2026-12-01).
    public enum Conversation: String, CaseIterable, Sendable, Codable { case current, new }
    public var conversation: Conversation

    public init(copy: Copy = .same, mode: AgentWorkMode = .live, chat: Bool = false, conversation: Conversation = .current) {
        self.copy = copy
        self.mode = mode
        self.chat = chat
        self.conversation = conversation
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
