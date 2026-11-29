import Foundation

/// Why input couldn't be resolved. User-facing wording is up to the app.
public enum CommandResolutionError: Error, Equatable {
    case notFound(String)
    case openWithAppNotFound(String)
}

/// What the user typed, interpreted. Carrying it out is the app's job.
public enum ResolvedCommand: Equatable {
    case app(URL)
    case path(URL, openWith: URL?)
    case web(URL)
}

/// What a command would open, with aliases and app names expanded, for showing to the user.
/// Wording is up to the app.
public enum CommandExpansion: Equatable, Sendable {
    case invalid
    case app(name: String)
    case page(URL)
    /// `path` has the home directory abbreviated to `~`.
    case path(String, isDirectory: Bool, openWithAppNamed: String?)
}

/// Turns input into a `ResolvedCommand`, trying in order: aliases, files/directories, apps, web URLs.
/// Paths come before apps because finding an app walks the application directories, which is by far the slowest check;
/// apps still come before URLs so that an app named like a host (`draw.io`) opens the app.
public struct CommandResolver {
    /// The settings that affect how input is interpreted.
    public struct Options: Equatable {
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

    private let options: Options
    private let apps: AppLocator
    private let fileSystem: FileSystem

    public init(options: Options, apps: AppLocator, fileSystem: FileSystem) {
        self.options = options
        self.apps = apps
        self.fileSystem = fileSystem
    }

    public func resolve(_ input: String) throws -> ResolvedCommand {
        let command = AliasResolver.resolve(input, aliases: options.aliases)

        // `@appname` finds the app the same way App mode does, so it is off along with App mode.
        let request = options.openWithSpecifiedAppEnabled && options.appModeEnabled
            ? Self.openWithSpecificAppRequest(from: command, aliases: options.aliases)
            : OpenWithSpecificAppRequest(path: command, applicationName: nil)

        if request.applicationName != nil, let url = existingPathURL(request.path) {
            do {
                return .path(url, openWith: try appURL(named: request.applicationName))
            } catch {
                // A file whose own name contains `@` beats an app that doesn't exist.
                if let wholeURL = existingPathURL(command) { return .path(wholeURL, openWith: nil) }
                throw error
            }
        }

        if let url = existingPathURL(command) {
            return .path(url, openWith: nil)
        }

        if options.appModeEnabled, let appURL = apps.findApp(named: command) {
            return .app(appURL)
        }

        if options.urlModeEnabled, let url = Self.webURL(from: command) {
            return .web(url)
        }

        throw CommandResolutionError.notFound(command)
    }

    public func cannotResolve(_ input: String) -> Bool {
        (try? resolve(input)) == nil
    }

    /// The URL of `path` if it is an absolute or home path to something that exists and whose mode is enabled.
    private func existingPathURL(_ path: String) -> URL? {
        let expanded = fileSystem.expandingTilde(in: path)
        guard RunPath.isAbsoluteOrHomePath(path), fileSystem.fileExists(atPath: expanded) else { return nil }
        let isDirectory = fileSystem.isDirectory(atPath: expanded)
        guard isDirectory ? options.directoryModeEnabled : options.fileModeEnabled else { return nil }
        return URL(fileURLWithPath: expanded)
    }

    private func appURL(named applicationName: String?) throws -> URL? {
        guard let applicationName else { return nil }
        guard let url = apps.findApp(named: applicationName) else {
            throw CommandResolutionError.openWithAppNotFound(applicationName)
        }
        return url
    }

    // MARK: - Expansion

    /// What `input` would open, or `nil` for blank input.
    public func expansion(of input: String) -> CommandExpansion? {
        let trimmedInput = input.trimmingCharacters(in: .whitespaces)
        guard !trimmedInput.isEmpty else { return nil }
        guard let command = try? resolve(trimmedInput) else { return .invalid }

        switch command {
        case .app(let appURL):
            return .app(name: Self.appDisplayName(appURL))
        case .web(let url):
            return .page(url)
        case .path(let url, let openWithAppURL):
            return .path(
                abbreviatingHomeWithTilde(in: url.path),
                isDirectory: fileSystem.isDirectory(atPath: url.path),
                openWithAppNamed: openWithAppURL.map(Self.appDisplayName)
            )
        }
    }

    private func abbreviatingHomeWithTilde(in path: String) -> String {
        let home = fileSystem.expandingTilde(in: "~")
        if path == home { return "~" }
        guard path.hasPrefix(home + "/") else { return path }
        return "~" + path.dropFirst(home.count)
    }

    private static func appDisplayName(_ appURL: URL) -> String {
        appURL.deletingPathExtension().lastPathComponent
    }

    // MARK: - Pure parsing helpers

    struct OpenWithSpecificAppRequest: Equatable {
        let path: String
        let applicationName: String?
    }

    static func openWithSpecificAppRequest(
        from command: String,
        aliases: [CommandAlias] = []
    ) -> OpenWithSpecificAppRequest {
        guard let separator = command.lastIndex(of: "@") else {
            return OpenWithSpecificAppRequest(path: command, applicationName: nil)
        }

        let path = String(command[..<separator])
        let applicationName = AliasResolver.resolve(String(command[command.index(after: separator)...]), aliases: aliases)

        guard !path.isEmpty,
              !DirectoryAppLocator.normalized(applicationName).isEmpty else {
            return OpenWithSpecificAppRequest(path: command, applicationName: nil)
        }

        return OpenWithSpecificAppRequest(path: path, applicationName: applicationName)
    }

    static func looksLikeAppName(bareHostInput: String) -> Bool {
        bareHostInput.lowercased().hasSuffix(".app")
    }

    static func webURL(from input: String) -> URL? {
        if let url = URL(string: input), let scheme = url.scheme,
           ["http", "https", "ftp"].contains(scheme), url.host != nil {
            return url
        }

        let bareHostPattern = #"^[a-zA-Z0-9]([a-zA-Z0-9\-]*[a-zA-Z0-9])?(\.[a-zA-Z]{2,})+(:[0-9]+)?(/.*)?$"#
        if input.range(of: bareHostPattern, options: .regularExpression) != nil,
           !input.contains(" "),
           !looksLikeAppName(bareHostInput: input),
           let url = URL(string: "https://\(input)") {
            return url
        }

        return nil
    }
}
