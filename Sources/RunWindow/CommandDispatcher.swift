import AppKit
import RunCore

/// Resolves input with the current settings and carries out the result.
struct CommandDispatcher {
    private let resolver: CommandResolver
    private let executor: CommandExecutor

    init(resolver: CommandResolver, executor: CommandExecutor = CommandExecutor()) {
        self.resolver = resolver
        self.executor = executor
    }

    static func run(
        _ input: String,
        launchingNewAppInstance: Bool = false,
        environment: AppEnvironment = .live
    ) throws {
        let fileSystem = environment.fileSystem
        let resolver = CommandResolver(
            options: environment.settings.resolverOptions,
            apps: DirectoryAppLocator(fileSystem: fileSystem),
            fileSystem: fileSystem
        )
        try CommandDispatcher(resolver: resolver).run(input, launchingNewAppInstance: launchingNewAppInstance)
    }

    func run(_ input: String, launchingNewAppInstance: Bool = false) throws {
        executor.execute(try resolver.resolve(input), launchingNewAppInstance: launchingNewAppInstance)
    }
}

/// Opens a `ResolvedCommand` through `NSWorkspace`.
struct CommandExecutor {
    var workspace: NSWorkspace = .shared

    func execute(_ command: ResolvedCommand, launchingNewAppInstance: Bool = false) {
        let appConfiguration = NSWorkspace.OpenConfiguration()
        appConfiguration.createsNewApplicationInstance = launchingNewAppInstance

        switch command {
        case .app(let appURL) where launchingNewAppInstance:
            workspace.openApplication(at: appURL, configuration: appConfiguration)
        case .app(let url), .web(let url), .path(let url, openWith: nil):
            workspace.open(url)
        case .path(let url, openWith: let appURL?):
            workspace.open([url], withApplicationAt: appURL, configuration: appConfiguration)
        }
    }
}

extension AppSettings {
    var resolverOptions: CommandResolver.Options {
        CommandResolver.Options(
            appModeEnabled: appModeEnabled,
            fileModeEnabled: fileModeEnabled,
            directoryModeEnabled: directoryModeEnabled,
            urlModeEnabled: urlModeEnabled,
            openWithSpecifiedAppEnabled: openWithSpecifiedAppEnabled,
            aliases: aliases
        )
    }
}

extension CommandResolutionError: @retroactive LocalizedError {
    public var errorDescription: String? {
        switch self {
        case .notFound: "Couldn't find that file, folder or app."
        case .openWithAppNotFound: "Couldn't find the app to open the file with."
        }
    }

    public var recoverySuggestion: String? {
        switch self {
        case .notFound: "Check the spelling and try again."
        case .openWithAppNotFound: "Check the app name after “@” and try again."
        }
    }
}
