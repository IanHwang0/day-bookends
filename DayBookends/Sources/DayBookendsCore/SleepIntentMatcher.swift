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
        "굿나이트", "잔다", "자야겠", "자야지", "잘 시간",
        "잘 거예요", "잘 거에요", "잘 겁니다", "자려고", "자야 돼", "자야 해", "자고 싶", "이제 자자", "그만 자자",
        "잘께", "잘꺼야", "자겠습니다", "굿밤", "꿈나라로",
        "sleeping now", "nighty night", "hit the hay",
        "주무세요", "to bed", "time for bed", "night night",
        "call it a night", "calling it a night", "hitting the hay", "hit the sack", "hitting the sack",
        "i'm going to crash", "i'm gonna crash", "sleepy time",
    ]

    public static let defaultNegations: [String] = [
        "not going to sleep", "not sleep", "don't sleep", "do not sleep", "can't sleep",
        "won't sleep", "not yet", "wait", "cancel", "never mind", "nevermind",
        "not", "don't", "can't", "won't", "didn't", "couldn't", "shouldn't", "sleep later",
        "안 잘", "안 자", "자지 마", "못 자", "아직 안", "취소",
        "자러 안", "자러 가지", "자기 싫", "자러 가기 싫", "잘 거 아니", "이따 잘", "이따가 잘", "나중에 잘",
        "시간 아니", "시간이 아니", "잔다고", "잔다는",
        "자고 싶지", "자려고 했", "잘 자리", "잘 자고 일어",
        // Questions and talk about sleep, not a decision to go.
        "언제", "몇 시에", "누가", "잔다면", "자러 갈까", "잘 자는", "잘 자고 있", "잘 시간 아직",
        "취침 시간 바", "취침 모드", "자자고",
        "never sleep", "more sleep", "sleep is", "how do i sleep", "good night's sleep", "to bed later",
        // Someone else sleeping, or sleep as a topic.
        "아기가 잘 자", "아이가 잘 자", "애가 잘 자", "잘 자네", "잘 자라고", "잘래 말래",
        "자러 갔", "자러 간대", "자러 가래",
        "sleep timer", "sleep mode", "sleep schedule", "bedtime story", "went to bed", "before i go to bed",
        "he is going to bed", "she is going to bed", "he's going to bed", "she's going to bed",
        "they are going to bed", "they're going to bed",
        // Asking about last night.
        "did you sleep", "did i sleep",
        // Same sounds, different meaning: cutting finely, cutting well, grown well.
        "잘게 썰", "잘게 잘라", "잘게 자르", "잘게 다져", "잘게 다진", "잘게 부", "잘게 쪼",
        "잘 자르", "잘 자란", "잘 자랐",
    ]

    /// Count only when they are all that was said: "자자" is good night, but
    /// "자자, 시작해 볼까" and "night mode" are not.
    static let wholePhrases: Set<String> = [
        "자자", "우리자자", "얼른자자", "빨리자자", "night",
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

    /// Why a word the owner wants to add would not work.
    public enum WordProblem: Equatable, Sendable {
        /// Nothing in it can be heard, such as "!!".
        case empty
        /// One Korean syllable starts too many other words: "자" would also hear "자동차".
        case tooShort
        /// It contains a "not sleeping" phrase, and those always win.
        case negated
        /// It already works.
        case known
    }

    /// Checks a new word against everything this matcher already understands.
    public func problem(adding word: String) -> WordProblem? {
        let normalized = Self.normalize(word)
        if normalized.isEmpty { return .empty }
        if Self.containsHangul(normalized), normalized.count == 1 { return .tooShort }
        if !SleepIntentMatcher(keywords: [word], negations: negations).matches(word) { return .negated }
        return matches(word) ? .known : nil
    }

    /// Lowercases, turns punctuation into spaces and collapses runs of spaces.
    public static func normalize(_ text: String) -> String {
        // Hangul can arrive as separate letters (file names, some input methods).
        let lowered = text.precomposedStringWithCanonicalMapping.lowercased()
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

        // Where each word begins in `compact`.
        var wordStarts: [String.Index] = []
        var length = 0
        for word in text.split(separator: " ") {
            wordStarts.append(compact.index(compact.startIndex, offsetBy: length))
            length += word.count
        }

        /// Keywords must begin where a word begins, so "혼자러닝" is not "자러".
        /// Negations match anywhere: missing one is worse than missing a keyword.
        func contains(_ phrase: String, atWordStart: Bool) -> Bool {
            let normalized = Self.normalize(phrase)
            guard !normalized.isEmpty else { return false }
            if Self.containsHangul(normalized) {
                let target = normalized.replacingOccurrences(of: " ", with: "")
                guard atWordStart else { return compact.contains(target) }
                return wordStarts.contains { compact[$0...].hasPrefix(target) }
            }
            return padded.contains(" " + normalized + " ")
        }

        if negations.contains(where: { contains($0, atWordStart: false) }) { return false }
        if Self.wholePhrases.contains(compact) { return true }
        return keywords.contains(where: { contains($0, atWordStart: true) })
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
