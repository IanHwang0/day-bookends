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
        Self.demand(night: controller.nightState, isShowingOverlay: controller.isShowingOverlay,
                    isBedtime: controller.bedtime.isDue)
    }

    nonisolated static func demand(night: DayBookendsController.NightState, isShowingOverlay: Bool,
                                   isBedtime: Bool = false) -> NotchDemand {
        if isShowingOverlay { return .hide }
        switch night {
        case .idle: return isBedtime ? .attention : .none
        case .acting: return .none
        case .listening: return isBedtime ? .attention : .hold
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
        controller.objectWillChange.merge(with: controller.bedtime.objectWillChange).receive(on: RunLoop.main).map { _ in }.eraseToAnyPublisher()
    }

    public func makeCard() -> AnyView { AnyView(DayBookendsCard(controller: controller, bedtime: controller.bedtime)) }

    public func makeMenuItems() -> [NotchMenuItem] {
        [
            NotchMenuItem("말하지 않고 잘 자기") { [controller] in controller.goodNightNow() },
            NotchMenuItem("잘 자 화면 미리 보기") { [controller] in controller.previewNight() },
        ]
    }
}

struct DayBookendsCard: View {
    @ObservedObject var controller: DayBookendsController
    @ObservedObject var bedtime: BedtimeReminder
    /// Read on every draw: the card is made once at launch and can live for days.
    var now: () -> Date = { Date() }
    /// For pictures in tests.
    var forcesBedtime = false
    var forcedState: DayBookendsController.NightState?

    private var state: DayBookendsController.NightState { forcedState ?? controller.nightState }

    private var isListening: Bool {
        if case .listening = state { return true }
        return false
    }

    private var asksForBed: Bool { (bedtime.isDue || forcesBedtime) && state == .idle }

    var body: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 3) {
                // Redraws once a minute, and only while the card is open.
                TimelineView(.everyMinute) { _ in
                    Text(asksForBed ? "잘 시간이에요" : Self.dateText(now()))
                        .font(.system(size: 15, weight: .semibold))
                        .monospacedDigit()
                }
                if asksForBed {
                    HStack(spacing: 6) {
                        choice("\(BedtimeReminder.snoozeMinutes)분 뒤에") { bedtime.snooze() }
                        choice("오늘은 그만") { bedtime.skipTonight() }
                    }
                    .padding(.top, 2)
                } else {
                    Text(Self.status(state, localeID: controller.settings.listeningLocaleID))
                        .font(.system(size: 12))
                        .foregroundStyle(.white.opacity(0.65))
                        .lineLimit(3)
                        // While listening, the newest words matter most.
                        .truncationMode(isListening ? .head : .tail)
                        .minimumScaleFactor(0.85)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
            MoonButton(controller: controller, showsCaption: false)
                .scaleEffect(1.25)
                .padding(.trailing, 6)
        }
        .foregroundStyle(.white)
    }

    private func choice(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 12, weight: .medium))
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(.white.opacity(0.14), in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    nonisolated static func dateText(_ date: Date, format pattern: String = "M월 d일 EEEE",
                                     timeZone: TimeZone = .current) -> String {
        let format = DateFormatter()
        format.locale = Locale(identifier: "ko_KR")
        format.timeZone = timeZone
        format.dateFormat = pattern
        return format.string(from: date)
    }

    nonisolated static func status(_ state: DayBookendsController.NightState, localeID: String) -> String {
        switch state {
        case .idle: return "달을 누르고 \"\(localeID.hasPrefix("en") ? "good night" : "잘게")\"라고 말해 주세요"
        case .listening(let transcript): return transcript.isEmpty ? "듣고 있어요…" : transcript
        case .confirming(let seconds): return "\(seconds)초 뒤에 잘 자요"
        case .acting: return "잘 자요"
        case .failed(let message): return message
        }
    }
}
