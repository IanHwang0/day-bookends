import XCTest
@testable import DayBookendsCore

final class SVGPathParserTests: XCTestCase {
    private func p(_ x: Double, _ y: Double) -> PathPoint { PathPoint(x: x, y: y) }

    func testAbsoluteMoveLineClose() throws {
        XCTAssertEqual(try SVGPathParser.parse("M10 20 L30 40 Z"), [.move(p(10, 20)), .line(p(30, 40)), .close])
    }

    func testRelativeCommands() throws {
        XCTAssertEqual(try SVGPathParser.parse("m10 20 l5 5 h10 v-3"), [
            .move(p(10, 20)), .line(p(15, 25)), .line(p(25, 25)), .line(p(25, 22)),
        ])
    }

    func testImplicitLineAfterMove() throws {
        XCTAssertEqual(try SVGPathParser.parse("M0 0 10 10 20 0"), [.move(p(0, 0)), .line(p(10, 10)), .line(p(20, 0))])
        XCTAssertEqual(try SVGPathParser.parse("m1 1 2 2"), [.move(p(1, 1)), .line(p(3, 3))])
    }

    func testRepeatedCurveCoordinates() throws {
        let result = try SVGPathParser.parse("M0 0 C1 1 2 2 3 3 4 4 5 5 6 6")
        XCTAssertEqual(result.count, 3)
        XCTAssertEqual(result.last, .cubic(control1: p(4, 4), control2: p(5, 5), to: p(6, 6)))
    }

    func testSmoothCubicReflectsControlPoint() throws {
        let result = try SVGPathParser.parse("M0 0 C10 0 20 10 20 20 S30 40 40 40")
        XCTAssertEqual(result[2], .cubic(control1: p(20, 30), control2: p(30, 40), to: p(40, 40)))
    }

    func testSmoothCubicWithoutPreviousUsesCurrentPoint() throws {
        let result = try SVGPathParser.parse("M5 5 S10 10 20 20")
        XCTAssertEqual(result[1], .cubic(control1: p(5, 5), control2: p(10, 10), to: p(20, 20)))
    }

    func testQuadAndSmoothQuad() throws {
        let result = try SVGPathParser.parse("M0 0 Q10 10 20 0 T40 0")
        XCTAssertEqual(result[1], .quad(control: p(10, 10), to: p(20, 0)))
        XCTAssertEqual(result[2], .quad(control: p(30, -10), to: p(40, 0)))
    }

    func testCompactNumbers() throws {
        XCTAssertEqual(try SVGPathParser.parse("M1.5.5L-1e1,2E-1"), [.move(p(1.5, 0.5)), .line(p(-10, 0.2))])
        XCTAssertEqual(try SVGPathParser.parse("M10-5"), [.move(p(10, -5))])
    }

    func testCloseReturnsToSubpathStart() throws {
        let result = try SVGPathParser.parse("M10 10 l10 0 z l0 10")
        XCTAssertEqual(result.last, .line(p(10, 20)))
    }

    func testErrors() {
        XCTAssertThrowsError(try SVGPathParser.parse("L10"))
        XCTAssertThrowsError(try SVGPathParser.parse("10 10"))
        XCTAssertThrowsError(try SVGPathParser.parse("M0 0 A5 5 0 0 1 10 10"))
        XCTAssertThrowsError(try SVGPathParser.parse("M0 0 Z 5 5"))
    }

    func testEmptyPath() throws {
        XCTAssertEqual(try SVGPathParser.parse("   "), [])
    }

    func testDocumentParsing() throws {
        let svg = """
        <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1000 300" data-placeholder="true">
          <path d="M0 0 L10 10"/>
          <path fill="none" d="M5 5 L6 6"/>
        </svg>
        """
        let document = try SVGDocument.parse(svg)
        XCTAssertTrue(document.isPlaceholder)
        XCTAssertEqual(document.viewBox, PathBox(minX: 0, minY: 0, width: 1000, height: 300))
        XCTAssertEqual(document.paths.count, 2)
        XCTAssertEqual(document.paths[1], [.move(p(5, 5)), .line(p(6, 6))])
    }

    func testRealDocumentIsNotPlaceholder() throws {
        let document = try SVGDocument.parse(#"<svg viewBox="0,0,10,10"><path d="M1 1 L2 2"/></svg>"#)
        XCTAssertFalse(document.isPlaceholder)
        XCTAssertEqual(document.viewBox?.width, 10)
    }

    func testBoundingBoxIncludesControlPoints() throws {
        let commands = try SVGPathParser.parse("M0 0 C-10 50 110 50 100 0")
        XCTAssertEqual(PathGeometry.boundingBox(of: commands), PathBox(minX: -10, minY: 0, width: 120, height: 50))
        XCTAssertNil(PathGeometry.boundingBox(of: []))
    }
}
