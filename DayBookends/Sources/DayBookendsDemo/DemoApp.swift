import AppKit
import SwiftUI
import DayBookends

/// A menu bar app for trying Day Bookends before it goes into the notch app.
/// `swift run DayBookendsDemo` can preview both screens. Listening needs a
/// real .app with the Info.plist keys in HostApp/ (see README).
@main
@MainActor
struct DayBookendsDemoApp: App {
    @ObservedObject private var controller = DayBookendsController.shared

    init() {
        DayBookendsController.shared.start()
    }

    var body: some Scene {
        MenuBarExtra("Day Bookends", systemImage: "sun.horizon") {
            Button("아침 인사 미리 보기") { controller.previewMorning() }
            Button("오늘 인사 기록 지우기") { controller.resetTodaysGreeting() }
            Divider()
            Button("잘 자 (듣기 시작)") { controller.startListening() }
            Button("잘 자 화면 미리 보기 (잠들지 않음)") { controller.previewNight() }
            Divider()
            SettingsLink { Text("설정…") }
            Button("끝내기") { NSApplication.shared.terminate(nil) }
                .keyboardShortcut("q")
        }
        Settings {
            DayBookendsSettingsView(controller: .shared)
        }
    }
}
