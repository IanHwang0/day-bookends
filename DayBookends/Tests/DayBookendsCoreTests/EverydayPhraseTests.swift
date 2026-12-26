import DayBookendsCore
import Foundation
import Testing

/// Sentences a probe of the matcher got wrong, kept so they stay right.
struct EverydayPhraseTests {
    private let matcher = SleepIntentMatcher()

    @Test(arguments: [
        "나 잘께", "이제 잘꺼야", "이만 자겠습니다", "이제 자자", "굿밤", "꿈나라로",
        "I am sleeping now", "nighty night", "time to hit the hay",
    ])
    func hears(phrase: String) { #expect(matcher.matches(phrase)) }

    @Test(arguments: [
        "너는 언제 잘 거야", "오늘 몇 시에 잘 거야", "누가 잔다", "먼저 잔다면", "자러 갈까 말까",
        "잘 자는 법", "아기가 잘 자고 있어", "잘 시간 아직 멀었어", "취침 시간 바꿔 줘", "취침 모드 꺼 줘",
        "이제 자자고 했어", "never sleep", "I need more sleep", "sleep is important",
        "how do I sleep better", "a good night's sleep", "go to bed later",
    ])
    func ignores(phrase: String) { #expect(!matcher.matches(phrase)) }

    @Test(arguments: ["취침 시간이야", "잘 시간이야", "지금 몇 시야 나 잘게", "good night", "I'm going to sleep"])
    func stillHears(phrase: String) { #expect(matcher.matches(phrase)) }

    @Test func separateHangulLettersCount() {
        #expect(matcher.matches("잘 자".decomposedStringWithCanonicalMapping))
        #expect(matcher.problem(adding: "자".decomposedStringWithCanonicalMapping) == .tooShort)
    }
}
