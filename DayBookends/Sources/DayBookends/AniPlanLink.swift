import AppKit
import DayBookendsCore

/// The pet's idle frames, as ani-plan draws them.
struct PetArt {
    var frames: [CGImage]
    /// Pixel art keeps hard edges when it is scaled up.
    var isPixelArt: Bool
}

/// What ani-plan adds to the morning.
struct MorningCompanion {
    var plan: DayPlan?
    var pet: PetArt?
}

/// Reads the planner app's files. Everything here is read-only, and anything
/// missing is left out of the greeting.
struct AniPlanLink {
    static let bundleID = "io.github.streakwidget"

    var folder = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Application Support/StreakWidget")
    var app = Self.installedCopy()
    var defaults = UserDefaults(suiteName: Self.bundleID)

    /// Opens the planner in the background, unless a copy of it is already running.
    @MainActor static func openPlanner() {
        let isRunning = !NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).isEmpty
        guard let path = PlannerCopy.toOpen(from: copies(), isRunning: isRunning) else { return }
        AppLauncher.openMorningApps([path])
    }

    private static func installedCopy() -> URL? {
        PlannerCopy.best(of: copies()).map { URL(fileURLWithPath: $0) }
    }

    /// Every copy macOS knows about, its own first choice first.
    private static func copies() -> [PlannerCopy] {
        NSWorkspace.shared.urlsForApplications(withBundleIdentifier: bundleID).map { url in
            // Read from the file: Bundle keeps an old version in memory after an update.
            let info = NSDictionary(contentsOf: url.appendingPathComponent("Contents/Info.plist"))
            return PlannerCopy(path: url.path, version: info?["CFBundleShortVersionString"] as? String ?? "")
        }
    }

    private struct Config: Decodable {
        var goalsPath: String
        var resetHour: Int?
        var resetMinute: Int?
    }

    private struct Pets: Decodable { var activeID: String? }

    func companion(at now: Date) -> MorningCompanion {
        MorningCompanion(plan: plan(at: now), pet: pet())
    }

    func plan(at now: Date) -> DayPlan? {
        guard let config: Config = decode("config.json"),
              let goals = try? String(contentsOfFile: (config.goalsPath as NSString).expandingTildeInPath, encoding: .utf8)
        else { return nil }
        return DayPlan(goals: goals, now: now, resetHour: config.resetHour ?? 4, resetMinute: config.resetMinute ?? 0)
    }

    func pet() -> PetArt? {
        if defaults?.bool(forKey: "petPhotoOn") == true, let pets: Pets = decode("pets.json"), let id = pets.activeID,
           !id.contains("/"), let image = image(at: folder.appendingPathComponent("pets/\(id).png")) {
            return PetArt(frames: [image], isPixelArt: false)
        }
        let kind = defaults?.string(forKey: "petKind") ?? "cat"
        let isSoft = defaults?.string(forKey: "petStyle") == "soft"
        guard let app, !kind.contains("/"),
              let strip = image(at: app.appendingPathComponent(
                "Contents/Resources/\(isSoft ? "SpritesSoft" : "Sprites")/\(kind)/idle.png"))
        else { return nil }
        // A strip of square frames, side by side.
        let side = strip.height
        let frames = (0..<max(strip.width / side, 1)).compactMap {
            strip.cropping(to: CGRect(x: $0 * side, y: 0, width: side, height: side))
        }
        return frames.isEmpty ? nil : PetArt(frames: frames, isPixelArt: !isSoft)
    }

    private func decode<T: Decodable>(_ name: String) -> T? {
        guard let data = try? Data(contentsOf: folder.appendingPathComponent(name)) else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }

    private func image(at url: URL) -> CGImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        return CGImageSourceCreateImageAtIndex(source, 0, nil)
    }
}
