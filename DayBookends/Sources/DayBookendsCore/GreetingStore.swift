import Foundation

/// Remembers which bookend day last got a greeting.
public protocol GreetingStore: AnyObject {
    var lastGreetingDayKey: String? { get set }
    /// When the owner last finished a real (not preview) good night.
    var lastGoodNightAt: Date? { get set }
    /// When the current rest began. Nil once the owner has come back to the Mac.
    var restStartedAt: Date? { get set }
    /// The bedtime whose reminder is already dealt with.
    var handledBedtime: Date? { get set }
}

public final class UserDefaultsGreetingStore: GreetingStore {
    public static let defaultKey = "dayBookends.lastGreetingDayKey"
    public static let goodNightKey = "dayBookends.lastGoodNightAt"
    public static let restKey = "dayBookends.restStartedAt"
    public static let handledBedtimeKey = "dayBookends.handledBedtime"

    private let defaults: UserDefaults
    private let key: String

    public init(defaults: UserDefaults = .standard, key: String = UserDefaultsGreetingStore.defaultKey) {
        self.defaults = defaults
        self.key = key
    }

    public var lastGoodNightAt: Date? {
        get { defaults.object(forKey: Self.goodNightKey) as? Date }
        set { save(newValue, Self.goodNightKey) }
    }

    public var restStartedAt: Date? {
        get { defaults.object(forKey: Self.restKey) as? Date }
        set { save(newValue, Self.restKey) }
    }

    public var handledBedtime: Date? {
        get { defaults.object(forKey: Self.handledBedtimeKey) as? Date }
        set { save(newValue, Self.handledBedtimeKey) }
    }

    private func save(_ date: Date?, _ key: String) {
        if let date { defaults.set(date, forKey: key) } else { defaults.removeObject(forKey: key) }
    }

    public var lastGreetingDayKey: String? {
        get { defaults.string(forKey: key) }
        set {
            if let newValue {
                defaults.set(newValue, forKey: key)
            } else {
                defaults.removeObject(forKey: key)
            }
        }
    }
}

/// For tests and previews.
public final class InMemoryGreetingStore: GreetingStore {
    public var lastGreetingDayKey: String?
    public var lastGoodNightAt: Date?
    public var restStartedAt: Date?
    public var handledBedtime: Date?
    public init(lastGreetingDayKey: String? = nil, lastGoodNightAt: Date? = nil) {
        self.lastGreetingDayKey = lastGreetingDayKey
        self.lastGoodNightAt = lastGoodNightAt
    }
}
