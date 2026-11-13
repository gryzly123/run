import Foundation
import RunCore

/// Composition root: creates the app's long-lived objects and connects them.
/// Nothing else should reach for `UserDefaults.standard`, `FileManager.default` or `SMAppService` directly.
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
            isolated(opener: RecordingCommandOpener { _ in })
        case .uiTesting:
            uiTesting(processEnvironment: ProcessInfo.processInfo.environment)
        }
    }()

    let fileSystem: FileSystem
    let settings: AppSettings
    let history: HistoryStore
    let opener: CommandOpener

    init(store: KeyValueStore, fileSystem: FileSystem, loginItem: LoginItemService, opener: CommandOpener) {
        self.fileSystem = fileSystem
        self.opener = opener
        settings = AppSettings(store: store, loginItem: loginItem)
        history = HistoryStore(store: store, fileSystem: fileSystem, maxEntryCount: settings.historyLimit)

        settings.onHistoryLimitChange = { [history] newLimit in
            history.maxEntryCount = newLimit
        }
    }
}

// MARK: - Test environments

extension AppEnvironment {
    static func isolated(opener: CommandOpener) -> AppEnvironment {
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

// Transitional accessors for code that doesn't receive its dependencies yet (step 4 removes these).
extension AppSettings {
    static var shared: AppSettings { AppEnvironment.live.settings }
}

extension HistoryStore {
    static var shared: HistoryStore { AppEnvironment.live.history }
}
