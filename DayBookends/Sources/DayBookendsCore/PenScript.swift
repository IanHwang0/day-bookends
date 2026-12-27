import Foundation

/// An original joined-up alphabet, written as one pen line.
///
/// Every letter is a short list of points drawn by hand for this app and smoothed into curves.
/// Nothing here is traced from a font or from anyone's lettering.
/// Units: baseline at 0, x-height 100, y up. The result is flipped to y down.
public enum PenScript {
    /// Letters, the space and the comma. Anything else needs another way of drawing.
    public static func canWrite(_ text: String) -> Bool {
        let characters = text.lowercased()
        return characters.contains { glyphs[$0] != nil }
            && characters.allSatisfy { $0 == " " || $0 == "," || glyphs[$0] != nil }
    }

    /// The pen strokes in writing order, or nil when the text has a character it cannot write.
    public static func commands(for text: String) -> [PathCommand]? {
        guard canWrite(text) else { return nil }
        var strokes: [[Node]] = []
        var line: [Node] = []
        var marks: [[Node]] = []
        var x = 0.0
        var exitIsHigh = false

        func endWord() {
            if line.count > 1 { strokes.append(line) }
            // Dots and crosses are added once the word is written, as by hand.
            strokes += marks
            line = []
            marks = []
            exitIsHigh = false
        }

        for character in text.lowercased() {
            if character == " " {
                endWord()
                x += wordSpace
                continue
            }
            if character == "," {
                endWord()
                strokes.append(comma.map { $0.moved(by: x + 6) })
                x += 24
                continue
            }
            guard let glyph = glyphs[character] else { return nil }
            let isFirst = line.isEmpty
            if isFirst, !glyph.startsWithBowl { line = [Node(x: x - 6, y: 12)] }
            if glyph.startsWithBowl {
                if !isFirst {
                    // The joining line runs along the bowl's own points, so its end is hidden under it.
                    if !exitIsHigh { line.append(Node(x: x + 32, y: 80)) }
                    line.append(Node(x: x + 64, y: 101))
                    strokes.append(line)
                }
                line = []
            } else if exitIsHigh, let dip = glyph.dipAfterHighExit {
                line.append(dip.moved(by: x))
            }
            line += glyph.line.map { $0.moved(by: x) }
            marks += glyph.marks.map { $0.map { $0.moved(by: x) } }
            x += glyph.line.last?.x ?? 0
            exitIsHigh = glyph.exitsHigh
        }
        endWord()
        return strokes.flatMap(smooth)
    }

    // MARK: - Curves

    struct Node {
        var x: Double
        var y: Double
        /// The pen stops and turns here instead of running through.
        var isCorner = false

        func moved(by dx: Double) -> Node { Node(x: x + dx, y: y, isCorner: isCorner) }
    }

    private static let slant = 0.22
    /// Letters are drawn narrow and opened up here.
    private static let stretch = 1.16
    private static let wordSpace = 62.0

    /// One curve through every point whose bend changes evenly, broken only at corners.
    private static func smooth(_ nodes: [Node]) -> [PathCommand] {
        let points = nodes.map { PathPoint(x: $0.x * stretch + $0.y * slant, y: -$0.y) }
        guard points.count > 1 else { return [] }
        var result: [PathCommand] = [.move(points[0])]
        var start = 0
        for i in 1..<points.count where nodes[i].isCorner || i == points.count - 1 {
            result += spline(Array(points[start...i]))
            start = i
        }
        return result
    }

    /// Natural cubic spline, spaced by the distance between points.
    private static func spline(_ points: [PathPoint]) -> [PathCommand] {
        let last = points.count - 1
        guard last > 1 else { return points.dropFirst().map { .line($0) } }
        let gaps = (0..<last).map {
            max(hypot(points[$0 + 1].x - points[$0].x, points[$0 + 1].y - points[$0].y), 0.001)
        }
        let vx = velocities(points.map(\.x), gaps), vy = velocities(points.map(\.y), gaps)
        return (0..<last).map { i in
            let a = points[i], b = points[i + 1], third = gaps[i] / 3
            return .cubic(
                control1: PathPoint(x: a.x + vx[i] * third, y: a.y + vy[i] * third),
                control2: PathPoint(x: b.x - vx[i + 1] * third, y: b.y - vy[i + 1] * third),
                to: b)
        }
    }

