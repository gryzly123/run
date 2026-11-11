import Foundation

public enum HiddenFileSuggestionMode: String, CaseIterable, Codable {
    case always
    case conditional
    case never
}

public struct CommandSuggestion: Equatable {
    public enum Kind: String {
        case history
        case directory
        case file
    }

    public let value: String
    public let kind: Kind

    public init(value: String, kind: Kind) {
        self.value = value
        self.kind = kind
    }

    public var systemImageName: String {
        switch kind {
        case .history: "clock"
        case .directory: "folder"
        case .file: "doc"
        }
    }

    /// Path completions (directories first) followed by matching history entries.
    public static func suggestions(
        for input: String,
        history: [String],
        fileModeEnabled: Bool,
        directoryModeEnabled: Bool,
        hiddenFileSuggestionMode: HiddenFileSuggestionMode,
        fileSystem: FileSystem = LocalFileSystem()
    ) -> [CommandSuggestion] {
        pathSuggestions(
            for: input,
            fileModeEnabled: fileModeEnabled,
            directoryModeEnabled: directoryModeEnabled,
            hiddenFileSuggestionMode: hiddenFileSuggestionMode,
            fileSystem: fileSystem
        ) + historySuggestions(for: input, history: history)
    }

    static func historySuggestions(for input: String, history: [String]) -> [CommandSuggestion] {
        let query = input.trimmingCharacters(in: .whitespacesAndNewlines)
        let matches = query.isEmpty
            ? history
            : history.filter { $0.localizedCaseInsensitiveContains(query) }

        return matches.map { CommandSuggestion(value: $0, kind: .history) }
    }

    static func pathSuggestions(
        for input: String,
        fileModeEnabled: Bool,
        directoryModeEnabled: Bool,
        hiddenFileSuggestionMode: HiddenFileSuggestionMode,
        fileSystem: FileSystem
    ) -> [CommandSuggestion] {
        guard fileModeEnabled || directoryModeEnabled else { return [] }
        guard RunPath.isPathLike(input) else { return [] }

        let parts = pathParts(for: input, fileSystem: fileSystem)
        let includeHidden: Bool = switch hiddenFileSuggestionMode {
        case .always:       true
        case .conditional:  parts.partial.hasPrefix(".")
        case .never:        false
        }

        guard let contents = fileSystem.contentsOfDirectory(atPath: parts.directoryPath, includingHidden: includeHidden) else {
            return []
        }

        let separator = parts.displayDirectory.hasSuffix("/") ? "" : "/"
        return contents
            .filter { parts.partial.isEmpty || hasCaseInsensitivePrefix($0.name, parts.partial) }
            .filter { $0.isDirectory ? directoryModeEnabled : fileModeEnabled }
            .sorted { lhs, rhs in
                if lhs.isDirectory != rhs.isDirectory { return lhs.isDirectory }
                return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
            }
            .map { item in
                CommandSuggestion(
                    value: "\(parts.displayDirectory)\(separator)\(item.name)",
                    kind: item.isDirectory ? .directory : .file
                )
            }
    }

    struct PathParts: Equatable {
        /// Expanded directory to list.
        let directoryPath: String
        /// Directory as the user typed it, used to build suggestion text.
        let displayDirectory: String
        /// The partially typed last component.
        let partial: String
    }

    static func pathParts(for input: String, fileSystem: FileSystem) -> PathParts {
        if input == "~" {
            return PathParts(directoryPath: fileSystem.expandingTilde(in: "~"), displayDirectory: "~", partial: "")
        }

        let expandedInput = fileSystem.expandingTilde(in: input)

        if input.hasSuffix("/") {
            return PathParts(directoryPath: expandedInput, displayDirectory: input, partial: "")
        }

        var displayDirectory = (input as NSString).deletingLastPathComponent
        if displayDirectory.isEmpty {
            displayDirectory = "/"
        }

        return PathParts(
            directoryPath: (expandedInput as NSString).deletingLastPathComponent,
            displayDirectory: displayDirectory,
            partial: (input as NSString).lastPathComponent
        )
    }

    private static func hasCaseInsensitivePrefix(_ value: String, _ prefix: String) -> Bool {
        value.range(of: prefix, options: [.caseInsensitive, .anchored]) != nil
    }
}
