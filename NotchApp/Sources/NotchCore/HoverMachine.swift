import Foundation

/// Hover delays, in seconds.
public struct HoverTiming: Equatable, Sendable {
    public var peek: TimeInterval
    public var expand: TimeInterval
    public var close: TimeInterval
    /// A glance that never opened the panel should disappear faster.
    public var closePeek: TimeInterval

    public init(peek: TimeInterval = 0.15, expand: TimeInterval = 0.4,
                close: TimeInterval = 0.6, closePeek: TimeInterval = 0.2) {
        self.peek = peek
        // Never expand before peeking.
        self.expand = max(peek, expand)
        self.close = close
        self.closePeek = closePeek
    }
}

/// Decides when the notch opens and closes. It has no timer of its own: after
/// every call, wake it again with `advance` at `nextDeadline`. While the pointer
/// is elsewhere there is no deadline, so an idle notch does no work at all.
public struct HoverMachine: Sendable {
    public private(set) var stage: NotchStage = .collapsed
    public var timing: HoverTiming
    private var enteredAt: TimeInterval?
    private var leftAt: TimeInterval?
    private var isHeld = false
    private var isSuppressed = false

    public init(timing: HoverTiming = HoverTiming()) {
        self.timing = timing
    }

    public mutating func pointer(inside: Bool, at now: TimeInterval) {
        advance(to: now)
        guard !isSuppressed else { return }
        if inside {
            leftAt = nil
            if enteredAt == nil { enteredAt = now }
        } else if enteredAt != nil || (stage > .collapsed && leftAt == nil) {
            enteredAt = nil
            leftAt = stage > .collapsed ? now : nil
        }
    }

    public mutating func click(at now: TimeInterval) {
        advance(to: now)
        guard !isSuppressed else { return }
        stage = .expanded
    }

    /// Something in the notch is busy (listening, a menu is open). An open notch
    /// stays open; a closed one stays closed, so other displays don't pop up.
    public mutating func hold(_ held: Bool, at now: TimeInterval) {
        advance(to: now)
        guard held != isHeld else { return }
        isHeld = held
        // Give a full closing delay after the work ends.
        if !held, leftAt != nil { leftAt = now }
    }

    /// Opens without the pointer, to show a message. Closes by itself once
    /// nothing holds it and the pointer is not there.
    public mutating func open(at now: TimeInterval) {
        advance(to: now)
        guard !isSuppressed else { return }
        stage = .expanded
        if enteredAt == nil { leftAt = now }
    }

    /// Closes at once and ignores the pointer, while a full-screen greeting is up.
    public mutating func suppress(_ suppressed: Bool) {
        isSuppressed = suppressed
        guard suppressed else { return }
        stage = .collapsed
        enteredAt = nil
        leftAt = nil
    }

    public mutating func advance(to now: TimeInterval) {
        guard let deadline = nextDeadline, now >= deadline else { return }
        if leftAt != nil {
            stage = .collapsed
            leftAt = nil
        } else if let enteredAt {
            stage = max(stage, now >= enteredAt + timing.expand ? .expanded : .peek)
        }
    }

    public var nextDeadline: TimeInterval? {
        if let leftAt {
            return isHeld ? nil : leftAt + (stage == .expanded ? timing.close : timing.closePeek)
        }
        guard let enteredAt else { return nil }
        switch stage {
        case .collapsed: return enteredAt + timing.peek
        case .peek: return enteredAt + timing.expand
        case .expanded: return nil
        }
    }
}
