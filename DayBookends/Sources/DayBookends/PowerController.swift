import AppKit
import DayBookendsCore

/// Carries out the night action. Needs an app outside the App Sandbox
/// (Developer ID distribution); see the README.
@MainActor
final class PowerController {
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

    func perform(_ action: NightAction) throws {
        switch action.command {
        case .process(let path, let arguments):
            let process = Process()
            process.executableURL = URL(fileURLWithPath: path)
            process.arguments = arguments
            do {
                try process.run()
            } catch {
                throw PowerError.processFailed(error.localizedDescription)
            }
        case .appleScript(let source):
            var errorInfo: NSDictionary?
            NSAppleScript(source: source)?.executeAndReturnError(&errorInfo)
            if let errorInfo {
                let message = errorInfo[NSAppleScript.errorMessage] as? String ?? "Apple Event error"
                throw PowerError.appleScript(message)
            }
        }
    }
}
