import Combine
import Foundation
import NotchCore

/// The notch's own options, saved in the app's preferences.
@MainActor
public final class NotchSettings: ObservableObject {
    @Published public var expandDelay: Double { didSet { defaults.set(expandDelay, forKey: Key.expandDelay) } }
    @Published public var closeDelay: Double { didSet { defaults.set(closeDelay, forKey: Key.closeDelay) } }
    @Published public var showsOnAllDisplays: Bool { didSet { defaults.set(showsOnAllDisplays, forKey: Key.allDisplays) } }
    @Published public var showsGlow: Bool { didSet { defaults.set(showsGlow, forKey: Key.glow) } }

    public static let expandRange = 0.2...1.5
    public static let closeRange = 0.2...2.0

    private enum Key {
        static let expandDelay = "notch.expandDelay"
        static let closeDelay = "notch.closeDelay"
        static let allDisplays = "notch.showsOnAllDisplays"
        static let glow = "notch.showsGlow"
    }

    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        func number(_ key: String, _ range: ClosedRange<Double>, _ fallback: Double) -> Double {
            guard let value = defaults.object(forKey: key) as? Double, value.isFinite else { return fallback }
            return min(max(value, range.lowerBound), range.upperBound)
        }
        expandDelay = number(Key.expandDelay, Self.expandRange, 0.4)
        closeDelay = number(Key.closeDelay, Self.closeRange, 0.6)
        showsOnAllDisplays = defaults.object(forKey: Key.allDisplays) as? Bool ?? true
        showsGlow = defaults.object(forKey: Key.glow) as? Bool ?? true
    }

    public var timing: HoverTiming {
        HoverTiming(peek: min(0.15, expandDelay), expand: expandDelay, close: closeDelay)
    }
}
