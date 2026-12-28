import Foundation

/// One copy of ani-plan on this Mac. Old builds and backups share its bundle ID,
/// and ani-plan quits whichever copy was running when another one starts. So
/// opening the wrong copy would replace the owner's planner with an old version.
public struct PlannerCopy: Equatable, Sendable {
    public var path: String
    public var version: String

    public init(path: String, version: String) {
        self.path = path
        self.version = version
    }

    /// An installed copy wins, then the newest version, then the order given.
    public static func best(of copies: [PlannerCopy], home: String = NSHomeDirectory()) -> String? {
        func isInstalled(_ copy: PlannerCopy) -> Bool {
            copy.path.hasPrefix("/Applications/") || copy.path.hasPrefix(home + "/Applications/")
        }
        let usable = copies.filter { !$0.path.contains("/.Trash/") }
        let installed = usable.filter(isInstalled)
        let candidates = installed.isEmpty ? usable : installed
        return candidates.reduce(nil as PlannerCopy?) { best, copy in
            guard let best else { return copy }
            return copy.version.compare(best.version, options: .numeric) == .orderedDescending ? copy : best
        }?.path
    }

    /// Nothing while any copy runs, wherever it was started from.
    public static func toOpen(from copies: [PlannerCopy], isRunning: Bool, home: String = NSHomeDirectory()) -> String? {
        isRunning ? nil : best(of: copies, home: home)
    }
}
