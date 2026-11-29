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
            apps: DirectoryAppLocator(fileSystem: environment.fileSystem, nameMatching: environment.settings.appNameMatching),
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
        CueText.text(custom: customCueText, options: resolverOptions)
    }

    /// The Run window's title: the user's own, or the default one when that is blank.
    var windowTitle: String {
        customWindowTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? Self.defaultWindowTitle : customWindowTitle
    }

    static var defaultWindowTitle: String {
        String(localized: "Run", comment: "Title of the Run window")
    }
}

extension CommandExpansion {
    /// One line saying what the command will open, shown under the command field.
    var localizedSummary: String {
        switch self {
        case .invalid:
            String(localized: "Invalid command.", comment: "Command expansion: the typed command can't be opened")
        case .app(let name):
            String(localized: "Open app: \(name)", comment: "Command expansion. The placeholder is an app name")
        case .page(let url):
            String(localized: "Open page: \(url.absoluteString)", comment: "Command expansion. The placeholder is a web address")
        case .path(let path, isDirectory: true, openWithAppNamed: nil):
            String(localized: "Open folder: \(path)", comment: "Command expansion. The placeholder is a folder path")
        case .path(let path, isDirectory: false, openWithAppNamed: nil):
            String(localized: "Open file: \(path)", comment: "Command expansion. The placeholder is a file path")
        case .path(let path, isDirectory: true, openWithAppNamed: let appName?):
            String(localized: "Open folder: \(path) with app: \(appName)", comment: "Command expansion. The placeholders are a folder path and an app name")
        case .path(let path, isDirectory: false, openWithAppNamed: let appName?):
            String(localized: "Open file: \(path) with app: \(appName)", comment: "Command expansion. The placeholders are a file path and an app name")
        }
    }
}

extension CommandResolutionError: @retroactive LocalizedError {
    public var errorDescription: String? {
        switch self {
        case .notFound: String(localized: "Couldn't find that file, folder or app.")
        case .openWithAppNotFound: String(localized: "Couldn't find the app to open the file with.")
        }
    }

    public var recoverySuggestion: String? {
        switch self {
        case .notFound: String(localized: "Check the spelling and try again.")
        case .openWithAppNotFound: String(localized: "Check the app name after “@” and try again.")
        }
    }
}
