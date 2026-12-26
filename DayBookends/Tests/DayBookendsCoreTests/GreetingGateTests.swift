import Foundation
import Testing
@testable import DayBookendsCore

@Suite struct GreetingGateTests {
    private var seoul: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Seoul")!
        return calendar
    }

    private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        seoul.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
    }

    @Test func firstUnlockEverGreets() {
        let gate = GreetingGate(dayStartHour: 4, calendar: seoul)
        #expect(gate.shouldGreet(now: date(2026, 12, 27, 8), lastGreetingDayKey: nil, isEnabled: true))
    }

    @Test func secondUnlockSameDayDoesNotGreet() {
        let gate = GreetingGate(dayStartHour: 4, calendar: seoul)
        let key = gate.dayKey(for: date(2026, 12, 27, 8))
        #expect(!gate.shouldGreet(now: date(2026, 12, 27, 13, 30), lastGreetingDayKey: key, isEnabled: true))
        #expect(!gate.shouldGreet(now: date(2026, 12, 27, 23, 59), lastGreetingDayKey: key, isEnabled: true))
    }

    @Test func unlockBeforeDayStartCountsAsPreviousDay() {
        let gate = GreetingGate(dayStartHour: 4, calendar: seoul)
        #expect(gate.dayKey(for: date(2026, 12, 27, 2, 30)) == "2026-12-26")
        #expect(gate.dayKey(for: date(2026, 12, 27, 4, 0)) == "2026-12-27")
        // Greeted at 9 AM on the 26th, stayed up until 2:30 AM: no second greeting.
        let key = gate.dayKey(for: date(2026, 12, 26, 9))
        #expect(!gate.shouldGreet(now: date(2026, 12, 27, 2, 30), lastGreetingDayKey: key, isEnabled: true))
    }

    @Test func nextMorningGreetsAgain() {
        let gate = GreetingGate(dayStartHour: 4, calendar: seoul)
        let key = gate.dayKey(for: date(2026, 12, 26, 9))
        #expect(gate.shouldGreet(now: date(2026, 12, 27, 7, 45), lastGreetingDayKey: key, isEnabled: true))
    }

    @Test func yearBoundary() {
        let gate = GreetingGate(dayStartHour: 4, calendar: seoul)
        #expect(gate.dayKey(for: date(2027, 1, 1, 1)) == "2026-12-31")
        #expect(gate.dayKey(for: date(2027, 1, 1, 6)) == "2027-01-01")
    }

    @Test func disabledNeverGreets() {
        let gate = GreetingGate(dayStartHour: 4, calendar: seoul)
        #expect(!gate.shouldGreet(now: date(2026, 12, 27, 8), lastGreetingDayKey: nil, isEnabled: false))
    }

    @Test func dayStartHourIsClamped() {
        #expect(GreetingGate(dayStartHour: 30, calendar: seoul).dayStartHour == 23)
        #expect(GreetingGate(dayStartHour: -2, calendar: seoul).dayStartHour == 0)
    }

    @Test func midnightDayStart() {
        let gate = GreetingGate(dayStartHour: 0, calendar: seoul)
        #expect(gate.dayKey(for: date(2026, 12, 27, 0, 10)) == "2026-12-27")
    }

    @Test func inMemoryStoreRoundTrip() {
        let store = InMemoryGreetingStore()
        #expect(store.lastGreetingDayKey == nil)
        store.lastGreetingDayKey = "2026-12-27"
        #expect(store.lastGreetingDayKey == "2026-12-27")
    }

    @Test func userDefaultsStoreRoundTripAndClear() {
        let defaults = MemoryDefaults()
        let store = UserDefaultsGreetingStore(defaults: defaults)
        store.lastGreetingDayKey = "2026-12-27"
        #expect(UserDefaultsGreetingStore(defaults: defaults).lastGreetingDayKey == "2026-12-27")
        store.lastGreetingDayKey = nil
        #expect(store.lastGreetingDayKey == nil)
    }

    @Test func timeAwarePhrase() {
        #expect(GreetingPhrase.firstUnlockText(hour: 7, timeAware: true) == "good morning")
        #expect(GreetingPhrase.firstUnlockText(hour: 14, timeAware: true) == "good afternoon")
        #expect(GreetingPhrase.firstUnlockText(hour: 20, timeAware: true) == "good evening")
        #expect(GreetingPhrase.firstUnlockText(hour: 2, timeAware: true) == "good evening")
        #expect(GreetingPhrase.firstUnlockText(hour: 20, timeAware: false) == "good morning")
    }

    @Test func morningStartsWhenTheOwnersDayDoes() {
        func text(_ hour: Int, _ start: Int) -> String {
            GreetingPhrase.firstUnlockText(hour: hour, timeAware: true, dayStartHour: start)
        }
        #expect(text(3, 3) == "good morning")
        #expect(text(2, 3) == "good evening")
        // Later starts and midnight keep the usual 4 AM.
        #expect(text(7, 9) == "good morning")
        #expect(text(0, 0) == "good evening")
    }
}
