import CoreGraphics
import Testing
@testable import RunCore

@Suite struct WindowPlacementTests {
    private let windowSize = CGSize(width: 400, height: 160)
    /// A screen whose usable area doesn't start at the origin, as on a secondary display or above the Dock.
    private let screen = CGRect(x: 1000, y: 80, width: 1600, height: 900)

    @Test func windowsSitsInTheBottomLeftCornerWithPadding() {
        let origin = WindowPlacementMode.windows.origin(forWindowSize: windowSize, in: screen)
        #expect(origin == CGPoint(x: 1000 + WindowPlacementMode.cornerPadding, y: 80 + WindowPlacementMode.cornerPadding))
    }

    @Test func windowsStaysOnAScreenBarelyBiggerThanTheWindow() {
        let tightScreen = CGRect(x: 0, y: 0, width: 404, height: 164)
        #expect(WindowPlacementMode.windows.origin(forWindowSize: windowSize, in: tightScreen) == CGPoint(x: 2, y: 2))
    }

    @Test func centerIsTheExactMiddle() {
        let origin = WindowPlacementMode.center.origin(forWindowSize: windowSize, in: screen)
        #expect(origin == CGPoint(x: 1000 + 600, y: 80 + 370))
    }

    @Test func spotlightIsCenteredHorizontallyAndAboveTheMiddle() {
        let spotlight = WindowPlacementMode.spotlight.origin(forWindowSize: windowSize, in: screen)
        let center = WindowPlacementMode.center.origin(forWindowSize: windowSize, in: screen)
        #expect(spotlight.x == center.x)
        #expect(spotlight.y > center.y)
        #expect(spotlight.y + windowSize.height < screen.maxY)
    }

    @Test func lastWithoutSavedPositionFallsBackToSpotlight() {
        #expect(WindowPlacementMode.last.origin(forWindowSize: windowSize, in: screen)
            == WindowPlacementMode.spotlight.origin(forWindowSize: windowSize, in: screen))
    }

    @Test func lastPutsTheWindowBackWhereItWasOnTheSameScreen() {
        let frame = CGRect(origin: CGPoint(x: 1234, y: 567), size: windowSize)
        let saved = RelativeWindowPosition(of: frame, in: screen)
        #expect(WindowPlacementMode.last.origin(forWindowSize: windowSize, in: screen, restoring: saved) == frame.origin)
    }

    @Test func centeredWindowIsSavedAsFiftyPercent() {
        let origin = WindowPlacementMode.center.origin(forWindowSize: windowSize, in: screen)
        let saved = RelativeWindowPosition(of: CGRect(origin: origin, size: windowSize), in: screen)
        #expect(saved == RelativeWindowPosition(x: 0.5, y: 0.5))
    }

    @Test func lastKeepsTheRelativePositionOnAScreenOfAnotherSize() {
        // Flush with the top right corner of a large screen…
        let largeScreen = CGRect(x: 0, y: 0, width: 2560, height: 1440)
        let frame = CGRect(origin: CGPoint(x: 2560 - 400, y: 1440 - 160), size: windowSize)
        let saved = RelativeWindowPosition(of: frame, in: largeScreen)
        #expect(saved == RelativeWindowPosition(x: 1, y: 1))

        // …stays flush with the top right corner of a smaller one beside it.
        let smallScreen = CGRect(x: -1280, y: 200, width: 1280, height: 800)
        let origin = WindowPlacementMode.last.origin(forWindowSize: windowSize, in: smallScreen, restoring: saved)
        #expect(origin == CGPoint(x: -400, y: 1000 - 160))
    }

    @Test func windowPartlyOffScreenIsSavedAsTouchingTheEdge() {
        let frame = CGRect(origin: CGPoint(x: 500, y: 5000), size: windowSize)
        #expect(RelativeWindowPosition(of: frame, in: screen) == RelativeWindowPosition(x: 0, y: 1))
    }

    @Test func windowWiderThanTheScreenIsSavedAsCentered() {
        let narrowScreen = CGRect(x: 0, y: 0, width: 300, height: 900)
        let frame = CGRect(origin: .zero, size: windowSize)
        #expect(RelativeWindowPosition(of: frame, in: narrowScreen).x == 0.5)
    }

    @Test func positionIsClampedToTheScreen() {
        #expect(RelativeWindowPosition(x: -1, y: 7) == RelativeWindowPosition(x: 0, y: 1))
        #expect(RelativeWindowPosition(x: .nan, y: 0.25) == RelativeWindowPosition(x: 0, y: 0.25))
    }
}
