import Foundation
import DayBookendsCore

// What the controller needs from the Mac. The app uses the real versions;
// tests pass fakes, so no test can show a window, open the microphone or
// put the Mac to sleep.

@MainActor
protocol OverlayPresenting: AnyObject {
    var isShowing: Bool { get }
    func presentMorning(lettering: Lettering, note: String?, onWritten: @escaping () -> Void, onFinished: @escaping () -> Void)
    func presentNight(lettering: Lettering, countdown: Int, actionLabel: String, onCancel: @escaping () -> Void)
    func updateCountdown(_ seconds: Int)
    func dismiss(then completion: @escaping () -> Void)
    func closeNow()
    func screensChanged()
}

@MainActor
protocol NightListening: AnyObject {
    func start(localeID: String, hints: [String],
               timeout: TimeInterval,
               onTranscript: @escaping (String) -> Void,
               onFinish: @escaping (Error?) -> Void)
    func stop()
}

@MainActor
protocol PowerPerforming: AnyObject {
    func perform(_ action: NightAction) async throws
}
