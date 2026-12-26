import Testing
@testable import DayBookendsCore

/// Everyday sentences, as a person would say them after pressing the moon button.
@Suite struct PhraseTests {
    private let matcher = SleepIntentMatcher()

    @Test(arguments: [
        "이제 잘 거예요", "나 잘거에요", "잘 겁니다", "이제 자려고", "자려고 해요", "자야 돼", "이제 자야 해",
        "자고 싶어", "이제 자자", "그만 자자", "안녕히 주무세요", "나 이제 잔다", "잘게요",
        "I'm heading to bed", "off to bed", "time for bed", "night night", "I'm going to sleep now",
    ])
    func meansSleep(_ sentence: String) { #expect(matcher.matches(sentence)) }

    @Test(arguments: [
        "안 잘 거예요", "아직 안 자려고", "자고 싶지 않아", "안 자고 싶어", "자려고 했는데 일이 남았어", "자려다가 말았어",
        "자야 되는데", "자, 자, 시작하자", "과자야 해", "잘 자리가 없어", "잘 자고 일어났어", "잘 잤어",
        "how did you sleep", "did you sleep well", "I'm not heading to bed", "one more night",
    ])
    func doesNotMeanSleep(_ sentence: String) { #expect(!matcher.matches(sentence)) }
}
