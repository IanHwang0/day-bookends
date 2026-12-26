import Foundation
import Testing
@testable import DayBookendsCore

/// Bugs found while reviewing the first build.
@Suite struct RevisionTests {
    @Test func svgIgnoresPathsInsideComments() throws {
        let svg = """
        <svg viewBox="0 0 10 10"><!-- <path data-placeholder="true" d="M9 9 L8 8"/> -->
        <path d="M1 2 L3 4"/></svg>
        """
        let plain = "<svg viewBox=\"0 0 10 10\"><path d=\"M1 2 L3 4\"/></svg>"
        #expect(try SVGDocument.parse(svg) == SVGDocument.parse(plain))
    }

    @Test func dayKeyIsRightWhenTheClocksChange() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "America/New_York"))
        let gate = GreetingGate(dayStartHour: 4, calendar: calendar)
        // 2026-03-08: 2 AM jumps to 3 AM. 2026-11-01: 1 AM happens twice.
        for (month, day, before) in [(3, 8, "2026-03-07"), (11, 1, "2026-10-31")] {
            let at4 = try #require(calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: 4, minute: 10)))
            let at3 = try #require(calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: 3, minute: 50)))
            #expect(gate.dayKey(for: at4) == String(format: "2026-%02d-%02d", month, day))
            #expect(gate.dayKey(for: at3) == before)
        }
    }

    @Test(arguments: [
        "I'm not going to bed", "I don't want to go to sleep", "I can't sleep", "sleep later",
        "아직 자러 안 가", "자기 싫어", "이따가 잘게", "나중에 잘게",
        "양파를 잘게 썰어 줘", "잘 자란 나무",
    ])
    func doesNotSleep(phrase: String) {
        #expect(!SleepIntentMatcher().matches(phrase))
    }

    @Test(arguments: ["good night", "I'm going to bed", "나 이제 잘게", "잘 자", "자러 갈게"])
    func stillSleeps(phrase: String) {
        #expect(SleepIntentMatcher().matches(phrase))
    }

    @Test func symlinkedAppCountsAsTheSameApp() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let app = folder.appendingPathComponent("Real.app"), link = folder.appendingPathComponent("Link.app")
        try FileManager.default.createDirectory(at: app, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: app)
        #expect(AppLaunchPlan.plan(requested: [link.path], running: [app.path]).isEmpty)
        #expect(AppLaunchPlan.plan(requested: [link.path, app.path], running: []) == [link.path])
    }
}
