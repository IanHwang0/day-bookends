import NotchCore
import SwiftUI

enum NotchColor {
    static let accent = Color(red: 1, green: 0.902, blue: 0) // #FFE600
}

/// What one panel draws. Only `NotchPanelController` changes it.
@MainActor
final class NotchViewModel: ObservableObject {
    @Published var stage: NotchStage = .collapsed
    @Published var layout: NotchLayout
    @Published var peekSymbol = "moon.zzz"
    @Published var isActive = false
    @Published var showsGlow = true
    /// Redrawn on every opening, so the date is right after midnight.
    @Published var openedAt = Date()

    init(layout: NotchLayout) { self.layout = layout }
}

struct NotchView: View {
    @ObservedObject var model: NotchViewModel
    let cards: [AnyView]
    let onClick: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let size = model.layout.size(for: model.stage)
        ZStack(alignment: .top) {
            shape.fill(.black)
                .opacity(model.layout.hasNotch || model.stage > .collapsed ? 1 : 0.75)
            glow
            if model.stage == .peek { peek.transition(.opacity) }
            if model.stage == .expanded { expanded.transition(.opacity) }
        }
        .frame(width: size.width, height: size.height)
        .clipShape(shape)
        .contentShape(shape)
        .onTapGesture(perform: onClick)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .animation(reduceMotion ? nil : .snappy(duration: NotchView.duration), value: model.stage)
        .environment(\.colorScheme, .dark)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("노치"))
    }

    static let duration = 0.28

    private var shape: UnevenRoundedRectangle {
        let radius: CGFloat = model.stage == .expanded ? 22 : (model.layout.hasNotch ? 10 : 4)
        return UnevenRoundedRectangle(bottomLeadingRadius: radius, bottomTrailingRadius: radius, style: .continuous)
    }

    /// A thin line under the housing: faint when idle, yellow while a feature is busy.
    @ViewBuilder private var glow: some View {
        if model.stage < .expanded, model.isActive || model.showsGlow {
            VStack {
                Spacer(minLength: 0)
                Capsule()
                    .fill(model.isActive ? NotchColor.accent : .white.opacity(0.28))
                    .frame(width: model.layout.housing.width * 0.5, height: 1.5)
                    .padding(.bottom, 0.75)
            }
        }
    }

    private var peek: some View {
        HStack {
            Text(DayBookendsCard.dateText(model.openedAt, format: "M월 d일"))
                .monospacedDigit()
            Spacer(minLength: 0)
            Image(systemName: model.peekSymbol)
                .foregroundStyle(model.isActive ? NotchColor.accent : .white)
        }
        .font(.system(size: 12, weight: .semibold))
        .foregroundStyle(.white)
        .padding(.horizontal, 16)
        .frame(maxHeight: .infinity)
    }

    private var expanded: some View {
        VStack(spacing: 10) {
            ForEach(cards.indices, id: \.self) { cards[$0] }
        }
        .id(model.openedAt)
        .padding(.horizontal, 22)
        .frame(maxHeight: .infinity)
        .padding(.top, model.layout.hasNotch ? model.layout.housing.height : 0)
    }
}
