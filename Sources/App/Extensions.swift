import AppKit

extension NSAppearance {
    func resolvedCGColor(_ color: NSColor) -> CGColor {
        var resolvedColor = color.cgColor
        performAsCurrentDrawingAppearance {
            resolvedColor = color.cgColor
        }
        return resolvedColor
    }
}

extension Comparable {
    func clamped(to range: ClosedRange<Self>) -> Self {
        min(max(self, range.lowerBound), range.upperBound)
    }
}
