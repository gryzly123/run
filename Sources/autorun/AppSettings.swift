import Foundation
import Observation
import ServiceManagement

struct CommandAlias: Codable, Identifiable {
    var id: UUID
    var alias: String
    var target: String

    init(id: UUID = UUID(), alias: String, target: String) {
        self.id = id
        self.alias = alias
        self.target = target
    }
}

@Observable
final class AppSettings {
    static let shared = AppSettings()

    var launchOnLogin: Bool {
        didSet { applyLaunchOnLogin() }
    }

    var historyLimit: Int {
        didSet {
            UserDefaults.standard.set(historyLimit, forKey: Keys.historyLimit)
            HistoryStore.shared.trim(to: historyLimit)
        }
    }

    var urlModeEnabled: Bool {
        didSet { UserDefaults.standard.set(urlModeEnabled, forKey: Keys.urlModeEnabled) }
    }

    var fileModeEnabled: Bool {
        didSet { UserDefaults.standard.set(fileModeEnabled, forKey: Keys.fileModeEnabled) }
    }

    var appModeEnabled: Bool {
        didSet { UserDefaults.standard.set(appModeEnabled, forKey: Keys.appModeEnabled) }
    }

    var directoryModeEnabled: Bool {
        didSet { UserDefaults.standard.set(directoryModeEnabled, forKey: Keys.directoryModeEnabled) }
    }

    var shellModeEnabled: Bool {
        didSet { UserDefaults.standard.set(shellModeEnabled, forKey: Keys.shellModeEnabled) }
    }

    var prefillLastCommand: Bool {
        didSet { UserDefaults.standard.set(prefillLastCommand, forKey: Keys.prefillLastCommand) }
    }

    var aliases: [CommandAlias] {
        willSet { saveAliases(newValue) }
    }

    private enum Keys {
        static let historyLimit = "historyLimit"
        static let urlModeEnabled = "urlModeEnabled"
        static let fileModeEnabled = "fileModeEnabled"
        static let appModeEnabled = "appModeEnabled"
        static let directoryModeEnabled = "directoryModeEnabled"
        static let shellModeEnabled = "shellModeEnabled"
        static let prefillLastCommand = "prefillLastCommand"
        static let aliases = "aliases"
    }

    private static let defaultAliases: [CommandAlias] = [
        CommandAlias(alias: "calc", target: "Calculator.app")
    ]

    private init() {
        let defaults = UserDefaults.standard
        launchOnLogin = SMAppService.mainApp.status == .enabled
        historyLimit = defaults.object(forKey: Keys.historyLimit) as? Int ?? 30
        urlModeEnabled = defaults.object(forKey: Keys.urlModeEnabled) as? Bool ?? true
        fileModeEnabled = defaults.object(forKey: Keys.fileModeEnabled) as? Bool ?? true
        appModeEnabled = defaults.object(forKey: Keys.appModeEnabled) as? Bool ?? true
        directoryModeEnabled = defaults.object(forKey: Keys.directoryModeEnabled) as? Bool ?? true
        shellModeEnabled = defaults.object(forKey: Keys.shellModeEnabled) as? Bool ?? false
        prefillLastCommand = defaults.object(forKey: Keys.prefillLastCommand) as? Bool ?? true

        if let data = defaults.data(forKey: Keys.aliases),
           let decoded = try? JSONDecoder().decode([CommandAlias].self, from: data) {
            aliases = decoded
        } else {
            aliases = Self.defaultAliases
        }
    }

    private func saveAliases(_ value: [CommandAlias]) {
        if let data = try? JSONEncoder().encode(value) {
            UserDefaults.standard.set(data, forKey: Keys.aliases)
        }
    }

    private func applyLaunchOnLogin() {
        if launchOnLogin {
            try? SMAppService.mainApp.register()
        } else {
            try? SMAppService.mainApp.unregister()
        }
    }
}
