import DayBookendsCore
import Foundation
import Testing

/// "5 more minutes" pressed just before tonight's window closes.
struct LateSnoozeTests {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Seoul")!
        return calendar
    }
    private var plan: BedtimePlan { BedtimePlan(minuteOfDay: 23 * 60, calendar: calendar) }
    private func at(_ day: Int, _ hour: Int, _ minute: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }

    @Test func aSnoozePastTheWindowEndsTheNight() {
        let now = at(28, 1, 57)
        let decision = plan.decide(now: now, handled: nil, snoozedUntil: now.addingTimeInterval(300), lastGoodNightAt: nil)
        #expect(decision == .wait(until: at(28, 23, 0)))
    }

    @Test func aSnoozeInsideTheWindowStillComesBack() {
        let now = at(28, 1, 0)
        let until = now.addingTimeInterval(300)
        #expect(plan.decide(now: now, handled: nil, snoozedUntil: until, lastGoodNightAt: nil) == .wait(until: until))
    }

    /// The clock was set back a day after a snooze: that snooze means nothing now.
    @Test func aSnoozeFarAheadIsIgnored() {
        let decision = plan.decide(now: at(27, 23, 10), handled: nil, snoozedUntil: at(28, 23, 15), lastGoodNightAt: nil)
        #expect(decision == .show(until: at(28, 2, 0)))
    }

    /// "Not tonight" was pressed while the clock was wrongly set to a later day.
    @Test func anAnswerFromTheFutureIsIgnored() {
        let decision = plan.decide(now: at(27, 23, 10), handled: at(30, 23, 0), snoozedUntil: nil, lastGoodNightAt: nil)
        #expect(decision == .show(until: at(28, 2, 0)))
    }

    @Test func tonightsAnswerStillCounts() {
        let decision = plan.decide(now: at(27, 23, 0), handled: at(27, 23, 0), snoozedUntil: nil, lastGoodNightAt: nil)
        #expect(decision == .wait(until: at(28, 23, 0)))
    }
}
