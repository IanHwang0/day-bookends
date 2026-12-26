import SwiftUI

/// The button to put in the notch. Tap, then say "I'm going to sleep" or "잘게".
/// Tap again (or press Esc on the good night screen) to cancel.
public struct MoonButton: View {
    @ObservedObject private var controller: DayBookendsController

    private let showsCaption: Bool

    /// Turn the caption off where the surrounding view shows `nightState` itself.
    @MainActor
    public init(controller: DayBookendsController, showsCaption: Bool = true) {
        self.controller = controller
        self.showsCaption = showsCaption
    }

    public var body: some View {
        Button {
            controller.toggleNight()
        } label: {
            HStack(spacing: 6) {
                Image(systemName: symbol)
                    .symbolEffect(.pulse, isActive: isListening)
                    .font(.system(size: 13, weight: .semibold))
                if showsCaption, let caption {
                    Text(caption)
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .lineLimit(1)
                        .truncationMode(.head)
                        .frame(maxWidth: 180, alignment: .leading)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(.white.opacity(isListening ? 0.18 : 0.08), in: Capsule())
            .foregroundStyle(.white)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .help("잘 자: 누르고 \"잘게\" 또는 \"I'm going to sleep\"이라고 말해 주세요")
        .accessibilityLabel(Text("잘 자"))
        .accessibilityValue(Text(caption ?? ""))
        .animation(.snappy, value: controller.nightState)
    }

    private var isListening: Bool {
        if case .listening = controller.nightState { return true }
        return false
    }

    private var symbol: String {
        switch controller.nightState {
        case .idle: return "moon.zzz"
        case .listening: return "waveform"
        case .confirming: return "moon.stars.fill"
        case .acting: return "moon.fill"
        case .failed: return "exclamationmark.circle"
        }
    }

    private var caption: String? {
        switch controller.nightState {
        case .idle: return nil
        case .listening(let transcript): return transcript.isEmpty ? "듣고 있어요…" : transcript
        case .confirming(let seconds): return "\(seconds)초 · 취소하려면 누르기"
        case .acting: return "잘 자요"
        case .failed(let message): return message
        }
    }
}
