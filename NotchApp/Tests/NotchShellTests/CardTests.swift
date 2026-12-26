import AppKit
import DayBookends
import SwiftUI
import Testing
@testable import NotchShell

@MainActor
@Suite struct CardTests {
    /// The card is made once at launch, so it must not remember that day's date.
    @Test func theDateIsReadWhenTheCardIsDrawn() {
        let shared = DayBookendsController.shared
        let launch = Date(timeIntervalSinceReferenceDate: 800_000_000)
        var today = launch
        var drawn: [Date] = []
        let card = DayBookendsCard(controller: shared, bedtime: shared.bedtime, now: {
            drawn.append(today)
            return today
        })
        today = launch.addingTimeInterval(86_400)
        let host = NSHostingView(rootView: card.frame(width: 360, height: 90))
        host.layoutSubtreeIfNeeded()
        #expect(!drawn.isEmpty)
        #expect(drawn.allSatisfy { $0 == today })
    }

    @Test func theExampleMatchesTheListeningLanguage() {
        #expect(DayBookendsCard.status(.idle, localeID: "ko-KR").contains("잘게"))
        #expect(DayBookendsCard.status(.idle, localeID: "en-US").contains("good night"))
    }
}
