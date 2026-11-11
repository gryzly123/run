import Foundation

/// A single item found when listing a directory.
public struct DirectoryEntry: Equatable {
    public let name: String
    public let isDirectory: Bool

    public init(name: String, isDirectory: Bool) {
        self.name = name
        self.isDirectory = isDirectory
    }
}

/// The filesystem operations RunCore needs, abstracted so they can be faked in tests.
///
/// Methods other than `expandingTilde(in:)` expect already-expanded, absolute paths.
public protocol FileSystem {
    func expandingTilde(in path: String) -> String
    func fileExists(atPath path: String) -> Bool
    func isDirectory(atPath path: String) -> Bool
    /// Lists a directory, or returns `nil` when it can't be read.
    func contentsOfDirectory(atPath path: String, includingHidden: Bool) -> [DirectoryEntry]?
}

/// `FileSystem` backed by `FileManager`.
public struct LocalFileSystem: FileSystem {
    private let fileManager: FileManager

    public init(fileManager: FileManager = .default) {
        self.fileManager = fileManager
    }

    public func expandingTilde(in path: String) -> String {
        (path as NSString).expandingTildeInPath
    }

    public func fileExists(atPath path: String) -> Bool {
        fileManager.fileExists(atPath: path)
    }

    public func isDirectory(atPath path: String) -> Bool {
        var isDirectory: ObjCBool = false
        guard fileManager.fileExists(atPath: path, isDirectory: &isDirectory) else { return false }
        return isDirectory.boolValue
    }

    public func contentsOfDirectory(atPath path: String, includingHidden: Bool) -> [DirectoryEntry]? {
        guard let urls = try? fileManager.contentsOfDirectory(
            at: URL(fileURLWithPath: path),
            includingPropertiesForKeys: [.isDirectoryKey],
            options: includingHidden ? [] : [.skipsHiddenFiles]
        ) else {
            return nil
        }

        return urls.map { url in
            DirectoryEntry(
                name: url.lastPathComponent,
                isDirectory: (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
            )
        }
    }
}
