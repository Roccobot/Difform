import Foundation
import Testing
@testable import DifformCore

/// Difform knows when the agent's connector is gone: by its goodbye, or by its silence (the
/// owner's 1.9.0 notes, C).
/// Author: Rocco Casadei, a.k.a. Roccobot
@Suite("Agent lease")
struct AgentLeaseTests {
    let start = Date(timeIntervalSinceReferenceDate: 0)

    @Test func nobodyIsConnectedAtFirst() {
        #expect(!AgentLease().connected)
    }

    @Test func aConnectorStaysWhileItCalls() {
        var lease = AgentLease()
        lease.heard(helper: "a", agent: nil, at: start)
        lease.heard(helper: "a", agent: "Claude Code", at: start.addingTimeInterval(8))
        lease.expire(at: start.addingTimeInterval(15))
        #expect(lease.connected)
    }

    @Test func aSilentConnectorIsGone() {
        var lease = AgentLease()
        lease.heard(helper: "a", agent: "Claude Code", at: start)
        lease.expire(at: start.addingTimeInterval(AgentLease.timeout - 1))
        #expect(lease.connected)
        lease.expire(at: start.addingTimeInterval(AgentLease.timeout))
        #expect(!lease.connected)
    }

    @Test func anAppThatCouldNotListenGivesTheConnectorsAnotherTimeout() {
        // The Mac slept, or a modal window held the app: no check for a minute.
        var lease = AgentLease()
        lease.heard(helper: "a", agent: "Claude Code", at: start)
        lease.expire(at: start.addingTimeInterval(2))
        lease.expire(at: start.addingTimeInterval(62))
        #expect(lease.connected)
        // Still silent a whole timeout after that: gone.
        lease.expire(at: start.addingTimeInterval(64))
        lease.expire(at: start.addingTimeInterval(62 + AgentLease.timeout))
        #expect(!lease.connected)
    }

    @Test func goodbyeEndsOnlyThatConnector() {
        var lease = AgentLease()
        lease.heard(helper: "a", agent: "Claude Code", at: start)
        lease.heard(helper: "b", agent: "Codex", at: start)
        lease.goodbye("a")
        #expect(lease.connected)
        lease.goodbye("b")
        #expect(!lease.connected)
    }

    @Test func theCommandLineToolDoesNotCount() {
        var lease = AgentLease()
        lease.heard(helper: nil, agent: nil, at: start)
        lease.heard(helper: "", agent: nil, at: start)
        #expect(!lease.connected)
    }

    @Test func anOlderConnectorKeepsTheOldBehaviour() {
        // It names no helper: Difform can't see it go, so it never counts as gone.
        var lease = AgentLease()
        lease.heard(helper: nil, agent: "Claude Code", at: start)
        lease.expire(at: start.addingTimeInterval(3600))
        #expect(lease.legacy)
        #expect(lease.connected)
    }

    @Test func onlyAnUntouchedDifformStartedByTheAgentQuitsOnItsOwn() {
        #expect(AgentLoss.quitDelay == 30)
        #expect(AgentLoss.quitsOnItsOwn(launchedByAgent: true, personUsedIt: false, finishingAfterQuit: false))
        #expect(!AgentLoss.quitsOnItsOwn(launchedByAgent: true, personUsedIt: true, finishingAfterQuit: false))
        #expect(!AgentLoss.quitsOnItsOwn(launchedByAgent: false, personUsedIt: false, finishingAfterQuit: false))
        // After the person quit, AgentQuit already ends it at its next check.
        #expect(!AgentLoss.quitsOnItsOwn(launchedByAgent: true, personUsedIt: false, finishingAfterQuit: true))
    }
}
