import AppKit
import NotchCore
import SwiftUI

/// Never takes focus from the app in front.
final class NotchPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
    // AppKit may otherwise push a window down below the menu bar.
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
}

/// Hosts the SwiftUI content and reports the pointer over the visible shape only.
final class NotchHostingView: NSHostingView<NotchView> {
    var onPointer: ((Bool) -> Void)?
    var makeMenu: (() -> NSMenu)?
    var hotRect: CGRect = .zero {
        didSet { if hotRect != oldValue { updateTrackingAreas() } }
    }
    private var hotArea: NSTrackingArea?

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let hotArea { removeTrackingArea(hotArea) }
        let area = NSTrackingArea(rect: hotRect, options: [.mouseEnteredAndExited, .mouseMoved, .activeAlways],
                                  owner: self, userInfo: nil)
        addTrackingArea(area)
        hotArea = area
    }

    // SwiftUI adds tracking areas of its own; only ours moves the notch.
    override func mouseEntered(with event: NSEvent) {
        if event.trackingArea === hotArea { onPointer?(true) } else { super.mouseEntered(with: event) }
    }

    override func mouseExited(with event: NSEvent) {
        if event.trackingArea === hotArea { onPointer?(false) } else { super.mouseExited(with: event) }
    }

    override func mouseMoved(with event: NSEvent) {
        // Catches a pointer that arrived while a button was still down.
        onPointer?(hotRect.contains(convert(event.locationInWindow, from: nil)))
        super.mouseMoved(with: event)
    }

    // The panel is never key, so the first click has to count.
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func menu(for event: NSEvent) -> NSMenu? { makeMenu?() }
}

/// One notch on one screen.
@MainActor
final class NotchPanelController: NSObject, NSMenuDelegate {
    let panel: NotchPanel
    let model: NotchViewModel
    private(set) var machine: HoverMachine
    private var host: NotchHostingView!
    private let clock: () -> TimeInterval
    private let pointerLocation: () -> CGPoint
    private var wakeTask: Task<Void, Never>?
    private var shrinkTask: Task<Void, Never>?
    private var isMenuOpen = false
    private var demand: NotchDemand = .none
    private var isShown = false

    init(shape: ScreenShape, timing: HoverTiming, cards: [AnyView],
         makeMenu: @escaping () -> NSMenu,
         clock: @escaping () -> TimeInterval = { ProcessInfo.processInfo.systemUptime },
         pointerLocation: @escaping () -> CGPoint = { NSEvent.mouseLocation }) {
        let layout = NotchLayout(screen: shape)
        model = NotchViewModel(layout: layout)
        machine = HoverMachine(timing: timing)
        self.clock = clock
        self.pointerLocation = pointerLocation
        panel = NotchPanel(contentRect: layout.frame(for: .collapsed),
                           styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        super.init()
        panel.isReleasedWhenClosed = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.isMovable = false
        panel.animationBehavior = .none
        // Above the menu bar, below the greeting screens.
        panel.level = .statusBar
        // Stays out of full-screen apps, where a line at the top would distract.
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenNone, .stationary, .ignoresCycle]

        host = NotchHostingView(rootView: NotchView(model: model, cards: cards, onClick: { [weak self] in
            self?.click()
        }))
        host.sizingOptions = []
        host.onPointer = { [weak self] inside in self?.pointer(inside: inside) }
        host.makeMenu = { [weak self] in
            let menu = makeMenu()
            menu.delegate = self
            return menu
        }
        panel.contentView = host
        syncHotRect()
    }

    func show() {
        isShown = true
        if demand != .hide { panel.orderFrontRegardless() }
    }

    func close() {
        isShown = false
        wakeTask?.cancel()
        shrinkTask?.cancel()
        panel.close()
    }

    func setTiming(_ timing: HoverTiming) { update { machine, _ in machine.timing = timing } }

    /// `opensForAttention` is true on one display only, so a message shows once.
    func setDemand(_ new: NotchDemand, opensForAttention: Bool) {
        let old = demand
        demand = new
        model.isActive = new == .hold || new == .attention
        update { [isMenuOpen] machine, now in
            if (new == .hide) != (old == .hide) { machine.suppress(new == .hide) }
            machine.hold(new == .hold || new == .attention || isMenuOpen, at: now)
            if new == .attention, old != .attention, opensForAttention { machine.open(at: now) }
        }
        guard isShown, (new == .hide) != (old == .hide) else { return }
        if new == .hide { panel.orderOut(nil) } else { panel.orderFrontRegardless() }
    }

    func click() {
        update { $0.click(at: $1) }
        // An open notch may be about to close on a wrong "pointer left": the click shows where it is.
        recheckPointer()
    }

    func pointer(inside: Bool) { update { $0.pointer(inside: inside, at: $1) } }

    // MARK: Menu

    func menuWillOpen(_ menu: NSMenu) { setMenuOpen(true) }
    func menuDidClose(_ menu: NSMenu) { setMenuOpen(false) }

    private func setMenuOpen(_ open: Bool) {
        isMenuOpen = open
        let held = open || demand == .hold || demand == .attention
        update { $0.hold(held, at: $1) }
        // The menu swallowed the pointer's movements, so look again.
        if !open { recheckPointer() }
    }

    // MARK: Applying

    private func update(_ change: (inout HoverMachine, TimeInterval) -> Void) {
        let now = clock()
        change(&machine, now)
        machine.advance(to: now)
        apply()
        scheduleWake()
    }

    private func scheduleWake() {
        wakeTask?.cancel()
        wakeTask = nil
        guard let deadline = machine.nextDeadline else { return }
        let delay = max(0, deadline - clock())
        wakeTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000) + 1_000_000)
            guard !Task.isCancelled else { return }
            self?.update { $0.advance(to: $1) }
        }
    }

    private func apply() {
        let stage = machine.stage
        guard stage != model.stage else { return }
        shrinkTask?.cancel()
        if stage > model.stage {
            if model.stage == .collapsed { model.openedAt = Date() }
            panel.setFrame(model.layout.frame(for: stage), display: true)
        } else {
            // Shrink the window only after the shape has finished shrinking.
            shrinkTask = Task { [weak self] in
                try? await Task.sleep(nanoseconds: UInt64((NotchView.duration + 0.1) * 1_000_000_000))
                guard !Task.isCancelled, let self else { return }
                self.panel.setFrame(self.model.layout.frame(for: self.model.stage), display: true)
                self.syncHotRect()
            }
        }
        model.stage = stage
        syncHotRect()
        recheckPointer()
    }

    /// The shape's place inside the panel, which can be bigger while closing.
    private func syncHotRect() {
        let shape = model.layout.frame(for: model.stage)
        host.hotRect = host.convert(panel.convertFromScreen(shape), from: nil)
    }

    /// Resizing moves the edge under a still pointer, and AppKit sends no event for it.
    private func recheckPointer() {
        // The top edge counts: the pointer rests exactly on it.
        let shape = model.layout.frame(for: model.stage).insetBy(dx: 0, dy: -1)
        let inside = shape.contains(pointerLocation())
        let now = clock()
        machine.pointer(inside: inside, at: now)
        // A slow resize can run past the next deadline. Without this the window
        // would stay at the old size, with no wake-up left to correct it.
        apply()
        scheduleWake()
    }
}
