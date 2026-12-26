import Foundation
import Testing
@testable import DayBookends
import DayBookendsCore

private let seoul: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Asia/Seoul")!
    return calendar
}()

private func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
    seoul.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
}

@Suite struct BedtimePlanTests {
    let plan = BedtimePlan(minuteOfDay: 23 * 60 + 30, calendar: seoul)

    func decide(_ now: Date, handled: Date? = nil, snoozed: Date? = nil, night: Date? = nil) -> BedtimePlan.Decision {
        plan.decide(now: now, handled: handled, snoozedUntil: snoozed, lastGoodNightAt: night)
    }

    @Test func showsFromBedtimeUntilTheWindowCloses() {
        #expect(decide(at(27, 23, 29)) == .wait(until: at(27, 23, 30)))
        #expect(decide(at(27, 23, 30)) == .show(until: at(28, 2, 30)))
        #expect(decide(at(28, 2, 29)) == .show(until: at(28, 2, 30)))
        #expect(decide(at(28, 2, 30)) == .wait(until: at(28, 23, 30)))
    }

    @Test func answeredNightsStayQuiet() {
        #expect(decide(at(27, 23, 40), handled: at(27, 23, 30)) == .wait(until: at(28, 23, 30)))
        #expect(decide(at(28, 23, 30), handled: at(27, 23, 30)) == .show(until: at(29, 2, 30)))
        #expect(decide(at(27, 23, 40), night: at(27, 22, 50)) == .wait(until: at(28, 23, 30)))
        #expect(decide(at(27, 23, 40), night: at(27, 1)) == .show(until: at(28, 2, 30)))
    }

    @Test func snoozeWaits() {
        #expect(decide(at(27, 23, 32), snoozed: at(27, 23, 37)) == .wait(until: at(27, 23, 37)))
        #expect(decide(at(27, 23, 37), snoozed: at(27, 23, 37)) == .show(until: at(28, 2, 30)))
    }

    @Test func bedtimeAfterMidnightWorks() {
        let late = BedtimePlan(minuteOfDay: 60, calendar: seoul)
        #expect(late.decide(now: at(28, 1, 5), handled: nil, snoozedUntil: nil, lastGoodNightAt: at(27, 23)) == .wait(until: at(29, 1)))
        #expect(late.decide(now: at(28, 1, 5), handled: nil, snoozedUntil: nil, lastGoodNightAt: nil) == .show(until: at(28, 4)))
    }

    @Test func skippedHourStillGetsABedtime() {
        var newYork = Calendar(identifier: .gregorian)
        newYork.timeZone = TimeZone(identifier: "America/New_York")!
        // 2:30 does not exist on 2026-03-08.
        let noon = newYork.date(from: DateComponents(year: 2026, month: 3, day: 7, hour: 12))!
        let next = BedtimePlan(minuteOfDay: 150, calendar: newYork).nextBedtime(now: noon)
        #expect(newYork.dateComponents([.day, .hour], from: next) == DateComponents(day: 8, hour: 3))
    }
}

@MainActor
@Suite struct BedtimeReminderTests {
    final class Clock { var now = at(27, 23, 0); var wake: Date?; var isAway = false }
    let clock = Clock()
    let settings = DayBookendsSettings(defaults: MemoryDefaults())
    let store = InMemoryGreetingStore()
    let reminder: BedtimeReminder

    init() {
        settings.bedtimeEnabled = true
        settings.bedtimeMinute = 23 * 60 + 30
        reminder = BedtimeReminder(settings: settings, store: store, now: { [clock] in clock.now }, calendar: { seoul },
                                   isAway: { [clock] in clock.isAway },
                                   wakeAt: { [clock] date, _ in clock.wake = date })
    }

    func go(to date: Date) { clock.now = date; reminder.refresh() }

    @Test func eachNightGetsAllItsReminders() {
        reminder.start()
        go(to: at(27, 23, 30))
        #expect(reminder.isDue)
        go(to: at(27, 23, 31)) // Unanswered once, then good night.
        store.lastGoodNightAt = at(27, 23, 35)
        go(to: at(27, 23, 41))
        // The next night still shows three times.
        for minute in [30, 41, 52] {
            go(to: at(28, 23, minute))
            #expect(reminder.isDue, "23:\(minute)")
            go(to: at(28, 23, minute + 1))
            #expect(!reminder.isDue)
        }
    }

    @Test func aLockedMacSavesTheReminder() {
        reminder.start()
        clock.isAway = true
        for minute in [30, 41, 52] {
            go(to: at(27, 23, minute))
            #expect(!reminder.isDue)
        }
        #expect(clock.wake == at(28, 2, 30))
        clock.isAway = false
        go(to: at(28, 0, 15))
        #expect(reminder.isDue)
    }

    @Test func leavingWhileItIsUpDoesNotCount() {
        reminder.start()
        go(to: at(27, 23, 30))
        reminder.ownerLeft()
        #expect(!reminder.isDue)
        go(to: at(27, 23, 50))
        #expect(reminder.isDue)
    }

    @Test func offByDefault() {
        #expect(!DayBookendsSettings(defaults: MemoryDefaults()).bedtimeEnabled)
    }

