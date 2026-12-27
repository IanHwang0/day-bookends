import AppKit
import DayBookends
import SwiftUI

/// Asks on first run what to call the owner.
@MainActor
public final class NameSetupWindow: NSObject, NSWindowDelegate {
    private var window: NSWindow?
    private var onFinish: (() -> Void)?
    private let settings: DayBookendsSettings

    public init(settings: DayBookendsSettings) {
        self.settings = settings
    }

    public static func isNeeded(_ settings: DayBookendsSettings) -> Bool {
        settings.ownerName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// `onFinish` runs once, also when the window is closed without choosing.
    /// In that case the next launch asks again.
    public func open(onFinish: @escaping () -> Void) {
        self.onFinish = onFinish
        let view = NameSetupView(settings: settings) { [weak self] in self?.window?.close() }
        let made = NSWindow(contentViewController: NSHostingController(rootView: view))
        made.title = AppIdentity.name
        made.styleMask = [.titled, .closable]
        made.isReleasedWhenClosed = false
        made.delegate = self
        made.center()
        window = made
        NSApp.activate(ignoringOtherApps: true)
        made.makeKeyAndOrderFront(nil)
    }

    public func windowWillClose(_ notification: Notification) {
        window = nil
        let finish = onFinish
        onFinish = nil
        finish?()
    }
}
