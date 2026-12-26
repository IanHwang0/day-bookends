import CoreGraphics

/// How far the notch is open. Later cases are always at least as big as earlier ones.
public enum NotchStage: Int, Comparable, CaseIterable, Sendable {
    case collapsed, peek, expanded

    public static func < (a: NotchStage, b: NotchStage) -> Bool { a.rawValue < b.rawValue }
}

/// What the layout needs to know about a screen, so it can be tested without one.
public struct ScreenShape: Equatable, Sendable {
    public var frame: CGRect
    /// Height of the camera housing. Zero on screens without a notch.
    public var topInset: CGFloat
    /// Widths of the usable areas beside the housing. Only the widths are used,
    /// so it doesn't matter which coordinate space macOS reports them in.
    public var leftWidth: CGFloat?
    public var rightWidth: CGFloat?

    public init(frame: CGRect, topInset: CGFloat = 0, leftWidth: CGFloat? = nil, rightWidth: CGFloat? = nil) {
        self.frame = frame
        self.topInset = topInset
        self.leftWidth = leftWidth
        self.rightWidth = rightWidth
    }
}

/// Where each stage sits on one screen. Every stage hangs from the top edge and
/// shares one center, so a panel can grow and shrink without the content moving.
public struct NotchLayout: Equatable, Sendable {
    public let hasNotch: Bool
    /// The camera housing, or the bare pill on screens without one.
    public let housing: CGRect
    private let screen: CGRect

    /// The line of light that shows below the housing.
    public static let glowHeight: CGFloat = 3
    public static let pillSize = CGSize(width: 120, height: 7)
    static let peekSideWidth: CGFloat = 96
    static let pillPeekSize = CGSize(width: 260, height: 30)
    static let expandedWidth: CGFloat = 440
    static let expandedContentHeight: CGFloat = 96

    public init(screen shape: ScreenShape) {
        screen = shape.frame
        if shape.topInset > 0, let left = shape.leftWidth, let right = shape.rightWidth,
           shape.frame.width - left - right > 0 {
            hasNotch = true
            housing = CGRect(x: shape.frame.minX + left, y: shape.frame.maxY - shape.topInset,
                             width: shape.frame.width - left - right, height: shape.topInset)
        } else {
            hasNotch = false
            let size = Self.pillSize
            housing = CGRect(x: shape.frame.midX - size.width / 2, y: shape.frame.maxY - size.height,
                             width: size.width, height: size.height)
        }
    }

    public func size(for stage: NotchStage) -> CGSize {
        let wanted: CGSize
        switch stage {
        case .collapsed:
            wanted = CGSize(width: housing.width, height: housing.height + (hasNotch ? Self.glowHeight : 0))
        case .peek:
            wanted = hasNotch
                ? CGSize(width: housing.width + 2 * Self.peekSideWidth, height: housing.height + Self.glowHeight)
                : Self.pillPeekSize
        case .expanded:
            let peek = size(for: .peek)
            wanted = CGSize(width: max(Self.expandedWidth, peek.width),
                            height: (hasNotch ? housing.height : 0) + Self.expandedContentHeight)
        }
        // Grow by whole points on each side: windows sit on whole points, and a
        // half would shift the content while opening.
        let side = ((min(wanted.width, screen.width) - housing.width) / 2).rounded(.down)
        return CGSize(width: housing.width + 2 * side, height: min(wanted.height, screen.height))
    }

    /// Screen coordinates, origin at the bottom left as AppKit uses.
    public func frame(for stage: NotchStage) -> CGRect {
        let size = size(for: stage)
        return CGRect(x: housing.midX - size.width / 2, y: screen.maxY - size.height,
                      width: size.width, height: size.height)
    }
}
