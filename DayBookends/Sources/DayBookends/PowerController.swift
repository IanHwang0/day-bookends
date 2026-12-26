import AppKit
import DayBookendsCore

/// Carries out the night action. Needs an app outside the App Sandbox
/// (Developer ID distribution); see the README.
@MainActor
final class PowerController: PowerPerforming {
    enum PowerError: LocalizedError {
        case processFailed(String)
        case appleScript(String)

        var errorDescription: String? {
            switch self {
            case .processFailed(let detail): return "잠자기 명령을 실행하지 못했어요. \(detail)"
            case .appleScript(let detail): return "맥을 끄지 못했어요. 시스템 설정 > 개인정보 보호 및 보안 > 자동화에서 허용해 주세요. (\(detail))"
            }
        }
    }

    func perform(_ action: NightAction) async throws {
        switch action.command {
        case .process(let path, let arguments):
            let status = try await Self.run(path, arguments)
            guard status == 0 else { throw PowerError.processFailed("(코드 \(status))") }
        case .appleScript(let source):
            var errorInfo: NSDictionary?
            NSAppleScript(source: source)?.executeAndReturnError(&errorInfo)
            if let errorInfo {
                let message = errorInfo[NSAppleScript.errorMessage] as? String ?? "Apple Event error"
                throw PowerError.appleScript(message)
            }
        }
    }

    /// Runs a tool and returns its exit status without blocking the main thread.
    static func run(_ path: String, _ arguments: [String]) async throws -> Int32 {
        try await withCheckedThrowingContinuation { continuation in
            let process = Process()
            process.executableURL = URL(fileURLWithPath: path)
            process.arguments = arguments
            process.terminationHandler = { continuation.resume(returning: $0.terminationStatus) }
            do {
                try process.run()
            } catch {
                process.terminationHandler = nil
                continuation.resume(throwing: PowerError.processFailed(error.localizedDescription))
            }
        }
    }
}
