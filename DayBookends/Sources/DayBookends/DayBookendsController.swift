import AppKit
import Combine
import DayBookendsCore

/// The one object the notch app talks to.
///
/// ```swift
/// // At launch (AppDelegate or App.init):
/// DayBookendsController.shared.start()
/// // In the notch view:
/// MoonButton(controller: .shared)
/// ```
@MainActor
public final class DayBookendsController: ObservableObject {
    public static let shared = DayBookendsController(settings: .shared, store: UserDefaultsGreetingStore())

    public enum NightState: Equatable {
        case idle
        case listening(transcript: String)
        case confirming(secondsLeft: Int)
        case acting
        case failed(String)
    }

    @Published public private(set) var nightState: NightState = .idle
    @Published public private(set) var isShowingOverlay = false

    public let settings: DayBookendsSettings
    /// "Time for bed", shown by the notch app.
    public let bedtime: BedtimeReminder
    private let store: GreetingStore
    private let monitor = SystemEventMonitor()
    private let presenter: OverlayPresenting
    private let chime = ChimePlayer()
    private let listener: NightListening
    private let power: PowerPerforming
    private let countdownTick: TimeInterval
    /// The time of day, and how long the Mac has been awake (stands still during sleep).
    struct Clock {
        var now: () -> Date = { Date() }
        var awake: () -> TimeInterval = { ProcessInfo.processInfo.systemUptime }
    }

    static let stalledMessage = "맥이 잠깐 멈춰서 잘 자기를 취소했어요. 다시 눌러 주세요."

    private let clock: Clock
    private let isVoiceOverOn: () -> Bool
    private let announce: @MainActor (String) -> Void
    /// Today's plan and pet from ani-plan.
    private let companion: (Date) -> MorningCompanion
    private let openAniPlan: @MainActor () -> Void
    private let settler = TranscriptSettler()
    private var started = false
    /// Changes whenever a good night starts, is cancelled or is interrupted. The
    /// power action runs only if this is still the good night that asked for it.
    private var nightRun = 0
    private var countdownTask: Task<Void, Never>?
    private var settleTask: Task<Void, Never>?
    private var resetTask: Task<Void, Never>?
    private var pendingGreetTask: Task<Void, Never>?

    public convenience init(settings: DayBookendsSettings, store: GreetingStore) {
        self.init(settings: settings, store: store, presenter: OverlayPresenter(),
                  listener: NightListener(), power: PowerController(),
                  companion: { AniPlanLink().companion(at: $0) },
                  openAniPlan: { AppLauncher.openMorningApps([AniPlanLink().app?.path].compactMap { $0 }) })
    }

    init(settings: DayBookendsSettings, store: GreetingStore, presenter: OverlayPresenting,
         listener: NightListening, power: PowerPerforming, countdownTick: TimeInterval = 1, clock: Clock = Clock(),
         isVoiceOverOn: @escaping () -> Bool = { NSWorkspace.shared.isVoiceOverEnabled },
         announce: @escaping @MainActor (String) -> Void = OverlayPresenter.speak,
         companion: @escaping (Date) -> MorningCompanion = { _ in MorningCompanion() },
         openAniPlan: @escaping @MainActor () -> Void = {}) {
        self.settings = settings
        self.store = store
        bedtime = BedtimeReminder(settings: settings, store: store)
        self.presenter = presenter
        self.listener = listener
        self.power = power
        self.countdownTick = countdownTick
        self.clock = clock
        self.isVoiceOverOn = isVoiceOverOn
        self.announce = announce
        self.companion = companion
        self.openAniPlan = openAniPlan
    }

    // MARK: Lifecycle

    /// Starts watching for wake and unlock. Call once at app launch.
    public func start() {
        guard !started else { return }
        started = true
        monitor.onEvent = { [weak self] event in self?.handle(event) }
        monitor.start()
        bedtime.start()
        // One app to launch: the planner comes along with this one.
        if settings.opensAniPlan { openAniPlan() }
        // The app usually starts at login, which is itself the first unlock.
        scheduleGreetCheck(after: 1.5)
    }

    public func stop() {
        monitor.stop()
        bedtime.stop()
        pendingGreetTask?.cancel()
        abortForAway()
        started = false
    }

