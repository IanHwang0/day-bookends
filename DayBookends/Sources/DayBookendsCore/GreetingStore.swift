import Foundation

/// Remembers which bookend day last got a greeting.
public protocol GreetingStore: AnyObject {
    var lastGreetingDayKey: String? { get set }
    /// When the owner last finished a real (not preview) good night.
    var lastGoodNightAt: Date? { get set }
}

public final class UserDefaultsGreetingStore: GreetingStore {
    public static let defaultKey = "dayBookends.lastGreetingDayKey"
    public static let goodNightKey = "dayBookends.lastGoodNightAt"

    private let defaults: UserDefaults
    private let key: String

    public init(defaults: UserDefaults = .standard, key: String = UserDefaultsGreetingStore.defaultKey) {
        self.defaults = defaults
        self.key = key
    }

    public var lastGoodNightAt: Date? {
        get { defaults.object(forKey: Self.goodNightKey) as? Date }
        set {
            if let newValue {
                defaults.set(newValue, forKey: Self.goodNightKey)
            } else {
                defaults.removeObject(forKey: Self.goodNightKey)
            }
        }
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
    public init(lastGreetingDayKey: String? = nil, lastGoodNightAt: Date? = nil) {
        self.lastGreetingDayKey = lastGreetingDayKey
        self.lastGoodNightAt = lastGoodNightAt
    }
}
