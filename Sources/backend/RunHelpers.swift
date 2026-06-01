import AppKit

enum RunPath {
    static func isPathLike(_ value: String) -> Bool {
        value.hasPrefix("/") || value == "~" || value.hasPrefix("~/")
    }

    static func isAbsolute(_ value: String) -> Bool {
        value.hasPrefix("/") || value.hasPrefix("~")
    }

    static func isDirectory(_ path: String) -> Bool {
        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: path.expandingTildeInPath, isDirectory: &isDir) else { return false }
        return isDir.boolValue
    }

    static func isDirectory(_ url: URL) -> Bool {
        (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
    }
}

extension Comparable {
    func clamped(to range: ClosedRange<Self>) -> Self {
        min(max(self, range.lowerBound), range.upperBound)
    }
}

extension String {
    var expandingTildeInPath: String {
        (self as NSString).expandingTildeInPath
    }
}

extension NSAppearance {
    func resolvedCGColor(_ color: NSColor) -> CGColor {
        var resolvedColor = color.cgColor
        performAsCurrentDrawingAppearance {
            resolvedColor = color.cgColor
        }
        return resolvedColor
    }
}
