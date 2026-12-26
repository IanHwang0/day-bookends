import Combine
import SwiftUI

/// What a module needs from the notch right now.
public enum NotchDemand: Int, Comparable, Sendable {
    /// Nothing: the notch follows the pointer.
    case none
    /// Busy: an open notch stays open.
    case hold
    /// Has a message to show: the notch opens on the main display.
    case attention
    /// Covers the screen itself: the notch gets out of the way.
    case hide

    public static func < (a: NotchDemand, b: NotchDemand) -> Bool { a.rawValue < b.rawValue }
}

/// A feature living in the notch. The shell knows nothing else about it.
@MainActor
public protocol NotchModule: AnyObject {
    var id: String { get }
    var demand: NotchDemand { get }
    /// One short symbol shown beside the notch on peek and lighting the glow while active.
    var peekSymbol: String { get }
    /// Sent after `demand` or `peekSymbol` changed.
    var changes: AnyPublisher<Void, Never> { get }
    func makeCard() -> AnyView
    /// Extra items for the right-click menu.
    func makeMenuItems() -> [NotchMenuItem]
}

public struct NotchMenuItem {
    public let title: String
    public let action: @MainActor () -> Void

    public init(_ title: String, action: @escaping @MainActor () -> Void) {
        self.title = title
        self.action = action
    }
}
