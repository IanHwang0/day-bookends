import Foundation

/// The line under "good morning": how long it has been since good night.
public enum RestNote {
    /// Shorter is a nap, longer means good night was not used last night.
    static let plausible: ClosedRange<TimeInterval> = 3 * 3600...14 * 3600

    /// Says "rested", not "slept": the Mac only knows when it was put away.
    public static func text(lastGoodNightAt: Date?, now: Date) -> String? {
        guard let lastGoodNightAt else { return nil }
        let elapsed = now.timeIntervalSince(lastGoodNightAt)
        guard plausible.contains(elapsed) else { return nil }
        let minutes = Int(elapsed / 60)
        let (hours, rest) = (minutes / 60, minutes % 60)
        return rest == 0 ? "\(hours)시간 쉬었어요" : "\(hours)시간 \(rest)분 쉬었어요"
    }
}
