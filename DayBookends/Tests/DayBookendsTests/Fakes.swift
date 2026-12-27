import Foundation
@testable import DayBookends
import DayBookendsCore

@MainActor
final class FakePresenter: OverlayPresenting {
    private(set) var isShowing = false
    private(set) var countdowns: [Int] = []
    private(set) var closeNowCount = 0
    private(set) var mornings: [MorningContent] = []
    var morningNotes: [String?] { mornings.map(\.note) }
    var onCancel: (() -> Void)?
    /// When true, `dismiss` waits for `finishDissolve()`, like the real animation.
    var holdsDissolve = false
    private var completions: [() -> Void] = []
    var isDissolving: Bool { !completions.isEmpty }

    func presentMorning(_ content: MorningContent, onWritten: @escaping () -> Void, onFinished: @escaping () -> Void) {
        isShowing = true
        mornings.append(content)
        pendingWritten = onWritten
    }

    func presentNight(lettering: Lettering, countdown: Int, actionLabel: String, onCancel: @escaping () -> Void) {
        isShowing = true
        self.onCancel = onCancel
    }

    func updateCountdown(_ seconds: Int) { countdowns.append(seconds) }

    func dismiss(then completion: @escaping () -> Void) {
        completions.append(completion)
        if !holdsDissolve { finishDissolve() }
    }

    func finishDissolve() {
        isShowing = false
        let waiting = completions
        completions = []
        waiting.forEach { $0() }
    }

    private var pendingWritten: (() -> Void)?
    /// The words are on screen. Runs once, like the real one.
    func finishWriting() {
        let written = pendingWritten
        pendingWritten = nil
        written?()
    }

    // Keeps the completions on purpose: the controller has to be safe even if a
    // late one still arrives.
    func closeNow() {
        closeNowCount += 1
        finishWriting()
        isShowing = false
    }

    func screensChanged() {}
}

@MainActor
final class FakeListener: NightListening {
    private(set) var startCount = 0
    private(set) var stopCount = 0
    var onTranscript: ((String) -> Void)?
    var onFinish: ((Error?) -> Void)?

    func start(localeID: String, hints: [String], timeout: TimeInterval,
               onTranscript: @escaping (String) -> Void, onFinish: @escaping (Error?) -> Void) {
        startCount += 1
        self.onTranscript = onTranscript
        self.onFinish = onFinish
    }

    func stop() { stopCount += 1 }
}

struct FakePowerError: LocalizedError {
    var errorDescription: String? { "no power" }
}

@MainActor
final class FakePower: PowerPerforming {
    private(set) var performed: [NightAction] = []
    var error: Error?

    func perform(_ action: NightAction) async throws {
        performed.append(action)
        if let error { throw error }
    }
}

/// Settings kept in memory, so tests leave no files in ~/Library/Preferences.
final class MemoryDefaults: UserDefaults {
    private var values: [String: Any] = [:]
    override func object(forKey key: String) -> Any? { values[key] }
    override func string(forKey key: String) -> String? { values[key] as? String }
    override func stringArray(forKey key: String) -> [String]? { values[key] as? [String] }
    override func set(_ value: Any?, forKey key: String) { values[key] = value }
    override func set(_ value: Bool, forKey key: String) { values[key] = value }
    override func set(_ value: Int, forKey key: String) { values[key] = value }
    override func set(_ value: Double, forKey key: String) { values[key] = value }
    override func removeObject(forKey key: String) { values[key] = nil }
}

/// What VoiceOver would have said.
@MainActor
final class Spoken {
    var lines: [String] = []
}

extension OverlayPresenting {
    /// For tests that only care about the timing.
    func presentMorning(lettering: Lettering, note: String?, onWritten: @escaping () -> Void, onFinished: @escaping () -> Void) {
        presentMorning(MorningContent(lettering: lettering, note: note), onWritten: onWritten, onFinished: onFinished)
    }
}

/// A controller wired to fakes, with its own throwaway settings.
/// Stands still unless a test moves it, so a busy Mac can't trip the time checks.
@MainActor
final class FakeClock {
    var now = Date(timeIntervalSinceReferenceDate: 800_000_000)
    var awake: TimeInterval = 1_000
}

@MainActor
final class Rig {
    let clock: FakeClock
    let presenter = FakePresenter()
    let listener = FakeListener()
    let power = FakePower()
    let store = InMemoryGreetingStore()
    let settings: DayBookendsSettings
    let controller: DayBookendsController
    let spoken: Spoken
    private(set) var aniPlanOpens = 0

    init(tick: TimeInterval = 0.01, voiceOver: Bool = false, companion: MorningCompanion = MorningCompanion()) {
        settings = DayBookendsSettings(defaults: MemoryDefaults())
        settings.chimeEnabled = false
        settings.confirmSeconds = 2
        let spoken = Spoken()
        self.spoken = spoken
        let clock = FakeClock()
        self.clock = clock
        var opened: () -> Void = {}
        controller = DayBookendsController(settings: settings, store: store, presenter: presenter,
                                           listener: listener, power: power, countdownTick: tick,
                                           clock: .init(now: { clock.now }, awake: { clock.awake }),
                                           isVoiceOverOn: { voiceOver },
                                           announce: { spoken.lines.append($0) },
                                           companion: { _ in companion },
                                           openAniPlan: { opened() })
        opened = { [weak self] in self?.aniPlanOpens += 1 }
    }
}

/// Waits until `condition` holds, for at most `timeout` seconds.
@MainActor
func eventually(timeout: Double = 3, _ condition: () -> Bool) async -> Bool {
    // Counts turns, not clock time: when a busy Mac stalls the main thread, the
    // code under test has not had its turn either, and the clock alone would fail it.
    for _ in 0..<Int(timeout / 0.005) {
        if condition() { return true }
        try? await Task.sleep(nanoseconds: 5_000_000)
    }
    return condition()
}

func pause(_ seconds: Double) async {
    try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
}
