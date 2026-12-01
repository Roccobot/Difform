import Testing
@testable import DifformCore

/// Bivio-04: ⌥⇥ among the open comparisons, and the suggestion to turn on the panels.
@Suite("Comparison switcher")
struct ComparisonSwitcherTests {
    @Test func theFirstTabChoosesTheComparisonUsedBefore() {
        #expect(SwitcherCycle(count: 1, backward: false) == nil)
        var cycle = SwitcherCycle(count: 3, backward: false)!
        #expect(cycle.index == 1)
        cycle.step(backward: false)
        #expect(cycle.index == 2)
        cycle.step(backward: false)
        #expect(cycle.index == 0)
        cycle.step(backward: true)
        #expect(cycle.index == 2)
        #expect(SwitcherCycle(count: 3, backward: true)!.index == 2)
    }

    @Test func comparisonsGoInTheOrderOfUse() {
        var order = RecentOrder()
        order.touch("a"); order.touch("b"); order.touch("c"); order.touch("a")
        #expect(order.sorted(["a", "b", "c", "d"]) == ["a", "c", "b", "d"])
        order.forget("c")
        #expect(order.sorted(["b", "c", "a"]) == ["a", "b", "c"])
    }

    @Test func theGridIsSquareish() {
        #expect(SwitcherCycle.columns(count: 2) == 2)
        #expect(SwitcherCycle.columns(count: 9) == 3)
        #expect(SwitcherCycle.columns(count: 10) == 4)
        #expect(SwitcherCycle.columns(count: 40) == 4)
    }

    @Test func thePanelsAreSuggestedOnceAtTheEighthWindow() {
        #expect(!PanelsSuggestion.shouldAsk(openWindows: 7, panelsOn: false, alreadyAsked: false))
        #expect(PanelsSuggestion.shouldAsk(openWindows: 8, panelsOn: false, alreadyAsked: false))
        #expect(!PanelsSuggestion.shouldAsk(openWindows: 8, panelsOn: true, alreadyAsked: false))
        #expect(!PanelsSuggestion.shouldAsk(openWindows: 9, panelsOn: false, alreadyAsked: true))
    }
}
