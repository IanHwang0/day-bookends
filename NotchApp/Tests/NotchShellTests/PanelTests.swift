import AppKit
import Combine
import DayBookends
import NotchCore
import SwiftUI
import Testing
@testable import NotchShell

@MainActor
final class FakeModule: NotchModule {
    let id = "fake"
    let subject = PassthroughSubject<Void, Never>()
    var demand: NotchDemand = .none { didSet { subject.send() } }
    var peekSymbol = "star"
    var changes: AnyPublisher<Void, Never> { subject.eraseToAnyPublisher() }
    func makeCard() -> AnyView { AnyView(Text("card")) }
    func makeMenuItems() -> [NotchMenuItem] { [NotchMenuItem("항목") {}] }
}

@MainActor
func memorySettings() -> NotchSettings {
    NotchSettings(defaults: InMemoryDefaults())
}

/// Keeps values in memory, so tests leave no preference files behind.
final class InMemoryDefaults: UserDefaults {
    private var values: [String: Any] = [:]
    init() { super.init(suiteName: nil)! }
    override func object(forKey key: String) -> Any? { values[key] }
    override func set(_ value: Any?, forKey key: String) { values[key] = value }
    override func set(_ value: Bool, forKey key: String) { values[key] = value }
    override func set(_ value: Double, forKey key: String) { values[key] = value }
}

let macBook = ScreenShape(frame: CGRect(x: 0, y: 0, width: 1710, height: 1112),
                          topInset: 38, leftWidth: 751, rightWidth: 750)
let external = ScreenShape(frame: CGRect(x: 1710, y: 0, width: 1920, height: 1080))

/// Panels stay off screen: nothing here calls `show`.
@MainActor
@Suite struct PanelTests {
    final class World {
        var now: TimeInterval = 0
        var pointer = CGPoint(x: 10, y: 10)
    }

    func make(_ world: World) -> NotchPanelController {
        NotchPanelController(shape: macBook, timing: HoverTiming(), cards: [], makeMenu: { NSMenu() },
                             clock: { world.now }, pointerLocation: { world.pointer })
    }

    @Test func theWindowGrowsWithTheShape() {
        let world = World(), panel = make(world)
        #expect(panel.panel.frame == panel.model.layout.frame(for: .collapsed))
        world.pointer = CGPoint(x: 855, y: 1112)
        panel.pointer(inside: true)
        world.now = 0.5
        panel.pointer(inside: true)
        #expect(panel.model.stage == .expanded)
        #expect(panel.panel.frame == panel.model.layout.frame(for: .expanded))
    }

    @Test func thePointerOnTheVeryTopEdgeCounts() {
        let world = World(), panel = make(world)
        world.pointer = CGPoint(x: 855, y: 1112)
        panel.pointer(inside: true)
        world.now = 0.5
        panel.pointer(inside: true)
        world.now = 5
        panel.setDemand(.none, opensForAttention: true)
        #expect(panel.model.stage == .expanded)
    }

    /// The deadline to open can pass while the window is still being resized.
    @Test func aSlowResizeDoesNotLeaveItHalfOpen() {
        let world = World()
        world.pointer = CGPoint(x: 855, y: 1100)
        var delays: [TimeInterval] = []
        let panel = NotchPanelController(shape: macBook, timing: HoverTiming(), cards: [], makeMenu: { NSMenu() },
                                         clock: {
                                             if !delays.isEmpty { world.now += delays.removeFirst() }
                                             return world.now
                                         }, pointerLocation: { world.pointer })
        panel.pointer(inside: true)
        delays = [0.2, 0.3]
        panel.pointer(inside: true)
        #expect(world.now == 0.5)
        #expect(panel.machine.stage == .expanded)
        #expect(panel.model.stage == .expanded)
        #expect(panel.panel.frame == panel.model.layout.frame(for: .expanded))
    }

    @Test func wakesItselfUp() async throws {
        let world = World()
        world.pointer = CGPoint(x: 855, y: 1100)
        let panel = NotchPanelController(shape: macBook, timing: HoverTiming(peek: 0.01, expand: 0.02, close: 0.03),
                                         cards: [], makeMenu: { NSMenu() },
                                         pointerLocation: { world.pointer })
        panel.pointer(inside: true)
        for _ in 0..<200 where panel.model.stage != .expanded { try await Task.sleep(nanoseconds: 10_000_000) }
        #expect(panel.model.stage == .expanded)
        world.pointer = .zero
        panel.pointer(inside: false)
        for _ in 0..<200 where panel.model.stage != .collapsed { try await Task.sleep(nanoseconds: 10_000_000) }
        #expect(panel.model.stage == .collapsed)
        #expect(panel.machine.nextDeadline == nil)
        for _ in 0..<200 where panel.panel.frame != panel.model.layout.frame(for: .collapsed) {
            try await Task.sleep(nanoseconds: 10_000_000)
        }
        #expect(panel.panel.frame == panel.model.layout.frame(for: .collapsed))
    }

