import AppKit
import SwiftUI
import Testing
@testable import DayBookends
import DayBookendsCore

/// Measures what the full-screen greetings cost. Covers the main screen for about 40 s
/// without taking the keyboard, so it runs only when asked:
/// `DAYBOOKENDS_CPU=1 ./scripts/test.sh -c release -Xswiftc -enable-testing --filter GreetingCPUTests`
/// Close screen recorders first: they add work to the window server.
@MainActor
@Suite(.serialized, .enabled(if: ProcessInfo.processInfo.environment["DAYBOOKENDS_CPU"] != nil))
struct GreetingCPUTests {
    @Test func morning() async throws {
        let model = OverlayModel()
        model.lettering = LetteringLibrary.firstUnlock(text: "good morning, sir")
        model.note = "7시간 12분 쉬었어요"
        model.plan = DayPlan(items: [
            .init(text: "아침 루틴", done: false), .init(text: "물 한 잔 마시기", done: true),
            .init(text: "영어 회화 20분", done: false), .init(text: "산책", done: false),
        ])
        model.pet = AniPlanLink().pet()
        try await measure("morning", model)
    }

    @Test func night() async throws {
        let model = OverlayModel()
        model.style = .night
        model.lettering = LetteringLibrary.night()
        model.countdown = 3
        model.actionLabel = "잠자기 모드로 들어가요"
        try await measure("night", model)
    }

    private func measure(_ name: String, _ model: OverlayModel) async throws {
        _ = NSApplication.shared
        let screen = try #require(NSScreen.main)
        let window = NSWindow(contentRect: screen.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.level = .screenSaver
        window.isOpaque = false
        window.backgroundColor = .clear
        window.ignoresMouseEvents = true
        window.contentView = NSHostingView(rootView: BookendOverlayView(model: model))
        let opening = Usage()
        window.orderFrontRegardless()
        defer { window.orderOut(nil) }
        await pause(0.05)
        model.phase = .visible
        await pause(0.95)
        opening.report("\(name) opening")
        model.isWritten = true
        let writing = Usage()
        await pause(3)
        writing.report("\(name) writing")
        await pause(2)
        // Not `occlusionState`: it never says visible here, even with the window in front.
        #expect(window.isVisible)
        let holding = Usage()
        await pause(12)
        holding.report("\(name) holding")
    }

    /// Processor time of this process and of the window server, which draws for it.
    private struct Usage {
        let clock = ProcessInfo.processInfo.systemUptime
        let own = Self.ownSeconds()
        let server = Self.windowServerSeconds()

        func report(_ label: String) {
            let elapsed = ProcessInfo.processInfo.systemUptime - clock
            func percent(_ seconds: Double) -> String { String(format: "%.1f%%", seconds / elapsed * 100) }
            print("CPU \(label): app \(percent(Self.ownSeconds() - own)), window server \(percent(Self.windowServerSeconds() - server)) of one core over \(String(format: "%.1f", elapsed)) s")
        }

        static func ownSeconds() -> Double {
            var usage = rusage()
            getrusage(RUSAGE_SELF, &usage)
            func seconds(_ t: timeval) -> Double { Double(t.tv_sec) + Double(t.tv_usec) / 1_000_000 }
            return seconds(usage.ru_utime) + seconds(usage.ru_stime)
        }

        /// Not a number when `ps` cannot say, so a failure never reads as zero.
        static func windowServerSeconds() -> Double {
            let ps = Process(), pipe = Pipe()
            ps.executableURL = URL(fileURLWithPath: "/bin/ps")
            ps.arguments = ["-Ao", "time=,comm="]
            ps.standardOutput = pipe
            guard (try? ps.run()) != nil else { return .nan }
            let text = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
            ps.waitUntilExit()
            guard let line = text.split(separator: "\n").first(where: { $0.hasSuffix("/WindowServer") }),
                  let time = line.split(separator: " ").first else { return .nan }
            return time.split(separator: ":").reduce(0) { $0 * 60 + (Double($1) ?? .nan) }
        }
    }
}
