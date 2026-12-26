import AVFoundation
import Testing
@testable import DayBookends

/// Uses an engine that is never started, so the microphone stays off.
@MainActor
@Suite struct MicrophoneChangeTests {
    @Test func aStoppedEngineIsReported() async {
        let engine = AVAudioEngine()
        let other = AVAudioEngine()
        var stops = 0
        let observer = NightListener.observeStop(of: engine) { stops += 1 }
        NotificationCenter.default.post(name: .AVAudioEngineConfigurationChange, object: other)
        NotificationCenter.default.post(name: .AVAudioEngineConfigurationChange, object: engine)
        await eventually { stops == 1 }
        #expect(stops == 1)
        NotificationCenter.default.removeObserver(observer)
        NotificationCenter.default.post(name: .AVAudioEngineConfigurationChange, object: engine)
        #expect(stops == 1)
    }

    @Test func theMessageSaysWhatToDo() {
        #expect(NightListener.ListenError.microphoneChanged.errorDescription?.contains("다시 눌러 주세요") == true)
    }
}