    @Test func anOpenMenuHoldsTheNotch() {
        let world = World(), panel = make(world), menu = NSMenu()
        world.pointer = CGPoint(x: 855, y: 1100)
        panel.pointer(inside: true)
        world.now = 1
        panel.pointer(inside: true)
        panel.menuWillOpen(menu)
        panel.pointer(inside: false)
        world.now = 9
        panel.setDemand(.none, opensForAttention: true)
        #expect(panel.model.stage == .expanded)
        world.pointer = .zero
        panel.menuDidClose(menu)
        world.now = 10
        panel.setTiming(HoverTiming())
        #expect(panel.model.stage == .collapsed)
    }

    /// The path a real pointer takes: AppKit's tracking area, the hosting view, the machine.
    @Test func mouseEventsReachTheNotch() throws {
        let world = World(), panel = make(world)
        let host = try #require(panel.panel.contentView as? NotchHostingView)
        let area = try #require(host.trackingAreas.first { $0.owner === host && $0.rect == host.hotRect })
        // The app is never active and the panel never key, so anything less than "always" is silent.
        #expect(area.options.contains([.mouseEnteredAndExited, .mouseMoved, .activeAlways]))
        #expect(host.hotRect == host.bounds)
        func move(to point: CGPoint) throws {
            world.pointer = point
            let place = CGPoint(x: point.x - panel.panel.frame.minX, y: point.y - panel.panel.frame.minY)
            host.mouseMoved(with: try #require(NSEvent.mouseEvent(
                with: .mouseMoved, location: place, modifierFlags: [], timestamp: 0,
                windowNumber: panel.panel.windowNumber, context: nil, eventNumber: 0, clickCount: 0, pressure: 0)))
        }
        try move(to: CGPoint(x: 855, y: 1100))
        #expect(panel.machine.nextDeadline == 0.15)
        world.now = 0.5
        try move(to: CGPoint(x: 856, y: 1100))
        #expect(panel.model.stage == .expanded)
        // The area grows with the shape, so the card itself counts as inside.
        #expect(host.hotRect.size == panel.model.layout.size(for: .expanded))
        try move(to: CGPoint(x: 855, y: 1000))
        world.now = 5
        try move(to: CGPoint(x: 856, y: 1000))
        #expect(panel.model.stage == .expanded)
    }

    @Test func aClickOpensAtOnceAndTheFirstOneCounts() throws {
        let world = World(), panel = make(world)
        let host = try #require(panel.panel.contentView as? NotchHostingView)
        #expect(host.acceptsFirstMouse(for: nil))
        world.pointer = CGPoint(x: 855, y: 1100)
        host.rootView.onClick()
        #expect(panel.model.stage == .expanded)
        world.now = 5
        panel.setTiming(HoverTiming())
        #expect(panel.model.stage == .expanded)
    }

    /// AppKit can report the pointer gone while it is still there, for example around a resize.
    @Test func aClickStopsAWrongClose() {
        let world = World(), panel = make(world)
        world.pointer = CGPoint(x: 855, y: 1100)
        panel.click()
        panel.pointer(inside: false)
        #expect(panel.machine.nextDeadline == 0.6)
        world.now = 0.3
        panel.click()
        #expect(panel.machine.nextDeadline == nil)
        #expect(panel.model.stage == .expanded)
    }

    /// VoiceOver presses without moving the pointer there.
    @Test func aClickFromElsewhereStillCloses() {
        let world = World(), panel = make(world)
        panel.click()
        #expect(panel.model.stage == .expanded)
        world.now = 0.7
        panel.setTiming(HoverTiming())
        #expect(panel.model.stage == .collapsed)
    }

    @Test func neverTakesFocus() {
        let panel = make(World()).panel
        #expect(!panel.canBecomeKey)
        #expect(!panel.canBecomeMain)
        #expect(panel.level.rawValue < NSWindow.Level.screenSaver.rawValue)
        #expect(!panel.collectionBehavior.contains(.fullScreenAuxiliary))
    }
}

@MainActor
@Suite struct CoordinatorTests {
    @Test func picksDisplays() {
        #expect(NotchCoordinator.displays([external, macBook], showsOnAll: true) == [macBook, external])
        #expect(NotchCoordinator.displays([external, macBook], showsOnAll: false) == [macBook])
        #expect(NotchCoordinator.displays([external], showsOnAll: false) == [external])
        #expect(NotchCoordinator.displays([external, external], showsOnAll: true).count == 1)
        #expect(NotchCoordinator.displays([], showsOnAll: true).isEmpty)
    }

