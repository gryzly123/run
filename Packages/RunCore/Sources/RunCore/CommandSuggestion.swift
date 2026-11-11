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
        guard RunPath.isAbsoluteOrHomePath(input) else { return [] }

        let parts = pathParts(for: input, fileSystem: fileSystem)
        let includeHidden: Bool = switch hiddenFileSuggestionMode {
        case .always:       true
        case .conditional:  parts.partialName.hasPrefix(".")
        case .never:        false
        }

        guard let contents = fileSystem.contentsOfDirectory(atPath: parts.expandedDirectory, includingHidden: includeHidden) else {
            return []
        }

        let separator = parts.typedDirectory.hasSuffix("/") ? "" : "/"
        return contents
            .filter { parts.partialName.isEmpty || hasCaseInsensitivePrefix($0.name, parts.partialName) }
            .filter { $0.isDirectory ? directoryModeEnabled : fileModeEnabled }
            .sorted { lhs, rhs in
                if lhs.isDirectory != rhs.isDirectory { return lhs.isDirectory }
                return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
            }
            .map { item in
                CommandSuggestion(
                    value: "\(parts.typedDirectory)\(separator)\(item.name)",
                    kind: item.isDirectory ? .directory : .file
                )
            }
    }

    struct PathParts: Equatable {
        let expandedDirectory: String
        let typedDirectory: String
        let partialName: String
    }

    static func pathParts(for input: String, fileSystem: FileSystem) -> PathParts {
        if input == "~" {
            return PathParts(expandedDirectory: fileSystem.expandingTilde(in: "~"), typedDirectory: "~", partialName: "")
        }

        let expandedInput = fileSystem.expandingTilde(in: input)

        if input.hasSuffix("/") {
            return PathParts(expandedDirectory: expandedInput, typedDirectory: input, partialName: "")
        }

        var typedDirectory = (input as NSString).deletingLastPathComponent
        if typedDirectory.isEmpty {
            typedDirectory = "/"
        }

        return PathParts(
            expandedDirectory: (expandedInput as NSString).deletingLastPathComponent,
            typedDirectory: typedDirectory,
            partialName: (input as NSString).lastPathComponent
        )
    }

    private static func hasCaseInsensitivePrefix(_ value: String, _ prefix: String) -> Bool {
        value.range(of: prefix, options: [.caseInsensitive, .anchored]) != nil
    }
}
