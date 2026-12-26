import Foundation

// A small SVG path reader for the handwritten lettering files.
// It understands the commands a pen or a font tool exports for single strokes:
// M L H V C S Q T Z, upper case (absolute) and lower case (relative).
// Arcs (A) are not supported on purpose: stroke lettering doesn't need them,
// and an unsupported command is reported instead of drawn wrong.

public struct PathPoint: Equatable, Sendable {
    public var x: Double
    public var y: Double
    public init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }
}

public enum PathCommand: Equatable, Sendable {
    case move(PathPoint)
    case line(PathPoint)
    case quad(control: PathPoint, to: PathPoint)
    case cubic(control1: PathPoint, control2: PathPoint, to: PathPoint)
    case close
}

public struct PathBox: Equatable, Sendable {
    public var minX: Double
    public var minY: Double
    public var width: Double
    public var height: Double
    public init(minX: Double, minY: Double, width: Double, height: Double) {
        self.minX = minX
        self.minY = minY
        self.width = width
        self.height = height
    }
}

public enum SVGPathParser {
    public enum ParseError: Error, Equatable {
        case unexpectedToken(String)
        case missingNumber(after: Character)
    }

    public static func parse(_ d: String) throws -> [PathCommand] {
        var scanner = PathScanner(Array(d))
        var result: [PathCommand] = []
        var current = PathPoint(x: 0, y: 0)
        var subpathStart = current
        var lastCubicControl: PathPoint?
        var lastQuadControl: PathPoint?
        var command: Character?

        func number(_ cmd: Character) throws -> Double {
            guard let n = scanner.number() else { throw ParseError.missingNumber(after: cmd) }
            return n
        }

        while !scanner.isAtEnd {
            if let letter = scanner.commandLetter() {
                command = letter
            } else if command == nil || command == "Z" || command == "z" {
                throw ParseError.unexpectedToken(scanner.preview)
            }
            guard let cmd = command else { break }

            let relative = cmd.isLowercase
            let base = current
            func point(_ x: Double, _ y: Double) -> PathPoint {
                relative ? PathPoint(x: base.x + x, y: base.y + y) : PathPoint(x: x, y: y)
            }
            func reflect(_ control: PathPoint?) -> PathPoint {
                guard let control else { return base }
                return PathPoint(x: 2 * base.x - control.x, y: 2 * base.y - control.y)
            }

            let previousCubic = lastCubicControl
            let previousQuad = lastQuadControl
            lastCubicControl = nil
            lastQuadControl = nil

            switch cmd {
            case "M", "m":
                let p = try point(number(cmd), number(cmd))
                result.append(.move(p))
                current = p
                subpathStart = p
                // Extra coordinate pairs after a move are line-tos.
                command = relative ? "l" : "L"
            case "L", "l":
                let p = try point(number(cmd), number(cmd))
                result.append(.line(p))
                current = p
            case "H", "h":
                let x = try number(cmd)
                let p = PathPoint(x: relative ? base.x + x : x, y: base.y)
                result.append(.line(p))
                current = p
            case "V", "v":
                let y = try number(cmd)
                let p = PathPoint(x: base.x, y: relative ? base.y + y : y)
                result.append(.line(p))
                current = p
            case "C", "c":
                let c1 = try point(number(cmd), number(cmd))
                let c2 = try point(number(cmd), number(cmd))
                let p = try point(number(cmd), number(cmd))
                result.append(.cubic(control1: c1, control2: c2, to: p))
                lastCubicControl = c2
                current = p
            case "S", "s":
                let c1 = reflect(previousCubic)
                let c2 = try point(number(cmd), number(cmd))
                let p = try point(number(cmd), number(cmd))
                result.append(.cubic(control1: c1, control2: c2, to: p))
                lastCubicControl = c2
                current = p
            case "Q", "q":
                let c = try point(number(cmd), number(cmd))
                let p = try point(number(cmd), number(cmd))
                result.append(.quad(control: c, to: p))
                lastQuadControl = c
                current = p
            case "T", "t":
                let c = reflect(previousQuad)
                let p = try point(number(cmd), number(cmd))
                result.append(.quad(control: c, to: p))
                lastQuadControl = c
                current = p
            case "Z", "z":
                result.append(.close)
                current = subpathStart
            default:
                throw ParseError.unexpectedToken(String(cmd))
            }
        }
        return result
    }
}

/// Reads numbers and command letters out of path data such as "M10-5.5.5 1e2".
struct PathScanner {
    let chars: [Character]
    var index = 0

