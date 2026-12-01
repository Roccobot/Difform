import Foundation
import Testing
@testable import DifformCore

/// Comparsa: after 'Retry' the loading animation flashed for two frames. It now appears only
/// after a second, and once there it stays at least half a second.
@Suite("Loading pacing")
struct LoadingPacingTests {
    private let start = Date(timeIntervalSinceReferenceDate: 1_000)

    @Test func theAnimationWaitsASecondAndStaysHalfASecond() {
        #expect(LoadingPacing.delay == 1.0)
        #expect(LoadingPacing.minimumShown == 0.5)
    }

    @Test func aResultBeforeTheAnimationShowsAtOnce() {
        #expect(LoadingPacing.hold(shownAt: nil, now: start) == 0)
    }

    @Test func aResultRightAfterTheAnimationAppearedWaitsForTheRest() {
        let hold = LoadingPacing.hold(shownAt: start, now: start.addingTimeInterval(0.05))
        #expect(abs(hold - 0.45) < 0.000_001)
    }

    @Test func aResultAfterTheMinimumShowsAtOnce() {
        #expect(LoadingPacing.hold(shownAt: start, now: start.addingTimeInterval(0.5)) == 0)
        #expect(LoadingPacing.hold(shownAt: start, now: start.addingTimeInterval(3)) == 0)
    }
}
