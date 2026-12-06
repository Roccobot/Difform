import Testing
@testable import DifformCore

/// Bivio: the window an agent shows when it opens Difform. Out of sight there is no chat.
@Suite("Agent session choice")
struct AgentSessionChoiceTests {
    @Test func theChatNeedsAWindowOnTheScreen() {
        #expect(AgentSessionChoice(mode: .visible).chatAvailable)
        #expect(AgentSessionChoice(mode: .live).chatAvailable)
        #expect(!AgentSessionChoice(mode: .headless).chatAvailable)
    }

    @Test func outOfSightTheChatIsOffEvenIfTheSwitchWasOn() {
        let choice = AgentSessionChoice(copy: .separate, mode: .headless, chat: true)
        #expect(choice.effective == AgentSessionChoice(copy: .separate, mode: .headless, chat: false))
    }

    /// Bivio-10: what the person asked the agent is selected in the window, the rest as last time.
    @Test func theAgentPreselectsWhatThePersonAsked() {
        let last = AgentSessionChoice(copy: .same, mode: .live, chat: true, conversation: .current)
        let asked = last.preselected(copy: "separate", mode: "headless", chat: nil, conversation: nil)
        #expect(asked == AgentSessionChoice(copy: .separate, mode: .headless, chat: true, conversation: .current))
        #expect(last.preselected(copy: nil, mode: nil, chat: nil, conversation: nil) == last)
        #expect(last.preselected(copy: "elsewhere", mode: "fast", chat: nil, conversation: nil) == last)
        #expect(AgentSessionChoice().preselected(copy: nil, mode: nil, chat: nil, conversation: "new").chat)
    }

    /// 1.9.0 notes, B: the window opens with the chat on, in this conversation, every time;
    /// the copy and the mode stay the last ones.
    @Test func theWindowOpensWithTheChatOnInThisConversation() {
        let last = AgentSessionChoice(copy: .separate, mode: .live, chat: false, conversation: .new)
        #expect(last.opening == AgentSessionChoice(copy: .separate, mode: .live, chat: true, conversation: .current))
        #expect(!AgentSessionChoice(mode: .headless).opening.effective.chat)
    }

    @Test func onTheScreenTheChatStaysAsChosen() {
        #expect(AgentSessionChoice(mode: .live, chat: true).effective.chat)
        #expect(!AgentSessionChoice(mode: .visible, chat: false).effective.chat)
    }
}
