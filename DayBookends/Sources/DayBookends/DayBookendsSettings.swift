import Foundation
import Combine
import DayBookendsCore

/// Everything the owner can change, saved in UserDefaults.
@MainActor
public final class DayBookendsSettings: ObservableObject {
    public static let shared = DayBookendsSettings(defaults: .standard)

    private enum Keys {
        static let morningEnabled = "dayBookends.morningEnabled"
        static let ownerName = "dayBookends.ownerName"
        static let showsAniPlan = "dayBookends.showsAniPlan"
        static let opensAniPlan = "dayBookends.opensAniPlan"
        static let timeAwareGreeting = "dayBookends.timeAwareGreeting"
        static let showsRest = "dayBookends.showsRest"
        static let dayStartHour = "dayBookends.dayStartHour"
        static let chimeEnabled = "dayBookends.chimeEnabled"
        static let chimeVolume = "dayBookends.chimeVolume"
        static let appsToLaunch = "dayBookends.appsToLaunch"
        static let nightAction = "dayBookends.nightAction"
        static let extraKeywords = "dayBookends.extraKeywords"
        static let listeningLocaleID = "dayBookends.listeningLocaleID"
        static let confirmSeconds = "dayBookends.confirmSeconds"
        static let bedtimeEnabled = "dayBookends.bedtimeEnabled"
        static let bedtimeMinute = "dayBookends.bedtimeMinute"
    }

    private let defaults: UserDefaults

    @Published public var morningEnabled: Bool { didSet { defaults.set(morningEnabled, forKey: Keys.morningEnabled) } }
    /// What the greeting calls the owner. Empty until they choose.
    @Published public var ownerName: String { didSet { defaults.set(ownerName, forKey: Keys.ownerName) } }
    /// Shows today's plan and pet from ani-plan in the morning.
    @Published public var showsAniPlan: Bool { didSet { defaults.set(showsAniPlan, forKey: Keys.showsAniPlan) } }
    /// Opens ani-plan together with this app.
    @Published public var opensAniPlan: Bool { didSet { defaults.set(opensAniPlan, forKey: Keys.opensAniPlan) } }
    /// Shows how long it has been since good night.
    @Published public var showsRest: Bool { didSet { defaults.set(showsRest, forKey: Keys.showsRest) } }
    /// "good afternoon" / "good evening" when the first unlock is later in the day.
    @Published public var timeAwareGreeting: Bool { didSet { defaults.set(timeAwareGreeting, forKey: Keys.timeAwareGreeting) } }
    /// A new day starts at this hour (0...23).
    @Published public var dayStartHour: Int { didSet { defaults.set(dayStartHour, forKey: Keys.dayStartHour) } }
    @Published public var chimeEnabled: Bool { didSet { defaults.set(chimeEnabled, forKey: Keys.chimeEnabled) } }
    @Published public var chimeVolume: Double { didSet { defaults.set(chimeVolume, forKey: Keys.chimeVolume) } }
    /// File paths of .app bundles, opened in this order after the lettering.
    @Published public var appsToLaunch: [String] { didSet { defaults.set(appsToLaunch, forKey: Keys.appsToLaunch) } }
    @Published public var nightAction: NightAction { didSet { defaults.set(nightAction.rawValue, forKey: Keys.nightAction) } }
    /// The owner's own words that also mean "I'm going to sleep".
    @Published public var extraKeywords: [String] { didSet { defaults.set(extraKeywords, forKey: Keys.extraKeywords) } }
    /// "ko-KR" or "en-US". English sleep words still work while listening in Korean
    /// for many phrases, but recognition is best in the language you speak.
    @Published public var listeningLocaleID: String { didSet { defaults.set(listeningLocaleID, forKey: Keys.listeningLocaleID) } }
    /// Seconds the Cancel button stays up before the night action runs.
    @Published public var confirmSeconds: Int { didSet { defaults.set(confirmSeconds, forKey: Keys.confirmSeconds) } }
    /// Off until the owner picks a bedtime.
    @Published public var bedtimeEnabled: Bool { didSet { defaults.set(bedtimeEnabled, forKey: Keys.bedtimeEnabled) } }
    /// Minutes after midnight.
    @Published public var bedtimeMinute: Int { didSet { defaults.set(bedtimeMinute, forKey: Keys.bedtimeMinute) } }

    /// Korean anywhere in the list counts: many Korean speakers run macOS in
    /// English, and the Korean recognizer still hears "good night" as "굿나잇".
    static func defaultListeningLocale(preferredLanguages: [String]) -> String {
        preferredLanguages.contains { $0 == "ko" || $0.hasPrefix("ko-") } ? "ko-KR" : "en-US"
    }

    public init(defaults: UserDefaults) {
        self.defaults = defaults
        morningEnabled = defaults.object(forKey: Keys.morningEnabled) as? Bool ?? true
        ownerName = defaults.string(forKey: Keys.ownerName) ?? ""
        showsAniPlan = defaults.object(forKey: Keys.showsAniPlan) as? Bool ?? true
        opensAniPlan = defaults.object(forKey: Keys.opensAniPlan) as? Bool ?? true
        showsRest = defaults.object(forKey: Keys.showsRest) as? Bool ?? true
        timeAwareGreeting = defaults.object(forKey: Keys.timeAwareGreeting) as? Bool ?? true
        dayStartHour = defaults.object(forKey: Keys.dayStartHour) as? Int ?? 4
        chimeEnabled = defaults.object(forKey: Keys.chimeEnabled) as? Bool ?? true
        chimeVolume = defaults.object(forKey: Keys.chimeVolume) as? Double ?? 0.6
        appsToLaunch = defaults.stringArray(forKey: Keys.appsToLaunch) ?? []
        nightAction = defaults.string(forKey: Keys.nightAction).flatMap(NightAction.init(rawValue:)) ?? .sleep
        extraKeywords = defaults.stringArray(forKey: Keys.extraKeywords) ?? []
        listeningLocaleID = defaults.string(forKey: Keys.listeningLocaleID)
            ?? Self.defaultListeningLocale(preferredLanguages: Locale.preferredLanguages)
        confirmSeconds = defaults.object(forKey: Keys.confirmSeconds) as? Int ?? 4
        bedtimeEnabled = defaults.object(forKey: Keys.bedtimeEnabled) as? Bool ?? false
        bedtimeMinute = defaults.object(forKey: Keys.bedtimeMinute) as? Int ?? 23 * 60 + 30
    }

    public var matcher: SleepIntentMatcher {
        SleepIntentMatcher.withExtraKeywords(extraKeywords)
    }
}
