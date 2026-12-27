import Foundation
import Testing
@testable import DayBookends

/// Uses a fake login item; the Mac's real Login Items are never touched.
@MainActor
struct LaunchAtLoginTests {
    final class FakeItem {
        var status: LaunchAtLogin.Status
        var afterRegister: LaunchAtLogin.Status = .on
        var error: Error?
        var calls: [String] = []

        init(_ status: LaunchAtLogin.Status) { self.status = status }

        var login: LaunchAtLogin {
            LaunchAtLogin(
                status: { self.status },
                register: {
                    self.calls.append("register")
                    self.status = self.afterRegister
                    if let error = self.error { throw error }
                },
                unregister: {
                    self.calls.append("unregister")
                    if let error = self.error { throw error }
                    self.status = .off
                })
        }
    }

    struct Refused: LocalizedError { var errorDescription: String? { "refused" } }

    @Test func turningOffWhileWaitingCancelsTheRequest() {
        let item = FakeItem(.waitingForApproval)
        #expect(item.login.isOn)
        #expect(item.login.set(false) == nil)
        #expect(item.calls == ["unregister"])
        #expect(!item.login.isOn)
    }

    @Test func turningOnSaysWhenApprovalIsNeeded() {
        let item = FakeItem(.off)
        item.afterRegister = .waitingForApproval
        #expect(item.login.set(true) == LaunchAtLogin.approvalMessage)
        #expect(item.login.isOn)
    }

    @Test func anErrorThatLeavesItWaitingAsksForApproval() {
        let item = FakeItem(.off)
        item.afterRegister = .waitingForApproval
        item.error = Refused()
        #expect(item.login.set(true) == LaunchAtLogin.approvalMessage)
    }

    @Test func aRealFailureIsShownAndTheSwitchGoesBack() {
        let item = FakeItem(.off)
        item.afterRegister = .off
        item.error = Refused()
        #expect(item.login.set(true) == "refused")
        #expect(!item.login.isOn)
    }

    @Test func aFailedTurnOffStaysOn() {
        let item = FakeItem(.on)
        item.error = Refused()
        #expect(item.login.set(false) == "refused")
        #expect(item.login.isOn)
    }

    @Test(arguments: [true, false])
    func nothingIsCalledWhenAlreadyThere(enabled: Bool) {
        let item = FakeItem(enabled ? .on : .off)
        #expect(item.login.set(enabled) == nil)
        #expect(item.calls.isEmpty)
    }
}
