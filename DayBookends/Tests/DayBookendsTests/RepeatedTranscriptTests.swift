import Foundation
import Testing
@testable import DayBookends

/// The recognizer may deliver the same partial text several times.
@MainActor
@Suite struct RepeatedTranscriptTests {
    @Test func repeatsDoNotRestartTheQuietGap() async {
        let rig = Rig(tick: 5)
        rig.controller.startListening()
        for _ in 0..<40 {
            guard case .listening = rig.controller.nightState else { break }
            rig.listener.onTranscript?("나 이제 잘게")
            try? await Task.sleep(nanoseconds: 50_000_000)
        }
        #expect(rig.presenter.isShowing)
        rig.controller.cancelNight()
        #expect(rig.power.performed.isEmpty)
    }
}
