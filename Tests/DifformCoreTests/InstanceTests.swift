import Testing
@testable import DifformCore

/// A test copy of Difform used to share the user's settings and the file the agent connector
/// reads, so a test meant closing the user's copy and restoring its settings afterwards.
@Suite("Test instance")
struct InstanceTests {
    @Test func withoutTheVariableItIsTheUsersCopy() {
        #expect(Instance.name(in: [:]) == nil)
        #expect(Instance.name(in: ["DIFFORM_INSTANCE": ""]) == nil)
        #expect(Instance.supportPath(nil) == ["Difform"])
        #expect(Instance.defaultsSuite(nil) == nil)
    }

    @Test func aNamedInstanceHasItsOwnFolderAndSettings() {
        let name = Instance.name(in: ["DIFFORM_INSTANCE": "test"])
        #expect(name == "test")
        #expect(Instance.supportPath(name) == ["Difform", "Instances", "test"])
        #expect(Instance.defaultsSuite(name) == "com.roccobot.difform.instance.test")
    }

    @Test func aNameKeepsOnlySafeCharacters() {
        #expect(Instance.name(in: ["DIFFORM_INSTANCE": "../prova 2"]) == "prova2")
        #expect(Instance.name(in: ["DIFFORM_INSTANCE": "a_b-c"]) == "a_b-c")
    }

    @Test func aNameWithNothingSafeIsStillATestCopy() {
        #expect(Instance.name(in: ["DIFFORM_INSTANCE": "../ /"]) == "test")
    }
}

/// Sipario: load_test_files opened its window on the screen while the agent worked out of sight,
/// because only open_comparison followed the work mode. Every tool now asks the mode.
@Suite("Agent opening")
struct AgentOpeningTests {
    @Test func outOfSightNothingComesOnTheScreen() {
        #expect(AgentWorkMode.headless.opening() == (false, false))
        #expect(AgentWorkMode.headless.opening(activateRequested: true) == (false, false))
    }

    @Test func liveAlwaysComesToTheFront() {
        #expect(AgentWorkMode.live.opening(activateRequested: false) == (true, true))
    }

    @Test func visibleShowsAndComesForwardUnlessAskedNot() {
        #expect(AgentWorkMode.visible.opening() == (true, true))
        #expect(AgentWorkMode.visible.opening(activateRequested: false) == (true, false))
    }
}
