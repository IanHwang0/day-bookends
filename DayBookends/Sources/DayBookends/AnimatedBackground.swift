import AppKit
import SwiftUI

/// A drifting sky with large folds of light in front of it. The folds move by
/// different amounts, near ones more than far ones, which gives the depth.
/// MeshGradient on macOS 15+, a moving linear gradient on macOS 14. Stands
/// still when Reduce Motion is on.
///
/// Everything is drawn once and then moved by Core Animation, so this app does no
/// work from frame to frame. A TimelineView here redraws the whole screen's views.
struct AnimatedBackground: View {
    let style: BookendStyle
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        DriftingLayers(style: style, isStill: reduceMotion)
            .accessibilityHidden(true)
            .ignoresSafeArea()
    }

    /// Seconds until the sky repeats: every mesh point drifts at the same pace.
    static var skyPeriod: Double {
        if #available(macOS 15.0, *) { return 2 * .pi / 0.33 }
        return 2 * .pi * 6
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

    /// Seconds until a fold is back where it was, across and down.
    static let foldPeriods = (across: 2 * Double.pi / 0.30, down: 2 * Double.pi / 0.23)

    /// Near folds (higher index) travel further.
    static func foldOffset(_ index: Int, at t: Double) -> CGSize {
        let reach = 10.0 + 9.0 * Double(index)
        let phase = Double(index) * 1.7
        return CGSize(width: reach * sin(t * 0.30 + phase), height: reach * 0.55 * cos(t * 0.23 + phase))
    }
}

/// The sky at one moment.
private struct SkyView: View {
    let style: BookendStyle
    let t: Double

    var body: some View {
        if #available(macOS 15.0, *) {
            MeshGradient(width: 3, height: 3, points: AnimatedBackground.meshPoints(at: t), colors: style.meshColors)
        } else {
            LinearGradient(
                colors: style.fallbackColors,
                startPoint: UnitPoint(x: 0.5 + 0.35 * cos(t / 6), y: 0),
                endPoint: UnitPoint(x: 0.5 - 0.35 * cos(t / 6), y: 1))
        }
    }
}

/// Small pictures of one round of the sky. It is so soft that stretching them over
/// the screen, and fading from each to the next, looks the same as drawing every frame.
@MainActor
enum SkyPictures {
    static let count = 32
    private static var kept: (style: BookendStyle, images: [CGImage])?

    static func picture(style: BookendStyle, at t: Double) -> CGImage? {
        let width = 360, height = 225
        // Drawn into our own floating point picture: `ImageRenderer.cgImage` adds noise at any
        // depth, which turns into blotches when stretched. `GrainView` adds it at full size.
        guard let space = CGColorSpace(name: CGColorSpace.extendedLinearSRGB),
              let context = CGContext(
                data: nil, width: width, height: height, bitsPerComponent: 16, bytesPerRow: 0, space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.floatComponents.rawValue
                    | CGBitmapInfo.byteOrder16Little.rawValue)
        else { return nil }
        let renderer = ImageRenderer(content: SkyView(style: style, t: t)
            .frame(width: CGFloat(width), height: CGFloat(height)))
        renderer.isOpaque = true
        renderer.colorMode = .extendedLinear
        renderer.render { _, draw in draw(context) }
        return context.makeImage()
    }

    /// The last one repeats the first, so the loop has no seam. Empty if any failed.
    static func round(style: BookendStyle) -> [CGImage] {
        if let kept, kept.style == style { return kept.images }
        var images = (0..<count).compactMap {
            picture(style: style, at: AnimatedBackground.skyPeriod * Double($0) / Double(count))
        }
        guard images.count == count else { return [] }
        images.append(images[0])
        kept = (style, images)
        return images
    }
}

private struct DriftingLayers: NSViewRepresentable {
    let style: BookendStyle
    let isStill: Bool

    func makeNSView(context: Context) -> DriftingLayersView {
        DriftingLayersView(style: style, isStill: isStill)
    }

    func updateNSView(_ view: DriftingLayersView, context: Context) {
        view.show(style: style, isStill: isStill)
    }
}

/// The sky and the folds as separate layers. Their resting place is where the drift
/// stood when they appeared; the animations carry them on from there.
@MainActor
final class DriftingLayersView: NSView {
    private var style: BookendStyle
    private var isStill: Bool
    private let start = Date().timeIntervalSinceReferenceDate
    private let sky = PictureView()
    private let grain = GrainView()
    private var folds: [NSView] = []

