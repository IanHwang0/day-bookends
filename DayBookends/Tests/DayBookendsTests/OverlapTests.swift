import Foundation
import Testing
@testable import DayBookends
@testable import DayBookendsCore

/// What happens when two bookends want the Mac at the same moment.
@MainActor
@Suite struct OverlapTests {
    private let morning = Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 27, hour: 8))!

    @Test func theMorningWaitsWhileTheMoonIsListening() {
        let rig = Rig()
        rig.controller.startListening()
        rig.controller.greetIfFirstUnlock(now: morning, session: .ready)
        #expect(rig.presenter.morningNotes.isEmpty)
        // Not marked as greeted, so it can still show afterwards.
        #expect(rig.store.lastGreetingDayKey == nil)
        rig.controller.cancelNight()
        rig.controller.greetIfFirstUnlock(now: morning, session: .ready)
        #expect(rig.presenter.morningNotes.count == 1)
    }

    @Test func aPreviewCannotReplaceARealGoodNight() async {
        let rig = Rig(tick: 0.05)
        rig.controller.goodNightNow()
        rig.controller.previewNight()
        #expect(await eventually { rig.power.performed == [.sleep] })
    }

    @Test func aPreviewCannotReplaceARealGoodNightWhileItDissolves() async {
        let rig = Rig()
        rig.presenter.holdsDissolve = true
        rig.controller.goodNightNow()
        #expect(await eventually { rig.presenter.isDissolving })
        rig.controller.previewNight()
        rig.presenter.finishDissolve()
        #expect(await eventually { rig.power.performed == [.sleep] })
    }

    @Test func aNightPreviewLeavesTheMorningGreetingAlone() {
        let rig = Rig()
        rig.controller.greetIfFirstUnlock(now: morning, session: .ready)
        rig.controller.previewNight()
        #expect(rig.presenter.countdowns.isEmpty)
        #expect(rig.controller.nightState == .idle)
    }

    @Test func voiceOverGetsTheLongestCountdown() async {
        let rig = Rig(voiceOver: true)
        rig.controller.goodNightNow()
        #expect(rig.controller.nightState == .confirming(secondsLeft: 10))
        #expect(await eventually { rig.power.performed == [.sleep] })
    }
}
