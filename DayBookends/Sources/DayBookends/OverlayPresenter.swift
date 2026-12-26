import AppKit
import SwiftUI

/// State shared by every overlay window (one per screen).
@MainActor
final class OverlayModel: ObservableObject {
    enum Phase: Equatable {
        case hidden
        case visible
        case leaving
    }

    @Published var phase: Phase = .hidden
    @Published var style: BookendStyle = .morning
    @Published var lettering: Lettering = .empty
    @Published var isWritten = false
    @Published var countdown: Int?
    @Published var actionLabel = ""
    @Published var fadeDuration: Double = 0.8
    var writeDuration: Double = 3.0
    var onCancel: (() -> Void)?
}

/// A borderless panel above everything, on every Space, that can take key presses.
final class OverlayPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

/// Shows and hides the full-screen greeting on all screens and runs its timeline.
@MainActor
final class OverlayPresenter {
    struct Timing {
        var appear: Double = 0.6
        var write: Double = 3.0
        var hold: Double = 1.1
        var leave: Double = 0.8
        /// The morning overlay never blocks the Mac for longer than this.
        var hardLimit: Double = 7.0

        static let reducedMotion = Timing(appear: 0.2, write: 0.9, hold: 0.8, leave: 0.4, hardLimit: 4.0)
    }

    let model = OverlayModel()
    private var panels: [OverlayPanel] = []
    private var eventMonitor: Any?
    private var sequence: Task<Void, Never>?
    private var safety: Task<Void, Never>?
    private var isLeaving = false
    /// The app the owner was using, given focus back when the overlay closes.
    private var previousApp: NSRunningApplication?

    var timing: Timing {
        NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? .reducedMotion : Timing()
    }

    // MARK: Morning

    /// Appears, writes the words, holds, then dissolves into the desktop.
    /// Any key or click skips ahead. `onWritten` fires once, even when skipped,
    /// so the morning apps always open.
    func presentMorning(lettering: Lettering, onWritten: @escaping () -> Void, onFinished: @escaping () -> Void) {
        let t = timing
        show(style: .morning, lettering: lettering, writeDuration: t.write)

        let once = Once()
        let fireWritten = {
            guard !once.fired else { return }
            once.fired = true
            onWritten()
        }

        installMonitor(matching: [.keyDown, .leftMouseDown, .rightMouseDown]) { [weak self] _ in
            fireWritten()
            self?.leave(then: onFinished)
            return nil
        }

        sequence = Task { [weak self] in
            guard await OverlayPresenter.pause(t.appear) else { return }
            self?.model.isWritten = true
            guard await OverlayPresenter.pause(t.write) else { return }
            fireWritten()
            guard await OverlayPresenter.pause(t.hold) else { return }
            self?.leave(then: onFinished)
        }
        safety = Task { [weak self] in
            guard await OverlayPresenter.pause(t.hardLimit) else { return }
            fireWritten()
            self?.leave(then: onFinished)
        }
    }

    // MARK: Night

    /// Writes "good night" and shows the countdown with a Cancel button.
    /// Stays up until `dismiss` is called. Esc cancels.
    func presentNight(lettering: Lettering, countdown: Int, actionLabel: String, onCancel: @escaping () -> Void) {
        let t = timing
        show(style: .night, lettering: lettering, writeDuration: t.write * 0.85)
        model.countdown = countdown
        model.actionLabel = actionLabel
        model.onCancel = onCancel

        installMonitor(matching: [.keyDown]) { event in
            if event.keyCode == 53 { // Esc
                onCancel()
                return nil
            }
            return event
        }

        sequence = Task { [weak self] in
            guard await OverlayPresenter.pause(t.appear) else { return }
            self?.model.isWritten = true
        }
    }

    func updateCountdown(_ seconds: Int) {
        model.countdown = seconds
    }

    func dismiss(then completion: @escaping () -> Void = {}) {
        if panels.isEmpty {
            completion()
        } else {
            leave(then: completion)
        }
    }

    /// Closes at once with no animation, for sleep or a user switch.
    func closeNow() {
        closeImmediately()
    }

    var isShowing: Bool { !panels.isEmpty }

    /// A display was plugged in, unplugged or rearranged while the overlay was up:
    /// rebuild the windows so every current screen is covered and none is left
    /// floating on a screen that no longer exists.
    func screensChanged() {
        guard !panels.isEmpty, !isLeaving else { return }
        panels.forEach { $0.orderOut(nil) }
        panels.removeAll()
        makePanels()
        panels.first?.makeKey()
    }

    // MARK: Internals

