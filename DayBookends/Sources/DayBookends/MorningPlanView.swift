import SwiftUI
import DayBookendsCore

/// Today's plan with the pet beside it.
struct MorningPlanView: View {
    let plan: DayPlan?
    let pet: PetArt?
    let style: BookendStyle
    private static let shown = 5

    var body: some View {
        HStack(alignment: .bottom, spacing: 24) {
            if let pet { PetView(art: pet).frame(width: 132, height: 132) }
            if let plan, !plan.items.isEmpty { card(plan) }
        }
    }

    private func card(_ plan: DayPlan) -> some View {
        let open = plan.open
        return VStack(alignment: .leading, spacing: 10) {
            if let first = open.first {
                Text("Start with")
                    .font(.system(size: 14, weight: .medium, design: .rounded))
                    .foregroundStyle(style.secondaryText)
                Text(first.text)
                    .font(.system(size: 22, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
                ForEach(Array(open.dropFirst().prefix(Self.shown - 1).enumerated()), id: \.offset) { _, item in
                    HStack(spacing: 10) {
                        Circle().strokeBorder(.white.opacity(0.7), lineWidth: 1.5).frame(width: 12, height: 12)
                        Text(item.text)
                    }
                    .font(.system(size: 17, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.9))
                }
                if open.count > Self.shown {
                    Text("외 \(open.count - Self.shown)개")
                        .font(.system(size: 14, weight: .medium, design: .rounded))
                        .foregroundStyle(style.secondaryText)
                }
            } else {
                Text("오늘 계획을 다 했어요")
                    .font(.system(size: 20, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
            }
        }
        .lineLimit(1)
        .frame(maxWidth: 460, alignment: .leading)
        .fixedSize(horizontal: true, vertical: true)
        .padding(.horizontal, 24)
        .padding(.vertical, 18)
        .background(.black.opacity(0.16), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

struct PetView: View {
    let art: PetArt
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.6)) { context in
            let step = reduceMotion ? 0 : Int(context.date.timeIntervalSinceReferenceDate / 0.6)
            Image(decorative: art.frames[step % art.frames.count], scale: 1)
                .resizable()
                .interpolation(art.isPixelArt ? .none : .high)
                .scaledToFit()
        }
    }
}
