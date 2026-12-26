import XCTest
@testable import DayBookendsCore

final class SleepIntentMatcherTests: XCTestCase {
    private let matcher = SleepIntentMatcher()

    func testEnglishSleepPhrases() {
        XCTAssertTrue(matcher.matches("I'm going to sleep"))
        XCTAssertTrue(matcher.matches("Okay, SLEEP now."))
        XCTAssertTrue(matcher.matches("good night"))
        XCTAssertTrue(matcher.matches("Goodnight!"))
        XCTAssertTrue(matcher.matches("time to go to bed"))
        XCTAssertTrue(matcher.matches("I’m going to sleep")) // typographic apostrophe
    }

    func testKoreanSleepPhrasesIgnoreSpacing() {
        XCTAssertTrue(matcher.matches("나 이제 잘게"))
        XCTAssertTrue(matcher.matches("잘게요"))
        XCTAssertTrue(matcher.matches("잘자"))
        XCTAssertTrue(matcher.matches("잘 자"))
        XCTAssertTrue(matcher.matches("이제 자러 갈게"))
        XCTAssertTrue(matcher.matches("굿나잇"))
    }

    func testNegationsWin() {
        XCTAssertFalse(matcher.matches("I'm not going to sleep yet"))
        XCTAssertFalse(matcher.matches("don't sleep"))
        XCTAssertFalse(matcher.matches("I can't sleep"))
        XCTAssertFalse(matcher.matches("나 아직 안 잘 거야"))
        XCTAssertFalse(matcher.matches("안잘래"))
        XCTAssertFalse(matcher.matches("자지 마"))
    }

    func testWholeWordsOnlyInEnglish() {
        XCTAssertFalse(matcher.matches("Sleepless in Seattle"))
        XCTAssertFalse(matcher.matches("open the sleepy hollow file"))
        XCTAssertFalse(matcher.matches("bedroom lights"))
    }

    func testUnrelatedOrEmpty() {
        XCTAssertFalse(matcher.matches(""))
        XCTAssertFalse(matcher.matches("   "))
        XCTAssertFalse(matcher.matches("open Safari"))
        XCTAssertFalse(matcher.matches("오늘 날씨 어때"))
    }

    func testExtraKeywords() {
        let custom = SleepIntentMatcher.withExtraKeywords(["꿀잠", "  ", "lights out", "SLEEP"])
        XCTAssertTrue(custom.matches("꿀잠 잘 시간"))
        XCTAssertTrue(custom.matches("Lights out!"))
        // Blanks and repeats are ignored.
        XCTAssertEqual(custom.keywords.count, SleepIntentMatcher.defaultKeywords.count + 2)
    }

    func testNormalize() {
        XCTAssertEqual(SleepIntentMatcher.normalize("  Good,   NIGHT!! "), "good night")
        XCTAssertEqual(SleepIntentMatcher.normalize("I’m"), "i'm")
    }
}
