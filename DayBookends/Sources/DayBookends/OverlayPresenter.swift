import AppKit
import SwiftUI
import DayBookendsCore

/// Everything the good morning screen shows.
struct MorningContent {
    var lettering: Lettering
    var line: String?
    var note: String?
    var plan: DayPlan?
    var pet: PetArt?

    /// What VoiceOver says when the screen appears.
    var spoken: String {
        [lettering.text, line, note, plan?.open.first.map { "Start with \($0.text)" }]
            .compactMap { $0 }.joined(separator: ". ")
    }
}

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
    /// A quiet line under the morning words.
    @Published var note: String?
    /// The typed part of the greeting, under the lettering.
    @Published var line: String?
    @Published var plan: DayPlan?
    @Published var pet: PetArt?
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
final class OverlayPresenter: OverlayPresenting {
    struct Timing {
        var appear: Double = 0.6
        var write: Double = 3.0
        /// How long the finished morning greeting stays. Any key or click ends it.
        var hold: Double = 20
        var leave: Double = 1.0
        /// The morning overlay never blocks the Mac for longer than this.
        var hardLimit: Double = 28

        static let reducedMotion = Timing(appear: 0.2, write: 0.9, hold: 20, leave: 0.4, hardLimit: 25)
    }

    let model = OverlayModel()
    private(set) var panels: [OverlayPanel] = []
    /// True from `show` until the overlay closes, even while no display is
    /// connected and there are no panels to draw it on.
    private var isPresenting = false
    private var eventMonitor: Any?
    private var sequence: Task<Void, Never>?
    private var safety: Task<Void, Never>?
    private var leaving: Task<Void, Never>?
    /// Everyone waiting for the dissolve to end. Dropped if another overlay takes over.
    private var leaveCompletions: [() -> Void] = []
    private var isLeaving: Bool { leaving != nil }
    /// The morning `onWritten`, until it has run.
    private var pendingWritten: (() -> Void)?
    /// The app the owner was using, given focus back when the overlay closes.
    private var previousApp: NSRunningApplication?

    var timing: Timing {
        if let fixedTiming { return fixedTiming }
        return NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? .reducedMotion : Timing()
    }

    private let fixedTiming: Timing?
    private let putsWindowsOnScreen: Bool
    private let screens: () -> [NSScreen]
    /// Speaks through VoiceOver; silent when it is off.
    private let announce: @MainActor (String) -> Void

    /// Tests pass short timing and keep the windows off screen.
    init(timing: Timing? = nil, putsWindowsOnScreen: Bool = true,
         screens: @escaping () -> [NSScreen] = { NSScreen.screens },
         announce: @escaping @MainActor (String) -> Void = OverlayPresenter.speak) {
        fixedTiming = timing
        self.announce = announce
        self.screens = screens
        self.putsWindowsOnScreen = putsWindowsOnScreen
    }

    // MARK: Morning

    /// Appears, writes the words, holds, then dissolves into the desktop.
    /// Any key or click skips ahead. `onWritten` fires once, even when skipped,
    /// or closed early by sleep, so the morning apps always open.
    func presentMorning(_ content: MorningContent, onWritten: @escaping () -> Void, onFinished: @escaping () -> Void) {
        let t = timing
        show(style: .morning, lettering: content.lettering, writeDuration: t.write)

        pendingWritten = onWritten
        model.line = content.line
        model.note = content.note
        model.plan = content.plan
        model.pet = content.pet
        announce(content.spoken)

        installMonitor(matching: [.keyDown, .leftMouseDown, .rightMouseDown]) { [weak self] event in
            guard Self.skipsMorning(event) else { return nil }
            self?.fireWritten()
            self?.leave(then: onFinished)
            return nil
        }

        sequence = Task { [weak self] in
            guard await OverlayPresenter.pause(t.appear) else { return }
            self?.model.isWritten = true
            guard await OverlayPresenter.pause(t.write) else { return }
            self?.fireWritten()
            guard await OverlayPresenter.pause(t.hold) else { return }
            self?.leave(then: onFinished)
        }
        safety = Task { [weak self] in
            guard await OverlayPresenter.pause(t.hardLimit) else { return }
            self?.fireWritten()
            self?.leave(then: onFinished)
        }
    }

    /// A key still held from typing the password repeats into the greeting. Only a
    /// new press means "skip".
    static func skipsMorning(_ event: NSEvent) -> Bool {
        // `isARepeat` raises an exception for anything but key events.
        event.type != .keyDown || !event.isARepeat
    }

    // MARK: Night

