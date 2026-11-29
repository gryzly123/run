import Foundation

public protocol AppLocator {
    func findApp(named name: String) -> URL?
}

/// Finds `.app` bundles by name in a fixed list of directories and all their subdirectories.
/// Shallower matches win, and app bundles themselves are never searched for nested apps.
/// Matching ignores case, spaces and the `.app` extension (`appstore` → `App Store.app`).
/// `nameMatching` decides whether apps match by file name, by the translated name Finder shows, or by either.
public struct DirectoryAppLocator: AppLocator {
    public static let standardSearchPaths: [String] = [
        "/Applications",
        "/System/Applications",
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Applications").path,
    ]

    private let searchPaths: [String]
    private let fileSystem: FileSystem
    private let nameMatching: AppNameMatching
    private let localizer: AppNameLocalizer

    public init(
        searchPaths: [String] = Self.standardSearchPaths,
        fileSystem: FileSystem = LocalFileSystem(),
        nameMatching: AppNameMatching = .original,
        localizer: AppNameLocalizer = BundleAppNameLocalizer.shared
    ) {
        self.searchPaths = searchPaths
        self.fileSystem = fileSystem
        self.nameMatching = nameMatching
        self.localizer = localizer
    }

    public func findApp(named name: String) -> URL? {
        let wanted = Self.normalized(name)

        for searchPath in searchPaths {
            if let appURL = findApp(normalizedName: wanted, under: searchPath) {
                return appURL
            }
        }

        return nil
    }

    private func findApp(normalizedName: String, under searchPath: String) -> URL? {
        var directoriesAtCurrentDepth = [searchPath]

        while !directoriesAtCurrentDepth.isEmpty {
            var directoriesAtNextDepth: [String] = []

            for directory in directoriesAtCurrentDepth {
                let entries = (fileSystem.contentsOfDirectory(atPath: directory, includingHidden: true) ?? [])
                    .sorted { $0.name < $1.name }

                for entry in entries {
                    let entryPath = "\(directory)/\(entry.name)"
                    if Self.isAppBundle(entry.name) {
                        if matches(appNamed: entry.name, at: entryPath, normalizedName: normalizedName) {
                            return URL(fileURLWithPath: entryPath)
                        }
                    } else if entry.isDirectory, !entry.name.hasPrefix(".") {
                        directoriesAtNextDepth.append(entryPath)
                    }
                }
            }

            directoriesAtCurrentDepth = directoriesAtNextDepth
        }

        return nil
    }

    private func matches(appNamed fileName: String, at path: String, normalizedName: String) -> Bool {
        switch nameMatching {
        case .original:
            return Self.normalized(fileName) == normalizedName
        case .localized:
            return Self.normalized(localizer.localizedName(ofAppAt: path) ?? fileName) == normalizedName
        case .both:
            return Self.normalized(fileName) == normalizedName
                || localizer.localizedName(ofAppAt: path).map(Self.normalized) == normalizedName
        }
    }

    private static func isAppBundle(_ name: String) -> Bool {
        name.lowercased().hasSuffix(".app")
    }

    static func normalized(_ name: String) -> String {
        var lowercased = name.lowercased()
        if lowercased.hasSuffix(".app") {
            lowercased.removeLast(".app".count)
        }
        return lowercased.replacingOccurrences(of: " ", with: "")
    }
}
