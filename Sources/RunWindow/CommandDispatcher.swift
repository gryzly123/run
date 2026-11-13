import AppKit
import RunCore

/// Resolves input with the current settings and carries out the result.
struct CommandDispatcher {
    private let resolver: CommandResolver
    private let executor: CommandExecutor

    init(resolver: CommandResolver, executor: CommandExecutor) {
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
        try CommandDispatcher(resolver: resolver, executor: CommandExecutor(opener: environment.opener))
            .run(input, launchingNewAppInstance: launchingNewAppInstance)
    }

    func run(_ input: String, launchingNewAppInstance: Bool = false) throws {
        executor.execute(try resolver.resolve(input), launchingNewAppInstance: launchingNewAppInstance)
    }
}

/// Carries out a `ResolvedCommand` through a `CommandOpener`.
struct CommandExecutor {
    let opener: CommandOpener

    func execute(_ command: ResolvedCommand, launchingNewAppInstance: Bool = false) {
        switch command {
        case .app(let appURL) where launchingNewAppInstance:
            opener.perform(.openNewInstance(ofApplicationAt: appURL))
        case .app(let url), .web(let url), .path(let url, openWith: nil):
            opener.perform(.open(url))
        case .path(let url, openWith: let appURL?):
            opener.perform(.openFile(url, withApplicationAt: appURL, inNewInstance: launchingNewAppInstance))
        }
    }
}

/// One thing the app asks macOS to open.
enum OpenRequest: Equatable, CustomStringConvertible {
    case open(URL)
    case openNewInstance(ofApplicationAt: URL)
    case openFile(URL, withApplicationAt: URL, inNewInstance: Bool)

    var description: String {
        switch self {
        case .open(let url):
            "open \(url.absoluteString)"
        case .openNewInstance(let appURL):
            "openNewInstance \(appURL.absoluteString)"
        case .openFile(let url, let appURL, let inNewInstance):
            "openWith \(url.absoluteString) \(appURL.absoluteString) newInstance=\(inNewInstance)"
        }
    }
}

protocol CommandOpener {
    func perform(_ request: OpenRequest)
}

/// `CommandOpener` that opens things for real through `NSWorkspace`.
struct WorkspaceCommandOpener: CommandOpener {
    var workspace: NSWorkspace = .shared

    func perform(_ request: OpenRequest) {
        switch request {
        case .open(let url):
            workspace.open(url)
        case .openNewInstance(let appURL):
            workspace.openApplication(at: appURL, configuration: configuration(creatingNewInstance: true))
        case .openFile(let url, let appURL, let inNewInstance):
            workspace.open([url], withApplicationAt: appURL, configuration: configuration(creatingNewInstance: inNewInstance))
        }
    }

    private func configuration(creatingNewInstance: Bool) -> NSWorkspace.OpenConfiguration {
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.createsNewApplicationInstance = creatingNewInstance
        return configuration
    }
}

/// `CommandOpener` for test runs: opens nothing and hands each request to `record`.
struct RecordingCommandOpener: CommandOpener {
    let record: (OpenRequest) -> Void

    func perform(_ request: OpenRequest) {
        record(request)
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
