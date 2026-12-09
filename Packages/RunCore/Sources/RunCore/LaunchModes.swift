/// What typed input may open. Each mode can be turned off in the settings.
public struct LaunchModes: OptionSet, Codable, Hashable, Sendable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    /// Apps found by name in the application folders.
    public static let apps = LaunchModes(rawValue: 1 << 0)
    /// Absolute or home paths to files.
    public static let files = LaunchModes(rawValue: 1 << 1)
    /// Absolute or home paths to folders.
    public static let directories = LaunchModes(rawValue: 1 << 2)
    /// Web addresses.
    public static let urls = LaunchModes(rawValue: 1 << 3)
    /// A path followed by `@appname`, opened with that app.
    public static let openWithSpecifiedApp = LaunchModes(rawValue: 1 << 4)

    public static let all: LaunchModes = [.apps, .files, .directories, .urls, .openWithSpecifiedApp]

    /// Whether a path to a folder (`isDirectory`) or a file may be opened.
    public func allowsPath(isDirectory: Bool) -> Bool {
        contains(isDirectory ? .directories : .files)
    }

    /// Whether any path may be opened.
    public var allowsPaths: Bool {
        !isDisjoint(with: [.files, .directories])
    }

    /// `@appname` opens a path with an app found the way App mode finds it, so it needs both.
    public var allowsOpeningWithSpecifiedApp: Bool {
        contains([.openWithSpecifiedApp, .apps]) && allowsPaths
    }
}
