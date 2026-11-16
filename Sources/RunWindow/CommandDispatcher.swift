import AppKit
import RunCore

extension CommandDispatcher {
    static func run(
        _ input: String,
        launchingNewAppInstance: Bool = false,
        environment: AppEnvironment = .live
    ) throws {
        try CommandDispatcher(resolver: .live(environment: environment), executor: CommandExecutor(opener: environment.opener))
            .run(input, launchingNewAppInstance: launchingNewAppInstance)
    }
}

extension CommandResolver {
    static func live(environment: AppEnvironment = .live) -> CommandResolver {
        CommandResolver(
            options: environment.settings.resolverOptions,
            apps: DirectoryAppLocator(fileSystem: environment.fileSystem),
            fileSystem: environment.fileSystem
        )
    }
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

extension AppSettings {
    /// The hint above the command field: the user's own text, or one describing the enabled launch modes.
    var cueText: String {
        CueText.text(custom: useCustomCueText ? customCueText : nil, options: resolverOptions)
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
