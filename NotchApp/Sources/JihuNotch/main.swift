import AppKit
import DayBookends
import NotchShell

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let notchSettings = NotchSettings()
    private lazy var settingsWindow = SettingsWindow(settings: notchSettings, controller: .shared)
    private lazy var nameSetup = NameSetupWindow(settings: .shared)
    private lazy var coordinator = NotchCoordinator(
        modules: [DayBookendsModule(controller: .shared)],
        settings: notchSettings,
        openSettings: { [weak self] in self?.settingsWindow.open() })

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Two copies would greet twice and stack two notches.
        if let id = Bundle.main.bundleIdentifier,
           NSRunningApplication.runningApplications(withBundleIdentifier: id).count > 1 {
            NSApp.terminate(nil)
            return
        }
        // For checking the frame alone: no greeting appears and none is recorded.
        if !CommandLine.arguments.contains("--no-greetings") {
            if NameSetupWindow.isNeeded(.shared) {
                nameSetup.open { DayBookendsController.shared.start() }
            } else {
                DayBookendsController.shared.start()
            }
        }
        coordinator.start()
    }

    /// Opening the app again from Finder shows settings, in case the notch can't be found.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        settingsWindow.open()
        return false
    }
}

MainActor.assumeIsolated {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.setActivationPolicy(.accessory)
    withExtendedLifetime(delegate) { app.run() }
}
