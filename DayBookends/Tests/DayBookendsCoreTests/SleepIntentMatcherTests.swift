import Foundation
import Testing
@testable import DayBookendsCore

@Suite struct SleepIntentMatcherTests {
    private let matcher = SleepIntentMatcher()

    @Test func englishSleepPhrases() {
        #expect(matcher.matches("I'm going to sleep"))
        #expect(matcher.matches("Okay, SLEEP now."))
        #expect(matcher.matches("good night"))
        #expect(matcher.matches("Goodnight!"))
        #expect(matcher.matches("time to go to bed"))
        #expect(matcher.matches("I’m going to sleep")) // typographic apostrophe
    }

    @Test func koreanSleepPhrasesIgnoreSpacing() {
        #expect(matcher.matches("나 이제 잘게"))
        #expect(matcher.matches("잘게요"))
        #expect(matcher.matches("잘자"))
        #expect(matcher.matches("잘 자"))
        #expect(matcher.matches("이제 자러 갈게"))
        #expect(matcher.matches("굿나잇"))
    }

    @Test func negationsWin() {
        #expect(!matcher.matches("I'm not going to sleep yet"))
        #expect(!matcher.matches("don't sleep"))
        #expect(!matcher.matches("I can't sleep"))
        #expect(!matcher.matches("나 아직 안 잘 거야"))
        #expect(!matcher.matches("안잘래"))
        #expect(!matcher.matches("자지 마"))
    }

    @Test func wholeWordsOnlyInEnglish() {
        #expect(!matcher.matches("Sleepless in Seattle"))
        #expect(!matcher.matches("open the sleepy hollow file"))
        #expect(!matcher.matches("bedroom lights"))
    }

    @Test func unrelatedOrEmpty() {
        #expect(!matcher.matches(""))
        #expect(!matcher.matches("   "))
        #expect(!matcher.matches("open Safari"))
        #expect(!matcher.matches("오늘 날씨 어때"))
    }

    @Test func extraKeywords() {
        let custom = SleepIntentMatcher.withExtraKeywords(["꿀잠", "  ", "lights out", "SLEEP"])
        #expect(custom.matches("꿀잠 잘 시간"))
        #expect(custom.matches("Lights out!"))
        // Blanks and repeats are ignored.
        #expect(custom.keywords.count == SleepIntentMatcher.defaultKeywords.count + 2)
    }

    @Test func normalize() {
        #expect(SleepIntentMatcher.normalize("  Good,   NIGHT!! ") == "good night")
        #expect(SleepIntentMatcher.normalize("I’m") == "i'm")
    }
}
