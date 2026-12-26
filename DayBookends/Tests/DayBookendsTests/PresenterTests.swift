import AppKit
import Testing
@testable import DayBookends

/// The real presenter with short timing and its windows kept off screen.
@MainActor
@Suite(.serialized, .enabled(if: !NSScreen.screens.isEmpty, "needs a display"))
struct PresenterTests {
    private func makePresenter() -> OverlayPresenter {
        _ = NSApplication.shared
        return OverlayPresenter(
            timing: .init(appear: 0.02, write: 0.04, hold: 0.02, leave: 0.1, hardLimit: 5),
            putsWindowsOnScreen: false)
    }

    @Test func morningRunsToTheEnd() async {
        let presenter = makePresenter()
        var written = 0, finished = 0
        presenter.presentMorning(lettering: .empty, onWritten: { written += 1 }, onFinished: { finished += 1 })
        #expect(presenter.isShowing)
        #expect(await eventually { finished == 1 })
        #expect(written == 1)
        #expect(!presenter.isShowing)
    }

    @Test func nightDuringMorningDissolveStaysUp() async {
        let presenter = makePresenter()
        var finished = 0
        presenter.presentMorning(lettering: .empty, onWritten: {}, onFinished: { finished += 1 })
        presenter.dismiss {}
        #expect(presenter.model.phase == .leaving)
        presenter.presentNight(lettering: .empty, countdown: 3, actionLabel: "", onCancel: {})
        await pause(0.3)
        #expect(presenter.isShowing)
        #expect(presenter.model.phase == .visible)
        #expect(presenter.model.countdown == 3)
        #expect(finished == 0)
        presenter.closeNow()
    }

    @Test func everyDismissIsAnswered() async {
        let presenter = makePresenter()
        presenter.presentNight(lettering: .empty, countdown: 3, actionLabel: "", onCancel: {})
        var answers: [Int] = []
        presenter.dismiss { answers.append(1) }
        presenter.dismiss { answers.append(2) }
        #expect(await eventually { answers.count == 2 })
        #expect(answers == [1, 2])
        presenter.dismiss { answers.append(3) }
        #expect(answers == [1, 2, 3])
    }

    @Test func closingEarlyStillOpensTheMorningAppsOnce() async {
        let presenter = makePresenter()
        var written = 0, finished = 0
        presenter.presentMorning(lettering: .empty, onWritten: { written += 1 }, onFinished: { finished += 1 })
        presenter.closeNow()
        #expect(written == 1)
        #expect(!presenter.isShowing)
        await pause(0.3)
        #expect(written == 1)
        #expect(finished == 0)
    }

    @Test func screenChangeKeepsOneWindowPerScreen() {
        let presenter = makePresenter()
        presenter.presentNight(lettering: .empty, countdown: 3, actionLabel: "", onCancel: {})
        presenter.screensChanged()
        #expect(presenter.isShowing)
        presenter.closeNow()
        presenter.screensChanged()
        #expect(!presenter.isShowing)
    }
}
