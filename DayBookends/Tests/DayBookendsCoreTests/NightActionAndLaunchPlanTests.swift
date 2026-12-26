import XCTest
@testable import DayBookendsCore

final class NightActionAndLaunchPlanTests: XCTestCase {
    func testNightCommands() {
        XCTAssertEqual(NightAction.sleep.command, .process(path: "/usr/bin/pmset", arguments: ["sleepnow"]))
        XCTAssertEqual(NightAction.displayOff.command, .process(path: "/usr/bin/pmset", arguments: ["displaysleepnow"]))
        XCTAssertEqual(NightAction.shutDown.command, .appleScript("tell application \"System Events\" to shut down"))
    }

    func testNightActionRoundTrip() {
        for action in NightAction.allCases {
            XCTAssertEqual(NightAction(rawValue: action.rawValue), action)
            XCTAssertFalse(action.title.isEmpty)
            XCTAssertFalse(action.countdownLabel.isEmpty)
        }
    }

    func testLaunchPlanKeepsOrderAndSkipsRunningAndRepeats() {
        let plan = AppLaunchPlan.plan(
            requested: ["/Applications/Notes.app", "/Applications/Safari.app/", "/Applications/Notes.app", "  ", "/Applications/Music.app"],
            running: ["/Applications/Safari.app"])
        XCTAssertEqual(plan, ["/Applications/Notes.app", "/Applications/Music.app"])
    }

    func testLaunchPlanEmpty() {
        XCTAssertEqual(AppLaunchPlan.plan(requested: [], running: []), [])
    }
}
