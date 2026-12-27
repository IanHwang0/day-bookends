import AppKit
import DayBookends
import SwiftUI

struct NotchSettingsView: View {
    @ObservedObject var settings: NotchSettings

    var body: some View {
        Form {
            Section("펼치기") {
                delay("펼쳐질 때까지", $settings.expandDelay, NotchSettings.expandRange)
                delay("접힐 때까지", $settings.closeDelay, NotchSettings.closeRange)
            }
            Section("보이기") {
                Toggle("모든 화면에 보이기", isOn: $settings.showsOnAllDisplays)
                Toggle("쉬는 동안에도 얇은 빛 보이기", isOn: $settings.showsGlow)
            }
        }
        .formStyle(.grouped)
    }

    private func delay(_ title: String, _ value: Binding<Double>, _ range: ClosedRange<Double>) -> some View {
        LabeledContent(title) {
            HStack {
                Slider(value: value, in: range, step: 0.1).labelsHidden()
                    .accessibilityLabel(Text(title))
                Text("\(value.wrappedValue, specifier: "%.1f")초").monospacedDigit().frame(width: 44, alignment: .trailing)
            }
        }
    }
}

/// A normal settings window. A menu-less app has no Settings menu to open one from.
@MainActor
public final class SettingsWindow {
    private var window: NSWindow?
    private let settings: NotchSettings
    private let controller: DayBookendsController

    public init(settings: NotchSettings, controller: DayBookendsController) {
        self.settings = settings
        self.controller = controller
    }

    public func open() {
        if window == nil {
            let view = TabView {
                DayBookendsSettingsView(controller: controller).tabItem { Text("좋은 아침, 잘 자") }
                NotchSettingsView(settings: settings).tabItem { Text("노치") }
            }
            .padding(.top, 8)
            .frame(width: 540, height: 620)
            let made = NSWindow(contentViewController: NSHostingController(rootView: view))
            made.title = "\(AppIdentity.name) 설정"
            made.styleMask = [.titled, .closable]
            made.isReleasedWhenClosed = false
            made.center()
            window = made
        }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }
}