    @Test func menuHasFeaturesSettingsAndQuit() {
        // Menu items send their action through NSApp, which is nil until first used.
        _ = NSApplication.shared
        var opened = 0
        let coordinator = NotchCoordinator(modules: [FakeModule()], settings: memorySettings(),
                                           openSettings: { opened += 1 }, screens: { [] })
        let menu = coordinator.makeMenu()
        #expect(menu.items.map(\.title) == ["항목", "", "설정…", "JihuNotch 끝내기"])
        menu.performActionForItem(at: 2)
        #expect(opened == 1)
    }

    @Test func demandsAreOrdered() {
        #expect([NotchDemand.hold, .hide, .none, .attention].max() == .hide)
    }
}

@MainActor
@Suite struct ModuleAndSettingsTests {
    @Test func nightStatesBecomeDemands() {
        let demand = DayBookendsModule.demand
        #expect(demand(.idle, false, false) == .none)
        #expect(demand(.listening(transcript: ""), false, false) == .hold)
        #expect(demand(.confirming(secondsLeft: 3), false, false) == .hide)
        #expect(demand(.failed("x"), false, false) == .attention)
        #expect(demand(.idle, true, false) == .hide)
        // Bedtime opens the notch but never covers a greeting.
        #expect(demand(.idle, false, true) == .attention)
        #expect(demand(.acting, false, true) == .none)
        #expect(demand(.idle, true, true) == .hide)
    }

    @Test func dateIsKorean() {
        #expect(DayBookendsCard.dateText(Date(timeIntervalSince1970: 0), timeZone: TimeZone(identifier: "UTC")!)
                == "1월 1일 목요일")
    }

    @Test func settingsAreSavedAndCleaned() {
        let store = InMemoryDefaults()
        let first = NotchSettings(defaults: store)
        #expect(first.timing == HoverTiming())
        first.expandDelay = 0.9
        first.showsGlow = false
        let second = NotchSettings(defaults: store)
        #expect(second.expandDelay == 0.9)
        #expect(!second.showsGlow)
        store.set(Double.nan, forKey: "notch.expandDelay")
        store.set(99.0, forKey: "notch.closeDelay")
        let third = NotchSettings(defaults: store)
        #expect(third.expandDelay == 0.4)
        #expect(third.closeDelay == 2)
    }
}

/// NOTCH_SNAPSHOTS=<folder> ./scripts/test.sh writes a picture of every stage.
@MainActor
@Suite struct NotchSnapshotTests {
    @Test(arguments: [macBook, external]) func pictures(shape: ScreenShape) throws {
        guard let folder = ProcessInfo.processInfo.environment["NOTCH_SNAPSHOTS"] else { return }
        let model = NotchViewModel(layout: NotchLayout(screen: shape))
        let shared = DayBookendsController.shared
        let card = AnyView(DayBookendsCard(controller: shared, bedtime: shared.bedtime))
        let bedtime = AnyView(DayBookendsCard(controller: shared, bedtime: shared.bedtime, forcesBedtime: true))
        for stage in NotchStage.allCases {
            for active in [false, true] {
                model.stage = stage
                model.isActive = active
                // Not cacheDisplay: it draws small tinted symbols in white.
                let renderer = ImageRenderer(content: NotchView(model: model, cards: [active && stage == .expanded ? bedtime : card], onClick: {})
                    .frame(width: 520, height: 170).background(Color(white: 0.55)))
                renderer.scale = 2
                let image = NSBitmapImageRep(cgImage: try #require(renderer.cgImage))
                let name = "\(shape == macBook ? "notch" : "pill")-\(stage)-\(active ? "active" : "idle").png"
                try image.representation(using: .png, properties: [:])?
                    .write(to: URL(fileURLWithPath: folder).appendingPathComponent(name))
            }
        }
        // The longest thing the card ever has to say.
        let message = "맥을 끄지 못했어요. 시스템 설정 > 개인정보 보호 및 보안 > 자동화에서 허용해 주세요. (Not authorized to send Apple events to System Events.)"
        let failed = AnyView(DayBookendsCard(controller: shared, bedtime: shared.bedtime, forcedState: .failed(message)))
        model.stage = .expanded
        let renderer = ImageRenderer(content: NotchView(model: model, cards: [failed], onClick: {})
            .frame(width: 520, height: 170).background(Color(white: 0.55)))
        renderer.scale = 2
        let image = NSBitmapImageRep(cgImage: try #require(renderer.cgImage))
        try image.representation(using: .png, properties: [:])?
            .write(to: URL(fileURLWithPath: folder).appendingPathComponent("\(shape == macBook ? "notch" : "pill")-failed.png"))
    }
}
