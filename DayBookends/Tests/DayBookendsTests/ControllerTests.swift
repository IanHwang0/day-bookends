import Foundation
import Testing
@testable import DayBookends
import DayBookendsCore

@MainActor
@Suite struct ControllerTests {
    @Test func goodNightActsOnceAndRemembersWhen() async {
        let rig = Rig()
        rig.settings.nightAction = .displayOff
        rig.controller.goodNightNow()
        #expect(await eventually { rig.power.performed.count == 1 })
        await pause(0.05)
        #expect(rig.power.performed == [.displayOff])
        #expect(rig.presenter.countdowns == [2, 1])
        #expect(rig.store.lastGoodNightAt != nil)
        #expect(rig.controller.nightState == .idle)
        #expect(!rig.controller.isShowingOverlay)
    }

    @Test func previewNeverActs() async {
        let rig = Rig()
        rig.controller.previewNight()
        #expect(await eventually { rig.controller.nightState == .idle })
        await pause(0.05)
        #expect(rig.power.performed.isEmpty)
        #expect(rig.store.lastGoodNightAt == nil)
    }

    @Test func cancelDuringCountdownStopsTheAction() async {
        let rig = Rig(tick: 0.05)
        rig.controller.goodNightNow()
        rig.presenter.onCancel?()
        await pause(0.25)
        #expect(rig.power.performed.isEmpty)
        #expect(rig.controller.nightState == .idle)
    }

    @Test func cancelDuringDissolveStopsTheAction() async {
        let rig = Rig()
        rig.presenter.holdsDissolve = true
        rig.controller.goodNightNow()
        #expect(await eventually { rig.presenter.isDissolving })
        rig.controller.cancelNight()
        rig.presenter.finishDissolve()
        await pause(0.05)
        #expect(rig.power.performed.isEmpty)
        #expect(rig.store.lastGoodNightAt == nil)
        #expect(!rig.controller.isShowingOverlay)
    }

    @Test(arguments: [SystemEventMonitor.Event.willSleep, .sessionResignedActive])
    func leavingDuringCountdownStopsTheAction(event: SystemEventMonitor.Event) async {
        let rig = Rig(tick: 0.05)
        rig.controller.goodNightNow()
        rig.controller.handle(event)
        await pause(0.25)
        #expect(rig.power.performed.isEmpty)
        #expect(rig.presenter.closeNowCount == 1)
        #expect(rig.controller.nightState == .idle)
    }

    @Test func leavingDuringDissolveStopsTheAction() async {
        let rig = Rig()
        rig.presenter.holdsDissolve = true
        rig.controller.goodNightNow()
        #expect(await eventually { rig.presenter.isDissolving })
        rig.controller.handle(.willSleep)
        rig.presenter.finishDissolve()
        await pause(0.05)
        #expect(rig.power.performed.isEmpty)
        #expect(rig.controller.nightState == .idle)
    }

    @Test func failedActionIsShownAndNotRemembered() async {
        let rig = Rig()
        rig.power.error = FakePowerError()
        rig.controller.goodNightNow()
        #expect(await eventually { rig.controller.nightState == .failed("no power") })
        #expect(rig.store.lastGoodNightAt == nil)
    }

    @Test func sleepPhraseStartsGoodNightAfterAQuietGap() async {
        let rig = Rig()
        rig.controller.startListening()
        rig.listener.onTranscript?("나 이제 잘게")
        #expect(rig.controller.nightState == .listening(transcript: "나 이제 잘게"))
        #expect(await eventually { rig.power.performed == [.sleep] })
    }

    @Test func changingYourMindKeepsTheMacAwake() async {
        let rig = Rig()
        rig.controller.startListening()
        rig.listener.onTranscript?("sleep")
        rig.listener.onTranscript?("sleep no not yet")
        await pause(1.0)
        #expect(rig.power.performed.isEmpty)
        #expect(rig.controller.nightState == .listening(transcript: "sleep no not yet"))
        rig.controller.cancelNight()
    }

    @Test func listeningTestNeverSleepsTheMac() async {
        let rig = Rig()
        rig.controller.startListening(dryRun: true)
        rig.listener.onTranscript?("good night")
        rig.listener.onFinish?(nil)
        #expect(rig.presenter.isShowing)
        #expect(await eventually { rig.controller.nightState == .idle })
        await pause(0.05)
        #expect(rig.power.performed.isEmpty)
    }

    @Test func listeningTestDoesNotInterruptACountdown() async {
        let rig = Rig(tick: 0.05)
        rig.controller.goodNightNow()
        rig.controller.startListening(dryRun: true)
        #expect(rig.listener.startCount == 0)
        rig.controller.cancelNight()
    }

    @Test func hearingNothingUsefulExplainsItself() {
        let rig = Rig()
        rig.controller.startListening()
        rig.listener.onFinish?(nil)
        guard case .failed = rig.controller.nightState else {
            Issue.record("expected a message, got \(rig.controller.nightState)")
            return
        }
    }
}
