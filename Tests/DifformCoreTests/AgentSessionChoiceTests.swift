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

    @Test func onTheScreenTheChatStaysAsChosen() {
        #expect(AgentSessionChoice(mode: .live, chat: true).effective.chat)
        #expect(!AgentSessionChoice(mode: .visible, chat: false).effective.chat)
    }
}
