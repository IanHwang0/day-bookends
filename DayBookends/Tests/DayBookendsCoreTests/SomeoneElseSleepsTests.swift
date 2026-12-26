import DayBookendsCore
import Testing

/// Talk about other people or about sleep as a topic must not put the Mac to sleep.
struct SomeoneElseSleepsTests {
    private let matcher = SleepIntentMatcher()

    @Test(arguments: [
        "아기가 잘 자", "우리 아이가 잘 자네", "엄마는 자러 갔어", "친구가 잘 자라고 했어", "잘래 말래",
        "동생은 자러 간대", "set a sleep timer", "turn on sleep mode", "read a bedtime story",
        "my sleep schedule", "they went to bed", "before I go to bed", "she is going to bed",
    ])
    func ignores(phrase: String) { #expect(!matcher.matches(phrase)) }

    @Test(arguments: [
        "I'm calling it a night", "let's call it a night", "hitting the hay", "time to hit the sack",
        "I'm going to crash", "sleepy time",
    ])
    func hears(phrase: String) { #expect(matcher.matches(phrase)) }

    @Test(arguments: [
        "나 자러 간다", "자러 갈게", "잘 자", "잘 자요", "잘 자라", "it's past my bedtime",
        "I'm going to bed", "아기 자니까 나도 잘게", "엄마 잘 자",
    ])
    func stillHears(phrase: String) { #expect(matcher.matches(phrase)) }
}
