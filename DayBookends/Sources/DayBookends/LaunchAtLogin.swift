import ServiceManagement

/// Starts the host app at login, so the morning greeting can run.
/// Only works from a real .app bundle (not `swift run`).
struct LaunchAtLogin {
    enum Status {
        case off
        /// Registered, but macOS still waits for the owner to allow it.
        case waitingForApproval
        case on
    }

    static let approvalMessage = "시스템 설정 > 일반 > 로그인 항목에서 허용해 주세요."

    var status: () -> Status
    var register: () throws -> Void
    var unregister: () throws -> Void

    /// Waiting counts as on: the owner asked for it, and must be able to take it back.
    var isOn: Bool { status() != .off }

    /// What the owner still has to do, if anything.
    var notice: String? { status() == .waitingForApproval ? Self.approvalMessage : nil }

    /// Returns the message to show, or nil when all is well.
    func set(_ enabled: Bool) -> String? {
        guard enabled != isOn else { return notice }
        do {
            if enabled { try register() } else { try unregister() }
        } catch {
            // Registering can throw and still leave the request waiting for approval.
            return enabled ? notice ?? error.localizedDescription : error.localizedDescription
        }
        return notice
    }

    static let system = LaunchAtLogin(
        status: {
            switch SMAppService.mainApp.status {
            case .enabled: return .on
            case .requiresApproval: return .waitingForApproval
            default: return .off
            }
        },
        register: { try SMAppService.mainApp.register() },
        unregister: { try SMAppService.mainApp.unregister() })
}
