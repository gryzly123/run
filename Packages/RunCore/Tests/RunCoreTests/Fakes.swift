import Foundation
@testable import RunCore

/// In-memory filesystem built from a list of absolute paths, where directories end with `/`.
struct FakeFileSystem: FileSystem {
    var home = "/Users/test"
    var existingPaths: Set<String> = []

    init(home: String = "/Users/test", _ existingPaths: [String] = []) {
        self.home = home
        self.existingPaths = Set(existingPaths)
    }

    func expandingTilde(in path: String) -> String {
        if path == "~" { return home }
        if path.hasPrefix("~/") { return home + path.dropFirst() }
        return path
    }

    func fileExists(atPath path: String) -> Bool {
        existingPaths.contains(path) || existingPaths.contains(directoryKey(path))
    }

    func isDirectory(atPath path: String) -> Bool {
        existingPaths.contains(directoryKey(path))
    }

    func contentsOfDirectory(atPath path: String, includingHidden: Bool) -> [DirectoryEntry]? {
        let prefix = directoryKey(path)
        guard existingPaths.contains(prefix) || path == "/" else { return nil }

        var seen = Set<String>()
        return existingPaths.compactMap { candidate -> DirectoryEntry? in
            guard candidate.hasPrefix(prefix), candidate != prefix else { return nil }
            let rest = candidate.dropFirst(prefix.count)
            let components = rest.split(separator: "/", omittingEmptySubsequences: true)
            guard components.count == 1, let name = components.first.map(String.init) else { return nil }
            guard includingHidden || !name.hasPrefix(".") else { return nil }
            guard seen.insert(name).inserted else { return nil }
            return DirectoryEntry(name: name, isDirectory: rest.hasSuffix("/"))
        }
    }

    private func directoryKey(_ path: String) -> String {
        path.hasSuffix("/") ? path : path + "/"
    }
}

struct FakeAppLocator: AppLocator {
    var apps: [String: URL] = [:]

    func findApp(named name: String) -> URL? {
        apps[DirectoryAppLocator.normalized(name)]
    }
}

struct FakeAppNameLocalizer: AppNameLocalizer {
    var names: [String: String] = [:]

    func localizedName(ofAppAt path: String) -> String? {
        names[path]
    }
}
