import SwiftUI

/// A drifting sky with large folds of light in front of it. The folds move by
/// different amounts, near ones more than far ones, which gives the depth.
/// MeshGradient on macOS 15+, a moving linear gradient on macOS 14. Stops
/// animating when Reduce Motion is on.
struct AnimatedBackground: View {
    let style: BookendStyle
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reduceMotion)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            ZStack {
                if #available(macOS 15.0, *) {
                    MeshGradient(width: 3, height: 3, points: Self.meshPoints(at: t), colors: style.meshColors)
                } else {
                    LinearGradient(
                        colors: style.fallbackColors,
                        startPoint: UnitPoint(x: 0.5 + 0.35 * cos(t / 6), y: 0),
                        endPoint: UnitPoint(x: 0.5 - 0.35 * cos(t / 6), y: 1))
                }
                ForEach(LightFold.crests.indices, id: \.self) { index in
                    // Only the offset changes from frame to frame; the drawing of
                    // each fold is kept by the window server.
                    LightFoldView(index: index, style: style)
                        .equatable()
                        .offset(Self.foldOffset(index, at: t))
                }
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

    /// Near folds (higher index) travel further.
    static func foldOffset(_ index: Int, at t: Double) -> CGSize {
        let reach = 10.0 + 9.0 * Double(index)
        let phase = Double(index) * 1.7
        return CGSize(width: reach * sin(t * 0.30 + phase), height: reach * 0.55 * cos(t * 0.23 + phase))
    }
}

/// One fold: everything below a flowing edge. Original shapes, drawn for this app.
struct LightFold: Shape {
    /// The upper edge of each fold in unit coordinates, back to front. They run
    /// past both sides so the drift never shows an end.
    static let crests: [[CGPoint]] = [
        [(-0.15, 0.50), (0.12, 0.60), (0.40, 0.63), (0.68, 0.46), (0.90, 0.30), (1.15, 0.24)],
        [(-0.15, 0.58), (0.10, 0.55), (0.34, 0.68), (0.60, 0.74), (0.86, 0.58), (1.15, 0.44)],
        [(-0.15, 0.62), (0.08, 0.70), (0.30, 0.84), (0.56, 0.84), (0.80, 0.76), (1.15, 0.72)],
        [(-0.15, 0.86), (0.14, 0.83), (0.42, 0.93), (0.70, 0.97), (0.92, 0.89), (1.15, 0.80)],
    ].map { $0.map { CGPoint(x: $0.0, y: $0.1) } }

    let crest: [CGPoint]
    var isEdgeOnly = false

    func path(in rect: CGRect) -> Path {
        let points = crest.map { CGPoint(x: rect.minX + $0.x * rect.width, y: rect.minY + $0.y * rect.height) }
        guard points.count > 1 else { return Path() }
        var path = Path()
        path.move(to: points[0])
        for i in 0..<(points.count - 1) {
            // Catmull-Rom: passes through every point without corners.
            let before = points[max(i - 1, 0)], from = points[i]
            let to = points[i + 1], after = points[min(i + 2, points.count - 1)]
            path.addCurve(
                to: to,
                control1: CGPoint(x: from.x + (to.x - before.x) / 6, y: from.y + (to.y - before.y) / 6),
                control2: CGPoint(x: to.x - (after.x - from.x) / 6, y: to.y - (after.y - from.y) / 6))
        }
        guard !isEdgeOnly else { return path }
        path.addLine(to: CGPoint(x: points[points.count - 1].x, y: rect.maxY + rect.height * 0.15))
        path.addLine(to: CGPoint(x: points[0].x, y: rect.maxY + rect.height * 0.15))
        path.closeSubpath()
        return path
    }
}

/// A fold with a lit edge, falling into shade, and a soft shadow on what is behind it.
private struct LightFoldView: View, Equatable {
    let index: Int
    let style: BookendStyle

    private static let glowSteps = 24

    nonisolated static func == (a: LightFoldView, b: LightFoldView) -> Bool {
        a.index == b.index && a.style == b.style
    }

    var body: some View {
        let crest = LightFold.crests[index]
        let edge = LightFold(crest: crest, isEdgeOnly: true)
        let light: Double = style == .night ? 0.28 : 0.60
        LightFold(crest: crest)
            .fill(LinearGradient(
                colors: style.foldColors[index],
                startPoint: UnitPoint(x: index.isMultiple(of: 2) ? 0.85 : 0.15, y: 0.25),
                endPoint: UnitPoint(x: index.isMultiple(of: 2) ? 0.25 : 0.80, y: 1.05)))
            .overlay {
                // A broad glow just inside the edge makes it look rounded. Many faint
                // strokes add up to an even fade, with no blur and so no visible band.
                ZStack {
                    ForEach(1...Self.glowSteps, id: \.self) { step in
                        let reach = Double(step) / Double(Self.glowSteps)
                        edge.stroke(.white.opacity(light * 0.05), lineWidth: 2 + 170 * reach * reach)
                    }
                }
                .clipShape(LightFold(crest: crest))
            }
            .shadow(color: .black.opacity(style == .night ? 0.50 : 0.26), radius: 34, x: 0, y: -12)
    }
}
