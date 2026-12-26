import Foundation

/// Decides whether a spoken sentence means "I'm going to sleep".
///
/// English phrases match whole words ("sleep" matches "go to sleep" but not
/// "sleepless"). Korean phrases match with spaces ignored, because speech
/// recognition spaces Korean inconsistently ("잘 자" vs "잘자"). A negation such
/// as "I'm not going to sleep" or "안 잘 거야" always wins.
public struct SleepIntentMatcher: Sendable, Equatable {
    public static let defaultKeywords: [String] = [
        "sleep", "good night", "goodnight", "go to bed", "going to bed", "bedtime",
        "잘게", "잘 자", "잘래", "자러", "잘 거야", "굿나잇", "취침",
    ]

    public static let defaultNegations: [String] = [
        "not going to sleep", "not sleep", "don't sleep", "do not sleep", "can't sleep",
        "won't sleep", "not yet", "wait", "cancel", "never mind", "nevermind",
        "안 잘", "안 자", "자지 마", "못 자", "아직 안", "취소",
    ]

    public var keywords: [String]
    public var negations: [String]

    public init(keywords: [String] = SleepIntentMatcher.defaultKeywords,
                negations: [String] = SleepIntentMatcher.defaultNegations) {
        self.keywords = keywords
        self.negations = negations
    }

    /// Adds the user's own words to the defaults, ignoring blanks and repeats.
    public static func withExtraKeywords(_ extra: [String]) -> SleepIntentMatcher {
        var all = defaultKeywords
        for word in extra {
            let trimmed = word.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty, !all.contains(where: { $0.caseInsensitiveCompare(trimmed) == .orderedSame }) {
                all.append(trimmed)
            }
        }
        return SleepIntentMatcher(keywords: all)
    }

    /// Lowercases, turns punctuation into spaces and collapses runs of spaces.
    public static func normalize(_ text: String) -> String {
        let lowered = text.lowercased()
            .replacingOccurrences(of: "\u{2019}", with: "'")
            .replacingOccurrences(of: "\u{2018}", with: "'")
        var out = String.UnicodeScalarView()
        for scalar in lowered.unicodeScalars {
            if CharacterSet.alphanumerics.contains(scalar) || scalar == "'" {
                out.append(scalar)
            } else {
                out.append(" ")
            }
        }
        return String(out).split(separator: " ").joined(separator: " ")
    }

    static func containsHangul(_ text: String) -> Bool {
        text.unicodeScalars.contains { (0xAC00...0xD7A3).contains($0.value) || (0x3131...0x318E).contains($0.value) }
    }

    public func matches(_ transcript: String) -> Bool {
        let text = Self.normalize(transcript)
        guard !text.isEmpty else { return false }
        let padded = " " + text + " "
        let compact = text.replacingOccurrences(of: " ", with: "")

        func contains(_ phrase: String) -> Bool {
            let normalized = Self.normalize(phrase)
            guard !normalized.isEmpty else { return false }
            if Self.containsHangul(normalized) {
                return compact.contains(normalized.replacingOccurrences(of: " ", with: ""))
            }
            return padded.contains(" " + normalized + " ")
        }

        if negations.contains(where: contains) { return false }
        return keywords.contains(where: contains)
    }
}

/// Waits for the sentence to settle before acting on it.
///
/// Speech recognition streams partial results: "sleep" can arrive a moment
/// before "...no, not yet". The controller acts only when the newest transcript
/// still matches after a short quiet gap.
public struct TranscriptSettler: Sendable {
    public var quietGap: TimeInterval

    public init(quietGap: TimeInterval = 0.7) {
        self.quietGap = quietGap
    }

    public enum Decision: Equatable, Sendable {
        case keepListening
        case waitForQuiet
        case act
    }

    /// - Parameters:
    ///   - transcript: the newest partial transcript.
    ///   - lastChange: when the transcript last changed.
    public func decide(transcript: String, lastChange: Date, now: Date, matcher: SleepIntentMatcher) -> Decision {
        guard matcher.matches(transcript) else { return .keepListening }
        return now.timeIntervalSince(lastChange) >= quietGap ? .act : .waitForQuiet
    }
}
