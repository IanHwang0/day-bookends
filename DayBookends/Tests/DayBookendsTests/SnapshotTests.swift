import AppKit
import SwiftUI
import Testing
@testable import DayBookends

/// Draws the screens to PNG files without showing a window. Runs only when asked:
/// `DAYBOOKENDS_SNAPSHOTS=/some/folder ./scripts/test.sh --filter SnapshotTests`
@MainActor
@Suite(.enabled(if: ProcessInfo.processInfo.environment["DAYBOOKENDS_SNAPSHOTS"] != nil))
struct SnapshotTests {
    @Test func screens() async throws {
        _ = NSApplication.shared
        let folder = URL(fileURLWithPath: ProcessInfo.processInfo.environment["DAYBOOKENDS_SNAPSHOTS"]!)
        let morning = OverlayModel()
        morning.lettering = LetteringLibrary.firstUnlock(text: "good morning")
        morning.note = "7시간 12분 쉬었어요"
        let night = OverlayModel()
        night.style = .night
        night.lettering = LetteringLibrary.night()
        night.countdown = 3
        night.actionLabel = "잠자기 모드로 들어가요"
        for (name, model) in [("morning", morning), ("night", night)] {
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
