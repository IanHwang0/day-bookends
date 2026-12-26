import AppKit
import CoreText
import SwiftUI
import DayBookendsCore

/// Words to draw, as a path in y-down coordinates.
struct Lettering {
    /// The words, for VoiceOver.
    var text: String
    var path: Path
    /// True when the path is a font outline (placeholder) rather than a
    /// single-stroke handwriting path. Outlines get a soft fill at the end.
    var isOutline: Bool
    var lineWidth: CGFloat

    static let empty = Lettering(text: "", path: Path(), isOutline: false, lineWidth: 1)
}

enum LetteringLibrary {
    /// Real handwriting from GoodMorning.svg when it has been drawn, otherwise
    /// the words in a script font.
    static func firstUnlock(text: String) -> Lettering {
        if text == GreetingPhrase.morning, let svg = SVGLettering.load(named: "GoodMorning", text: text) {
            return svg
        }
        return GlyphLettering.make(text: text)
    }

    static func night() -> Lettering {
        SVGLettering.load(named: "GoodNight", text: GreetingPhrase.night) ?? GlyphLettering.make(text: GreetingPhrase.night)
    }
}

enum SVGLettering {
    static func load(named name: String, text: String) -> Lettering? {
        guard let url = Bundle.module.url(forResource: name, withExtension: "svg"),
              let source = try? String(contentsOf: url, encoding: .utf8),
              let document = try? SVGDocument.parse(source),
              !document.isPlaceholder,
              !document.paths.isEmpty
        else { return nil }
        var path = Path()
        for commands in document.paths {
            path.addPath(Path(commands: commands))
        }
        return Lettering(text: text, path: path, isOutline: false, lineWidth: 5)
    }
}

/// Placeholder lettering: the words in a script font, drawn outline first.
/// Replace with your own handwriting SVGs before selling the app.
enum GlyphLettering {
    static let preferredFonts = ["SnellRoundhand", "BradleyHandITCTT-Bold", "Noteworthy-Light"]

    static func make(text: String, size: CGFloat = 180) -> Lettering {
        let font = preferredFonts.lazy.compactMap { NSFont(name: $0, size: size) }.first
            ?? NSFont.systemFont(ofSize: size, weight: .light)
        let attributed = NSAttributedString(string: text, attributes: [.font: font])
        let line = CTLineCreateWithAttributedString(attributed)
        let combined = CGMutablePath()
        let runs = (CTLineGetGlyphRuns(line) as? [CTRun]) ?? []
        for run in runs {
            let attributes = CTRunGetAttributes(run) as NSDictionary
            let runFont: CTFont
            if let value = attributes[kCTFontAttributeName as String] {
                runFont = value as! CTFont // swiftlint:disable:this force_cast
            } else {
                runFont = font as CTFont
            }
            let count = CTRunGetGlyphCount(run)
            guard count > 0 else { continue }
            var glyphs = [CGGlyph](repeating: 0, count: count)
            var positions = [CGPoint](repeating: .zero, count: count)
            CTRunGetGlyphs(run, CFRange(location: 0, length: 0), &glyphs)
            CTRunGetPositions(run, CFRange(location: 0, length: 0), &positions)
            for i in 0..<count {
                guard let glyphPath = CTFontCreatePathForGlyph(runFont, glyphs[i], nil) else { continue }
                combined.addPath(glyphPath, transform: CGAffineTransform(translationX: positions[i].x, y: positions[i].y))
            }
        }
        // Core Text is y-up; SwiftUI is y-down.
        let flipped = Path(combined).applying(CGAffineTransform(scaleX: 1, y: -1))
        return Lettering(text: text, path: flipped, isOutline: true, lineWidth: 1.6)
    }
}

extension Path {
    init(commands: [PathCommand]) {
        self.init()
        for command in commands {
            switch command {
            case .move(let p):
                move(to: CGPoint(p))
            case .line(let p):
                addLine(to: CGPoint(p))
            case .quad(let c, let p):
                addQuadCurve(to: CGPoint(p), control: CGPoint(c))
            case .cubic(let c1, let c2, let p):
                addCurve(to: CGPoint(p), control1: CGPoint(c1), control2: CGPoint(c2))
            case .close:
                closeSubpath()
            }
        }
    }
}

extension CGPoint {
    init(_ p: PathPoint) {
        self.init(x: p.x, y: p.y)
    }
}

/// Scales any lettering path to fit the view while keeping its proportions.
struct LetteringShape: Shape {
    let source: Path

    func path(in rect: CGRect) -> Path {
        let bounds = source.boundingRect
        guard bounds.width > 0, bounds.height > 0, rect.width > 0, rect.height > 0 else { return Path() }
        let scale = min(rect.width / bounds.width, rect.height / bounds.height)
        let transform = CGAffineTransform(
            a: scale, b: 0, c: 0, d: scale,
            tx: rect.midX - bounds.midX * scale,
            ty: rect.midY - bounds.midY * scale)
        return source.applying(transform)
    }
}

/// Writes the words stroke by stroke, with a soft glow underneath.
struct LetteringView: View {
    let lettering: Lettering
    let isWritten: Bool
    let style: BookendStyle
    let duration: Double

    var body: some View {
        let shape = LetteringShape(source: lettering.path)
        let progress: CGFloat = isWritten ? 1 : 0
        ZStack {
            shape
                .trim(from: 0, to: progress)
                .stroke(style.ink, style: StrokeStyle(lineWidth: lettering.lineWidth * 4, lineCap: .round, lineJoin: .round))
                .blur(radius: 14)
                .opacity(0.55)
            shape
                .trim(from: 0, to: progress)
                .stroke(style.ink, style: StrokeStyle(lineWidth: lettering.lineWidth, lineCap: .round, lineJoin: .round))
            if lettering.isOutline {
                shape
                    .fill(style.ink)
                    .opacity(isWritten ? 1 : 0)
                    .animation(.easeIn(duration: 0.7).delay(duration * 0.75), value: isWritten)
            }
        }
        .animation(.easeInOut(duration: duration), value: isWritten)
        .accessibilityElement()
        .accessibilityLabel(Text(lettering.text))
    }
}
