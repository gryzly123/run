import Foundation

public enum RunPath {
    /// `/…`, `~` or `~/…` — input that should get path suggestions.
    public static func isPathLike(_ value: String) -> Bool {
        value.hasPrefix("/") || value == "~" || value.hasPrefix("~/")
    }

    /// `/…` or `~…` — input that may be opened as a file or directory.
    public static func isAbsolute(_ value: String) -> Bool {
        value.hasPrefix("/") || value.hasPrefix("~")
    }
}

extension Comparable {
    public func clamped(to range: ClosedRange<Self>) -> Self {
        min(max(self, range.lowerBound), range.upperBound)
    }
}
