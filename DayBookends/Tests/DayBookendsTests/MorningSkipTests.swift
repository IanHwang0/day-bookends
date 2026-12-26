import AppKit
import Testing
@testable import DayBookends

@MainActor
@Suite struct MorningSkipTests {
    private func returnKey(isRepeat: Bool) throws -> NSEvent {
        try #require(NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: 0, context: nil,
            characters: "\r", charactersIgnoringModifiers: "\r", isARepeat: isRepeat, keyCode: 36))
    }

    @Test func onlyANewPressSkips() throws {
        #expect(OverlayPresenter.skipsMorning(try returnKey(isRepeat: false)))
        #expect(!OverlayPresenter.skipsMorning(try returnKey(isRepeat: true)))
    }

    @Test func aClickSkips() throws {
        let click = try #require(NSEvent.mouseEvent(
            with: .leftMouseDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: 0, context: nil,
            eventNumber: 0, clickCount: 1, pressure: 1))
        #expect(OverlayPresenter.skipsMorning(click))
    }
}
