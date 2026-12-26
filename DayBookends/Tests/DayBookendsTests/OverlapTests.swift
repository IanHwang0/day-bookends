import AppKit
import Testing
@testable import DayBookends
@testable import DayBookendsCore

/// What happens when two bookends want the Mac at the same moment.
@MainActor
@Suite struct OverlapTests {
    private let morning = Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 27, hour: 8))!

    @Test func theMorningWaitsWhileTheMoonIsListening() {
        let rig = Rig()
        rig.controller.startListening()
        rig.controller.greetIfFirstUnlock(now: morning, session: .ready)
        #expect(rig.presenter.morningNotes.isEmpty)
        // Not marked as greeted, so it can still show afterwards.
        #expect(rig.store.lastGreetingDayKey == nil)
        rig.controller.cancelNight()
        rig.controller.greetIfFirstUnlock(now: morning, session: .ready)
        #expect(rig.presenter.morningNotes.count == 1)
    }

    @Test func aPreviewCannotReplaceARealGoodNight() async {
        let rig = Rig(tick: 0.05)
        rig.controller.goodNightNow()
        rig.controller.previewNight()
        #expect(await eventually { rig.power.performed == [.sleep] })
    }

    @Test func aPreviewCannotReplaceARealGoodNightWhileItDissolves() async {
        let rig = Rig()
        rig.presenter.holdsDissolve = true
        rig.controller.goodNightNow()
        #expect(await eventually { rig.presenter.isDissolving })
        rig.controller.previewNight()
        rig.presenter.finishDissolve()
        #expect(await eventually { rig.power.performed == [.sleep] })
    }

    @Test func aNightPreviewLeavesTheMorningGreetingAlone() {
        let rig = Rig()
        rig.controller.greetIfFirstUnlock(now: morning, session: .ready)
        rig.controller.previewNight()
        #expect(rig.presenter.countdowns.isEmpty)
        #expect(rig.controller.nightState == .idle)
    }

    @Test func voiceOverGetsTheLongestCountdown() async {
        let rig = Rig(voiceOver: true)
        rig.controller.goodNightNow()
        #expect(rig.controller.nightState == .confirming(secondsLeft: 10))
        #expect(await eventually { rig.power.performed == [.sleep] })
    }

    @Test func aMorningPreviewStaysQuietWhileTheMoonIsListening() {
        let rig = Rig()
        rig.controller.startListening()
        rig.controller.previewMorning()
        #expect(rig.presenter.morningNotes.isEmpty)
    }
}

/// Telling the owner why good night did not happen.
@MainActor
@Suite struct FailureMessageTests {
    @Test func aFailureIsSpokenOnce() {
        let rig = Rig()
        rig.controller.startListening()
        rig.listener.onFinish?(NightListener.ListenError.microphoneDenied)
        #expect(rig.spoken.lines == [NightListener.ListenError.microphoneDenied.localizedDescription])
    }

    @Test func aFailedGoodNightKeepsTheEarlierRecord() async {
        let rig = Rig()
        let earlier = Date().addingTimeInterval(-1200)
        rig.store.lastGoodNightAt = earlier
        rig.store.restStartedAt = earlier
        rig.power.error = NSError(domain: "test", code: 1)
        rig.controller.goodNightNow()
        #expect(await eventually { if case .failed = rig.controller.nightState { true } else { false } })
        #expect(rig.power.performed.count == 1)
        #expect(rig.store.lastGoodNightAt == earlier)
        #expect(rig.store.restStartedAt == earlier)
    }

    @Test func lockingTheScreenStopsTheMicrophone() {
        let rig = Rig()
        rig.controller.startListening()
        let stops = rig.listener.stopCount
        rig.controller.handle(.screenLocked)
        #expect(rig.listener.stopCount == stops + 1)
        #expect(rig.controller.nightState == .idle)
        #expect(rig.spoken.lines.isEmpty)
    }

    @Test func lockingTheScreenLetsTheCountdownFinish() async {
        let rig = Rig()
        rig.controller.goodNightNow()
        rig.controller.handle(.screenLocked)
        #expect(await eventually { rig.power.performed == [.sleep] })
    }

