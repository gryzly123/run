import CoreGraphics

/// Where the Run window appears on screen when it is shown.
public enum WindowPlacementMode: String, CaseIterable, Codable, Sendable {
    /// Bottom left corner, like the classic Windows Run dialog.
    case windows
    /// Centered horizontally, a little above the middle.
    case spotlight
    /// The exact middle of the screen.
    case center
    /// Where the window was when it was last closed.
    case last

    /// Gap between the window and the screen edges in `windows` placement.
    public static let cornerPadding: CGFloat = 96

    /// The window's origin on a screen whose usable area is `visibleFrame`.
    /// `restoring` is the position saved for `last`; without one, `last` falls back to `spotlight`.
    public func origin(
        forWindowSize size: CGSize,
        in visibleFrame: CGRect,
        restoring saved: RelativeWindowPosition? = nil
    ) -> CGPoint {
        switch self {
        case .windows:
            let padding = min(Self.cornerPadding, max(0, (visibleFrame.width - size.width) / 2), max(0, (visibleFrame.height - size.height) / 2))
            return CGPoint(x: visibleFrame.minX + padding, y: visibleFrame.minY + padding)
        case .spotlight:
            return RelativeWindowPosition.spotlight.origin(forWindowSize: size, in: visibleFrame)
        case .center:
            return RelativeWindowPosition.center.origin(forWindowSize: size, in: visibleFrame)
        case .last:
            return (saved ?? .spotlight).origin(forWindowSize: size, in: visibleFrame)
        }
    }
}

/// A window position stored as fractions of the room the window has to move on a screen, so that it maps onto
/// screens of any size: 0 is flush with the left or bottom edge, 1 with the right or top edge, 0.5 is centered.
public struct RelativeWindowPosition: Codable, Equatable, Sendable {
    public var x: Double
    public var y: Double

    public init(x: Double, y: Double) {
        self.x = x.clamped(to: 0...1)
        self.y = y.clamped(to: 0...1)
    }

    public static let center = RelativeWindowPosition(x: 0.5, y: 0.5)
    /// Centered horizontally and a little above the middle, close to where Spotlight opens.
    public static let spotlight = RelativeWindowPosition(x: 0.5, y: 0.72)

    /// The position of a window occupying `frame` on a screen whose usable area is `visibleFrame`.
    /// A window partly off screen is clamped to the nearest edge.
    public init(of frame: CGRect, in visibleFrame: CGRect) {
        self.init(
            x: Self.fraction(frame.minX - visibleFrame.minX, of: visibleFrame.width - frame.width),
            y: Self.fraction(frame.minY - visibleFrame.minY, of: visibleFrame.height - frame.height)
        )
    }

    public func origin(forWindowSize size: CGSize, in visibleFrame: CGRect) -> CGPoint {
        CGPoint(
            x: (visibleFrame.minX + CGFloat(x) * max(0, visibleFrame.width - size.width)).rounded(),
            y: (visibleFrame.minY + CGFloat(y) * max(0, visibleFrame.height - size.height)).rounded()
        )
    }

    private static func fraction(_ offset: CGFloat, of room: CGFloat) -> Double {
        room > 0 ? Double(offset / room) : 0.5
    }
}

private extension Double {
    func clamped(to range: ClosedRange<Double>) -> Double {
        isNaN ? range.lowerBound : Swift.min(Swift.max(self, range.lowerBound), range.upperBound)
    }
}
