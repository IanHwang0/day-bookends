import DayBookendsCore
import Foundation
import Testing
@testable import DayBookends

@MainActor
struct InterruptedGreetingTests {
    private let morning = Calendar.current.date(bySettingHour: 9, minute: 0, second: 0, of: Date())!
    private let inUse = SessionSnapshot(isLocked: false, isOnConsole: true, isOverlayShowing: false)

    @Test(arguments: [SystemEventMonitor.Event.willSleep, .screenLocked])
    func aGreetingNobodySawComesBack(event: SystemEventMonitor.Event) {
        let rig = Rig()
        let rest = morning.addingTimeInterval(-7 * 3600)
        rig.store.restStartedAt = rest
        rig.controller.greetIfFirstUnlock(now: morning, session: inUse)
        #expect(rig.presenter.morningNotes.count == 1)
        rig.controller.handle(event)
        #expect(!rig.presenter.isShowing)
        #expect(rig.store.lastGreetingDayKey == nil)
        #expect(rig.store.restStartedAt == rest)
        rig.controller.greetIfFirstUnlock(now: morning.addingTimeInterval(600), session: inUse)
        #expect(rig.presenter.morningNotes.count == 2)
    }

    @Test(arguments: [SystemEventMonitor.Event.willSleep, .screenLocked])
    func aGreetingThatWasReadDoesNotComeBack(event: SystemEventMonitor.Event) {
        let rig = Rig()
        rig.controller.greetIfFirstUnlock(now: morning, session: inUse)
        rig.presenter.finishWriting()
        rig.controller.handle(event)
        rig.controller.greetIfFirstUnlock(now: morning.addingTimeInterval(600), session: inUse)
        #expect(rig.presenter.morningNotes.count == 1)
    }

    @Test func aGoodNightOverTheGreetingEndsIt() {
        let rig = Rig(tick: 5)
        rig.controller.greetIfFirstUnlock(now: morning, session: inUse)
        rig.controller.goodNightNow()
        rig.controller.handle(.willSleep)
        #expect(rig.store.lastGreetingDayKey != nil)
    }
}
