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
}
