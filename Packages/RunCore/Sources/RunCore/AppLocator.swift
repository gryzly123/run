import Foundation

public protocol AppLocator {
    func findApp(named name: String) -> URL?
}

/// Finds `.app` bundles by name in a fixed list of directories and all their subdirectories.
/// Each lookup walks the directories again; build an `AppIndex` to look up many names.
/// Shallower matches win, and app bundles themselves are never searched for nested apps.
/// Matching ignores case, spaces and the `.app` extension (`appstore` → `App Store.app`).
/// `nameMatching` decides whether apps match by file name, by the translated name Finder shows, or by either.
public struct DirectoryAppLocator: AppLocator {
    /// Searched in this order; a leading `~` stands for the home folder.
    public static let standardSearchPaths = ["/Applications", "/System/Applications", "~/Applications"]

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
        self.searchPaths = searchPaths.map(fileSystem.expandingTilde(in:))
        self.fileSystem = fileSystem
        self.nameMatching = nameMatching
        self.localizer = localizer
    }

    public func findApp(named name: String) -> URL? {
        buildIndex().findApp(named: name)
    }

    /// Walks the search paths once and records every app under each name it can be launched by.
    /// Where several apps share a name, the first found keeps it: earlier search paths first, then shallower
    /// folders, then alphabetical order.
    public func buildIndex() -> AppIndex {
        var urlsByName: [String: URL] = [:]
        for searchPath in searchPaths {
            for appPath in appPaths(under: searchPath) {
                let url = URL(fileURLWithPath: appPath)
                for name in names(ofAppAt: appPath) {
                    let key = Self.normalized(name)
                    if urlsByName[key] == nil {
                        urlsByName[key] = url
                    }
                }
            }
        }
        return AppIndex(urlsByName: urlsByName)
    }

    /// App bundles under `searchPath`, shallowest first and alphabetically within a folder; bundles aren't searched.
    private func appPaths(under searchPath: String) -> [String] {
        var appPaths: [String] = []
        var directoriesAtCurrentDepth = [searchPath]

        while !directoriesAtCurrentDepth.isEmpty {
            var directoriesAtNextDepth: [String] = []

            for directory in directoriesAtCurrentDepth {
                let entries = (fileSystem.contentsOfDirectory(atPath: directory, includingHidden: true) ?? [])
                    .sorted { $0.name < $1.name }

                for entry in entries {
                    let entryPath = "\(directory)/\(entry.name)"
                    if Self.hasAppExtension(entry.name) {
                        appPaths.append(entryPath)
                    } else if entry.isDirectory, !entry.name.hasPrefix(".") {
                        directoriesAtNextDepth.append(entryPath)
                    }
                }
            }

            directoriesAtCurrentDepth = directoriesAtNextDepth
        }

        return appPaths
    }

    private func names(ofAppAt path: String) -> [String] {
        let fileName = (path as NSString).lastPathComponent
        switch nameMatching {
        case .original:
            return [fileName]
        case .localized:
            return [localizer.localizedName(ofAppAt: path) ?? fileName]
        case .both:
            return [fileName] + [localizer.localizedName(ofAppAt: path)].compactMap { $0 }
        }
    }

    /// Whether `name` ends with `.app`, in any case.
    static func hasAppExtension(_ name: String) -> Bool {
        name.lowercased().hasSuffix(".app")
    }

    static func normalized(_ name: String) -> String {
        let stem = hasAppExtension(name) ? name.dropLast(".app".count) : Substring(name)
        return stem.lowercased().replacingOccurrences(of: " ", with: "")
    }
}

/// Apps by the names they can be launched by, collected once so that looking one up doesn't touch the disk.
public struct AppIndex: AppLocator {
    private let urlsByName: [String: URL]

    init(urlsByName: [String: URL]) {
        self.urlsByName = urlsByName
    }

    public func findApp(named name: String) -> URL? {
        urlsByName[DirectoryAppLocator.normalized(name)]
    }
}
