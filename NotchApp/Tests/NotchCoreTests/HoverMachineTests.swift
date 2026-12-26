import Testing
@testable import NotchCore

@Suite struct HoverMachineTests {
    var machine = HoverMachine()

    @Test mutating func peeksThenExpands() {
        machine.pointer(inside: true, at: 0)
        #expect(machine.nextDeadline == 0.15)
        machine.advance(to: 0.1)
        #expect(machine.stage == .collapsed)
        machine.advance(to: 0.15)
        #expect(machine.stage == .peek)
        #expect(machine.nextDeadline == 0.4)
        machine.advance(to: 0.4)
        #expect(machine.stage == .expanded)
        #expect(machine.nextDeadline == nil)
    }

    @Test mutating func passingThroughOpensNothing() {
        machine.pointer(inside: true, at: 0)
        machine.pointer(inside: false, at: 0.1)
        machine.advance(to: 5)
        #expect(machine.stage == .collapsed)
        #expect(machine.nextDeadline == nil)
    }

    @Test mutating func lateWakeUpGoesStraightToExpanded() {
        machine.pointer(inside: true, at: 0)
        machine.advance(to: 3)
        #expect(machine.stage == .expanded)
    }

    @Test mutating func closesAfterLeaving() {
        machine.pointer(inside: true, at: 0)
        machine.advance(to: 1)
        machine.pointer(inside: false, at: 2)
        machine.advance(to: 2.5)
        #expect(machine.stage == .expanded)
        machine.advance(to: 2.6)
        #expect(machine.stage == .collapsed)
        #expect(machine.nextDeadline == nil)
    }

    @Test mutating func aPeekClosesFaster() {
        machine.pointer(inside: true, at: 0)
        machine.advance(to: 0.2)
        machine.pointer(inside: false, at: 0.25)
        #expect(machine.stage == .peek)
        machine.advance(to: 0.46)
        #expect(machine.stage == .collapsed)
    }

    @Test mutating func comingBackKeepsItOpen() {
        machine.pointer(inside: true, at: 0)
        machine.advance(to: 1)
        machine.pointer(inside: false, at: 2)
        machine.pointer(inside: true, at: 2.5)
        machine.advance(to: 10)
        #expect(machine.stage == .expanded)
    }

    @Test mutating func repeatedEventsDoNotRestartDelays() {
        machine.pointer(inside: true, at: 0)
        machine.pointer(inside: true, at: 0.1)
        #expect(machine.nextDeadline == 0.15)
        machine.advance(to: 1)
        machine.pointer(inside: false, at: 2)
        machine.pointer(inside: false, at: 2.5)
        #expect(machine.nextDeadline == 2.6)
    }

    @Test mutating func clickOpensAtOnce() {
        machine.pointer(inside: true, at: 0)
        machine.click(at: 0.01)
        #expect(machine.stage == .expanded)
    }

    @Test mutating func workKeepsAnOpenNotchOpen() {
        machine.pointer(inside: true, at: 0)
        machine.advance(to: 1)
        machine.hold(true, at: 1)
        machine.pointer(inside: false, at: 2)
        machine.advance(to: 60)
        #expect(machine.stage == .expanded)
        machine.hold(false, at: 60)
        machine.advance(to: 60.5)
        #expect(machine.stage == .expanded)
        machine.advance(to: 60.6)
        #expect(machine.stage == .collapsed)
    }

    @Test mutating func workDoesNotOpenAClosedNotch() {
        machine.hold(true, at: 0)
        machine.advance(to: 5)
        #expect(machine.stage == .collapsed)
    }

    @Test mutating func aMessageOpensAndClosesByItself() {
        machine.hold(true, at: 0)
        machine.open(at: 0)
        #expect(machine.stage == .expanded)
        machine.hold(false, at: 5)
        machine.advance(to: 5.6)
        #expect(machine.stage == .collapsed)
    }

    @Test mutating func greetingsCloseItAndIgnoreThePointer() {
        machine.pointer(inside: true, at: 0)
        machine.advance(to: 1)
        machine.suppress(true)
        #expect(machine.stage == .collapsed)
        machine.pointer(inside: true, at: 2)
        machine.click(at: 2)
        machine.open(at: 2)
        machine.advance(to: 9)
        #expect(machine.stage == .collapsed)
        machine.suppress(false)
        machine.pointer(inside: true, at: 10)
        machine.advance(to: 11)
        #expect(machine.stage == .expanded)
    }

    @Test func expandNeverComesBeforePeek() {
        #expect(HoverTiming(peek: 0.8, expand: 0.4).expand == 0.8)
    }
}
