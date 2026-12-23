import Foundation
import Testing
@testable import DifformCore

/// How a helper finds and wakes a copy of Difform (Revisione-03), in a folder of the test's own.
/// Author: Rocco Casadei, a.k.a. Roccobot
@Suite("Agent activation")
struct AgentActivationTests {
    private func folder() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("AgentActivation-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    @Test func aRequestIsWorthOnce() throws {
        let folder = try folder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let now = Date()
        #expect(!AgentActivation.consumeRequest(in: folder, now: now), "no request yet")
        try AgentActivation.request(in: folder, until: now.addingTimeInterval(15))
        #expect(AgentActivation.consumeRequest(in: folder, now: now))
        #expect(!AgentActivation.consumeRequest(in: folder, now: now), "already consumed")
    }

    @Test func anExpiredOrDamagedRequestIsTakenAwayAndWorthNothing() throws {
        let folder = try folder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let now = Date()
        try AgentActivation.request(in: folder, until: now.addingTimeInterval(-1))
        #expect(!AgentActivation.consumeRequest(in: folder, now: now))
        try Data("not a date".utf8).write(to: folder.appendingPathComponent("agent-activation"))
        #expect(!AgentActivation.consumeRequest(in: folder, now: now))
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path).isEmpty)
    }

    @Test func aWithdrawnRequestIsGone() throws {
        let folder = try folder()
        defer { try? FileManager.default.removeItem(at: folder) }
        try AgentActivation.request(in: folder, until: Date().addingTimeInterval(15))
        AgentActivation.withdrawRequest(in: folder)
        #expect(!AgentActivation.consumeRequest(in: folder))
    }

    @Test func theProcessIDIsTheOneOfTheLastCopy() throws {
        let folder = try folder().appendingPathComponent("Instances/test")
        defer { try? FileManager.default.removeItem(at: folder.deletingLastPathComponent().deletingLastPathComponent()) }
        #expect(AgentActivation.registeredPID(in: folder) == nil)
        AgentActivation.register(pid: 100, in: folder)
        #expect(AgentActivation.registeredPID(in: folder) == 100)
        // A second copy wrote its own: the first one leaves it there when it quits.
        AgentActivation.register(pid: 200, in: folder)
        AgentActivation.unregister(pid: 100, in: folder)
        #expect(AgentActivation.registeredPID(in: folder) == 200)
        AgentActivation.unregister(pid: 200, in: folder)
        #expect(AgentActivation.registeredPID(in: folder) == nil)
    }

    /// A process ID left by a killed app, or taken over by another program, isn't a running Difform.
    @Test func aStaleProcessIDIsNotARunningCopy() throws {
        let folder = try folder()
        defer { try? FileManager.default.removeItem(at: folder) }
        #expect(!AgentAPI.runningInstance(in: folder), "no file")
        let ended = Process()
        ended.executableURL = URL(fileURLWithPath: "/usr/bin/true")
        try ended.run()
        ended.waitUntilExit()
        AgentActivation.register(pid: ended.processIdentifier, in: folder)
        #expect(!AgentAPI.runningInstance(in: folder), "a process no longer there")
        AgentActivation.register(pid: getpid(), in: folder)
        #expect(!AgentAPI.runningInstance(in: folder), "a process of another program")
        try Data("-1".utf8).write(to: folder.appendingPathComponent("instance.pid"))
        #expect(!AgentAPI.runningInstance(in: folder), "not a process ID")
    }
}
