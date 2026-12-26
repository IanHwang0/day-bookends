import Testing
@testable import DayBookends
import DayBookendsCore

@MainActor
@Suite struct ListeningTests {
    @Test func koreanAnywhereInTheListMeansKorean() {
        #expect(DayBookendsSettings.defaultListeningLocale(preferredLanguages: ["en-CA", "ko-CA"]) == "ko-KR")
        #expect(DayBookendsSettings.defaultListeningLocale(preferredLanguages: ["ko"]) == "ko-KR")
        // Konkani, not Korean.
        #expect(DayBookendsSettings.defaultListeningLocale(preferredLanguages: ["en-US", "kok-IN"]) == "en-US")
        #expect(DayBookendsSettings.defaultListeningLocale(preferredLanguages: []) == "en-US")
    }

    @Test(arguments: ["나 이제 잔다", "이제 자야겠다", "자야지", "잘 시간이야", "굿나이트", "나 잘게", "굿 나잇"])
    func everydayKoreanMeansSleep(_ text: String) {
        #expect(SleepIntentMatcher().matches(text))
    }

    @Test(arguments: ["아직 잘 시간 아니야", "잘 시간이 아니야", "걔가 잔다고 했어", "자야겠지만 아직 안 잘래"])
    func theseDoNot(_ text: String) {
        #expect(!SleepIntentMatcher().matches(text))
    }
}
