import Foundation

public protocol AppLocator {
    func findApp(named name: String) -> URL?
}

/// Finds `.app` bundles by name in a fixed list of directories.
/// Matching ignores case, spaces and the `.app` extension (`appstore` → `App Store.app`).
public struct DirectoryAppLocator: AppLocator {
    public static let standardSearchPaths: [String] = [
        "/Applications",
        "/Applications/Utilities",
        "/System/Applications",
        "/System/Applications/Utilities",
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Applications").path,
    ]

    private let searchPaths: [String]
    private let fileSystem: FileSystem

    public init(searchPaths: [String] = Self.standardSearchPaths, fileSystem: FileSystem = LocalFileSystem()) {
        self.searchPaths = searchPaths
        self.fileSystem = fileSystem
    }

    public func findApp(named name: String) -> URL? {
        let wanted = Self.normalized(name)

        for searchPath in searchPaths {
            guard let contents = fileSystem.contentsOfDirectory(atPath: searchPath, includingHidden: true) else { continue }
            for item in contents where item.name.lowercased().hasSuffix(".app") {
                if Self.normalized(item.name) == wanted {
                    return URL(fileURLWithPath: "\(searchPath)/\(item.name)")
                }
            }
        }

        return nil
    }

    static func normalized(_ name: String) -> String {
        var lowercased = name.lowercased()
        if lowercased.hasSuffix(".app") {
            lowercased.removeLast(".app".count)
        }
        return lowercased.replacingOccurrences(of: " ", with: "")
    }
}
