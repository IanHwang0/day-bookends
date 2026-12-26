import Foundation

/// What happens after "good night".
public enum NightAction: String, CaseIterable, Codable, Sendable, Identifiable {
    case sleep
    case displayOff
    case shutDown

    public var id: String { rawValue }

    /// Korean label for the settings picker.
    public var title: String {
        switch self {
        case .sleep: return "잠자기"
        case .displayOff: return "화면만 끄기"
        case .shutDown: return "시스템 종료"
        }
    }

    /// Shown under the countdown, for example "3초 뒤에 잠자기 모드로 들어가요".
    public var countdownLabel: String {
        switch self {
        case .sleep: return "잠자기 모드로 들어가요"
        case .displayOff: return "화면을 꺼요"
        case .shutDown: return "맥을 꺼요"
        }
    }

    public var command: PowerCommand {
        switch self {
        case .sleep:
            return .process(path: "/usr/bin/pmset", arguments: ["sleepnow"])
        case .displayOff:
            return .process(path: "/usr/bin/pmset", arguments: ["displaysleepnow"])
        case .shutDown:
            // Goes through System Events, so macOS asks once for Automation
            // permission. Apps with unsaved documents can still stop the shutdown.
            return .appleScript("tell application \"System Events\" to shut down")
        }
    }
}

/// A description of how to carry out a NightAction, kept separate so it can be tested.
public enum PowerCommand: Equatable, Sendable {
    case process(path: String, arguments: [String])
    case appleScript(String)
}

/// Orders the apps to open in the morning.
public enum AppLaunchPlan {
    /// Keeps the user's order, drops blanks, repeats, and apps that are already running.
    /// Paths are compared after resolving a trailing slash so "/Applications/Notes.app/"
    /// and "/Applications/Notes.app" count as the same app.
    public static func plan(requested: [String], running: Set<String>) -> [String] {
        func clean(_ path: String) -> String {
            var p = path.trimmingCharacters(in: .whitespacesAndNewlines)
            while p.count > 1 && p.hasSuffix("/") { p.removeLast() }
            return p
        }
        /// For comparing only: the same app reached through a symlink is one app.
        func identity(_ path: String) -> String {
            URL(fileURLWithPath: path).resolvingSymlinksInPath().path
        }
        let runningApps = Set(running.map { identity(clean($0)) })
        var seen = Set<String>()
        var result: [String] = []
        for raw in requested {
            let path = clean(raw)
            guard !path.isEmpty else { continue }
            let app = identity(path)
            guard !runningApps.contains(app), seen.insert(app).inserted else { continue }
            result.append(path)
        }
        return result
    }
}