    private func show(style: BookendStyle, lettering: Lettering, writeDuration: Double) {
        // Keep the owner's app across back-to-back overlays (for example the
        // moon button pressed during the morning greeting).
        let carriedApp = previousApp
        previousApp = nil
        closeImmediately()
        isLeaving = false
        model.style = style
        model.lettering = lettering
        model.writeDuration = writeDuration
        model.isWritten = false
        model.countdown = nil
        model.actionLabel = ""
        model.onCancel = nil
        model.fadeDuration = timing.leave
        model.phase = .hidden

        let front = NSWorkspace.shared.frontmostApplication
        if let front, front.processIdentifier != ProcessInfo.processInfo.processIdentifier {
            previousApp = front
        } else {
            previousApp = carriedApp
        }
        makePanels()
        NSApp.activate()
        (panels.first { $0.screen == NSScreen.main } ?? panels.first)?.makeKey()

        // Next run loop turn, so the fade-in animates from hidden.
        DispatchQueue.main.async { [weak self] in
            self?.model.phase = .visible
        }
    }

    private func makePanels() {
        for screen in NSScreen.screens {
            let panel = OverlayPanel(
                contentRect: screen.frame,
                styleMask: [.borderless, .nonactivatingPanel, .fullSizeContentView],
                backing: .buffered,
                defer: false)
            panel.level = .screenSaver
            panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
            panel.isOpaque = false
            panel.backgroundColor = .clear
            panel.hasShadow = false
            panel.isReleasedWhenClosed = false
            panel.hidesOnDeactivate = false
            panel.setFrame(screen.frame, display: false)
            panel.contentView = NSHostingView(rootView: BookendOverlayView(model: model))
            panel.orderFrontRegardless()
            panels.append(panel)
        }
    }

    private func leave(then completion: @escaping () -> Void) {
        guard !isLeaving, !panels.isEmpty else { return }
        isLeaving = true
        sequence?.cancel()
        safety?.cancel()
        removeMonitor()
        model.phase = .leaving
        let duration = timing.leave
        Task { [weak self] in
            _ = await OverlayPresenter.pause(duration)
            self?.closeImmediately()
            completion()
        }
    }

    private func closeImmediately() {
        sequence?.cancel()
        safety?.cancel()
        removeMonitor()
        let hadPanels = !panels.isEmpty
        panels.forEach { $0.orderOut(nil) }
        panels.removeAll()
        model.phase = .hidden
        isLeaving = false
        // Without this, the keyboard stays with this background app and the
        // owner's next keystrokes go nowhere.
        if hadPanels, let app = previousApp, !app.isTerminated {
            _ = app.activate(options: [])
        }
        previousApp = nil
    }

    private func installMonitor(matching mask: NSEvent.EventTypeMask, handler: @escaping (NSEvent) -> NSEvent?) {
        removeMonitor()
        eventMonitor = NSEvent.addLocalMonitorForEvents(matching: mask, handler: handler)
    }

    private func removeMonitor() {
        if let eventMonitor {
            NSEvent.removeMonitor(eventMonitor)
        }
        eventMonitor = nil
    }

    /// Sleeps for `seconds`. Returns false if the task was cancelled.
    private static func pause(_ seconds: Double) async -> Bool {
        try? await Task.sleep(nanoseconds: UInt64(max(seconds, 0) * 1_000_000_000))
        return !Task.isCancelled
    }
}

/// Makes sure a callback runs only once.
@MainActor
private final class Once {
    var fired = false
}

/// What each screen shows.
struct BookendOverlayView: View {
    @ObservedObject var model: OverlayModel

    var body: some View {
        ZStack {
            AnimatedBackground(style: model.style)
            VStack(spacing: 40) {
                LetteringView(
                    lettering: model.lettering,
                    isWritten: model.isWritten,
                    style: model.style,
                    duration: model.writeDuration)
                    .frame(maxWidth: 920, maxHeight: 300)

                if model.style == .night, let seconds = model.countdown {
                    VStack(spacing: 16) {
                        Text("\(seconds)초 뒤에 \(model.actionLabel)")
                            .font(.system(size: 18, weight: .medium, design: .rounded))
                            .foregroundStyle(model.style.secondaryText)
                            .contentTransition(.numericText())
                            .animation(.default, value: seconds)
                        Button {
                            model.onCancel?()
                        } label: {
                            Text("취소  esc")
                                .font(.system(size: 15, weight: .semibold, design: .rounded))
                                .padding(.horizontal, 22)
                                .padding(.vertical, 9)
                                .background(.white.opacity(0.16), in: Capsule())
                                .foregroundStyle(.white)
                        }
                        .buttonStyle(.plain)
                    }
                    .transition(.opacity)
                }
            }
            .padding(80)
        }
        .opacity(model.phase == .visible ? 1 : 0)
        .scaleEffect(model.phase == .leaving ? 1.06 : 1)
        .blur(radius: model.phase == .leaving ? 14 : 0)
        .animation(.easeInOut(duration: model.fadeDuration), value: model.phase)
        .ignoresSafeArea()
    }
}
