import AppKit
import DayBookendsCore

/// Opens the morning apps one after another, in the background.
@MainActor
enum AppLauncher {
    static func openMorningApps(_ requested: [String]) {
        let running = Set(NSWorkspace.shared.runningApplications.compactMap { $0.bundleURL?.path })
        let plan = AppLaunchPlan.plan(requested: requested, running: running)
        guard !plan.isEmpty else { return }
        Task {
            let configuration = NSWorkspace.OpenConfiguration()
            configuration.activates = false
            for path in plan {
                let url = URL(fileURLWithPath: path)
                guard FileManager.default.fileExists(atPath: url.path) else { continue }
                _ = try? await NSWorkspace.shared.openApplication(at: url, configuration: configuration)
                // A short gap keeps the desktop from stuttering while apps start.
                try? await Task.sleep(nanoseconds: 350_000_000)
            }
        }
    }
}
