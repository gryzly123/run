import Foundation
import RunCore

/// Composition root: creates the app's long-lived objects and connects them.
/// Nothing else should reach for `UserDefaults.standard`, `FileManager.default` or `SMAppService` directly.
final class AppEnvironment {
    static let live = AppEnvironment(
        store: UserDefaults.standard,
        fileSystem: LocalFileSystem(),
        loginItem: MainAppLoginItem()
    )

    let fileSystem: FileSystem
    let settings: AppSettings
    let history: HistoryStore

    init(store: KeyValueStore, fileSystem: FileSystem, loginItem: LoginItemService) {
        self.fileSystem = fileSystem
        settings = AppSettings(store: store, loginItem: loginItem)
        history = HistoryStore(store: store, fileSystem: fileSystem, maxEntryCount: settings.historyLimit)

        settings.onHistoryLimitChange = { [history] newLimit in
            history.maxEntryCount = newLimit
        }
    }
}

// Transitional accessors for code that doesn't receive its dependencies yet (step 4 removes these).
extension AppSettings {
    static var shared: AppSettings { AppEnvironment.live.settings }
}

extension HistoryStore {
    static var shared: HistoryStore { AppEnvironment.live.history }
}
