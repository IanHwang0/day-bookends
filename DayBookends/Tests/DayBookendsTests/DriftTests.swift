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

    @Test func skyRoundIsCompleteAndClosed() throws {
        for style in [BookendStyle.morning, .night] {
            let pictures = SkyPictures.round(style: style)
            #expect(pictures.count == SkyPictures.count + 1)
            #expect(pictures.first === pictures.last)
            // Eight bits would be dithered, and the dither shows once stretched.
            #expect(pictures.allSatisfy { $0.bitsPerComponent == 16 })
        }
        if #available(macOS 15.0, *) {
            for (a, b) in zip(AnimatedBackground.meshPoints(at: 0), AnimatedBackground.meshPoints(at: AnimatedBackground.skyPeriod)) {
                #expect(abs(a.x - b.x) < 0.0001 && abs(a.y - b.y) < 0.0001)
            }
        }
    }
}
