import Foundation

public enum RunPath {
    public static func isAbsoluteOrHomePath(_ value: String) -> Bool {
        value.hasPrefix("/") || value == "~" || value.hasPrefix("~/")
    }

    public static func startsWithSlashOrTilde(_ value: String) -> Bool {
        value.hasPrefix("/") || value.hasPrefix("~")
    }
}

extension Comparable {
    public func clamped(to range: ClosedRange<Self>) -> Self {
        min(max(self, range.lowerBound), range.upperBound)
    }
}
