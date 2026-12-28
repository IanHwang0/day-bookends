import Testing
@testable import DayBookendsCore

@Suite struct PlannerCopyTests {
    private let old = PlannerCopy(path: "/Users/me/Dev/planner/build/Old.app", version: "0.1.0")
    private let backup = PlannerCopy(path: "/Users/me/Dev/planner/build/backup/AniPlan.app", version: "0.10.0")
    private let installed = PlannerCopy(path: "/Applications/AniPlan.app", version: "0.4.2")

    private func best(_ copies: [PlannerCopy]) -> String? { PlannerCopy.best(of: copies, home: "/Users/me") }

    @Test func theInstalledCopyWinsOverBuildsAndBackups() {
        #expect(best([old, backup, installed]) == installed.path)
        let own = PlannerCopy(path: "/Users/me/Applications/AniPlan.app", version: "0.4.0")
        #expect(best([backup, own]) == own.path)
        // Someone else's Applications folder is not an installed copy.
        #expect(best([PlannerCopy(path: "/Users/you/Applications/A.app", version: "0.1"), backup]) == backup.path)
    }

    @Test func otherwiseTheNewestCopyWins() {
        // 0.10 is newer than 0.4, which plain text comparison gets wrong.
        let four = PlannerCopy(path: "/Users/me/Downloads/AniPlan.app", version: "0.4.2")
        #expect(best([old, four, backup]) == backup.path)
        let same = PlannerCopy(path: "/Users/me/Downloads/AniPlan 2.app", version: "0.4.2")
        #expect(best([four, same]) == four.path)
    }

    @Test func aCopyInTheTrashNeverOpens() {
        #expect(best([PlannerCopy(path: "/Users/me/.Trash/AniPlan.app", version: "9")]) == nil)
        #expect(best([]) == nil)
    }

    /// ani-plan quits the running copy when another starts, so a second one must never open.
    @Test func aRunningPlannerIsLeftAlone() {
        #expect(PlannerCopy.toOpen(from: [old, installed], isRunning: true) == nil)
        #expect(PlannerCopy.toOpen(from: [old, installed], isRunning: false) == installed.path)
    }
}
