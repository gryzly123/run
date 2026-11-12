import Foundation

public enum DispatchError: LocalizedError, Equatable {
    case notFound(String)
    case openWithAppNotFound(String)

    public var errorDescription: String? {
        switch self {
        case .notFound: "Couldn't find that file, folder or app."
        case .openWithAppNotFound: "Couldn't find the app to open it with."
        }
    }

    public var recoverySuggestion: String? {
        switch self {
        case .notFound: "Check the spelling and try again."
        case .openWithAppNotFound: "Check the app name after “@” and try again."
        }
    }
}

/// What the user typed, interpreted. Carrying it out is the app's job.
public enum ResolvedCommand: Equatable {
    case app(URL)
    case path(URL, openWith: URL?)
    case web(URL)
}

/// The settings that affect how input is interpreted.
public struct DispatchOptions: Equatable {
    public var appModeEnabled = true
    public var fileModeEnabled = true
    public var directoryModeEnabled = true
    public var urlModeEnabled = true
    public var openWithSpecifiedAppEnabled = true
    public var aliases: [CommandAlias] = []

    public init(
        appModeEnabled: Bool = true,
        fileModeEnabled: Bool = true,
        directoryModeEnabled: Bool = true,
        urlModeEnabled: Bool = true,
        openWithSpecifiedAppEnabled: Bool = true,
        aliases: [CommandAlias] = []
    ) {
        self.appModeEnabled = appModeEnabled
        self.fileModeEnabled = fileModeEnabled
        self.directoryModeEnabled = directoryModeEnabled
        self.urlModeEnabled = urlModeEnabled
        self.openWithSpecifiedAppEnabled = openWithSpecifiedAppEnabled
        self.aliases = aliases
    }
}

/// Turns input into a `ResolvedCommand`, trying in order: aliases, apps, files/directories, web URLs.
public struct CommandResolver {
    private let options: DispatchOptions
    private let apps: AppLocator
    private let fileSystem: FileSystem

    public init(options: DispatchOptions, apps: AppLocator, fileSystem: FileSystem) {
        self.options = options
        self.apps = apps
        self.fileSystem = fileSystem
    }

    public func resolve(_ input: String) throws -> ResolvedCommand {
        let command = AliasResolver.resolve(input, aliases: options.aliases)

        if options.appModeEnabled, let appURL = apps.findApp(named: command) {
            return .app(appURL)
        }

        let request = options.openWithSpecifiedAppEnabled
            ? Self.openWithSpecificAppRequest(from: command)
            : OpenWithSpecificAppRequest(path: command, applicationName: nil)
        let expanded = fileSystem.expandingTilde(in: request.path)

        if RunPath.startsWithSlashOrTilde(request.path), fileSystem.fileExists(atPath: expanded) {
            let isDirectory = fileSystem.isDirectory(atPath: expanded)
            if isDirectory ? options.directoryModeEnabled : options.fileModeEnabled {
                return .path(URL(fileURLWithPath: expanded), openWith: try appURL(named: request.applicationName))
            }
        }

        if options.urlModeEnabled, let url = Self.webURL(from: command) {
            return .web(url)
        }

        throw DispatchError.notFound(command)
    }

    private func appURL(named applicationName: String?) throws -> URL? {
        guard let applicationName else { return nil }
        guard let url = apps.findApp(named: applicationName) else {
            throw DispatchError.openWithAppNotFound(applicationName)
        }
        return url
    }

    // MARK: - Pure parsing helpers

    struct OpenWithSpecificAppRequest: Equatable {
        let path: String
        let applicationName: String?
    }

    static func openWithSpecificAppRequest(from command: String) -> OpenWithSpecificAppRequest {
        guard let separator = command.lastIndex(of: "@") else {
            return OpenWithSpecificAppRequest(path: command, applicationName: nil)
        }

        let path = String(command[..<separator])
        let applicationName = String(command[command.index(after: separator)...])

        guard !path.isEmpty,
              applicationName.count > ".app".count,
              applicationName.lowercased().hasSuffix(".app") else {
            return OpenWithSpecificAppRequest(path: command, applicationName: nil)
        }

        return OpenWithSpecificAppRequest(path: path, applicationName: applicationName)
    }

    static func webURL(from input: String) -> URL? {
        if let url = URL(string: input), let scheme = url.scheme,
           ["http", "https", "ftp"].contains(scheme), url.host != nil {
            return url
        }

        let bareHostPattern = #"^[a-zA-Z0-9]([a-zA-Z0-9\-]*[a-zA-Z0-9])?(\.[a-zA-Z]{2,})+(:[0-9]+)?(/.*)?$"#
        if input.range(of: bareHostPattern, options: .regularExpression) != nil,
           !input.contains(" "),
           let url = URL(string: "https://\(input)") {
            return url
        }

        return nil
    }
}
