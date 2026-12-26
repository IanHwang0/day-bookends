import Foundation

/// Decides when the "time for bed" reminder is up. Pure: the caller passes the clock.
public struct BedtimePlan: Sendable {
    public enum Decision: Equatable, Sendable {
        /// Show the reminder; ask again at `until`, when tonight's window closes.
        case show(until: Date)
        /// Nothing now; ask again at this moment.
        case wait(until: Date)
    }

    /// Minutes after midnight, 0..<1440.
    public let minuteOfDay: Int
    /// How long after bedtime a missed reminder is still worth showing.
    public let window: TimeInterval
    public let calendar: Calendar

    public init(minuteOfDay: Int, window: TimeInterval = 3 * 60 * 60, calendar: Calendar = .current) {
        self.minuteOfDay = min(max(minuteOfDay, 0), 24 * 60 - 1)
        self.window = window
        self.calendar = calendar
    }

    /// The most recent bedtime at or before `now`.
    public func lastBedtime(now: Date) -> Date {
        find(after: now.addingTimeInterval(1), .backward)
    }

    public func nextBedtime(now: Date) -> Date {
        find(after: now, .forward)
    }

    private func find(after date: Date, _ direction: Calendar.SearchDirection) -> Date {
        let time = DateComponents(hour: minuteOfDay / 60, minute: minuteOfDay % 60, second: 0)
        return calendar.nextDate(after: date, matching: time, matchingPolicy: .nextTime, direction: direction)
            ?? date.addingTimeInterval(direction == .forward ? 86_400 : -86_400)
    }

    /// - Parameters:
    ///   - handled: the bedtime the owner already answered with "not tonight".
    ///   - lastGoodNightAt: a good night shortly before or after bedtime also counts as answered.
    public func decide(now: Date, handled: Date?, snoozedUntil: Date?, lastGoodNightAt: Date?) -> Decision {
        let bedtime = lastBedtime(now: now)
        let end = bedtime.addingTimeInterval(window)
        let next = nextBedtime(now: now)
        guard now < end else { return .wait(until: next) }
        if let handled, handled >= bedtime, handled <= now { return .wait(until: next) }
        if let lastGoodNightAt, lastGoodNightAt <= now, lastGoodNightAt >= bedtime.addingTimeInterval(-window) {
            return .wait(until: next)
        }
        // Snoozes last minutes. One hours ahead was left behind by a clock change.
        if let snoozedUntil, snoozedUntil > now, snoozedUntil < now.addingTimeInterval(60 * 60) {
            return .wait(until: snoozedUntil < end ? snoozedUntil : next)
        }
        return .show(until: end)
    }
}
