import Combine
import DayBookendsCore
import Foundation

/// Raises `isDue` at bedtime. Holds one wall-clock timer at a time and never polls.
@MainActor
public final class BedtimeReminder: ObservableObject {
    /// True while the owner should see "time for bed".
    @Published public private(set) var isDue = false

    /// Snooze length for the button.
    public static let snoozeMinutes = 5
    /// An unanswered reminder closes itself, so it can't sit on a film or a
    /// presentation, and comes back a few times before giving up for the night.
    static let unansweredSeconds: TimeInterval = 60
    static let retryMinutes = 10
    static let showsPerNight = 3

    private let settings: DayBookendsSettings
    private let store: GreetingStore
    private let now: () -> Date
    private let calendar: () -> Calendar
    /// Locked, or another user is on screen: nobody could see the reminder.
    private let isAway: () -> Bool
    /// Replaces the pending wake-up; nil clears it.
    private let wakeAt: (Date?, @escaping @MainActor () -> Void) -> Void
    private var snoozedUntil: Date?
    private var shownAt: Date?
    private var unanswered = 0
    /// The bedtime that `shownAt` and `unanswered` belong to.
    private var countedBedtime: Date?
    private var running = false
    private var subscription: AnyCancellable?

    init(settings: DayBookendsSettings, store: GreetingStore,
         now: @escaping () -> Date = Date.init,
         calendar: @escaping () -> Calendar = { .current },
         isAway: @escaping () -> Bool = { ScreenLockState.isLocked || !ScreenLockState.isOnConsole },
         wakeAt: ((Date?, @escaping @MainActor () -> Void) -> Void)? = nil) {
        self.settings = settings
        self.store = store
        self.now = now
        self.calendar = calendar
        self.isAway = isAway
        let timer = WallClockTimer()
        self.wakeAt = wakeAt ?? { date, action in timer.schedule(at: date, action) }
    }

    func start() {
        guard !running else { return }
        running = true
        subscription = settings.$bedtimeEnabled.combineLatest(settings.$bedtimeMinute)
            .dropFirst()
            .sink { [weak self] enabled, minute in
                MainActor.assumeIsolated { self?.settingsChanged(enabled: enabled, minute: minute) }
            }
        refresh()
    }

    func stop() {
        running = false
        subscription = nil
        shownAt = nil
        isDue = false
        wakeAt(nil) {}
    }

    public func snooze() {
        guard isDue else { return }
        unanswered = 0
        snoozedUntil = now().addingTimeInterval(Double(Self.snoozeMinutes) * 60)
        refresh()
    }

    /// No more reminders until tomorrow's bedtime.
    public func skipTonight() {
        guard isDue else { return }
        finishTonight()
        refresh()
    }

    /// The Mac locked, slept or changed user. A reminder nobody could answer does
    /// not count, and is back when the owner is.
    func ownerLeft() { show(false) }

    /// Call after anything that may change the answer: wake, unlock, a clock change, a good night.
    func refresh() {
        guard running else { return }
        update(enabled: settings.bedtimeEnabled, minute: settings.bedtimeMinute)
    }

    private func settingsChanged(enabled: Bool, minute: Int) {
        // Picking a time that has just passed must not fire at once.
        store.handledBedtime = plan(minute).lastBedtime(now: now())
        snoozedUntil = nil
        unanswered = 0
        // @Published sends before storing, so use the new values passed in.
        update(enabled: enabled, minute: minute)
    }

    private func plan(_ minute: Int) -> BedtimePlan { BedtimePlan(minuteOfDay: minute, calendar: calendar()) }

    private func finishTonight() {
        store.handledBedtime = plan(settings.bedtimeMinute).lastBedtime(now: now())
        snoozedUntil = nil
        unanswered = 0
    }

    private func update(enabled: Bool, minute: Int) {
        guard enabled else {
            show(false)
            wakeAt(nil) {}
            return
        }
        let time = now()
        let away = isAway()
        let bedtime = plan(minute).lastBedtime(now: time)
        if countedBedtime != bedtime {
            countedBedtime = bedtime
            unanswered = 0
            shownAt = nil
        }
        if away { shownAt = nil }
        if let shownAt, time.timeIntervalSince(shownAt) >= Self.unansweredSeconds {
            self.shownAt = nil
            unanswered += 1
            if unanswered >= Self.showsPerNight {
                finishTonight()
            } else {
                snoozedUntil = time.addingTimeInterval(Double(Self.retryMinutes) * 60)
            }
        }
        let wake: Date
        switch plan(minute).decide(now: time, handled: store.handledBedtime, snoozedUntil: snoozedUntil,
                                   lastGoodNightAt: store.lastGoodNightAt) {
        case .show(let until) where away:
            // Unlocking asks again.
            show(false)
            wake = until
        case .show(let until):
            if shownAt == nil { shownAt = time }
            show(true)
            wake = min(until, (shownAt ?? time).addingTimeInterval(Self.unansweredSeconds))
        case .wait(let until):
            shownAt = nil
            show(false)
            wake = until
        }
        wakeAt(wake) { [weak self] in self?.refresh() }
    }

    private func show(_ due: Bool) {
        if !due { shownAt = nil }
        if isDue != due { isDue = due }
    }
}

/// One pending wake-up on the wall clock, so time spent asleep counts.
@MainActor
final class WallClockTimer {
    private var source: DispatchSourceTimer?

    func schedule(at date: Date?, _ action: @escaping @MainActor () -> Void) {
        source?.cancel()
        source = nil
        guard let date else { return }
        let timer = DispatchSource.makeTimerSource(queue: .main)
        timer.schedule(wallDeadline: .now() + max(0, date.timeIntervalSinceNow), leeway: .milliseconds(500))
        timer.setEventHandler { MainActor.assumeIsolated { action() } }
        source = timer
        timer.resume()
    }
}