    init(style: BookendStyle, isStill: Bool) {
        self.style = style
        self.isStill = isStill
        super.init(frame: .zero)
        wantsLayer = true
        addSubview(sky)
        addSubview(grain)
        fill()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("not used") }

    override var isFlipped: Bool { true }

    func show(style: BookendStyle, isStill: Bool) {
        guard style != self.style || isStill != self.isStill else { return }
        self.style = style
        self.isStill = isStill
        fill()
        needsLayout = true
        animate()
    }

    private func fill() {
        sky.picture = SkyPictures.picture(style: style, at: start)
        folds.forEach { $0.removeFromSuperview() }
        folds = LightFold.crests.indices.map { index in
            // Wider than the screen, so the drift never shows the view's end.
            let fold = NSHostingView(rootView: LightFoldView(index: index, style: style)
                .padding(FoldGlow.margin).ignoresSafeArea())
            fold.sizingOptions = []
            fold.wantsLayer = true
            addSubview(fold)
            return fold
        }
    }

    override func layout() {
        super.layout()
        sky.frame = bounds
        grain.frame = bounds
        for (index, fold) in folds.enumerated() {
            let offset = AnimatedBackground.foldOffset(index, at: start)
            fold.frame = bounds.insetBy(dx: -FoldGlow.margin, dy: -FoldGlow.margin)
                .offsetBy(dx: offset.width, dy: offset.height)
        }
    }

    /// Core Animation drops animations when a layer leaves its window.
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window != nil { animate() }
    }

    private func animate() {
        sky.layer?.removeAnimation(forKey: "drift")
        for fold in folds {
            fold.layer?.removeAnimation(forKey: "across")
            fold.layer?.removeAnimation(forKey: "down")
        }
        guard !isStill else { return }
        let pictures = SkyPictures.round(style: style)
        if !pictures.isEmpty {
            sky.layer?.add(loop("contents", pictures, period: AnimatedBackground.skyPeriod), forKey: "drift")
        }
        for (index, fold) in folds.enumerated() {
            guard let layer = fold.layer else { continue }
            let periods = AnimatedBackground.foldPeriods
            // Layers count upwards unless their parent is flipped.
            let down: CGFloat = layer.superlayer?.contentsAreFlipped() == false ? -1 : 1
            let across = Self.travel(period: periods.across, from: start) { AnimatedBackground.foldOffset(index, at: $0).width }
            let along = Self.travel(period: periods.down, from: start) { AnimatedBackground.foldOffset(index, at: $0).height * down }
            layer.add(loop("transform.translation.x", across, period: periods.across), forKey: "across")
            layer.add(loop("transform.translation.y", along, period: periods.down), forKey: "down")
        }
    }

    /// One round of a drift, as distances from where it stood at `start`. Enough steps
    /// that the straight lines between them stay within a hundredth or so of a point.
    static func travel(period: Double, from start: Double, _ place: (Double) -> CGFloat) -> [CGFloat] {
        let steps = 120, home = place(start)
        return (0...steps).map { place(period * Double($0) / Double(steps)) - home }
    }

    /// `values` begin at time zero of the drift, so the loop is entered part way.
    private func loop(_ keyPath: String, _ values: [Any], period: Double) -> CAKeyframeAnimation {
        let animation = CAKeyframeAnimation(keyPath: keyPath)
        animation.values = values
        animation.calculationMode = .linear
        animation.duration = period
        animation.timeOffset = start.truncatingRemainder(dividingBy: period)
        animation.repeatCount = .infinity
        animation.isRemovedOnCompletion = false
        animation.preferredFrameRateRange = CAFrameRateRange(minimum: 30, maximum: 60, preferred: 60)
        return animation
    }
}

/// A picture stretched over the whole view.
private final class PictureView: NSView {
    var picture: CGImage? { didSet { needsDisplay = true } }

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layerContentsRedrawPolicy = .onSetNeedsDisplay
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("not used") }

    override var wantsUpdateLayer: Bool { true }

    override func updateLayer() {
        layer?.contentsGravity = .resize
        layer?.contents = picture
    }
}

