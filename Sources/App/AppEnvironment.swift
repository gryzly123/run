import Foundation
import Observation
import RunCore

/// Composition root: creates the app's long-lived objects and connects them.
/// Nothing else should reach for `UserDefaults.standard`, `FileManager.default` or `SMAppService` directly;
/// everything else receives this environment or the parts of it that it needs.
@Observable
final class AppEnvironment {
    static let live: AppEnvironment = {
        switch LaunchMode.current {
        case .normal:
            AppEnvironment(
                store: UserDefaults.standard,
                fileSystem: LocalFileSystem(),
                loginItem: MainAppLoginItem(),
                opener: WorkspaceCommandOpener()
            )
        case .hostingUnitTests:
            isolated()
        case .uiTesting:
            uiTesting(processEnvironment: ProcessInfo.processInfo.environment)
        }
    }()

    let fileSystem: FileSystem
    let settings: AppSettings
    let history: HistoryStore
    let opener: CommandOpener
    /// The apps found by the last walk of the application folders, and the name matching it used.
    @ObservationIgnored private var appIndex: (nameMatching: AppNameMatching, index: AppIndex)?

    init(store: KeyValueStore, fileSystem: FileSystem, loginItem: LoginItemService, opener: CommandOpener) {
        self.fileSystem = fileSystem
        self.opener = opener
        settings = AppSettings(store: store, loginItem: loginItem)
        history = HistoryStore(store: store, fileSystem: fileSystem, maxEntryCount: settings.historyLimit)

        keepApplying(to: self) { environment in
            environment.history.maxEntryCount = environment.settings.historyLimit
        }
    }

    /// Interprets input with the current settings.
    var resolver: CommandResolver {
        CommandResolver(
            options: CommandResolver.Options(modes: settings.launchModes, aliases: settings.aliases),
            apps: apps,
            fileSystem: fileSystem
        )
    }

    /// Apps found once and then looked up from memory, until `refreshApps()` or a change of name matching.
    private var apps: AppIndex {
        let nameMatching = settings.appNameMatching
        if let appIndex, appIndex.nameMatching == nameMatching {
            return appIndex.index
        }
        let index = DirectoryAppLocator(fileSystem: fileSystem, nameMatching: nameMatching).buildIndex()
        appIndex = (nameMatching, index)
        return index
    }

    /// Forgets the apps found so far, so that the next lookup sees apps installed or removed since.
    func refreshApps() {
        appIndex = nil
    }

    /// Resolves `input` and opens the result, or throws when it can't be resolved.
    func run(_ input: String, launchingNewAppInstance: Bool) throws {
        let command = try resolver.resolve(input)
        CommandExecutor(opener: opener).execute(command, launchingNewAppInstance: launchingNewAppInstance)
    }
}

// MARK: - Test environments

extension AppEnvironment {
    /// Settings and history kept in memory only; `opener` receives whatever would be opened.
    static func isolated(opener: CommandOpener = RecordingCommandOpener { _ in }) -> AppEnvironment {
        AppEnvironment(
            store: InMemoryKeyValueStore(),
            fileSystem: LocalFileSystem(),
            loginItem: UnavailableLoginItem(),
            opener: opener
        )
    }

    static func uiTesting(processEnvironment: [String: String]) -> AppEnvironment {
        let launchLogURL = processEnvironment[UITestingContract.launchLogPathEnvironmentKey].map(URL.init(fileURLWithPath:))
        let environment = isolated(opener: RecordingCommandOpener { request in
            launchLogURL?.appendLine(request.description)
        })
        environment.settings.prefillLastCommand = false

        let oldestFirstHistory = (processEnvironment[UITestingContract.historyEnvironmentKey] ?? "")
            .components(separatedBy: UITestingContract.historyEntrySeparator)
            .filter { !$0.isEmpty }
            .reversed()
        oldestFirstHistory.forEach(environment.history.add)

        return environment
    }
}

private extension URL {
    func appendLine(_ line: String) {
        let existingContents = (try? String(contentsOf: self, encoding: .utf8)) ?? ""
        try? (existingContents + line + "\n").write(to: self, atomically: true, encoding: .utf8)
    }
}
