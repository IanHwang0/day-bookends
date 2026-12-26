import XCTest
@testable import DayBookendsCore

/// Second-pass tests for the situations that break bookend apps in real use:
/// locked screens, fast user switching, overlapping events, waking the Mac in
/// the night, daylight saving time, lid closed during the countdown, and
/// sentences that change halfway through.
final class EdgeCaseTests: XCTestCase {
    private func calendar(_ zone: String) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: zone)!
        return calendar
    }

    private func date(_ cal: Calendar, _ y: Int, _ m: Int, _ d: Int, _ h: Int, _ min: Int = 0) -> Date {
        cal.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
    }

    // MARK: Session state

    func testLockedScreenNeverGreets() {
        let cal = calendar("Asia/Seoul")
        let gate = GreetingGate(calendar: cal)
        let locked = SessionSnapshot(isLocked: true, isOnConsole: true, isOverlayShowing: false)
        XCTAssertFalse(gate.decide(now: date(cal, 2026, 12, 27, 8), lastGreetingDayKey: nil, lastGoodNightAt: nil, isEnabled: true, session: locked))
    }

    func testOtherUserOnConsoleNeverGreets() {
        let cal = calendar("Asia/Seoul")
        let gate = GreetingGate(calendar: cal)
        let away = SessionSnapshot(isLocked: false, isOnConsole: false, isOverlayShowing: false)
        XCTAssertFalse(gate.decide(now: date(cal, 2026, 12, 27, 8), lastGreetingDayKey: nil, lastGoodNightAt: nil, isEnabled: true, session: away))
    }

    func testOverlayAlreadyShowingNeverGreetsTwice() {
        let cal = calendar("Asia/Seoul")
        let gate = GreetingGate(calendar: cal)
        let busy = SessionSnapshot(isLocked: false, isOnConsole: true, isOverlayShowing: true)
        XCTAssertFalse(gate.decide(now: date(cal, 2026, 12, 27, 8), lastGreetingDayKey: nil, lastGoodNightAt: nil, isEnabled: true, session: busy))
    }

    func testUnlockWakeAndSessionEventsTogetherGreetOnce() {
        let cal = calendar("Asia/Seoul")
        let gate = GreetingGate(calendar: cal)
        let store = InMemoryGreetingStore()
        var greetings = 0
        let now = date(cal, 2026, 12, 27, 8)
        for offset in [0.0, 0.4, 1.5] { // unlock, session active, display wake
            let t = now.addingTimeInterval(offset)
            if gate.decide(now: t, lastGreetingDayKey: store.lastGreetingDayKey, lastGoodNightAt: store.lastGoodNightAt,
                           isEnabled: true, session: .ready) {
                store.lastGreetingDayKey = gate.dayKey(for: t)
                greetings += 1
            }
        }
        XCTAssertEqual(greetings, 1)
    }

    // MARK: Waking in the night

    func testWakeSoonAfterGoodNightStaysQuietAndKeepsTheMorning() {
        let cal = calendar("Asia/Seoul")
        let gate = GreetingGate(dayStartHour: 4, calendar: cal)
        let goodNight = date(cal, 2026, 12, 27, 4, 10) // after the 4 AM day start
        let yesterday = gate.dayKey(for: date(cal, 2026, 12, 26, 9))
        // Checking the time at 5 AM: quiet.
        XCTAssertFalse(gate.decide(now: date(cal, 2026, 12, 27, 5), lastGreetingDayKey: yesterday,
                                   lastGoodNightAt: goodNight, isEnabled: true, session: .ready))
        // The real morning at 9 AM still greets.
        XCTAssertTrue(gate.decide(now: date(cal, 2026, 12, 27, 9), lastGreetingDayKey: yesterday,
                                  lastGoodNightAt: goodNight, isEnabled: true, session: .ready))
    }

    func testGoodNightInTheFutureIsIgnored() {
        // The clock was moved back after a good night was saved.
        let cal = calendar("Asia/Seoul")
        let gate = GreetingGate(calendar: cal)
        let now = date(cal, 2026, 12, 27, 9)
        XCTAssertTrue(gate.decide(now: now, lastGreetingDayKey: nil, lastGoodNightAt: now.addingTimeInterval(3600),
                                  isEnabled: true, session: .ready))
    }

    // MARK: Daylight saving time

    func testDaylightSavingSpringForward() {
        let cal = calendar("America/New_York")
        let gate = GreetingGate(dayStartHour: 4, calendar: cal)
        XCTAssertEqual(gate.dayKey(for: date(cal, 2027, 3, 14, 3, 30)), "2027-03-13")
        XCTAssertEqual(gate.dayKey(for: date(cal, 2027, 3, 14, 8)), "2027-03-14")
    }

    func testDaylightSavingFallBack() {
        let cal = calendar("America/New_York")
        let gate = GreetingGate(dayStartHour: 4, calendar: cal)
        XCTAssertEqual(gate.dayKey(for: date(cal, 2027, 11, 7, 1, 30)), "2027-11-06")
        XCTAssertEqual(gate.dayKey(for: date(cal, 2027, 11, 7, 6)), "2027-11-07")
    }

    // MARK: Countdown guard

    func testNightActionRunsRightAfterCountdown() {
        let start = Date(timeIntervalSinceReferenceDate: 1_000)
        XCTAssertTrue(NightActionGuard.mayRun(countdownStartedAt: start, countdownSeconds: 4, now: start.addingTimeInterval(4.2)))
    }

    func testNightActionRefusedAfterLidWasClosed() {
        let start = Date(timeIntervalSinceReferenceDate: 1_000)
        XCTAssertFalse(NightActionGuard.mayRun(countdownStartedAt: start, countdownSeconds: 4, now: start.addingTimeInterval(2 * 3600)))
    }

    func testNightActionRefusedWhenClockWentBack() {
        let start = Date(timeIntervalSinceReferenceDate: 1_000)
        XCTAssertFalse(NightActionGuard.mayRun(countdownStartedAt: start, countdownSeconds: 4, now: start.addingTimeInterval(-60)))
    }

    // MARK: Sentences that change

    func testSettlerWaitsThenActs() {
        let settler = TranscriptSettler(quietGap: 0.7)
        let matcher = SleepIntentMatcher()
        let changed = Date(timeIntervalSinceReferenceDate: 500)
        XCTAssertEqual(settler.decide(transcript: "I'm going to sleep", lastChange: changed, now: changed, matcher: matcher), .waitForQuiet)
        XCTAssertEqual(settler.decide(transcript: "I'm going to sleep", lastChange: changed, now: changed.addingTimeInterval(0.8), matcher: matcher), .act)
    }

    func testSettlerDropsSentenceThatTurnsNegative() {
        let settler = TranscriptSettler()
        let matcher = SleepIntentMatcher()
        let now = Date(timeIntervalSinceReferenceDate: 500)
        XCTAssertEqual(settler.decide(transcript: "sleep, no, not yet", lastChange: now, now: now.addingTimeInterval(2), matcher: matcher), .keepListening)
        XCTAssertEqual(settler.decide(transcript: "open Safari", lastChange: now, now: now.addingTimeInterval(2), matcher: matcher), .keepListening)
    }

    func testChangeOfMindPhrases() {
        let matcher = SleepIntentMatcher()
        XCTAssertFalse(matcher.matches("going to sleep, wait"))
        XCTAssertFalse(matcher.matches("good night, never mind"))
        XCTAssertFalse(matcher.matches("잘게 아니 취소"))
        XCTAssertFalse(matcher.matches("아직 안 잘래"))
        XCTAssertTrue(matcher.matches("okay good night"))
    }

    // MARK: Stores

    func testStoresKeepGoodNightTime() {
        let memory = InMemoryGreetingStore()
        let when = Date(timeIntervalSinceReferenceDate: 12_345)
        memory.lastGoodNightAt = when
        XCTAssertEqual(memory.lastGoodNightAt, when)

        let suite = "dayBookends.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = UserDefaultsGreetingStore(defaults: defaults)
        store.lastGoodNightAt = when
        XCTAssertEqual(UserDefaultsGreetingStore(defaults: defaults).lastGoodNightAt, when)
        store.lastGoodNightAt = nil
        XCTAssertNil(store.lastGoodNightAt)
    }

    // MARK: SVG files from real tools

    func testSVGWithNewlinesTabsAndSeveralSubpaths() throws {
        let d = "M 0,0\n\tL 10,10\r\nM 20 20 l 5 0 Z"
        XCTAssertEqual(try SVGPathParser.parse(d), [
            .move(PathPoint(x: 0, y: 0)), .line(PathPoint(x: 10, y: 10)),
            .move(PathPoint(x: 20, y: 20)), .line(PathPoint(x: 25, y: 20)), .close,
        ])
    }

    func testRelativeMoveAfterCloseStartsFromSubpathStart() throws {
        let result = try SVGPathParser.parse("M10 10 l10 0 z m5 5")
        XCTAssertEqual(result.last, .move(PathPoint(x: 15, y: 15)))
    }
}
