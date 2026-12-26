import AppKit
import CoreGraphics
import DayBookendsCore

/// Tells the controller when the owner comes back to the Mac, and when the Mac
/// is about to go away (sleep, or another user taking the screen).
@MainActor
final class SystemEventMonitor {
    enum Event {
        /// The displays came back on. Used instead of `didWake` because Power Nap
        /// "dark wakes" can post `didWake` with the screen still off.
        case screensDidWake
        case screenUnlocked
        case screenLocked
        case sessionBecameActive
        case willSleep
        case sessionResignedActive
        case screensChanged
        /// The clock or the time zone was changed.
        case clockChanged
    }

    var onEvent: ((Event) -> Void)?

    private var workspaceTokens: [NSObjectProtocol] = []
    private var otherTokens: [(NotificationCenter, NSObjectProtocol)] = []

    func start() {
        guard workspaceTokens.isEmpty else { return }
        let workspace = NSWorkspace.shared.notificationCenter
        let pairs: [(Notification.Name, Event)] = [
            (NSWorkspace.screensDidWakeNotification, .screensDidWake),
            (NSWorkspace.sessionDidBecomeActiveNotification, .sessionBecameActive),
            (NSWorkspace.willSleepNotification, .willSleep),
            (NSWorkspace.sessionDidResignActiveNotification, .sessionResignedActive),
        ]
        for (name, event) in pairs {
            workspaceTokens.append(workspace.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor in self?.onEvent?(event) }
            })
        }
        // Not formally documented, but posted on every lock and unlock, and widely used by
        // menu bar apps. Display wake plus the lock state is the fallback.
        let distributed = DistributedNotificationCenter.default()
        for (name, event) in [("com.apple.screenIsUnlocked", Event.screenUnlocked),
                              ("com.apple.screenIsLocked", .screenLocked)] {
            otherTokens.append((distributed, distributed.addObserver(
                forName: Notification.Name(name), object: nil, queue: .main
            ) { [weak self] _ in
                Task { @MainActor in self?.onEvent?(event) }
            }))
        }
        let center = NotificationCenter.default
        otherTokens.append((center, center.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.onEvent?(.screensChanged) }
        }))
        for name in [Notification.Name.NSSystemClockDidChange, .NSSystemTimeZoneDidChange] {
            otherTokens.append((center, center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor in self?.onEvent?(.clockChanged) }
            }))
        }
    }

    func stop() {
        let workspace = NSWorkspace.shared.notificationCenter
        workspaceTokens.forEach { workspace.removeObserver($0) }
        otherTokens.forEach { pair in pair.0.removeObserver(pair.1) }
        workspaceTokens.removeAll()
        otherTokens.removeAll()
    }
}

enum ScreenLockState {
    private static var sessionInfo: [String: Any] {
        (CGSessionCopyCurrentDictionary() as? [String: Any]) ?? [:]
    }

    /// True while the lock screen is showing.
    static var isLocked: Bool {
        (sessionInfo["CGSSessionScreenIsLocked"] as? Bool) ?? false
    }

    /// False while another user is on screen (fast user switching).
    static var isOnConsole: Bool {
        (sessionInfo["kCGSSessionOnConsoleKey"] as? Bool) ?? true
    }

    static func snapshot(isOverlayShowing: Bool) -> SessionSnapshot {
        SessionSnapshot(isLocked: isLocked, isOnConsole: isOnConsole, isOverlayShowing: isOverlayShowing)
    }
}
