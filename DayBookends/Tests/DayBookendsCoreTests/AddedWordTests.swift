import Testing
@testable import DayBookendsCore

@Suite struct AddedWordTests {
    private let matcher = SleepIntentMatcher()

    @Test(arguments: ["꿀잠", "lights out", "불 꺼", "이만 끝"])
    func usefulWordsAreAccepted(word: String) {
        #expect(matcher.problem(adding: word) == nil)
        #expect(SleepIntentMatcher.withExtraKeywords([word]).matches(word))
    }

    @Test(arguments: ["!!", " ", "…"])
    func wordsWithNothingToHear(word: String) {
        #expect(matcher.problem(adding: word) == .empty)
    }

    @Test func oneSyllableIsTooShort() {
        #expect(matcher.problem(adding: "자") == .tooShort)
        #expect(matcher.problem(adding: "자!") == .tooShort)
    }

    @Test(arguments: ["안 자", "not tired", "취소할래"])
    func negatedWordsCouldNeverWork(word: String) {
        #expect(matcher.problem(adding: word) == .negated)
    }

    @Test(arguments: ["잘자", "Good Night!", "이제 자러 갈게"])
    func wordsThatAlreadyWork(word: String) {
        #expect(matcher.problem(adding: word) == .known)
    }

    @Test func aWordAddedTwiceIsKnown() {
        #expect(SleepIntentMatcher.withExtraKeywords(["꿀잠"]).problem(adding: "꿀 잠") == .known)
    }
}
