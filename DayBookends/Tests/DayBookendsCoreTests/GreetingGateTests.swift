import XCTest
@testable import DayBookendsCore

final class GreetingGateTests: XCTestCase {
    private var seoul: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Seoul")!
        return calendar
    }

    private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        seoul.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
    }

    func testFirstUnlockEverGreets() {
        let gate = GreetingGate(dayStartHour: 4, calendar: seoul)
        XCTAssertTrue(gate.shouldGreet(now: date(2026, 12, 27, 8), lastGreetingDayKey: nil, isEnabled: true))
    }

    func testSecondUnlockSameDayDoesNotGreet() {
        let gate = GreetingGate(dayStartHour: 4, calendar: seoul)
        let key = gate.dayKey(for: date(2026, 12, 27, 8))
        XCTAssertFalse(gate.shouldGreet(now: date(2026, 12, 27, 13, 30), lastGreetingDayKey: key, isEnabled: true))
        XCTAssertFalse(gate.shouldGreet(now: date(2026, 12, 27, 23, 59), lastGreetingDayKey: key, isEnabled: true))
    }

    func testUnlockBeforeDayStartCountsAsPreviousDay() {
        let gate = GreetingGate(dayStartHour: 4, calendar: seoul)
        XCTAssertEqual(gate.dayKey(for: date(2026, 12, 27, 2, 30)), "2026-12-26")
        XCTAssertEqual(gate.dayKey(for: date(2026, 12, 27, 4, 0)), "2026-12-27")
        // Greeted at 9 AM on the 26th, stayed up until 2:30 AM: no second greeting.
        let key = gate.dayKey(for: date(2026, 12, 26, 9))
        XCTAssertFalse(gate.shouldGreet(now: date(2026, 12, 27, 2, 30), lastGreetingDayKey: key, isEnabled: true))
    }

    func testNextMorningGreetsAgain() {
        let gate = GreetingGate(dayStartHour: 4, calendar: seoul)
        let key = gate.dayKey(for: date(2026, 12, 26, 9))
        XCTAssertTrue(gate.shouldGreet(now: date(2026, 12, 27, 7, 45), lastGreetingDayKey: key, isEnabled: true))
    }

    func testYearBoundary() {
        let gate = GreetingGate(dayStartHour: 4, calendar: seoul)
        XCTAssertEqual(gate.dayKey(for: date(2027, 1, 1, 1)), "2026-12-31")
        XCTAssertEqual(gate.dayKey(for: date(2027, 1, 1, 6)), "2027-01-01")
    }

    func testDisabledNeverGreets() {
        let gate = GreetingGate(dayStartHour: 4, calendar: seoul)
        XCTAssertFalse(gate.shouldGreet(now: date(2026, 12, 27, 8), lastGreetingDayKey: nil, isEnabled: false))
    }

    func testDayStartHourIsClamped() {
        XCTAssertEqual(GreetingGate(dayStartHour: 30, calendar: seoul).dayStartHour, 23)
        XCTAssertEqual(GreetingGate(dayStartHour: -2, calendar: seoul).dayStartHour, 0)
    }

    func testMidnightDayStart() {
        let gate = GreetingGate(dayStartHour: 0, calendar: seoul)
        XCTAssertEqual(gate.dayKey(for: date(2026, 12, 27, 0, 10)), "2026-12-27")
    }

    func testInMemoryStoreRoundTrip() {
        let store = InMemoryGreetingStore()
        XCTAssertNil(store.lastGreetingDayKey)
        store.lastGreetingDayKey = "2026-12-27"
        XCTAssertEqual(store.lastGreetingDayKey, "2026-12-27")
    }

    func testUserDefaultsStoreRoundTripAndClear() {
        let suite = "dayBookends.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = UserDefaultsGreetingStore(defaults: defaults)
        store.lastGreetingDayKey = "2026-12-27"
        XCTAssertEqual(UserDefaultsGreetingStore(defaults: defaults).lastGreetingDayKey, "2026-12-27")
        store.lastGreetingDayKey = nil
        XCTAssertNil(store.lastGreetingDayKey)
    }

    func testTimeAwarePhrase() {
        XCTAssertEqual(GreetingPhrase.firstUnlockText(hour: 7, timeAware: true), "good morning")
        XCTAssertEqual(GreetingPhrase.firstUnlockText(hour: 14, timeAware: true), "good afternoon")
        XCTAssertEqual(GreetingPhrase.firstUnlockText(hour: 20, timeAware: true), "good evening")
        XCTAssertEqual(GreetingPhrase.firstUnlockText(hour: 2, timeAware: true), "good evening")
        XCTAssertEqual(GreetingPhrase.firstUnlockText(hour: 20, timeAware: false), "good morning")
    }
}
