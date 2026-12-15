import Foundation
import Testing
@testable import AgentNotchCore

@Suite struct LiveStripAutoHideTests {
    private let t0 = Date(timeIntervalSince1970: 1_792_900_000)

    @MainActor
    @Test func defaultDurationMatchesFinishFlash() {
        #expect(LiveStripAutoHide.defaultDuration == 5)
        #expect(SessionStore.finishFlash == LiveStripAutoHide.defaultDuration)
    }

    @Test func collapsesAfterFiveSecondsWhenPointerIsOutside() {
        var timer = LiveStripAutoHide()
        #expect(timer.deadline == nil)
        #expect(!timer.shouldCollapse(now: t0, pointerInside: false))

        timer.arm(at: t0)
        #expect(timer.deadline == t0.addingTimeInterval(5))
        #expect(timer.remaining(now: t0.addingTimeInterval(2)) == 3)
        #expect(!timer.shouldCollapse(now: t0.addingTimeInterval(4.99), pointerInside: false))
        #expect(timer.shouldCollapse(now: t0.addingTimeInterval(5), pointerInside: false))
        #expect(timer.shouldCollapse(now: t0.addingTimeInterval(8), pointerInside: false))
    }

    @Test func rearmingResetsCountdownOnNewAttentionEvent() {
        var timer = LiveStripAutoHide()
        timer.arm(at: t0)
        timer.arm(at: t0.addingTimeInterval(3))

        #expect(timer.deadline == t0.addingTimeInterval(8))
        #expect(!timer.shouldCollapse(now: t0.addingTimeInterval(5), pointerInside: false))
        #expect(!timer.shouldCollapse(now: t0.addingTimeInterval(7.99), pointerInside: false))
        #expect(timer.shouldCollapse(now: t0.addingTimeInterval(8), pointerInside: false))
    }

    @Test func defersWhilePointerIsInsideAndCollapsesOncePointerLeaves() {
        var timer = LiveStripAutoHide()
        timer.arm(at: t0)

        // Pointer enters right before expiry: do not snatch the strip away.
        #expect(!timer.shouldCollapse(now: t0.addingTimeInterval(5), pointerInside: true))
        #expect(!timer.shouldCollapse(now: t0.addingTimeInterval(5.1), pointerInside: true))
        // Deadline remains expired, so leaving before hover expands collapses immediately.
        #expect(timer.deadline == t0.addingTimeInterval(5))
        #expect(timer.shouldCollapse(now: t0.addingTimeInterval(5.12), pointerInside: false))
    }

    @Test func disarmClearsDeadline() {
        var timer = LiveStripAutoHide()
        timer.arm(at: t0)
        timer.disarm()

        #expect(timer.deadline == nil)
        #expect(timer.remaining(now: t0) == nil)
        #expect(!timer.shouldCollapse(now: t0.addingTimeInterval(10), pointerInside: false))
    }

    @Test func disabledPinModeNeverArmsOrCollapses() {
        var timer = LiveStripAutoHide(enabled: false)
        timer.arm(at: t0)

        #expect(timer.deadline == nil)
        #expect(timer.remaining(now: t0) == nil)
        #expect(!timer.shouldCollapse(now: t0.addingTimeInterval(10), pointerInside: false))
    }
}
