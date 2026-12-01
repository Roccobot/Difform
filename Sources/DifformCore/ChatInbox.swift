import Foundation

/// What the person wrote in the chat panel and the agent has not answered yet. The connector
/// pushes new messages into the agent's session as channel messages, but a session started
/// without channels drops them: a pushed message stays here until the agent reads the chat
/// (wait_for_message) or answers (send_message), so it is never lost (Bivio-06: the owner's first
/// message vanished on the 1.5.0 test).
/// Author: Rocco Casadei, a.k.a. Roccobot
public struct ChatInbox<Message> {
    public private(set) var unread: [Message] = []
    /// How many of `unread` have already been pushed to the session.
    private var pushed = 0

    public init() {}

    public mutating func add(_ message: Message) { unread.append(message) }

    /// The messages not pushed yet, now marked as pushed; they stay unread.
    public mutating func takeForPush() -> [Message] {
        let new = Array(unread[pushed...])
        pushed = unread.count
        return new
    }

    /// Everything the agent has not read, pushed or not: the agent is reading the chat now.
    public mutating func takeForReading() -> [Message] {
        defer { acknowledge() }
        return unread
    }

    /// The agent answered: what was written so far has reached it.
    public mutating func acknowledge() {
        unread.removeAll()
        pushed = 0
    }
}
