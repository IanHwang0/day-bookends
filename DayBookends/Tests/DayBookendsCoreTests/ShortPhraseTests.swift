import DayBookendsCore
import Testing

/// Short words that mean "good night" only when nothing else is said.
struct ShortPhraseTests {
    private let matcher = SleepIntentMatcher()

    @Test(arguments: ["자자", "우리 자자", "얼른 자자.", "Night!", "night"])
    func hearsAlone(phrase: String) { #expect(matcher.matches(phrase)) }

    @Test(arguments: [
        "자자 이제 시작해 볼까", "자자, 집중", "night mode", "last night", "night shift",
        "자", "우리 자자고 했잖아",
    ])
    func ignoresInASentence(phrase: String) { #expect(!matcher.matches(phrase)) }

    @Test func worksNextToTheOwnersWords() {
        let mine = SleepIntentMatcher.withExtraKeywords(["충전하러 간다"])
        #expect(mine.matches("자자"))
        #expect(mine.matches("충전하러 간다"))
        #expect(mine.problem(adding: "자자") == .known)
    }
}