    @Test func becomesDueAndSnoozes() {
        reminder.start()
        #expect(!reminder.isDue)
        #expect(clock.wake == at(27, 23, 30))
        go(to: at(27, 23, 30))
        #expect(reminder.isDue)
        reminder.snooze()
        #expect(!reminder.isDue)
        #expect(clock.wake == at(27, 23, 35))
        go(to: at(27, 23, 35))
        #expect(reminder.isDue)
        reminder.skipTonight()
        #expect(!reminder.isDue)
        #expect(clock.wake == at(28, 23, 30))
    }

    @Test func unansweredReminderGivesUpAfterThreeTries() {
        clock.now = at(27, 23, 30)
        reminder.start()
        for shown in 1...3 {
            #expect(reminder.isDue, "show \(shown)")
            go(to: clock.wake!)
            #expect(!reminder.isDue)
            if shown < 3 { go(to: clock.wake!) }
        }
        #expect(clock.wake == at(28, 23, 30))
    }

    @Test func choosingATimeJustPassedWaitsForTomorrow() {
        reminder.start()
        settings.bedtimeMinute = 22 * 60 + 30
        #expect(!reminder.isDue)
        #expect(clock.wake == at(28, 22, 30))
        settings.bedtimeEnabled = false
        #expect(clock.wake == nil)
    }

    @Test func goodNightAnswersTheReminder() {
        clock.now = at(27, 23, 31)
        reminder.start()
        store.lastGoodNightAt = clock.now
        reminder.refresh()
        #expect(!reminder.isDue)
    }

    @Test func realTimerFires() async {
        let timer = WallClockTimer()
        var fired = 0
        timer.schedule(at: Date().addingTimeInterval(5)) { fired += 100 }
        timer.schedule(at: Date().addingTimeInterval(0.05)) { fired += 1 }
        #expect(await eventually { fired == 1 })
    }

    @Test func pickerRoundTrips() {
        for minute in [0, 90, 1410, 1439] {
            #expect(DayBookendsSettingsView.minute(of: DayBookendsSettingsView.date(minute: minute)) == minute)
        }
    }
}

@MainActor
@Suite struct ListenerProblemTests {
    @Test func silenceIsNotAFault() {
        #expect(NightListener.problem(from: NSError(domain: "kAFAssistantErrorDomain", code: 1110)) == nil)
        #expect(NightListener.problem(from: NSError(domain: "kLSRErrorDomain", code: 102)) != nil)
    }

    @Test func recognitionFaultIsShownButAHeardPhraseWins() {
        let rig = Rig()
        rig.controller.startListening(dryRun: true)
        rig.listener.onFinish?(NightListener.ListenError.recognition("x"))
        #expect(rig.controller.nightState == .failed("음성을 알아듣는 중에 문제가 생겼어요. x"))
        rig.controller.startListening(dryRun: true)
        rig.listener.onTranscript?("잘게")
        rig.listener.onFinish?(NightListener.ListenError.recognition("x"))
        #expect(rig.controller.nightState == .confirming(secondsLeft: 2))
        rig.controller.cancelNight()
    }
}

@MainActor
@Suite struct RestNoteTests {
    @Test func saysHoursAndMinutesOnlyForARealNight() {
        func note(_ hours: Double) -> String? {
            RestNote.text(restStartedAt: at(27, 0), now: at(27, 0).addingTimeInterval(hours * 3600))
        }
        #expect(note(7.2) == "7시간 12분 쉬었어요")
        #expect(note(8) == "8시간 쉬었어요")
        #expect(note(2.9) == nil)
        #expect(note(14.1) == nil)
        #expect(note(-1) == nil)
        #expect(RestNote.text(restStartedAt: nil, now: at(27, 8)) == nil)
    }

    @Test func morningScreenGetsTheNoteUnlessTurnedOff() {
        let rig = Rig()
        rig.store.restStartedAt = Date().addingTimeInterval(-8 * 3600 - 5)
        rig.controller.previewMorning()
        rig.controller.stop()
        rig.settings.showsRest = false
        rig.controller.previewMorning()
        #expect(rig.presenter.morningNotes == ["8시간 쉬었어요", nil])
    }

    private let atTheMac = SessionSnapshot(isLocked: false, isOnConsole: true, isOverlayShowing: false)
    private let lockScreen = SessionSnapshot(isLocked: true, isOnConsole: true, isOverlayShowing: false)

    @Test func theMorningAfterAQuietNightShowsTheRest() {
        let rig = Rig()
        rig.store.lastGoodNightAt = at(26, 23)
        rig.store.restStartedAt = at(26, 23)
        // The screen lit up in the night, but nobody unlocked it.
        rig.controller.greetIfFirstUnlock(now: at(27, 3), session: lockScreen)
        rig.controller.greetIfFirstUnlock(now: at(27, 7), session: atTheMac)
        #expect(rig.presenter.morningNotes == ["8시간 쉬었어요"])
        #expect(rig.store.restStartedAt == nil)
    }

    @Test func usingTheMacAfterGoodNightIsNotRest() {
        let rig = Rig()
        rig.store.lastGoodNightAt = at(26, 23)
        rig.store.restStartedAt = at(26, 23)
        rig.controller.greetIfFirstUnlock(now: at(26, 23, 10), session: atTheMac)
        rig.controller.greetIfFirstUnlock(now: at(27, 7), session: atTheMac)
        #expect(rig.presenter.morningNotes == [nil])
    }

    @Test func aRealGoodNightStartsTheRest() async {
        let rig = Rig()
        rig.controller.goodNightNow()
        #expect(await eventually { rig.store.restStartedAt != nil })
        #expect(rig.store.restStartedAt == rig.store.lastGoodNightAt)
    }
}
