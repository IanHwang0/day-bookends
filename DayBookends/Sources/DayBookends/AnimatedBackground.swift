import SwiftUI

/// A slowly drifting gradient. MeshGradient on macOS 15+, a moving linear
/// gradient on macOS 14. Stops animating when Reduce Motion is on.
struct AnimatedBackground: View {
    let style: BookendStyle
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reduceMotion)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            if #available(macOS 15.0, *) {
                MeshGradient(width: 3, height: 3, points: Self.meshPoints(at: t), colors: style.meshColors)
            } else {
                LinearGradient(
                    colors: style.fallbackColors,
                    startPoint: UnitPoint(x: 0.5 + 0.35 * cos(t / 6), y: 0),
                    endPoint: UnitPoint(x: 0.5 - 0.35 * cos(t / 6), y: 1))
            }
        }
        .ignoresSafeArea()
    }

    static func meshPoints(at t: Double) -> [SIMD2<Float>] {
        func drift(_ base: Float, _ phase: Double, _ amount: Float = 0.07) -> Float {
            base + amount * Float(sin(t * 0.33 + phase))
        }
        return [
            SIMD2(0, 0), SIMD2(drift(0.5, 0.4), 0), SIMD2(1, 0),
            SIMD2(0, drift(0.5, 1.1)), SIMD2(drift(0.5, 2.0), drift(0.5, 2.9)), SIMD2(1, drift(0.5, 3.6)),
            SIMD2(0, 1), SIMD2(drift(0.5, 4.3), 1), SIMD2(1, 1),
        ]
    }
}