    init(_ chars: [Character]) {
        self.chars = chars
    }

    mutating func skipSeparators() {
        while index < chars.count {
            let c = chars[index]
            if c == " " || c == "," || c == "\t" || c.isNewline {
                index += 1
            } else {
                break
            }
        }
    }

    var isAtEnd: Bool {
        mutating get {
            skipSeparators()
            return index >= chars.count
        }
    }

    var preview: String {
        String(chars[index..<min(index + 12, chars.count)])
    }

    mutating func commandLetter() -> Character? {
        skipSeparators()
        guard index < chars.count else { return nil }
        let c = chars[index]
        guard c.isLetter, c != "e", c != "E" else { return nil }
        index += 1
        return c
    }

    mutating func number() -> Double? {
        skipSeparators()
        let start = index
        if index < chars.count, chars[index] == "+" || chars[index] == "-" {
            index += 1
        }
        var sawDigit = false
        var sawDot = false
        while index < chars.count {
            let c = chars[index]
            if c.isASCII, c.isNumber {
                sawDigit = true
                index += 1
            } else if c == ".", !sawDot {
                sawDot = true
                index += 1
            } else {
                break
            }
        }
        if sawDigit, index < chars.count, chars[index] == "e" || chars[index] == "E" {
            var probe = index + 1
            if probe < chars.count, chars[probe] == "+" || chars[probe] == "-" {
                probe += 1
            }
            if probe < chars.count, chars[probe].isASCII, chars[probe].isNumber {
                index = probe
                while index < chars.count, chars[index].isASCII, chars[index].isNumber {
                    index += 1
                }
            }
        }
        guard sawDigit else {
            index = start
            return nil
        }
        return Double(String(chars[start..<index]))
    }
}

/// The parts of an SVG file the lettering needs.
public struct SVGDocument: Equatable, Sendable {
    public var viewBox: PathBox?
    public var paths: [[PathCommand]]
    /// Files marked `data-placeholder="true"` are stand-ins. The app draws the
    /// words with a script font instead until real handwriting replaces them.
    public var isPlaceholder: Bool

    public static func parse(_ source: String) throws -> SVGDocument {
        // The shipped files explain themselves in a comment that mentions both
        // `d="..."` and `data-placeholder="true"`. Only real markup counts.
        let svg = source.replacingOccurrences(
            of: "<!--[\\s\\S]*?-->", with: "", options: .regularExpression)
        let isPlaceholder = svg.contains("data-placeholder=\"true\"")
        var viewBox: PathBox?
        if let raw = firstMatch(in: svg, pattern: #"viewBox\s*=\s*"([^"]*)""#) {
            let numbers = raw
                .split(whereSeparator: { $0 == " " || $0 == "," })
                .compactMap { Double($0) }
            if numbers.count == 4 {
                viewBox = PathBox(minX: numbers[0], minY: numbers[1], width: numbers[2], height: numbers[3])
            }
        }
        let paths = try allMatches(in: svg, pattern: #"\sd\s*=\s*"([^"]*)""#).map(SVGPathParser.parse)
        return SVGDocument(viewBox: viewBox, paths: paths, isPlaceholder: isPlaceholder)
    }

    private static func firstMatch(in text: String, pattern: String) -> String? {
        allMatches(in: text, pattern: pattern).first
    }

    private static func allMatches(in text: String, pattern: String) -> [String] {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        return regex.matches(in: text, range: range).compactMap { match in
            guard match.numberOfRanges > 1, let r = Range(match.range(at: 1), in: text) else { return nil }
            return String(text[r])
        }
    }
}

public enum PathGeometry {
    /// The box around every point, control points included.
    public static func boundingBox(of commands: [PathCommand]) -> PathBox? {
        var points: [PathPoint] = []
        for command in commands {
            switch command {
            case .move(let p), .line(let p):
                points.append(p)
            case .quad(let c, let p):
                points.append(contentsOf: [c, p])
            case .cubic(let c1, let c2, let p):
                points.append(contentsOf: [c1, c2, p])
            case .close:
                break
            }
        }
        guard let first = points.first else { return nil }
        var minX = first.x, maxX = first.x, minY = first.y, maxY = first.y
        for p in points.dropFirst() {
            minX = min(minX, p.x)
            maxX = max(maxX, p.x)
            minY = min(minY, p.y)
            maxY = max(maxY, p.y)
        }
        return PathBox(minX: minX, minY: minY, width: maxX - minX, height: maxY - minY)
    }
}
