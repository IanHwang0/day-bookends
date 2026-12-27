import AppKit
import Testing
@testable import DayBookends
import DayBookendsCore

@MainActor
@Suite struct MorningCompanionTests {
    private let plan = DayPlan(items: [.init(text: "Wash up", done: true), .init(text: "Morning routine", done: false)])

    @Test func theGreetingUsesTheNameAndThePlan() {
        let pet = PetArt(frames: [], isPixelArt: true)
        let rig = Rig(companion: MorningCompanion(plan: plan, pet: pet))
        rig.settings.ownerName = "지후"
        rig.controller.previewMorning()
        let shown = rig.presenter.mornings.last
        #expect(shown?.line == "지후. What's up with today?")
        #expect(shown?.plan == plan)
        #expect(shown?.pet != nil)
        #expect(shown?.spoken.contains("Start with Morning routine") == true)
    }

    @Test func thePlannerCanBeLeftOut() {
        let rig = Rig(companion: MorningCompanion(plan: plan, pet: PetArt(frames: [], isPixelArt: true)))
        rig.settings.showsAniPlan = false
        rig.controller.previewMorning()
        #expect(rig.presenter.mornings.count == 1)
        #expect(rig.presenter.mornings.last?.plan == nil)
        #expect(rig.presenter.mornings.last?.pet == nil)
    }

    @Test func startingOpensThePlannerUnlessTurnedOff() {
        let rig = Rig()
        rig.controller.start()
        rig.controller.stop()
        #expect(rig.aniPlanOpens == 1)
        rig.settings.opensAniPlan = false
        rig.controller.start()
        rig.controller.stop()
        #expect(rig.aniPlanOpens == 1)
    }

    @Test func theMorningStaysLongEnoughToReadThePlan() {
        for timing in [OverlayPresenter.Timing(), .reducedMotion] {
            #expect(timing.hold >= 20)
            // The safety limit must not cut the hold short.
            #expect(timing.hardLimit > timing.appear + timing.write + timing.hold + timing.leave)
        }
    }

    // MARK: ani-plan's files

    private func withLink(_ body: (AniPlanLink, URL) throws -> Void) throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        var link = AniPlanLink()
        link.folder = root
        link.app = root.appendingPathComponent("Planner.app")
        link.defaults = MemoryDefaults()
        try body(link, root)
    }

    private func writeImage(_ width: Int, _ height: Int, to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let image = try #require(NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height,
                                                  bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                                  colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
        try #require(image.representation(using: .png, properties: [:])).write(to: url)
    }

    @Test func readsThePlanFromTheFileThePlannerNames() throws {
        try withLink { link, root in
            #expect(link.plan(at: Date()) == nil)
            let goals = root.appendingPathComponent("GOALS.md")
            try "<!-- daily:start -->\n- [ ] Morning routine\n<!-- daily:end -->".write(to: goals, atomically: true, encoding: .utf8)
            try JSONEncoder().encode(["goalsPath": goals.path]).write(to: root.appendingPathComponent("config.json"))
            #expect(link.plan(at: Date())?.open.map(\.text) == ["Morning routine"])
        }
    }

    @Test func cutsThePetsStripIntoFrames() throws {
        try withLink { link, root in
            #expect(link.pet() == nil)
            link.defaults?.set("dog", forKey: "petKind")
            try writeImage(32, 16, to: root.appendingPathComponent("Planner.app/Contents/Resources/Sprites/dog/idle.png"))
            let pet = try #require(link.pet())
            #expect(pet.frames.map(\.width) == [16, 16])
            #expect(pet.isPixelArt)
            link.defaults?.set("../dog", forKey: "petKind")
            #expect(link.pet() == nil)
        }
    }

    @Test func usesThePhotoPetWhenItIsOn() throws {
        try withLink { link, root in
            link.defaults?.set(true, forKey: "petPhotoOn")
            try Data(#"{"activeID":"abc"}"#.utf8).write(to: root.appendingPathComponent("pets.json"))
            try writeImage(20, 30, to: root.appendingPathComponent("pets/abc.png"))
            let pet = try #require(link.pet())
            #expect(pet.frames.first?.height == 30)
            #expect(!pet.isPixelArt)
        }
    }
}
