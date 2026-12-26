import Foundation
import Testing
@testable import DayBookendsCore

@Suite struct NightActionAndLaunchPlanTests {
    @Test func nightCommands() {
        #expect(NightAction.sleep.command == .process(path: "/usr/bin/pmset", arguments: ["sleepnow"]))
        #expect(NightAction.displayOff.command == .process(path: "/usr/bin/pmset", arguments: ["displaysleepnow"]))
        #expect(NightAction.shutDown.command == .appleScript("tell application \"System Events\" to shut down"))
    }

    @Test func nightActionRoundTrip() {
        for action in NightAction.allCases {
            #expect(NightAction(rawValue: action.rawValue) == action)
            #expect(!action.title.isEmpty)
            #expect(!action.countdownLabel.isEmpty)
        }
    }

    @Test func launchPlanKeepsOrderAndSkipsRunningAndRepeats() {
        let plan = AppLaunchPlan.plan(
            requested: ["/Applications/Notes.app", "/Applications/Safari.app/", "/Applications/Notes.app", "  ", "/Applications/Music.app"],
            running: ["/Applications/Safari.app"])
        #expect(plan == ["/Applications/Notes.app", "/Applications/Music.app"])
    }

    @Test func launchPlanEmpty() {
        #expect(AppLaunchPlan.plan(requested: [], running: []) == [])
    }
}
