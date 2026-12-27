import DayBookends
import Foundation
import Testing
@testable import NotchShell

@MainActor
@Suite struct IdentityTests {
    /// scripts/bundle.sh reads the app's name from this line of the source.
    @Test func theBuildScriptCanReadTheName() throws {
        let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let source = try String(contentsOf: package.appendingPathComponent("Sources/NotchShell/AppIdentity.swift"), encoding: .utf8)
        #expect(source.components(separatedBy: "static let name = \"\(AppIdentity.name)\"").count == 2)
    }

    @Test func setupIsNeededUntilThereIsAName() {
        let settings = DayBookendsSettings(defaults: MemoryDefaults())
        #expect(NameSetupWindow.isNeeded(settings))
        settings.ownerName = " "
        #expect(NameSetupWindow.isNeeded(settings))
        settings.ownerName = "지후"
        #expect(!NameSetupWindow.isNeeded(settings))
    }
}

/// Settings kept in memory, so the test leaves no file in ~/Library/Preferences.
private final class MemoryDefaults: UserDefaults {
    private var values: [String: Any] = [:]
    override func object(forKey key: String) -> Any? { values[key] }
    override func string(forKey key: String) -> String? { values[key] as? String }
    override func set(_ value: Any?, forKey key: String) { values[key] = value }
    override func removeObject(forKey key: String) { values[key] = nil }
}