/// Noise of one or two colour steps, one screen pixel fine. It hides the steps in the sky's
/// slow fades, most of all at night. One small picture, laid out as tiles.
final class GrainView: NSView {
    /// In pixels.
    static let tileSize = 256
    static let tile: CGImage? = {
        var generator = SystemRandomNumberGenerator()
        var pixels = [UInt8]()
        pixels.reserveCapacity(tileSize * tileSize * 4)
        for _ in 0..<(tileSize * tileSize) {
            // Black or white at 2/255 opacity: moves the colour by a step at most.
            let value = UInt8.random(in: 0...2, using: &generator)
            pixels += [value, value, value, 2]
        }
        guard let provider = CGDataProvider(data: Data(pixels) as CFData),
              let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        return CGImage(
            width: tileSize, height: tileSize, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: tileSize * 4,
            space: space, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
            provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
    }()

    override init(frame: NSRect) {
        super.init(frame: frame)
        layer = CALayer()
        wantsLayer = true
        layer?.masksToBounds = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("not used") }

    override func layout() {
        super.layout()
        lay()
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        lay()
    }

    private func lay() {
        guard let layer, let tile = Self.tile else { return }
        let scale = window?.backingScaleFactor ?? 2
        let side = CGFloat(Self.tileSize) / scale
        let columns = Int((bounds.width / side).rounded(.up)), rows = Int((bounds.height / side).rounded(.up))
        layer.sublayers = (0..<(columns * rows)).map { index in
            let piece = CALayer()
            piece.contents = tile
            piece.magnificationFilter = .nearest
            piece.frame = CGRect(x: CGFloat(index % columns) * side, y: CGFloat(index / columns) * side, width: side, height: side)
            return piece
        }
    }
}

/// One fold: everything below a flowing edge. Original shapes, drawn for this app.
struct LightFold: Shape {
    /// The upper edge of each fold in unit coordinates, back to front. They run
    /// past both sides so the drift never shows an end.
    static let crests: [[CGPoint]] = [
        [(-0.15, 0.50), (0.12, 0.60), (0.40, 0.63), (0.68, 0.54), (0.90, 0.44), (1.15, 0.37)],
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
private struct LightFoldView: View {
    let index: Int
    let style: BookendStyle

    var body: some View {
        let crest = LightFold.crests[index]
        let light: Double = style == .night ? 0.28 : 0.60
        LightFold(crest: crest)
            .fill(LinearGradient(
                colors: style.foldColors[index],
                startPoint: UnitPoint(x: index.isMultiple(of: 2) ? 0.85 : 0.15, y: 0.25),
                endPoint: UnitPoint(x: index.isMultiple(of: 2) ? 0.25 : 0.80, y: 1.05)))
            .overlay {
                // A broad glow just inside the edge makes it look rounded. It is drawn into
                // an image once per screen size.
                GeometryReader { proxy in
                    if let glow = FoldGlow.image(crest: crest, size: proxy.size, strength: light * 0.05) {
                        Image(decorative: glow, scale: FoldGlow.scale)
                            .resizable()
                            .interpolation(.high)
                            .padding(-FoldGlow.margin)
                    }
                }
                .clipShape(LightFold(crest: crest))
            }
            .shadow(color: .black.opacity(style == .night ? 0.50 : 0.26), radius: 34, x: 0, y: -12)
    }
}

/// The soft light along a fold's edge, as a picture. Many strokes too faint to see on
/// their own, added up in floating point, so the fade shows no steps.
enum FoldGlow {
    /// Half resolution is enough for something this soft.
    static let scale: CGFloat = 0.5
    /// More than the furthest fold travels, so the drift never shows the picture's end.
    static let margin: CGFloat = 60
    private static let steps = 160

    /// `strength` is the opacity one stroke would have if there were 24 of them.
    static func image(crest: [CGPoint], size: CGSize, strength: Double) -> CGImage? {
        let width = Int((size.width + 2 * margin) * scale), height = Int((size.height + 2 * margin) * scale)
        guard size.width > 0, size.height > 0,
              let space = CGColorSpace(name: CGColorSpace.extendedSRGB),
              let context = CGContext(
                data: nil, width: width, height: height, bitsPerComponent: 16, bytesPerRow: 0, space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.floatComponents.rawValue
                    | CGBitmapInfo.byteOrder16Little.rawValue)
        else { return nil }
        // Top left origin, in points, with the screen's corner at zero.
        context.translateBy(x: 0, y: CGFloat(height))
        context.scaleBy(x: scale, y: -scale)
        context.translateBy(x: margin, y: margin)
        let edge = LightFold(crest: crest, isEdgeOnly: true).path(in: CGRect(origin: .zero, size: size)).cgPath
        context.setStrokeColor(CGColor(gray: 1, alpha: 1 - pow(1 - strength, 24 / Double(steps))))
        for step in 1...steps {
            let reach = Double(step) / Double(steps)
            context.addPath(edge)
            context.setLineWidth(2 + 170 * reach * reach)
            context.strokePath()
        }
        return context.makeImage()
    }
}
