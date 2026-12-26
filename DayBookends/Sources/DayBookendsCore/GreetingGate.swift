import Foundation

/// Decides whether the morning greeting should play for an unlock.
///
/// A "bookend day" starts at `dayStartHour` (4 AM by default), so unlocking the
/// Mac at 1 AM still counts as the night before and does not use up tomorrow's
/// greeting.
public struct GreetingGate: Sendable {
    /// Hour (0...23) at which a new bookend day begins.
    public let dayStartHour: Int
    public let calendar: Calendar

    public init(dayStartHour: Int = 4, calendar: Calendar = .current) {
        self.dayStartHour = min(max(dayStartHour, 0), 23)
        self.calendar = calendar
    }

    /// A stable key such as "2026-12-27" for the bookend day that contains `date`.
    public func dayKey(for date: Date) -> String {
        // Compare the wall clock instead of subtracting hours, which lands on the
        // wrong day on the morning the clocks change.
        let isBeforeDayStart = calendar.component(.hour, from: date) < dayStartHour
        let shifted = isBeforeDayStart ? calendar.date(byAdding: .day, value: -1, to: date) ?? date : date
        let parts = calendar.dateComponents([.year, .month, .day], from: shifted)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    /// True when the greeting is on and has not played yet in this bookend day.
    public func shouldGreet(now: Date, lastGreetingDayKey: String?, isEnabled: Bool) -> Bool {
        guard isEnabled else { return false }
        return lastGreetingDayKey != dayKey(for: now)
    }

    /// The full rule used on every wake, unlock and login event.
    ///
    /// On top of `shouldGreet`, it stays quiet when:
    /// - the screen is still locked or another user is on the console (fast user switching),
    /// - an overlay is already up (wake, unlock and login often arrive together),
    /// - the owner said good night less than `restAfterGoodNight` ago. Waking the
    ///   Mac at 4:30 AM after a 4:10 AM good night is not a morning. Nothing is
    ///   recorded then, so the real morning unlock still gets its greeting.
    public func decide(now: Date,
                       lastGreetingDayKey: String?,
                       lastGoodNightAt: Date?,
                       isEnabled: Bool,
                       session: SessionSnapshot,
                       restAfterGoodNight: TimeInterval = 3 * 60 * 60) -> Bool {
        guard session.isOnConsole, !session.isLocked, !session.isOverlayShowing else { return false }
        if let lastGoodNightAt {
            let elapsed = now.timeIntervalSince(lastGoodNightAt)
            if elapsed >= 0 && elapsed < restAfterGoodNight { return false }
        }
        return shouldGreet(now: now, lastGreetingDayKey: lastGreetingDayKey, isEnabled: isEnabled)
    }
}

/// What the Mac looks like at the moment an event arrives.
public struct SessionSnapshot: Equatable, Sendable {
    public var isLocked: Bool
    public var isOnConsole: Bool
    public var isOverlayShowing: Bool

    public init(isLocked: Bool, isOnConsole: Bool, isOverlayShowing: Bool) {
        self.isLocked = isLocked
        self.isOnConsole = isOnConsole
        self.isOverlayShowing = isOverlayShowing
    }

    public static let ready = SessionSnapshot(isLocked: false, isOnConsole: true, isOverlayShowing: false)
}

/// Last check before the night action runs.
///
/// If the lid was closed during the countdown, the countdown task resumes when
/// the Mac wakes, possibly hours later. Without this check that wake would
/// immediately sleep or shut down the Mac again.
public enum NightActionGuard {
    public static func mayRun(countdownStartedAt start: Date,
                              countdownSeconds: Int,
                              now: Date,
                              slack: TimeInterval = 3) -> Bool {
        let elapsed = now.timeIntervalSince(start)
        return elapsed >= 0 && elapsed <= Double(countdownSeconds) + slack
    }

    /// True when the Mac slept during the countdown. `awake` counts only time the
    /// Mac was awake. If it did not sleep, the owner is still waiting in front of a
    /// Mac that froze for a moment, and should be told that good night was cancelled.
    public static func slept(wall: TimeInterval, awake: TimeInterval) -> Bool {
        wall - awake > 1
    }
}

/// The words the lettering writes.
public enum GreetingPhrase {
    public static let morning = "good morning"
    public static let afternoon = "good afternoon"
    public static let evening = "good evening"
    public static let night = "good night"

    /// With `timeAware` on, a first unlock at 3 PM says "good afternoon" instead
    /// of a slightly odd "good morning".
    ///
    /// Someone whose day starts at 3 AM is up early, so morning starts then too.
    /// A day starting at midnight says nothing about when they get up: an unlock
    /// at 00:30 is more likely a late night, so it keeps the usual 4 AM.
    public static func firstUnlockText(hour: Int, timeAware: Bool, dayStartHour: Int = 4) -> String {
        guard timeAware else { return morning }
        let morningStart = (1...4).contains(dayStartHour) ? dayStartHour : 4
        switch hour {
        case morningStart..<12: return morning
        case 12..<18: return afternoon
        default: return evening
        }
    }
}
