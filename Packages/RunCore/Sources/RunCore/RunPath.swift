import Foundation

public enum RunPath {
    public static func isAbsoluteOrHomePath(_ value: String) -> Bool {
        value.hasPrefix("/") || value == "~" || value.hasPrefix("~/")
    }
}