    func handle(_ event: SystemEventMonitor.Event) {
        switch event {
        case .screenUnlocked, .sessionBecameActive:
            // A short delay lets the desktop finish drawing and lets the unlock,
            // display wake and session events that arrive together collapse into one.
            scheduleGreetCheck(after: 0.4)
            bedtime.refresh()
        case .screensDidWake:
            // Macs set to never lock post no unlock event, so check after display wake.
            scheduleGreetCheck(after: 1.5)
            bedtime.refresh()
        case .willSleep, .sessionResignedActive:
            // The owner is leaving. Never let a countdown resume on the next wake,
            // and never leave the microphone or an overlay up.
            pendingGreetTask?.cancel()
            bedtime.ownerLeft()
            abortForAway()
        case .screenLocked:
            // Never listen behind the lock screen. A countdown goes on: the owner
            // has already said good night, and locking first fits that.
            pendingGreetTask?.cancel()
            bedtime.ownerLeft()
            // A greeting must not play to a locked screen either.
            if case .listening = nightState { abortForAway() } else if unseenGreeting != nil { abortForAway() }
        case .screensChanged:
            presenter.screensChanged()
        case .clockChanged:
            bedtime.refresh()
        }
    }

    private func scheduleGreetCheck(after seconds: Double) {
        pendingGreetTask?.cancel()
        pendingGreetTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            guard !Task.isCancelled else { return }
            self?.greetIfFirstUnlock()
        }
    }

    /// What the store held before today's greeting, until its words are on screen.
    private var unseenGreeting: (dayKey: String?, restStartedAt: Date?)?

    private func abortForAway() {
        nightRun += 1
        // The owner left before the words were written, so greet again next time.
        if let unseen = unseenGreeting {
            unseenGreeting = nil
            store.lastGreetingDayKey = unseen.dayKey
            store.restStartedAt = unseen.restStartedAt
        }
        listener.stop()
        settleTask?.cancel()
        countdownTask?.cancel()
        countdownTask = nil
        presenter.closeNow()
        isShowingOverlay = false
        nightState = .idle
    }

    // MARK: Morning

    /// Plays the greeting now, without opening apps or touching "already greeted today".
    public func previewMorning() {
        // Its chime would go straight into the microphone.
        if case .listening = nightState { return }
        showMorning(at: Date(), opensApps: false)
    }

    /// Clears "already greeted today" and the rest time after good night, for
    /// testing the real flow.
    public func resetTodaysGreeting() {
        store.lastGreetingDayKey = nil
        store.lastGoodNightAt = nil
        store.restStartedAt = nil
    }

    private func greetIfFirstUnlock() {
        // The lock state may lag behind the unlock event, so ask again by now.
        bedtime.refresh()
        if case .listening = nightState {
            // Listening lasts a few seconds. Look again once it is over.
            scheduleGreetCheck(after: 2)
        }
        greetIfFirstUnlock(now: Date(), session: ScreenLockState.snapshot(
            isOverlayShowing: isShowingOverlay || presenter.isShowing))
    }

    func greetIfFirstUnlock(now: Date, session: SessionSnapshot) {
        // Someone is using the Mac again, so the rest is over whether or not a
        // greeting shows. Without this, a night of "one more thing" after good
        // night would be counted as rest in the morning.
        defer {
            if !session.isLocked, session.isOnConsole, !session.isOverlayShowing { store.restStartedAt = nil }
        }
        // A greeting now would chime into the microphone and cover the moon button.
        if case .listening = nightState { return }
        let gate = GreetingGate(dayStartHour: settings.dayStartHour)
        guard gate.decide(
            now: now,
            lastGreetingDayKey: store.lastGreetingDayKey,
            lastGoodNightAt: store.lastGoodNightAt,
            isEnabled: settings.morningEnabled,
            session: session)
        else { return }
        // Saved before showing, so a crash can never replay it in a loop.
        let earlier = (dayKey: store.lastGreetingDayKey, restStartedAt: store.restStartedAt)
        store.lastGreetingDayKey = gate.dayKey(for: now)
        if showMorning(at: now) { unseenGreeting = earlier }
    }

    @discardableResult
    private func showMorning(at date: Date, opensApps: Bool = true) -> Bool {
        guard !isShowingOverlay else { return false }
        isShowingOverlay = true
        let hour = Calendar.current.component(.hour, from: date)
        let text = GreetingPhrase.firstUnlockText(hour: hour, timeAware: settings.timeAwareGreeting,
                                                   dayStartHour: settings.dayStartHour)
        if settings.chimeEnabled {
            chime.play(volume: settings.chimeVolume)
        }
        let apps = opensApps ? settings.appsToLaunch : []
        let greeting = MorningGreeting(phrase: text, name: settings.ownerName)
        let today = settings.showsAniPlan ? companion(date) : MorningCompanion()
        presenter.presentMorning(
            MorningContent(
                lettering: LetteringLibrary.firstUnlock(text: greeting.lettering),
                line: greeting.line,
                note: settings.showsRest ? RestNote.text(restStartedAt: store.restStartedAt, now: date) : nil,
                plan: today.plan,
                pet: today.pet),
            onWritten: { [weak self] in
                self?.unseenGreeting = nil
                AppLauncher.openMorningApps(apps)
            },
            onFinished: { [weak self] in self?.isShowingOverlay = false })
        return true
    }

    // MARK: Night

    /// The moon button: starts listening, or cancels if something is running.
    public func toggleNight() {
        switch nightState {
        case .idle, .failed:
            startListening()
        default:
            cancelNight()
        }
    }

    /// Listens for up to 8 seconds for a sleep phrase. With `dryRun`, a match
    /// shows the good night screen but the Mac stays awake.
    public func startListening(dryRun: Bool = false) {
        // The settings test button must not talk over a real countdown.
        switch nightState {
        case .confirming, .acting: return
        case .idle, .listening, .failed: break
        }
        resetTask?.cancel()
        settleTask?.cancel()
        listener.stop()
        nightState = .listening(transcript: "")
        let matcher = settings.matcher
        listener.start(
            localeID: settings.listeningLocaleID,
            hints: matcher.keywords,
            timeout: 8,
            onTranscript: { [weak self] text in
                // The same words again are not new speech, so the quiet gap keeps running.
                guard let self, case .listening(let last) = self.nightState, text != last else { return }
                self.nightState = .listening(transcript: text)
                self.considerTranscript(text, changedAt: Date(), matcher: matcher, dryRun: dryRun)
            },
            onFinish: { [weak self] error in
                guard let self, case .listening(let last) = self.nightState else { return }
                self.settleTask?.cancel()
                if matcher.matches(last) {
                    // Recognition ended right after a match: no need to wait more.
                    self.beginGoodNight(dryRun: dryRun)
                } else if let error {
                    self.fail(error.localizedDescription)
                } else {
                    self.fail(Self.notUnderstood(last, localeID: self.settings.listeningLocaleID))
                }
            })
    }

    /// Shows what was heard, so the owner knows whether to speak up or say it differently.
    static func notUnderstood(_ heard: String, localeID: String) -> String {
        let example = localeID.hasPrefix("en") ? "good night" : "잘게"
        let heard = heard.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !heard.isEmpty else { return "아무 말도 듣지 못했어요. 다시 누르고 “\(example)”라고 말해 주세요." }
        // The end is what was said last, and a long sentence would not fit the notch.
        let short = heard.count > 20 ? "…" + heard.suffix(20) : heard
        return "“\(short)”로 들었어요. 다시 누르고 “\(example)”라고 말해 주세요."
    }

    /// Acts only when the newest transcript still means "sleep" after a short
    /// quiet gap, so "sleep… no, not yet" doesn't put the Mac to sleep.
    private func considerTranscript(_ text: String, changedAt: Date, matcher: SleepIntentMatcher, dryRun: Bool) {
        settleTask?.cancel()
        switch settler.decide(transcript: text, lastChange: changedAt, now: Date(), matcher: matcher) {
        case .keepListening:
            return
        case .act:
            listener.stop()
            beginGoodNight(dryRun: dryRun)
        case .waitForQuiet:
            let gap = settler.quietGap
            settleTask = Task { [weak self] in
                try? await Task.sleep(nanoseconds: UInt64(gap * 1_000_000_000))
                guard !Task.isCancelled, let self, case .listening(let latest) = self.nightState else { return }
                if latest == text, matcher.matches(latest) {
                    self.listener.stop()
                    self.beginGoodNight(dryRun: dryRun)
                }
            }
        }
    }

    /// Skips listening and goes straight to good night (for a menu item or shortcut).
    public func goodNightNow() {
        // Already on the way: a second press must not run the action twice.
        if nightState == .acting { return }
        listener.stop()
        settleTask?.cancel()
        beginGoodNight(dryRun: false)
    }

    /// Shows the whole good night screen and countdown but doesn't sleep.
    public func previewNight() {
        // A preview must never take the place of a real greeting or good night.
        guard !isShowingOverlay, nightState != .acting else { return }
        listener.stop()
        settleTask?.cancel()
        beginGoodNight(dryRun: true)
    }

    public func cancelNight() {
        nightRun += 1
        listener.stop()
        settleTask?.cancel()
        countdownTask?.cancel()
        countdownTask = nil
        nightState = .idle
        presenter.dismiss { [weak self] in self?.isShowingOverlay = false }
    }

    private func beginGoodNight(dryRun: Bool) {
        nightRun += 1
        countdownTask?.cancel()
        resetTask?.cancel()
        unseenGreeting = nil
        isShowingOverlay = true
        if settings.chimeEnabled {
            chime.play(volume: settings.chimeVolume * 0.7)
        }
        // With VoiceOver, hearing how to cancel alone takes several seconds.
        let seconds = isVoiceOverOn() ? 10 : max(1, min(settings.confirmSeconds, 10))
        let label = dryRun ? "미리 보기를 닫아요" : settings.nightAction.countdownLabel
        nightState = .confirming(secondsLeft: seconds)
        presenter.presentNight(
            lettering: LetteringLibrary.night(),
            countdown: seconds,
            actionLabel: label,
            onCancel: { [weak self] in self?.cancelNight() })

        let startedAt = clock.now()
        let awakeAtStart = clock.awake()
        let tick = countdownTick
        countdownTask = Task { [weak self] in
            for remaining in stride(from: seconds, through: 1, by: -1) {
                guard let self, !Task.isCancelled else { return }
                self.nightState = .confirming(secondsLeft: remaining)
                self.presenter.updateCountdown(remaining)
                try? await Task.sleep(nanoseconds: UInt64(tick * 1_000_000_000))
            }
            guard !Task.isCancelled, let self else { return }
            // If the lid closed mid-countdown, this resumes on wake. Don't act then.
            guard NightActionGuard.mayRun(countdownStartedAt: startedAt, countdownSeconds: seconds, now: self.clock.now()) else {
                let slept = NightActionGuard.slept(wall: self.clock.now().timeIntervalSince(startedAt),
                                                   awake: self.clock.awake() - awakeAtStart)
                self.cancelNight()
                if !slept { self.fail(Self.stalledMessage) }
                return
            }
            self.finishGoodNight(dryRun: dryRun)
        }
    }

    private func finishGoodNight(dryRun: Bool) {
        nightState = .acting
        let action = settings.nightAction
        let run = nightRun
        presenter.dismiss { [weak self] in
            // Cancelled or interrupted while the screen was dissolving.
            guard let self, self.nightRun == run else { return }
            self.isShowingOverlay = false
            guard !dryRun else {
                self.nightState = .idle
                return
            }
            // Recorded before acting: the next wake within a few hours is not a morning.
            let earlier = (night: self.store.lastGoodNightAt, rest: self.store.restStartedAt)
            self.store.lastGoodNightAt = Date()
            self.store.restStartedAt = self.store.lastGoodNightAt
            let mine = self.store.lastGoodNightAt
            self.bedtime.refresh()
            Task {
                do {
                    try await self.power.perform(action)
                    if self.nightRun == run { self.nightState = .idle }
                } catch {
                    // This good night did not happen, but one before it may have.
                    // A newer one that already wrote its own time is left alone.
                    if self.store.lastGoodNightAt == mine {
                        self.store.lastGoodNightAt = earlier.night
                        self.store.restStartedAt = earlier.rest
                    }
                    self.bedtime.refresh()
                    if self.nightRun == run { self.fail(error.localizedDescription) }
                }
            }
        }
    }

    /// Long enough to read where in System Settings to go.
    static func readingTime(_ message: String) -> TimeInterval {
        min(max(5, Double(message.count) * 0.15), 12)
    }

    private func fail(_ message: String) {
        nightState = .failed(message)
        announce(message)
        resetTask?.cancel()
        let seconds = Self.readingTime(message)
        resetTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            guard !Task.isCancelled, let self, case .failed = self.nightState else { return }
            self.nightState = .idle
        }
    }
}
