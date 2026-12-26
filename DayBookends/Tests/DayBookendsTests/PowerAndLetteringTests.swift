import Foundation
import Testing
@testable import DayBookends

@MainActor
@Suite struct PowerAndLetteringTests {
    // Harmless tools only. Nothing here calls `perform`, which is the real thing.
    @Test func runReportsTheExitStatus() async throws {
        #expect(try await PowerController.run("/usr/bin/true", []) == 0)
        #expect(try await PowerController.run("/usr/bin/false", []) == 1)
    }

    @Test func runThrowsForAMissingTool() async {
        await #expect(throws: PowerController.PowerError.self) {
            _ = try await PowerController.run("/nonexistent/tool", [])
        }
    }

    @Test func letteringKeepsTheWordsForVoiceOver() {
        #expect(LetteringLibrary.firstUnlock(text: "good morning").text == "good morning")
        #expect(LetteringLibrary.night().text == "good night")
        #expect(!LetteringLibrary.night().path.isEmpty)
    }

    @Test func packagedFilesAreFound() {
        #expect(ResourceFiles.url("Chime", "wav") != nil)
        #expect(ResourceFiles.url("GoodNight", "svg") != nil)
    }

    @Test func missingFilesAreNotFatal() {
        let empty = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        #expect(ResourceFiles.url("Chime", "wav", searching: [empty]) == nil)
    }

    @Test(arguments: 2...10) func goodNightIsWrittenBeforeTheCountdownEnds(seconds: Int) {
        for timing in [OverlayPresenter.Timing(), .reducedMotion] {
            let write = OverlayPresenter.nightWriteDuration(timing: timing, countdown: seconds)
            #expect(timing.appear + write <= Double(seconds))
        }
    }

    @Test func dayStartHourReadsNaturally() {
        #expect(DayBookendsSettingsView.hourLabel(0) == "자정")
        #expect(DayBookendsSettingsView.hourLabel(4) == "오전 4시")
        #expect(DayBookendsSettingsView.hourLabel(12) == "낮 12시")
    }
}
