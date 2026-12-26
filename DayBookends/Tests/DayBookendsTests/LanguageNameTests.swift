import Testing
@testable import DayBookends

/// Messages name the language, not its code.
@MainActor
struct LanguageNameTests {
    @Test(arguments: [("ko-KR", "한국어"), ("en-US", "영어")])
    func messagesNameTheLanguage(id: String, name: String) {
        for error in [NightListener.ListenError.recognizerUnavailable(id), .onDeviceUnsupported(id)] {
            let message = error.errorDescription ?? ""
            #expect(message.hasPrefix(name))
            #expect(!message.contains(id))
        }
    }

    @Test func anUnknownCodeIsStillShown() {
        #expect(NightListener.ListenError.recognizerUnavailable("??").errorDescription?.hasPrefix("??") == true)
    }
}
