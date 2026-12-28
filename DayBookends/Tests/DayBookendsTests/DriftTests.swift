import AppKit
import Testing
@testable import DayBookends

/// The background's motion is handed to Core Animation as loops.
@MainActor
struct DriftTests {
    @Test func foldLoopsHaveNoSeamAndFollowTheDrift() {
        let start = 1234.5, periods = AnimatedBackground.foldPeriods
        for index in LightFold.crests.indices {
            let place = { (t: Double) in AnimatedBackground.foldOffset(index, at: t).width }
            let travel = DriftingLayersView.travel(period: periods.across, from: start, place)
            #expect(abs(travel[0] - travel[travel.count - 1]) < 0.001)
            // Half way between two steps is where a straight line is furthest off.
            let step = periods.across / Double(travel.count - 1)
            for i in 0..<(travel.count - 1) {
                let drawn = (travel[i] + travel[i + 1]) / 2 + place(start)
                #expect(abs(drawn - place(step * (Double(i) + 0.5))) < 0.02)
            }
            let height = { (t: Double) in AnimatedBackground.foldOffset(index, at: t).height }
            #expect(abs(height(0) - height(periods.down)) < 0.001)
        }
    }

    /// Noise in a sky picture shows as blotches once it is stretched over the screen.
    @Test func skyPicturesHaveNoNoise() throws {
        for style in [BookendStyle.morning, .night] {
            let image = try #require(SkyPictures.picture(style: style, at: 0))
            let width = image.width, height = image.height
            var pixels = [Float](repeating: 0, count: width * height * 4)
            let context = try #require(CGContext(
                data: &pixels, width: width, height: height, bitsPerComponent: 32, bytesPerRow: width * 16,
                space: CGColorSpace(name: CGColorSpace.sRGB)!,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.floatComponents.rawValue
                    | CGBitmapInfo.byteOrder32Little.rawValue))
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            var worst: Float = 0, brightest: Float = 0
            for y in 0..<height {
                for x in 1..<(width - 1) {
                    for channel in 0..<3 {
                        let i = (y * width + x) * 4 + channel
                        worst = max(worst, abs(pixels[i] - (pixels[i - 4] + pixels[i + 4]) / 2))
                        brightest = max(brightest, pixels[i])
                    }
                }
            }
            #expect(brightest > 0.1)
            #expect(worst < 1.0 / 255)
        }
    }

    @Test func skyRoundIsCompleteAndClosed() throws {
        for style in [BookendStyle.morning, .night] {
            let pictures = SkyPictures.round(style: style)
            #expect(pictures.count == SkyPictures.count + 1)
            #expect(pictures.first === pictures.last)
        }
        if #available(macOS 15.0, *) {
            for (a, b) in zip(AnimatedBackground.meshPoints(at: 0), AnimatedBackground.meshPoints(at: AnimatedBackground.skyPeriod)) {
                #expect(abs(a.x - b.x) < 0.0001 && abs(a.y - b.y) < 0.0001)
            }
        }
    }
}
