import AppKit
import SwiftUI
import Testing
@testable import DayBookends
import DayBookendsCore

/// Draws the screens to PNG files without showing a window. Runs only when asked:
/// `DAYBOOKENDS_SNAPSHOTS=/some/folder ./scripts/test.sh --filter SnapshotTests`
@MainActor
@Suite(.enabled(if: ProcessInfo.processInfo.environment["DAYBOOKENDS_SNAPSHOTS"] != nil))
struct SnapshotTests {
    @Test func screens() async throws {
        _ = NSApplication.shared
        let folder = URL(fileURLWithPath: ProcessInfo.processInfo.environment["DAYBOOKENDS_SNAPSHOTS"]!)
        let pet = AniPlanLink().pet()
        let morning = self.morning(name: "sir", pet: pet)
        let korean = self.morning(name: "지후", pet: pet)
        let night = OverlayModel()
        night.style = .night
        night.lettering = LetteringLibrary.night()
        night.countdown = 3
        night.actionLabel = "잠자기 모드로 들어가요"
        for (name, model) in [("morning", morning), ("morning-korean", korean), ("night", night)] {
            model.fadeDuration = 0.01
            model.writeDuration = 0.4
            model.phase = .visible
            try await save(BookendOverlayView(model: model), size: CGSize(width: 1440, height: 900), after: {
                model.isWritten = true
            }, to: folder.appendingPathComponent("\(name).png"))
        }
        let rig = Rig()
        rig.settings.appsToLaunch = ["/System/Applications/Notes.app", "/Applications/Moved Away.app"]
        rig.settings.extraKeywords = ["꿀잠", "lights out"]
        try await save(DayBookendsSettingsView(controller: rig.controller), size: CGSize(width: 520, height: 1500),
                       after: {}, to: folder.appendingPathComponent("settings.png"))
        try await save(NameSetupView(settings: rig.settings, onDone: {}).background(Color(nsColor: .windowBackgroundColor)),
                       size: CGSize(width: 460, height: 420), after: {}, to: folder.appendingPathComponent("setup.png"))
    }

    private func morning(name: String, pet: PetArt?) -> OverlayModel {
        let greeting = MorningGreeting(phrase: "good morning", name: name)
        let model = OverlayModel()
        model.lettering = LetteringLibrary.firstUnlock(text: greeting.lettering)
        model.line = greeting.line
        model.note = "7시간 12분 쉬었어요"
        model.plan = DayPlan(items: [
            .init(text: "아침 루틴", done: false), .init(text: "물 한 잔 마시기", done: true),
            .init(text: "영어 회화 20분", done: false), .init(text: "포트폴리오 첫 화면 문구를 다시 쓰고 친구에게 보여 주기", done: false),
            .init(text: "산책", done: false), .init(text: "방 정리", done: false),
        ])
        model.pet = pet
        return model
    }

    private func save(_ view: some View, size: CGSize, after change: () -> Void, to url: URL) async throws {
        let host = NSHostingView(rootView: view)
        host.frame = CGRect(origin: .zero, size: size)
        let window = NSWindow(contentRect: host.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        await pause(0.2)
        change()
        await pause(1.2)
        host.layoutSubtreeIfNeeded()
        let image = try #require(host.bitmapImageRepForCachingDisplay(in: host.bounds))
        host.cacheDisplay(in: host.bounds, to: image)
        try #require(image.representation(using: .png, properties: [:])).write(to: url)
    }
}
