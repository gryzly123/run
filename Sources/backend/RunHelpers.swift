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
