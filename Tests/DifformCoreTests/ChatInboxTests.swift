import Testing
@testable import DifformCore

/// Bivio-06: the connector took the person's message to push it into a session that wasn't
/// listening, and wait_for_message never saw it.
@Suite("Chat inbox")
struct ChatInboxTests {
    @Test func aPushedMessageIsStillReadByWaitForMessage() {
        var inbox = ChatInbox<String>()
        inbox.add("apri i due file di prova")
        #expect(inbox.takeForPush() == ["apri i due file di prova"])
        #expect(inbox.takeForReading() == ["apri i due file di prova"])
        #expect(inbox.takeForReading().isEmpty)
    }

    @Test func aMessageIsPushedOnce() {
        var inbox = ChatInbox<String>()
        inbox.add("uno")
        _ = inbox.takeForPush()
        inbox.add("due")
        #expect(inbox.takeForPush() == ["due"])
        #expect(inbox.takeForPush().isEmpty)
    }

    @Test func anAnswerMeansTheMessagesArrived() {
        var inbox = ChatInbox<String>()
        inbox.add("uno")
        _ = inbox.takeForPush()
        inbox.acknowledge()
        #expect(inbox.takeForReading().isEmpty)
        inbox.add("due")
        #expect(inbox.takeForPush() == ["due"])
    }
}