    @Test func theOwnerSeesWhatWasHeard() {
        let rig = Rig()
        rig.settings.listeningLocaleID = "ko-KR"
        rig.controller.startListening()
        rig.listener.onTranscript?("잘가")
        rig.listener.onFinish?(nil)
        #expect(rig.controller.nightState == .failed("“잘가”로 들었어요. 다시 누르고 “잘게”라고 말해 주세요."))
        #expect(rig.power.performed.isEmpty)
    }

    @Test func theExampleIsInTheLanguageBeingHeard() {
        #expect(SleepIntentMatcher().matches("good night"))
        #expect(DayBookendsController.notUnderstood("", localeID: "en-US").contains("good night"))
        #expect(DayBookendsController.notUnderstood("", localeID: "ko-KR").contains("잘게"))
    }

    @Test func silenceAndLongSentencesHaveTheirOwnMessage() {
        #expect(DayBookendsController.notUnderstood(" ", localeID: "ko-KR").hasPrefix("아무 말도"))
        let long = DayBookendsController.notUnderstood(String(repeating: "가", count: 50) + "끝", localeID: "ko-KR")
        #expect(long.contains("끝”"))
        #expect(long.count < 60)
    }

    @Test func aFrozenMacCancelsAndSaysSo() async {
        let rig = Rig(tick: 0.05)
        rig.controller.goodNightNow()
        rig.clock.now += 12
        rig.clock.awake += 12
        #expect(await eventually { rig.controller.nightState == .failed(DayBookendsController.stalledMessage) })
        #expect(rig.power.performed.isEmpty)
        #expect(!rig.controller.isShowingOverlay)
    }

    @Test func aMacThatSleptCancelsQuietly() async {
        let rig = Rig(tick: 0.05)
        rig.controller.goodNightNow()
        rig.clock.now += 7200
        #expect(await eventually { rig.controller.nightState == .idle })
        #expect(rig.power.performed.isEmpty)
        #expect(rig.spoken.lines.isEmpty)
    }

    @Test func longerMessagesStayLonger() {
        #expect(DayBookendsController.readingTime("짧아요") == 5)
        let long = NightListener.ListenError.speechDenied.localizedDescription
        #expect(DayBookendsController.readingTime(long) > 7)
        #expect(DayBookendsController.readingTime(String(repeating: "가", count: 500)) == 12)
    }
}

/// Right after a wake there can be a moment with no display at all.
@MainActor
@Suite struct NoScreenTests {
    private let quick = OverlayPresenter.Timing(appear: 0.02, write: 0.02, hold: 0.02, leave: 0.02, hardLimit: 1)

    @Test func theMorningStillFinishes() async {
        _ = NSApplication.shared
        let presenter = OverlayPresenter(timing: quick, putsWindowsOnScreen: false, screens: { [] }, announce: { _ in })
        var written = 0
        var finished = 0
        presenter.presentMorning(lettering: .empty, note: nil, onWritten: { written += 1 }, onFinished: { finished += 1 })
        #expect(await eventually { finished == 1 })
        await pause(0.1)
        #expect(written == 1)
        #expect(finished == 1)
        #expect(!presenter.isShowing)
    }

    @Test(.enabled(if: !NSScreen.screens.isEmpty))
    func theGoodNightScreenAppearsOnceADisplayIsBack() {
        _ = NSApplication.shared
        var screens: [NSScreen] = []
        let presenter = OverlayPresenter(timing: quick, putsWindowsOnScreen: false, screens: { screens }, announce: { _ in })
        presenter.presentNight(lettering: .empty, countdown: 2, actionLabel: "", onCancel: {})
        #expect(presenter.panels.isEmpty)
        screens = NSScreen.screens
        presenter.screensChanged()
        #expect(presenter.panels.count == screens.count)
        presenter.closeNow()
        presenter.screensChanged()
        #expect(presenter.panels.isEmpty)
    }
}