    /// Speed at each point that keeps the second derivative continuous (tridiagonal solve).
    private static func velocities(_ p: [Double], _ gaps: [Double]) -> [Double] {
        let last = p.count - 1
        var upper = [Double](repeating: 0, count: last + 1)
        var value = upper
        upper[0] = 0.5
        value[0] = 1.5 * (p[1] - p[0]) / gaps[0]
        for i in 1...last {
            let isEnd = i == last
            let below = isEnd ? 1 : gaps[i], above = isEnd ? 0 : gaps[i - 1]
            let middle = isEnd ? 2 : 2 * (gaps[i - 1] + gaps[i])
            let right = isEnd
                ? 3 * (p[i] - p[i - 1]) / gaps[i - 1]
                : 3 * (gaps[i] * (p[i] - p[i - 1]) / gaps[i - 1] + gaps[i - 1] * (p[i + 1] - p[i]) / gaps[i])
            let scale = middle - below * upper[i - 1]
            upper[i] = above / scale
            value[i] = (right - below * value[i - 1]) / scale
        }
        for i in stride(from: last - 1, through: 0, by: -1) { value[i] -= upper[i] * value[i + 1] }
        return value
    }

    // MARK: - Letters

    /// The joining line arrives at (0, 30), or (0, 88) after a letter that ends high.
    /// The last point of `line` is where the next letter begins.
    private struct Glyph {
        var line: [Node]
        var marks: [[Node]] = []
        var startsWithBowl = false
        var exitsHigh = false
        var dipAfterHighExit: Node?
    }

    private static func n(_ x: Double, _ y: Double) -> Node { Node(x: x, y: y) }
    /// A corner.
    private static func k(_ x: Double, _ y: Double) -> Node { Node(x: x, y: y, isCorner: true) }

    private static let bowl = [n(92, 84), n(64, 101), n(32, 80), n(19, 42), n(29, 10), n(52, 0), n(80, 26)]
    private static let ascender = [n(46, 92), n(75, 184), n(56, 228), n(32, 184), n(26, 96)]
    private static let comma = [n(8, 8), n(12, -8), n(-2, -36)]