    /// Writes "good night" and shows the countdown with a Cancel button.
    /// Stays up until `dismiss` is called. Esc cancels.
    func presentNight(lettering: Lettering, countdown: Int, actionLabel: String, onCancel: @escaping () -> Void) {
        let t = timing
        // Going to bed now: the morning apps are no longer wanted.
        pendingWritten = nil
        show(style: .night, lettering: lettering, writeDuration: OverlayPresenter.nightWriteDuration(timing: t, countdown: countdown))
        model.countdown = countdown
        model.actionLabel = actionLabel
        model.onCancel = onCancel
        announce(Self.nightAnnouncement(text: lettering.text, countdown: countdown, actionLabel: actionLabel))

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

    /// How to cancel comes first: the countdown is only a few seconds long.
    static func nightAnnouncement(text: String, countdown: Int, actionLabel: String) -> String {
        "취소하려면 esc. \(countdown)초 뒤에 \(actionLabel). \(text)"
    }

    static func speak(_ text: String) {
        guard NSWorkspace.shared.isVoiceOverEnabled, let app = NSApp else { return }
        NSAccessibility.post(element: app.mainWindow ?? app as Any, notification: .announcementRequested, userInfo: [
            .announcement: text,
            .priority: NSAccessibilityPriorityLevel.high.rawValue,
        ])
    }

    /// With a 2 or 3 second countdown the words have to be written faster, or the
    /// screen leaves in the middle of "good night".
    static func nightWriteDuration(timing: Timing, countdown: Int) -> Double {
        let available = Double(countdown) - timing.appear - 0.3
        return min(timing.write * 0.85, max(available, 0.5))
    }

    func updateCountdown(_ seconds: Int) {
        model.countdown = seconds
    }

    func dismiss(then completion: @escaping () -> Void) {
        if !isPresenting {
            completion()
        } else {
            leave(then: completion)
        }
    }

    /// Closes at once with no animation, for sleep or a user switch.
    func closeNow() {
        closeImmediately()
    }

    var isShowing: Bool { isPresenting }

    /// A display was plugged in, unplugged or rearranged while the overlay was up:
    /// rebuild the windows so every current screen is covered and none is left
    /// floating on a screen that no longer exists.
    func screensChanged() {
        guard isPresenting, !isLeaving else { return }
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
        model.style = style
        model.lettering = lettering
        model.writeDuration = writeDuration
        model.isWritten = false
        model.countdown = nil
        model.line = nil
        model.note = nil
        model.plan = nil
        model.pet = nil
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
        isPresenting = true
        makePanels()
        guard putsWindowsOnScreen else {
            model.phase = .visible
            return
        }
        NSApp.activate()
        (panels.first { $0.screen == NSScreen.main } ?? panels.first)?.makeKey()

        // Next run loop turn, so the fade-in animates from hidden.
        DispatchQueue.main.async { [weak self] in
            guard let self, self.isPresenting, !self.isLeaving else { return }
            self.model.phase = .visible
        }
    }

    private func makePanels() {
        for screen in screens() {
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
            if putsWindowsOnScreen { panel.orderFrontRegardless() }
            panels.append(panel)
        }
    }

    private func leave(then completion: @escaping () -> Void) {
        guard isPresenting else { return }
        leaveCompletions.append(completion)
        guard !isLeaving else { return }
        sequence?.cancel()
        safety?.cancel()
        removeMonitor()
        model.phase = .leaving
        let duration = timing.leave
        leaving = Task { [weak self] in
            // Cancelled when a new overlay or `closeNow` takes over. Without that,
            // this would close the new overlay and leave its countdown running unseen.
            guard await OverlayPresenter.pause(duration), let self else { return }
            let completions = self.leaveCompletions
            self.closeImmediately()
            completions.forEach { $0() }
        }
    }

    private func fireWritten() {
        let action = pendingWritten
        pendingWritten = nil
        action?()
    }

    private func closeImmediately() {
        fireWritten()
        leaving?.cancel()
        leaving = nil
        leaveCompletions = []
        sequence?.cancel()
        safety?.cancel()
        removeMonitor()
        let wasPresenting = isPresenting
        isPresenting = false
        panels.forEach { $0.orderOut(nil) }
        panels.removeAll()
        model.phase = .hidden
        // Without this, the keyboard stays with this background app and the
        // owner's next keystrokes go nowhere.
        if wasPresenting, putsWindowsOnScreen, let app = previousApp, !app.isTerminated {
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

                if model.style == .morning {
                    morningDetails.modifier(FadesInAfterWriting(model: model))
                }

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

            if model.style == .morning {
                Text("아무 키나 누르면 닫혀요")
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundStyle(model.style.secondaryText)
                    .modifier(FadesInAfterWriting(model: model))
                    .frame(maxHeight: .infinity, alignment: .bottom)
                    .padding(.bottom, 32)
            }
        }
        .opacity(model.phase == .visible ? 1 : 0)
        .scaleEffect(model.phase == .leaving ? 1.06 : 1)
        .blur(radius: model.phase == .leaving ? 14 : 0)
        .animation(.easeInOut(duration: model.fadeDuration), value: model.phase)
        .ignoresSafeArea()
    }

    @ViewBuilder private var morningDetails: some View {
        VStack(spacing: 28) {
            if let line = model.line {
                Text(line)
                    .font(.system(size: 30, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
            }
            if model.pet != nil || model.plan?.items.isEmpty == false {
                MorningPlanView(plan: model.plan, pet: model.pet, style: model.style)
            }
            if let note = model.note {
                Text(note)
                    .font(.system(size: 20, weight: .medium, design: .rounded))
                    .foregroundStyle(model.style.secondaryText)
            }
        }
    }
}

/// Fades in as the words finish.
private struct FadesInAfterWriting: ViewModifier {
    @ObservedObject var model: OverlayModel

    func body(content: Content) -> some View {
        content
            .opacity(model.isWritten ? 1 : 0)
            .animation(.easeIn(duration: 0.6).delay(model.writeDuration * 0.6), value: model.isWritten)
    }
}
