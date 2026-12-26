import Foundation
import Testing
@testable import DayBookends

/// Reads made-up error reports only; nothing here runs a script.
@MainActor
struct PowerProblemTests {
    @Test func aRefusedPermissionPointsToSystemSettings() {
        let problem = PowerController.problem(from: [
            NSAppleScript.errorNumber: -1743, NSAppleScript.errorMessage: "Not authorized",
        ])
        #expect(problem == .notPermitted)
        #expect(problem.errorDescription?.contains("자동화") == true)
    }

    @Test func otherFailuresDoNotBlameThePermission() {
        let problem = PowerController.problem(from: [
            NSAppleScript.errorNumber: -600, NSAppleScript.errorMessage: "Not running",
        ])
        #expect(problem.errorDescription?.contains("자동화") == false)
        #expect(problem.errorDescription?.contains("-600") == true)
        #expect(PowerController.problem(from: [:]) == .appleScript("알 수 없는 오류"))
    }
}
