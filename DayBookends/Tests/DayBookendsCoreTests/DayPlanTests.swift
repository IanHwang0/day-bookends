import Foundation
import Testing
@testable import DayBookendsCore

@Suite struct DayPlanTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Seoul")!
        return calendar
    }()

    private func at(_ day: Int, _ hour: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour))!
    }

    // 2026-12-27 is a Sunday.
    private let goals = """
        # Goals
        - [ ] outside any block
        <!-- daily:start date=2026-12-27 -->
        - [x] Morning routine
        - [ ] Read <!-- days: mon,tue -->
        - [ ] Stretch <!-- days: sun -->
        <!-- daily:end -->
        <!-- dated:start -->
        - [ ] 2026-12-26 Left over
        - [x] 2026-12-26 Finished yesterday
        - [ ] 2026-12-27 Call the school
        - [ ] 2026-12-28 Tomorrow
        <!-- dated:end -->
        """

    private func plan(_ now: Date) -> DayPlan { DayPlan(goals: goals, now: now, calendar: calendar) }

    @Test func showsTodaysRoutinesAndDatedItems() {
        #expect(plan(at(27, 9)).items == [
            .init(text: "Morning routine", done: true), .init(text: "Stretch", done: false),
            .init(text: "Left over", done: false), .init(text: "Call the school", done: false),
        ])
        #expect(plan(at(27, 9)).open.first?.text == "Stretch")
    }

    @Test func marksFromYesterdayAreOpenAgain() {
        let monday = plan(at(28, 9))
        #expect(monday.items.map(\.text) == ["Morning routine", "Read", "Left over", "Call the school", "Tomorrow"])
        #expect(monday.open.count == 5)
    }

    @Test func theDayStartsAtTheResetTime() {
        #expect(plan(at(28, 3)) == plan(at(27, 9)))
        #expect(plan(at(28, 4)) == plan(at(28, 9)))
    }

    @Test func aFileWithoutBlocksIsAnEmptyPlan() {
        #expect(DayPlan(goals: "- [ ] note", now: at(27, 9), calendar: calendar).items.isEmpty)
    }
}
