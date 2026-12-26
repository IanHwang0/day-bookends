import Combine
import DayBookends
import SwiftUI

/// Good morning and good night in the notch.
@MainActor
public final class DayBookendsModule: NotchModule {
    public let id = "dayBookends"
    private let controller: DayBookendsController

    public init(controller: DayBookendsController) {
        self.controller = controller
    }

    public var demand: NotchDemand {
        Self.demand(night: controller.nightState, isShowingOverlay: controller.isShowingOverlay)
    }

    nonisolated static func demand(night: DayBookendsController.NightState, isShowingOverlay: Bool) -> NotchDemand {
        if isShowingOverlay { return .hide }
        switch night {
        case .idle, .acting: return .none
        case .listening: return .hold
        case .confirming: return .hide
        case .failed: return .attention
        }
    }

    public var peekSymbol: String {
        if case .listening = controller.nightState { return "waveform" }
        return "moon.zzz"
    }

    public var changes: AnyPublisher<Void, Never> {
        // @Published sends before the value is stored, so hop to the next turn.
        controller.objectWillChange.receive(on: RunLoop.main).map { _ in }.eraseToAnyPublisher()
    }

    public func makeCard() -> AnyView { AnyView(DayBookendsCard(controller: controller)) }

    public func makeMenuItems() -> [NotchMenuItem] {
        [
            NotchMenuItem("말하지 않고 잘 자기") { [controller] in controller.goodNightNow() },
            NotchMenuItem("잘 자 화면 미리 보기") { [controller] in controller.previewNight() },
        ]
    }
}

struct DayBookendsCard: View {
    @ObservedObject var controller: DayBookendsController
    var now = Date()

    var body: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 3) {
                Text(Self.dateText(now))
                    .font(.system(size: 15, weight: .semibold))
                    .monospacedDigit()
                Text(Self.status(controller.nightState))
                    .font(.system(size: 12))
                    .foregroundStyle(.white.opacity(0.65))
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            MoonButton(controller: controller, showsCaption: false)
                .scaleEffect(1.25)
                .padding(.trailing, 6)
        }
        .foregroundStyle(.white)
    }

    nonisolated static func dateText(_ date: Date, format pattern: String = "M월 d일 EEEE",
                                     timeZone: TimeZone = .current) -> String {
        let format = DateFormatter()
        format.locale = Locale(identifier: "ko_KR")
        format.timeZone = timeZone
        format.dateFormat = pattern
        return format.string(from: date)
    }

    nonisolated static func status(_ state: DayBookendsController.NightState) -> String {
        switch state {
        case .idle: return "달을 누르고 \"잘게\"라고 말해 주세요"
        case .listening(let transcript): return transcript.isEmpty ? "듣고 있어요…" : transcript
        case .confirming(let seconds): return "\(seconds)초 뒤에 잘 자요"
        case .acting: return "잘 자요"
        case .failed(let message): return message
        }
    }
}
