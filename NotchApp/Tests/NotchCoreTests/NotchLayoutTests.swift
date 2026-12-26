import CoreGraphics
import Testing
@testable import NotchCore

@Suite struct NotchLayoutTests {
    /// Measured on the owner's MacBook.
    let macBook = ScreenShape(frame: CGRect(x: 0, y: 0, width: 1710, height: 1112),
                              topInset: 38, leftWidth: 751, rightWidth: 750)
    let external = ScreenShape(frame: CGRect(x: -1920, y: 200, width: 1920, height: 1080))

    @Test func findsTheHousing() {
        let layout = NotchLayout(screen: macBook)
        #expect(layout.hasNotch)
        #expect(layout.housing == CGRect(x: 751, y: 1074, width: 209, height: 38))
    }

    @Test func housingFollowsAScreenThatIsNotAtTheOrigin() {
        var moved = macBook
        moved.frame.origin = CGPoint(x: 1920, y: -300)
        #expect(NotchLayout(screen: moved).housing == CGRect(x: 2671, y: 774, width: 209, height: 38))
    }

    @Test func pillWithoutANotch() {
        let layout = NotchLayout(screen: external)
        #expect(!layout.hasNotch)
        #expect(layout.housing.midX == -960)
        #expect(layout.housing.maxY == 1280)
    }

    @Test func missingSideAreasMeanNoNotch() {
        #expect(!NotchLayout(screen: ScreenShape(frame: macBook.frame, topInset: 38)).hasNotch)
        #expect(!NotchLayout(screen: ScreenShape(frame: macBook.frame, topInset: 38, leftWidth: 855, rightWidth: 855)).hasNotch)
    }

    @Test func stagesNestAndStayOnScreen() {
        let tiny = ScreenShape(frame: CGRect(x: 0, y: 0, width: 300, height: 80))
        for screen in [macBook, external, tiny] {
            let layout = NotchLayout(screen: screen)
            let frames = NotchStage.allCases.map(layout.frame(for:))
            for (small, big) in zip(frames, frames.dropFirst()) { #expect(big.contains(small)) }
            for frame in frames {
                #expect(screen.frame.contains(frame))
                #expect(frame.maxY == screen.frame.maxY)
                #expect(frame.midX == layout.housing.midX)
                #expect(frame.minX == frame.minX.rounded())
            }
        }
    }
}