    private static let glyphs: [Character: Glyph] = [
        "a": Glyph(line: bowl + [k(100, 98), n(95, 44), n(102, 8), n(118, 1), n(148, 30)], startsWithBowl: true),
        "b": Glyph(line: ascender + [n(28, 30), n(50, 0), n(80, 26), n(88, 66), k(74, 97), n(92, 82), n(120, 88)],
                   exitsHigh: true),
        "c": Glyph(line: [n(86, 80), n(64, 100), n(34, 82), n(20, 44), n(34, 8), n(64, 0), n(108, 30)],
                   startsWithBowl: true),
        "d": Glyph(line: bowl + [n(98, 104), k(103, 222), n(97, 100), n(96, 24), n(111, 0), n(146, 30)],
                   startsWithBowl: true),
        "e": Glyph(line: [n(46, 50), n(74, 80), n(54, 101), n(27, 78), n(21, 38), n(42, 3), n(70, 2), n(106, 30)],
                   dipAfterHighExit: n(14, 56)),
        "f": Glyph(line: [n(46, 92), n(77, 184), n(60, 228), n(38, 184), n(32, 50), n(27, -66), n(40, -106),
                          n(60, -68), n(54, -16), n(40, 4), n(66, 6), n(100, 30)]),
        "g": Glyph(line: bowl + [k(100, 98), n(94, 10), n(82, -76), n(54, -106), n(34, -82), n(80, -18), n(146, 30)],
                   startsWithBowl: true),
        "h": Glyph(line: ascender + [k(24, 0), n(46, 66), n(74, 99), n(90, 80), n(85, 24), n(99, 0), n(135, 30)]),
        "i": Glyph(line: [k(32, 98), n(26, 34), n(40, 1), n(76, 30)], marks: [[n(34, 146), n(35, 148)]]),
        "j": Glyph(line: [k(36, 98), n(30, 0), n(16, -78), n(-10, -106), n(-30, -82), n(16, -18), n(82, 30)],
                   marks: [[n(38, 146), n(39, 148)]]),
        "k": Glyph(line: ascender + [k(24, 0), n(46, 64), n(72, 97), n(86, 78), n(66, 53), k(36, 48), n(62, 36),
                                     n(80, 4), n(116, 30)]),
        "l": Glyph(line: ascender + [n(28, 30), n(46, 0), n(84, 30)]),
        "m": Glyph(line: [n(24, 92), n(38, 78), k(32, 0), n(54, 66), n(80, 99), n(94, 78), k(88, 0), n(110, 66),
                          n(136, 99), n(151, 80), n(146, 24), n(160, 0), n(196, 30)]),
        "n": Glyph(line: [n(24, 92), n(38, 78), k(32, 0), n(54, 66), n(82, 99), n(98, 80), n(93, 24), n(107, 0),
                          n(143, 30)]),
        "o": Glyph(line: [n(74, 99), n(40, 88), n(19, 44), n(29, 10), n(52, 0), n(82, 24), n(92, 66), k(74, 99),
                          n(94, 83), n(124, 88)], startsWithBowl: true, exitsHigh: true),
        "p": Glyph(line: [k(32, 98), n(26, 10), k(18, -106), n(30, 40), n(58, 94), n(86, 84), n(92, 44), n(70, 6),
                          k(38, 8), n(74, -2), n(116, 30)]),
        "q": Glyph(line: bowl + [k(100, 98), n(94, 0), n(88, -76), n(100, -106), n(114, -74), n(110, -16),
                                 n(142, 30)], startsWithBowl: true),
        "r": Glyph(line: [n(26, 84), k(32, 112), n(46, 88), n(70, 86), n(66, 34), n(80, 1), n(114, 30)]),
        "s": Glyph(line: [n(30, 66), k(48, 108), n(56, 70), n(72, 32), n(56, 0), k(20, 10), n(64, -2), n(106, 30)],
                   dipAfterHighExit: n(18, 78)),
        "t": Glyph(line: [n(34, 88), k(42, 172), n(34, 84), n(32, 22), n(47, 0), n(82, 30)],
                   marks: [[n(4, 116), n(74, 122)]]),
        "u": Glyph(line: [k(30, 98), n(24, 34), n(40, 1), n(68, 20), k(88, 98), n(82, 34), n(96, 1), n(132, 30)]),
        "v": Glyph(line: [n(24, 90), n(38, 74), n(50, 4), n(66, 8), n(90, 60), k(88, 98), n(104, 83), n(134, 88)],
                   exitsHigh: true),
        "w": Glyph(line: [k(30, 98), n(24, 34), n(40, 1), n(64, 20), k(80, 92), n(76, 30), n(92, 1), n(118, 22),
                          n(130, 62), k(128, 98), n(144, 83), n(174, 88)], exitsHigh: true),
        "x": Glyph(line: [n(24, 90), n(40, 76), n(56, 18), n(74, 1), n(108, 30)], marks: [[n(86, 98), n(14, 0)]]),
        "y": Glyph(line: [k(30, 98), n(24, 34), n(40, 1), n(68, 20), k(88, 98), n(80, 0), n(66, -78), n(40, -106),
                          n(20, -82), n(66, -18), n(132, 30)]),
        "z": Glyph(line: [n(26, 88), n(54, 96), n(62, 70), k(22, 16), n(54, 14), n(56, -50), n(34, -104), n(14, -80),
                          n(54, -18), n(118, 30)]),
    ]
}
