import CoreGraphics
import Testing
@testable import DayBookends

@MainActor
struct FoldGlowTests {
    /// Opacity down one column, from the fold's edge outwards.
    private func fade(crest: [CGPoint]) throws -> [Double] {
        let size = CGSize(width: 1440, height: 900)
        let image = try #require(FoldGlow.image(crest: crest, size: size, strength: 0.03))
        var pixels = [Float](repeating: 0, count: image.width * image.height * 4)
        let context = try #require(CGContext(
            data: &pixels, width: image.width, height: image.height, bitsPerComponent: 32,
            bytesPerRow: image.width * 16, space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.floatComponents.rawValue
                | CGBitmapInfo.byteOrder32Little.rawValue))
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        let column = (0..<image.height).map { Double(pixels[($0 * image.width + image.width / 2) * 4 + 3]) }
        let edge = try #require(column.indices.max { column[$0] < column[$1] })
        return Array(column[edge...])
    }

    @Test func fadesWithoutVisibleSteps() throws {
        for crest in LightFold.crests {
            let fade = try fade(crest: crest)
            #expect(fade[0] > 0.4)
            let drops = zip(fade.dropFirst(4), fade.dropFirst(5)).map { $0 - $1 }
            #expect(drops.allSatisfy { $0 > -0.001 })
            // A stripe is a flat stretch followed by a jump, so neighbouring drops differ.
            let unevenness = zip(drops, drops.dropFirst()).map { abs($0 - $1) }.max() ?? 1
            #expect(unevenness < 0.008)
        }
    }

    @Test func pictureIsLargerThanTheDrift() {
        for index in LightFold.crests.indices {
            for t in stride(from: 0.0, to: 120, by: 0.5) {
                let offset = AnimatedBackground.foldOffset(index, at: t)
                #expect(abs(offset.width) < FoldGlow.margin && abs(offset.height) < FoldGlow.margin)
            }
        }
    }

    @Test func emptySizeGivesNoPicture() {
        #expect(FoldGlow.image(crest: LightFold.crests[0], size: .zero, strength: 0.03) == nil)
    }
}
