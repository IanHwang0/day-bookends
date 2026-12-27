import Testing
@testable import DayBookendsCore

@Suite struct MorningGreetingTests {
    private func greeting(_ name: String) -> MorningGreeting { MorningGreeting(phrase: "good morning", name: name) }

    @Test func thePenWritesNamesItKnows() {
        #expect(greeting("Sir ").lettering == "good morning, sir")
        #expect(greeting("Sir ").line == "What's up with today?")
    }

    @Test func otherNamesStartTheLineBelow() {
        for name in ["지후", "a very long nickname"] {
            #expect(greeting(name).lettering == "good morning,")
            #expect(greeting(name).line == "\(name). What's up with today?")
        }
    }

    @Test func noNameLeavesNoComma() {
        #expect(greeting("  ").lettering == "good morning")
        #expect(greeting("  ").line == "What's up with today?")
    }

    @Test func thePenCanWriteTheWholeAlphabet() {
        #expect(PenScript.canWrite("abcdefghijklmnopqrstuvwxyz"))
        #expect(!PenScript.canWrite("지후"))
        #expect(PenScript.commands(for: "good morning, sir")?.isEmpty == false)
        #expect(PenScript.commands(for: "지후") == nil)
    }
}
