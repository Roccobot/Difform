import Foundation
import Testing
@testable import DifformCore

/// When the person quits, an agent may finish for at most 15 minutes, and a connector doesn't
/// start Difform again on its own (card Cesoie).
/// Author: Rocco Casadei, a.k.a. Roccobot
@Suite("Agent quit")
struct AgentQuitTests {
    let start = Date(timeIntervalSinceReferenceDate: 0)
    let idle = AgentQuit.Work(hiddenComparisons: 0, headless: false, chatActive: false, connected: true)

    @Test func quitsAtOnceWithNoAgentWork() {
        #expect(AgentQuit.onQuit(idle) == .quitNow)
    }

    @Test func hiddenWindowsHeadlessOrChatFinishInTheBackground() {
        #expect(AgentQuit.onQuit(.init(hiddenComparisons: 2, headless: false, chatActive: false, connected: true)) == .finishInBackground)
        #expect(AgentQuit.onQuit(.init(hiddenComparisons: 0, headless: true, chatActive: false, connected: true)) == .finishInBackground)
        #expect(AgentQuit.onQuit(.init(hiddenComparisons: 0, headless: false, chatActive: true, connected: true)) == .finishInBackground)
    }

    @Test func withNoAgentConnectedNothingIsLeftToFinish() {
        // The connector is gone (lease expired or goodbye): the chat left open or the windows
        // left hidden don't keep Difform running (the owner's 1.9.0 notes, C).
        let orphan = AgentQuit.Work(hiddenComparisons: 1, headless: true, chatActive: true, connected: false)
        #expect(AgentQuit.onQuit(orphan) == .quitNow)
        #expect(AgentQuit.check(orphan, since: start, askedAt: nil, now: start.addingTimeInterval(5)) == .quit)
    }

    @Test func atMostFifteenMinutesThenQuits() {
        let work = AgentQuit.Work(hiddenComparisons: 1, headless: true, chatActive: false, connected: true)
        #expect(AgentQuit.grace == 15 * 60)
        #expect(AgentQuit.check(work, since: start, askedAt: nil, now: start.addingTimeInterval(14 * 60)) == .keepGoing)
        #expect(AgentQuit.check(work, since: start, askedAt: nil, now: start.addingTimeInterval(15 * 60)) == .quit)
    }

    @Test func quitsAsSoonAsTheWorkEnds() {
        #expect(AgentQuit.check(idle, since: start, askedAt: nil, now: start.addingTimeInterval(10)) == .quit)
    }

    @Test func withTheChatAtWorkItAsksThePerson() {
        let chat = AgentQuit.Work(hiddenComparisons: 0, headless: false, chatActive: true, connected: true)
        #expect(AgentQuit.check(chat, since: start, askedAt: nil, now: start.addingTimeInterval(15 * 60)) == .askPerson)
        // Waiting for the answer, at most another 15 minutes.
        let asked = start.addingTimeInterval(15 * 60)
        #expect(AgentQuit.check(chat, since: start, askedAt: asked, now: asked.addingTimeInterval(60)) == .keepGoing)
        #expect(AgentQuit.check(chat, since: start, askedAt: asked, now: asked.addingTimeInterval(15 * 60)) == .quit)
    }

    @Test func afterThePersonQuitsOnlyTheyOrStartSessionLaunchDifform() {
        #expect(AgentQuit.mayLaunch(personQuit: false, tool: "get_differences", byPerson: false))
        #expect(!AgentQuit.mayLaunch(personQuit: true, tool: "get_differences", byPerson: false))
        #expect(AgentQuit.mayLaunch(personQuit: true, tool: "start_session", byPerson: false))
        #expect(AgentQuit.mayLaunch(personQuit: true, tool: nil, byPerson: true))
        #expect(AgentQuit.clearsSignal(tool: "start_session", byPerson: false))
        #expect(!AgentQuit.clearsSignal(tool: "open_comparison", byPerson: false))
    }
}
